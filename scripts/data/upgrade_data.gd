class_name UpgradeData
extends Resource
## 一张升级卡的数据：标识、标题、描述、稀有度、可叠加上限与属性增量。
## 数值以“增量”形式记录，由 RunState 累加，避免把成长逻辑写进 UI。

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName = &""
@export var title: String = ""
@export var description: String = ""
@export var rarity: Rarity = Rarity.COMMON
@export var max_stacks: int = 5
## 战术标签：用一句用途说明这卡解决什么问题（「群伤」「覆盖」「持续输出」）。
## 留空时 UI 不显示标签行，普通卡池不受影响。
@export var tactic_tag: String = ""

@export_group("属性增量")
@export var damage_mult_add: float = 0.0
@export var fire_rate_mult_add: float = 0.0
@export var projectile_count_add: int = 0
@export var crit_chance_add: float = 0.0
@export var pierce_add: int = 0
@export var max_health_add: float = 0.0
@export var regen_add: float = 0.0
@export var xp_mult_add: float = 0.0
@export var damage_reduction_add: float = 0.0

@export_group("扩展维度")
## 命中回复：按实际造成伤害的比例回血。
@export var lifesteal_add: float = 0.0
@export var fire_range_add: float = 0.0
@export var projectile_speed_add: float = 0.0
## 命中减速比例与持续时间。
@export var slow_on_hit_add: float = 0.0
@export var kill_heal_add: float = 0.0
## 暴击倍率增量（叠加在 crit_mult 上）。
@export var crit_damage_add: float = 0.0
## 无视目标护甲的比例。
@export var armor_pen_add: float = 0.0
@export var gold_mult_add: float = 0.0
## 命中后弹射次数。
@export var chain_add: int = 0
## 弹道反弹次数：子弹飞到射程边缘折返，可多次命中。
@export var ricochet_add: int = 0
## 额外散射角度（弧度）：弹道张得更开，覆盖面更广但单发更容易打空。
@export var spread_add: float = 0.0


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


func can_stack(current_stacks: int) -> bool:
	return current_stacks < max_stacks
