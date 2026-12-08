class_name GuidedCatalog
extends RefCounted
## 首局引导的固定内容：首次三选一的战术标签、首店的固定商品。
## 引导商品是固定 6 金的成套件，不走 EquipPool 的随机 roll，
## 这样「延续打法 / 补足短板」两件商品的效果和价格在所有存档上完全一致。

const ITEM_SCRIPT := "res://scripts/data/equip_item.gd"


## 固定商品的完整定义：id -> {name, tag, affixes}。
## affixes 的 key 对应 EquipItem 的 bonus_* 字段，value 为词条数值。
const ITEMS := {
	&"pierce_mag": {
		"name": "贯穿弹匣",
		"tag": "群伤",
		"affixes": {"bonus_pierce": 1},
	},
	&"split_mag": {
		"name": "分裂弹匣",
		"tag": "覆盖",
		"affixes": {"bonus_projectile_count": 1},
	},
	&"steady_trigger": {
		"name": "稳压扳机",
		"tag": "持续输出",
		"affixes": {"bonus_fire_rate_mult": 0.12},
	},
	&"power_cell": {
		"name": "能量电池",
		"tag": "输出",
		"affixes": {"bonus_damage_mult": 0.12},
	},
	&"plate_vest": {
		"name": "复合胸甲",
		"tag": "生存",
		"affixes": {"bonus_max_health": 20.0},
	},
}


static func has_item(id: StringName) -> bool:
	return ITEMS.has(id)


## 生成一件引导商品；id 不存在时返回 null，由调用方回退到随机货架。
static func make_item(id: StringName) -> EquipItem:
	if not ITEMS.has(id):
		return null
	var spec: Dictionary = ITEMS[id]
	var item := EquipItem.new()
	item.id = id
	item.display_name = String(spec["name"])
	item.purpose_tag = String(spec["tag"])
	item.rarity = EquipItem.Rarity.COMMON
	item.price = GameConfig.GUIDED_SHOP_PRICE
	var affixes: Dictionary = spec["affixes"]
	for key in affixes:
		item.set(key, affixes[key])
	return item
