extends RefCounted
## 升级卡文件生成器：把配置表写成 resources/upgrades/*.tres，避免手写 .tres 出错。
## 仅作为开发期工具使用（由 tests 或命令行调用），不进入运行时。

const OUT_DIR := "res://resources/upgrades"

const CARDS: Array[Dictionary] = [
	{
		"file": "damage.tres",
		"id": &"damage",
		"title": "火力增幅",
		"desc": "子弹伤害 +20%",
		"rarity": 0,
		"max_stacks": 8,
		"damage_mult_add": 0.2,
	},
	{
		"file": "fire_rate.tres",
		"id": &"fire_rate",
		"title": "急速扳机",
		"desc": "射速 +18%",
		"rarity": 0,
		"max_stacks": 8,
		"fire_rate_mult_add": 0.18,
	},
	{
		"file": "multishot.tres",
		"id": &"multishot",
		"title": "分裂弹",
		"desc": "每次多发射 1 发子弹",
		"rarity": 2,
		"max_stacks": 4,
		"projectile_count_add": 1,
	},
	{
		"file": "pierce.tres",
		"id": &"pierce",
		"title": "穿甲弹",
		"desc": "子弹额外穿透 1 个敌人",
		"rarity": 1,
		"max_stacks": 4,
		"pierce_add": 1,
	},
	{
		"file": "crit.tres",
		"id": &"crit",
		"title": "精准打击",
		"desc": "暴击率 +8%",
		"rarity": 1,
		"max_stacks": 6,
		"crit_chance_add": 0.08,
	},
	{
		"file": "armor.tres",
		"id": &"armor",
		"title": "加固装甲",
		"desc": "受到伤害 -6%",
		"rarity": 1,
		"max_stacks": 6,
		"damage_reduction_add": 0.06,
	},
	{
		"file": "health.tres",
		"id": &"health",
		"title": "体能训练",
		"desc": "最大生命 +25",
		"rarity": 0,
		"max_stacks": 8,
		"max_health_add": 25.0,
	},
	{
		"file": "regen.tres",
		"id": &"regen",
		"title": "战地治疗",
		"desc": "每秒回复 0.8 生命",
		"rarity": 1,
		"max_stacks": 5,
		"regen_add": 0.8,
	},
	{
		"file": "xp.tres",
		"id": &"xp",
		"title": "经验吸收",
		"desc": "获得经验 +15%",
		"rarity": 0,
		"max_stacks": 6,
		"xp_mult_add": 0.15,
	},
	{
		"file": "lifesteal.tres",
		"id": &"lifesteal",
		"title": "汲血弹头",
		"desc": "命中回复 1.5% 造成伤害",
		"rarity": 1,
		"max_stacks": 6,
		"lifesteal_add": 0.015,
	},
	{
		"file": "projectile_speed.tres",
		"id": &"projectile_speed",
		"title": "超速装药",
		"desc": "子弹飞行速度 +20%",
		"rarity": 0,
		"max_stacks": 6,
		"projectile_speed_add": 0.20,
	},
	{
		"file": "slow_on_hit.tres",
		"id": &"slow",
		"title": "寒霜弹",
		"desc": "命中减速 12%，持续 2 秒",
		"rarity": 1,
		"max_stacks": 4,
		"slow_on_hit_add": 0.12,
	},
	{
		"file": "kill_heal.tres",
		"id": &"kill_heal",
		"title": "战地急救",
		"desc": "击杀回复 1.5 生命",
		"rarity": 1,
		"max_stacks": 5,
		"kill_heal_add": 1.5,
	},
	{
		"file": "crit_damage.tres",
		"id": &"crit_damage",
		"title": "致命一击",
		"desc": "暴击伤害 +40%",
		"rarity": 1,
		"max_stacks": 5,
		"crit_damage_add": 0.40,
	},
	{
		"file": "armor_pen.tres",
		"id": &"armor_pen",
		"title": "破甲弹芯",
		"desc": "无视目标 15% 护甲",
		"rarity": 1,
		"max_stacks": 4,
		"armor_pen_add": 0.15,
	},
	{
		"file": "gold.tres",
		"id": &"gold",
		"title": "财富嗅觉",
		"desc": "获得金币 +15%",
		"rarity": 0,
		"max_stacks": 6,
		"gold_mult_add": 0.15,
	},
	{
		"file": "chain.tres",
		"id": &"chain",
		"title": "连锁弹射",
		"desc": "命中后弹射 1 次（后续伤害 60%）",
		"rarity": 2,
		"max_stacks": 3,
		"chain_add": 1,
	},
	{
		"file": "ricochet.tres",
		"id": &"ricochet",
		"title": "折返弹道",
		"desc": "子弹飞到射程边缘折返 1 次（每次伤害 75%）",
		"rarity": 2,
		"max_stacks": 3,
		"ricochet_add": 1,
	},
	{
		"file": "spread.tres",
		"id": &"spread",
		"title": "扩散射击",
		"desc": "散射张角 +18°，覆盖更广",
		"rarity": 1,
		"max_stacks": 4,
		"spread_add": 0.314,
	},
	{
		"file": "fire_range.tres",
		"id": &"fire_range",
		"title": "长管准星",
		"desc": "锁定射程 +12%",
		"rarity": 0,
		"max_stacks": 5,
		"fire_range_add": 0.12,
	},
]


func write_all(_root: String = "") -> int:
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		assert(DirAccess.make_dir_recursive_absolute(abs_dir) == OK)
	var dir := DirAccess.open(abs_dir)
	assert(dir != null, "无法创建升级卡目录")
	for card in CARDS:
		var f := FileAccess.open(abs_dir.path_join(card["file"]), FileAccess.WRITE)
		assert(f != null, "无法写入 " + str(card["file"]))
		f.store_string(_to_tres(card))
		f.close()
	return CARDS.size()


func _to_tres(card: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("[gd_resource type=\"Resource\" script_class=\"UpgradeData\" load_steps=2 format=3]")
	lines.append("")
	lines.append("[ext_resource type=\"Script\" path=\"res://scripts/data/upgrade_data.gd\" id=\"1_upgrade\"]")
	lines.append("")
	lines.append("[resource]")
	lines.append("script = ExtResource(\"1_upgrade\")")
	lines.append("id = &\"%s\"" % card["id"])
	lines.append("title = \"%s\"" % card["title"])
	lines.append("description = \"%s\"" % card["desc"])
	lines.append("rarity = %d" % card["rarity"])
	lines.append("max_stacks = %d" % card["max_stacks"])
	for key in [
		"damage_mult_add",
		"fire_rate_mult_add",
		"projectile_count_add",
		"crit_chance_add",
		"pierce_add",
		"max_health_add",
		"regen_add",
		"xp_mult_add",
		"damage_reduction_add",
		"lifesteal_add",
		"fire_range_add",
		"projectile_speed_add",
		"slow_on_hit_add",
		"kill_heal_add",
		"crit_damage_add",
		"armor_pen_add",
		"gold_mult_add",
		"chain_add",
		"ricochet_add",
		"spread_add",
	]:
		if card.has(key):
			lines.append("%s = %s" % [key, _fmt(card[key])])
	return "\n".join(lines) + "\n"


func _fmt(value: Variant) -> String:
	if value is int:
		return str(value)
	return str(float(value))
