class_name ArenaBackground
extends Node2D
## 竞技场背景：深色底 + 网格 + 左右边界线。纯 _draw，无素材。


func _draw() -> void:
	var size := GameConfig.VIEW_SIZE
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.08, 0.12))
	# 网格
	var step := 80.0
	var grid_color := Color(1, 1, 1, 0.035)
	var x := 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid_color, 1.0)
		x += step
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid_color, 1.0)
		y += step
	# 左右边界
	draw_line(Vector2(GameConfig.ARENA_LEFT, 0), Vector2(GameConfig.ARENA_LEFT, size.y), Color(0.35, 0.55, 0.9, 0.25), 2.0)
	draw_line(Vector2(GameConfig.ARENA_RIGHT, 0), Vector2(GameConfig.ARENA_RIGHT, size.y), Color(0.35, 0.55, 0.9, 0.25), 2.0)
	# 玩家所在防线（底部横条）
	var base_y := GameConfig.PLAYER_ANCHOR_Y + 60.0
	draw_rect(Rect2(0, base_y, size.x, size.y - base_y), Color(0.14, 0.24, 0.42, 0.35))
	draw_line(Vector2(0, base_y), Vector2(size.x, base_y), Color(0.4, 0.7, 1.0, 0.4), 3.0)
