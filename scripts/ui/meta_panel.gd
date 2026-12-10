class_name MetaPanel
extends CanvasLayer
## 永久升级面板：用记忆点购买 6 项局外成长。
## 每次购买后重建列表，保证等级、价格与余额始终同步。

signal closed

var _root: Control
var _list: VBoxContainer
var _points_label: Label
var _status_label: Label


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	_build_ui()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _save() -> Node:
	return get_node_or_null("/root/Save")


func _build_ui() -> void:
	for child in _root.get_children():
		child.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.022, 0.048, 0.92)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 46)
	margin.add_theme_constant_override("margin_bottom", 34)
	_root.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	column.add_child(head)

	var title := Label.new()
	title.text = "永久升级"
	title.add_theme_font_size_override("font_size", 44)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	head.add_child(UiStyle.make_icon(ArtAssets.icon_crystal(), 28.0, Color(0.55, 0.85, 1.0)))
	_points_label = Label.new()
	_points_label.add_theme_font_size_override("font_size", 32)
	if ArtAssets.hud_font() != null:
		_points_label.add_theme_font_override("font", ArtAssets.hud_font())
	_points_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	head.add_child(_points_label)

	column.add_child(UiStyle.make_divider())

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 22)
	_status_label.add_theme_color_override("font_color", Color(0.72, 0.80, 0.90))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text = "记忆点来自每局结算：波次推进数 + 击杀/20 + 通关奖励 5"
	column.add_child(_status_label)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 12)
	scroll.add_child(_list)

	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size = Vector2(0, 84)
	back.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_secondary_button(back)
	back.pressed.connect(close)
	column.add_child(back)

	_refresh()


func _refresh() -> void:
	var save := _save()
	if save == null:
		return
	_points_label.text = "记忆点 %d" % int(save.get("points"))
	for child in _list.get_children():
		child.queue_free()
	for def in MetaUpgrade.all():
		_list.add_child(_make_row(def, save))


func _make_row(def: Dictionary, save: Node) -> PanelContainer:
	var id: StringName = def["id"]
	var level: int = int(save.call(&"upgrade_level", id))
	var max_level: int = int(def["max_level"])
	var maxed: bool = level >= max_level

	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style(maxed))

	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	row.add_child(box)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	box.add_child(info)

	var name_label := Label.new()
	name_label.text = "%s  Lv.%d/%d" % [def["title"], level, max_level]
	name_label.add_theme_font_size_override("font_size", 28)
	name_label.add_theme_color_override("font_color", Color(0.55, 0.94, 0.65) if maxed else Color(0.92, 0.96, 1.0))
	info.add_child(name_label)

	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 6)
	info.add_child(pips)
	for i in max_level:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(26, 8)
		var psb := StyleBoxFlat.new()
		psb.bg_color = (Color(0.42, 0.92, 0.58) if maxed else Color(0.40, 0.78, 1.0)) if i < level else Color(0.16, 0.20, 0.28)
		psb.set_corner_radius_all(3)
		pip.add_theme_stylebox_override("panel", psb)
		pips.add_child(pip)

	var effect := Label.new()
	effect.text = "每级 %s    当前 %s" % [MetaUpgrade.step_text(id), _current_text(id, level)]
	effect.add_theme_font_size_override("font_size", 21)
	effect.add_theme_color_override("font_color", Color(0.74, 0.82, 0.92))
	info.add_child(effect)

	var buy := Button.new()
	buy.custom_minimum_size = Vector2(180, 76)
	buy.add_theme_font_size_override("font_size", 23)
	if maxed:
		buy.text = "已满级"
		buy.disabled = true
		UiStyle.apply_secondary_button(buy, Color(0.35, 0.75, 0.45))
	else:
		var cost: int = int(def["cost"])
		buy.text = "购买 %d 点" % cost
		buy.disabled = int(save.get("points")) < cost
		if buy.disabled:
			UiStyle.apply_secondary_button(buy, Color(0.32, 0.40, 0.52))
		else:
			UiStyle.apply_primary_button(buy, Color(0.42, 0.78, 1.0))
		buy.pressed.connect(_on_buy.bind(id))
	box.add_child(buy)
	return row


func _current_text(id: StringName, level: int) -> String:
	if MetaUpgrade.max_level(id) == 1:
		return "已解锁" if level > 0 else "未解锁"
	match String(MetaUpgrade.find_def(id).get("unit", "pct")):
		"pct":
			return "+%d%%" % int(round(MetaUpgrade.effect_for(id, level) * 100.0))
		"flat":
			return "+%d" % int(round(MetaUpgrade.effect_for(id, level)))
		_:
			return "-"


func _on_buy(id: StringName) -> void:
	var save := _save()
	if save == null:
		return
	if not bool(save.call(&"buy_upgrade", id)):
		_status_label.text = "记忆点不足或已满级"
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
		return
	Sfx.play(&"coin")
	_status_label.text = "已购买「%s」" % MetaUpgrade.title(id)
	_status_label.add_theme_color_override("font_color", Color(0.55, 0.9, 0.6))
	_refresh()


func _row_style(maxed: bool) -> StyleBoxFlat:
	var accent := Color(0.35, 0.78, 0.48) if maxed else Color(0.32, 0.50, 0.76)
	var sb := UiStyle.card_style(accent, 2, 1.0, 14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb
