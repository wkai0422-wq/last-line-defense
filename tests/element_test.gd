extends Node
## 元素 / 射程 / 散射 / 反弹 四套新机制的单元测试。
## 运行：godot_console --headless --path F:\Godot res://tests/element_test.tscn

var _pass := 0
var _fail := 0


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_test_element_table()
	_test_element_multiplier()
	_test_character_range()
	_test_projectile_range_limit()
	_test_ricochet()
	_test_spread()
	_test_enemy_element()
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) <= eps


func _test_element_table() -> void:
	print("[元素克制表]")
	# 环状克制：火→自然→雷→冰→火
	_check(Element.multiplier(Element.Type.FIRE, Element.Type.NATURE) > 1.0, "火克自然")
	_check(Element.multiplier(Element.Type.NATURE, Element.Type.LIGHTNING) > 1.0, "自然克雷")
	_check(Element.multiplier(Element.Type.LIGHTNING, Element.Type.ICE) > 1.0, "雷克冰")
	_check(Element.multiplier(Element.Type.ICE, Element.Type.FIRE) > 1.0, "冰克火")
	_check(Element.multiplier(Element.Type.HOLY, Element.Type.DARK) > 1.0, "圣克暗")
	_check(Element.multiplier(Element.Type.DARK, Element.Type.HOLY) > 1.0, "暗克圣")
	# 克制倍率
	_check(_near(Element.multiplier(Element.Type.FIRE, Element.Type.NATURE), Element.WEAK_MULT),
		"克制倍率 = %.1f" % Element.WEAK_MULT)
	_check(_near(Element.multiplier(Element.Type.FIRE, Element.Type.DARK), 1.0), "无关系 = 1.0")
	_check(_near(Element.multiplier(Element.Type.NONE, Element.Type.FIRE), 1.0), "无属性攻击 = 1.0")
	_check(_near(Element.multiplier(Element.Type.FIRE, Element.Type.NONE), 1.0), "无属性目标 = 1.0")
	# 被克制
	_check(_near(Element.multiplier(Element.Type.NATURE, Element.Type.FIRE), Element.RESIST_MULT),
		"被克制倍率 = %.1f" % Element.RESIST_MULT)


func _test_element_multiplier() -> void:
	print("[RunState 元素倍率]")
	RunState.start_run()
	RunState.character_element = Element.Type.FIRE
	_check(_near(RunState.element_multiplier(Element.Type.NATURE), Element.WEAK_MULT),
		"玩家火属性打自然敌人 = %.1f" % Element.WEAK_MULT)
	_check(_near(RunState.element_multiplier(Element.Type.DARK), 1.0), "打无关系敌人 = 1.0")
	RunState.element_damage_bonus[Element.Type.FIRE] = 0.2
	_check(_near(RunState.element_multiplier(Element.Type.NATURE), Element.WEAK_MULT * 1.2),
		"元素伤害加成参与结算")
	RunState.element_damage_bonus.clear()


func _test_character_range() -> void:
	print("[角色射程差异]")
	var pool := CharacterPool.new()
	pool.load_from_dir("res://resources/characters")
	var blade := pool.get_by_id(&"blade")
	var arcanist := pool.get_by_id(&"arcanist")
	var guardian := pool.get_by_id(&"guardian")
	_check(blade != null and arcanist != null and guardian != null, "三个角色均加载成功")
	if blade == null or arcanist == null or guardian == null:
		return

	# 断刃近战、秘术师远程、铁壁居中
	_check(blade.start_fire_range_mult < guardian.start_fire_range_mult,
		"断刃射程 < 铁壁射程 (%.2f < %.2f)" % [blade.start_fire_range_mult, guardian.start_fire_range_mult])
	_check(guardian.start_fire_range_mult < arcanist.start_fire_range_mult,
		"铁壁射程 < 秘术师射程 (%.2f < %.2f)" % [guardian.start_fire_range_mult, arcanist.start_fire_range_mult])

	RunState.start_run()
	arcanist.apply_to_run(RunState)
	var arc_range := GameConfig.BASE_FIRE_RANGE * RunState.total_fire_range_mult()
	_check(_near(arc_range, GameConfig.BASE_FIRE_RANGE * 1.35),
		"秘术师有效射程 = %.0f" % arc_range)
	_check(RunState.character_element == Element.Type.ICE, "秘术师元素 = 冰")

	RunState.start_run()
	blade.apply_to_run(RunState)
	var blade_range := GameConfig.BASE_FIRE_RANGE * RunState.total_fire_range_mult()
	_check(_near(blade_range, GameConfig.BASE_FIRE_RANGE * 0.55),
		"断刃有效射程 = %.0f" % blade_range)
	_check(RunState.character_element == Element.Type.PHYSICAL, "断刃元素 = 物理")
	_check(blade_range < arc_range, "断刃射程短于秘术师")


func _test_projectile_range_limit() -> void:
	print("[子弹射程限制]")
	RunState.start_run()
	var p := Projectile.new()
	p.setup(Vector2.UP, 1000.0, 10.0, false, 0, 0, 0, Element.Type.NONE, 300.0)
	p.position = Vector2(360, 600)
	_check(_near(p._max_distance, 300.0), "射程被写入 %.0f" % p._max_distance)
	add_child(p)
	# 手动驱动 _process，避免依赖引擎帧时序（headless 下 await 行为不稳定）。
	var alive_after_short := true
	for i in 12:
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			break
		p._process(1.0 / 60.0)
	if is_instance_valid(p) and not p.is_queued_for_deletion():
		alive_after_short = p._travelled < p._max_distance
	_check(alive_after_short, "射程内仍存活（已飞 %.0f / %.0f）" % [p._travelled, p._max_distance] if is_instance_valid(p) else "射程内仍存活")
	# 继续飞到超出射程
	for i in 40:
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			break
		p._process(1.0 / 60.0)
	_check(not is_instance_valid(p) or p.is_queued_for_deletion(), "子弹超出射程后消失")


func _test_ricochet() -> void:
	print("[反弹机制]")
	RunState.start_run()
	var p := Projectile.new()
	p.setup(Vector2.UP, 1000.0, 100.0, false, 0, 0, 1, Element.Type.NONE, 300.0)
	p.position = Vector2(360, 600)
	add_child(p)
	_check(p.velocity.y < 0.0, "初始向上飞行")
	var rico_done := false
	for i in 60:
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			break
		p._process(1.0 / 60.0)
		if p.ricochet_left == 0 and p.velocity.y > 0.0:
			rico_done = true
			break
	_check(rico_done, "到达射程边缘后折返")
	if rico_done:
		_check(p.damage < 100.0, "反弹后伤害衰减到 %.1f" % p.damage)
	if is_instance_valid(p):
		p.queue_free()

	# 反弹次数上限
	RunState.start_run()
	RunState.ricochet = 5
	_check(RunState.total_ricochet() == 3, "反弹次数被钳到 3（实得 %d）" % RunState.total_ricochet())


func _test_spread() -> void:
	print("[散射机制]")
	RunState.start_run()
	_check(_near(RunState.total_spread(), 0.0), "裸装无额外散射")
	RunState.spread_bonus = 0.314
	_check(_near(RunState.total_spread(), 0.314), "散射加成 %.3f 弧度" % RunState.total_spread())
	# 散射只影响张角，不影响单发伤害
	_check(RunState.total_damage_mult() == 1.0, "散射不影响伤害倍率")


func _test_enemy_element() -> void:
	print("[敌人元素分配]")
	var cases := [
		[Enemy.Kind.NORMAL, EnemyKindDef.Archetype.GRUNT, Element.Type.NONE],
		[Enemy.Kind.NORMAL, EnemyKindDef.Archetype.RUNNER, Element.Type.LIGHTNING],
		[Enemy.Kind.NORMAL, EnemyKindDef.Archetype.BRUTE, Element.Type.PHYSICAL],
		[Enemy.Kind.NORMAL, EnemyKindDef.Archetype.SHOOTER, Element.Type.POISON],
		[Enemy.Kind.NORMAL, EnemyKindDef.Archetype.SPLITTER, Element.Type.NATURE],
		[Enemy.Kind.ELITE, EnemyKindDef.Archetype.GRUNT, Element.Type.FIRE],
		[Enemy.Kind.BOSS, EnemyKindDef.Archetype.GRUNT, Element.Type.VOID],
	]
	for c in cases:
		var e := Enemy.new()
		e.setup(100.0, 50.0, 8.0, 1, 1, c[0], c[1])
		_check(e.element() == c[2], "kind=%d archetype=%d 元素 = %s" % [c[0], c[1], Element.name_of(e.element())])
		e.free()
