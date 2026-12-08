extends Node
## 首局引导（方案 v0.2 A1–A6）验收测试。
## 只读生产接口，不改 scripts/。跑法：
##   godot_console --headless --path F:\Godot res://tests/guided_test.tscn

const TEMP_SAVE := "user://guided_test_save.json"
const TEMP_SAVE_WAVE2 := "user://guided_test_wave2.json"
const TEMP_SAVE_AUTOLOAD := "user://guided_test_autoload.json"

var _pass: int = 0
var _fail: int = 0
var _real_save: Node = null
var _real_save_path: String = ""


## 主菜单替身：拦下切场景，避免测试节点被销毁。
class TestMenu extends MainMenu:
	var entered_battle: bool = false

	func _enter_battle() -> void:
		entered_battle = true
		_lock_start_button()


func _ready() -> void:
	await get_tree().process_frame
	print("")
	print("---- 首局引导验收 ----")

	# 全程隔离 autoload Save，避免测试写入真实存档。
	_real_save = get_node_or_null("/root/Save")
	if _real_save != null:
		_real_save_path = _real_save.save_path
		_real_save.save_path = TEMP_SAVE_AUTOLOAD
		_real_save.reached_wave2 = false
		_real_save.has_reached_wave2_field = false

	await _test_a1_first_run_flag()
	await _test_a1_menu_entry()
	await _test_a2_wave_label_and_countdown()
	await _test_a2_autofire_hint()
	await _test_a3_guided_cards()
	await _test_a3_single_apply()
	await _test_a5_guided_shop()
	await _test_a6_wave2_marks_guided()

	if _real_save != null:
		_real_save.save_path = _real_save_path
		_real_save.load_data()
	_cleanup(TEMP_SAVE_AUTOLOAD)

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


# ---------------------------------------------------------------- helpers

func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  " + label)
	else:
		_fail += 1
		print("  FAIL  " + label)


func _cleanup(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _new_save(path: String) -> SaveManager:
	var s := SaveManager.new()
	s.save_path = path
	return s


func _free_node(n: Node) -> void:
	if n == null:
		return
	n.queue_free()
	await get_tree().process_frame


## 取首店商品按钮最后一行的提示文本（可购买 / 还差 N 金 / 本店已购一件）。
func _find_hint(btn: Button) -> String:
	var last := ""
	for child in btn.get_children():
		if child is VBoxContainer:
			for label in child.get_children():
				if label is Label:
					last = label.text
	return last


## 生产脚本能否实例化（编译失败时 .new() 会在调用处直接中断用例，先把失败记下来）。
func _can_instantiate(path: String) -> bool:
	var res := load(path)
	if res == null:
		return false
	if res is GDScript:
		return (res as GDScript).can_instantiate()
	return true


## UpgradePool 编译失败时，仍直接校验三张引导卡资源本身是否符合方案数值。
func _check_guided_upgrade_resources() -> void:
	var ids := ["pierce", "multishot", "fire_rate"]
	var want_titles := ["穿甲弹", "分裂弹", "急速扳机"]
	var want_tags := ["群伤", "覆盖", "持续输出"]
	for i in ids.size():
		var up: UpgradeData = load("res://resources/upgrades/%s.tres" % ids[i])
		_check(up != null, "资源 %s.tres 可加载" % ids[i])
		if up == null:
			continue
		_check(up.id == StringName(ids[i]), "资源 %s 的 id 正确" % ids[i])
		_check(up.title == want_titles[i], "资源 %s 正式名称「%s」" % [ids[i], want_titles[i]])
		_check(up.tactic_tag == want_tags[i], "资源 %s 战术标签「%s」" % [ids[i], want_tags[i]])
	_check(GameConfig.GUIDED_UPGRADE_IDS.size() == 3, "GUIDED_UPGRADE_IDS 共三张")
	_check(String(GameConfig.GUIDED_UPGRADE_IDS[0]) == "pierce"
		and String(GameConfig.GUIDED_UPGRADE_IDS[1]) == "multishot"
		and String(GameConfig.GUIDED_UPGRADE_IDS[2]) == "fire_rate",
		"GUIDED_UPGRADE_IDS 顺序为 pierce/multishot/fire_rate")
	var p: UpgradeData = load("res://resources/upgrades/pierce.tres")
	var m: UpgradeData = load("res://resources/upgrades/multishot.tres")
	var f: UpgradeData = load("res://resources/upgrades/fire_rate.tres")
	_check(p != null and p.pierce_add == 1 and p.description.contains("1"), "穿甲弹 pierce_add 1 且描述含 1")
	_check(m != null and m.projectile_count_add == 1 and m.description.contains("1"), "分裂弹 projectile_count_add 1 且描述含 1")
	_check(f != null and is_equal_approx(f.fire_rate_mult_add, 0.18) and f.description.contains("18"),
		"急速扳机 +18% 且描述含 18")


# ---------------------------------------------------------------- A1

func _test_a1_first_run_flag() -> void:
	print("[A1] 首局判定与完成标记")
	_cleanup(TEMP_SAVE)
	var s := _new_save(TEMP_SAVE)

	_check(not s.has_play_history(), "新存档无游玩记录")
	_check(not s.has_reached_wave2_field, "新存档无 reached_wave2 字段")
	_check(s.is_first_run_guided(), "新存档 → 走首局引导")

	s.best_wave = 3
	_check(not s.is_first_run_guided(), "老档 best_wave>0 → 不引导")
	s.best_wave = 0
	s.total_play_time = 42.0
	_check(not s.is_first_run_guided(), "老档 total_play_time>0 → 不引导")
	s.total_play_time = 0.0
	s.total_kills = 7
	_check(not s.is_first_run_guided(), "老档 total_kills>0 → 不引导")
	s.total_kills = 0
	s.clears = 1
	_check(not s.is_first_run_guided(), "老档 clears>0 → 不引导")
	s.clears = 0
	_check(s.is_first_run_guided(), "历史清空后回到引导")

	_check(s.mark_reached_wave2(), "mark_reached_wave2 返回 true")
	_check(s.reached_wave2, "reached_wave2 已置 true")
	_check(s.has_reached_wave2_field, "has_reached_wave2_field 已置 true")
	_check(not s.is_first_run_guided(), "标记后 is_first_run_guided 为 false")
	_check(s.mark_reached_wave2(), "重复标记幂等返回 true")

	var s2 := _new_save(TEMP_SAVE)
	s2.load_data()
	_check(s2.reached_wave2, "落盘后重载 reached_wave2 仍为 true")
	_check(s2.has_reached_wave2_field, "落盘后重载 has_reached_wave2_field 为 true")
	_check(not s2.is_first_run_guided(), "落盘后重载不再引导")
	s2.free()

	s.free()
	_cleanup(TEMP_SAVE)


func _test_a1_menu_entry() -> void:
	print("[A1] 主菜单入口与按钮态")
	RunState.start_run()
	RunState.pending_character_id = &""

	var real := get_node_or_null("/root/Save")
	var expect := false
	if real != null and real.has_method(&"is_first_run_guided"):
		expect = real.call(&"is_first_run_guided")

	var menu := TestMenu.new()
	add_child(menu)
	await get_tree().process_frame

	_check(menu._is_first_run_guided() == expect, "MainMenu._is_first_run_guided 与存档一致")
	_check(menu._start_button != null and menu._start_button.text == "开始游戏", "首页按钮初始为「开始游戏」")
	_check(menu._start_button.disabled == false, "首页按钮初始可点")

	menu._lock_start_button()
	_check(menu._start_button.text == "进入战斗…", "锁定后按钮文案「进入战斗…」")
	_check(menu._start_button.disabled, "锁定后按钮 disabled（双击不产生第二个开局）")
	_check(menu._start_pending, "锁定后 _start_pending 为 true")

	var before := RunState.pending_character_id
	menu._on_start_pressed()
	_check(RunState.pending_character_id == before and not menu.entered_battle,
		"锁定期间重复触发不产生第二个开局事件")

	menu._unlock_start_button("进入战斗失败，请重试")
	_check(menu._start_button.text == "开始游戏", "加载失败后按钮恢复「开始游戏」")
	_check(menu._start_button.disabled == false, "加载失败后按钮可再次点击")
	_check(menu._status_label.text.contains("失败"), "加载失败后首页显示失败提示")

	menu._start_first_run()
	_check(RunState.pending_character_id == GameConfig.FIRST_RUN_CHARACTER_ID,
		"首局入口显式写入 pending_character_id=guardian")
	_check(RunState.pending_character_id == &"guardian", "首局默认角色为铁壁 guardian")
	_check(menu.entered_battle, "首局入口直接进战斗，未经过角色选择")

	RunState.pending_character_id = &""
	await _free_node(menu)


# ---------------------------------------------------------------- A2

func _build_hud() -> Dictionary:
	var main := Node.new()
	main.name = "Main"
	add_child(main)
	var world := Node2D.new()
	world.name = "World"
	main.add_child(world)
	var spawner := EnemySpawner.new()
	world.add_child(spawner)
	spawner.set_process(false)
	var hud := HUD.new()
	main.add_child(hud)
	hud.set_process(false)
	await get_tree().process_frame
	return {"main": main, "world": world, "spawner": spawner, "hud": hud}


func _test_a2_wave_label_and_countdown() -> void:
	print("[A2] 波次文案与倒计时")
	RunState.start_run()
	RunState.guided = true
	var ctx := await _build_hud()
	var hud: HUD = ctx["hud"]
	var spawner: EnemySpawner = ctx["spawner"]

	_check(hud._wave_label != null and hud._wave_label.text == "第 1／10 波",
		"初始波次文案为「第 1／10 波」")
	_check(hud._countdown_label != null, "HUD 存在倒计时标签")

	GameEvents.wave_started.emit(1)
	_check(hud._wave_label.text == "第 1／10 波", "wave_started(1) 后为「第 1／10 波」")

	spawner.wave_time_left = 30.0
	hud._update_countdown()
	_check(hud._countdown_label.text == "剩余 30s", "倒计时 = ceil(30.0) → 剩余 30s")

	spawner.wave_time_left = 12.4
	hud._update_countdown()
	_check(hud._countdown_label.text == "剩余 13s", "倒计时 = ceil(12.4) → 剩余 13s")

	spawner.wave_time_left = 0.0
	hud._update_countdown()
	_check(hud._countdown_label.text == "剩余 0s", "倒计时归零不出现负数")

	spawner.wave_time_left = 30.0
	GameEvents.wave_started.emit(3)
	_check(hud._wave_label.text == "第 3／10 波", "波次推进后文案同步为「第 3／10 波」")

	RunState.guided = false
	await _free_node(ctx["main"])


func _test_a2_autofire_hint() -> void:
	print("[A2] 自动开火提示")
	RunState.start_run()
	RunState.guided = true
	var ctx := await _build_hud()
	var hud: HUD = ctx["hud"]

	_check(hud._autofire_hint != null, "HUD 存在自动开火提示标签")
	if hud._autofire_hint == null:
		await _free_node(ctx["main"])
		return
	_check(hud._autofire_hint.text == "自动开火，守住防线", "提示文案为「自动开火，守住防线」")

	hud._autofire_hint_done = false
	hud._autofire_hint_alpha = 0.0
	hud._autofire_hint.visible = false
	hud._update_autofire_hint(0.016)
	_check(hud._autofire_hint.visible, "引导局内提示会显示")
	_check(hud._autofire_hint_alpha >= 0.99, "首次显示不透明度为 1")

	RunState.guided = false
	hud._update_autofire_hint(0.016)
	_check(not hud._autofire_hint.visible, "非引导局不显示该提示")
	_check(hud._autofire_hint_done, "非引导局标记为已处理，不再尝试显示")

	await _free_node(ctx["main"])


# ---------------------------------------------------------------- A3

func _test_a3_guided_cards() -> void:
	print("[A3] 首卡固定牌池与卡面")
	RunState.start_run()
	if not _can_instantiate("res://scripts/data/upgrade_pool.gd"):
		_check(false, "UpgradePool 无法编译：upgrade_pool.gd:40/42 在 Array[UpgradeData] 返回值上 return null")
		_check_guided_upgrade_resources()
		return
	var panel := UpgradePanel.new()
	add_child(panel)
	await get_tree().process_frame

	panel.guided_first_pick = true
	panel.open()
	_check(panel.is_open(), "引导首卡面板打开")
	_check(panel._title_text == "选择强化", "标题为「选择强化」")
	_check(panel._views.size() == 3, "固定三张卡")

	var ids: Array[String] = []
	var tags: Array[String] = []
	var titles: Array[String] = []
	for v in panel._views:
		ids.append(String(v.upgrade.id) if v.upgrade != null else "?")
		tags.append(v.tactic_tag)
		titles.append(v.title)
	_check(",".join(ids) == "pierce,multishot,fire_rate", "牌池依次为 pierce/multishot/fire_rate")
	_check(",".join(tags) == "群伤,覆盖,持续输出", "战术标签依次为 群伤/覆盖/持续输出")
	_check(",".join(titles) == "穿甲弹,分裂弹,急速扳机", "正式名称依次为 穿甲弹/分裂弹/急速扳机")

	if panel._views.size() == 3:
		var pierce: UpgradeData = panel._views[0].upgrade
		var multi: UpgradeData = panel._views[1].upgrade
		var rate: UpgradeData = panel._views[2].upgrade
		_check(pierce != null and pierce.pierce_add == 1, "穿甲弹资源 pierce_add == 1")
		_check(pierce != null and pierce.description.contains("1"), "穿甲弹描述含穿透数量 1")
		_check(multi != null and multi.projectile_count_add == 1, "分裂弹资源 projectile_count_add == 1")
		_check(multi != null and multi.description.contains("1"), "分裂弹描述含弹数 1")
		_check(rate != null and is_equal_approx(rate.fire_rate_mult_add, 0.18), "急速扳机资源 +18%")
		_check(rate != null and rate.description.contains("18"), "急速扳机描述含 18")

	panel.close()
	await _free_node(panel)


func _test_a3_single_apply() -> void:
	print("[A3] 单次输入只应用一张")
	RunState.start_run()
	if not _can_instantiate("res://scripts/data/upgrade_pool.gd"):
		_check(false, "UpgradePool 无法编译，无法验证单次输入只应用一张")
		return
	var panel := UpgradePanel.new()
	add_child(panel)
	await get_tree().process_frame

	panel.guided_first_pick = true
	panel.open()
	if panel._views.is_empty():
		_check(false, "引导首卡牌池为空，无法验证单次输入")
		await _free_node(panel)
		return
	var chosen: Array[String] = []
	var skill_count := 0
	panel.upgrade_chosen.connect(func(u: UpgradeData) -> void: chosen.append(String(u.id)))
	panel.skill_chosen.connect(func(_s: SkillData, _l: int) -> void: skill_count += 1)

	var card = panel._views[0]
	panel._on_card_pressed(card)
	panel._on_card_pressed(card)
	panel._on_card_pressed(card)

	_check(chosen.size() == 1, "连点三次只发一次 upgrade_chosen")
	_check(chosen.size() > 0 and chosen[0] == "pierce", "发出的是第一张穿甲弹")
	_check(skill_count == 0, "引导首卡不会发技能信号")
	_check(not panel.is_open(), "选卡后面板收起")
	_check(not get_tree().paused, "选卡后解除暂停")

	await _free_node(panel)


# ---------------------------------------------------------------- A5

func _test_a5_guided_shop() -> void:
	print("[A5] 首次军需商店")
	RunState.start_run()
	if not _can_instantiate("res://scripts/ui/shop_panel.gd"):
		_check(false, "ShopPanel 无法编译：shop_panel.gd:458-461 _section_label 里 l 未声明")
		return
	var shop := ShopPanel.new()
	add_child(shop)
	await get_tree().process_frame

	# 商品与定价
	RunState.start_run()
	RunState.gold = 10
	shop.open_guided(1, &"pierce")
	_check(shop._guided, "首店进入引导模式")
	_check(shop._offers.size() == 2, "首店并列两件商品")
	if shop._offers.size() == 2:
		_check(shop._offers[0].id == &"pierce_mag", "首选穿甲弹 → 第一件「贯穿弹匣」")
		_check(shop._offers[1].id == &"steady_trigger", "第一件补足 → 第二件「稳压扳机」")
		_check(shop._offers[0].price == GameConfig.GUIDED_SHOP_PRICE, "第一件标价 6 金")
		_check(shop._offers[1].price == GameConfig.GUIDED_SHOP_PRICE, "第二件标价 6 金")
		_check(GameConfig.GUIDED_SHOP_PRICE == 6, "GUIDED_SHOP_PRICE 常量为 6")
		_check(shop._offers[0].purpose_tag == "群伤", "贯穿弹匣用途标签「群伤」")
		_check(shop._offers[1].purpose_tag == "持续输出", "稳压扳机用途标签「持续输出」")
	shop.close()

	# 0 / 5 / 6 / 10 金
	var cases := [0, 5, 6, 10]
	for g in cases:
		RunState.start_run()
		RunState.gold = g
		shop.open_guided(1, &"pierce")
		var first: EquipItem = shop._offers[0]
		var btn := shop._make_guided_offer_button(first)
		_check(btn.disabled == (g < 6), "%d 金时第一件可购买状态正确" % g)
		var hint := _find_hint(btn)
		if g < 6:
			_check(hint.contains("还差") and hint.contains(str(6 - g)),
				"%d 金保留标价并显示差额「还差 %d 金」" % [g, 6 - g])
		else:
			_check(hint == "可购买", "%d 金显示「可购买」" % g)

		shop._on_guided_buy(first)
		if g >= 6:
			_check(RunState.gold == g - 6, "%d 金购买后扣 6 金" % g)
			_check(shop._guided_bought, "%d 金购买后标记已购一件" % g)
			_check(shop._guided_bought_item != null, "%d 金购买后记录已购商品" % g)
			var slot_ok := false
			for s in RunState.equip_slots:
				if s != null and s.id == &"pierce_mag":
					slot_ok = true
			_check(slot_ok, "%d 金购买后装备进入槽位" % g)
			RunState.recompute_equip_bonus()
			_check(RunState.equip_pierce >= 1, "%d 金购买后穿透加成生效" % g)

			var second: EquipItem = shop._offers[1]
			var gold_before := RunState.gold
			var second_btn := shop._make_guided_offer_button(second)
			_check(second_btn.disabled, "%d 金买过一件后另一件停止售卖" % g)
			shop._on_guided_buy(second)
			_check(RunState.gold == gold_before, "%d 金再买另一件不扣钱" % g)
			_check(shop._guided_bought_item.id == &"pierce_mag", "%d 金已购商品仍是第一件" % g)
		else:
			_check(RunState.gold == g, "%d 金余额不足不扣钱" % g)
			_check(not shop._guided_bought, "%d 金余额不足不标记已购" % g)
			var empty := true
			for s in RunState.equip_slots:
				if s != null:
					empty = false
			_check(empty, "%d 金余额不足不装备" % g)
		shop.close()

	# 不同首选映射
	RunState.start_run()
	RunState.gold = 10
	shop.open_guided(1, &"multishot")
	_check(shop._offers[0].id == &"split_mag" and shop._offers[1].id == &"steady_trigger",
		"首选分裂弹 → 分裂弹匣 + 稳压扳机")
	shop.close()

	shop.open_guided(1, &"fire_rate")
	_check(shop._offers[0].id == &"steady_trigger" and shop._offers[1].id == &"pierce_mag",
		"首选急速扳机 → 稳压扳机 + 贯穿弹匣")
	shop.close()

	shop.open_guided(1, &"unknown")
	_check(shop._offers[0].id == &"power_cell" and shop._offers[1].id == &"plate_vest",
		"无映射时回退到 输出 + 生存 两条选择")
	shop.close()

	# 跳过购买保留余额
	RunState.start_run()
	RunState.gold = 9
	shop.open_guided(1, &"pierce")
	shop._on_continue(false)
	_check(RunState.gold == 9, "跳过购买保留原余额")
	_check(not shop.is_open(), "继续后商店关闭")

	await _free_node(shop)


# ---------------------------------------------------------------- A6

func _test_a6_wave2_marks_guided() -> void:
	print("[A6] 第 2 波开始即标记引导完成")
	_cleanup(TEMP_SAVE_WAVE2)

	var s := SaveManager.new()
	s.save_path = TEMP_SAVE_WAVE2
	add_child(s)
	await get_tree().process_frame

	_check(s.is_first_run_guided(), "新档处于引导中")
	GameEvents.wave_started.emit(1)
	_check(not s.reached_wave2, "第 1 波开始不标记完成")
	_check(s.is_first_run_guided(), "第 1 波开始后仍在引导")

	GameEvents.wave_started.emit(2)
	_check(s.reached_wave2, "第 2 波开始标记 reached_wave2")
	_check(not s.is_first_run_guided(), "第 2 波开始后不再引导")

	var s2 := SaveManager.new()
	s2.save_path = TEMP_SAVE_WAVE2
	s2.load_data()
	_check(s2.reached_wave2, "重启后 reached_wave2 仍为 true")
	_check(not s2.is_first_run_guided(), "重启后直接进入角色选择")
	s2.free()

	await _free_node(s)
	_cleanup(TEMP_SAVE_WAVE2)
