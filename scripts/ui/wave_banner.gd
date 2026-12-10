class_name WaveBanner
extends CanvasLayer
## 波次过场横幅：从右滑入、停顿、淡出。精英波红色、Boss 波紫色。
## 监听 GameEvents.wave_started，由 HUD 创建并挂到主场景。

const SLIDE_TIME := 0.35
const HOLD_TIME := 0.9
const FADE_TIME := 0.4

var headline: Label
var _banner: Control
var _top_line: ColorRect
var _bot_line: ColorRect
var _tween: Tween


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_banner = Control.new()
	_banner.size = Vector2(GameConfig.VIEW_SIZE.x, 170)
	_banner.position = Vector2(GameConfig.VIEW_SIZE.x, 430)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.modulate.a = 0.0
	root.add_child(_banner)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.025, 0.035, 0.07, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(bg)

	_top_line = ColorRect.new()
	_top_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_line.offset_bottom = 3.0
	_top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(_top_line)

	_bot_line = ColorRect.new()
	_bot_line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_line.offset_top = -3.0
	_bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(_bot_line)

	headline = Label.new()
	headline.set_anchors_preset(Control.PRESET_FULL_RECT)
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	headline.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	headline.add_theme_font_size_override("font_size", 72)
	headline.add_theme_constant_override("outline_size", 10)
	headline.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	headline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(headline)

	GameEvents.wave_started.connect(show_wave)


func banner_text(wave_index: int) -> String:
	if wave_index >= GameConfig.BOSS_WAVE:
		return "首领降临"
	if wave_index == GameConfig.ELITE_WAVE:
		return "精英来袭"
	return "第 %d 波" % wave_index


func banner_color(wave_index: int) -> Color:
	if wave_index >= GameConfig.BOSS_WAVE:
		return Color(0.85, 0.55, 1.0)
	if wave_index == GameConfig.ELITE_WAVE:
		return Color(1.0, 0.42, 0.38)
	return Color(0.92, 0.96, 1.0)


func show_wave(wave_index: int) -> void:
	var col := banner_color(wave_index)
	headline.text = banner_text(wave_index)
	headline.add_theme_color_override("font_color", col)
	if _top_line != null:
		_top_line.color = Color(col.r, col.g, col.b, 0.75)
	if _bot_line != null:
		_bot_line.color = Color(col.r, col.g, col.b, 0.75)
	_banner.position = Vector2(GameConfig.VIEW_SIZE.x, _banner.position.y)
	_banner.modulate.a = 0.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_banner, "modulate:a", 1.0, 0.12)
	_tween.parallel().tween_property(_banner, "position:x", 0.0, SLIDE_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(HOLD_TIME)
	_tween.tween_property(_banner, "modulate:a", 0.0, FADE_TIME)
