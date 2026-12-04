class_name MetaUpgrade
extends RefCounted
## 永久升级（记忆点）定义表。
## 只描述数据与数值换算，不引用 RunState，避免和 autoload 形成循环依赖。

const POWER := &"power"
const RAPID := &"rapid"
const VIGOR := &"vigor"
const FORTUNE := &"fortune"
const INSIGHT := &"insight"
const ARSENAL := &"arsenal"

## unit 决定 UI 如何显示每级收益：pct 百分比 / flat 固定值 / flag 开关型。
const DEFS := [
	{"id": POWER, "title": "火力强化", "detail": "初始伤害 +8%", "max_level": 5, "cost": 3, "step": 0.08, "unit": "pct"},
	{"id": RAPID, "title": "射速熟练", "detail": "初始射速 +6%", "max_level": 5, "cost": 3, "step": 0.06, "unit": "pct"},
	{"id": VIGOR, "title": "强健体魄", "detail": "初始生命 +15", "max_level": 5, "cost": 2, "step": 15.0, "unit": "flat"},
	{"id": FORTUNE, "title": "财富嗅觉", "detail": "金币 +15%", "max_level": 4, "cost": 4, "step": 0.15, "unit": "pct"},
	{"id": INSIGHT, "title": "战场直觉", "detail": "初始经验 +10%", "max_level": 4, "cost": 3, "step": 0.10, "unit": "pct"},
	{"id": ARSENAL, "title": "军械库", "detail": "开局随机送 1 件装备", "max_level": 1, "cost": 6, "step": 1.0, "unit": "flag"},
]


static func all() -> Array:
	return DEFS


static func find_def(id: StringName) -> Dictionary:
	for def in DEFS:
		if def["id"] == id:
			return def
	return {}


static func has_id(id: StringName) -> bool:
	return not find_def(id).is_empty()


static func title(id: StringName) -> String:
	return String(find_def(id).get("title", String(id)))


static func max_level(id: StringName) -> int:
	return int(find_def(id).get("max_level", 0))


static func cost(id: StringName) -> int:
	return int(find_def(id).get("cost", 0))


static func step(id: StringName) -> float:
	return float(find_def(id).get("step", 0.0))


## 累计效果值：每级 step × 等级。购买前用它预览下一级收益。
static func effect_for(id: StringName, level: int) -> float:
	return step(id) * float(clampi(level, 0, max_level(id)))


static func is_maxed(id: StringName, level: int) -> bool:
	return level >= max_level(id)


## 形如 "+16%" / "+30" 的单级收益文案，供面板直接显示。
static func step_text(id: StringName) -> String:
	var def := find_def(id)
	if def.is_empty():
		return ""
	match String(def["unit"]):
		"pct":
			return "+%d%%" % int(round(float(def["step"]) * 100.0))
		"flat":
			return "+%d" % int(round(float(def["step"])))
		_:
			return "解锁"
