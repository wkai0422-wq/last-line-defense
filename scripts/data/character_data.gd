class_name CharacterData
extends Resource
## 一个可选角色的静态定义：初始属性偏移 + 专属天赋被动 + 技能池权重偏好。
## 初始偏移由 apply_to_run() 折进 RunState 的升级卡层（基准值），
## 天赋数值写入 RunState 独立的天赋层，避免被装备/升级卡重算覆盖。

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## 程序化绘制时区分角色的主色。
@export var theme_color: Color = Color(0.85, 0.85, 0.9)

# --- 初始属性偏移（相对基准的增量，不是绝对值）---
@export var start_damage_mult: float = 0.0
@export var start_fire_rate_mult: float = 0.0
@export var start_crit_chance: float = 0.0
@export var start_max_health: float = 0.0
@export var start_regen: float = 0.0
@export var start_damage_reduction: float = 0.0
@export var start_projectile_count: int = 0
@export var start_pierce: int = 0
## 射程倍率：1.0 为基准（约 900px，覆盖屏幕纵向 2/3）。
## 短射程角色爆发更高，长射程角色更安全但单发伤害偏低。
@export var start_fire_range_mult: float = 1.0
## 主元素：子弹默认携带的元素，命中时按克制表结算。
@export var element_type: int = Element.Type.NONE

# --- 专属天赋被动 ---
@export var talent_name: String = ""
@export var talent_description: String = ""
@export var talent_positive: String = ""
@export var talent_negative: String = ""

## 天赋数值层（乘算型默认 1.0，加算型默认 0.0）。
@export var talent_damage_mult: float = 1.0
@export var talent_fire_rate_mult: float = 1.0
## 暴击倍率乘子：2.0 表示暴击伤害翻倍。
@export var talent_crit_mult: float = 1.0
@export var talent_crit_chance_delta: float = 0.0
@export var talent_crit_damage: float = 0.0
@export var talent_max_health: float = 0.0
@export var talent_regen: float = 0.0
## 受到伤害的倍率：>1 表示更脆。
@export var talent_damage_taken_mult: float = 1.0
@export var talent_aura_radius_mult: float = 1.0
@export var talent_skill_damage_mult: float = 1.0

## 技能池类别权重，如 {"SUMMON": 1.5, "SPELL": 2.0}，缺省类别权重为 1.0。
@export var skill_pool_weights: Dictionary = {}


## 把初始偏移折进 RunState：基准属性走升级卡层，天赋数值走天赋层。
func apply_to_run(run: RunState) -> void:
	run.character_id = id
	run.damage_mult += start_damage_mult
	run.fire_rate_mult += start_fire_rate_mult
	run.crit_chance += start_crit_chance
	run.max_health_bonus += start_max_health
	run.regen_per_second += start_regen
	run.damage_reduction += start_damage_reduction
	run.projectile_count += start_projectile_count
	run.pierce += start_pierce
	# 射程是倍率型字段，用加算偏移表达（0.0 表示基准）。
	run.fire_range_bonus += start_fire_range_mult - 1.0
	run.character_element = element_type

	run.talent_damage_mult = talent_damage_mult
	run.talent_fire_rate_mult = talent_fire_rate_mult
	run.talent_crit_mult = talent_crit_mult
	run.talent_crit_chance = talent_crit_chance_delta
	run.talent_crit_damage = talent_crit_damage
	run.talent_max_health = talent_max_health
	run.talent_regen = talent_regen
	run.talent_damage_taken_mult = talent_damage_taken_mult
	run.talent_aura_radius_mult = talent_aura_radius_mult
	run.talent_skill_damage_mult = talent_skill_damage_mult
	run.stat_changed.emit()
