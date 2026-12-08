class_name Element
extends RefCounted
## 元素类型与克制表。
## 克制采用「环状」结构：火克自然、自然克雷、雷克冰、冰克火，
## 外加圣/暗互为克制、物理与虚空互不克制。
## 克制时伤害 ×WEAK_MULT，被克制时 ×RESIST_MULT，其余 ×1.0。

enum Type { NONE, FIRE, ICE, LIGHTNING, PHYSICAL, POISON, HOLY, DARK, NATURE, VOID }

## 克制关系：攻击方 -> 被克制的目标元素。
const STRONG_AGAINST := {
	Type.FIRE: Type.NATURE,
	Type.NATURE: Type.LIGHTNING,
	Type.LIGHTNING: Type.ICE,
	Type.ICE: Type.FIRE,
	Type.HOLY: Type.DARK,
	Type.DARK: Type.HOLY,
	Type.POISON: Type.NATURE,
	Type.PHYSICAL: Type.ICE,
}

const WEAK_MULT := 1.5
const RESIST_MULT := 0.6

const NAMES := {
	Type.NONE: "无",
	Type.FIRE: "火",
	Type.ICE: "冰",
	Type.LIGHTNING: "雷",
	Type.PHYSICAL: "物理",
	Type.POISON: "毒",
	Type.HOLY: "圣",
	Type.DARK: "暗",
	Type.NATURE: "自然",
	Type.VOID: "虚空",
}

## 元素色按「3 个色温家族 + 亮度分层」组织（见 design/art-direction.md §2.4）。
## 旧色板有 4 处三族撞色（绿/紫/黄各三个挤在一起，RUNNER 青蓝还和冰、玩家蓝同色），
## 同屏分不清"这是谁的什么东西"，所以这里全部按家族重排：
##   热家族：火(中) / 雷(高饱和高亮) / 圣(近白最高亮)
##   冷家族：冰(浅青) / 虚空(亮紫) / 暗(暗紫，与虚空差两个亮度档)
##   绿家族：毒(黄绿高饱和) / 自然(深绿低饱和)
##   中性：物理(暖灰) / 无属性(冷白灰)
const COLORS := {
	Type.NONE: Color(0.902, 0.910, 0.941),
	Type.FIRE: Color(1.0, 0.416, 0.239),
	Type.ICE: Color(0.498, 0.847, 1.0),
	Type.LIGHTNING: Color(1.0, 0.882, 0.302),
	Type.PHYSICAL: Color(0.784, 0.753, 0.682),
	Type.POISON: Color(0.659, 0.878, 0.227),
	Type.HOLY: Color(1.0, 0.965, 0.863),
	Type.DARK: Color(0.478, 0.310, 0.659),
	Type.NATURE: Color(0.184, 0.627, 0.353),
	Type.VOID: Color(0.698, 0.302, 1.0),
}


static func name_of(type_id: int) -> String:
	return NAMES.get(type_id, "无")


static func color_of(type_id: int) -> Color:
	return COLORS.get(type_id, Color(0.85, 0.85, 0.9))


## 攻击元素对被攻击元素的伤害倍率。
static func multiplier(attack: int, defend: int) -> float:
	if attack == Type.NONE or defend == Type.NONE:
		return 1.0
	if attack == defend:
		return RESIST_MULT
	if STRONG_AGAINST.get(attack, Type.NONE) == defend:
		return WEAK_MULT
	if STRONG_AGAINST.get(defend, Type.NONE) == attack:
		return RESIST_MULT
	return 1.0


## 给 UI 用的一句话描述，如「火 克制 自然」。
static func describe(type_id: int) -> String:
	var target: int = STRONG_AGAINST.get(type_id, Type.NONE)
	if target == Type.NONE:
		return name_of(type_id)
	return "%s 克 %s" % [name_of(type_id), name_of(target)]
