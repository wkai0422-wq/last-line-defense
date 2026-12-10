class_name GoldPickup
extends Node2D
## 金币掉落物：短暂停留后向玩家漂移，进入拾取半径后加速。
## settle() 让仍在场的金币立刻入账（首波结束开店前结清，保证首店余额确定）。

var value: int = 1
var _age: float = 0.0
var _target: Node2D = null
var _spin: float = 0.0


func setup(p_value: int, p_position: Vector2) -> void:
	value = p_value
	position = p_position
	_spin = randf() * TAU


func _ready() -> void:
	add_to_group("gold_pickups")


func _process(delta: float) -> void:
	_age += delta
	_spin += delta * 6.0

	if _target == null or not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as Node2D

	if _age >= GameConfig.GOLD_MAGNET_DELAY and _target != null:
		var to_target := _target.global_position - global_position
		var dist := to_target.length()
		if dist < 26.0:
			_collect()
			return
		var radius := GameConfig.BASE_PICKUP_RADIUS * RunState.total_pickup_mult()
		var speed := GameConfig.GOLD_MAGNET_SPEED if dist <= radius else GameConfig.GOLD_DRIFT_SPEED
		global_position += to_target.normalized() * minf(speed * delta, dist)

	queue_redraw()


func _collect() -> void:
	RunState.add_gold(RunState.gold_gain(value))
	GameEvents.gold_collected.emit(value, global_position)
	queue_free()


## 立刻入账并消失，不等磁吸（首波结束开店前结清）。
func settle() -> void:
	_collect()


## 结清场上全部金币，返回入账总额。
static func settle_all(tree: SceneTree) -> int:
	var total := 0
	for node in tree.get_nodes_in_group("gold_pickups"):
		var drop := node as GoldPickup
		if drop == null or not drop.is_inside_tree():
			continue
		total += drop.value
		drop.settle()
	return total


func _draw() -> void:
	var r := 9.0 if value < 8 else (12.0 if value < 25 else 16.0)
	var col := Color(1.0, 0.84, 0.32) if value < 8 else (Color(1.0, 0.62, 0.2) if value < 25 else Color(1.0, 0.42, 0.55))
	# 外发光
	draw_circle(Vector2.ZERO, r + 4.0, Color(col.r, col.g, col.b, 0.22))
	# 硬币本体（用旋转的窄椭圆模拟翻转）
	var squash := absf(cos(_spin))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(maxf(squash, 0.18), 1.0))
	var tex := ArtAssets.icon_gold()
	if tex != null:
		var sz := r * 2.5
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color.WHITE if value < 8 else col.lightened(0.18))
	else:
		# 深色描边，让金币在暗底和密集敌群里也能被认出来
		draw_circle(Vector2.ZERO, r + 2.0, Color(0.02, 0.03, 0.05, 0.9))
		draw_circle(Vector2.ZERO, r, col)
		draw_circle(Vector2.ZERO, r * 0.6, col.lightened(0.35))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
