class_name SkillData
extends Resource
## 技能数据：纯数据驱动，按等级线性成长。数值字段存“每级增量”，
## 最终值由技能层/羁绊层在运行期按等级合并，此处只定义模板与描述。

enum Category { SUMMON, BODY, SPELL, PHYSICAL, AOE, SINGLE, AURA }
enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var category: int = Category.SPELL
@export var rarity: Rarity = Rarity.COMMON
@export var max_level: int = 5
@export var is_passive: bool = false
@export var cooldown: float = 0.0
@export var tags: PackedStringArray = []

@export_group("效果数值（每级增量）")
@export var damage_per_level: float = 0.0
@export var damage_mult_per_level: float = 0.0
@export var summon_count: int = 0
@export var summon_health_per_level: float = 0.0
@export var summon_damage_per_level: float = 0.0
@export var aura_radius_per_level: float = 0.0
@export var aura_damage_per_level: float = 0.0
@export var stat_bonus_key: StringName = &""
@export var stat_bonus_per_level: float = 0.0
@export var negative_effect: String = ""

func category_name() -> String:
	match category:
		Category.SUMMON:
			return "召唤物"
		Category.BODY:
			return "练体"
		Category.SPELL:
			return "法术"
		Category.PHYSICAL:
			return "物理"
		Category.AOE:
			return "群体"
		Category.SINGLE:
			return "单体"
		Category.AURA:
			return "光环"
	return "未知"

func rarity_name() -> String:
	match rarity:
		Rarity.COMMON:
			return "普通"
		Rarity.RARE:
			return "稀有"
		Rarity.EPIC:
			return "史诗"
	return "未知"

func rarity_color() -> Color:
	match rarity:
		Rarity.COMMON:
			return Color(0.78, 0.82, 0.90)
		Rarity.RARE:
			return Color(0.42, 0.72, 1.0)
		Rarity.EPIC:
			return Color(0.86, 0.55, 1.0)
	return Color.WHITE

func description_at_level(lv: int) -> String:
	var parts: PackedStringArray = [description]
	if damage_per_level != 0.0:
		parts.append("伤害 +%d" % int(damage_per_level * lv))
	if damage_mult_per_level != 0.0:
		parts.append("伤害倍率 +%.1f%%" % (damage_mult_per_level * lv * 100.0))
	if summon_count > 0:
		parts.append("召唤数量 %d" % summon_count)
	if summon_health_per_level != 0.0:
		parts.append("召唤生命 +%d" % int(summon_health_per_level * lv))
	if summon_damage_per_level != 0.0:
		parts.append("召唤伤害 +%d" % int(summon_damage_per_level * lv))
	if aura_radius_per_level != 0.0:
		parts.append("光环半径 +%d" % int(aura_radius_per_level * lv))
	if aura_damage_per_level != 0.0:
		parts.append("光环伤害 +%d" % int(aura_damage_per_level * lv))
	if stat_bonus_key != &"" and stat_bonus_per_level != 0.0:
		parts.append("%s +%s" % [_stat_label(stat_bonus_key), _fmt_bonus(stat_bonus_per_level * lv)])
	if negative_effect != "":
		parts.append("代价：%s" % negative_effect)
	return " ｜ ".join(parts)


## stat_bonus_key 是程序内部字段名，展示时要换成玩家看得懂的说法。
func _stat_label(key: StringName) -> String:
	match key:
		&"damage_mult":
			return "伤害"
		&"fire_rate_mult":
			return "射速"
		&"crit_chance":
			return "暴击率"
		&"crit_mult":
			return "暴击伤害"
		&"max_health":
			return "最大生命"
		&"regen_per_second":
			return "每秒回血"
		&"damage_reduction":
			return "减伤"
		&"projectile_count":
			return "弹道"
		&"pierce":
			return "穿透"
		&"fire_range":
			return "射程"
		&"projectile_speed":
			return "弹速"
		&"lifesteal":
			return "吸血"
		&"move_speed":
			return "移速"
	return String(key)


## 小于 1 的增量按百分比展示，避免出现「暴击率 +0」这种没信息量的文字。
func _fmt_bonus(value: float) -> String:
	if absf(value) < 1.0:
		return "%.0f%%" % (value * 100.0)
	return "%d" % int(round(value))
