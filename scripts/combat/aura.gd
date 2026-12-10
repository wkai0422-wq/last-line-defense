class_name Aura
extends Node2D
## 光环基类：每 tick 对范围内敌人造成伤害，并用半透明圆环占位绘制。

var skill_id: StringName = &""
var radius: float = 200.0
var damage_per_sec: float = 10.0
var tick_interval: float = 0.5
var team: int = 1

var _timer: float = 0.0
var _pulse: float = 0.0

func setup(p_radius: float, p_damage_per_sec: float, p_tick_interval: float) -> void:
	radius = p_radius
	damage_per_sec = p_damage_per_sec
	tick_interval = maxf(p_tick_interval, 0.05)

func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 3.0, TAU)
	_timer = maxf(0.0, _timer - delta)
	if _timer <= 0.0:
		_tick()
		_timer = tick_interval
	queue_redraw()

func _tick() -> void:
	var origin := global_position if is_inside_tree() else position
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var enemy_pos := enemy.global_position if enemy.is_inside_tree() else enemy.position
		if origin.distance_to(enemy_pos) <= radius:
			enemy.take_damage(damage_per_sec * tick_interval)

func _aura_color() -> Color:
	match String(skill_id):
		"aura_flame":
			return Color(1.0, 0.45, 0.22)
		"aura_frost":
			return Color(0.45, 0.88, 1.0)
		"aura_sanctuary":
			return Color(1.0, 0.88, 0.44)
		"aura_war_drum":
			return Color(1.0, 0.36, 0.42)
	return Color(0.55, 0.78, 1.0)


func _draw() -> void:
	var c := _aura_color()
	var pulse_r := radius * (1.0 + sin(_pulse) * 0.025)
	draw_circle(Vector2.ZERO, pulse_r, Color(c.r, c.g, c.b, 0.09))
	var circle_tex := ArtAssets.vfx_magic_circle()
	if circle_tex != null:
		var sz := pulse_r * 2.08
		draw_set_transform(Vector2.ZERO, _pulse * 0.22, Vector2.ONE)
		draw_texture_rect(circle_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false,
			Color(c.r, c.g, c.b, 0.44))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 48, Color(c.r, c.g, c.b, 0.48), 2.2)
	draw_arc(Vector2.ZERO, pulse_r * 0.74, _pulse * 0.5, _pulse * 0.5 + PI * 1.4, 32, Color(c.r, c.g, c.b, 0.24), 1.5)
	for i in 4:
		var a := _pulse * 0.6 + TAU * float(i) / 4.0
		var p := Vector2.RIGHT.rotated(a) * pulse_r
		draw_circle(p, 4.5, Color(c.r, c.g, c.b, 0.75))
