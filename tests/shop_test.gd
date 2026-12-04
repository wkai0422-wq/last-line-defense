extends Node
## 商店流程测试（场景方式运行，autoload 可用）。
## 运行：godot_console --headless --path F:\Godot res://tests/shop_test.tscn

var _pass := 0
var _fail := 0
var _shop: ShopPanel
var _player: Player


func _ready() -> void:
	_player = load("res://scenes/actors/player.tscn").instantiate()
	add_child(_player)
	_shop = ShopPanel.new()
	add_child(_shop)
	await get_tree().process_frame

	await _test_buy_into_empty_slot()
	await _test_buy_fills_four_slots()
	await _test_replace_mode()
	await _test_sell_pending()
	await _test_refresh_cost()
	await _test_train()
	await _test_train_insufficient()

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _force_offers() -> void:
	# 把手上的商品全换成便宜可控的，避免随机价格干扰断言
	_shop._offers.clear()
	var pool := EquipPool.new()
	for i in GameConfig.SHOP_EQUIP_OFFERS:
		var it := pool.roll(1, EquipItem.Rarity.COMMON)
		it.price = 10
		_shop._offers.append(it)


func _test_buy_into_empty_slot() -> void:
	print("[买入空槽]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	_force_offers()
	RunState.add_gold(50)
	var item: EquipItem = _shop._offers[0]
	var before := _shop._offers.size()
	_shop._on_buy(item)
	await get_tree().process_frame
	_check(RunState.equip_slots[0] == item, "第 1 件装备进入第 1 个空槽")
	_check(RunState.gold == 40, "金币 50-10=40（实得 %d）" % RunState.gold)
	_check(_shop._offers.size() == before - 1, "买走的商品从货架移除")
	_check(RunState.equip_damage_mult >= 1.0, "装备后已重算加成")


func _test_buy_fills_four_slots() -> void:
	print("[买满 4 槽]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	RunState.add_gold(200)
	var pool := EquipPool.new()
	var filled := 0
	while filled < GameConfig.EQUIP_SLOT_COUNT:
		_force_offers()
		_shop._on_buy(_shop._offers[0])
		filled += 1
	var count := 0
	for s in RunState.equip_slots:
		if s != null:
			count += 1
	_check(count == GameConfig.EQUIP_SLOT_COUNT, "4 个槽位全部装满")


func _test_replace_mode() -> void:
	print("[槽满 → 替换模式]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	RunState.add_gold(999)
	for i in GameConfig.EQUIP_SLOT_COUNT:
		_force_offers()
		_shop._on_buy(_shop._offers[0])
	var old_item: EquipItem = RunState.equip_slots[0]
	_force_offers()
	var new_item: EquipItem = _shop._offers[0]
	var gold_before := RunState.gold
	_shop._on_buy(new_item)
	_check(_shop._pending_item == new_item, "槽满时进入待替换状态")
	_check(RunState.equip_slots[0] == old_item, "此时尚未替换")

	await get_tree().process_frame
	var cancel: Button = null
	for node in _shop._root.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == "取消":
			cancel = button
			break
	_check(cancel != null and cancel.can_process() and not cancel.disabled, "商店暂停时可点击取消")
	if cancel != null:
		cancel.pressed.emit()
		_check(_shop._pending_item == null, "取消后退出替换模式")
		_check(RunState.gold == gold_before and RunState.equip_slots[0] == old_item
			and _shop._offers.has(new_item), "取消后余额、装备和商品均保留")
		_shop._on_buy(new_item)
	_shop._on_slot_pressed(0)
	await get_tree().process_frame
	_check(RunState.equip_slots[0] == new_item, "点击槽位后完成替换")
	_check(_shop._pending_item == null, "替换后退出待替换状态")


func _test_sell_pending() -> void:
	print("[出售待替换装备]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	RunState.add_gold(999)
	for i in GameConfig.EQUIP_SLOT_COUNT:
		_force_offers()
		_shop._on_buy(_shop._offers[0])
	_force_offers()
	var item: EquipItem = _shop._offers[0]
	item.price = 100
	_shop._on_buy(item)
	var gold_before := RunState.gold
	_shop._on_sell_pending()
	_check(RunState.gold == gold_before + 50, "出售返还 50%%（%d → %d）" % [gold_before, RunState.gold])
	_check(_shop._pending_item == null, "出售后清空待替换")


func _test_refresh_cost() -> void:
	print("[刷新涨价]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	RunState.add_gold(100)
	var c1: int = _shop._refresh_cost
	_shop._on_refresh()
	var c2: int = _shop._refresh_cost
	_check(c2 == c1 + GameConfig.SHOP_REFRESH_STEP, "刷新费用 %d → %d（+%d）" % [c1, c2, GameConfig.SHOP_REFRESH_STEP])
	_check(RunState.gold == 100 - c1, "刷新扣了 %d 金" % c1)
	# 重开一局后刷新价应重置
	_shop.open(1, false)
	await get_tree().process_frame
	_check(_shop._refresh_cost == GameConfig.SHOP_REFRESH_BASE, "重开商店后刷新价重置为 %d" % GameConfig.SHOP_REFRESH_BASE)


func _test_train() -> void:
	print("[金币溢出口：永久强化]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	RunState.add_gold(500)
	var cost1: int = _shop._train_cost()
	var dmg_before: float = RunState.damage_mult
	_shop._on_train()
	_check(is_equal_approx(RunState.damage_mult, dmg_before + GameConfig.TRAIN_DAMAGE_STEP),
		"强化后伤害倍率 %.2f → %.2f" % [dmg_before, RunState.damage_mult])
	_check(RunState.gold == 500 - cost1, "强化扣了 %d 金（剩 %d）" % [cost1, RunState.gold])
	var cost2: int = _shop._train_cost()
	_check(cost2 == cost1 + GameConfig.TRAIN_PRICE_STEP,
		"强化价格递增 %d → %d（+%d）" % [cost1, cost2, GameConfig.TRAIN_PRICE_STEP])


func _test_train_insufficient() -> void:
	print("[强化金币不足]")
	RunState.start_run()
	_shop.open(1, false)
	await get_tree().process_frame
	RunState.add_gold(GameConfig.TRAIN_PRICE_BASE - 1)
	var dmg_before: float = RunState.damage_mult
	_shop._on_train()
	_check(is_equal_approx(RunState.damage_mult, dmg_before), "金币不足时强化不生效")
	_check(RunState.gold == GameConfig.TRAIN_PRICE_BASE - 1, "金币不足时不被扣款")
