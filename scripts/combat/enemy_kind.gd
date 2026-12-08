class_name EnemyKindDef
extends RefCounted
## 敌人原型：纯数据 + 静态工厂。
## 只描述「是什么」（倍率 / 体型 / 外形 / 行为开关）；刷怪配比与波次曲线留在 EnemySpawner。
## 所有倍率都是相对「当前波次基线」的乘数，由 Enemy.setup() 统一套用。

enum Archetype { GRUNT, RUNNER, BRUTE, SHOOTER, SPLITTER }

var archetype: int = Archetype.GRUNT
var id: StringName = &"grunt"
var label: String = "杂兵"
var health_mult: float = 1.0
var speed_mult: float = 1.0
var damage_mult: float = 1.0
var size_mult: float = 1.0
## 护甲：按比例抵消伤害（0.25 = 减伤 25%）。
var armor: float = 0.0
var body_color: Color = Color(0.86, 0.32, 0.38)
## 大于 0 时悬浮在屏幕该高度比例处，不再向下推进（远程兵）。
var hover_ratio: float = 0.0
var shot_interval: float = 0.0
var shot_speed: float = 0.0
## 弹丸伤害相对接触伤害的倍率，让弹幕随波次成长。
var shot_damage_mult: float = 0.0
## 死亡分裂：分裂数量与小怪血量比例（0 表示不分裂）。
var split_count: int = 0
var split_health_ratio: float = 0.0

static var _cache: Dictionary = {}


static func def_of(archetype_id: int) -> EnemyKindDef:
	if not _cache.has(archetype_id):
		_cache[archetype_id] = _build(archetype_id)
	return _cache[archetype_id]


static func all() -> Array[EnemyKindDef]:
	var list: Array[EnemyKindDef] = []
	for archetype_id in Archetype.values():
		list.append(def_of(archetype_id))
	return list


static func _build(archetype_id: int) -> EnemyKindDef:
	var d := EnemyKindDef.new()
	d.archetype = archetype_id
	match archetype_id:
		Archetype.RUNNER:
			d.id = &"runner"
			d.label = "疾行兵"
			d.health_mult = 0.6
			d.speed_mult = 1.7
			d.damage_mult = 0.8
			d.size_mult = 0.85
			d.body_color = Color(1.0, 0.541, 0.361)
		Archetype.BRUTE:
			d.id = &"brute"
			d.label = "重甲兵"
			d.health_mult = 2.2
			d.speed_mult = 0.6
			d.damage_mult = 1.6
			d.size_mult = 1.35
			d.armor = 0.25
			d.body_color = Color(0.30, 0.32, 0.38)
		Archetype.SHOOTER:
			d.id = &"shooter"
			d.label = "远程兵"
			d.health_mult = 0.9
			d.speed_mult = 0.9
			d.damage_mult = 0.7
			d.size_mult = 1.0
			d.body_color = Color(0.780, 0.482, 1.0)
			d.hover_ratio = 0.34
			d.shot_interval = 2.2
			d.shot_speed = 300.0
			d.shot_damage_mult = 0.6
		Archetype.SPLITTER:
			d.id = &"splitter"
			d.label = "分裂兵"
			d.health_mult = 1.4
			d.speed_mult = 0.9
			d.damage_mult = 1.0
			d.size_mult = 1.05
			d.body_color = Color(0.310, 0.769, 0.416)
			d.split_count = 2
			d.split_health_ratio = 0.4
		_:
			d.id = &"grunt"
			d.label = "杂兵"
	return d
