class_name EquipItem
extends Resource
## 一件装备：名称 + 稀有度 + 若干词条加成。
## 商店出售时用 price 结算，出售返还 50%。

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName = &""
@export var display_name: String = ""
@export var rarity: int = Rarity.COMMON
@export var price: int = 10
## 用途标签：用一句用途说明这件装备补什么（「群伤」「覆盖」「持续输出」「输出」「生存」）。
## 留空时商店不显示标签行，随机装备不受影响。
@export var purpose_tag: String = ""

## 词条（flat 或百分比叠加，直接加在 equip_* 层）。
@export var bonus_damage_mult: float = 0.0
@export var bonus_fire_rate_mult: float = 0.0
@export var bonus_crit_chance: float = 0.0
@export var bonus_crit_damage: float = 0.0
@export var bonus_max_health: float = 0.0
@export var bonus_regen: float = 0.0
@export var bonus_xp_mult: float = 0.0
@export var bonus_damage_reduction: float = 0.0
@export var bonus_projectile_count: int = 0
@export var bonus_pierce: int = 0
@export var bonus_fire_range: float = 0.0
@export var bonus_projectile_speed: float = 0.0
@export var bonus_pickup: float = 0.0
@export var bonus_lifesteal: float = 0.0
@export var bonus_slow: float = 0.0
@export var bonus_armor_pen: float = 0.0
@export var bonus_gold_mult: float = 0.0
@export var bonus_chain: int = 0
@export var bonus_ricochet: int = 0
@export var bonus_spread: float = 0.0


func rarity_name() -> String:
	match rarity:
		Rarity.RARE:
			return "稀有"
		Rarity.EPIC:
			return "史诗"
		_:
			return "普通"


func rarity_color() -> Color:
	match rarity:
		Rarity.RARE:
			return Color(0.42, 0.72, 1.0)
		Rarity.EPIC:
			return Color(0.86, 0.55, 1.0)
		_:
			return Color(0.78, 0.82, 0.90)


## 词条列表，形如 ["伤害 +15%", "暴击 +5%"]，供 UI 显示。
func affix_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if not is_zero_approx(bonus_damage_mult):
		lines.append("伤害 +%d%%" % int(round(bonus_damage_mult * 100.0)))
	if not is_zero_approx(bonus_fire_rate_mult):
		lines.append("射速 +%d%%" % int(round(bonus_fire_rate_mult * 100.0)))
	if not is_zero_approx(bonus_crit_chance):
		lines.append("暴击 +%d%%" % int(round(bonus_crit_chance * 100.0)))
	if not is_zero_approx(bonus_crit_damage):
		lines.append("暴伤 +%d%%" % int(round(bonus_crit_damage * 100.0)))
	if not is_zero_approx(bonus_max_health):
		lines.append("生命 +%d" % int(round(bonus_max_health)))
	if not is_zero_approx(bonus_regen):
		lines.append("回血 +%.1f/s" % bonus_regen)
	if not is_zero_approx(bonus_xp_mult):
		lines.append("经验 +%d%%" % int(round(bonus_xp_mult * 100.0)))
	if not is_zero_approx(bonus_damage_reduction):
		lines.append("减伤 +%d%%" % int(round(bonus_damage_reduction * 100.0)))
	if bonus_projectile_count != 0:
		lines.append("弹道 +%d" % bonus_projectile_count)
	if bonus_pierce != 0:
		lines.append("穿透 +%d" % bonus_pierce)
	if not is_zero_approx(bonus_fire_range):
		lines.append("射程 +%d%%" % int(round(bonus_fire_range * 100.0)))
	if not is_zero_approx(bonus_projectile_speed):
		lines.append("弹速 +%d%%" % int(round(bonus_projectile_speed * 100.0)))
	if not is_zero_approx(bonus_pickup):
		lines.append("拾取 +%d%%" % int(round(bonus_pickup * 100.0)))
	if not is_zero_approx(bonus_lifesteal):
		lines.append("吸血 +%.1f%%" % (bonus_lifesteal * 100.0))
	if not is_zero_approx(bonus_slow):
		lines.append("减速 +%d%%" % int(round(bonus_slow * 100.0)))
	if not is_zero_approx(bonus_armor_pen):
		lines.append("破甲 +%d%%" % int(round(bonus_armor_pen * 100.0)))
	if not is_zero_approx(bonus_gold_mult):
		lines.append("金币 +%d%%" % int(round(bonus_gold_mult * 100.0)))
	if bonus_chain != 0:
		lines.append("弹射 +%d" % bonus_chain)
	if bonus_ricochet != 0:
		lines.append("反弹 +%d" % bonus_ricochet)
	if bonus_spread > 0.0:
		lines.append("散射 +%d°" % int(round(rad_to_deg(bonus_spread))))
	return lines


func summary() -> String:
	return " / ".join(affix_lines())
