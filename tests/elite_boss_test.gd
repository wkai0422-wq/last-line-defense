extends Node
## 精英 / Boss 测试：验证血量、体型、金币、通关信号。
## 运行：godot_console --headless --path F:\Godot res://tests/elite_boss_test.tscn

var _pass := 0
var _fail := 0
var _spawner: EnemySpawner
var _player: Player
var _world: Node2D


func _ready() -> void:
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)
	_player = load("res://scenes/actors/player.tscn").instantiate() as Player
	_world.add_child(_player)
	_spawner = EnemySpawner.new()
	_world.add_child(_spawner)
	_spawner.set_process(false)
	RunState.start_run()
	await get_tree().process_frame

	await _test_affixes()
	await _test_elite()
	await _test_boss_death()
	_world.queue_free()
	await get_tree().process_frame

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _find_enemy(kind: int) -> Enemy:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.kind == kind:
			return e
	return null


func _test_affixes() -> void:
	print("[精英词缀]")
	var plain := Enemy.new()
	plain.setup(100.0, 100.0, 10.0, 1, 1, Enemy.Kind.ELITE,
		EnemyKindDef.Archetype.GRUNT, Enemy.Affix.NONE)
	var hasty := Enemy.new()
	hasty.setup(100.0, 100.0, 10.0, 1, 1, Enemy.Kind.ELITE,
		EnemyKindDef.Archetype.GRUNT, Enemy.Affix.HASTY)
	_check(is_equal_approx(hasty.speed, plain.speed * Enemy.AFFIX_SPEED_MULT),
		"迅捷词缀提高精英移速")
	_check(hasty.display_name() == "迅捷精英" and hasty.affix_notice().contains("移速"),
		"迅捷词缀显示名称与战斗提示")

	var hardened := Enemy.new()
	hardened.setup(100.0, 100.0, 10.0, 1, 1, Enemy.Kind.ELITE,
		EnemyKindDef.Archetype.GRUNT, Enemy.Affix.HARDENED)
	var before := hardened.health
	hardened.take_damage(10.0)
	var expected_damage := 10.0 * (1.0 - hardened.armor)
	_check(hardened.armor >= Enemy.AFFIX_ARMOR and is_equal_approx(before - hardened.health, expected_damage),
		"坚甲词缀将伤害降低 22%")

	var vampiric := Enemy.new()
	vampiric.setup(100.0, 100.0, 10.0, 1, 1, Enemy.Kind.ELITE,
		EnemyKindDef.Archetype.GRUNT, Enemy.Affix.VAMPIRIC)
	_world.add_child(vampiric)
	vampiric.position = _player.position
	vampiric.take_damage(50.0)
	before = vampiric.health
	vampiric._check_player_contact()
	_check(vampiric.health > before, "嗜血词缀接触防线时恢复生命")
	vampiric.queue_free()
	_player.reset()

	var splitter := Enemy.new()
	splitter.setup(100.0, 100.0, 10.0, 1, 1, Enemy.Kind.ELITE,
		EnemyKindDef.Archetype.GRUNT, Enemy.Affix.SPLITTING)
	_world.add_child(splitter)
	splitter.add_to_group("enemies")
	var kills_before := RunState.kills
	splitter.take_damage(200.0)
	await get_tree().process_frame
	var children := get_tree().get_nodes_in_group("enemies")
	_check(children.size() == Enemy.AFFIX_SPLIT_COUNT, "分裂词缀死亡后生成两只无奖励杂兵")
	_check(RunState.kills == kills_before + 1, "单次击杀只增加一次击杀计数")
	for child in children:
		child.queue_free()
	await get_tree().process_frame
	plain.free()
	hasty.free()
	hardened.free()


func _test_elite() -> void:
	print("[第 5 波精英]")
	_spawner.reset()
	_spawner.wave_index = GameConfig.ELITE_WAVE
	_spawner.begin_wave()
	_spawner._process(9.99)
	_check(_find_enemy(Enemy.Kind.ELITE) == null, "精英在 10 秒前未出现")
	_spawner._process(0.01)
	var elite := _find_enemy(Enemy.Kind.ELITE)
	_check(elite != null, "精英在第 10 秒出现")
	if elite == null:
		return
	# 精英数值由「本波普通怪数值 × 精英倍率」推导，不写死数字，
	# 这样调整 ENEMY_* 成长常量时测试不会假失败。
	var elite_wave_hp := GameConfig.ENEMY_BASE_HEALTH + (GameConfig.ELITE_WAVE - 1) * GameConfig.ENEMY_HEALTH_GROWTH
	var elite_wave_speed := GameConfig.ENEMY_BASE_SPEED + (GameConfig.ELITE_WAVE - 1) * GameConfig.ENEMY_SPEED_GROWTH
	var elite_wave_dmg := GameConfig.ENEMY_BASE_DAMAGE + (GameConfig.ELITE_WAVE - 1) * GameConfig.ENEMY_DAMAGE_GROWTH
	_check(elite.max_health > elite_wave_hp * 2.0,
		"精英血量 %.0f 明显高于本波普通怪 %.0f" % [elite.max_health, elite_wave_hp])
	var affix_speed_mult := Enemy.AFFIX_SPEED_MULT if elite.affix == Enemy.Affix.HASTY else 1.0
	_check(is_equal_approx(elite.speed, elite_wave_speed * GameConfig.ELITE_SPEED_MULT * affix_speed_mult),
		"精英移速 = 本波速度 %.1f × %.1f = %.1f（实得 %.1f）" % [
			elite_wave_speed, GameConfig.ELITE_SPEED_MULT,
		elite_wave_speed * GameConfig.ELITE_SPEED_MULT * affix_speed_mult, elite.speed])
	_check(is_equal_approx(elite.touch_damage, elite_wave_dmg * GameConfig.ELITE_DAMAGE_MULT),
		"精英接触伤害 = 本波伤害 %.1f × %.1f（实得 %.1f）" % [
			elite_wave_dmg, GameConfig.ELITE_DAMAGE_MULT, elite.touch_damage])
	_check(absf(elite.body_radius - 26.0 * GameConfig.ELITE_SIZE_MULT) < 0.01,
		"精英体型 %.1f（普通 26）" % elite.body_radius)
	_check(elite.affix != Enemy.Affix.NONE and elite.display_name().ends_with("精英"),
		"精英获得词缀名称 %s" % elite.display_name())
	elite.take_damage(elite.max_health + 1.0)
	await get_tree().process_frame
	# 金币掉落物需要时间飞向玩家，这里检查确实产生了掉落物
	var drops := get_tree().get_nodes_in_group("gold_pickups")
	_check(drops.size() > 0, "精英死亡掉落金币（%d 个掉落物）" % drops.size())
	if drops.size() > 0:
		_check((drops[0] as GoldPickup).value == GameConfig.GOLD_ELITE,
			"掉落价值 = %d" % GameConfig.GOLD_ELITE)


func _test_boss_death() -> void:
	print("[第 10 波 Boss]")
	_spawner.reset()
	_spawner.wave_index = GameConfig.BOSS_WAVE
	_spawner.spawn_special(Enemy.Kind.BOSS)
	var boss := _find_enemy(Enemy.Kind.BOSS)
	_check(boss != null, "Boss 已刷出")
	if boss == null:
		return
	_check(boss.max_health > 3000.0, "Boss 血量 %.0f 远超精英" % boss.max_health)
	var boss_wave_speed := GameConfig.ENEMY_BASE_SPEED + (GameConfig.BOSS_WAVE - 1) * GameConfig.ENEMY_SPEED_GROWTH
	var boss_wave_dmg := GameConfig.ENEMY_BASE_DAMAGE + (GameConfig.BOSS_WAVE - 1) * GameConfig.ENEMY_DAMAGE_GROWTH
	_check(is_equal_approx(boss.speed, boss_wave_speed * GameConfig.BOSS_SPEED_MULT),
		"Boss 移速 = 本波速度 %.1f × %.2f（实得 %.2f）" % [
			boss_wave_speed, GameConfig.BOSS_SPEED_MULT, boss.speed])
	_check(is_equal_approx(boss.touch_damage, boss_wave_dmg * GameConfig.BOSS_DAMAGE_MULT),
		"Boss 接触伤害 = 本波伤害 %.1f × %.1f（实得 %.1f）" % [
			boss_wave_dmg, GameConfig.BOSS_DAMAGE_MULT, boss.touch_damage])
	_check(absf(boss.body_radius - 26.0 * GameConfig.BOSS_SIZE_MULT) < 0.01, "Boss 体型 %.1f" % boss.body_radius)

	var got_boss_died := [false]
	var cb := func(): got_boss_died[0] = true
	GameEvents.boss_died.connect(cb)
	# 击杀前先记下血量，节点释放后不能再访问
	var boss_hp: float = boss.max_health
	boss.take_damage(boss_hp * 2.0)
	await get_tree().process_frame
	GameEvents.boss_died.disconnect(cb)
	_check(got_boss_died[0], "Boss 死亡发出 boss_died 信号（触发通关）")

	# 估算击杀耗时：区分裸装与「第 10 波应有成长」
	var boss_hp_est: float = boss_hp
	var dps_base: float = GameConfig.BASE_WEAPON_DAMAGE / GameConfig.BASE_FIRE_INTERVAL
	# 第 10 波典型成长：约 5 层伤害卡(×2.0) + 4 层射速卡(×1.72) + 3 件装备(伤害×1.3, 射速×1.3)
	var dps_grown: float = dps_base * 2.0 * 1.72 * 1.3 * 1.3
	print("    参考：裸装 DPS %.1f → 击杀需 %.0fs；第10波成长后 DPS %.0f → 击杀需 %.0fs（目标 40-70s）"
		% [dps_base, boss_hp_est / dps_base, dps_grown, boss_hp_est / dps_grown])
	var secs_grown: float = boss_hp_est / dps_grown
	_check(secs_grown >= 30.0 and secs_grown <= 90.0,
		"成长装玩家打 Boss %.0fs，落在 30-90s 容错区间" % secs_grown)
