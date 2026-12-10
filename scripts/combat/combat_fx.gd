class_name CombatFx
extends Node2D
## 战斗粒子层：受击火星、击杀爆裂、暴击闪光、命中光圈、贯穿轨迹、金币拾取。
## 全部用 _draw 程序化绘制，无任何素材；粒子在暂停下继续推进（PROCESS_MODE_ALWAYS），
## 这样首卡 / 首店的暂停叠层下也不会冻住残影。
## 用法：CombatFx.burst(get_tree(), ...)，节点会自己挂到 "FloatingText" 图层并自毁。

var _parts: Array[Dictionary] = []
var _age := 0.0


static func _layer(tree: SceneTree) -> Node:
	if tree == null or tree.current_scene == null:
		return null
	var layer := tree.current_scene.find_child("FloatingText", true, false)
	if layer != null:
		return layer
	var world := tree.current_scene.find_child("World", true, false)
	return world if world != null else tree.current_scene


static func burst(tree: SceneTree, center: Vector2, color: Color, kind: StringName = &"kill") -> void:
	var layer := _layer(tree)
	if layer == null:
		return
	var fx := CombatFx.new()
	fx.position = center
	fx.z_index = 210
	layer.add_child(fx)
	fx._seed(kind, color)


func _seed(kind: StringName, color: Color) -> void:
	match kind:
		&"hit":
			for i in 5:
				_parts.append(_spark(color, 130.0, 0.16, 3.2))
		&"crit":
			for i in 10:
				_parts.append(_spark(color.lightened(0.3), 240.0, 0.26, 4.2))
			_parts.append(_ring(color.lightened(0.4), 8.0, 52.0, 0.30, 3.0))
			_parts.append(_flare(color.lightened(0.25), 54.0, 0.22))
		&"kill":
			for i in 12:
				_parts.append(_spark(color, 190.0, 0.34, 4.6))
			_parts.append(_ring(color, 6.0, 40.0, 0.36, 2.5))
			_parts.append(_flare(color, 44.0, 0.24))
		&"elite":
			for i in 22:
				_parts.append(_spark(color.lightened(0.2), 300.0, 0.5, 5.5))
			_parts.append(_ring(color, 12.0, 110.0, 0.5, 4.0))
			_parts.append(_ring(Color(1, 1, 1), 6.0, 70.0, 0.36, 2.5))
			_parts.append(_flare(color.lightened(0.2), 115.0, 0.38))
		&"pierce":
			_parts.append(_line(color, 300.0, 0.24, 5.0))
			for i in 6:
				_parts.append(_spark(color, 110.0, 0.2, 3.0))
		&"coin":
			for i in 6:
				_parts.append(_spark(Color(1.0, 0.86, 0.4), 120.0, 0.26, 3.0))
		_:
			for i in 8:
				_parts.append(_spark(color, 150.0, 0.26, 3.6))
	if _parts.is_empty():
		queue_free()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _spark(color: Color, speed: float, life: float, size: float) -> Dictionary:
	var ang := randf() * TAU
	return {
		"kind": 0,
		"pos": Vector2.ZERO,
		"vel": Vector2.RIGHT.rotated(ang) * randf_range(speed * 0.45, speed),
		"life": randf_range(life * 0.7, life),
		"age": 0.0,
		"size": randf_range(size * 0.6, size),
		"color": color,
	}


func _ring(color: Color, from_r: float, to_r: float, life: float, width: float) -> Dictionary:
	return {
		"kind": 1,
		"pos": Vector2.ZERO,
		"vel": Vector2.ZERO,
		"life": life,
		"age": 0.0,
		"from": from_r,
		"to": to_r,
		"width": width,
		"color": color,
	}


func _line(color: Color, length: float, life: float, width: float) -> Dictionary:
	return {
		"kind": 2,
		"pos": Vector2.ZERO,
		"vel": Vector2.ZERO,
		"life": life,
		"age": 0.0,
		"len": length,
		"width": width,
		"color": color,
	}


func _flare(color: Color, size: float, life: float) -> Dictionary:
	return {
		"kind": 3,
		"pos": Vector2.ZERO,
		"vel": Vector2.ZERO,
		"life": life,
		"age": 0.0,
		"size": size,
		"angle": randf() * TAU,
		"color": color,
	}


func _process(delta: float) -> void:
	_age += delta
	var alive := false
	for p in _parts:
		p["age"] = p["age"] + delta
		if p["age"] < p["life"]:
			alive = true
		if p["kind"] == 0:
			p["pos"] = p["pos"] + (p["vel"] as Vector2) * delta
			p["vel"] = (p["vel"] as Vector2) * pow(0.02, delta)
	if not alive or _age > 1.2:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for p in _parts:
		var t := clampf(p["age"] / maxf(p["life"], 0.001), 0.0, 1.0)
		var alpha := (1.0 - t) * (1.0 - t)
		var color: Color = p["color"]
		match int(p["kind"]):
			0:
				var pos: Vector2 = p["pos"]
				var size: float = p["size"] * (1.0 - t * 0.6)
				draw_circle(pos, size * 2.0, Color(color.r, color.g, color.b, alpha * 0.28))
				draw_circle(pos, size, Color(color.r, color.g, color.b, alpha))
			1:
				var r: float = lerpf(p["from"], p["to"], 1.0 - pow(1.0 - t, 2.0))
				draw_arc(Vector2.ZERO, r, 0.0, TAU, 32,
					Color(color.r, color.g, color.b, alpha), p["width"] * (1.0 - t * 0.5))
			2:
				var len: float = p["len"] * (0.4 + 0.6 * t)
				draw_line(Vector2(0, -len * 0.5), Vector2(0, len * 0.5),
					Color(color.r, color.g, color.b, alpha), p["width"] * (1.0 - t))
			3:
				var tex := ArtAssets.vfx_explosion()
				if tex != null:
					var sz: float = float(p["size"]) * (0.45 + 0.65 * t)
					draw_set_transform(Vector2.ZERO, float(p["angle"]) + t * 0.7, Vector2.ONE)
					draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false,
						Color(color.r, color.g, color.b, alpha * 0.85))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 命中火星：普攻打中敌人时的轻量反馈。
static func hit(tree: SceneTree, center: Vector2, color: Color, is_crit: bool) -> void:
	burst(tree, center, color, &"crit" if is_crit else &"hit")


## 击杀爆裂：普通怪 / 精英 / Boss 分别给不同量级。
static func kill(tree: SceneTree, center: Vector2, color: Color, is_special: bool) -> void:
	burst(tree, center, color, &"elite" if is_special else &"kill")
