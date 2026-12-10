class_name MenuArenaPreview
extends Control

var _phase: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_phase = fmod(_phase + delta, TAU)
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.76)
	var enemies: Array[Vector2] = [
		Vector2(size.x * 0.28, size.y * 0.30),
		Vector2(size.x * 0.50, size.y * 0.20),
		Vector2(size.x * 0.72, size.y * 0.32),
	]
	var colors: Array[Color] = [
		Color(0.29, 0.83, 0.70),
		Color(0.94, 0.38, 0.38),
		Color(0.92, 0.65, 0.25),
	]

	for i in enemies.size():
		var target := enemies[i] + Vector2(0.0, sin(_phase + float(i)) * 4.0)
		draw_line(center + Vector2(0.0, -22.0), target + Vector2(0.0, 18.0),
			Color(0.42, 0.82, 1.0, 0.18 + 0.08 * sin(_phase * 1.5 + float(i))), 2.0)
		_draw_enemy(target, colors[i], i)

	var barrier_y := size.y * 0.93
	draw_line(Vector2(size.x * 0.16, barrier_y), Vector2(size.x * 0.84, barrier_y),
		Color(0.39, 0.76, 1.0, 0.48), 2.0)
	for i in 9:
		var x := size.x * 0.18 + float(i) * size.x * 0.08
		draw_line(Vector2(x, barrier_y - 5.0), Vector2(x, barrier_y + 5.0),
			Color(0.51, 0.82, 1.0, 0.36), 1.0)

	var pulse := 1.0 + sin(_phase * 2.0) * 0.045
	DrawKit.glow_circle(self, center, 38.0 * pulse, Color(0.30, 0.68, 1.0), 1.9, 0.26)
	var turret_tex := ArtAssets.player_turret()
	if turret_tex != null:
		var ts := 92.0
		var bob_y := -2.0 * sin(_phase * 2.0)
		draw_texture_rect(turret_tex, Rect2(center + Vector2(-ts * 0.5, -ts * 0.5 + bob_y), Vector2(ts, ts)), false)
	else:
		DrawKit.circle_ol(self, center, 32.0, Color(0.21, 0.44, 0.83), 4.0)
		draw_circle(center, 22.0, Color(0.38, 0.67, 1.0))
		draw_circle(center + Vector2(0.0, -7.0), 12.0, Color(0.70, 0.87, 1.0, 0.85))
		var muzzle := center + Vector2(0.0, -42.0 - 3.0 * sin(_phase * 2.0))
		draw_rect(Rect2(muzzle.x - 6.0, muzzle.y - 20.0, 12.0, 26.0), Color(0.88, 0.93, 1.0))
		draw_circle(muzzle + Vector2(0.0, -16.0), 4.0, Color(1.0, 0.77, 0.38))


func _draw_enemy(center: Vector2, color: Color, shape: int) -> void:
	var radius := 22.0
	DrawKit.glow_circle(self, center, radius, color, 1.65, 0.16)
	var arch := EnemyKindDef.Archetype.RUNNER if shape == 0 else (EnemyKindDef.Archetype.GRUNT if shape == 1 else EnemyKindDef.Archetype.SHOOTER)
	var tex := ArtAssets.enemy_sprite(arch, false)
	if tex != null:
		var sz := radius * 2.6
		draw_texture_rect(tex, Rect2(center - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)
		return
	match shape:
		0:
			DrawKit.diamond_ol(self, center, radius, color, 3.0)
		1:
			draw_rect(Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)),
				Color(0.02, 0.03, 0.05, 0.92))
			draw_rect(Rect2(center - Vector2(radius - 3.0, radius - 3.0),
				Vector2((radius - 3.0) * 2.0, (radius - 3.0) * 2.0)), color)
		2:
			DrawKit.circle_ol(self, center, radius, color, 3.0)
	for side in [-1.0, 1.0]:
		draw_circle(center + Vector2(side * 6.0, -3.0), 2.6, Color(1.0, 0.94, 0.82))
