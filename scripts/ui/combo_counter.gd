class_name ComboCounter
extends Label
## 连击计数器：由 HUD 挂到自己的 CanvasLayer，自己订阅 RunState.stat_changed，
## 不侵入 HUD 主体。连击 ≥2 才出现，随连击升高放大弹跳并显示伤害加成；断连后淡出。

const MIN_COMBO := 2
const BOUNCE_SCALE := 1.35

var _shown_combo := 0
var _animation: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 30)
	if ArtAssets.hud_font() != null:
		add_theme_font_override("font", ArtAssets.hud_font())
	add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	add_theme_color_override("font_outline_color", Color(0.5, 0.3, 0.05, 0.9))
	add_theme_constant_override("outline_size", 8)
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.08, 0.06, 0.03, 0.80)
	pill.border_color = Color(1.0, 0.78, 0.30, 0.70)
	pill.set_border_width_all(1)
	pill.set_corner_radius_all(10)
	pill.content_margin_left = 10
	pill.content_margin_right = 10
	pill.content_margin_top = 3
	pill.content_margin_bottom = 3
	add_theme_stylebox_override("normal", pill)
	modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	text = ""
	position = Vector2(GameConfig.VIEW_SIZE.x - 240, 158)
	size = Vector2(218, 40)
	# 连击独立通知，避免刷新装备栏和玩家属性订阅。
	RunState.combo_changed.connect(_refresh)
	GameEvents.run_started.connect(reset)


## 每次进战斗由 HUD 调一次：连击归零且立刻隐藏。
func reset() -> void:
	_stop_animation()
	_shown_combo = 0
	text = ""
	modulate.a = 0.0
	scale = Vector2.ONE


func _refresh() -> void:
	var combo := RunState.combo
	if combo < MIN_COMBO:
		if _shown_combo >= MIN_COMBO:
			_fade_out()
		_shown_combo = combo
		return
	var grew := combo > _shown_combo
	_shown_combo = combo
	var bonus := int(round((RunState.combo_damage_mult() - 1.0) * 100.0))
	text = "%d 连击  伤害 +%d%%" % [combo, bonus]
	modulate.a = 1.0
	if grew:
		_bounce()


func _bounce() -> void:
	_stop_animation()
	_animation = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_animation.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scale = Vector2.ONE
	_animation.tween_property(self, "scale", Vector2.ONE * BOUNCE_SCALE, 0.08)
	_animation.tween_property(self, "scale", Vector2.ONE, 0.16)


func _fade_out() -> void:
	_stop_animation()
	_animation = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_animation.tween_property(self, "modulate:a", 0.0, 0.35)


func _stop_animation() -> void:
	if _animation != null and _animation.is_valid():
		_animation.kill()
