extends Node
## 羁绊管理器（autoload 名 Bonds）：按收集品的标签计数计算所有羁绊的激活档位，
## 并汇总出总 bonus 供 RunState 的羁绊层合并。加载 resources/bonds 下的 BondData。

signal bonds_changed

const BONDS_DIR := "res://resources/bonds"

## 所有羁绊定义。
var bonds: Array[BondData] = []
## tag -> 激活档位（0 表示未激活），recompute() 后更新。
var _active_tiers: Dictionary = {}
## tag -> 当前收集数，recompute() 时记录，供 UI 展示「当前 / 下一档」。
var tag_counts: Dictionary = {}
## 分来源登记标签（&"skills" / &"relics"），避免一方重算把另一方清空。
var _sources: Dictionary = {}
## 最近一次 recompute(dict) 传入的主来源。
var _tag_source: Dictionary = {}


func _ready() -> void:
	load_bonds()


## 扫描羁绊目录；目录缺失时静默跳过（保留空池，便于分阶段落地）。
func load_bonds() -> void:
	bonds.clear()
	_active_tiers.clear()
	var dir := DirAccess.open(BONDS_DIR)
	if dir == null:
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var bond := load(BONDS_DIR.path_join(file_name)) as BondData
		if bond != null:
			bonds.append(bond)


func get_by_id(id: StringName) -> BondData:
	for bond in bonds:
		if bond.id == id:
			return bond
	return null


## 根据标签计数重算所有羁绊的激活档位。
## 传入的 p_counts 只是「来源之一」（技能标签或道具标签），
## 内部会与另一来源合并后再算，避免两边互相覆盖导致羁绊凭空消失。
func recompute(p_counts: Dictionary) -> void:
	_tag_source = p_counts.duplicate()
	_apply()


## 单独登记某一来源的标签（技能 / 道具），不覆盖另一来源。
func set_source(source: StringName, counts: Dictionary) -> void:
	_sources[source] = counts.duplicate()
	_apply()


## 按所有已登记来源合并后重算。
func _apply() -> void:
	var merged: Dictionary = {}
	for src in _sources:
		for tag in _sources[src]:
			merged[tag] = int(merged.get(tag, 0)) + int(_sources[src][tag])
	# 兼容旧调用点：recompute(dict) 视为「主来源」，与已有来源合并。
	for tag in _tag_source:
		merged[tag] = int(merged.get(tag, 0)) + int(_tag_source[tag])
	_active_tiers.clear()
	for bond in bonds:
		var count := int(merged.get(bond.tag, 0))
		_active_tiers[bond.id] = bond.active_tier(count)
	tag_counts = merged
	bonds_changed.emit()


## 某条羁绊当前匹配的标签收集数（供 UI 显示进度）。
func count_of(id: StringName) -> int:
	var bond := get_by_id(id)
	if bond == null:
		return 0
	return int(tag_counts.get(bond.tag, 0))


## 返回所有已激活羁绊（含未激活档位为 0 的排除），元素形如 {"bond": BondData, "tier": int}。
func active_bonds() -> Array:
	var result: Array = []
	for bond in bonds:
		var tier := int(_active_tiers.get(bond.id, 0))
		if tier > 0:
			result.append({"bond": bond, "tier": tier})
	return result


## 汇总所有激活羁绊（按各自当前档位，逐档累加）的 bonus 字典。
## bonus 的 key 直接对应 RunState 的 bond_* 字段。
func total_bonus() -> Dictionary:
	var total: Dictionary = {}
	for bond in bonds:
		var tier := int(_active_tiers.get(bond.id, 0))
		if tier <= 0:
			continue
		var bonus: Dictionary = bond.bonus_at_tier(tier)
		for key in bonus:
			total[key] = float(total.get(key, 0.0)) + float(bonus[key])
	return total


## 返回某标签的当前激活档位（0 = 未激活）。
func tier_of(id: StringName) -> int:
	return int(_active_tiers.get(id, 0))
