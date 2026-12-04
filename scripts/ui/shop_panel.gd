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
var _shown_gold: int = -1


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
	get_tree().paused = false


## 打开商店。wave 用于定价，is_final 为真时按钮文案变为「进入下一波」。
func open(wave: int, is_final: bool = false) -> void:
	_wave = wave
	_refresh_cost = GameConfig.SHOP_REFRESH_BASE
	_pending_item = null
	_roll_offers()
	_build_ui(is_final)
	visible = true
	get_tree().paused = true


func _roll_offers() -> void:
	_offers.clear()
	for i in GameConfig.SHOP_EQUIP_OFFERS:
		_offers.append(_pool.roll(_wave))


func _build_ui(is_final: bool) -> void:
	for child in _root.get_children():
		child.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.06, 0.88)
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
	vbox.add_child(head)

	var title := Label.new()
	title.text = "军需商店"
	title.add_theme_font_size_override("font_size", 42)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	_gold_label = Label.new()
	_gold_label.text = "金币 %d" % RunState.gold
	_gold_label.add_theme_font_size_override("font_size", 34)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	head.add_child(_gold_label)
	if _shown_gold >= 0 and _shown_gold != RunState.gold:
		call_deferred("_bounce_gold")
	_shown_gold = RunState.gold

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
	heal.custom_minimum_size = Vector2(0, 84)
	heal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heal.add_theme_font_size_override("font_size", 26)
	var p := get_tree().get_first_node_in_group("player")
	var full_hp: bool = p != null and p.health >= p.max_health - 0.01
	heal.disabled = RunState.gold < GameConfig.SHOP_HEAL_PRICE or full_hp
	heal.pressed.connect(_on_heal)
	actions.add_child(heal)

	var refresh := Button.new()
	refresh.text = "刷新（%d 金）" % _refresh_cost
	refresh.custom_minimum_size = Vector2(0, 84)
	refresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh.add_theme_font_size_override("font_size", 26)
	refresh.disabled = RunState.gold < _refresh_cost
	refresh.pressed.connect(_on_refresh)
	actions.add_child(refresh)

	if _pending_item != null:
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
		cancel.pressed.connect(func() -> void:
			_pending_item = null
			_build_ui(false))
		actions.add_child(cancel)

	# 金币溢出口：永久强化伤害，给后期用不完的金币一个去处
	var train := Button.new()
	train.text = "强化 +%d%% 伤害（%d 金，已强化 %d 次）" % [
		int(round(GameConfig.TRAIN_DAMAGE_STEP * 100.0)), _train_cost(), RunState.upgrade_stacks(&"_train")
	]
	train.custom_minimum_size = Vector2(0, 84)
	train.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train.add_theme_font_size_override("font_size", 26)
	train.disabled = RunState.gold < _train_cost()
	train.pressed.connect(_on_train)
	vbox.add_child(train)

	var go := Button.new()
	go.text = "进入结算" if is_final else "继续战斗"
	go.custom_minimum_size = Vector2(0, 92)
	go.add_theme_font_size_override("font_size", 32)
	go.pressed.connect(_on_continue.bind(is_final))
	vbox.add_child(go)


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
	btn.custom_minimum_size = Vector2(0, 92)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 20)
	var item: EquipItem = RunState.equip_slots[index]
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(12)
	sb.set_border_width_all(2)
	if item == null:
		btn.text = "空"
		sb.bg_color = Color(0.10, 0.12, 0.17, 0.95)
		sb.border_color = Color(0.28, 0.32, 0.40)
		btn.disabled = true
	else:
		var c := item.rarity_color()
		btn.text = item.display_name
		sb.bg_color = Color(c.r * 0.18, c.g * 0.18, c.b * 0.24, 0.96)
		sb.border_color = c
		sb.set_border_width_all(4)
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
	btn.custom_minimum_size = Vector2(0, 100)
	btn.add_theme_font_size_override("font_size", 24)
	var c := item.rarity_color()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(c.r * 0.16, c.g * 0.16, c.b * 0.22, 0.96)
	sb.border_color = c
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, sb)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.offset_left = 18
	box.offset_right = -18
	box.offset_top = 10
	box.offset_bottom = -10
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	btn.add_child(box)

	var line := Label.new()
	line.text = "%s  [%s]   %d 金" % [item.display_name, item.rarity_name(), item.price]
	line.add_theme_font_size_override("font_size", 26)
	line.add_theme_color_override("font_color", c)
	box.add_child(line)

	var affix := Label.new()
	affix.text = item.summary()
	affix.add_theme_font_size_override("font_size", 21)
	affix.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(affix)

	var affordable: bool = RunState.gold >= item.price
	var tag := Label.new()
	tag.text = "可购买" if affordable else "买不起"
	tag.add_theme_font_size_override("font_size", 19)
	tag.add_theme_color_override("font_color",
		Color(0.55, 0.92, 0.60) if affordable else Color(0.85, 0.45, 0.42))
	box.add_child(tag)

	btn.disabled = not affordable
	btn.modulate.a = 1.0 if affordable else 0.55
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
			_build_ui(false)
			return
	# 槽满 → 进入替换模式
	_pending_item = item
	_build_ui(false)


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
	Sfx.play(&"coin")
	GameEvents.notice.emit("换下 %s，装上 %s" % [old.display_name, _pending_item.display_name])
	_pending_item = null
	_build_ui(false)


func _on_sell_pending() -> void:
	if _pending_item == null:
		return
	RunState.add_gold(_sell_value(_pending_item))
	_offers.erase(_pending_item)
	_pending_item = null
	_build_ui(false)


func _on_heal() -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	if player.health >= player.max_health - 0.01:
		return
	if not RunState.try_spend_gold(GameConfig.SHOP_HEAL_PRICE):
		return
	player.call("heal", player.max_health * GameConfig.SHOP_HEAL_RATIO)
	_build_ui(false)


func _on_refresh() -> void:
	if not RunState.try_spend_gold(_refresh_cost):
		return
	_refresh_cost += GameConfig.SHOP_REFRESH_STEP
	_pending_item = null
	_roll_offers()
	_build_ui(false)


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
	_build_ui(false)


func _on_continue(is_final: bool) -> void:
	close()
	shop_closed.emit(is_final)
