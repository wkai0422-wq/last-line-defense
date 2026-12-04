extends Node
## 内容扩充验收：5 种敌人原型的数值/行为/外形分支、刷怪波次门槛、
## 升级卡与装备词条的完整性与可加载性。
## 运行：godot_console --headless --path F:\Godot res://tests/content_test.tscn

const ENEMY_SCENE := preload("res://scenes/combat/enemy.tscn")
const BULLET_SCENE := preload("res://scenes/combat/enemy_bullet.tscn")
const PLAYER_SCENE := preload("res://scenes/actors/player.tscn")

var _pass := 0
var _fail := 0
var _world: Node2D
var _player: Player


func _ready() -> void:
	RunState.start_run()
	_world = Node2D.new()
	add_child(_world)
	_player = PLAYER_SCENE.instantiate() as Player
	_world.add_child(_player)
	await get_tree().process_frame

	_test_archetype_defs()
	_test_setup_multipliers()
	_test_legacy_kinds_unchanged()
	_test_brute_armor()
	_test_shooter_hover_and_fire()
	_test_splitter_death()
	_test_enemy_bullet_ignores_player_shots()
	_test_wave_gating()
	_test_upgrade_cards()
	_test_equip_affixes()
	await _test_upgrade_accumulation()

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


func _near(a: float, b: float, eps: float = 0.001) -> bool:
	return absf(a - b) <= eps


func _make_enemy(archetype: int, hp: float = 18.0, speed: float = 52.0,
		dmg: float = 8.0, kind: int = Enemy.Kind.NORMAL) -> Enemy:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	_world.add_child(enemy)
	enemy.set_process(false)
	enemy.setup(hp, speed, dmg, 1, 1, kind, archetype)
	enemy.add_to_group("enemies")
	return enemy


# ---------------------------------------------------------------- 原型定义

func _test_archetype_defs() -> void:
	print("[5 种敌人原型定义]")
	var defs := EnemyKindDef.all()
	_check(defs.size() == 5, "共 5 种原型（实得 %d）" % defs.size())

	var ids := {}
	var colors := {}
	for d in defs:
		ids[d.id] = true
		colors[d.body_color] = true
	_check(ids.size() == 5, "5 种原型 id 互不相同")
	_check(colors.size() == 5, "5 种原型主色互不相同")

	var expected := {
		EnemyKindDef.Archetype.GRUNT: ["grunt", 1.0, 1.0, 1.0],
		EnemyKindDef.Archetype.RUNNER: ["runner", 0.6, 1.7, 0.8],
		EnemyKindDef.Archetype.BRUTE: ["brute", 2.2, 0.6, 1.6],
		EnemyKindDef.Archetype.SHOOTER: ["shooter", 0.9, 0.9, 0.7],
		EnemyKindDef.Archetype.SPLITTER: ["splitter", 1.4, 0.9, 1.0],
	}
	for archetype in expected:
		var row: Array = expected[archetype]
		var d := EnemyKindDef.def_of(archetype)
		_check(String(d.id) == String(row[0]) and _near(d.health_mult, row[1])
			and _near(d.speed_mult, row[2]) and _near(d.damage_mult, row[3]),
			"%s 倍率 血×%.1f 速×%.1f 伤×%.1f" % [d.label, d.health_mult, d.speed_mult, d.damage_mult])

	_check(EnemyKindDef.def_of(EnemyKindDef.Archetype.BRUTE).armor > 0.0, "重甲兵带护甲")
	_check(EnemyKindDef.def_of(EnemyKindDef.Archetype.SHOOTER).hover_ratio > 0.0
		and EnemyKindDef.def_of(EnemyKindDef.Archetype.SHOOTER).hover_ratio < 0.5, "远程兵停在上半屏")
	_check(EnemyKindDef.def_of(EnemyKindDef.Archetype.SPLITTER).split_count == 2, "分裂兵分裂 2 只")


func _test_setup_multipliers() -> void:
	print("[setup 套用倍率]")
	var baseline := {"hp": 18.0, "speed": 52.0, "dmg": 8.0}
	for archetype in EnemyKindDef.Archetype.values():
		var d := EnemyKindDef.def_of(archetype)
		var e := _make_enemy(archetype)
		_check(_near(e.max_health, baseline["hp"] * d.health_mult),
			"%s 血量 %.2f（期望 %.2f）" % [d.label, e.max_health, baseline["hp"] * d.health_mult])
		_check(_near(e.speed, baseline["speed"] * d.speed_mult),
			"%s 移速 %.2f（期望 %.2f）" % [d.label, e.speed, baseline["speed"] * d.speed_mult])
		_check(_near(e.touch_damage, baseline["dmg"] * d.damage_mult),
			"%s 接触伤害 %.2f（期望 %.2f）" % [d.label, e.touch_damage, baseline["dmg"] * d.damage_mult])
		_check(e.display_name() == d.label, "%s 显示名称正确" % d.label)
		e.queue_free()

	var runner := _make_enemy(EnemyKindDef.Archetype.RUNNER)
	var brute := _make_enemy(EnemyKindDef.Archetype.BRUTE)
	_check(runner.body_radius < 26.0, "疾行兵体型更细（%.1f < 26）" % runner.body_radius)
	_check(brute.body_radius > 26.0, "重甲兵体型更大（%.1f > 26）" % brute.body_radius)
	_check(runner._base_color() == EnemyKindDef.def_of(EnemyKindDef.Archetype.RUNNER).body_color,
		"疾行兵为青色")
	_check(brute._base_color() == EnemyKindDef.def_of(EnemyKindDef.Archetype.BRUTE).body_color,
		"重甲兵为深灰")
	runner.queue_free()
	brute.queue_free()


func _test_legacy_kinds_unchanged() -> void:
	print("[既有档位行为不变]")
	var normal := _make_enemy(EnemyKindDef.Archetype.GRUNT)
	_check(_near(normal.max_health, 18.0) and _near(normal.speed, 52.0)
		and _near(normal.touch_damage, 8.0) and _near(normal.body_radius, 26.0),
		"普通怪 18 血 / 52 速 / 8 伤 / 半径 26")
	_check(normal.display_name() == "杂兵" and normal.gold_reward == GameConfig.GOLD_NORMAL,
		"普通怪掉落 %d 金" % GameConfig.GOLD_NORMAL)
	normal.queue_free()

	var fast := _make_enemy(EnemyKindDef.Archetype.GRUNT, 37.5, 65.5, 14.0, Enemy.Kind.FAST)
	_check(_near(fast.max_health, 37.5 * GameConfig.FAST_ENEMY_HP_MULT),
		"快速怪血量 ×%.1f" % GameConfig.FAST_ENEMY_HP_MULT)
	_check(_near(fast.speed, 65.5 * GameConfig.FAST_ENEMY_SPEED_MULT),
		"快速怪速度 ×%.2f" % GameConfig.FAST_ENEMY_SPEED_MULT)
	_check(_near(fast.body_radius, 26.0 * 0.9), "快速怪体型 ×0.9")
	_check(fast._base_color() == Color(0.20, 0.83, 0.69), "快速怪仍为青绿色")
	fast.queue_free()

	var elite := _make_enemy(EnemyKindDef.Archetype.GRUNT, 400.0, 56.0, 28.0, Enemy.Kind.ELITE)
	_check(_near(elite.max_health, 400.0) and _near(elite.speed, 56.0)
		and _near(elite.touch_damage, 28.0), "精英 400 血 / 56 速 / 28 伤")
	_check(elite.is_special() and elite.display_name() == "精英", "精英仍标记为特殊单位")
	_check(elite.gold_reward == GameConfig.GOLD_ELITE, "精英掉落 %d 金" % GameConfig.GOLD_ELITE)
	elite.queue_free()

	var boss := _make_enemy(EnemyKindDef.Archetype.GRUNT, 3600.0, 20.35, 64.5, Enemy.Kind.BOSS)
	_check(_near(boss.max_health, 3600.0) and _near(boss.body_radius, 26.0 * GameConfig.BOSS_SIZE_MULT),
		"Boss 3600 血 / 体型 %.1f" % boss.body_radius)
	_check(boss.display_name() == "首领", "Boss 显示名称为首领")
	boss.queue_free()


func _test_brute_armor() -> void:
	print("[重甲兵护甲]")
	var brute := _make_enemy(EnemyKindDef.Archetype.BRUTE)
	var grunt := _make_enemy(EnemyKindDef.Archetype.GRUNT)
	var hp_brute: float = brute.health
	var hp_grunt: float = grunt.health
	brute.take_damage(10.0)
	grunt.take_damage(10.0)
	_check(_near(hp_brute - brute.health, 10.0 * (1.0 - brute.armor)),
		"重甲兵 10 伤只掉 %.2f（护甲 %d%%）" % [hp_brute - brute.health, int(brute.armor * 100.0)])
	_check(_near(hp_grunt - grunt.health, 10.0), "杂兵 10 伤掉满 10")
	brute.queue_free()
	grunt.queue_free()


func _test_shooter_hover_and_fire() -> void:
	print("[远程兵悬浮与射击]")
	var shooter := _make_enemy(EnemyKindDef.Archetype.SHOOTER)
	var hold_y: float = GameConfig.VIEW_SIZE.y * shooter.kind_def().hover_ratio
	shooter.position = Vector2(360.0, hold_y + 200.0)
	shooter._process(10.0)
	_check(_near(shooter.position.y, hold_y), "远程兵停在 y=%.0f（上半屏）" % shooter.position.y)
	_check(shooter.position.y < GameConfig.VIEW_SIZE.y * 0.5, "远程兵始终位于屏幕上半部")

	var before := _world.get_child_count()
	shooter._shot_timer = 0.01
	shooter._process(0.02)
	var bullet: EnemyBullet = null
	for i in range(_world.get_child_count() - 1, -1, -1):
		var node := _world.get_child(i)
		if node is EnemyBullet:
			bullet = node
			break
	_check(bullet != null and _world.get_child_count() > before, "远程兵周期发射弹丸")
	if bullet != null:
		_check(bullet.velocity.y > 0.0, "弹丸朝下飞向玩家（vy=%.0f）" % bullet.velocity.y)
		_check(_near(bullet.velocity.length(), shooter.kind_def().shot_speed, 1.0),
			"弹丸速度 %.0f px/s" % bullet.velocity.length())
		_check(_near(bullet.damage, shooter.touch_damage * shooter.kind_def().shot_damage_mult, 0.01),
			"弹丸伤害 %.2f 随接触伤害缩放" % bullet.damage)
		bullet.queue_free()
	shooter.queue_free()


func _test_splitter_death() -> void:
	print("[分裂兵死亡分裂]")
	var splitter := _make_enemy(EnemyKindDef.Archetype.SPLITTER)
	splitter.position = Vector2(300.0, 300.0)
	var parent_hp: float = splitter.max_health
	splitter.take_damage(parent_hp * 2.0)
	await get_tree().process_frame
	var children: Array[Enemy] = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and e.archetype == EnemyKindDef.Archetype.GRUNT and e.position.distance_to(Vector2(300, 300)) < 80.0:
			children.append(e)
	_check(children.size() == 2, "分裂成 2 只小杂兵（实得 %d）" % children.size())
	if children.size() == 2:
		var def := EnemyKindDef.def_of(EnemyKindDef.Archetype.SPLITTER)
		_check(_near(children[0].max_health, parent_hp * def.split_health_ratio),
			"小怪血量 = 母体 %.1f × 0.4 = %.1f" % [parent_hp, children[0].max_health])
		_check(children[0].gold_reward == 0, "小怪不掉金币（避免刷分）")
	for c in children:
		c.queue_free()


func _count_enemies() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			n += 1
	return n


func _test_enemy_bullet_ignores_player_shots() -> void:
	print("[玩家子弹不与敌弹碰撞]")
	var bullet := BULLET_SCENE.instantiate() as EnemyBullet
	_world.add_child(bullet)
	bullet.setup(Vector2.DOWN, 300.0, 6.0)
	bullet.position = Vector2(200.0, 200.0)
	_check(not bullet.is_in_group("enemies"), "敌弹不在 enemies 组（玩家子弹只扫描该组）")

	var shot := Projectile.new()
	_world.add_child(shot)
	shot.position = bullet.position
	shot.setup(Vector2.UP, 900.0, 10.0, false, 0)
	shot._check_hits()
	_check(not shot.is_queued_for_deletion() and not bullet.is_queued_for_deletion(),
		"玩家子弹穿过敌弹时两者都不消失")
	shot.queue_free()
	bullet.queue_free()


func _test_wave_gating() -> void:
	print("[波次解锁配比]")
	var spawner := EnemySpawner.new()
	add_child(spawner)
	spawner._rng.seed = 2024
	var seen := func(wave: int) -> Dictionary:
		spawner.wave_index = wave
		var found := {}
		for i in 2000:
			found[spawner._roll_archetype()] = true
		return found

	var w1: Dictionary = seen.call(1)
	_check(w1.size() == 1 and w1.has(EnemyKindDef.Archetype.GRUNT), "第 1 波只有杂兵")
	var w2: Dictionary = seen.call(2)
	_check(w2.size() == 1 and w2.has(EnemyKindDef.Archetype.GRUNT), "第 2 波仍只有杂兵")
	var w3: Dictionary = seen.call(3)
	_check(w3.has(EnemyKindDef.Archetype.RUNNER) and not w3.has(EnemyKindDef.Archetype.BRUTE),
		"第 3 波混入疾行兵且未出重甲")
	var w4: Dictionary = seen.call(4)
	_check(w4.has(EnemyKindDef.Archetype.BRUTE), "第 4 波混入重甲兵")
	var w5: Dictionary = seen.call(5)
	_check(not w5.has(EnemyKindDef.Archetype.SHOOTER), "第 5 波仍无远程兵")
	var w6: Dictionary = seen.call(6)
	_check(w6.has(EnemyKindDef.Archetype.SHOOTER), "第 6 波混入远程兵")
	var w7: Dictionary = seen.call(7)
	_check(not w7.has(EnemyKindDef.Archetype.SPLITTER), "第 7 波仍无分裂兵")
	var w8: Dictionary = seen.call(8)
	_check(w8.has(EnemyKindDef.Archetype.SPLITTER), "第 8 波混入分裂兵")
	_check(w8.size() == 5, "第 8 波起 5 种原型齐出")

	spawner.wave_index = 8
	var kinds := {}
	for i in 200:
		spawner.spawn_one()
		var e := spawner.get_child(spawner.get_child_count() - 1) as Enemy
		kinds[e.archetype] = true
	_check(kinds.size() >= 3, "spawn_one 实际刷出多种原型（%d 种）" % kinds.size())
	spawner.queue_free()


# ---------------------------------------------------------------- 升级卡

func _test_upgrade_cards() -> void:
	print("[升级卡]")
	var pool := UpgradePool.new()
	pool.load_from_dir("res://resources/upgrades")
	var cards := pool.all()
	_check(cards.size() == 20, "加载到 20 张升级卡（实得 %d）" % cards.size())

	var ids := {}
	for card in cards:
		ids[card.id] = true
		_check(card.id != &"" and card.title != "" and card.description != "",
			"卡 %s 的 id/标题/描述均非空" % card.id)
		_check(card.max_stacks > 0, "卡 %s 可叠加 %d 层" % [card.title, card.max_stacks])
	_check(ids.size() == cards.size(), "升级卡 id 互不重复")

	var effect_fields := [
		"damage_mult_add", "fire_rate_mult_add", "projectile_count_add", "crit_chance_add",
		"pierce_add", "max_health_add", "regen_add", "xp_mult_add", "damage_reduction_add",
		"lifesteal_add", "projectile_speed_add", "slow_on_hit_add", "kill_heal_add",
		"crit_damage_add", "armor_pen_add", "gold_mult_add", "chain_add", "fire_range_add",
		"ricochet_add", "spread_add",
	]
	for card in cards:
		var total := 0.0
		for f in effect_fields:
			var raw: Variant = card.get(f)
			if raw is float or raw is int:
				total += absf(float(raw))
		_check(total > 0.0, "卡 %s 至少有一条非零属性增量" % card.title)

	var new_dims := {
		&"lifesteal": "lifesteal_add", &"projectile_speed": "projectile_speed_add",
		&"slow": "slow_on_hit_add", &"kill_heal": "kill_heal_add",
		&"crit_damage": "crit_damage_add", &"armor_pen": "armor_pen_add",
		&"gold": "gold_mult_add", &"chain": "chain_add",
	}
	for card in cards:
		if new_dims.has(card.id):
			_check(not is_zero_approx(float(card.get(new_dims[card.id]))),
				"新维度卡「%s」写入了 %s" % [card.title, new_dims[card.id]])


# ---------------------------------------------------------------- 装备词条

func _test_equip_affixes() -> void:
	print("[装备词条扩充]")
	var new_keys := ["lifesteal", "projectile_speed", "slow", "crit_dmg", "armor_pen", "gold", "chain"]
	for key in new_keys:
		_check(EquipPool.AFFIX_KEYS.has(key), "词条池包含 %s" % key)
		_check(EquipPool.AFFIX_BASE.has(key) and float(EquipPool.AFFIX_BASE[key]) > 0.0,
			"%s 有正的基础数值" % key)
		_check(EquipPool.AFFIX_NAMES.has(key) and String(EquipPool.AFFIX_NAMES[key]) != "",
			"%s 有中文名" % key)

	var pool := EquipPool.new()
	var rolled := {}
	for i in 600:
		for line in pool.roll(1).affix_lines():
			rolled[String(line).get_slice(" ", 0)] = true
	_check(rolled.size() >= new_keys.size(), "600 次 roll 覆盖 %d 种词条文本" % rolled.size())

	var item := EquipItem.new()
	pool._apply_affix(item, "lifesteal", 0.02)
	pool._apply_affix(item, "slow", 0.1)
	pool._apply_affix(item, "armor_pen", 0.2)
	pool._apply_affix(item, "gold", 0.15)
	pool._apply_affix(item, "chain", 1.0)
	_check(item.bonus_lifesteal > 0.0 and item.bonus_slow > 0.0 and item.bonus_armor_pen > 0.0
		and item.bonus_gold_mult > 0.0 and item.bonus_chain > 0,
		"新词条写入 EquipItem 对应字段")
	_check(item.affix_lines().size() == 5, "新词条全部出现在词条文本里")


# ---------------------------------------------------------------- 升级卡真正累加

func _test_upgrade_accumulation() -> void:
	print("[选卡后 RunState 累加]")
	RunState.start_run()
	var main: Main = load("res://scenes/game/main.tscn").instantiate() as Main
	add_child(main)
	await get_tree().process_frame
	main.set_process(false)

	## [tres 文件名, RunState 字段, UpgradeData 字段]
	var cases := [
		["lifesteal", "lifesteal", "lifesteal_add"],
		["fire_range", "fire_range_bonus", "fire_range_add"],
		["projectile_speed", "projectile_speed_bonus", "projectile_speed_add"],
		["slow_on_hit", "slow_on_hit", "slow_on_hit_add"],
		["kill_heal", "kill_heal", "kill_heal_add"],
		["crit_damage", "crit_damage_bonus", "crit_damage_add"],
		["armor_pen", "armor_pen", "armor_pen_add"],
		["gold", "gold_bonus", "gold_mult_add"],
		["chain", "chain", "chain_add"],
	]
	for pair in cases:
		var card := load("res://resources/upgrades/%s.tres" % pair[0]) as UpgradeData
		var field: String = pair[1]
		var before: float = float(RunState.get(field))
		var expect: float = float(card.get(pair[2]))
		main._on_upgrade_chosen(card)
		_check(_near(float(RunState.get(field)), before + expect),
			"「%s」让 %s +%.3f（%.3f → %.3f）" % [card.title, field, expect, before, float(RunState.get(field))])

	_check(RunState.total_chain() >= 1, "总弹射次数 = %d" % RunState.total_chain())
	_check(RunState.total_gold_mult() > 1.0, "总金币倍率 = %.2f" % RunState.total_gold_mult())
	main.queue_free()
	RunState.start_run()
