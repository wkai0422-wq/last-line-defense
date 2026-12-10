class_name BurstFx
extends Node2D
## 群体技能的地面爆点：一圈迅速扩张并淡出的圆环，播完自毁。纯表现，不参与伤害结算。

const LIFE := 0.35

var radius: float = 150.0
var color: Color = Color(1.0, 0.55, 0.25)
var _age: float = 0.0


func setup(p_radius: float, p_color: Color) -> void:
	radius = p_radius
	color = p_color


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age >= LIFE:
		queue_free()


func _draw() -> void:
	var t := clampf(_age / LIFE, 0.0, 1.0)
	var fade := 1.0 - t * t
	var r := radius * (0.35 + 0.65 * t)
	var tex := ArtAssets.vfx_explosion()
	if tex != null:
		var sz := r * 2.1
		draw_set_transform(Vector2.ZERO, t * 0.8, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false,
			Color(color.r, color.g, color.b, fade * 0.88))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var fill := color
	fill.a = fade * 0.34
	draw_circle(Vector2.ZERO, r, fill)
	var edge := color
	edge.a = fade * 0.88
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, edge, 3.0)
