class_name SkillVfx
extends Node2D
## 技能专属视觉特效：闪电链折线、虚空射线、陨石坠落、剑刃风暴、毒雾云、圣光裁决、暗杀交叉斩、冲击波。
## 与 SkillRunner 解耦，纯表现节点，播完自动销毁。

var _kind: StringName = &""
var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _radius: float = 140.0
var _color: Color = Color.WHITE
var _age: float = 0.0
var _duration: float = 0.45
var _seed_points: Array = []


static func spawn(world: Node, kind: StringName, from_pos: Vector2, to_pos: Vector2,
		color: Color, radius: float = 140.0) -> void:
	if world == null:
		return
	var fx := SkillVfx.new()
	fx._kind = kind
	fx._from = from_pos
	fx._to = to_pos
	fx._color = color
	fx._radius = radius
	fx.z_index = 180
	fx._init_effect()
	world.add_child(fx)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _init_effect() -> void:
	match _kind:
		&"spell_lightning":
			_duration = 0.28
			_seed_points = _build_lightning_bolt(_from, _to, 9, 24.0)
		&"spell_void_ray":
			_duration = 0.34
		&"aoe_meteor_rain", &"spell_meteor":
			_duration = 0.52
			var drops := 3 if _kind == &"aoe_meteor_rain" else 1
			for i in drops:
				var off := Vector2.ZERO if drops == 1 else Vector2(randf_range(-58.0, 58.0), randf_range(-42.0, 42.0))
				_seed_points.append({
					"target": _to + off,
					"delay": float(i) * 0.08,
					"start": _to + off + Vector2(120.0, -340.0),
				})
		&"aoe_blade_storm":
			_duration = 0.50
			for i in 4:
				_seed_points.append(TAU * float(i) / 4.0)
		&"aoe_poison_cloud":
			_duration = 1.05
			for i in 10:
				var ang := randf() * TAU
				var dist := randf_range(0.0, _radius * 0.72)
				_seed_points.append({
					"pos": _to + Vector2.RIGHT.rotated(ang) * dist,
					"r": randf_range(16.0, 34.0),
					"rise": randf_range(18.0, 42.0),
					"phase": randf() * TAU,
				})
		&"aoe_shockwave":
			_duration = 0.45
		&"single_judgement":
			_duration = 0.44
		&"single_assassinate":
			_duration = 0.30
		&"single_pierce_shot":
			_duration = 0.26
		_:
			_duration = 0.35


func _build_lightning_bolt(a: Vector2, b: Vector2, segments: int, jitter: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var dir := (b - a)
	var perp := dir.orthogonal().normalized()
	pts.append(a)
	for i in range(1, segments):
		var t := float(i) / float(segments)
		var base_p := a.lerp(b, t)
		pts.append(base_p + perp * randf_range(-jitter, jitter))
	pts.append(b)
	return pts


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / maxf(_duration, 0.001), 0.0, 1.0)
	var fade := 1.0 - t * t
	match _kind:
		&"spell_lightning":
			if _seed_points.size() >= 2:
				var pts: PackedVector2Array = _seed_points
				draw_polyline(pts, Color(_color.r, _color.g, _color.b, fade * 0.45), 11.0, true)
				draw_polyline(pts, Color(0.92, 0.98, 1.0, fade), 4.0, true)
			_draw_tex(ArtAssets.vfx_explosion(), _to, 86.0 * (0.5 + 0.5 * t), Color(_color.r, _color.g, _color.b, fade * 0.85), t * 2.0)
		&"spell_void_ray":
			var w := lerpf(26.0, 4.0, t)
			draw_line(_from, _to, Color(0.68, 0.30, 1.0, fade * 0.38), w * 1.9)
			draw_line(_from, _to, Color(0.95, 0.84, 1.0, fade), w * 0.55)
			draw_circle(_to, lerpf(16.0, 56.0, t), Color(0.72, 0.35, 1.0, fade * 0.35))
			_draw_tex(ArtAssets.vfx_explosion(), _to, 100.0 * (0.6 + 0.4 * t), Color(0.78, 0.42, 1.0, fade), -t * 1.5)
		&"aoe_meteor_rain", &"spell_meteor":
			for drop in _seed_points:
				var dt := clampf((_age - float(drop["delay"])) / (_duration * 0.72), 0.0, 1.0)
				if dt <= 0.0:
					continue
				var target_p: Vector2 = drop["target"]
				var start_p: Vector2 = drop["start"]
				if dt < 0.35:
					var ft := dt / 0.35
					var head := start_p.lerp(target_p, ft)
					var dir_v := (target_p - start_p).normalized()
					for seg in 5:
						var s0 := head - dir_v * float(seg) * 20.0
						var s1 := head - dir_v * float(seg + 1) * 20.0
						var sa := (1.0 - float(seg) / 5.0) * 0.78
						draw_line(s0, s1, Color(1.0, 0.44, 0.16, sa), 14.0 - float(seg) * 2.2)
					_draw_tex(ArtAssets.vfx_explosion(), head, 56.0, Color(1.0, 0.65, 0.28, 0.92), ft * 3.0)
					draw_circle(head, 9.0, Color(1.0, 0.95, 0.76, 0.96))
					_draw_tex(ArtAssets.vfx_magic_circle(), target_p, _radius * 0.75 * (0.4 + 0.6 * ft),
						Color(1.0, 0.42, 0.18, 0.45 * ft), ft * 1.5)
				else:
					var bt := (dt - 0.35) / 0.65
					var bfade := 1.0 - bt * bt
					var r := _radius * (0.35 + 0.65 * bt) * (0.65 if _kind == &"aoe_meteor_rain" else 0.85)
					_draw_tex(ArtAssets.vfx_explosion(), target_p, r * 1.8, Color(1.0, 0.52, 0.22, bfade * 0.92), bt * 0.8)
					draw_arc(target_p, r, 0.0, TAU, 32, Color(1.0, 0.72, 0.35, bfade * 0.8), 3.0)
		&"aoe_blade_storm":
			var circle_tex := ArtAssets.vfx_magic_circle()
			if circle_tex != null:
				_draw_tex(circle_tex, _to, _radius * 1.9, Color(0.95, 0.35, 0.40, fade * 0.45), t * 4.0)
			var slash_tex := ArtAssets.vfx_slash_wave()
			for base_ang in _seed_points:
				var ang := float(base_ang) + t * 5.2
				var pos := _to + Vector2.RIGHT.rotated(ang) * (_radius * 0.42)
				if slash_tex != null:
					_draw_tex(slash_tex, pos, 118.0, Color(1.0, 0.55, 0.55, fade * 0.92), ang + PI * 0.5)
				else:
					draw_arc(_to, _radius * 0.65, ang - 0.55, ang + 0.55, 16, Color(1.0, 0.5, 0.5, fade), 6.0)
		&"aoe_poison_cloud":
			_draw_tex(ArtAssets.vfx_magic_circle(), _to, _radius * 1.75,
				Color(0.38, 0.92, 0.42, fade * 0.28), t * 1.4)
			draw_circle(_to, _radius * (0.85 + 0.15 * sin(t * PI)), Color(0.32, 0.82, 0.35, fade * 0.14))
			draw_arc(_to, _radius, 0.0, TAU, 36, Color(0.55, 0.95, 0.40, fade * 0.42), 2.5)
			for b in _seed_points:
				var bp: Vector2 = b["pos"] + Vector2(0.0, -float(b["rise"]) * t)
				var br := float(b["r"]) * (0.7 + 0.3 * sin(t * 6.0 + float(b["phase"])))
				draw_circle(bp, br, Color(0.45, 0.90, 0.38, fade * 0.30))
				draw_arc(bp, br * 0.7, 0.0, TAU, 16, Color(0.75, 1.0, 0.55, fade * 0.48), 1.5)
		&"aoe_shockwave":
			for ring_i in 2:
				var rt := clampf(t - float(ring_i) * 0.15, 0.0, 1.0)
				if rt <= 0.0:
					continue
				var r := _radius * (0.25 + 0.85 * rt)
				var rfade := (1.0 - rt) * (1.0 - rt)
				draw_circle(_to, r, Color(_color.r, _color.g, _color.b, rfade * 0.18))
				draw_arc(_to, r, 0.0, TAU, 36, Color(0.85, 0.95, 1.0, rfade * 0.9), 4.0)
			_draw_tex(ArtAssets.vfx_explosion(), _to, _radius * 1.45 * (0.4 + 0.6 * t), Color(_color.r, _color.g, _color.b, fade * 0.8), 0.0)
		&"single_judgement":
			var col := Color(1.0, 0.92, 0.52, fade)
			var beam_w := lerpf(34.0, 8.0, t)
			draw_line(_to + Vector2(0, -320.0), _to, Color(col.r, col.g, col.b, fade * 0.45), beam_w * 1.6)
			draw_line(_to + Vector2(0, -320.0), _to, Color(1.0, 0.99, 0.85, fade), beam_w * 0.55)
			_draw_tex(ArtAssets.vfx_magic_circle(), _to, 110.0 * (0.7 + 0.3 * t), col, t * 2.5)
			_draw_tex(ArtAssets.vfx_explosion(), _to, 96.0 * (0.5 + 0.5 * t), col, 0.0)
		&"single_assassinate":
			var slash := ArtAssets.vfx_slash_wave()
			var col := Color(1.0, 0.34, 0.42, fade)
			if slash != null:
				_draw_tex(slash, _to, 130.0 * (0.7 + 0.3 * t), col, PI * 0.25)
				_draw_tex(slash, _to, 130.0 * (0.7 + 0.3 * t), Color(1.0, 0.86, 0.72, fade), -PI * 0.25)
			else:
				draw_line(_to + Vector2(-46, -46), _to + Vector2(46, 46), col, 6.0)
				draw_line(_to + Vector2(46, -46), _to + Vector2(-46, 46), col, 6.0)
		&"single_pierce_shot":
			draw_line(_from, _to, Color(0.45, 0.92, 1.0, fade * 0.42), 14.0 * fade)
			draw_line(_from, _to, Color(1.0, 0.96, 0.72, fade), 4.5 * fade)
			var ang := (_to - _from).angle() + PI * 0.5
			_draw_tex(ArtAssets.vfx_proj_bolt(), _to, 68.0, Color(0.85, 0.98, 1.0, fade), ang)
			_draw_tex(ArtAssets.vfx_explosion(), _to, 76.0 * (0.6 + 0.4 * t), Color(0.65, 0.95, 1.0, fade * 0.85), t * 2.0)


func _draw_tex(tex: Texture2D, center: Vector2, size_px: float, tint: Color, angle: float) -> void:
	if tex == null:
		return
	draw_set_transform(center, angle, Vector2.ONE)
	draw_texture_rect(tex, Rect2(-size_px * 0.5, -size_px * 0.5, size_px, size_px), false, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
