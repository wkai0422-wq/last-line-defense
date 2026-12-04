class_name RelicData
extends Resource
## 一个局内道具：消耗品（立即生效）或羁绊收集品（永久持有并计入标签）。
## 收集品词条沿用 EquipItem 的 bonus_* 命名，便于 UI 与结算复用同一套字段。

enum Kind { CONSUMABLE, COLLECTIBLE }

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var rarity: int = Rarity.COMMON
@export var price: int = 15
@export var kind: int = Kind.CONSUMABLE
## 羁绊标签，如 ["fire"]、["guard"]；收集品据此参与羁绊计数。
@export var tags: PackedStringArray = []

# --- 消耗品效果 ---
## 立即回复的生命值。
@export var heal_amount: float = 0.0
## 临时伤害增益（加算到 RunState 的临时层，持续 duration 秒）。
@export var damage_buff: float = 0.0
## 临时效果持续时间（秒）。
@export var duration: float = 0.0

# --- 收集品效果（增量，直接加在羁绊层）---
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


func is_consumable() -> bool:
	return kind == Kind.CONSUMABLE


## 词条列表，形如 ["伤害 +15%", "回血 +2.0/s"]，供 UI 显示。
func affix_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	if heal_amount > 0.0:
		lines.append("回复 %d" % int(round(heal_amount)))
	if not is_zero_approx(damage_buff):
		lines.append("伤害 +%d%%（%.0f 秒）" % [int(round(damage_buff * 100.0)), duration])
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
	if not tags.is_empty():
		lines.append("羁绊 [%s]" % " ".join(tags))
	return lines


func summary() -> String:
	return " / ".join(affix_lines())
