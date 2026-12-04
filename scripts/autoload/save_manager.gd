class_name SaveManager
extends Node
## 局外存档：累计战绩、记忆点余额、永久升级等级、已解锁内容。
## JSON 落盘到 user://save.json；文件缺失或损坏时静默回落到默认值。
## 单局结束时由 GameEvents 的胜负信号驱动结算，主控不需要额外调用。

signal points_changed(points: int)
signal data_changed
signal run_recorded(points_earned: int)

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


func save_data() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("存档写入失败：%s（错误码 %d）" % [save_path, FileAccess.get_open_error()])
		return
	file.store_string(JSON.stringify(_to_dict(), "\t"))
	file.close()
	data_changed.emit()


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
	}


func _reset_to_defaults() -> void:
	total_kills = 0
	best_wave = 0
	clears = 0
	total_play_time = 0.0
	points = 0
	upgrades = {}
	unlocked = []


func _apply_dict(data: Dictionary) -> void:
	total_kills = maxi(0, _as_int(data.get("total_kills"), 0))
	best_wave = maxi(0, _as_int(data.get("best_wave"), 0))
	clears = maxi(0, _as_int(data.get("clears"), 0))
	total_play_time = maxf(0.0, _as_float(data.get("total_play_time"), 0.0))
	points = maxi(0, _as_int(data.get("points"), 0))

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
func record_run(kills: int, wave: int, won: bool, time: float) -> int:
	var earned := points_for_run(kills, wave, won)
	total_kills = maxi(0, total_kills + maxi(0, kills))
	best_wave = maxi(best_wave, maxi(0, wave))
	if won:
		clears += 1
	total_play_time = maxf(0.0, total_play_time + maxf(0.0, time))
	points += earned
	_unlock_milestones(wave, won)
	save_data()
	points_changed.emit(points)
	run_recorded.emit(earned)
	return earned


static func points_for_run(kills: int, wave: int, won: bool) -> int:
	var progress := maxi(0, wave - 1)
	var kill_points := maxi(0, kills) / KILLS_PER_POINT
	var win_bonus := WIN_BONUS_POINTS if won else 0
	return progress + kill_points + win_bonus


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


func _on_run_won(kills: int, survival_time: float, _level: int) -> void:
	record_run(kills, _run_max_wave, true, survival_time)


func _on_run_ended(kills: int, survival_time: float, _level: int) -> void:
	record_run(kills, _run_max_wave, false, survival_time)
