extends Node
## v3 交付验收中可自动验证的 UI、清场、快怪和重开状态。

var _pass := 0
var _fail := 0


func _ready() -> void:
	await get_tree().process_frame
	_test_hud_gold()
	_test_gameover_cards()
	await _test_wave_cleanup()
	await _test_fast_enemy()
	await _test_boss_runtime()
	_test_restart_reset()

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(condition: bool, label: String) -> void:
	if condition:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _test_hud_gold() -> void:
	print("[HUD 金币]")
	RunState.start_run()
	var hud := HUD.new()
	add_child(hud)
	RunState.add_gold(37)
	_check(hud._gold_label.text == "金币 37", "HUD 显示金币 37")
	_check(hud._gold_label.get_theme_color("font_color") == Color(1.0, 0.84, 0.35),
		"HUD 金币使用指定金色")
	hud.queue_free()


func _test_gameover_cards() -> void:
	print("[结算强化卡]")
	RunState.start_run()
	RunState.record_upgrade(&"damage")
	RunState.record_upgrade(&"damage")
	RunState.record_upgrade(&"armor")
	var gameover := GameOver.new()
	add_child(gameover)
	gameover.show_result(12, 75.0, 4, true, 10)
	_check("强化：damage×2、armor×1" in gameover._stats_label.text, "结算显示强化 id 和层数")
	gameover.queue_free()


func _test_wave_cleanup() -> void:
	print("[波末清场]")
	var main := load("res://scenes/game/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main.set_process(false)
	var world: Node2D = main._world

	var normal := Enemy.new()
	main._spawner.add_child(normal)
	normal.add_to_group("enemies")
	var elite := Enemy.new()
	main._spawner.add_child(elite)
	elite.setup(400.0, 56.0, 28.0, 5, 5, Enemy.Kind.ELITE)
	elite.add_to_group("enemies")
	var bullet := Projectile.new()
	world.add_child(bullet)
	var gold := GoldPickup.new()
	world.add_child(gold)

	main._clear_remaining_enemies()
	_check(normal.is_queued_for_deletion(), "普通怪被清除")
	_check(not elite.is_queued_for_deletion(), "精英保留")
	_check(bullet.is_queued_for_deletion(), "飞行中的子弹被清除")
	_check(not gold.is_queued_for_deletion(), "地上的金币保留")
	main.queue_free()


func _test_fast_enemy() -> void:
	print("[快速怪]")
	var spawner := EnemySpawner.new()
	add_child(spawner)
	await get_tree().process_frame
	spawner.wave_index = 4
	spawner._rng.seed = 1
	var found: Enemy = null
	for i in 200:
		spawner.spawn_one()
		for child in spawner.get_children():
			var enemy := child as Enemy
			if enemy != null and enemy.kind == Enemy.Kind.FAST:
				found = enemy
				break
		if found != null:
			break
	_check(found != null, "第 4 波可生成快速怪")
	if found != null:
		var def := found.kind_def()
		# 第 4 波基准数值由 GameConfig 推导，避免调整成长曲线后测试假失败。
		var w := 4
		var base_hp := GameConfig.ENEMY_BASE_HEALTH + (w - 1) * GameConfig.ENEMY_HEALTH_GROWTH
		var base_speed := GameConfig.ENEMY_BASE_SPEED + (w - 1) * GameConfig.ENEMY_SPEED_GROWTH
		_check(is_equal_approx(found.max_health,
			base_hp * def.health_mult * GameConfig.FAST_ENEMY_HP_MULT),
			"快速怪血量叠乘档位与原型倍率")
		_check(is_equal_approx(found.speed,
			base_speed * def.speed_mult * GameConfig.FAST_ENEMY_SPEED_MULT),
			"快速怪速度叠乘档位与原型倍率（期望 %.1f，实得 %.1f）" % [
				base_speed * def.speed_mult * GameConfig.FAST_ENEMY_SPEED_MULT, found.speed])
		_check(is_equal_approx(found.body_radius, 26.0 * def.size_mult * 0.9),
			"快速怪体型叠乘原型与档位倍率")
		_check(found._base_color() == Color(0.20, 0.83, 0.69), "快速怪为青绿色")
	spawner.queue_free()


func _test_boss_runtime() -> void:
	print("[第 10 波 Boss 运行态]")
	RunState.start_run()
	var main := load("res://scenes/game/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main.set_process(false)

	main._spawner.wave_index = GameConfig.BOSS_WAVE
	main._spawner.begin_wave()
	main._spawner._process(1.99)
	var boss := _find_boss()
	_check(boss == null, "Boss 在 2 秒前未出现")
	main._spawner._process(0.01)
	boss = _find_boss()
	_check(boss != null, "Boss 在第 2 秒进入 enemies 组")
	if boss == null:
		main.queue_free()
		return

	var y_before: float = boss.position.y
	boss._process(1.0)
	_check(boss.position.y > y_before, "Boss 在运行态中持续下压")

	boss.position = Vector2(main._player.position.x, main._player.position.y - 500.0)
	main._player._process(0.56)
	var projectile: Projectile = null
	for child in main._world.get_children():
		if child is Projectile:
			projectile = child
			break
	_check(projectile != null, "射程内的 Boss 会成为自动锁敌目标并触发开火")
	if projectile != null:
		var hp_before: float = boss.health
		projectile.position = boss.position
		projectile._check_hits()
		_check(boss.health < hp_before, "玩家子弹命中运行态 Boss 并扣血")

	main._spawner._process(60.0)
	_check(main._spawner.wave_active, "Boss 波超过 30 秒仍保持战斗状态")
	main.queue_free()


func _find_boss() -> Enemy:
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy != null and enemy.kind == Enemy.Kind.BOSS:
			return enemy
	return null


func _test_restart_reset() -> void:
	print("[再来一局状态]")
	RunState.start_run()
	RunState.add_gold(99)
	RunState.record_upgrade(&"damage")
	RunState.equip_slots[0] = EquipItem.new()
	RunState.start_run()
	_check(RunState.gold == 0, "金币归零")
	_check(RunState.equip_slots.all(func(item): return item == null), "装备槽清空")
	_check(RunState.taken_upgrades.is_empty(), "升级卡清空")
	_check(RunState.level == 1 and is_zero_approx(RunState.survival_time), "等级和计时重置")
