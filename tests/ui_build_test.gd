extends Node
## Build 系统 UI 测试：角色选择界面、羁绊面板、HUD 羁绊指示区。
## 数据层已落地，全部使用真实 CharacterPool / Bonds / Relics，不使用 mock。
## 运行：godot_console --headless --path F:\Godot res://tests/ui_build_test.tscn

var _pass := 0
var _fail := 0


func _ready() -> void:
	_test_character_select()
	await _test_bond_panel()
	await _test_hud_bond_area()
	_cleanup_autoloads()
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


func _labels_of(root: Node) -> Array[String]:
	var out: Array[String] = []
	for node in root.find_children("*", "Label", true, false):
		out.append(node.text)
	return out


func _reset_state() -> void:
	if get_node_or_null("/root/Relics") != null:
		get_node("/root/Relics").reset()
	if get_node_or_null("/root/Bonds") != null:
		get_node("/root/Bonds").recompute({})


func _cleanup_autoloads() -> void:
	_reset_state()
	if get_node_or_null("/root/RunState") != null:
		get_node("/root/RunState").end_run()


func _test_character_select() -> void:
	print("[角色选择界面]")
	var select := CharacterSelect.new()
	add_child(select)
	await get_tree().process_frame

	select.open()
	await get_tree().process_frame
	_check(select.is_open(), "open() 后 is_open() 为真")
	_check(get_tree().paused, "打开后游戏暂停")

	var cards: Array = []
	for node in select._cards_box.get_children():
		if node is Button:
			cards.append(node)
	_check(cards.size() == 3, "从 CharacterPool 加载并渲染 3 张角色卡（实得 %d）" % cards.size())

	var texts := _labels_of(select._cards_box)
	_check(texts.any(func(t: String) -> bool: return t.contains("断刃")), "显示角色名「断刃」")
	_check(texts.any(func(t: String) -> bool: return t.contains("天赋")), "显示天赋名称")
	_check(texts.any(func(t: String) -> bool: return t.contains("会心一击")), "显示天赋「会心一击」")

	var chosen_box := [&""]
	var cb := func(id: StringName) -> void: chosen_box[0] = id
	select.character_chosen.connect(cb)

	_check(select._start_button.disabled, "未选中时「开始战斗」禁用")
	cards[1].pressed.emit()
	await get_tree().process_frame
	_check(not select._start_button.disabled, "选中后「开始战斗」可用")

	select._start_button.pressed.emit()
	await get_tree().process_frame
	var chosen_id := String(chosen_box[0])
	_check(chosen_id == select._characters[1].id, "确认后发出 character_chosen(%s)" % chosen_id)
	_check(not select.is_open(), "确认后界面关闭")
	_check(not get_tree().paused, "关闭后恢复运行")

	select.close()
	select.queue_free()
	await get_tree().process_frame


func _test_bond_panel() -> void:
	print("[羁绊面板]")
	_reset_state()

	# 收集真实道具：2 件 fire → 激活烈焰 1 档，1 件 frost。
	var relics := get_node("/root/Relics")
	var fire_a := load("res://resources/relics/ember_heart.tres")
	var fire_b := load("res://resources/relics/flame_sigil.tres")
	var frost_a := load("res://resources/relics/frost_shard.tres")
	relics.collect(fire_a)
	relics.collect(fire_b)
	relics.collect(frost_a)
	await get_tree().process_frame

	var panel := BondPanel.new()
	add_child(panel)
	await get_tree().process_frame
	panel.open()
	await get_tree().process_frame
	_check(panel.is_open(), "open() 后 is_open() 为真")

	var texts := _labels_of(panel._root)
	_check(texts.any(func(t: String) -> bool: return t.contains("烈焰羁绊")), "显示羁绊「烈焰羁绊」")
	_check(texts.any(func(t: String) -> bool: return t.contains("霜寒羁绊")), "显示羁绊「霜寒羁绊」")
	_check(texts.any(func(t: String) -> bool: return t.contains("疾风羁绊")), "显示未激活羁绊「疾风羁绊」")
	_check(texts.any(func(t: String) -> bool: return t.contains("已收集道具")), "显示道具分区标题")
	_check(texts.any(func(t: String) -> bool: return t.contains("余烬之心")), "显示已收集道具「余烬之心」")
	_check(texts.any(func(t: String) -> bool: return t.contains("1/2")), "显示标签进度（1/2）")

	panel.close()
	await get_tree().process_frame
	_check(not panel.is_open(), "close() 后 is_open() 为假")

	panel.queue_free()
	_reset_state()
	await get_tree().process_frame


func _test_hud_bond_area() -> void:
	print("[HUD 羁绊指示区]")
	_reset_state()
	RunState.start_run()

	# 收集真实道具激活羁绊：2 fire + 2 frost。
	var relics := get_node("/root/Relics")
	relics.collect(load("res://resources/relics/ember_heart.tres"))
	relics.collect(load("res://resources/relics/flame_sigil.tres"))
	relics.collect(load("res://resources/relics/frost_shard.tres"))
	relics.collect(load("res://resources/relics/winter_crown.tres"))
	await get_tree().process_frame

	var hud := HUD.new()
	add_child(hud)
	# 懒初始化在 _physics_process 里，等几帧物理帧 + 渲染帧
	for i in 6:
		await get_tree().physics_frame
		await get_tree().process_frame

	_check(hud._bond_ui_ready, "HUD 羁绊 UI 已初始化")
	_check(hud._bond_box != null and hud._bond_box.visible, "有激活羁绊时显示指示区")
	var shown: Array[String] = []
	for node in hud._bond_box.get_children():
		if node is Label:
			shown.append(node.text)
	_check(shown.size() >= 2, "至少显示 2 条激活羁绊（实得 %d）" % shown.size())
	_check(shown.any(func(t: String) -> bool: return t.contains("烈焰羁绊")), "指示区显示「烈焰羁绊」")
	_check(shown.any(func(t: String) -> bool: return t.contains("霜寒羁绊")), "指示区显示「霜寒羁绊」")
	_check(hud._bond_button != null, "存在打开羁绊面板的按钮")

	hud.queue_free()
	_reset_state()
	await get_tree().process_frame
