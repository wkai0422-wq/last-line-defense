extends Node
## 局外成长测试：存档读写与容错、记忆点结算、永久升级购买与上限、加成应用。
## 运行：godot_console --headless --path F:\Godot res://tests/meta_test.tscn

const TEMP_SAVE := "user://meta_test_save.json"
const CORRUPT_SAVE := "user://meta_test_corrupt.json"

var _pass := 0
var _fail := 0


func _ready() -> void:
	_cleanup()
	_test_defaults_without_file()
	_test_roundtrip()
	_test_corrupt_file()
	_test_invalid_types()
	_test_clamp_on_load()
	_test_points_formula()
	_test_record_run()
	_test_buy_upgrade()
	_test_apply_to_run_state()
	_test_gold_mult()
	_test_persistence_of_upgrades()
	_test_autoload_wired()
	await _test_main_menu()
	await _test_settlement_page()
	_cleanup()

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


func _cleanup() -> void:
	for path in [TEMP_SAVE, CORRUPT_SAVE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## 不挂进场景树的实例：_ready 不执行，因此不会自动订阅结算信号。
func _new_save(path: String) -> SaveManager:
	var save := SaveManager.new()
	save.save_path = path
	return save


func _test_defaults_without_file() -> void:
	print("[文件缺失 → 默认值]")
	var save := _new_save(TEMP_SAVE)
	save.load_data()
	_check(save.total_kills == 0, "累计击杀默认 0")
	_check(save.best_wave == 0, "最高波次默认 0")
	_check(save.clears == 0, "通关次数默认 0")
	_check(is_zero_approx(save.total_play_time), "总时长默认 0")
	_check(save.points == 0, "记忆点默认 0")
	_check(save.upgrades.is_empty(), "升级等级默认空")
	_check(save.unlocked.is_empty(), "解锁内容默认空")
	save.free()


func _test_roundtrip() -> void:
	print("[写入 → 读取]")
	var a := _new_save(TEMP_SAVE)
	a.total_kills = 137
	a.best_wave = 7
	a.clears = 2
	a.total_play_time = 1234.5
	a.points = 21
	a.upgrades = {MetaUpgrade.POWER: 3, MetaUpgrade.VIGOR: 2}
	a.unlocked = ["elite", "boss"]
	a.save_data()
	_check(FileAccess.file_exists(TEMP_SAVE), "存档文件已生成")

	var b := _new_save(TEMP_SAVE)
	b.load_data()
	_check(b.total_kills == 137, "累计击杀回读 137")
	_check(b.best_wave == 7, "最高波次回读 7")
	_check(b.clears == 2, "通关次数回读 2")
	_check(is_equal_approx(b.total_play_time, 1234.5), "总时长回读 1234.5")
	_check(b.points == 21, "记忆点回读 21")
	_check(b.upgrade_level(MetaUpgrade.POWER) == 3, "火力强化等级回读 3")
	_check(b.upgrade_level(MetaUpgrade.VIGOR) == 2, "强健体魄等级回读 2")
	_check(b.is_unlocked(&"elite") and b.is_unlocked(&"boss"), "已解锁内容回读")
	_check(not b.is_unlocked(&"victory"), "未解锁内容不误报")
	a.free()
	b.free()


func _test_corrupt_file() -> void:
	print("[损坏存档 → 默认值，不崩]")
	var file := FileAccess.open(CORRUPT_SAVE, FileAccess.WRITE)
	file.store_string("{{{ this is not json ,,, ")
	file.close()
	var save := _new_save(CORRUPT_SAVE)
	save.load_data()
	_check(save.points == 0 and save.total_kills == 0, "损坏 JSON 回落默认值")
	_check(save.upgrades.is_empty(), "损坏 JSON 不产生升级等级")

	# 合法 JSON 但不是字典（数组）
	var file2 := FileAccess.open(CORRUPT_SAVE, FileAccess.WRITE)
	file2.store_string("[1, 2, 3]")
	file2.close()
	var save2 := _new_save(CORRUPT_SAVE)
	save2.load_data()
	_check(save2.points == 0, "数组型 JSON 也回落默认值")
	save.free()
	save2.free()


func _test_invalid_types() -> void:
	print("[字段类型异常 → 逐字段容错]")
	var file := FileAccess.open(CORRUPT_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"total_kills": "88",
		"best_wave": "not a number",
		"clears": null,
		"points": 12.9,
		"upgrades": "broken",
		"unlocked": "broken",
	}))
	file.close()
	var save := _new_save(CORRUPT_SAVE)
	save.load_data()
	_check(save.total_kills == 88, "数字字符串可解析为 88")
	_check(save.best_wave == 0, "非法字符串回落 0")
	_check(save.clears == 0, "null 回落 0")
	_check(save.points == 12, "浮点记忆点取整为 12")
	_check(save.upgrades.is_empty(), "upgrades 非字典时忽略")
	_check(save.unlocked.is_empty(), "unlocked 非数组时忽略")
	save.free()


func _test_clamp_on_load() -> void:
	print("[等级越界 → 钳到上限]")
	var file := FileAccess.open(CORRUPT_SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"points": -50,
		"upgrades": {"power": 99, "vigor": -3, "unknown_id": 4},
	}))
	file.close()
	var save := _new_save(CORRUPT_SAVE)
	save.load_data()
	_check(save.points == 0, "负数记忆点钳到 0")
	_check(save.upgrade_level(MetaUpgrade.POWER) == MetaUpgrade.max_level(MetaUpgrade.POWER),
		"火力强化 99 级钳到上限 %d" % MetaUpgrade.max_level(MetaUpgrade.POWER))
	_check(save.upgrade_level(MetaUpgrade.VIGOR) == 0, "负数等级归零")
	_check(not save.upgrades.has(&"unknown_id"), "未知升级 id 被丢弃")
	save.free()


func _test_points_formula() -> void:
	print("[记忆点结算公式]")
	_check(SaveManager.points_for_run(0, 1, false) == 0, "开局即败：0 点")
	_check(SaveManager.points_for_run(19, 1, false) == 0, "19 杀不足 1 点")
	_check(SaveManager.points_for_run(20, 1, false) == 1, "20 杀 = 1 点")
	_check(SaveManager.points_for_run(40, 6, false) == 7, "推进 5 波 + 40 杀 = 7 点")
	_check(SaveManager.points_for_run(40, 6, true) == 12, "同条件通关再 +5 = 12 点")
	_check(SaveManager.points_for_run(100, 10, true) == 19, "10 波 + 100 杀 + 通关 = 19 点")
	_check(SaveManager.points_for_run(-5, 0, false) == 0, "负数输入不产生负点")


func _test_record_run() -> void:
	print("[record_run 累计]")
	var save := _new_save(TEMP_SAVE)
	var earned := save.record_run(40, 6, false, 120.0)
	_check(earned == 7, "本局获得 7 点（实得 %d）" % earned)
	_check(save.points == 7, "记忆点余额 7")
	_check(save.total_kills == 40, "累计击杀 40")
	_check(save.best_wave == 6, "最高波次 6")
	_check(save.clears == 0, "未通关，通关次数 0")
	_check(is_equal_approx(save.total_play_time, 120.0), "总时长累计 120")

	save.record_run(30, 3, false, 60.0)
	_check(save.best_wave == 6, "低波次不覆盖最高波次")
	_check(save.total_kills == 70, "击杀继续累加 70")
	_check(is_equal_approx(save.total_play_time, 180.0), "时长继续累加 180")

	save.record_run(200, 10, true, 400.0)
	_check(save.clears == 1, "通关次数 1")
	_check(save.best_wave == 10, "最高波次 10")
	_check(save.is_unlocked(&"elite") and save.is_unlocked(&"boss") and save.is_unlocked(&"victory"),
		"通关解锁精英/Boss/胜利标记")

	# 记录后应已落盘
	var reloaded := _new_save(TEMP_SAVE)
	reloaded.load_data()
	_check(reloaded.points == save.points, "record_run 后自动落盘（余额 %d）" % reloaded.points)
	_check(reloaded.clears == 1, "落盘保留通关次数")
	save.free()
	reloaded.free()


func _test_buy_upgrade() -> void:
	print("[购买扣点与上限]")
	var save := _new_save(TEMP_SAVE)
	save.reset_progress()
	save.add_points(3)
	_check(save.points == 3, "先有 3 点")

	_check(save.buy_upgrade(MetaUpgrade.POWER), "3 点买 1 级火力强化")
	_check(save.upgrade_level(MetaUpgrade.POWER) == 1, "火力强化 Lv.1")
	_check(save.points == 0, "扣点后余额 0")

	_check(not save.buy_upgrade(MetaUpgrade.POWER), "点数不足时购买失败")
	_check(save.upgrade_level(MetaUpgrade.POWER) == 1, "失败不提升等级")
	_check(save.points == 0, "失败不扣点")

	save.add_points(100)
	var max_level: int = MetaUpgrade.max_level(MetaUpgrade.POWER)
	while save.upgrade_level(MetaUpgrade.POWER) < max_level:
		save.buy_upgrade(MetaUpgrade.POWER)
	_check(save.upgrade_level(MetaUpgrade.POWER) == max_level, "可升到上限 Lv.%d" % max_level)
	var points_at_max: int = save.points
	_check(not save.buy_upgrade(MetaUpgrade.POWER), "满级后购买失败")
	_check(save.points == points_at_max, "满级失败不扣点")

	_check(not save.buy_upgrade(&"not_a_real_upgrade"), "未知升级 id 购买失败")

	# 每项升级单价与上限符合定义表
	var expected := {
		MetaUpgrade.POWER: [3, 5], MetaUpgrade.RAPID: [3, 5], MetaUpgrade.VIGOR: [2, 5],
		MetaUpgrade.FORTUNE: [4, 4], MetaUpgrade.INSIGHT: [3, 4], MetaUpgrade.ARSENAL: [6, 1],
	}
	var ok := true
	for id in expected:
		var def := MetaUpgrade.find_def(id)
		if int(def["cost"]) != expected[id][0] or int(def["max_level"]) != expected[id][1]:
			ok = false
	_check(ok, "6 项升级的单价与上限与需求一致")
	_check(MetaUpgrade.all().size() == 6, "共定义 6 项永久升级")
	save.free()


func _test_apply_to_run_state() -> void:
	print("[永久升级应用到 RunState]")
	var save := _new_save(TEMP_SAVE)
	save.reset_progress()
	save.add_points(200)
	save.buy_upgrade(MetaUpgrade.POWER)
	save.buy_upgrade(MetaUpgrade.POWER)
	save.buy_upgrade(MetaUpgrade.RAPID)
	save.buy_upgrade(MetaUpgrade.VIGOR)
	save.buy_upgrade(MetaUpgrade.VIGOR)
	save.buy_upgrade(MetaUpgrade.FORTUNE)
	save.buy_upgrade(MetaUpgrade.FORTUNE)
	save.buy_upgrade(MetaUpgrade.INSIGHT)
	save.buy_upgrade(MetaUpgrade.ARSENAL)

	RunState.start_run()
	RunState.apply_meta_bonuses(save)

	_check(is_equal_approx(RunState.damage_mult, 1.16), "伤害倍率 1.00 + 2×8%% = 1.16（实得 %.2f）" % RunState.damage_mult)
	_check(is_equal_approx(RunState.fire_rate_mult, 1.06), "射速倍率 1.00 + 6% = 1.06")
	_check(is_equal_approx(RunState.max_health_bonus, 30.0), "生命加成 2×15 = 30")
	_check(is_equal_approx(RunState.xp_mult, 1.10), "经验倍率 1.00 + 10% = 1.10")
	_check(is_equal_approx(RunState.gold_mult, 1.30), "金币倍率 1.00 + 2×15% = 1.30")
	_check(RunState.equip_slots[0] != null, "军械库开局赠送 1 件装备")
	_check(RunState.total_damage_mult() >= RunState.damage_mult - 0.0001,
		"装备加成已并入总倍率（%.3f）" % RunState.total_damage_mult())

	# 无存档时应回到纯净基线
	RunState.start_run()
	RunState.apply_meta_bonuses(null)
	_check(is_equal_approx(RunState.damage_mult, 1.0) and is_equal_approx(RunState.gold_mult, 1.0),
		"无存档时不加任何加成")
	_check(RunState.equip_slots.all(func(item): return item == null), "无存档时不送装备")
	save.free()


func _test_gold_mult() -> void:
	print("[金币倍率]")
	RunState.start_run()
	RunState.gold_mult = 1.0
	_check(RunState.gold_gain(10) == 10, "无加成 10 金 → 10")
	RunState.gold_mult = 1.30
	_check(RunState.gold_gain(10) == 13, "1.30 倍 10 金 → 13")
	_check(RunState.gold_gain(2) == 3, "1.30 倍 2 金 → 3（四舍五入）")
	_check(RunState.gold_gain(-5) == 0, "负数金币不产生负收益")

	# 局内金币加成（升级卡 / 装备）与局外倍率只合并一次
	RunState.gold_mult = 1.30
	RunState.gold_bonus = 0.20
	_check(RunState.gold_gain(100) == 156, "局外 1.30 × 局内 1.20 = 1.56 → 156（实得 %d）" % RunState.gold_gain(100))
	var gold_item := EquipItem.new()
	gold_item.bonus_gold_mult = 0.10
	RunState.equip_slots[0] = gold_item
	RunState.recompute_equip_bonus()
	_check(RunState.gold_gain(100) == 172, "再乘装备金币词条 1.10 → 172（实得 %d）" % RunState.gold_gain(100))
	RunState.equip_slots = [null, null, null, null]
	RunState.recompute_equip_bonus()

	RunState.start_run()
	_check(is_equal_approx(RunState.gold_mult, 1.0), "start_run 重置金币倍率")
	_check(RunState.gold_gain(100) == 100, "start_run 后金币恢复 1:1")


func _test_persistence_of_upgrades() -> void:
	print("[升级等级持久化]")
	var a := _new_save(TEMP_SAVE)
	a.reset_progress()
	a.add_points(50)
	a.buy_upgrade(MetaUpgrade.INSIGHT)
	a.buy_upgrade(MetaUpgrade.ARSENAL)
	var level: int = a.upgrade_level(MetaUpgrade.INSIGHT)

	var b := _new_save(TEMP_SAVE)
	b.load_data()
	_check(b.upgrade_level(MetaUpgrade.INSIGHT) == level, "购买后重新读取保留等级 %d" % level)
	_check(b.upgrade_level(MetaUpgrade.ARSENAL) == 1, "军械库解锁状态保留")
	a.free()
	b.free()


func _test_autoload_wired() -> void:
	print("[autoload 接线]")
	var save := get_node_or_null("/root/Save")
	_check(save != null, "Save 已注册为 autoload")
	if save != null:
		_check(save.save_path == SaveManager.DEFAULT_SAVE_PATH, "默认存档路径为 %s" % SaveManager.DEFAULT_SAVE_PATH)
		_check(save.has_method(&"add_persistent_kills") and save.has_method(&"record_run")
			and save.has_method(&"spend_points") and save.has_method(&"add_points")
			and save.has_method(&"load_data") and save.has_method(&"save_data"),
			"存档增量接口齐全")
	var menu := load("res://scenes/game/main_menu.tscn")
	_check(menu != null, "主菜单场景可加载")


func _test_settlement_page() -> void:
	print("[结算页 → 主菜单]")
	var gameover := GameOver.new()
	add_child(gameover)
	await get_tree().process_frame
	_check(gameover.has_signal(&"menu_requested"), "结算页提供返回主菜单信号")

	var fired := [false]
	var cb := func() -> void: fired[0] = true
	gameover.menu_requested.connect(cb)
	gameover.show_result(45, 120.0, 6, false, 6)
	await get_tree().process_frame
	_check(gameover._points_label.text.contains("记忆点"), "结算页显示本局记忆点：%s" % gameover._points_label.text)
	_check("第 6 波" in gameover._stats_label.text, "结算页显示推进波次")

	var menu_button: Button = null
	for node in gameover.find_children("*", "Button", true, false):
		if node.text == "返回主菜单":
			menu_button = node
	_check(menu_button != null, "结算页存在「返回主菜单」按钮")
	if menu_button != null:
		menu_button.pressed.emit()
		_check(fired[0], "点击后发出 menu_requested")
	gameover.menu_requested.disconnect(cb)
	gameover.queue_free()
	await get_tree().process_frame


func _test_main_menu() -> void:
	print("[主菜单]")
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/game/main_menu.tscn",
		"project.godot 主场景指向 main_menu.tscn")
	_check(MainMenu.GAME_SCENE == "res://scenes/game/main.tscn", "「开始游戏」加载 main.tscn")

	var menu: MainMenu = load("res://scenes/game/main_menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame

	var texts: Array[String] = []
	for node in menu.find_children("*", "Button", true, false):
		texts.append(node.text)
	_check(texts.has("开始游戏"), "存在「开始游戏」按钮")
	_check(texts.has("永久升级"), "存在「永久升级」按钮")
	_check(texts.has("退出"), "存在「退出」按钮")

	var titles: Array[String] = []
	for node in menu.find_children("*", "Label", true, false):
		titles.append(node.text)
	_check("最后防线" in titles, "显示标题「最后防线」")
	_check(titles.any(func(t: String) -> bool: return t.contains("守住十波")), "显示副标题")

	_check(menu._stats_label.text.contains("最高波次"), "显示最高波次")
	_check(menu._stats_label.text.contains("通关"), "显示通关次数")
	_check(menu._stats_label.text.contains("记忆点"), "显示记忆点余额")
	_check(menu._stats_label.text.contains("累计击杀"), "显示累计击杀")

	menu._on_meta_pressed()
	await get_tree().process_frame
	_check(menu._meta_panel.is_open(), "点击「永久升级」打开面板")
	menu._meta_panel.close()
	await get_tree().process_frame
	_check(not menu._meta_panel.is_open(), "面板可关闭")

	menu.queue_free()
	await get_tree().process_frame
