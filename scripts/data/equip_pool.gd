class_name EquipPool
extends RefCounted
## 装备随机生成器：不依赖外部 .tres，直接按模板 + 词条随机产出 EquipItem。
## 稀有度决定词条数量与数值倍率：普通 1 条、稀有 2 条、史诗 3 条。

const AFFIX_KEYS := [
	"damage", "fire_rate", "crit", "crit_dmg", "health",
	"regen", "xp", "armor", "projectile", "pierce",
	"fire_range", "projectile_speed", "pickup",
	"lifesteal", "slow", "armor_pen", "gold", "chain",
]

## 词条基础数值（普通品质），按稀有度再乘倍率。
const AFFIX_BASE := {
	"damage": 0.10,
	"fire_rate": 0.10,
	"crit": 0.04,
	"crit_dmg": 0.15,
	"health": 12.0,
	"regen": 0.3,
	"xp": 0.08,
	"armor": 0.05,
	"projectile": 1.0,
	"pierce": 1.0,
	"fire_range": 0.10,
	"projectile_speed": 0.10,
	"pickup": 0.125,
	"lifesteal": 0.008,
	"slow": 0.06,
	"armor_pen": 0.08,
	"gold": 0.10,
	"chain": 1.0,
}

const AFFIX_NAMES := {
	"damage": "伤害",
	"fire_rate": "射速",
	"crit": "暴击",
	"crit_dmg": "暴伤",
	"health": "生命",
	"regen": "回血",
	"xp": "经验",
	"armor": "减伤",
	"projectile": "弹道",
	"pierce": "穿透",
	"fire_range": "射程",
	"projectile_speed": "弹速",
	"pickup": "拾取",
	"lifesteal": "吸血",
	"slow": "减速",
	"armor_pen": "破甲",
	"gold": "金币",
	"chain": "弹射",
}

const COUNT_AFFIX_BY_RARITY := {
	EquipItem.Rarity.COMMON: 1,
	EquipItem.Rarity.RARE: 2,
	EquipItem.Rarity.EPIC: 3,
}

const NAME_PREFIX := ["铁质", "青铜", "精钢", "秘银", "符文", "星陨"]
const NAME_SUFFIX := ["护符", "指环", "胸甲", "弹匣", "引擎", "核心", "披风", "刻印"]

var _rng := RandomNumberGenerator.new()
var _counter := 0


func _init() -> void:
	_rng.randomize()


## 生成一件随机装备。wave 用于让价格随波次小幅上浮。
func roll(wave: int = 1, force_rarity: int = -1) -> EquipItem:
	var rarity := force_rarity
	if rarity < 0:
		rarity = _roll_rarity()

	var item := EquipItem.new()
	_counter += 1
	item.id = StringName("eq_%d" % _counter)
	item.rarity = rarity

	var affix_count := 1
	var mult := 1.0
	match rarity:
		EquipItem.Rarity.RARE:
			affix_count = 2
			mult = 1.5
		EquipItem.Rarity.EPIC:
			affix_count = 3
			mult = 2.2

	var keys: Array = AFFIX_KEYS.duplicate()
	_shuffle(keys)
	for i in affix_count:
		var key: String = keys[i]
		_apply_affix(item, key, float(AFFIX_BASE[key]) * mult)

	item.display_name = _make_name(rarity)
	item.price = _make_price(rarity, affix_count, wave)
	return item


func _roll_rarity() -> int:
	var weights := GameConfig.RARITY_WEIGHTS
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var pick := _rng.randf() * total
	var acc := 0.0
	for k in weights:
		acc += float(weights[k])
		if pick <= acc:
			# weights 的 key 是 common / rare / epic
			match String(k):
				"rare":
					return EquipItem.Rarity.RARE
				"epic":
					return EquipItem.Rarity.EPIC
				_:
					return EquipItem.Rarity.COMMON
	return EquipItem.Rarity.COMMON


func _apply_affix(item: EquipItem, key: String, value: float) -> void:
	match key:
		"damage":
			item.bonus_damage_mult = value
		"fire_rate":
			item.bonus_fire_rate_mult = value
		"crit":
			item.bonus_crit_chance = value
		"crit_dmg":
			item.bonus_crit_damage = value
		"health":
			item.bonus_max_health = value
		"regen":
			item.bonus_regen = value
		"xp":
			item.bonus_xp_mult = value
		"armor":
			item.bonus_damage_reduction = value
		"projectile":
			item.bonus_projectile_count = COUNT_AFFIX_BY_RARITY.get(item.rarity, 1)
		"pierce":
			item.bonus_pierce = COUNT_AFFIX_BY_RARITY.get(item.rarity, 1)
		"fire_range":
			item.bonus_fire_range = value
		"projectile_speed":
			item.bonus_projectile_speed = value
		"pickup":
			item.bonus_pickup = value
		"lifesteal":
			item.bonus_lifesteal = value
		"slow":
			item.bonus_slow = value
		"armor_pen":
			item.bonus_armor_pen = value
		"gold":
			item.bonus_gold_mult = value
		"chain":
			item.bonus_chain = COUNT_AFFIX_BY_RARITY.get(item.rarity, 1)


func _make_name(rarity: int) -> String:
	var prefix: String = NAME_PREFIX[_rng.randi_range(0, NAME_PREFIX.size() - 1)]
	var suffix: String = NAME_SUFFIX[_rng.randi_range(0, NAME_SUFFIX.size() - 1)]
	var tag := ""
	match rarity:
		EquipItem.Rarity.RARE:
			tag = "·精制"
		EquipItem.Rarity.EPIC:
			tag = "·传世"
	return prefix + suffix + tag


## 价格档位：普通 25-40 / 稀有 45-70 / 史诗 85-120，波次越靠后取上沿。
func _make_price(rarity: int, _affix_count: int, wave: int) -> int:
	var lo := 25
	var hi := 40
	match rarity:
		EquipItem.Rarity.RARE:
			lo = 45
			hi = 70
		EquipItem.Rarity.EPIC:
			lo = 85
			hi = 120
	# 进度 0..1：第 1 波取下沿，第 10 波取上沿
	var t := clampf(float(wave - 1) / 9.0, 0.0, 1.0)
	return int(round(lerpf(float(lo), float(hi), t)))


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
