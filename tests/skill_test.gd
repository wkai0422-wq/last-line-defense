extends Node
## 技能系统框架验收测试：SkillData 字段/描述、SkillPool 加载与筛选、
## Skills 学习与标签汇总、满级过滤、Summon 攻击、Aura 伤害。
## 运行：godot_console --headless --path F:\Godot res://tests/skill_test.tscn

var _pass := 0
var _fail := 0

func _ready() -> void:
	Skills.reset()
	RunState.start_run()

	_test_skill_data_fields()
	_test_skill_pool_load()
	_test_pool_category_and_tag()
	_test_skills_learn()
	_test_skills_all_tags()
	_test_draw_filters_maxed()
	_test_summon_attacks()
	_test_aura_tick()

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

# ---------------------------------------------------------------- SkillData

func _test_skill_data_fields() -> void:
	print("[SkillData 字段与描述]")
	var s := SkillData.new()
	s.id = &"test_fireball"
	s.display_name = "测试火球"
	s.description = "基础描述"
	s.category = SkillData.Category.AOE
	s.rarity = SkillData.Rarity.RARE
	s.max_level = 6
	s.is_passive = false
	s.cooldown = 3.0
	s.tags = PackedStringArray(["fire", "spell", "aoe"])
	s.damage_per_level = 10.0
	s.summon_count = 3
	s.stat_bonus_key = &"damage_mult"
	s.stat_bonus_per_level = 1.0
	s.negative_effect = "测试负面"

	_check(String(s.id) == "test_fireball", "id 读写")
	_check(s.display_name == "测试火球", "display_name 读写")
	_check(s.category_name() == "群体", "category_name()")
	_check(s.rarity_name() == "稀有", "rarity_name()")
	_check(s.rarity_color() == Color(0.42, 0.72, 1.0), "rarity_color()")

	var desc := s.description_at_level(2)
	_check(desc.find("基础描述") >= 0, "description_at_level 含基础描述")
	_check(desc.find("伤害 +20") >= 0, "description_at_level 含伤害增量（lv2=20）")
	_check(desc.find("召唤数量 3") >= 0, "description_at_level 含召唤数量")
	_check(desc.find("damage_mult +2") >= 0, "description_at_level 含属性加成")
	_check(desc.find("负面：测试负面") >= 0, "description_at_level 含负面描述")

	var s2 := SkillData.new()
	s2.category = SkillData.Category.SUMMON
	_check(s2.category_name() == "召唤物", "SUMMON 类别名")
	_check(s2.rarity_color() == Color(0.78, 0.82, 0.90), "COMMON 颜色")

# ---------------------------------------------------------------- SkillPool

func _test_skill_pool_load() -> void:
	print("[SkillPool 加载]")
	var pool := SkillPool.new()
	pool.load_from_dir("res://resources/skills")
	var all := pool.all()
	_check(all.size() == 29, "加载 29 个技能 .tres（实得 %d）" % all.size())
	var ids := {}
	for s in all:
		ids[s.id] = true
		_check(s.id != &"" and s.display_name != "" and s.description != "", "技能 %s 的 id/标题/描述非空" % s.id)
	_check(ids.size() == all.size(), "29 个技能 id 互不重复")

func _test_pool_category_and_tag() -> void:
	print("[SkillPool 按类别/标签筛选]")
	var pool := SkillPool.new()
	pool.load_from_dir("res://resources/skills")
	var aoe := pool.by_category(SkillData.Category.AOE)
	_check(aoe.size() == 4, "AOE 类别 %d 个（实得 %d）" % [4, aoe.size()])
	for s in aoe:
		_check(s.category == SkillData.Category.AOE, "AOE 筛选结果全是 AOE 类别")
	var summon := pool.by_tag("summon")
	_check(summon.size() == 4, "summon 标签 %d 个（实得 %d）" % [4, summon.size()])
	for s in summon:
		_check(s.tags.has("summon"), "summon 标签筛选结果均带 summon 标签")
	var fire := pool.by_tag("fire")
	_check(fire.size() >= 1, "fire 标签至少 1 个（实得 %d）" % fire.size())

# ---------------------------------------------------------------- Skills.learn

func _test_skills_learn() -> void:
	print("[Skills.learn 与等级上限]")
	Skills.reset()
	var pool := SkillPool.new()
	pool.load_from_dir("res://resources/skills")
	var wolf: SkillData = null
	for s in pool.all():
		if String(s.id) == "summon_wolf":
			wolf = s
			break
	_check(wolf != null, "找到 summon_wolf 技能")
	if wolf == null:
		return
	_check(Skills.level_of(wolf.id) == 0, "未学习时等级为 0")
	var lv1 := Skills.learn(wolf)
	_check(lv1 == 1 and Skills.level_of(wolf.id) == 1, "首次学习为 1 级")
	var lv2 := Skills.learn(wolf)
	_check(lv2 == 2 and Skills.level_of(wolf.id) == 2, "再学习变为 2 级")
	for i in range(3, wolf.max_level + 1):
		Skills.learn(wolf)
	_check(Skills.level_of(wolf.id) == wolf.max_level, "学到 max_level=%d" % wolf.max_level)
	var after := Skills.learn(wolf)
	_check(after == wolf.max_level and Skills.level_of(wolf.id) == wolf.max_level,
		"满级后再学习等级不再增加（仍为 %d）" % wolf.max_level)

func _test_skills_all_tags() -> void:
	print("[Skills.all_tags 标签汇总]")
	Skills.reset()
	var pool := SkillPool.new()
	pool.load_from_dir("res://resources/skills")
	var fire_skills := pool.by_tag("fire")
	_check(fire_skills.size() >= 2, "fire 标签技能 >= 2 个，用于汇总测试")
	if fire_skills.size() < 2:
		return
	var a := fire_skills[0]
	var b := fire_skills[1]
	Skills.register(a)
	Skills.register(b)
	Skills.learn(a)
	Skills.learn(a)
	Skills.learn(b)
	Skills.learn(b)
	Skills.learn(b)
	var tags := Skills.all_tags()
	_check(tags.has("fire") and int(tags.get("fire", 0)) == 5,
		"all_tags 火标签总等级 = 5（实得 %s）" % tags.get("fire", 0))
	for tag in a.tags:
		_check(tags.has(tag), "all_tags 覆盖技能 a 的全部标签")

# ---------------------------------------------------------------- draw 过滤满级

func _test_draw_filters_maxed() -> void:
	print("[抽卡过滤满级技能]")
	Skills.reset()
	var pool := SkillPool.new()
	pool.load_from_dir("res://resources/skills")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for s in pool.all():
		Skills.register(s)
		for i in range(s.max_level):
			Skills.learn(s)
	var picked := pool.draw(5, RunState, rng)
	_check(picked.is_empty(), "全部满级时抽卡应为空（实得 %d 张）" % picked.size())

# ---------------------------------------------------------------- Summon

func _test_summon_attacks() -> void:
	print("[Summon 锁敌与攻击]")
	var world := Node2D.new()
	add_child(world)
	var summon := Summon.new()
	summon.setup(10.0, 0.0, 500.0, 100.0)
	summon.attack_type = Summon.AttackType.MELEE
	summon.position = Vector2(100.0, 100.0)
	world.add_child(summon)

	var near := Enemy.new()
	near.setup(100.0, 52.0, 8.0, 1, 1)
	near.position = Vector2(100.0, 100.0)
	near.add_to_group("enemies")
	world.add_child(near)
	var far := Enemy.new()
	far.setup(100.0, 52.0, 8.0, 1, 1)
	far.position = Vector2(1000.0, 1000.0)
	far.add_to_group("enemies")
	world.add_child(far)

	var target := summon._nearest_enemy()
	_check(target == near, "召唤物锁定最近敌人")

	var before := near.health
	summon._attack(near)
	_check(near.health < before, "召唤物近身攻击造成伤害（%.1f -> %.1f）" % [before, near.health])
	_check(not (far.health < 100.0), "远处敌人受不到攻击")

	near.queue_free()
	far.queue_free()
	summon.queue_free()
	world.queue_free()

# ---------------------------------------------------------------- Aura

func _test_aura_tick() -> void:
	print("[Aura 每 tick 伤害与范围]")
	var world := Node2D.new()
	add_child(world)
	var aura := Aura.new()
	aura.setup(100.0, 20.0, 0.5)
	aura.position = Vector2(200.0, 200.0)
	world.add_child(aura)

	var in_enemy := Enemy.new()
	in_enemy.setup(100.0, 52.0, 8.0, 1, 1)
	in_enemy.position = Vector2(200.0, 230.0)  # 距离 30，在范围内
	in_enemy.add_to_group("enemies")
	world.add_child(in_enemy)
	var out_enemy := Enemy.new()
	out_enemy.setup(100.0, 52.0, 8.0, 1, 1)
	out_enemy.position = Vector2(200.0, 800.0)  # 距离 600，范围外
	out_enemy.add_to_group("enemies")
	world.add_child(out_enemy)

	var before_in := in_enemy.health
	var before_out := out_enemy.health
	aura._tick()
	_check(in_enemy.health < before_in, "光环内敌人受伤（%.1f -> %.1f）" % [before_in, in_enemy.health])
	_check(out_enemy.health == before_out, "光环外敌人不受伤（%.1f）" % out_enemy.health)

	in_enemy.queue_free()
	out_enemy.queue_free()
	aura.queue_free()
	world.queue_free()
