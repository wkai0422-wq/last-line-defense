extends Node
## UI 组件测试：浮动文字、波次横幅、HUD 波次进度条。
## 运行：godot_console --headless --path F:\Godot res://tests/ui_test.tscn

var _pass := 0
var _fail := 0


func _ready() -> void:
	RunState.start_run()
	await _test_float_text()
	_test_float_text_crit()
	_test_banner_text()
	await _test_hud_wave_bar()
	await _test_main_menu()
	await _test_combo_counter()
	await _test_hitstop()

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _test_float_text() -> void:
	var fx := FloatText.spawn(self, "24", Color.WHITE, Vector2(200, 400))
	var start_y: float = fx.position.y
	fx._process(0.2)
	_check(fx.position.y < start_y, "浮动文字向上飘")
	_check(fx.modulate.a < 1.0, "浮动文字开始淡出")
	_check(not fx.is_queued_for_deletion(), "生命周期内不销毁")
	for i in 10:
		fx._process(0.1)
	_check(fx.is_queued_for_deletion(), "淡出结束后自毁")
	await get_tree().process_frame
	_test_float_text_clamp()


## 敌人贴在屏幕右边缘时，居中的浮动文字会溢出屏外（实拍见过「破甲箭」只露半截）。
## 断言整段文字的水平范围都落在视口内。
func _test_float_text_clamp() -> void:
	var vp := Vector2(720, 1280)
	var edge := FloatText.spawn(self, "破甲箭", Color.WHITE, Vector2(vp.x - 4.0, 400))
	var half_w: float = edge.label.size.x * 0.5
	var right: float = edge.position.x + half_w
	_check(right <= vp.x, "贴右边缘的浮动文字不溢出（右边界 %.0f ≤ %.0f）" % [right, vp.x])
	var left := FloatText.spawn(self, "破甲箭", Color.WHITE, Vector2(2.0, 400))
	var left_edge: float = left.position.x - half_w
	_check(left_edge >= 0.0, "贴左边缘的浮动文字不溢出（左边界 %.0f ≥ 0）" % left_edge)


func _test_float_text_crit() -> void:
	var normal := FloatText.spawn(self, "10", Color.WHITE, Vector2.ZERO, false)
	var crit := FloatText.spawn(self, "99!", Color.YELLOW, Vector2.ZERO, true)
	_check(crit.label.get_theme_font_size("font_size") > normal.label.get_theme_font_size("font_size"),
		"暴击数字字号更大")
	_check(crit.modulate.a == 1.0, "暴击文字初始不透明")
	normal.queue_free()
	crit.queue_free()


func _test_banner_text() -> void:
	var banner := WaveBanner.new()
	add_child(banner)
	_check(banner.banner_text(1) == "第 1 波", "普通波横幅文本")
	_check(banner.banner_text(GameConfig.ELITE_WAVE) == "精英来袭", "精英波横幅文本")
	_check(banner.banner_text(GameConfig.BOSS_WAVE) == "首领降临", "Boss 波横幅文本")
	_check(banner.banner_color(GameConfig.BOSS_WAVE) != banner.banner_color(1), "Boss 横幅配色不同")
	banner.show_wave(3)
	_check(banner.headline.text == "第 3 波", "show_wave 更新横幅标题")
	banner.queue_free()


func _test_hud_wave_bar() -> void:
	var main := Node.new()
	main.name = "Main"
	add_child(main)
	var world := Node2D.new()
	world.name = "World"
	main.add_child(world)
	var spawner := EnemySpawner.new()
	world.add_child(spawner)
	spawner.set_process(false)
	var hud := HUD.new()
	main.add_child(hud)
	hud.set_process(false)
	await get_tree().process_frame

	_check(main.get_node_or_null("World/FloatingText") != null, "HUD 建立浮动文字图层")
	_check(hud.get_node_or_null("WaveBanner") != null, "HUD 建立波次横幅")

	spawner.wave_active = true
	spawner.wave_time_left = 20.0
	hud._process(0.0)
	var first: float = hud._wave_bar.value
	_check(is_equal_approx(first, 20.0), "波次进度条初始值等于剩余时间")

	spawner.wave_time_left = 12.0
	hud._process(0.0)
	_check(hud._wave_bar.value < first, "时间流逝后进度条值变小")

	spawner.wave_time_left = 3.0
	hud._process(0.0)
	_check(hud._wave_bar_fill.bg_color.r > 0.9, "最后 5 秒进度条转红")


func _test_main_menu() -> void:
	print("[主菜单]")
	var menu := MainMenu.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(menu.get_node_or_null("MenuKeyArt") != null or menu.get_node_or_null("ArenaBackground") != null,
		"主菜单显示背景视觉")
	_check(menu._preview != null and menu._preview.size.x > 0.0 and menu._preview.size.y >= 250.0,
		"战斗预览在菜单中拥有稳定布局尺寸")
	_check(menu._record_values.size() == 5 and menu._start_button.text == "开始游戏",
		"主菜单显示五项战绩并保留开始入口")
	var status_bounds := menu._status_label.get_global_rect()
	_check(status_bounds.position.y >= 0.0 and status_bounds.end.y <= GameConfig.VIEW_SIZE.y,
		"主菜单状态文字保持在竖屏边界内")
	menu.queue_free()
	await get_tree().process_frame


func _test_combo_counter() -> void:
	print("[连击提示]")
	RunState.start_run()
	var counter := ComboCounter.new()
	add_child(counter)
	await get_tree().process_frame
	RunState.register_combo()
	RunState.register_combo()
	_check(counter.text.contains("2 连击") and counter.modulate.a > 0.9,
		"连击达到阈值时显示计数")
	RunState.tick_combo(GameConfig.COMBO_WINDOW)
	RunState.register_combo()
	RunState.register_combo()
	await get_tree().create_timer(0.4, true, false, true).timeout
	_check(counter.text.contains("2 连击") and counter.modulate.a > 0.9,
		"新连击打断旧淡出后仍保持可见")
	counter.queue_free()
	await get_tree().process_frame


func _test_hitstop() -> void:
	print("[顿帧恢复]")
	var previous := Engine.time_scale
	ScreenFx.hitstop(0.05, 0.20)
	ScreenFx.hitstop(0.05, 0.10)
	_check(is_equal_approx(Engine.time_scale, 0.10), "重叠顿帧保留更强的时间倍率")
	await get_tree().create_timer(0.15, true, false, true).timeout
	_check(is_equal_approx(Engine.time_scale, previous), "顿帧计时结束后恢复原倍率")
