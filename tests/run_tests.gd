extends SceneTree
## 逻辑层自动化测试：直接驱动 RunState / EquipPool / UpgradePool，验证核心数值与流程。
## 运行：godot_console --headless --path F:\Godot --script res://tests/run_tests.gd
## 注意：--script 模式不会加载 project.godot 的 autoload，这里手动把三个单例挂到 root。

var _pass := 0
var _fail := 0


func _init() -> void:
	var gc = load("res://scripts/autoload/game_config.gd").new()
	gc.name = "GameConfig"
	root.add_child(gc)
	var ge = load("res://scripts/autoload/game_events.gd").new()
	ge.name = "GameEvents"
	root.add_child(ge)
	var rs = load("res://scripts/autoload/run_state.gd").new()
	rs.name = "RunState"
	root.add_child(rs)

	_test_equip_pool()
	_test_gold()
	_test_equip_bonus()
	_test_upgrade_pool()
	_test_xp_curve()
	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


func _test_equip_pool() -> void:
	print("[EquipPool]")
	var pool := EquipPool.new()
	var counts := {0: 0, 1: 0, 2: 0}
	for i in 300:
		var it := pool.roll(1)
		counts[it.rarity] += 1
		var lines := it.affix_lines()
		var expect := it.rarity + 1
		if lines.size() != expect:
			_check(false, "词条数 = 稀有度+1 (rarity=%d got %d)" % [it.rarity, lines.size()])
	print("  稀有度分布 300 次: 普通=%d 稀有=%d 史诗=%d" % [counts[0], counts[1], counts[2]])
	_check(counts[0] > counts[1] and counts[1] > counts[2], "稀有度越高出现越少")
	_check(counts[0] > 120, "普通装备占比 > 40%")

	# 价格随波次上涨
	var p1 := pool.roll(1, EquipItem.Rarity.COMMON).price
	var p9 := pool.roll(9, EquipItem.Rarity.COMMON).price
	_check(p9 > p1, "价格随波次上涨 (%d -> %d)" % [p1, p9])
	# 稀有度越贵
	var pc := pool.roll(1, EquipItem.Rarity.COMMON).price
	var pe := pool.roll(1, EquipItem.Rarity.EPIC).price
	_check(pe > pc, "史诗比普通贵 (%d > %d)" % [pe, pc])
	_check(EquipPool.AFFIX_KEYS.size() == 18, "装备池有 18 种词条")
	for rarity in [EquipItem.Rarity.COMMON, EquipItem.Rarity.RARE, EquipItem.Rarity.EPIC]:
		var item := EquipItem.new()
		item.rarity = rarity
		pool._apply_affix(item, "projectile", 1.0)
		pool._apply_affix(item, "pierce", 1.0)
		_check(item.bonus_projectile_count == rarity + 1 and item.bonus_pierce == rarity + 1,
			"%s弹道与穿透都加 %d" % [item.rarity_name(), rarity + 1])
	var item := EquipItem.new()
	pool._apply_affix(item, "fire_range", 0.15)
	pool._apply_affix(item, "projectile_speed", 0.15)
	pool._apply_affix(item, "pickup", 0.1875)
	_check(item.summary() == "射程 +15% / 弹速 +15% / 拾取 +19%", "新词条显示装备数值")


func _test_gold() -> void:
	print("[RunState 金币]")
	var rs = root.get_node("RunState")
	rs.start_run()
	_check(rs.gold == 0, "开局金币 0")
	rs.add_gold(37)
	_check(rs.gold == 37, "加金币 37")
	_check(rs.try_spend_gold(20) and rs.gold == 17, "花 20 剩 17")
	_check(not rs.try_spend_gold(50) and rs.gold == 17, "余额不足拒绝消费")
	_check(rs.try_spend_gold(17) and rs.gold == 0, "花光到 0")


func _test_equip_bonus() -> void:
	print("[装备加成叠加]")
	var rs = root.get_node("RunState")
	rs.start_run()
	var a := EquipItem.new()
	a.display_name = "测试甲"
	a.bonus_damage_mult = 0.20
	a.bonus_max_health = 18.0
	var b := EquipItem.new()
	b.display_name = "测试乙"
	b.bonus_damage_mult = 0.10
	b.bonus_fire_rate_mult = 0.15
	b.bonus_projectile_count = 1
	b.bonus_damage_reduction = 0.05
	rs.equip_slots[0] = a
	rs.equip_slots[1] = b
	rs.recompute_equip_bonus()
	_check(_near(rs.equip_damage_mult, 1.30), "装备伤害倍率 = 1.30 (got %.3f)" % rs.equip_damage_mult)
	_check(_near(rs.equip_fire_rate_mult, 1.15), "装备射速倍率 = 1.15")
	_check(_near(rs.equip_max_health, 18.0), "装备生命加成 = 18")
	_check(rs.equip_projectile_count == 1, "装备弹道 +1")
	_check(_near(rs.equip_damage_reduction, 0.05), "装备减伤 = 5%")

	# 与升级卡相乘
	rs.damage_mult = 1.2
	rs.fire_rate_mult = 1.18
	_check(_near(rs.total_damage_mult(), 1.2 * 1.3), "总伤害倍率 = 升级×装备 = %.3f" % rs.total_damage_mult())
	_check(_near(rs.total_fire_rate_mult(), 1.18 * 1.15), "总射速倍率 = 升级×装备")

	# 减伤上限 80%
	for i in 20:
		var c := EquipItem.new()
		c.bonus_damage_reduction = 0.2
		rs.equip_slots[2] = c
	rs.recompute_equip_bonus()
	_check(rs.total_damage_reduction() <= 0.8001, "总减伤被钳到 80%% (got %.3f)" % rs.total_damage_reduction())

	# 清空槽位
	rs.equip_slots = [null, null, null, null]
	rs.recompute_equip_bonus()
	_check(_near(rs.equip_damage_mult, 1.0) and rs.equip_projectile_count == 0, "卸下装备后加成清零")


func _test_upgrade_pool() -> void:
	print("[UpgradePool]")
	var pool := UpgradePool.new()
	pool.load_from_dir("res://resources/upgrades")
	var n := pool.all().size()
	_check(n >= 9, "加载到 %d 张升级卡" % n)
	var rs = root.get_node("RunState")
	rs.start_run()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var picks := pool.draw(3, rs, rng)
	_check(picks.size() == 3, "抽 3 张不重复卡")
	var ids := {}
	for u in picks:
		ids[u.id] = true
	_check(ids.size() == 3, "抽到的 3 张 id 互不相同")

	# 满层过滤：把某张卡叠到上限后不应再出现
	var target: UpgradeData = picks[0]
	for i in target.max_stacks:
		rs.record_upgrade(target.id)
	var seen := false
	for i in 200:
		for u in pool.draw(3, rs, rng):
			if u.id == target.id:
				seen = true
	_check(not seen, "满层卡（%s）不再被抽到" % target.title)


func _test_xp_curve() -> void:
	print("[经验曲线]")
	var gc = root.get_node("GameConfig")
	var rs = root.get_node("RunState")
	rs.start_run()
	_check(rs.level == 1, "开局 Lv.1")
	var need1: int = rs.xp_required
	_check(need1 == gc.XP_BASE_TO_LEVEL, "1 级所需经验 = %d" % need1)
	rs.add_xp(need1)
	_check(rs.level == 2, "升级到 Lv.2")
	_check(rs.xp_required == gc.XP_BASE_TO_LEVEL + gc.XP_GROWTH, "2 级所需经验 = %d" % rs.xp_required)
	# 一次给足够多经验应连升多级
	rs.add_xp(10000)
	_check(rs.level > 5, "一次给大量经验可连升多级 (Lv.%d)" % rs.level)
