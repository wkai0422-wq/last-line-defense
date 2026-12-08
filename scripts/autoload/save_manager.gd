class_name SaveManager
extends Node
## 局外存档：累计战绩、记忆点余额、永久升级等级、已解锁内容。
## JSON 落盘到 user://save.json；文件缺失或损坏时静默回落到默认值。
## 单局结束时由 GameEvents 的胜负信号驱动结算，主控不需要额外调用。

signal points_changed(points: int)
signal data_changed
signal run_recorded(points_earned: int)
## 单局结算明细：earned 为本局记忆点，previous_best 为更新前的历史最高波次，
## new_record 为严格大于旧纪录才为 true，saved 为落盘是否成功。
signal run_settled(points_earned: int, previous_best: int, wave: int, won: bool, new_record: bool, saved: bool)

const SAVE_VERSION := 1
const DEFAULT_SAVE_PATH := "user://save.json"
## 结算公式：波次推进数 + 击杀/20 + 通关奖励 5。
const KILLS_PER_POINT := 20
const WIN_BONUS_POINTS := 5

## 允许测试指向独立文件，避免污染真实存档。
var save_path: String = DEFAULT_SAVE_PATH

var total_kills: int = 0
var best_wave: int = 0
var clears: int = 0
var total_play_time: float = 0.0
var points: int = 0
## upgrade_id -> 等级
var upgrades: Dictionary = {}
var unlocked: Array[String] = []
## 是否进入过第 2 波：首局引导的完成标记（A1/A6）。
var reached_wave2: bool = false
## 存档里是否存在 reached_wave2 字段；老存档缺字段时用它区分「新玩家」与「老玩家」。
var has_reached_wave2_field: bool = false
## 最近一次落盘是否成功；失败时结算页提示「进度尚未保存」。
var last_save_ok: bool = true
## 最近一次结算的明细快照，供结算页读取（同一份数据只在这里生成一次）。
var last_settlement: Dictionary = {}

var _run_max_wave: int = 0


func _ready() -> void:
	load_data()
	GameEvents.run_started.connect(_on_run_started)
	GameEvents.wave_started.connect(_on_wave_started)
	GameEvents.run_won.connect(_on_run_won)
	GameEvents.run_ended.connect(_on_run_ended)


# ---------------------------------------------------------------- 存档读写

func load_data() -> void:
	_reset_to_defaults()
	if not FileAccess.file_exists(save_path):
		data_changed.emit()
		points_changed.emit(points)
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		data_changed.emit()
		points_changed.emit(points)
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = _parse_json(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		_apply_dict(parsed)
	data_changed.emit()
	points_changed.emit(points)


## 用 JSON 实例解析，避免损坏文件在输出里刷 ENGINE ERROR。
func _parse_json(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data


func save_data() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		last_save_ok = false
		push_warning("存档写入失败：%s（错误码 %d）" % [save_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(_to_dict(), "\t"))
	file.close()
	last_save_ok = true
	data_changed.emit()
	return true


func _to_dict() -> Dictionary:
	var raw_upgrades := {}
	for id in upgrades:
		raw_upgrades[String(id)] = int(upgrades[id])
	return {
		"version": SAVE_VERSION,
		"total_kills": total_kills,
		"best_wave": best_wave,
		"clears": clears,
		"total_play_time": total_play_time,
		"points": points,
		"upgrades": raw_upgrades,
		"unlocked": unlocked.duplicate(),
		"reached_wave2": reached_wave2,
	}


func _reset_to_defaults() -> void:
	total_kills = 0
	best_wave = 0
	clears = 0
	total_play_time = 0.0
	points = 0
	upgrades = {}
	unlocked = []
	reached_wave2 = false
	has_reached_wave2_field = false


func _apply_dict(data: Dictionary) -> void:
	total_kills = maxi(0, _as_int(data.get("total_kills"), 0))
	best_wave = maxi(0, _as_int(data.get("best_wave"), 0))
	clears = maxi(0, _as_int(data.get("clears"), 0))
	total_play_time = maxf(0.0, _as_float(data.get("total_play_time"), 0.0))
	points = maxi(0, _as_int(data.get("points"), 0))
	has_reached_wave2_field = data.has("reached_wave2")
	reached_wave2 = has_reached_wave2_field and bool(data.get("reached_wave2"))

	var raw_upgrades: Variant = data.get("upgrades", {})
	if typeof(raw_upgrades) == TYPE_DICTIONARY:
		for key in raw_upgrades:
			var id := StringName(String(key))
			if not MetaUpgrade.has_id(id):
				continue
			var level := clampi(_as_int(raw_upgrades[key], 0), 0, MetaUpgrade.max_level(id))
			if level > 0:
				upgrades[id] = level

	var raw_unlocked: Variant = data.get("unlocked", [])
	if typeof(raw_unlocked) == TYPE_ARRAY:
		for entry in raw_unlocked:
			var tag := str(entry)
			if tag != "" and not unlocked.has(tag):
				unlocked.append(tag)


func _as_int(value: Variant, fallback: int) -> int:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL:
			return int(value)
		TYPE_STRING:
			return String(value).to_int()
		_:
			return fallback


func _as_float(value: Variant, fallback: float) -> float:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL:
			return float(value)
		TYPE_STRING:
			return String(value).to_float()
		_:
			return fallback


# ---------------------------------------------------------------- 增量接口

func add_persistent_kills(amount: int) -> void:
	if amount == 0:
		return
	total_kills = maxi(0, total_kills + amount)
	save_data()


func add_points(amount: int) -> void:
	if amount == 0:
		return
	points = maxi(0, points + amount)
	points_changed.emit(points)
	save_data()


func spend_points(amount: int) -> bool:
	if amount <= 0:
		return true
	if points < amount:
		return false
	points -= amount
	points_changed.emit(points)
	save_data()
	return true


## 单局结算：累加战绩并按公式发放记忆点，返回本局获得的点数。
## previous_best 在更新 best_wave 之前取值，只有严格大于旧纪录才算新纪录。
func record_run(kills: int, wave: int, won: bool, time: float) -> int:
	var earned := points_for_run(kills, wave, won)
	var previous_best := best_wave
	var new_record := maxi(0, wave) > previous_best
	total_kills = maxi(0, total_kills + maxi(0, kills))
	best_wave = maxi(best_wave, maxi(0, wave))
	if won:
		clears += 1
	total_play_time = maxf(0.0, total_play_time + maxf(0.0, time))
	points += earned
	_unlock_milestones(wave, won)
	var saved := save_data()
	last_settlement = {
		"earned": earned,
		"previous_best": previous_best,
		"wave": maxi(0, wave),
		"won": won,
		"new_record": new_record,
		"saved": saved,
		"balance": points,
	}
	points_changed.emit(points)
	run_recorded.emit(earned)
	run_settled.emit(earned, previous_best, maxi(0, wave), won, new_record, saved)
	return earned


static func points_for_run(kills: int, wave: int, won: bool) -> int:
	var progress := maxi(0, wave - 1)
	var kill_points := maxi(0, kills) / KILLS_PER_POINT
	var win_bonus := WIN_BONUS_POINTS if won else 0
	return progress + kill_points + win_bonus


# ---------------------------------------------------------------- 首局引导（A1/A6）

## 是否走首局引导：全新存档（无 reached_wave2 字段）且没有任何历史游玩记录。
## 老存档缺字段但有结算记录 / 历史最高波次 / 累计游玩时长任一项，按老玩家处理。
func is_first_run_guided() -> bool:
	if reached_wave2:
		return false
	if has_reached_wave2_field:
		return true
	return not has_play_history()


## 是否有历史游玩记录：结算过的局数 / 最高波次 / 累计时长任一非零。
func has_play_history() -> bool:
	return total_kills > 0 or best_wave > 0 or clears > 0 or total_play_time > 0.0


## 标记「已进入第 2 波」。写入失败时记录错误但本次会话内仍视为完成。
func mark_reached_wave2() -> bool:
	if reached_wave2 and has_reached_wave2_field:
		return true
	reached_wave2 = true
	has_reached_wave2_field = true
	var saved := save_data()
	if not saved:
		push_error("引导完成标记写入失败：%s" % save_path)
	return saved


# ---------------------------------------------------------------- 永久升级

func upgrade_level(id: StringName) -> int:
	return int(upgrades.get(id, 0))


func buy_upgrade(id: StringName) -> bool:
	if not MetaUpgrade.has_id(id):
		return false
	var level := upgrade_level(id)
	if MetaUpgrade.is_maxed(id, level):
		return false
	if not spend_points(MetaUpgrade.cost(id)):
		return false
	upgrades[id] = level + 1
	save_data()
	return true


# ---------------------------------------------------------------- 解锁

func unlock(tag: StringName) -> void:
	var key := String(tag)
	if key == "" or unlocked.has(key):
		return
	unlocked.append(key)
	save_data()


func is_unlocked(tag: StringName) -> bool:
	return unlocked.has(String(tag))


func _unlock_milestones(wave: int, won: bool) -> void:
	if wave >= GameConfig.ELITE_WAVE:
		unlock(&"elite")
	if wave >= GameConfig.BOSS_WAVE:
		unlock(&"boss")
	if won:
		unlock(&"victory")


## 清空进度（测试与「重置存档」用）。
func reset_progress() -> void:
	_reset_to_defaults()
	save_data()
	points_changed.emit(points)


# ---------------------------------------------------------------- 信号接入

func _on_run_started() -> void:
	_run_max_wave = 0


func _on_wave_started(wave_index: int) -> void:
	_run_max_wave = maxi(_run_max_wave, wave_index)
	# 引导完成以 wave_started(2) 确认为准（A6）。
	if wave_index >= 2 and not reached_wave2:
		mark_reached_wave2()


func _on_run_won(kills: int, survival_time: float, _level: int) -> void:
	record_run(kills, _run_max_wave, true, survival_time)


func _on_run_ended(kills: int, survival_time: float, _level: int) -> void:
	record_run(kills, _run_max_wave, false, survival_time)
