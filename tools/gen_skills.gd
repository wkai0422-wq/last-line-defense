extends RefCounted
## 生成 29 个技能 .tres 到 res://resources/skills/。
## 依赖 scripts/data/skill_data.gd（SkillData）。框架未落地时运行会失败，属预期。

const OUT_DIR := "res://resources/skills"

## category: 0=SUMMON 1=BODY 2=SPELL 3=PHYSICAL 4=AOE 5=SINGLE 6=AURA
## rarity: 0=COMMON 1=RARE 2=EPIC
const SKILLS: Array[Dictionary] = [
	# ---------------- 召唤物 SUMMON ----------------
	{
		"file": "summon_wolf.tres", "id": &"summon_wolf", "name": "铁背狼",
		"desc": "召唤一只铁背狼为你撕咬敌人。",
		"category": 0, "rarity": 0, "max_level": 5, "passive": false, "cooldown": 0.0,
		"tags": ["summon"],
		"summon_count": 1, "summon_damage_per_level": 6.0, "summon_health_per_level": 20.0,
		"negative": "",
	},
	{
		"file": "summon_arrow_tower.tres", "id": &"summon_arrow_tower", "name": "箭塔",
		"desc": "在身边立起箭塔，持续输出。",
		"category": 0, "rarity": 0, "max_level": 5, "passive": false, "cooldown": 0.0,
		"tags": ["summon", "physical"],
		"summon_count": 1, "summon_damage_per_level": 5.0, "summon_health_per_level": 15.0,
		"negative": "",
	},
	{
		"file": "summon_spirit.tres", "id": &"summon_spirit", "name": "怨灵",
		"desc": "怨灵穿墙而过，但它在吸食你的生命。",
		"category": 0, "rarity": 1, "max_level": 4, "passive": false, "cooldown": 0.0,
		"tags": ["summon", "spell"],
		"summon_count": 1, "summon_damage_per_level": 8.0, "summon_health_per_level": 25.0,
		"negative": "每级最大生命 -5%",
	},
	{
		"file": "summon_legion.tres", "id": &"summon_legion", "name": "亡者军团",
		"desc": "亡者为你而战。",
		"category": 0, "rarity": 2, "max_level": 3, "passive": false, "cooldown": 0.0,
		"tags": ["summon", "dark"],
		"summon_count": 3, "summon_damage_per_level": 4.0, "summon_health_per_level": 30.0,
		"negative": "",
	},

	# ---------------- 练体 BODY ----------------
	{
		"file": "body_iron_skin.tres", "id": &"body_iron_skin", "name": "铁皮",
		"desc": "皮糙肉厚，硬抗伤害。",
		"category": 1, "rarity": 0, "max_level": 6, "passive": true, "cooldown": 0.0,
		"tags": ["guard"],
		"stat_bonus_key": &"damage_reduction", "stat_bonus_per_level": 0.04,
		"negative": "",
	},
	{
		"file": "body_breath.tres", "id": &"body_breath", "name": "吐纳",
		"desc": "调息吐纳，缓慢恢复。",
		"category": 1, "rarity": 0, "max_level": 6, "passive": true, "cooldown": 0.0,
		"tags": ["guard", "heal"],
		"stat_bonus_key": &"regen_per_second", "stat_bonus_per_level": 0.5,
		"negative": "",
	},
	{
		"file": "body_blood_rage.tres", "id": &"body_blood_rage", "name": "血怒",
		"desc": "以血肉换速度。",
		"category": 1, "rarity": 1, "max_level": 5, "passive": true, "cooldown": 0.0,
		"tags": ["berserk"],
		"stat_bonus_key": &"fire_rate_mult", "stat_bonus_per_level": 0.08,
		"negative": "每级最大生命 -8",
	},
	{
		"file": "body_golden_bell.tres", "id": &"body_golden_bell", "name": "金钟罩",
		"desc": "刀枪不入，但出手变慢。",
		"category": 1, "rarity": 2, "max_level": 3, "passive": true, "cooldown": 0.0,
		"tags": ["guard"],
		"stat_bonus_key": &"damage_reduction", "stat_bonus_per_level": 0.10,
		"negative": "每级攻速 -6%",
	},

	# ---------------- 法术 SPELL ----------------
	{
		"file": "spell_fireball.tres", "id": &"spell_fireball", "name": "火球",
		"desc": "扔出一颗会炸的火球。",
		"category": 2, "rarity": 0, "max_level": 6, "passive": false, "cooldown": 1.4,
		"tags": ["fire", "spell"],
		"damage_per_level": 12.0,
		"negative": "",
	},
	{
		"file": "spell_frost_bolt.tres", "id": &"spell_frost_bolt", "name": "寒冰箭",
		"desc": "冻住它，让它慢下来。",
		"category": 2, "rarity": 0, "max_level": 6, "passive": false, "cooldown": 0.9,
		"tags": ["ice", "spell"],
		"damage_per_level": 8.0,
		"negative": "",
	},
	{
		"file": "spell_lightning.tres", "id": &"spell_lightning", "name": "雷击",
		"desc": "闪电在敌群中跳跃。",
		"category": 2, "rarity": 1, "max_level": 5, "passive": false, "cooldown": 2.0,
		"tags": ["lightning", "spell"],
		"damage_per_level": 14.0,
		"negative": "",
	},
	{
		"file": "spell_void_ray.tres", "id": &"spell_void_ray", "name": "虚空射线",
		"desc": "一道贯穿战场的射线。",
		"category": 2, "rarity": 1, "max_level": 4, "passive": false, "cooldown": 2.5,
		"tags": ["void", "spell"],
		"damage_per_level": 20.0,
		"negative": "",
	},
	{
		"file": "spell_meteor.tres", "id": &"spell_meteor", "name": "陨石",
		"desc": "天降火雨。",
		"category": 2, "rarity": 2, "max_level": 3, "passive": false, "cooldown": 6.0,
		"tags": ["fire", "spell", "aoe"],
		"damage_per_level": 45.0,
		"negative": "",
	},

	# ---------------- 物理 PHYSICAL ----------------
	{
		"file": "phys_rapid_shot.tres", "id": &"phys_rapid_shot", "name": "连射",
		"desc": "手速就是输出。",
		"category": 3, "rarity": 0, "max_level": 6, "passive": true, "cooldown": 0.0,
		"tags": ["hunter"],
		"stat_bonus_key": &"fire_rate_mult", "stat_bonus_per_level": 0.10,
		"negative": "",
	},
	{
		"file": "phys_heavy_bolt.tres", "id": &"phys_heavy_bolt", "name": "重矢",
		"desc": "更重，更狠。",
		"category": 3, "rarity": 0, "max_level": 6, "passive": true, "cooldown": 0.0,
		"tags": ["hunter"],
		"stat_bonus_key": &"damage_mult", "stat_bonus_per_level": 0.12,
		"negative": "",
	},
	{
		"file": "phys_armor_pierce.tres", "id": &"phys_armor_pierce", "name": "破甲箭",
		"desc": "无视护甲，一箭穿心。",
		"category": 3, "rarity": 1, "max_level": 5, "passive": true, "cooldown": 0.0,
		"tags": ["hunter", "pierce"],
		"stat_bonus_key": &"pierce", "stat_bonus_per_level": 1.0,
		"negative": "",
	},
	{
		"file": "phys_executioner.tres", "id": &"phys_executioner", "name": "处刑者",
		"desc": "瞄准要害，一击致命。",
		"category": 3, "rarity": 2, "max_level": 3, "passive": true, "cooldown": 0.0,
		"tags": ["hunter", "crit"],
		"stat_bonus_key": &"crit_chance", "stat_bonus_per_level": 0.08,
		"negative": "",
	},

	# ---------------- 群体 AOE ----------------
	{
		"file": "aoe_shockwave.tres", "id": &"aoe_shockwave", "name": "冲击波",
		"desc": "震开身边所有敌人。",
		"category": 4, "rarity": 0, "max_level": 6, "passive": false, "cooldown": 3.0,
		"tags": ["physical", "aoe"],
		"damage_per_level": 10.0,
		"negative": "",
	},
	{
		"file": "aoe_blade_storm.tres", "id": &"aoe_blade_storm", "name": "剑刃风暴",
		"desc": "剑刃如旋风扫过战场。",
		"category": 4, "rarity": 1, "max_level": 5, "passive": false, "cooldown": 4.0,
		"tags": ["physical", "aoe"],
		"damage_per_level": 9.0,
		"negative": "",
	},
	{
		"file": "aoe_poison_cloud.tres", "id": &"aoe_poison_cloud", "name": "毒雾",
		"desc": "毒雾弥漫，蚕食敌军。",
		"category": 4, "rarity": 1, "max_level": 5, "passive": false, "cooldown": 5.0,
		"tags": ["poison", "aoe"],
		"damage_per_level": 5.0,
		"negative": "",
	},
	{
		"file": "aoe_meteor_rain.tres", "id": &"aoe_meteor_rain", "name": "流星雨",
		"desc": "整片天空都在燃烧。",
		"category": 4, "rarity": 2, "max_level": 3, "passive": false, "cooldown": 8.0,
		"tags": ["fire", "aoe"],
		"damage_per_level": 18.0,
		"negative": "",
	},

	# ---------------- 单体 SINGLE ----------------
	{
		"file": "single_pierce_shot.tres", "id": &"single_pierce_shot", "name": "穿甲狙击",
		"desc": "锁定最远处，一枪穿三个。",
		"category": 5, "rarity": 0, "max_level": 6, "passive": false, "cooldown": 1.8,
		"tags": ["hunter", "single"],
		"damage_per_level": 22.0,
		"negative": "",
	},
	{
		"file": "single_assassinate.tres", "id": &"single_assassinate", "name": "刺杀",
		"desc": "专挑残血的补刀。",
		"category": 5, "rarity": 1, "max_level": 5, "passive": false, "cooldown": 3.0,
		"tags": ["hunter", "single", "crit"],
		"damage_per_level": 35.0,
		"negative": "",
	},
	{
		"file": "single_judgement.tres", "id": &"single_judgement", "name": "审判",
		"desc": "审判血量最厚的那一个。",
		"category": 5, "rarity": 1, "max_level": 4, "passive": false, "cooldown": 5.0,
		"tags": ["holy", "single"],
		"damage_per_level": 40.0,
		"negative": "",
	},
	{
		"file": "single_boss_slayer.tres", "id": &"single_boss_slayer", "name": "屠戮者",
		"desc": "专为巨物而生的杀器。",
		"category": 5, "rarity": 2, "max_level": 3, "passive": true, "cooldown": 0.0,
		"tags": ["hunter", "single"],
		"stat_bonus_key": &"damage_mult", "stat_bonus_per_level": 0.25,
		"negative": "",
	},

	# ---------------- 光环 AURA ----------------
	{
		"file": "aura_flame.tres", "id": &"aura_flame", "name": "烈焰领域",
		"desc": "脚下燃烧的火圈。",
		"category": 6, "rarity": 0, "max_level": 6, "passive": false, "cooldown": 0.0,
		"tags": ["fire", "aura"],
		"aura_radius_per_level": 18.0, "aura_damage_per_level": 6.0,
		"negative": "",
	},
	{
		"file": "aura_frost.tres", "id": &"aura_frost", "name": "霜寒领域",
		"desc": "寒气凝滞敌人。",
		"category": 6, "rarity": 0, "max_level": 6, "passive": false, "cooldown": 0.0,
		"tags": ["ice", "aura"],
		"aura_radius_per_level": 16.0, "aura_damage_per_level": 3.0,
		"negative": "",
	},
	{
		"file": "aura_war_drum.tres", "id": &"aura_war_drum", "name": "战鼓",
		"desc": "鼓声催人，越战越勇。",
		"category": 6, "rarity": 1, "max_level": 5, "passive": false, "cooldown": 0.0,
		"tags": ["berserk", "aura"],
		"aura_radius_per_level": 12.0, "aura_damage_per_level": 0.0,
		"negative": "",
	},
	{
		"file": "aura_sanctuary.tres", "id": &"aura_sanctuary", "name": "圣域",
		"desc": "脚下的净土。",
		"category": 6, "rarity": 2, "max_level": 3, "passive": false, "cooldown": 0.0,
		"tags": ["holy", "aura", "guard"],
		"aura_radius_per_level": 20.0, "aura_damage_per_level": 0.0,
		"negative": "",
	},
]


## 返回写入的技能数量。
func write_all(_root: String = "") -> int:
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		assert(DirAccess.make_dir_recursive_absolute(abs_dir) == OK, "无法创建 " + abs_dir)

	for skill in SKILLS:
		var path := abs_dir.path_join(skill["file"])
		var f := FileAccess.open(path, FileAccess.WRITE)
		assert(f != null, "无法写入 " + str(skill["file"]))
		f.store_string(_to_tres(skill))
		f.close()
	return SKILLS.size()


func _to_tres(skill: Dictionary) -> String:
	var lines: PackedStringArray = []
	lines.append("[gd_resource type=\"Resource\" script_class=\"SkillData\" load_steps=2 format=3]")
	lines.append("")
	lines.append("[ext_resource type=\"Script\" path=\"res://scripts/data/skill_data.gd\" id=\"1_skill\"]")
	lines.append("")
	lines.append("[resource]")
	# 必须显式写出脚本绑定，否则 load() 拿到的是裸 Resource，脚本不会挂上。
	lines.append("script = ExtResource(\"1_skill\")")
	lines.append("id = &\"%s\"" % skill["id"])
	lines.append("display_name = \"%s\"" % skill["name"])
	lines.append("description = \"%s\"" % skill["desc"])
	lines.append("category = %d" % int(skill["category"]))
	lines.append("rarity = %d" % int(skill["rarity"]))
	lines.append("max_level = %d" % int(skill["max_level"]))
	lines.append("is_passive = %s" % ("true" if bool(skill["passive"]) else "false"))
	lines.append("cooldown = %.2f" % float(skill["cooldown"]))
	lines.append("tags = %s" % _tags_literal(skill["tags"]))

	# 数值字段：只在字典里有时写出，避免污染
	_append_float(lines, skill, "damage_per_level")
	_append_float(lines, skill, "damage_mult_per_level")
	_append_int(lines, skill, "summon_count")
	_append_float(lines, skill, "summon_health_per_level")
	_append_float(lines, skill, "summon_damage_per_level")
	_append_float(lines, skill, "aura_radius_per_level")
	_append_float(lines, skill, "aura_damage_per_level")
	if skill.has("stat_bonus_key"):
		lines.append("stat_bonus_key = &\"%s\"" % skill["stat_bonus_key"])
	_append_float(lines, skill, "stat_bonus_per_level")
	if skill.has("negative") and String(skill["negative"]) != "":
		lines.append("negative_effect = \"%s\"" % skill["negative"])

	return "\n".join(lines) + "\n"


func _append_float(lines: PackedStringArray, src: Dictionary, key: String) -> void:
	if src.has(key):
		lines.append("%s = %.2f" % [key, float(src[key])])


func _append_int(lines: PackedStringArray, src: Dictionary, key: String) -> void:
	if src.has(key):
		lines.append("%s = %d" % [key, int(src[key])])


func _tags_literal(tags: Array) -> String:
	var parts: PackedStringArray = []
	for t in tags:
		parts.append("\"%s\"" % str(t))
	return "PackedStringArray(%s)" % ", ".join(parts)
