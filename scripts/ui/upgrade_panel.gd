class_name UpgradePanel
extends CanvasLayer
## 升级三选一面板。暂停游戏，展示 3 张卡，点选后应用并继续。

signal upgrade_chosen(upgrade: UpgradeData)

var _cards: Array[UpgradeData] = []
var _pool: UpgradePool
var _rng := RandomNumberGenerator.new()
var _root: Control


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_pool = UpgradePool.new()
	_pool.load_from_dir("res://resources/upgrades")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func close() -> void:
	visible = false
	get_tree().paused = false


func open(choices: int = GameConfig.UPGRADE_CHOICES) -> void:
	_cards = _pool.draw(choices, RunState, _rng)
	if _cards.is_empty():
		return
	_build_ui()
	visible = true
	get_tree().paused = true


func _build_ui() -> void:
	for child in _root.get_children():
		child.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 260)
	margin.add_theme_constant_override("margin_bottom", 260)
	_root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "升级！选择一项强化"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	vbox.add_child(title)

	for i in _cards.size():
		var slot := _make_card_slot(_cards[i])
		vbox.add_child(slot)
		_play_card_entrance(slot.get_child(0) as Button, i)


## 一张卡片的容器：外层 Control 交给 VBox 排版，内层按钮自由上浮。
func _make_card_slot(card: UpgradeData) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(0, 170)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.add_theme_stylebox_override("normal", _card_style(card, 1.0))
	btn.add_theme_stylebox_override("hover", _card_style(card, 1.25))
	btn.add_theme_stylebox_override("pressed", _card_style(card, 1.45))
	btn.add_theme_stylebox_override("focus", _card_style(card, 1.2))
	slot.add_child(btn)

	var strip := ColorRect.new()
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_bottom = 8
	strip.color = card.rarity_color()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(strip)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.offset_left = 24
	box.offset_right = -24
	box.offset_top = 18
	box.offset_bottom = -14
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	btn.add_child(box)

	var head := Label.new()
	head.text = "%s  [%s]" % [card.title, card.rarity_name()]
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", card.rarity_color())
	box.add_child(head)

	var desc := Label.new()
	desc.text = card.description
	desc.add_theme_font_size_override("font_size", 26)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)

	var stacks := RunState.upgrade_stacks(card.id)
	var footer := Label.new()
	footer.text = "已叠 %d/%d" % [stacks, card.max_stacks]
	footer.add_theme_font_size_override("font_size", 20)
	footer.add_theme_color_override("font_color", Color(0.70, 0.76, 0.86))
	box.add_child(footer)

	var stack_bar := ProgressBar.new()
	stack_bar.show_percentage = false
	stack_bar.custom_minimum_size = Vector2(0, 8)
	stack_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack_bar.max_value = maxi(card.max_stacks, 1)
	stack_bar.value = stacks
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.10, 0.12, 0.17, 0.9)
	bar_bg.set_corner_radius_all(4)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = card.rarity_color()
	bar_fill.set_corner_radius_all(4)
	stack_bar.add_theme_stylebox_override("background", bar_bg)
	stack_bar.add_theme_stylebox_override("fill", bar_fill)
	box.add_child(stack_bar)

	btn.pressed.connect(_on_card_pressed.bind(card))
	btn.mouse_entered.connect(_hover_card.bind(btn, true))
	btn.mouse_exited.connect(_hover_card.bind(btn, false))
	return slot


## 悬停时卡片轻微上浮。
func _hover_card(btn: Button, entered: bool) -> void:
	if not is_instance_valid(btn):
		return
	var target := -8.0 if entered else 0.0
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "offset_top", target, 0.12)
	tw.parallel().tween_property(btn, "offset_bottom", target, 0.12)


## 打开面板时卡片依次从下方弹入。
func _play_card_entrance(btn: Button, index: int) -> void:
	if btn == null:
		return
	btn.offset_top = 60
	btn.offset_bottom = 60
	btn.modulate.a = 0.0
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(index * 0.06)
	tw.tween_property(btn, "offset_top", 0.0, 0.28)
	tw.parallel().tween_property(btn, "offset_bottom", 0.0, 0.28)
	tw.parallel().tween_property(btn, "modulate:a", 1.0, 0.18)


func _card_style(card: UpgradeData, tint: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var c := card.rarity_color()
	sb.bg_color = Color(c.r * 0.18 * tint, c.g * 0.18 * tint, c.b * 0.22 * tint, 0.96)
	sb.border_color = c.lerp(Color.WHITE, clampf((tint - 1.0) * 0.45, 0.0, 0.35))
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _on_card_pressed(card: UpgradeData) -> void:
	visible = false
	get_tree().paused = false
	upgrade_chosen.emit(card)
