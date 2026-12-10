class_name RelicPickup
extends Node2D
## 局内道具掉落物：精英/Boss 击杀或普通怪低概率掉落，落地后自动飞向玩家。
## 玩家在本作里不能移动，所以道具必须自己送上门，不能指望玩家走过去捡。

var relic: RelicData = null
var _age: float = 0.0
var _bob: float = 0.0
var _collected: bool = false
var _fly_speed: float = 0.0

## 拾取判定半径。
const PICKUP_RADIUS := 48.0
## 道具存在时间上限，超时消失（避免场上堆满没人捡的道具）。
const LIFETIME := 22.0
## 起飞前的滞空时间：先让玩家看见「掉了什么」，再飞过去。
const LAUNCH_DELAY := 0.5
## 飞行初速与加速度，越飞越快，避免远距离道具拖太久。
const FLY_START_SPEED := 260.0
const FLY_ACCEL := 900.0


func setup(p_relic: RelicData, p_position: Vector2) -> void:
	relic = p_relic
	position = p_position
	_bob = randf() * TAU


func _ready() -> void:
	add_to_group("relic_pickups")


func _process(delta: float) -> void:
	if relic == null:
		queue_free()
		return
	_age += delta
	_bob += delta * 2.4
	if _age >= LIFETIME:
		queue_free()
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		queue_redraw()
		return

	var to_player := player.position - position
	if to_player.length() <= PICKUP_RADIUS:
		_collect()
		return

	# 滞空展示期过后开始追玩家：全距离磁吸，速度随时间递增。
	if _age >= LAUNCH_DELAY:
		_fly_speed = minf(_fly_speed + FLY_ACCEL * delta, 2400.0)
		var step := maxf(_fly_speed, FLY_START_SPEED) * delta
		position += to_player.normalized() * minf(step, to_player.length())
	queue_redraw()


func _collect() -> void:
	if _collected:
		return
	_collected = true
	Relics.collect(relic)
	GameEvents.notice.emit("获得道具：%s" % relic.display_name)
	Sfx.play(&"pickup")
	queue_free()


func _draw() -> void:
	if relic == null:
		return
	var color := relic.rarity_color()
	# 外层脉冲光环，随 _bob 呼吸，方便在密集敌群里一眼看到。
	var pulse := 1.0 + sin(_bob) * 0.12
	draw_circle(Vector2.ZERO, 22.0 * pulse, Color(color.r, color.g, color.b, 0.22))
	draw_arc(Vector2.ZERO, 22.0 * pulse, 0.0, TAU, 24, Color(color.r, color.g, color.b, 0.85), 2.0)
	var tex := ArtAssets.pickup_relic()
	if tex != null:
		var sz := 38.0 * pulse
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)
	else:
		# 内层菱形，与圆形的金币区分开。
		var r := 12.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -r), Vector2(r, 0), Vector2(0, r), Vector2(-r, 0),
		]), color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -r * 0.45), Vector2(r * 0.45, 0), Vector2(0, r * 0.45), Vector2(-r * 0.45, 0),
		]), Color(1, 1, 1, 0.9))
	# 即将消失时闪烁提示。
	if _age > LIFETIME - 3.0 and fmod(_age, 0.3) < 0.15:
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 24, Color(1, 1, 1, 0.6), 2.0)
