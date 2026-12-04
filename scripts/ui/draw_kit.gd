class_name DrawKit
extends RefCounted
## 程序化绘制工具集：统一描边、辉光、圆角等重复画法。
## 霓虹暗黑风格的核心是「暗底 + 亮体 + 深色描边」，描边把实体从背景里抠出来。


## 带深色描边的实心圆。outline 宽度画在半径外侧，不影响逻辑碰撞半径。
static func circle_ol(canvas: CanvasItem, center: Vector2, radius: float,
		fill: Color, outline_width: float = 3.0,
		outline: Color = Color(0.02, 0.03, 0.05, 0.92)) -> void:
	canvas.draw_circle(center, radius + outline_width, outline)
	canvas.draw_circle(center, radius, fill)


## 双层辉光圆：外层大而淡，内层小而亮，模拟霓虹发光。
static func glow_circle(canvas: CanvasItem, center: Vector2, radius: float,
		color: Color, spread: float = 1.7, alpha: float = 0.16) -> void:
	canvas.draw_circle(center, radius * spread, Color(color.r, color.g, color.b, alpha * 0.55))
	canvas.draw_circle(center, radius * (1.0 + (spread - 1.0) * 0.45),
		Color(color.r, color.g, color.b, alpha))


## 亮色细环，用于稀有度 / 状态提示。
static func ring(canvas: CanvasItem, center: Vector2, radius: float,
		color: Color, width: float = 2.0, segments: int = 28) -> void:
	canvas.draw_arc(center, radius, 0.0, TAU, segments, color, width)


## 带描边的菱形（道具掉落物用）。
static func diamond_ol(canvas: CanvasItem, center: Vector2, radius: float,
		fill: Color, outline_width: float = 2.5,
		outline: Color = Color(0.02, 0.03, 0.05, 0.92)) -> void:
	var outer := radius + outline_width
	var outline_pts := PackedVector2Array([
		center + Vector2(0, -outer), center + Vector2(outer, 0),
		center + Vector2(0, outer), center + Vector2(-outer, 0),
	])
	canvas.draw_colored_polygon(outline_pts, outline)
	var inner := PackedVector2Array([
		center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0),
	])
	canvas.draw_colored_polygon(inner, fill)
