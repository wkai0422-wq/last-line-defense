class_name CharacterSelect
extends CanvasLayer
## 角色选择界面：展示全部可选角色卡（定位 / 天赋正负效果 / 初始属性），
## 点选高亮后按「开始战斗」确认并发出 character_chosen。
## TODO: 等数据层落地后把 CharacterData 相关的弱类型访问收紧为强类型。

signal character_chosen(character_id: StringName)
## 结算页「换角色」打开时才有取消出口：取消要回到战报，而不是直接开打。
signal cancelled


## Object.get 只支持单参，字典式的默认值需在此兜底。
static func _field(source, key: String, fallback = null):
	var value = source.get(key)
	return value if value != null else fallback


const RARITY_POSITIVE := Color(0.55, 0.92, 0.60)
const RARITY_NEGATIVE := Color(1.0, 0.42, 0.40)
const RARITY_MUTED := Color(0.72, 0.78, 0.88)

var _root: Control
var _cards_box: VBoxContainer
var _start_button: Button
var _characters: Array = []
var _selected_id: StringName = &""
## 是否显示「取消」：结算页换角色时为 true，主菜单进角色选择时为 false。
var allow_cancel: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func open() -> void:
	_characters = _load_characters()
	_selected_id = &""
	_build_ui()
	visible = true
	get_tree().paused = true


func close() -> void:
	visible = false
	get_tree().paused = false


## 测试/调试用：注入角色数据，绕过 CharacterPool。
func set_characters(characters: Array) -> void:
	_characters = characters


func _load_characters() -> Array:
	if not _characters.is_empty():
		return _characters
	var pool := CharacterPool.new()
	pool.load_from_dir("res://resources/characters")
	return pool.all()


func _build_ui() -> void:
	for child in _root.get_children():
		child.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.94)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 28)
	_root.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)

	var title := Label.new()
	title.text = "选择角色"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	column.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_cards_box)

	if _characters.is_empty():
		var empty := Label.new()
		empty.text = "暂无可用角色"
		empty.add_theme_font_size_override("font_size", 28)
		empty.add_theme_color_override("font_color", RARITY_MUTED)
		_cards_box.add_child(empty)

	for character in _characters:
		_cards_box.add_child(_make_character_card(character))

	_start_button = Button.new()
	_start_button.text = "开始战斗"
	_start_button.custom_minimum_size = Vector2(0, 96)
	_start_button.add_theme_font_size_override("font_size", 34)
	_start_button.disabled = true
	_start_button.pressed.connect(_on_start_pressed)
	column.add_child(_start_button)

	if allow_cancel:
		var cancel := Button.new()
		cancel.text = "取消"
		cancel.custom_minimum_size = Vector2(0, 82)
		cancel.add_theme_font_size_override("font_size", 28)
		cancel.pressed.connect(_on_cancel_pressed)
		column.add_child(cancel)


func _make_character_card(character) -> Button:
	var id := StringName(String(_field(character, "id", &"")))
	var theme_color: Color = _field(character, "theme_color", Color(0.42, 0.72, 1.0))
	var selected := _selected_id == id

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 268)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", _card_style(theme_color, selected, 1.0))
	btn.add_theme_stylebox_override("hover", _card_style(theme_color, selected, 1.2))
	btn.add_theme_stylebox_override("pressed", _card_style(theme_color, selected, 1.45))
	btn.add_theme_stylebox_override("focus", _card_style(theme_color, selected, 1.2))
	btn.pressed.connect(_on_card_pressed.bind(id))
	btn.set_meta("character_id", id)
	btn.set_meta("theme_color", theme_color)

	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.offset_left = 18
	row.offset_right = -18
	row.offset_top = 14
	row.offset_bottom = -14
	row.add_theme_constant_override("separation", 16)
	btn.add_child(row)

	var portrait_tex := ArtAssets.character_portrait(id)
	if portrait_tex != null:
		var frame := PanelContainer.new()
		frame.custom_minimum_size = Vector2(116, 116)
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = Color(0.04, 0.05, 0.09, 0.95)
		fsb.border_color = theme_color
		fsb.set_border_width_all(2)
		fsb.set_corner_radius_all(12)
		fsb.set_content_margin_all(4)
		frame.add_theme_stylebox_override("panel", fsb)
		var pic := TextureRect.new()
		pic.texture = portrait_tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.custom_minimum_size = Vector2(108, 108)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
		row.add_child(frame)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	row.add_child(box)

	var name_label := Label.new()
	name_label.text = "%s   %s" % [_field(character, "display_name", ""), _field(character, "description", "")]
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", theme_color)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(name_label)

	var talent_name := Label.new()
	talent_name.text = "天赋：%s" % _field(character, "talent_name", "")
	talent_name.add_theme_font_size_override("font_size", 22)
	talent_name.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	box.add_child(talent_name)

	var positive := Label.new()
	positive.text = "▲ %s" % _field(character, "talent_positive", "")
	positive.add_theme_font_size_override("font_size", 20)
	positive.add_theme_color_override("font_color", RARITY_POSITIVE)
	positive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(positive)

	var negative := Label.new()
	negative.text = "▼ %s" % _field(character, "talent_negative", "")
	negative.add_theme_font_size_override("font_size", 20)
	negative.add_theme_color_override("font_color", RARITY_NEGATIVE)
	negative.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(negative)

	var stats := _stats_text(character)
	if stats != "":
		var stats_label := Label.new()
		stats_label.text = stats
		stats_label.add_theme_font_size_override("font_size", 19)
		stats_label.add_theme_color_override("font_color", RARITY_MUTED)
		box.add_child(stats_label)
	return btn


## 初始属性简表：CharacterData 的 start_* 是相对基线的增量，按增减展示。
func _stats_text(character) -> String:
	var fields: Array[String] = [
		"start_damage_mult", "start_fire_rate_mult", "start_crit_chance",
		"start_max_health", "start_regen", "start_damage_reduction",
	]
	var parts: PackedStringArray = []
	for key in fields:
		var value = _field(character, key)
		if value == null:
			continue
		var text := _fmt_delta(key, value)
		if text != "":
			parts.append(text)
	return "  ".join(parts)


func _fmt_delta(key: String, value) -> String:
	var num := float(value)
	if is_zero_approx(num):
		return ""
	var sign := "+" if num > 0.0 else ""
	var label: String
	match key:
		"start_damage_mult": label = "伤害"
		"start_fire_rate_mult": label = "射速"
		"start_crit_chance": label = "暴击"
		"start_max_health": label = "生命"
		"start_regen": label = "回复"
		"start_damage_reduction": label = "减伤"
		_: return ""
	if key == "start_max_health" or key == "start_regen":
		return "%s %s%.0f" % [label, sign, num]
	return "%s %s%.0f%%" % [label, sign, num * 100.0]


func _card_style(theme_color: Color, selected: bool, tint: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(theme_color.r * 0.16 * tint, theme_color.g * 0.16 * tint, theme_color.b * 0.22 * tint, 0.96)
	sb.border_color = theme_color.lerp(Color.WHITE, clampf((tint - 1.0) * 0.45, 0.0, 0.35))
	sb.set_border_width_all(5 if selected else 2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _on_card_pressed(id: StringName) -> void:
	_selected_id = id
	_start_button.disabled = false
	_refresh_card_styles()


func _refresh_card_styles() -> void:
	if _cards_box == null:
		return
	for card in _cards_box.get_children():
		if not (card is Button):
			continue
		var id: StringName = card.get_meta("character_id", &"")
		var theme_color: Color = card.get_meta("theme_color", Color(0.42, 0.72, 1.0))
		var selected := id == _selected_id
		card.add_theme_stylebox_override("normal", _card_style(theme_color, selected, 1.0))
		card.add_theme_stylebox_override("hover", _card_style(theme_color, selected, 1.2))
		card.add_theme_stylebox_override("pressed", _card_style(theme_color, selected, 1.45))
		card.add_theme_stylebox_override("focus", _card_style(theme_color, selected, 1.2))


func _on_start_pressed() -> void:
	if _selected_id == &"":
		return
	close()
	character_chosen.emit(_selected_id)


## 结算页换角色时的退出口：不发 character_chosen，战报原样恢复。
func _on_cancel_pressed() -> void:
	close()
	cancelled.emit()
