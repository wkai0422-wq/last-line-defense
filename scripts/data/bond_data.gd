class_name BondData
extends Resource
## 一条羁绊：按某标签的收集品数量激活，逐档累积 bonus。
## tiers 每档形如 {"count": 2, "description": "...", "bonus": {"bonus_damage_mult": 0.1}}，
## bonus 的 key 直接对应 RunState 的 bond_* 字段名，便于统一累加。

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
## 该羁绊匹配的标签（与 RelicData.tags 对应）。
@export var tag: String = ""
## 档位数组，按 count 升序排列。
@export var tiers: Array = []


## 返回给定标签数量激活到第几档（0 表示未激活），档位从 1 开始计数。
func active_tier(count: int) -> int:
	var tier := 0
	for i in tiers.size():
		if count >= int(tiers[i].get("count", 999)):
			tier = i + 1
	return tier


## 返回第 tier 档（1-based）的 bonus 字典；tier 越界或 <=0 返回空字典。
func bonus_at_tier(tier: int) -> Dictionary:
	if tier <= 0 or tier > tiers.size():
		return {}
	return tiers[tier - 1].get("bonus", {})


func tier_description(tier: int) -> String:
	if tier <= 0 or tier > tiers.size():
		return ""
	return str(tiers[tier - 1].get("description", ""))


func tier_count(tier: int) -> int:
	if tier <= 0 or tier > tiers.size():
		return 0
	return int(tiers[tier - 1].get("count", 0))
