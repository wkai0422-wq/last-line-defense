class_name Main
extends Node2D
## 主控：串联波次、商店、升级与结算。
## 流程：开始波次 → 本波 30 秒 → 波结束开商店 → 关闭商店进入下一波 ……
## 第 5 波精英、第 10 波 Boss；击杀 Boss = 通关，HP 归零 = 失败。

@onready var _world: Node2D = $World
@onready var _player: Player = $World/Player
@onready var _spawner: EnemySpawner = $World/Spawner
@onready var _skill_runner: SkillRunner = $World/Player/SkillRunner
@onready var _hud: HUD = $HUD
@onready var _upgrade_panel: UpgradePanel = $UpgradePanel
@onready var _shop: ShopPanel = $ShopPanel
@onready var _game_over: GameOver = $GameOver

var _pending_levelups: int = 0
var _run_over: bool = false
var _wave_pending_shop: bool = false
## 调试：设 true 时商店/升级自动选择后关闭，用于无人值守跑完整局（环境变量 AUTOPLAY=1）
var _autoplay: bool = OS.get_environment("AUTOPLAY") == "1"


func _ready() -> void:
	get_tree().paused = false
	_player.died.connect(_on_player_died)
	_upgrade_panel.upgrade_chosen.connect(_on_upgrade_chosen)
	_upgrade_panel.skill_chosen.connect(_on_skill_chosen)
	_shop.shop_closed.connect(_on_shop_closed)
	_game_over.restart_requested.connect(start_new_run)
	_game_over.menu_requested.connect(_on_menu_requested)
	RunState.level_up.connect(_on_level_up)
	ScreenFx.attach_target(_world)
	GameEvents.wave_cleared.connect(_on_wave_cleared)
	GameEvents.boss_died.connect(_on_boss_died)
	start_new_run()


func start_new_run() -> void:
	_run_over = false
	_wave_pending_shop = false
	_pending_levelups = 0
	_clear_world()
	# 羁绊与道具是局内状态，必须在新局开始前清空，
	# 否则上一局收集的羁绊加成会通过 RunState 的 bond_* 层残留到下一局。
	if is_instance_valid(Relics):
		Relics.reset()
	if is_instance_valid(Bonds):
		Bonds.set_source(&"skills", {})
		Bonds.set_source(&"relics", {})
	RunState.start_run()
	# 技能等级也是局内状态，新局从零开始；重置放在 start_run 之后，
	# 让技能层读到的属性是这一局的干净基线。
	if is_instance_valid(Skills):
		Skills.reset()
	if is_instance_valid(_skill_runner):
		_skill_runner.reset()
	RunState.apply_meta_bonuses(get_node_or_null("/root/Save"))
	_apply_character()
	_player.reset()
	_spawner.reset()
	_shop.close()
	_upgrade_panel.close()
	_game_over.hide()
	get_tree().paused = false
	GameEvents.run_started.emit()
	GameEvents.notice.emit("第 1 波来袭")
	_spawner.begin_wave()


## 应用主菜单选定的角色（初始偏移 + 天赋层）。
## 未选角色或数据层缺失时静默跳过，保证纯战斗场景仍可独立运行。
func _apply_character() -> void:
	if not ClassDB.class_exists("CharacterPool"):
		return
	var pool: Object = ClassDB.instantiate("CharacterPool")
	if pool == null or not pool.has_method(&"load_from_dir"):
		return
	pool.call(&"load_from_dir", "res://resources/characters")
	var chosen: StringName = RunState.pending_character_id
	var character: Object = null
	if pool.has_method(&"get_by_id") and chosen != &"":
		character = pool.call(&"get_by_id", chosen)
	if character == null and pool.has_method(&"all"):
		var all: Array = pool.call(&"all")
		if not all.is_empty():
			character = all[0]
	if character == null:
		return
	if character.has_method(&"apply_to_run"):
		character.call(&"apply_to_run", RunState)
	RunState.character_name = String(character.get("display_name"))
	GameEvents.notice.emit("%s 出战" % RunState.character_name)


func _process(delta: float) -> void:
	if RunState.is_run_active and not _run_over:
		RunState.tick(delta)
	# AUTOPLAY 下每 10 秒打一次状态快照，方便无桌面环境看推进情况
	if _autoplay and not _run_over:
		_log_timer += delta
		if _log_timer >= 10.0:
			_log_timer = 0.0
			_log_state("心跳")


func _clear_world() -> void:
	for child in _world.get_children():
		if child == _player or child == _spawner:
			continue
		child.queue_free()
	for child in _spawner.get_children():
		child.queue_free()


# ---------------------------------------------------------------- 波次

func _on_wave_cleared(_wave_index: int) -> void:
	if _run_over:
		return
	_clear_remaining_enemies()
	_wave_pending_shop = true
	# 等升级卡处理完再开商店
	call_deferred("_try_open_shop")


## 波间清除小怪和飞行中的子弹。
func _clear_remaining_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.is_special():
			continue
		e.queue_free()
	for child in _world.get_children():
		if child is Projectile:
			child.queue_free()


func _try_open_shop() -> void:
	if _run_over or not _wave_pending_shop:
		return
	if _upgrade_panel.is_open() or _pending_levelups > 0:
		return
	_wave_pending_shop = false
	var is_final: bool = _spawner.wave_index >= GameConfig.TOTAL_WAVES
	_shop.open(_spawner.wave_index, is_final)
	if _autoplay:
		call_deferred("_autoplay_shop", is_final)


## 无人值守模式：买得起就买最便宜的装备，然后关闭商店继续。
func _autoplay_shop(is_final: bool) -> void:
	if not _shop.is_open():
		return
	_log_state("商店")
	var cheapest: EquipItem = null
	for item in _shop._offers:
		if cheapest == null or item.price < cheapest.price:
			cheapest = item
	if cheapest != null and RunState.gold >= cheapest.price:
		_shop._on_buy(cheapest)
	# 金币还有富余就投永久强化，避免后期金币溢出无处可花
	while _shop._train_cost() <= RunState.gold and RunState.upgrade_stacks(&"_train") < 12:
		_shop._on_train()
	await get_tree().create_timer(0.2).timeout
	_shop._on_continue(is_final)


## AUTOPLAY 下把关键状态打到 stdout，便于无桌面环境验证。
var _log_timer: float = 0.0
var _first_wave_logged: bool = false


func _log_state(tag: String) -> void:
	if not _autoplay:
		return
	var p := get_tree().get_first_node_in_group("player")
	var hp := 0.0
	var max_hp := 0.0
	if p != null:
		hp = float(p.get("health"))
		max_hp = float(p.get("max_health"))
	var gear: Array[String] = []
	for s in RunState.equip_slots:
		if s != null:
			gear.append(String(s.display_name))
	# 技能与羁绊是构筑主体，日志里一并带上，方便回放一局的成长路径。
	var skill_list: Array[String] = []
	if is_instance_valid(Skills):
		for id in Skills.learned.keys():
			skill_list.append("%s%d" % [String(id), Skills.level_of(id)])
	var bond_list: Array[String] = []
	if is_instance_valid(Bonds):
		for e in Bonds.active_bonds():
			bond_list.append("%s:%d" % [String(e["bond"].display_name), int(e["tier"])])
	var relic_list: Array[String] = []
	if is_instance_valid(Relics):
		for r in Relics.owned:
			relic_list.append(String(r.id))
	print("[STATE] %s wave=%d t=%.1f lv=%d hp=%.0f/%.0f kills=%d gold=%d gear=%s skills=%s relics=%s bonds=%s" % [
		tag, _spawner.wave_index, RunState.survival_time, RunState.level,
		hp, max_hp, RunState.kills, RunState.gold,
		",".join(gear) if gear.size() > 0 else "-",
		",".join(skill_list) if skill_list.size() > 0 else "-",
		",".join(relic_list) if relic_list.size() > 0 else "-",
		",".join(bond_list) if bond_list.size() > 0 else "-"
	])


func _on_shop_closed(is_final: bool) -> void:
	if _run_over:
		return
	if is_final:
		return  # 第 10 波结束进入结算，由 Boss 死亡触发
	if not _spawner.advance_wave():
		return
	_spawner.begin_wave()
	GameEvents.notice.emit("第 %d 波" % _spawner.wave_index)


# ---------------------------------------------------------------- 升级

func _on_level_up(_level: int) -> void:
	Sfx.play(&"levelup")
	_pending_levelups += 1
	call_deferred("_try_open_upgrade")


func _try_open_upgrade() -> void:
	if _run_over or _pending_levelups <= 0:
		return
	if _shop.is_open():
		return
	if _upgrade_panel.is_open():
		return
	_pending_levelups -= 1
	_upgrade_panel.open()
	if _autoplay:
		call_deferred("_autoplay_upgrade")


## 无人值守模式：自动选第一张卡。
func _autoplay_upgrade() -> void:
	if not _upgrade_panel.is_open():
		return
	if _upgrade_panel._views.is_empty():
		return
	_log_state("升级")
	_upgrade_panel._on_card_pressed(_upgrade_panel._views[0])


func _on_upgrade_chosen(upgrade: UpgradeData) -> void:
	RunState.record_upgrade(upgrade.id)
	RunState.damage_mult += upgrade.damage_mult_add
	RunState.fire_rate_mult += upgrade.fire_rate_mult_add
	RunState.projectile_count += upgrade.projectile_count_add
	RunState.crit_chance = clampf(RunState.crit_chance + upgrade.crit_chance_add, 0.0, 1.0)
	RunState.pierce += upgrade.pierce_add
	RunState.max_health_bonus += upgrade.max_health_add
	RunState.regen_per_second += upgrade.regen_add
	RunState.xp_mult += upgrade.xp_mult_add
	RunState.damage_reduction = clampf(RunState.damage_reduction + upgrade.damage_reduction_add, 0.0, 0.8)
	RunState.lifesteal += upgrade.lifesteal_add
	RunState.fire_range_bonus += upgrade.fire_range_add
	RunState.projectile_speed_bonus += upgrade.projectile_speed_add
	RunState.slow_on_hit = clampf(RunState.slow_on_hit + upgrade.slow_on_hit_add, 0.0, 0.7)
	RunState.kill_heal += upgrade.kill_heal_add
	RunState.crit_damage_bonus += upgrade.crit_damage_add
	RunState.armor_pen = clampf(RunState.armor_pen + upgrade.armor_pen_add, 0.0, 0.9)
	RunState.gold_bonus += upgrade.gold_mult_add
	RunState.chain += upgrade.chain_add
	RunState.ricochet = mini(RunState.ricochet + upgrade.ricochet_add, 3)
	RunState.spread_bonus += upgrade.spread_add
	RunState.stat_changed.emit()
	GameEvents.upgrade_applied.emit(upgrade.id, upgrade.title)
	call_deferred("_try_open_upgrade")
	call_deferred("_try_open_shop")


## 技能卡：等级由面板内的 Skills.learn() 增加，这里只做联动。
## 技能标签决定羁绊档位，所以每次学/升级都要重算羁绊加成。
func _on_skill_chosen(skill: SkillData, new_level: int) -> void:
	if skill == null:
		return
	_sync_bonds_from_skills()
	GameEvents.notice.emit("%s Lv.%d" % [skill.display_name, new_level])
	call_deferred("_try_open_upgrade")
	call_deferred("_try_open_shop")


## 把已学技能的标签汇总喂给羁绊系统。
## 只登记「技能」这一来源，道具来源由 Relics 自己维护，双方不会互相覆盖。
func _sync_bonds_from_skills() -> void:
	if not is_instance_valid(Bonds) or not is_instance_valid(Skills):
		return
	Bonds.set_source(&"skills", Skills.all_tags())
	RunState.recompute_bond_bonus(Relics._merged_bonus())


# ---------------------------------------------------------------- 结算

func _on_boss_died() -> void:
	if _run_over:
		return
	_run_over = true
	RunState.end_run()
	_pending_levelups = 0
	_upgrade_panel.close()
	_shop.close()
	_game_over.show_result(RunState.kills, RunState.survival_time, RunState.level, true, _spawner.wave_index)
	_log_state("通关")
	GameEvents.run_won.emit(RunState.kills, RunState.survival_time, RunState.level)


func _on_player_died() -> void:
	if _run_over:
		return
	_run_over = true
	RunState.end_run()
	_pending_levelups = 0
	_upgrade_panel.close()
	_shop.close()
	_game_over.show_result(RunState.kills, RunState.survival_time, RunState.level, false, _spawner.wave_index)
	_log_state("失败")
	GameEvents.run_ended.emit(RunState.kills, RunState.survival_time, RunState.level)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F9:
			_dump_state()
			get_viewport().get_texture().get_image().save_png("F:/Godot/_state.png")
			print("[DUMP] screenshot saved")
			return
		if event.keycode == KEY_F8:
			RunState.add_gold(50)
			print("[DUMP] cheated +50 gold")
			return
	if event.is_action_pressed("ui_accept") and _run_over:
		start_new_run()


## 结算页「返回主菜单」。
func _on_menu_requested() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/game/main_menu.tscn")


func _dump_state() -> void:
	print("[DUMP] gold=", RunState.gold, " hp=", _player.health, "/", _player.max_health)
	print("[DUMP] dmg_mult=", RunState.total_damage_mult(), " fire=", RunState.total_fire_rate_mult(),
		" crit=", RunState.total_crit_chance(), " hp_bonus=", RunState.total_max_health_bonus(),
		" regen=", RunState.total_regen(), " xp=", RunState.total_xp_mult(),
		" dr=", RunState.total_damage_reduction(), " proj=", RunState.total_projectile_count(),
		" pierce=", RunState.total_pierce())
	var names: PackedStringArray = []
	for s in RunState.equip_slots:
		names.append("null" if s == null else s.display_name)
	print("[DUMP] slots=", ", ".join(names))
	print("[DUMP] wave=", _spawner.wave_index, " wave_active=", _spawner.wave_active,
		" shop_open=", _shop.is_open(), " upgrade_open=", _upgrade_panel.is_open())

