class_name ArenaBackground
extends Node2D
## 竞技场背景：使用 9:16 暗夜魔导地面贴图并叠加动态防线光脉冲与边界线，
## 贴图缺失时自动回退到程序化 _draw() 渐变与网格。

var _pulse: float = 0.0


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta * 1.8, TAU)
	if Engine.get_process_frames() % 4 == 0:
		queue_redraw()


func _draw() -> void:
	var size := GameConfig.VIEW_SIZE
	var base_y := GameConfig.PLAYER_ANCHOR_Y + 60.0
	var fire_line := GameConfig.VIEW_SIZE.y * 0.26

	var bg_tex := ArtAssets.arena_bg()
	if bg_tex != null:
		draw_texture_rect(bg_tex, Rect2(Vector2.ZERO, size), false, Color(0.84, 0.88, 0.96, 1.0))
		# 轻微压暗顶部与两侧非交战区，保持中央战场的对比度与可读性
		draw_rect(Rect2(0, 0, size.x, fire_line), Color(0.03, 0.04, 0.07, 0.28))
		draw_rect(Rect2(0, 0, GameConfig.ARENA_LEFT, size.y), Color(0.02, 0.03, 0.06, 0.35))
		draw_rect(Rect2(GameConfig.ARENA_RIGHT, 0, size.x - GameConfig.ARENA_RIGHT, size.y), Color(0.02, 0.03, 0.06, 0.35))
	else:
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
	_draw_dashed_v(GameConfig.ARENA_LEFT, size.y, Color(0.38, 0.62, 0.98, 0.28), 2.0, 18.0, 14.0)
	_draw_dashed_v(GameConfig.ARENA_RIGHT, size.y, Color(0.38, 0.62, 0.98, 0.28), 2.0, 18.0, 14.0)

	# 底部防线：实线 + 呼吸光带，作为「守住这条线」的视觉锚
	var wave_a := 0.50 + 0.18 * sin(_pulse)
	draw_rect(Rect2(0, base_y, size.x, 3.0), Color(0.45, 0.84, 1.0, wave_a))
	draw_rect(Rect2(0, base_y + 3.0, size.x, 28.0), Color(0.28, 0.62, 1.0, 0.10 + 0.05 * sin(_pulse)))
	for i in 8:
		var mx := fmod(75.0 + float(i) * 86.0 + sin(_pulse + float(i)) * 12.0, size.x)
		var my := fmod(1220.0 - (_pulse * 22.0 + float(i) * 145.0), size.y)
		if my < 0.0:
			my += size.y
		draw_circle(Vector2(mx, my), 2.2, Color(0.45, 0.80, 1.0, 0.22 + 0.12 * sin(_pulse * 1.5 + float(i))))


func _draw_dashed_v(x: float, height: float, color: Color, width: float,
		dash: float, gap: float) -> void:
	var y := 0.0
	while y < height:
		draw_line(Vector2(x, y), Vector2(x, minf(y + dash, height)), color, width)
		y += dash + gap
