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
## 本局是否走首局引导（只影响第 1 波与首店）。
var _guided_active: bool = false
## 首选前的连发间隔基线，用于判定「疾射」是否真的让间隔变短。
var _last_fire_interval: float = -1.0
var _demo_baseline_interval: float = -1.0
## 结算页「换角色」选定的角色，覆盖引导局的默认铁壁。
var _character_override: StringName = &""
## 重开锁：双击「再来一局」只允许建立一局。
var _restart_lock: bool = false
var _character_select: CanvasLayer = null
## 调试：设 true 时商店/升级自动选择后关闭，用于无人值守跑完整局（环境变量 AUTOPLAY=1）
var _autoplay: bool = OS.get_environment("AUTOPLAY") == "1"


func _ready() -> void:
	get_tree().paused = false
	_player.died.connect(_on_player_died)
	_upgrade_panel.upgrade_chosen.connect(_on_upgrade_chosen)
	_upgrade_panel.skill_chosen.connect(_on_skill_chosen)
	_shop.shop_closed.connect(_on_shop_closed)
	_game_over.restart_requested.connect(start_new_run)
	_game_over.change_character_requested.connect(_on_change_character)
	_game_over.menu_requested.connect(_on_menu_requested)
	RunState.level_up.connect(_on_level_up)
	ScreenFx.attach_target(_world)
	GameEvents.wave_cleared.connect(_on_wave_cleared)
	GameEvents.wave_started.connect(_on_wave_started)
	GameEvents.boss_died.connect(_on_boss_died)
	GameEvents.weapon_fired.connect(_on_weapon_fired)
	GameEvents.projectile_pierced.connect(_on_projectile_pierced)
	start_new_run()


func start_new_run() -> void:
	# 重开锁：一次输入只建立一局，双击 / 连点 / 键鼠组合都只生效一次。
	if _restart_lock:
		return
	_restart_lock = true
	Engine.time_scale = 1.0
	call_deferred("_release_restart_lock")
	_run_over = false
	_wave_pending_shop = false
	_pending_levelups = 0
	_guided_active = _resolve_guided()
	RunState.guided = _guided_active
	_spawner.guided = _guided_active
	_upgrade_panel.guided_first_pick = false
	_last_fire_interval = -1.0
	_demo_baseline_interval = -1.0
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


## 判定本局是否走首局引导。
## 结算页「换角色」选定的角色优先级最高：玩家已经主动选过角色，就不再套引导。
func _resolve_guided() -> bool:
	if _character_override != &"":
		RunState.pending_character_id = _character_override
		_character_override = &""
		return false
	var save := get_node_or_null("/root/Save")
	if save == null or not save.has_method(&"is_first_run_guided"):
		return false
	if not bool(save.call(&"is_first_run_guided")):
		return false
	RunState.pending_character_id = GameConfig.FIRST_RUN_CHARACTER_ID
	return true


## 新局建立完成后解除重开锁：同一帧内的第二次输入已经被丢弃。
func _release_restart_lock() -> void:
	_restart_lock = false


## 进入第 2 波即代表引导走完：该局后续回归常规刷怪与抽牌。
func _on_wave_started(wave_index: int) -> void:
	if wave_index < 2 or not _guided_active:
		return
	_guided_active = false
	RunState.guided = false
	_spawner.guided = false
	_upgrade_panel.guided_first_pick = false


## 战果观察窗：只在首选后的若干战斗秒内、且提示尚未出现过时有效。
func _demo_window_open() -> bool:
	if not _guided_active or RunState.guided_demo_id == &"":
		return false
	if RunState.guided_demo_shown:
		return false
	return RunState.survival_time <= RunState.guided_demo_deadline


## 「并射」战果：同一次发射出去的弹数；「疾射」战果：连续两次发射的间隔变短。
func _on_weapon_fired(bullet_count: int, interval: float) -> void:
	if interval > 0.0:
		_last_fire_interval = interval
	if not _demo_window_open():
		return
	if RunState.guided_demo_id == &"multishot" and bullet_count >= 2:
		RunState.guided_demo_shown = true
		GameEvents.notice.emit("分裂弹：一轮 %d 发" % bullet_count)
		return
	if RunState.guided_demo_id == &"fire_rate" and _demo_baseline_interval > 0.0 and interval > 0.0:
		if interval <= _demo_baseline_interval * 0.9:
			RunState.guided_demo_shown = true
			GameEvents.notice.emit("急速扳机：连发间隔 %.2fs → %.2fs" % [_demo_baseline_interval, interval])


## 「贯穿」战果：同一发子弹在多个敌人身上生效。
func _on_projectile_pierced(hit_count: int, _position: Vector2) -> void:
	if not _demo_window_open():
		return
	if RunState.guided_demo_id != &"pierce" or hit_count < 2:
		return
	RunState.guided_demo_shown = true
	GameEvents.notice.emit("穿甲弹：一弹贯穿 %d 个敌人" % hit_count)


## 结算页「换角色」：复用现有角色选择面板，并允许取消回战报。
func _on_change_character() -> void:
	if _character_select == null or not is_instance_valid(_character_select):
		_character_select = CharacterSelect.new()
		add_child(_character_select)
		_character_select.character_chosen.connect(_on_character_selected)
		if _character_select.has_signal(&"cancelled"):
			_character_select.cancelled.connect(_on_character_cancelled)
	_character_select.allow_cancel = true
	_game_over.hide()
	_character_select.open()


func _on_character_selected(character_id: StringName) -> void:
	_character_override = character_id
	start_new_run()


## 取消换角色：战报原样回到屏幕上，结果与奖励都不重算。
func _on_character_cancelled() -> void:
	_game_over.show()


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
		RunState.tick_combo(delta)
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
	# 波末先把排队中的升级依次消化掉，再开商店：引导首波里首卡之后的升级都排在这里。
	call_deferred("_try_open_upgrade")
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
	# 开店前把场上还没吸到的金币结清：首店的余额必须是玩家这一波真正赚到的钱，
	# 否则「差 1 金买不起」会变成玩家无法理解的结果。
	GoldPickup.settle_all(get_tree())
	if _guided_active and RunState.guided_first_pick_done:
		_shop.open_guided(_spawner.wave_index, RunState.guided_first_pick_id, is_final)
	else:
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
	# 引导局的第一波第一次升级固定走三张指定卡，让「选什么」和「屏幕上发生什么」一一对应。
	var guided_pick: bool = _guided_active \
		and _spawner.wave_index == 1 \
		and not RunState.guided_first_pick_done
	# 首卡之后的升级先排队，等波末再依次选：战斗中反复弹窗会打断战果观察。
	if _guided_active and _spawner.wave_index == 1 and not guided_pick and _spawner.wave_active:
		return
	_pending_levelups -= 1
	_upgrade_panel.guided_first_pick = guided_pick
	if guided_pick:
		RunState.guided_first_pick_shown = true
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
	# 战果对照的基线必须在加成生效前取：疾射要比的是「选之前」的连发间隔。
	_demo_baseline_interval = _last_fire_interval
	var guided_pick: bool = _guided_active \
		and _spawner.wave_index == 1 \
		and not RunState.guided_first_pick_done
	if guided_pick:
		_begin_guided_demo(upgrade.id)
	RunState.record_upgrade(upgrade.id)
	RunState.damage_mult += upgrade.damage_mult_add
	RunState.fire_rate_mult += upgrade.fire_rate_mult_add
	RunState.projectile_count += upgrade.projectile_count_add
	RunState.crit_chance = minf(RunState.crit_chance + upgrade.crit_chance_add, 1.0)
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


## 首选落袋：记下这一手是什么，摆一组对齐的和一组横向分开的杂兵，
## 并开一个观察窗——战果提示只在这个窗口里由真实战斗事件触发。
func _begin_guided_demo(pick_id: StringName) -> void:
	RunState.guided_first_pick_done = true
	RunState.guided_first_pick_id = pick_id
	RunState.guided_demo_id = pick_id
	RunState.guided_demo_shown = false
	RunState.guided_demo_deadline = RunState.survival_time + GameConfig.GUIDED_DEMO_SECONDS
	if is_instance_valid(_spawner):
		_spawner.spawn_demo_groups()
	GameEvents.notice.emit("已装备「%s」" % _upgrade_title(pick_id))


func _upgrade_title(upgrade_id: StringName) -> String:
	for up in _upgrade_panel._upgrade_pool.all():
		if up.id == upgrade_id:
			return up.title
	return String(upgrade_id)


## 技能卡：等级由面板内的 Skills.learn() 增加，这里只做联动。
## 技能标签决定羁绊档位，所以每次学/升级都要重算羁绊加成。
func _on_skill_chosen(skill: SkillData, new_level: int) -> void:
	if skill == null:
		return
	_apply_skill_stat_bonus(skill)
	_sync_bonds_from_skills()
	GameEvents.notice.emit("%s Lv.%d" % [skill.display_name, new_level])
	call_deferred("_try_open_upgrade")
	call_deferred("_try_open_shop")


## 被动技能的每级属性加成与少数技能的负面代价在这里写入 RunState。
func _apply_skill_stat_bonus(skill: SkillData) -> void:
	if skill.is_passive and skill.stat_bonus_key != &"" and skill.stat_bonus_per_level != 0.0:
		var delta := skill.stat_bonus_per_level
		match skill.stat_bonus_key:
			&"damage_mult":
				RunState.damage_mult += delta
			&"fire_rate_mult":
				RunState.fire_rate_mult += delta
			&"crit_chance":
				RunState.crit_chance = minf(RunState.crit_chance + delta, 1.0)
			&"crit_mult":
				RunState.crit_mult += delta
			&"max_health":
				RunState.max_health_bonus += delta
			&"regen_per_second":
				RunState.regen_per_second += delta
			&"damage_reduction":
				RunState.damage_reduction = clampf(RunState.damage_reduction + delta, 0.0, 0.8)
			&"pierce":
				RunState.pierce += int(round(delta))
			&"projectile_count":
				RunState.projectile_count += int(round(delta))
			&"fire_range":
				RunState.fire_range_bonus += delta
			&"projectile_speed":
				RunState.projectile_speed_bonus += delta
			&"lifesteal":
				RunState.lifesteal += delta
	match skill.id:
		&"body_blood_rage":
			RunState.max_health_bonus -= 8.0
		&"body_golden_bell":
			RunState.fire_rate_mult = maxf(0.25, RunState.fire_rate_mult - 0.06)
		&"summon_spirit":
			RunState.max_health_bonus -= GameConfig.PLAYER_MAX_HEALTH * 0.05
	RunState.stat_changed.emit()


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
	Engine.time_scale = 1.0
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

