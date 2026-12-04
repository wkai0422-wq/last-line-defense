class_name ArenaBackground
extends Node2D
## 竞技场背景：霓虹暗黑风格的纯 _draw 绘制，无任何素材。
## 分三段语义：顶部警戒区（敌人从这里压下来）、中部交火区、底部防线区（玩家所在）。


func _draw() -> void:
	var size := GameConfig.VIEW_SIZE
	var base_y := GameConfig.PLAYER_ANCHOR_Y + 60.0
	var fire_line := GameConfig.VIEW_SIZE.y * 0.26

	# 纵向渐变底：上方更深（虚空感），下方略亮（防线有光）
	var bands := 24
	for i in bands:
		var t := float(i) / float(bands - 1)
		var c := Color(0.045, 0.052, 0.082).lerp(Color(0.085, 0.095, 0.140), t)
		draw_rect(Rect2(0, size.y * t, size.x, size.y / float(bands) + 1.0), c)

	# 警戒区极淡红晕：暗示敌人来向
	draw_rect(Rect2(0, 0, size.x, fire_line), Color(0.55, 0.14, 0.18, 0.055))
	# 防线区极淡蓝晕：暗示玩家阵地
	draw_rect(Rect2(0, base_y, size.x, size.y - base_y), Color(0.18, 0.38, 0.72, 0.085))

	# 网格：间距放大到 160，透明度提高，减少「方格纸」感
	var step := 160.0
	var grid_color := Color(1, 1, 1, 0.055)
	var x := step
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), grid_color, 1.0)
		x += step
	var y := step
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), grid_color, 1.0)
		y += step

	# 左右边界改虚线，避免和实体抢视觉权重
	_draw_dashed_v(GameConfig.ARENA_LEFT, size.y, Color(0.38, 0.58, 0.95, 0.32), 2.0, 18.0, 14.0)
	_draw_dashed_v(GameConfig.ARENA_RIGHT, size.y, Color(0.38, 0.58, 0.95, 0.32), 2.0, 18.0, 14.0)

	# 底部防线：实线 + 下方渐隐光带，作为「守住这条线」的视觉锚
	draw_rect(Rect2(0, base_y, size.x, 3.0), Color(0.42, 0.74, 1.0, 0.55))
	draw_rect(Rect2(0, base_y + 3.0, size.x, 26.0), Color(0.30, 0.58, 1.0, 0.12))


func _draw_dashed_v(x: float, height: float, color: Color, width: float,
		dash: float, gap: float) -> void:
	var y := 0.0
	while y < height:
		draw_line(Vector2(x, y), Vector2(x, minf(y + dash, height)), color, width)
		y += dash + gap
