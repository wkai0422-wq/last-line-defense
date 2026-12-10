class_name ShopPanel
extends CanvasLayer
## 波间商店。每波结束弹出，暂停游戏；可购买装备 / 回血 / 刷新。
## 购买装备后若槽位已满则进入「替换」模式：点已有槽位替换，或选择出售返还 50%。

signal shop_closed

var _offers: Array[EquipItem] = []
var _pool: EquipPool
var _root: Control
var _refresh_cost: int = GameConfig.SHOP_REFRESH_BASE
var _pending_item: EquipItem = null
var _wave: int = 1
var _status: Label
var _gold_label: Label
var _health_label: Label
var _shown_gold: int = -1
var _is_final: bool = false
# 首局首店：两件固定商品并列、限购一件、底部「进入第 2 波」
var _guided: bool = false
var _guided_pick_id: StringName = &""
var _guided_bought: bool = false
var _guided_bought_item: EquipItem = null
var _guided_items: Array[EquipItem] = []


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pool = EquipPool.new()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func close() -> void:
	visible = false
	_pending_item = null
	_guided = false
	_guided_bought = false
	_guided_bought_item = null
	get_tree().paused = false


## 打开商店。wave 用于定价，is_final 为真时按钮文案变为「进入下一波」。
func open(wave: int, is_final: bool = false) -> void:
	_guided = false
	_guided_bought = false
	_guided_bought_item = null
	_wave = wave
	_refresh_cost = GameConfig.SHOP_REFRESH_BASE
	_pending_item = null
	_roll_offers()
	_build_ui(is_final)
	visible = true
	get_tree().paused = true


## 打开首局首店：按首选强化给「延续打法 / 补足短板」两件固定商品，
## 均定价 GUIDED_SHOP_PRICE，同店限购一件，底部按钮为「进入第 2 波」。
func open_guided(wave: int, first_pick_id: StringName, is_final: bool = false) -> void:
	_guided = true
	_guided_pick_id = first_pick_id
	_guided_bought = false
	_guided_bought_item = null
	_wave = wave
	_refresh_cost = GameConfig.SHOP_REFRESH_BASE
	_pending_item = null
	_roll_guided_offers()
	_build_ui(is_final)
	visible = true
	get_tree().paused = true


func _roll_offers() -> void:
	_offers.clear()
	for i in GameConfig.SHOP_EQUIP_OFFERS:
		_offers.append(_pool.roll(_wave))


## 首店货架：首选有映射就延续 + 补短，没有就退回「输出 / 生存」两条选择。
func _roll_guided_offers() -> void:
	_offers.clear()
	_guided_items.clear()
	var pair: Array = GameConfig.GUIDED_SHOP_PAIRS.get(_guided_pick_id, GameConfig.GUIDED_SHOP_FALLBACK_PAIR)
	for id in pair:
		var item := GuidedCatalog.make_item(id)
		if item == null:
			push_error("首店商品资源缺失：%s" % [id])
			continue
		_offers.append(item)
		_guided_items.append(item)
	if _offers.is_empty():
		push_error("首店没有可用商品，回退随机货架")
		_guided = false
		_roll_offers()


func _build_ui(is_final: bool) -> void:
	for child in _root.get_children():
		child.queue_free()
	_is_final = is_final

	if _guided:
		_build_guided_ui()
		return

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.022, 0.048, 0.90)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 162)
	margin.add_theme_constant_override("margin_bottom", 34)
	_root.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vbox.add_child(head)

	var title := Label.new()
	title.text = "军需商店"
	title.add_theme_font_size_override("font_size", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	head.add_child(UiStyle.make_icon(ArtAssets.icon_gold(), 26.0, Color(1.0, 0.84, 0.35)))
	_gold_label = Label.new()
	_gold_label.text = "金币 %d" % RunState.gold
	_gold_label.add_theme_font_size_override("font_size", 32)
	if ArtAssets.hud_font() != null:
		_gold_label.add_theme_font_override("font", ArtAssets.hud_font())
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	head.add_child(_gold_label)
	if _shown_gold >= 0 and _shown_gold != RunState.gold:
		call_deferred("_bounce_gold")
	_shown_gold = RunState.gold

	vbox.add_child(UiStyle.make_divider())

	# 装备槽
	vbox.add_child(_section_label("装备槽（%d/%d）" % [_equipped_count(), GameConfig.EQUIP_SLOT_COUNT]))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 10)
	vbox.add_child(slots)
	for i in GameConfig.EQUIP_SLOT_COUNT:
		slots.add_child(_make_slot_button(i))

	vbox.add_child(_section_label("商品"))

	if _pending_item != null:
		_status = _section_label("槽位已满：点击上方槽位替换，或出售「%s」返还 %d 金" % [
			_pending_item.display_name, _sell_value(_pending_item)
		])
		_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_status.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
		vbox.add_child(_status)
	else:
		_status = _section_label("选择一件装备购买")
		vbox.add_child(_status)

	for item in _offers:
		vbox.add_child(_make_offer_button(item))
	var actions := GridContainer.new()
	actions.columns = 2
	actions.add_theme_constant_override("h_separation", 12)
	actions.add_theme_constant_override("v_separation", 12)
	vbox.add_child(actions)

	var heal := Button.new()
	heal.text = "回血 %d%%（%d 金）" % [int(round(GameConfig.SHOP_HEAL_RATIO * 100.0)), GameConfig.SHOP_HEAL_PRICE]
	heal.custom_minimum_size = Vector2(0, 78)
	heal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal.add_theme_font_size_override("font_size", 24)
	var p := get_tree().get_first_node_in_group("player")
	var full_hp: bool = p != null and p.health >= p.max_health - 0.01
	heal.disabled = RunState.gold < GameConfig.SHOP_HEAL_PRICE or full_hp
	UiStyle.apply_secondary_button(heal, Color(0.32, 0.78, 0.52))
	heal.pressed.connect(_on_heal)
	actions.add_child(heal)

	var refresh := Button.new()
	refresh.text = "刷新（%d 金）" % _refresh_cost
	refresh.custom_minimum_size = Vector2(0, 78)
	refresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh.add_theme_font_size_override("font_size", 24)
	refresh.disabled = RunState.gold < _refresh_cost
	UiStyle.apply_secondary_button(refresh, Color(0.38, 0.66, 0.96))
	refresh.pressed.connect(_on_refresh)
	actions.add_child(refresh)

	if _pending_item != null:
		var sell := Button.new()
		sell.text = "出售 +%d 金" % _sell_value(_pending_item)
		sell.custom_minimum_size = Vector2(0, 78)
		sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell.add_theme_font_size_override("font_size", 24)
		UiStyle.apply_secondary_button(sell, Color(0.95, 0.76, 0.32))
		sell.pressed.connect(_on_sell_pending)
		actions.add_child(sell)

		var cancel := Button.new()
		cancel.text = "取消"
		cancel.custom_minimum_size = Vector2(0, 78)
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel.add_theme_font_size_override("font_size", 24)
		UiStyle.apply_secondary_button(cancel, Color(0.55, 0.62, 0.74))
		cancel.pressed.connect(func() -> void:
			_pending_item = null
			_build_ui(_is_final))
		actions.add_child(cancel)

	# 金币溢出口：永久强化伤害，给后期用不完的金币一个去处
	var train := Button.new()
	train.text = "强化 +%d%% 伤害（%d 金，已强化 %d 次）" % [
		int(round(GameConfig.TRAIN_DAMAGE_STEP * 100.0)), _train_cost(), RunState.upgrade_stacks(&"_train")
	]
	train.custom_minimum_size = Vector2(0, 76)
	train.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train.add_theme_font_size_override("font_size", 24)
	train.disabled = RunState.gold < _train_cost()
	UiStyle.apply_secondary_button(train, Color(0.88, 0.52, 0.36))
	train.pressed.connect(_on_train)
	vbox.add_child(train)

	var go := Button.new()
	go.text = "进入结算" if is_final else "继续战斗"
	go.custom_minimum_size = Vector2(0, 88)
	go.add_theme_font_size_override("font_size", 32)
	UiStyle.apply_primary_button(go)
	go.pressed.connect(_on_continue.bind(is_final))
	vbox.add_child(go)


## 首局首店：生命与金币、两件并列商品、限购一件、底部「进入第 2 波」。
func _build_guided_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.9)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 168)
	margin.add_theme_constant_override("margin_bottom", 40)
	_root.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 14)
	scroll.add_child(vbox)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	vbox.add_child(head)

	var title := Label.new()
	title.text = "军需商店"
	title.add_theme_font_size_override("font_size", 42)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	_health_label = Label.new()
	_health_label.add_theme_font_size_override("font_size", 26)
	_health_label.add_theme_color_override("font_color", Color(0.55, 0.92, 0.62))
	head.add_child(_health_label)
	_refresh_health_label()

	_gold_label = Label.new()
	_gold_label.text = "金币 %d" % RunState.gold
	_gold_label.add_theme_font_size_override("font_size", 34)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	head.add_child(_gold_label)
	if _shown_gold >= 0 and _shown_gold != RunState.gold:
		call_deferred("_bounce_gold")
	_shown_gold = RunState.gold

	vbox.add_child(_section_label("选一件带走，剩下的钱留到下一波"))

	# 两件并列：延续打法 / 补足短板
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	vbox.add_child(row)
	for item in _guided_items:
		row.add_child(_make_guided_offer_button(item))

	if _guided_bought and _guided_bought_item != null:
		var bought := _section_label("已购「%s」，本店另一件不再售卖" % _guided_bought_item.display_name)
		bought.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bought.add_theme_color_override("font_color", Color(0.55, 0.92, 0.60))
		vbox.add_child(bought)

	vbox.add_child(_section_label("装备槽（%d/%d）" % [_equipped_count(), GameConfig.EQUIP_SLOT_COUNT]))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 10)
	vbox.add_child(slots)
	for i in GameConfig.EQUIP_SLOT_COUNT:
		slots.add_child(_make_slot_button(i))

	if _pending_item != null:
		var st := _section_label("槽位已满：点击上方槽位替换，或出售「%s」返还 %d 金" % [
			_pending_item.display_name, _sell_value(_pending_item)
		])
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		st.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
		vbox.add_child(st)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 12)
		vbox.add_child(actions)
		var sell := Button.new()
		sell.text = "出售 +%d 金" % _sell_value(_pending_item)
		sell.custom_minimum_size = Vector2(0, 84)
		sell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sell.add_theme_font_size_override("font_size", 26)
		sell.pressed.connect(_on_sell_pending)
		actions.add_child(sell)
		var cancel := Button.new()
		cancel.text = "取消"
		cancel.custom_minimum_size = Vector2(0, 84)
		cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cancel.add_theme_font_size_override("font_size", 26)
		cancel.pressed.connect(_on_guided_cancel)
		actions.add_child(cancel)

	var go := Button.new()
	go.text = "进入第 %d 波" % maxi(2, _wave + 1)
	go.custom_minimum_size = Vector2(0, 92)
	go.add_theme_font_size_override("font_size", 34)
	UiStyle.apply_primary_button(go)
	go.pressed.connect(_on_continue.bind(_is_final))
	vbox.add_child(go)


## 首店商品卡：正式名称 / 用途标签 / 效果 / 价格，买不起也保留标价并显示差额。
func _make_guided_offer_button(item: EquipItem) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 200)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 24)

	var sold := _guided_bought
	var affordable := RunState.gold >= item.price
	var c := Color(1.0, 0.84, 0.35) if not sold else Color(0.45, 0.48, 0.55)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(c.r * 0.16, c.g * 0.16, c.b * 0.22, 0.96)
	sb.border_color = c
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(state, sb)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.offset_left = 16
	box.offset_right = -16
	box.offset_top = 12
	box.offset_bottom = -12
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	btn.add_child(box)

	var name_label := Label.new()
	name_label.text = item.display_name
	name_label.add_theme_font_size_override("font_size", 30)
	name_label.add_theme_color_override("font_color", c)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(name_label)

	if item.purpose_tag != "":
		var tag_label := Label.new()
		tag_label.text = "［%s］" % item.purpose_tag
		tag_label.add_theme_font_size_override("font_size", 24)
		tag_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		box.add_child(tag_label)

	var affix := Label.new()
	affix.text = item.summary()
	affix.add_theme_font_size_override("font_size", 22)
	affix.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(affix)

	var price_label := Label.new()
	price_label.text = "%d 金" % item.price
	price_label.add_theme_font_size_override("font_size", 26)
	price_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	box.add_child(price_label)

	var hint := Label.new()
	if sold:
		hint.text = "本店已购一件"
	elif affordable:
		hint.text = "可购买"
	else:
		hint.text = "还差 %d 金" % maxi(0, item.price - RunState.gold)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color",
		Color(0.55, 0.92, 0.60) if (affordable and not sold) else Color(0.85, 0.45, 0.42))
	box.add_child(hint)

	btn.disabled = sold or not affordable
	btn.modulate.a = 1.0 if (affordable and not sold) else 0.55
	btn.pressed.connect(_on_guided_buy.bind(item))
	return btn


func _refresh_health_label() -> void:
	if _health_label == null or not is_instance_valid(_health_label):
		return
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		_health_label.text = "生命 -"
		return
	_health_label.text = "生命 %d/%d" % [int(ceil(p.health)), int(ceil(p.max_health))]


## 首店购买：扣钱、装备、另一件停止售卖；槽满时交给玩家确认替换。
func _on_guided_buy(item: EquipItem) -> void:
	if _guided_bought:
		return
	if RunState.gold < item.price:
		return
	for i in GameConfig.EQUIP_SLOT_COUNT:
		if RunState.equip_slots[i] == null:
			if not RunState.try_spend_gold(item.price):
				return
			RunState.equip_slots[i] = item
			RunState.recompute_equip_bonus()
			_guided_bought = true
			_guided_bought_item = item
			Sfx.play(&"coin")
			GameEvents.notice.emit("装备 %s" % item.display_name)
			_build_ui(_is_final)
			return
	_pending_item = item
	_build_ui(_is_final)


func _on_guided_cancel() -> void:
	_pending_item = null
	_build_ui(_is_final)


func _section_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(0.72, 0.78, 0.88))
	return l


## 金币变化后让数字弹一下，强化消费反馈。
func _bounce_gold() -> void:
	if _gold_label == null or not is_instance_valid(_gold_label):
		return
	_gold_label.pivot_offset = _gold_label.size * 0.5
	_gold_label.scale = Vector2(1.35, 1.35)
	var tw := create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_gold_label, "scale", Vector2.ONE, 0.45)


func _equipped_count() -> int:
	var n := 0
	for s in RunState.equip_slots:
		if s != null:
			n += 1
	return n


func _sell_value(item: EquipItem) -> int:
	return maxi(1, int(round(float(item.price) * GameConfig.EQUIP_SELL_RATIO)))


func _make_slot_button(index: int) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 88)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 19)
	var item: EquipItem = RunState.equip_slots[index]
	var sb: StyleBoxFlat
	if item == null:
		btn.text = "空槽 %d" % (index + 1)
		sb = UiStyle.card_style(Color(0.28, 0.34, 0.45), 1, 0.7, 12)
		btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.52, 0.62))
		btn.disabled = true
	else:
		var c := item.rarity_color()
		btn.text = "%s\n[%s]" % [item.display_name, item.rarity_name()]
		sb = UiStyle.card_style(c, 3, 1.0, 12)
		btn.add_theme_color_override("font_color", c.lightened(0.2))
		btn.add_theme_color_override("font_disabled_color", c.lightened(0.15))
		btn.disabled = _pending_item == null
		btn.pressed.connect(_on_slot_pressed.bind(index))
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_stylebox_override("disabled", sb)
	return btn


func _make_offer_button(item: EquipItem) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 122)
	btn.add_theme_font_size_override("font_size", 24)
	var c := item.rarity_color()
	var affordable: bool = RunState.gold >= item.price
	var sb := UiStyle.card_style(c, 2, 1.0, 14)
	var sb_hover := UiStyle.card_style(c, 3, 1.2, 14)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_hover)
	btn.add_theme_stylebox_override("focus", sb_hover)
	btn.add_theme_stylebox_override("disabled", sb)

	var strip := ColorRect.new()
	strip.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	strip.offset_right = 6
	strip.color = c
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(strip)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.offset_left = 20
	box.offset_right = -18
	box.offset_top = 10
	box.offset_bottom = -10
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	btn.add_child(box)

	var head_row := HBoxContainer.new()
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_theme_constant_override("separation", 8)
	box.add_child(head_row)

	var line := Label.new()
	line.text = "%s  [%s]" % [item.display_name, item.rarity_name()]
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_font_size_override("font_size", 25)
	line.add_theme_color_override("font_color", c.lightened(0.15))
	head_row.add_child(line)

	head_row.add_child(UiStyle.make_pill("%d 金" % item.price,
		Color(1.0, 0.82, 0.32) if affordable else Color(0.85, 0.42, 0.40), 19))

	var affix := Label.new()
	affix.text = item.summary()
	affix.add_theme_font_size_override("font_size", 21)
	affix.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	affix.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(affix)

	var tag := Label.new()
	tag.text = "点击购买" if affordable else "金币不足（还差 %d 金）" % maxi(0, item.price - RunState.gold)
	tag.add_theme_font_size_override("font_size", 18)
	tag.add_theme_color_override("font_color",
		Color(0.55, 0.92, 0.62) if affordable else Color(0.88, 0.48, 0.45))
	box.add_child(tag)

	btn.disabled = not affordable
	btn.modulate.a = 1.0 if affordable else 0.58
	btn.pressed.connect(_on_buy.bind(item))
	return btn


func _on_buy(item: EquipItem) -> void:
	if RunState.gold < item.price:
		return
	# 有空槽直接装
	for i in GameConfig.EQUIP_SLOT_COUNT:
		if RunState.equip_slots[i] == null:
			if not RunState.try_spend_gold(item.price):
				return
			RunState.equip_slots[i] = item
			RunState.recompute_equip_bonus()
			_offers.erase(item)
			Sfx.play(&"coin")
			GameEvents.notice.emit("装备 %s" % item.display_name)
			_build_ui(_is_final)
			return
	# 槽满 → 进入替换模式
	_pending_item = item
	_build_ui(_is_final)


func _on_slot_pressed(index: int) -> void:
	if _pending_item == null:
		return
	var old: EquipItem = RunState.equip_slots[index]
	if old == null:
		return
	if RunState.gold < _pending_item.price:
		return
	if not RunState.try_spend_gold(_pending_item.price):
		return
	RunState.add_gold(_sell_value(old))
	RunState.equip_slots[index] = _pending_item
	RunState.recompute_equip_bonus()
	_offers.erase(_pending_item)
	if _guided:
		_guided_bought = true
		_guided_bought_item = _pending_item
	Sfx.play(&"coin")
	GameEvents.notice.emit("换下 %s，装上 %s" % [old.display_name, _pending_item.display_name])
	_pending_item = null
	_build_ui(_is_final)


func _on_sell_pending() -> void:
	if _pending_item == null:
		return
	RunState.add_gold(_sell_value(_pending_item))
	_offers.erase(_pending_item)
	_pending_item = null
	_build_ui(_is_final)


func _on_heal() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if player.health >= player.max_health - 0.01:
		return
	if not RunState.try_spend_gold(GameConfig.SHOP_HEAL_PRICE):
		return
	player.call("heal", player.max_health * GameConfig.SHOP_HEAL_RATIO)
	_build_ui(_is_final)


func _on_refresh() -> void:
	if not RunState.try_spend_gold(_refresh_cost):
		return
	_refresh_cost += GameConfig.SHOP_REFRESH_STEP
	_pending_item = null
	_roll_offers()
	_build_ui(_is_final)


## 永久强化的当前价格（按已强化次数递增）。
func _train_cost() -> int:
	return GameConfig.TRAIN_PRICE_BASE + RunState.upgrade_stacks(&"_train") * GameConfig.TRAIN_PRICE_STEP


func _on_train() -> void:
	if not RunState.try_spend_gold(_train_cost()):
		return
	RunState.record_upgrade(&"_train")
	RunState.damage_mult += GameConfig.TRAIN_DAMAGE_STEP
	RunState.stat_changed.emit()
	Sfx.play(&"coin")
	_build_ui(_is_final)


func _on_continue(is_final: bool) -> void:
	close()
	shop_closed.emit(is_final)
