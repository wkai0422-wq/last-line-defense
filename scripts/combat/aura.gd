class_name Aura
extends Node2D
## 光环基类：每 tick 对范围内敌人造成伤害，并用半透明圆环占位绘制。

var radius: float = 200.0
var damage_per_sec: float = 10.0
var tick_interval: float = 0.5
var team: int = 1

var _timer: float = 0.0

func setup(p_radius: float, p_damage_per_sec: float, p_tick_interval: float) -> void:
	radius = p_radius
	damage_per_sec = p_damage_per_sec
	tick_interval = maxf(p_tick_interval, 0.05)

func _process(delta: float) -> void:
	_timer = maxf(0.0, _timer - delta)
	if _timer <= 0.0:
		_tick()
		_timer = tick_interval

func _tick() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		if position.distance_to(enemy.position) <= radius:
			enemy.take_damage(damage_per_sec * tick_interval)

func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, Color(0.6, 0.6, 1.0, 0.12))
	draw_circle(Vector2.ZERO, radius, Color(0.6, 0.6, 1.0, 0.35), 2.0)
	draw_circle(Vector2.ZERO, 6.0, Color(0.6, 0.6, 1.0, 0.9))
