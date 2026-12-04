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

	for card in _cards:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 150)
		btn.add_theme_stylebox_override("normal", _card_style(card, 1.0))
		btn.add_theme_stylebox_override("hover", _card_style(card, 1.25))
		btn.add_theme_stylebox_override("pressed", _card_style(card, 1.45))
		btn.add_theme_stylebox_override("focus", _card_style(card, 1.2))
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.offset_left = 24
		box.offset_right = -24
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		btn.add_child(box)

		var head := Label.new()
		var stacks := RunState.upgrade_stacks(card.id)
		head.text = "%s  [%s]" % [card.title, card.rarity_name()]
		if stacks > 0:
			head.text += "  已叠 %d" % stacks
		head.add_theme_font_size_override("font_size", 34)
		head.add_theme_color_override("font_color", card.rarity_color())
		box.add_child(head)

		var desc := Label.new()
		desc.text = card.description
		desc.add_theme_font_size_override("font_size", 26)
		box.add_child(desc)

		btn.pressed.connect(_on_card_pressed.bind(card))
		vbox.add_child(btn)


func _card_style(card: UpgradeData, tint: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var c := card.rarity_color()
	sb.bg_color = Color(c.r * 0.18 * tint, c.g * 0.18 * tint, c.b * 0.22 * tint, 0.96)
	sb.border_color = c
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
