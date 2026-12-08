extends Node
## 结算 / 重开链路测试（首局体验改造 B1–B3 验收）。
## 运行：godot_console --headless --path F:\Godot res://tests/settlement_test.tscn

const TEMP_SAVE := "user://settlement_test_save.json"

var _pass := 0
var _fail := 0
var _over: GameOver
var _select: CharacterSelect


func _ready() -> void:
	_cleanup()
	await _test_title_and_subtitle()
	await _test_points_formula()
	await _test_points_single_render()
	await _test_new_record_strict()
	await _test_save_failure_hint()
	await _test_armor_attribution()
	await _test_hint_three_states()
	await _test_restart_lock()
	await _test_change_character_and_cancel()
	await _test_detail_toggle()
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
	if FileAccess.file_exists(TEMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_SAVE))


func _new_save(path: String) -> SaveManager:
	var save := SaveManager.new()
	save.save_path = path
	return save


func _make_over() -> GameOver:
	var over := GameOver.new()
	add_child(over)
	await get_tree().process_frame
	return over


# ---------------------------------------------------------------- B1 标题 / 副行

func _test_title_and_subtitle() -> void:
	print("[B1 标题与副行]")
	var over: GameOver = await _make_over()
	over.show_result(40, 300.0, 8, true, 10)
	await get_tree().process_frame
	_check(over._title.text == "防线守住了", "通关标题为「防线守住了」（实际 %s）" % over._title.text)
	_check("击败第 10 波首领" in over._subtitle.text, "通关副行含「击败第 10 波首领」（实际 %s）" % over._subtitle.text)

	over.show_result(12, 75.0, 4, false, 3)
	await get_tree().process_frame
	_check(over._title.text == "防线失守", "失守标题为「防线失守」（实际 %s）" % over._title.text)
	_check("到达第 3 波" in over._subtitle.text, "失守副行含「到达第 3 波」（实际 %s）" % over._subtitle.text)
	over.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B1 记忆点公式

func _test_points_formula() -> void:
	print("[B1 记忆点公式]")
	_check(SaveManager.points_for_run(22, 2, false) == 2, "22 杀 / 第 2 波 / 未通关 = 2")
	_check(SaveManager.points_for_run(0, 1, false) == 0, "0 杀 / 第 1 波 / 未通关 = 0")
	_check(SaveManager.points_for_run(100, 10, true) == 19, "100 杀 / 第 10 波 / 通关 = 19")
	var save := _new_save(TEMP_SAVE)
	save.load_data()
	var earned := save.record_run(22, 2, false, 45.0)
	_check(earned == 2, "record_run 返回本局点数 2（实际 %d）" % earned)
	_check(int(save.last_settlement.get("earned", -1)) == 2, "last_settlement.earned 记录 2")
	_check(save.points == 2, "点数累加到存档（实际 %d）" % save.points)
	save.free()


func _test_points_single_render() -> void:
	print("[B1 结算只渲染最后一局]")
	var over: GameOver = await _make_over()
	over.show_result(10, 30.0, 2, false, 2)
	await get_tree().process_frame
	var first_points := over._points_label.text
	over.show_result(60, 200.0, 9, false, 7)
	await get_tree().process_frame
	_check(over._points_label.text != first_points, "第二次结算覆盖点数行（%s → %s）" % [first_points, over._points_label.text])
	_check(over._points_label.text.count("本局获得记忆点") == 1, "点数行不叠加（只出现一次「本局获得记忆点」）")
	_check(over._record_label.text.count("最高波次") == 1, "纪录行不叠加（只出现一次「最高波次」）")
	over.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B1 新纪录严格大于

func _test_new_record_strict() -> void:
	print("[B1 新纪录严格大于]")
	var save := _new_save(TEMP_SAVE)
	save.load_data()
	save.best_wave = 5
	save.record_run(10, 5, false, 60.0)
	_check(not bool(save.last_settlement.get("new_record", true)), "波次与旧纪录相等 → new_record 为 false")
	_check(int(save.last_settlement.get("previous_best", -1)) == 5, "previous_best 记录旧纪录 5")
	_check(save.best_wave == 5, "相等时不推高 best_wave（实际 %d）" % save.best_wave)

	save.record_run(10, 6, false, 60.0)
	_check(bool(save.last_settlement.get("new_record", false)), "波次大于旧纪录 → new_record 为 true")
	_check(int(save.last_settlement.get("previous_best", -1)) == 5, "previous_best 仍为 5")
	_check(save.best_wave == 6, "best_wave 推高到 6（实际 %d）" % save.best_wave)
	save.free()

	var over: GameOver = await _make_over()
	_check(not over._record_text(5, 5, false, true).contains("新纪录"), "相等波次的纪录行不含「新纪录」")
	_check(over._record_text(5, 6, true, true).contains("新纪录"), "超过波次的纪录行含「新纪录」")
	over.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B1 存档失败提示

func _test_save_failure_hint() -> void:
	print("[B1 存档失败提示]")
	var over: GameOver = await _make_over()
	var text := over._record_text(3, 4, true, false)
	_check(text.contains("进度尚未保存"), "写入失败时提示「进度尚未保存」（实际 %s）" % text)
	_check(not over._record_text(3, 4, true, true).contains("进度尚未保存"), "写入成功时不提示")
	over.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B2 装甲归因

func _test_armor_attribution() -> void:
	print("[B2 装甲归因]")
	RunState.start_run()
	_check(is_equal_approx(RunState.armor_damage_share(), -1.0), "无受击记录时占比为 -1")

	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 20.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 20.0, true)
	_check(is_equal_approx(RunState.armor_damage_share(), -1.0), "仅 2 次样本（< ARMOR_HINT_MIN_HITS）时占比为 -1")

	RunState.record_damage(5, EnemyKindDef.Archetype.GRUNT, GameEvents.HitSource.ENEMY_SHOT, 10.0, true)
	var summary := RunState.damage_summary()
	_check(int(summary["hits"]) == 3, "受击次数统计为 3（实际 %d）" % int(summary["hits"]))
	_check(is_equal_approx(float(summary["total"]), 50.0), "总扣血 50（实际 %.1f）" % float(summary["total"]))
	_check(RunState.armor_damage_share() > 0.5, "装甲占比 0.8 > 0.5（实际 %.2f）" % RunState.armor_damage_share())

	# 来源不可追溯 → 退回「守过该波」目标
	RunState.start_run()
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 30.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 30.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.UNKNOWN, 30.0, false)
	_check(is_equal_approx(RunState.armor_damage_share(), -1.0), "含不可追溯来源时占比为 -1")

	# 装甲不过半
	RunState.start_run()
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 10.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.GRUNT, GameEvents.HitSource.ENEMY_CONTACT, 45.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.GRUNT, GameEvents.HitSource.ENEMY_SHOT, 45.0, true)
	_check(RunState.armor_damage_share() < GameConfig.ARMOR_HINT_MIN_SHARE,
		"装甲占比 0.1 < 阈值（实际 %.2f）" % RunState.armor_damage_share())

	# 回血 / 0 伤害不冲减已记录伤害
	var before := float(RunState.damage_summary()["total"])
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, -30.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 0.0, true)
	var after := float(RunState.damage_summary()["total"])
	_check(is_equal_approx(before, after), "负数 / 0 伤害不入账（%.1f → %.1f）" % [before, after])

	# 只统计最后一波
	RunState.start_run()
	RunState.record_damage(3, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 100.0, true)
	RunState.record_damage(7, EnemyKindDef.Archetype.GRUNT, GameEvents.HitSource.ENEMY_CONTACT, 10.0, true)
	var last := RunState.damage_summary()
	_check(int(last["wave"]) == 7, "damage_summary 只取最大波次 7（实际 %d）" % int(last["wave"]))
	_check(is_equal_approx(float(last["total"]), 10.0), "最大波次总扣血 10（实际 %.1f）" % float(last["total"]))


# ---------------------------------------------------------------- B2 三态提示

func _test_hint_three_states() -> void:
	print("[B2 三态提示]")
	var over: GameOver = await _make_over()

	# (a) 通关
	RunState.start_run()
	RunState.character_name = "守卫"
	RunState.record_upgrade(&"multishot")
	over.show_result(120, 420.0, 12, true, GameConfig.TOTAL_WAVES)
	await get_tree().process_frame
	var won_text := over._hint_label.text
	_check(won_text.contains("下局目标"), "通关提示含「下局目标」（实际 %s）" % won_text.replace("\n", " / "))
	_check(won_text.contains("换一个角色"), "通关提示含「换一个角色」")
	_check(won_text.count("下局目标") == 1, "通关提示只有一个「下局目标」")

	# (b) 可归因失守：装甲敌人占主导
	RunState.start_run()
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 60.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.BRUTE, GameEvents.HitSource.ENEMY_CONTACT, 60.0, true)
	RunState.record_damage(5, EnemyKindDef.Archetype.GRUNT, GameEvents.HitSource.ENEMY_SHOT, 10.0, true)
	over.show_result(40, 180.0, 6, false, 5)
	await get_tree().process_frame
	var armor_text := over._hint_label.text
	_check(armor_text.contains("装甲敌人"), "装甲主导时提示含「装甲敌人」（实际 %s）" % armor_text.replace("\n", " / "))
	_check(armor_text.contains("破甲"), "装甲主导时提示含「破甲」")
	_check(armor_text.count("下局目标") == 1, "装甲提示只有一个「下局目标」")

	# (c) 数据不足
	RunState.start_run()
	over.show_result(3, 20.0, 1, false, 1)
	await get_tree().process_frame
	var plain_text := over._hint_label.text
	_check(plain_text.contains("下局目标"), "数据不足时仍给「下局目标」（实际 %s）" % plain_text.replace("\n", " / "))
	_check(not plain_text.contains("装甲敌人"), "数据不足时不提「装甲敌人」")
	_check(plain_text.count("下局目标") == 1, "数据不足提示只有一个「下局目标」")

	over.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B3 重开锁

func _test_restart_lock() -> void:
	print("[B3 重开锁]")
	var over: GameOver = await _make_over()
	over.show_result(20, 90.0, 3, false, 3)
	await get_tree().process_frame

	var count := [0]
	var cb := func() -> void: count[0] += 1
	over.restart_requested.connect(cb)
	over._on_restart_pressed()
	_check(count[0] == 1, "第一次点击发出 restart_requested（实际 %d）" % count[0])
	over._on_restart_pressed()
	_check(count[0] == 1, "已隐藏后第二次点击不再发出（实际 %d）" % count[0])
	_check(not over.visible, "重开后结算页已隐藏")
	over.restart_requested.disconnect(cb)
	over.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B3 换角色 / 取消

func _test_change_character_and_cancel() -> void:
	print("[B3 换角色与取消]")
	var over: GameOver = await _make_over()
	over.show_result(20, 90.0, 3, false, 3)
	await get_tree().process_frame
	_check(over.has_signal(&"change_character_requested"), "结算页提供 change_character_requested 信号")

	var swap: Button = null
	for node in over.find_children("*", "Button", true, false):
		if node.text == "换角色":
			swap = node
	_check(swap != null, "结算页存在「换角色」按钮")
	var fired := [0]
	var cb := func() -> void: fired[0] += 1
	over.change_character_requested.connect(cb)
	if swap != null:
		swap.pressed.emit()
	_check(fired[0] == 1, "点击「换角色」发出信号（实际 %d）" % fired[0])
	over.change_character_requested.disconnect(cb)
	over.queue_free()
	await get_tree().process_frame

	# 结算页进入的角色选择带取消出口
	_select = CharacterSelect.new()
	add_child(_select)
	await get_tree().process_frame
	_select.allow_cancel = true
	_select.open()
	await get_tree().process_frame
	_check(_select.visible, "allow_cancel=true 时角色选择已打开")

	var cancel: Button = null
	for node in _select.find_children("*", "Button", true, false):
		if node.text == "取消":
			cancel = node
	_check(cancel != null, "allow_cancel=true 时存在「取消」按钮")
	var cancelled := [0]
	var cancel_cb := func() -> void: cancelled[0] += 1
	_select.cancelled.connect(cancel_cb)
	if cancel != null:
		cancel.pressed.emit()
	await get_tree().process_frame
	_check(cancelled[0] == 1, "取消发出 cancelled（实际 %d）" % cancelled[0])
	_check(not _select.visible, "取消后角色选择关闭")
	_check(not get_tree().paused, "取消后解除暂停")
	_select.cancelled.disconnect(cancel_cb)
	_select.queue_free()
	await get_tree().process_frame

	# 主菜单进入的角色选择没有取消出口
	_select = CharacterSelect.new()
	add_child(_select)
	await get_tree().process_frame
	_select.allow_cancel = false
	_select.open()
	await get_tree().process_frame
	var has_cancel := false
	for node in _select.find_children("*", "Button", true, false):
		if node.text == "取消":
			has_cancel = true
	_check(not has_cancel, "allow_cancel=false 时不出现「取消」按钮")
	_select.close()
	await get_tree().process_frame
	_select.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------- B1 本局详情折叠

func _test_detail_toggle() -> void:
	print("[B1 本局详情折叠]")
	var over: GameOver = await _make_over()
	over.show_result(40, 180.0, 6, false, 5)
	await get_tree().process_frame
	_check(not over._detail_box.visible, "详情默认折叠")
	_check(over._detail_button.text.contains("▸"), "折叠时按钮为「本局详情 ▸」（实际 %s）" % over._detail_button.text)

	over._on_detail_pressed()
	await get_tree().process_frame
	_check(over._detail_box.visible, "点击后详情展开")
	_check(over._detail_button.text.contains("▾"), "展开时按钮为「本局详情 ▾」（实际 %s）" % over._detail_button.text)

	over._on_detail_pressed()
	await get_tree().process_frame
	_check(not over._detail_box.visible, "再点一次收回")
	_check(over._detail_button.text.contains("▸"), "收回后按钮恢复 ▸")
	over.queue_free()
	await get_tree().process_frame
