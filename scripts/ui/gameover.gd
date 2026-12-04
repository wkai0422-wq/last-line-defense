class_name GameOver
extends CanvasLayer
## 结算界面：显示战斗统计、装备和强化，按钮重开。

signal restart_requested
signal menu_requested

var _panel: PanelContainer
var _title: Label
var _stats_label: Label
var _points_label: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var save := get_node_or_null("/root/Save")
	if save != null:
		save.run_recorded.connect(_on_run_recorded)
	hide()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(560, 0)
	_panel.add_theme_stylebox_override("panel", _box_style())
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(box)

	_title = Label.new()
	_title.text = "防线失守"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 52)
	_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
	box.add_child(_title)

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.add_theme_font_size_override("font_size", 30)
	box.add_child(_stats_label)

	_points_label = Label.new()
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_points_label.add_theme_font_size_override("font_size", 26)
	_points_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	box.add_child(_points_label)

	var restart := Button.new()
	restart.text = "再来一局"
	restart.custom_minimum_size = Vector2(0, 96)
	restart.add_theme_font_size_override("font_size", 34)
	restart.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(restart)

	var menu := Button.new()
	menu.text = "返回主菜单"
	menu.custom_minimum_size = Vector2(0, 82)
	menu.add_theme_font_size_override("font_size", 28)
	menu.pressed.connect(func() -> void: menu_requested.emit())
	box.add_child(menu)


func show_result(kills: int, survival_time: float, level: int, won: bool = false, wave: int = 0) -> void:
	var minutes := int(survival_time) / 60
	var seconds := int(survival_time) % 60
	if won:
		_title.text = "防线守住了"
		_title.add_theme_color_override("font_color", Color(0.45, 0.92, 0.55))
	else:
		_title.text = "防线失守"
		_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
	var lines: PackedStringArray = []
	lines.append("存活 %02d:%02d    击杀 %d    等级 %d" % [minutes, seconds, kills, level])
	if wave > 0:
		lines.append("推进至第 %d 波 / 共 %d 波    金币 %d" % [wave, GameConfig.TOTAL_WAVES, RunState.gold])
	var gear: PackedStringArray = []
	for s in RunState.equip_slots:
		if s != null:
			gear.append(s.display_name)
	lines.append("装备：%s" % ("、".join(gear) if gear.size() > 0 else "无"))
	var cards: PackedStringArray = []
	for id in RunState.taken_upgrades:
		cards.append("%s×%d" % [String(id), RunState.taken_upgrades[id]])
	lines.append("强化：%s" % ("、".join(cards) if cards.size() > 0 else "无"))
	_stats_label.text = "\n".join(lines)
	_points_label.text = "本局获得记忆点 %d" % _points_earned(kills, wave, won)
	show()


func _points_earned(kills: int, wave: int, won: bool) -> int:
	return SaveManager.points_for_run(kills, wave, won)


func _points_balance() -> int:
	var save := get_node_or_null("/root/Save")
	return 0 if save == null else int(save.get("points"))


## 存档结算完成后回填余额，避免显示结算前的旧值。
func _on_run_recorded(earned: int) -> void:
	if not visible:
		return
	_points_label.text = "本局获得记忆点 %d    当前余额 %d" % [earned, _points_balance()]


func _box_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.10, 0.14, 0.98)
	style.border_color = Color(0.35, 0.40, 0.52)
	style.set_border_width_all(3)
	style.set_corner_radius_all(20)
	return style
