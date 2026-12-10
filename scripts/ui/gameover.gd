class_name GameOver
extends CanvasLayer
## 结算界面：先给结论（守住 / 失守 + 到达波次），再给一条可执行的下一局目标，
## 明细收进「本局详情」，主按钮一键重开、独立入口换角色。
## 所有文案都从同一份单局快照读取，避免标题与明细来自不同时刻的状态。

signal restart_requested
signal change_character_requested
signal menu_requested

## 单局快照：show_result 时一次性取好，后续回填只改余额与纪录行。
var _snapshot: Dictionary = {}
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _stats_label: Label
var _record_label: Label
var _points_label: Label
var _hint_label: Label
var _detail_button: Button
var _detail_box: VBoxContainer
var _detail_open: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	var save := get_node_or_null("/root/Save")
	if save != null:
		save.run_recorded.connect(_on_run_recorded)
		if save.has_signal("run_settled"):
			save.run_settled.connect(_on_run_settled)
	hide()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.03, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(580, 0)
	_panel.add_theme_stylebox_override("panel", _box_style())
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	_panel.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(box)

	var crest := ArtAssets.ui_crest()
	if crest != null:
		var crest_rect := TextureRect.new()
		crest_rect.texture = crest
		crest_rect.custom_minimum_size = Vector2(64, 64)
		crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(crest_rect)

	_title = Label.new()
	_title.text = "防线失守"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 48)
	_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
	box.add_child(_title)

	_subtitle = Label.new()
	_subtitle.text = ""
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_font_size_override("font_size", 26)
	_subtitle.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	box.add_child(_subtitle)

	box.add_child(UiStyle.make_divider())

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.add_theme_font_size_override("font_size", 24)
	box.add_child(_stats_label)

	_record_label = Label.new()
	_record_label.text = ""
	_record_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_record_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_record_label.add_theme_font_size_override("font_size", 24)
	_record_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.42))
	box.add_child(_record_label)

	_points_label = Label.new()
	_points_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_points_label.add_theme_font_size_override("font_size", 25)
	_points_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	box.add_child(_points_label)

	_hint_label = Label.new()
	_hint_label.text = ""
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 22)
	_hint_label.add_theme_color_override("font_color", Color(0.62, 0.92, 0.68))
	box.add_child(_hint_label)

	_detail_button = Button.new()
	_detail_button.text = "本局详情 ▸"
	_detail_button.custom_minimum_size = Vector2(0, 54)
	_detail_button.add_theme_font_size_override("font_size", 22)
	UiStyle.apply_secondary_button(_detail_button)
	_detail_button.pressed.connect(_on_detail_pressed)
	box.add_child(_detail_button)

	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 6)
	_detail_box.visible = false
	box.add_child(_detail_box)

	var restart := Button.new()
	restart.text = "再来一局"
	restart.custom_minimum_size = Vector2(0, 86)
	restart.add_theme_font_size_override("font_size", 32)
	UiStyle.apply_primary_button(restart)
	restart.pressed.connect(_on_restart_pressed)
	box.add_child(restart)

	var secondary := HBoxContainer.new()
	secondary.add_theme_constant_override("separation", 12)
	box.add_child(secondary)

	var swap := Button.new()
	swap.text = "换角色"
	swap.custom_minimum_size = Vector2(0, 66)
	swap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swap.add_theme_font_size_override("font_size", 24)
	UiStyle.apply_secondary_button(swap)
	swap.pressed.connect(func() -> void: change_character_requested.emit())
	secondary.add_child(swap)

	var menu := Button.new()
	menu.text = "返回主菜单"
	menu.custom_minimum_size = Vector2(0, 66)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_theme_font_size_override("font_size", 24)
	UiStyle.apply_secondary_button(menu)
	menu.pressed.connect(func() -> void: menu_requested.emit())
	secondary.add_child(menu)


func show_result(kills: int, survival_time: float, level: int, won: bool = false, wave: int = 0) -> void:
	_snapshot = _take_snapshot(kills, survival_time, level, won, wave)
	var minutes := int(survival_time) / 60
	var seconds := int(survival_time) % 60
	if won:
		_title.text = "防线守住了"
		_title.add_theme_color_override("font_color", Color(0.45, 0.92, 0.55))
		_subtitle.text = "击败第 %d 波首领" % GameConfig.TOTAL_WAVES
	else:
		_title.text = "防线失守"
		_title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
		_subtitle.text = "到达第 %d 波" % maxi(1, wave)
	var lines: PackedStringArray = []
	lines.append("存活 %02d:%02d    击杀 %d    等级 %d" % [minutes, seconds, kills, level])
	if wave > 0:
		lines.append("推进至第 %d 波 / 共 %d 波    金币 %d" % [wave, GameConfig.TOTAL_WAVES, RunState.gold])
	lines.append("强化：%s" % _upgrade_text())
	_stats_label.text = "\n".join(lines)
	_points_label.text = "本局获得记忆点 %d" % _points_earned(kills, wave, won)
	_record_label.text = _record_text(_previous_best(), wave, false, true)
	_hint_label.text = _hint_text()
	_fill_detail()
	_detail_open = false
	_detail_box.visible = false
	_detail_button.text = "本局详情 ▸"
	show()


## 一键重开：先隐藏再发信号，双击的第二次落空。
func _on_restart_pressed() -> void:
	if not visible:
		return
	hide()
	restart_requested.emit()


func _on_detail_pressed() -> void:
	_detail_open = not _detail_open
	_detail_box.visible = _detail_open
	_detail_button.text = "本局详情 ▾" if _detail_open else "本局详情 ▸"


## 单局快照：结算需要的全部事实一次性取好，之后只做展示。
func _take_snapshot(kills: int, survival_time: float, level: int, won: bool, wave: int) -> Dictionary:
	var gear: PackedStringArray = []
	for s in RunState.equip_slots:
		if s != null:
			gear.append(String(s.display_name))
	var upgrades: Array[String] = []
	for id in RunState.taken_upgrades:
		upgrades.append("%s×%d" % [String(id), int(RunState.taken_upgrades[id])])
	return {
		"kills": kills,
		"time": survival_time,
		"level": level,
		"won": won,
		"wave": maxi(0, wave),
		"character": RunState.character_name,
		"gear": gear,
		"upgrades": upgrades,
		"damage": RunState.damage_summary(),
		"armor_share": RunState.armor_damage_share(),
	}


func _upgrade_text() -> String:
	var cards: PackedStringArray = []
	for id in RunState.taken_upgrades:
		cards.append("%s×%d" % [String(id), int(RunState.taken_upgrades[id])])
	return "、".join(cards) if cards.size() > 0 else "无"


## 「本局详情」：装备、强化与最后一波的受击来源，默认折叠。
func _fill_detail() -> void:
	for child in _detail_box.get_children():
		child.queue_free()
	var gear: PackedStringArray = _snapshot.get("gear", [])
	var upgrades: Array = _snapshot.get("upgrades", [])
	_detail_box.add_child(_detail_line("角色：%s" % _character_text()))
	_detail_box.add_child(_detail_line("装备：%s" % ("、".join(gear) if gear.size() > 0 else "无")))
	_detail_box.add_child(_detail_line("强化：%s" % ("、".join(upgrades) if upgrades.size() > 0 else "无")))
	var damage: Dictionary = _snapshot.get("damage", {})
	var hits := int(damage.get("hits", 0))
	var total := float(damage.get("total", 0.0))
	if hits > 0:
		_detail_box.add_child(_detail_line("最后一波受击 %d 次，共扣血 %d" % [hits, int(round(total))]))
		for archetype_id in damage.get("by_archetype", {}).keys():
			var amount := float(damage["by_archetype"][archetype_id])
			_detail_box.add_child(_detail_line("    %s %d" % [
				EnemyKindDef.def_of(int(archetype_id)).label, int(round(amount))
			]))


func _detail_line(text: String) -> Label:
	var line := Label.new()
	line.text = text
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 20)
	line.add_theme_color_override("font_color", Color(0.70, 0.75, 0.85))
	return line


func _character_text() -> String:
	var name := String(_snapshot.get("character", ""))
	return name if name != "" else "未记录"


## 最高纪录变化：只有严格大于旧纪录才算「新纪录」。
func _record_text(previous_best: int, wave: int, new_record: bool, saved: bool) -> String:
	var text := ""
	if new_record:
		text = "新纪录：最高波次 %d（原 %d）" % [wave, previous_best]
	else:
		text = "最高波次 %d（未破纪录）" % maxi(previous_best, wave)
	if not saved:
		text += "    进度尚未保存"
	return text


## 下一局目标：先给一条本局事实，再给一个可执行的尝试方向。
func _hint_text() -> String:
	var wave := int(_snapshot.get("wave", 0))
	var won := bool(_snapshot.get("won", false))
	if won:
		var upgrades: Array = _snapshot.get("upgrades", [])
		var main_card := String(upgrades[0]) if upgrades.size() > 0 else "本局打法"
		return "本局事实：用「%s」打穿了十波\n下局目标：换一个角色通关" % main_card
	var share := float(_snapshot.get("armor_share", -1.0))
	if share >= GameConfig.ARMOR_HINT_MIN_SHARE:
		return "本局事实：第 %d 波，装甲敌人造成 %d%% 的有效伤害\n下局目标：带破甲强化挑战第 %d 波" % [
			wave, int(round(share * 100.0)), wave
		]
	return "本局事实：守到第 %d 波\n下局目标：先稳住第 %d 波，再往第 %d 波推" % [
		maxi(1, wave), maxi(1, wave), maxi(2, wave + 1)
	]


func _points_earned(kills: int, wave: int, won: bool) -> int:
	return SaveManager.points_for_run(kills, wave, won)


func _points_balance() -> int:
	var save := get_node_or_null("/root/Save")
	return 0 if save == null else int(save.get("points"))


## 本次结算之前的最高波次：优先取存档里结算前快照，避免把本局算进旧纪录。
func _previous_best() -> int:
	var save := get_node_or_null("/root/Save")
	if save == null:
		return 0
	var settlement = save.get("last_settlement")
	if settlement is Dictionary and not (settlement as Dictionary).is_empty():
		return int((settlement as Dictionary).get("previous_best", save.get("best_wave")))
	return int(save.get("best_wave"))


## 存档结算完成后回填余额，避免显示结算前的旧值。
func _on_run_recorded(earned: int) -> void:
	if not visible:
		return
	_points_label.text = "本局获得记忆点 %d    当前余额 %d" % [earned, _points_balance()]


## 结算写入完成：补上最高纪录变化与写入失败提示。
func _on_run_settled(points_earned: int, previous_best: int, wave: int, _won: bool, new_record: bool, saved: bool) -> void:
	if not visible:
		return
	_points_label.text = "本局获得记忆点 %d    当前余额 %d" % [points_earned, _points_balance()]
	_record_label.text = _record_text(previous_best, wave, new_record, saved)


func _box_style() -> StyleBoxFlat:
	return UiStyle.panel_box(Color(0.055, 0.072, 0.122, 0.98), Color(0.32, 0.48, 0.72, 0.85), 20, 3, 20, 20)
