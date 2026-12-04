class_name HUD
extends CanvasLayer
## 顶部状态栏：生命、经验、等级、波次、击杀、金币、时间。

var _health_bar: ProgressBar
var _xp_bar: ProgressBar
var _level_label: Label
var _wave_label: Label
var _kill_label: Label
var _gold_label: Label
var _time_label: Label
var _notice: Label
var _notice_timer: float = 0.0


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.custom_minimum_size = Vector2(0, 150)
	panel.offset_bottom = 150
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	# 生命条
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	vbox.add_child(hp_row)
	var hp_title := Label.new()
	hp_title.text = "生命"
	hp_title.custom_minimum_size = Vector2(56, 0)
	hp_row.add_child(hp_title)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(0, 22)
	_health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_row.add_child(_health_bar)

	# 经验条
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 10)
	vbox.add_child(xp_row)
	var xp_title := Label.new()
	xp_title.text = "经验"
	xp_title.custom_minimum_size = Vector2(56, 0)
	xp_row.add_child(xp_title)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0, 14)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_row.add_child(_xp_bar)

	# 信息行
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 18)
	vbox.add_child(info_row)
	_level_label = Label.new()
	_level_label.text = "Lv.1"
	info_row.add_child(_level_label)
	_wave_label = Label.new()
	_wave_label.text = "第 1 波"
	info_row.add_child(_wave_label)
	_kill_label = Label.new()
	_kill_label.text = "击杀 0"
	info_row.add_child(_kill_label)
	_gold_label = Label.new()
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	info_row.add_child(_gold_label)
	_time_label = Label.new()
	_time_label.text = "00:00"
	_time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info_row.add_child(_time_label)

	# 中部提示
	_notice = Label.new()
	_notice.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_notice.position = Vector2(0, 200)
	_notice.size = Vector2(GameConfig.VIEW_SIZE.x, 60)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 40)
	_notice.modulate = Color(1, 0.9, 0.4, 0)
	root.add_child(_notice)

	GameEvents.player_health_changed.connect(_on_health_changed)
	GameEvents.wave_started.connect(_on_wave_started)
	GameEvents.notice.connect(_on_notice)
	RunState.xp_changed.connect(_on_xp_changed)
	RunState.gold_changed.connect(_on_gold_changed)
	GameEvents.enemy_died.connect(_on_enemy_died)

	_on_health_changed(GameConfig.PLAYER_MAX_HEALTH, GameConfig.PLAYER_MAX_HEALTH)
	_on_xp_changed(0, GameConfig.XP_BASE_TO_LEVEL, 1)
	_on_gold_changed(RunState.gold)


func _process(delta: float) -> void:
	_time_label.text = _fmt_time(RunState.survival_time)
	_kill_label.text = "击杀 %d" % RunState.kills
	if _notice_timer > 0.0:
		_notice_timer -= delta
		_notice.modulate.a = clampf(_notice_timer, 0.0, 1.0)


func _fmt_time(t: float) -> String:
	var total := int(t)
	return "%02d:%02d" % [total / 60, total % 60]


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_xp_changed(current: int, required: int, level: int) -> void:
	_xp_bar.max_value = maxi(required, 1)
	_xp_bar.value = current
	_level_label.text = "Lv.%d" % level


func _on_wave_started(index: int) -> void:
	_wave_label.text = "第 %d 波" % index


func _on_enemy_died(_pos: Vector2, _xp: int) -> void:
	_kill_label.text = "击杀 %d" % RunState.kills


func _on_gold_changed(current: int) -> void:
	_gold_label.text = "金币 %d" % current


func _on_notice(text: String) -> void:
	_notice.text = text
	_notice_timer = 1.6
	_notice.modulate.a = 1.0
