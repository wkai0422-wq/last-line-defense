class_name BondPanel
extends CanvasLayer
## 羁绊展示面板：顶部已收集道具，下方所有羁绊线（档位 / 激活状态 / 加成数值）。
## 数据层（Bonds / Relics / BondData / RelicData）落地前用弱类型访问。
## TODO: 等数据层落地后收紧类型。

## Object.get 只支持单参，字典式的默认值需在此兜底。
static func _field(source, key: String, fallback = null):
	var value = source.get(key)
	return value if value != null else fallback


const TIER_COLORS: Array[Color] = [
	Color(0.78, 0.82, 0.90), # 普通灰
	Color(0.42, 0.72, 1.00), # 稀有蓝
	Color(0.86, 0.55, 1.00), # 史诗紫
	Color(1.00, 0.84, 0.35), # 传说金
]
const INACTIVE := Color(0.45, 0.49, 0.57)

var _root: Control


func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


## bonds / relics 可选：测试可直接注入 mock；缺省时从树里找同名节点。
func open(bonds: Node = null, relics: Node = null) -> void:
	if bonds == null:
		bonds = get_node_or_null("/root/Bonds")
	if relics == null:
		relics = get_node_or_null("/root/Relics")
	_build_ui(bonds, relics)
	visible = true


func close() -> void:
	visible = false


func _build_ui(bonds: Node, relics: Node) -> void:
	for child in _root.get_children():
		child.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.92)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 56)
	margin.add_theme_constant_override("margin_bottom", 40)
	_root.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)

	var title := Label.new()
	title.text = "羁绊与道具"
	title.add_theme_font_size_override("font_size", 46)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(title)

	# 顶部：已收集道具
	column.add_child(_section_label("已收集道具"))
	var relic_list := _make_relic_list(relics)
	column.add_child(relic_list)

	column.add_child(_section_label("羁绊"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)

	var bond_list := VBoxContainer.new()
	bond_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bond_list.add_theme_constant_override("separation", 12)
	scroll.add_child(bond_list)
	for bond in _bond_list(bonds):
		bond_list.add_child(_make_bond_row(bond, bonds))

	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size = Vector2(0, 92)
	back.add_theme_font_size_override("font_size", 32)
	back.pressed.connect(close)
	column.add_child(back)


func _make_relic_list(relics: Node) -> VBoxContainer:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	var owned: Array = []
	if relics != null and relics.get("owned") != null:
		owned = relics.get("owned")
	if owned.is_empty():
		list.add_child(_muted_label("尚未收集道具"))
		return list
	for relic in owned:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.add_child(_relic_icon(relic))
		var label := Label.new()
		var tags := _relic_tags(relic)
		label.text = "%s  [%s]" % [_field(relic, "display_name", "?"), "、".join(tags)]
		label.add_theme_font_size_override("font_size", 24)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		list.add_child(row)
	return list


func _relic_tags(relic) -> PackedStringArray:
	var tags = _field(relic, "tags")
	if tags is PackedStringArray:
		return tags
	if tags is Array:
		return PackedStringArray(tags)
	return PackedStringArray()


func _relic_icon(relic) -> Panel:
	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(36, 36)
	var sb := StyleBoxFlat.new()
	var c: Color = relic.rarity_color() if relic.has_method(&"rarity_color") \
		else _field(relic, "theme_color", Color(0.42, 0.72, 1.0))
	sb.bg_color = Color(c.r, c.g, c.b, 0.9)
	sb.set_corner_radius_all(8)
	icon.add_theme_stylebox_override("panel", sb)
	return icon


## 返回全部羁绊定义（Bonds.bonds 数组），供逐条渲染。
func _bond_list(bonds: Node) -> Array:
	if bonds == null:
		return []
	var list = bonds.get("bonds")
	return list if list != null else []


func _make_bond_row(bond, bonds: Node) -> PanelContainer:
	var id: StringName = StringName(String(_field(bond, "id")))
	var tiers: Array = _field(bond, "tiers", [])
	var active_tier: int = _active_tier_for(bonds, id)
	var count: int = _count_for(bonds, id)
	var next_threshold: int = _next_threshold(tiers, active_tier, count)
	var color := TIER_COLORS[clampi(active_tier, 0, TIER_COLORS.size() - 1)] if active_tier > 0 else INACTIVE

	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _bond_style(active_tier > 0, color))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)

	var head := Label.new()
	head.text = "%s   [%s]" % [_field(bond, "display_name", "?"), _field(bond, "tag", "?")]
	head.add_theme_font_size_override("font_size", 28)
	head.add_theme_color_override("font_color", color)
	box.add_child(head)

	var tier_text := "%d/%d" % [count, next_threshold] if next_threshold > 0 else "%d（已满档）" % count
	var status := Label.new()
	status.text = "标签 %d · %s" % [count, tier_text]
	status.add_theme_font_size_override("font_size", 22)
	status.add_theme_color_override("font_color", RARITY_MUTED if active_tier == 0 else color)
	box.add_child(status)

	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 8)
	box.add_child(pips)
	for i in tiers.size():
		pips.add_child(_tier_pip(i < active_tier, TIER_COLORS[clampi(i + 1, 0, TIER_COLORS.size() - 1)]))

	if active_tier > 0:
		var bonus := Label.new()
		bonus.text = "当前加成：%s" % _active_bonus_text(bond, active_tier)
		bonus.add_theme_font_size_override("font_size", 22)
		bonus.add_theme_color_override("font_color", Color(0.55, 0.92, 0.60))
		box.add_child(bonus)

	var desc := Label.new()
	desc.text = _field(bond, "description", "")
	desc.add_theme_font_size_override("font_size", 20)
	desc.add_theme_color_override("font_color", RARITY_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	return row


func _tier_pip(lit: bool, color: Color) -> Panel:
	var pip := Panel.new()
	pip.custom_minimum_size = Vector2(28, 12)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color if lit else Color(0.20, 0.23, 0.30)
	sb.set_corner_radius_all(4)
	pip.add_theme_stylebox_override("panel", sb)
	return pip


func _bond_style(active: bool, color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color.r * 0.16, color.g * 0.16, color.b * 0.22, 0.96) if active \
		else Color(0.09, 0.10, 0.14, 0.96)
	sb.border_color = color if active else Color(0.24, 0.28, 0.36)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb


## 当前激活档位（Bonds.tier_of 返回 0=未激活、1-based 档位）。
func _active_tier_for(bonds: Node, id: StringName) -> int:
	if bonds == null or not bonds.has_method(&"tier_of"):
		return 0
	return int(bonds.call(&"tier_of", id))


## 按羁绊 id 取当前标签收集数。
func _count_for(bonds: Node, id: StringName) -> int:
	if bonds == null or not bonds.has_method(&"count_of"):
		return 0
	return int(bonds.call(&"count_of", id))


## 下一档所需收集数；已满档返回 0。
func _next_threshold(tiers: Array, active_tier: int, count: int) -> int:
	for i in tiers.size():
		var threshold: int = int(_field(tiers[i], "count", 0)) if tiers[i] is Dictionary else int(tiers[i])
		if threshold > count:
			return threshold
	return 0


func _active_bonus_text(bond, tier: int) -> String:
	if bond.has_method(&"tier_description"):
		var text: String = bond.call(&"tier_description", tier)
		if text != "":
			return text
	return "档位 %d" % tier


func _section_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88))
	return l


func _muted_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 24)
	l.add_theme_color_override("font_color", INACTIVE)
	return l


const RARITY_MUTED := Color(0.72, 0.78, 0.88)
