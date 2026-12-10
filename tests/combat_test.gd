extends Node
## 战斗数值联动测试：验证装备/升级是否真的改变玩家实际战斗表现（P0-1 验收）。
## 运行：godot_console --headless --path F:\Godot res://tests/combat_test.tscn

var _pass := 0
var _fail := 0
var _player: Player


func _ready() -> void:
	var world := Node2D.new()
	add_child(world)
	_player = load("res://scenes/actors/player.tscn").instantiate()
	world.add_child(_player)
	await get_tree().process_frame

	_test_fire_interval()
	_test_damage_scaling()
	_test_health_scaling()
	_test_reduction()
	_test_pierce_and_multishot()
	_test_fire_range_and_projectile_speed()
	_test_combo_progression()
	await _test_pickup_radius()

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


func _equip(bonus: Dictionary) -> void:
	RunState.equip_slots = [null, null, null, null]
	if not bonus.is_empty():
		var it := EquipItem.new()
		it.display_name = "测试"
		for k in bonus:
			it.set(k, bonus[k])
		RunState.equip_slots[0] = it
	RunState.recompute_equip_bonus()


func _test_fire_interval() -> void:
	print("[射速装备影响开火间隔]")
	RunState.start_run()
	_equip({})
	var base_interval: float = GameConfig.BASE_FIRE_INTERVAL / maxf(RunState.total_fire_rate_mult(), 0.05)
	_equip({"bonus_fire_rate_mult": 0.5})
	var fast_interval: float = GameConfig.BASE_FIRE_INTERVAL / maxf(RunState.total_fire_rate_mult(), 0.05)
	_check(absf(fast_interval - base_interval / 1.5) < 0.001,
		"射速 +50%% → 间隔 %.3fs → %.3fs" % [base_interval, fast_interval])


func _test_damage_scaling() -> void:
	print("[伤害装备影响子弹伤害]")
	RunState.start_run()
	_equip({})
	var d1: float = GameConfig.BASE_WEAPON_DAMAGE * RunState.total_damage_mult()
	_equip({"bonus_damage_mult": 0.3})
	var d2: float = GameConfig.BASE_WEAPON_DAMAGE * RunState.total_damage_mult()
	_check(absf(d2 - d1 * 1.3) < 0.01, "伤害 +30%% → 单发 %.1f → %.1f" % [d1, d2])
	# 升级卡与装备相乘
	RunState.damage_mult = 1.2
	var d3: float = GameConfig.BASE_WEAPON_DAMAGE * RunState.total_damage_mult()
	_check(absf(d3 - d2 * 1.2) < 0.01, "再叠升级卡 +20%% → 单发 %.1f（相乘）" % d3)


func _test_health_scaling() -> void:
	print("[生命装备影响最大生命]")
	RunState.start_run()
	_equip({})
	_player.reset()
	var hp1: float = _player.max_health
	_equip({"bonus_max_health": 40.0})
	_player.reset()
	var hp2: float = _player.max_health
	_check(absf(hp2 - hp1 - 40.0) < 0.01, "生命 +40 → %.0f → %.0f" % [hp1, hp2])
	_check(absf(_player.health - hp2) < 0.01, "重置后满血 = 新最大生命")


func _test_reduction() -> void:
	print("[护甲装备影响受伤]")
	RunState.start_run()
	_equip({})
	_player.reset()
	var before: float = _player.health
	_player.take_damage(20.0)
	var lost1 := before - _player.health
	_equip({"bonus_damage_reduction": 0.3})
	_player.reset()
	before = _player.health
	_player.take_damage(20.0)
	var lost2 := before - _player.health
	_check(absf(lost1 - 20.0) < 0.01, "无护甲受 20 伤扣 20（实扣 %.1f）" % lost1)
	_check(absf(lost2 - 14.0) < 0.01, "30%% 减伤后扣 14（实扣 %.1f）" % lost2)


func _test_pierce_and_multishot() -> void:
	print("[弹道/穿透装备叠加]")
	RunState.start_run()
	_equip({"bonus_projectile_count": 2, "bonus_pierce": 1})
	_check(RunState.total_projectile_count() == 3, "弹道 1+2 = %d" % RunState.total_projectile_count())
	_check(RunState.total_pierce() == 1, "穿透 0+1 = %d" % RunState.total_pierce())
	RunState.projectile_count = 1
	_check(RunState.total_projectile_count() == 3, "升级卡 +1 弹道后 = %d（装备 +2）" % RunState.total_projectile_count())


func _test_fire_range_and_projectile_speed() -> void:
	print("[射程与弹速装备]")
	RunState.start_run()
	_player.reset()
	var world := _player.get_parent()
	var target := Enemy.new()
	target.position = Vector2(_player.position.x, 100.0)
	world.add_child(target)
	target.add_to_group("enemies")
	_player._fire_timer = 0.1
	_player._process(0.2)
	_check(world.get_child_count() == 2 and is_equal_approx(_player._fire_timer, 0.1),
		"射程外停火且冻结开火计时")

	target.position.y = 190.0
	_check(_player._nearest_enemy() == target, "裸装射程边界 y=190 可锁定")

	target.position.y = 100.0
	_equip({"bonus_fire_range": 0.1, "bonus_projectile_speed": 0.15})
	_check(_player._nearest_enemy() == target, "射程 +10% 可在 y=100 锁定")
	_player._process(0.2)
	var bullet := world.get_child(-1) as Projectile
	_check(bullet != null and is_equal_approx(bullet.velocity.length(), 1035.0),
		"弹速 +15% 后生成的子弹为 1035 px/s")
	if bullet != null:
		bullet.queue_free()
	target.queue_free()


func _test_combo_progression() -> void:
	print("[连击倍率]")
	RunState.start_run()
	for i in 4:
		RunState.register_combo()
	_check(RunState.combo == 4 and is_equal_approx(RunState.combo_damage_mult(), 1.0),
		"前 4 连击不额外加伤")
	RunState.register_combo()
	_check(is_equal_approx(RunState.combo_damage_mult(), 1.1), "第 5 连击增加 10% 伤害")
	for i in 20:
		RunState.register_combo()
	_check(RunState.combo == 25 and is_equal_approx(RunState.combo_damage_mult(), 1.5),
		"25 连击达到 50% 加伤上限")
	RunState.tick_combo(GameConfig.COMBO_WINDOW)
	_check(RunState.combo == 0 and is_equal_approx(RunState.combo_damage_mult(), 1.0),
		"连击窗口结束后倍率复位")


func _test_pickup_radius() -> void:
	print("[拾取范围装备]")
	RunState.start_run()
	_player.reset()
	var pickup := GoldPickup.new()
	var start := _player.position - Vector2(0, 470.0)
	pickup.setup(2, start)
	_player.get_parent().add_child(pickup)
	pickup._process(GameConfig.GOLD_MAGNET_DELAY - 0.01)
	_check(pickup.position == start, "拾取延时内金币停留")
	pickup._process(0.02)
	_check(is_equal_approx(pickup.position.y - start.y, 4.4), "裸装金币以 220 px/s 漂移")
	_equip({"bonus_pickup": 0.1875})
	var before := pickup.position.y
	pickup._process(0.02)
	_check(is_equal_approx(pickup.position.y - before, 28.0), "拾取 +19% 时金币以 1400 px/s 飞行")
	pickup._process(1.0)
	pickup._process(0.01)
	_check(RunState.gold == 2 and pickup.is_queued_for_deletion(), "飞到身边后金币到账")

	RunState.gold_mult = 1.3
	var boosted := GoldPickup.new()
	boosted.setup(2, _player.position)
	_player.get_parent().add_child(boosted)
	await get_tree().process_frame
	boosted._process(0.01)
	await get_tree().process_frame
	var gained := RunState.gold - 2
	_check(gained == 3,
		"局外金币倍率只应用一次（掉落 2 金，实得 %d）" % gained)
