class_name SkillManager
extends Node
## 单局技能状态管理（autoload 名 Skills）：记录每个技能的已学等级，
## 供升级面板抽卡与战斗层读取。不依赖具体技能实现，仅持有 SkillData
## 注册表与等级字典，纯数据层。

signal skill_learned(skill_id: StringName, level: int)
signal skill_upgraded(skill_id: StringName, level: int)

## skill_id -> 已学等级
var learned: Dictionary = {}
## skill_id -> SkillData 注册表（由外部在加载数据后填充）
var _registry: Dictionary = {}

func reset() -> void:
	learned.clear()

## 注册一条 SkillData，以 id 为主键。
func register(skill: SkillData) -> void:
	if skill.id == &"":
		return
	_registry[skill.id] = skill

func get_skill(id: StringName) -> SkillData:
	return _registry.get(id)

func level_of(id: StringName) -> int:
	return int(learned.get(id, 0))

## 未学则 1 级，已学则 +1 级（不超 max_level）。返回新等级；不可升级时返回旧等级。
func learn(skill: SkillData) -> int:
	var id := skill.id
	var lv := level_of(id)
	if lv >= skill.max_level:
		return lv
	lv += 1
	learned[id] = lv
	if lv == 1:
		skill_learned.emit(id, lv)
	else:
		skill_upgraded.emit(id, lv)
	return lv

## 按标签汇总已学技能的总等级：{tag: 总等级数}。供羁绊系统判定档位。
func all_tags() -> Dictionary:
	var tags: Dictionary = {}
	for id in learned.keys():
		var skill := get_skill(id)
		if skill == null:
			continue
		var lv := int(learned[id])
		for tag in skill.tags:
			tags[tag] = int(tags.get(tag, 0)) + lv
	return tags
