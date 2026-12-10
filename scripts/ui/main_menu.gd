class_name MainMenu
extends Control
## 主菜单：标题、开始游戏 / 永久升级 / 退出，以及累计战绩。

const GAME_SCENE := "res://scenes/game/main.tscn"

var _meta_panel: MetaPanel
var _record_values: Array[Label] = []
var _preview: MenuArenaPreview
var _start_button: Button
var _status_label: Label
## 已经点过开始、正在切场景：锁住重复输入，单击/双击都只产生一个开局。
var _start_pending: bool = false
## 角色选择界面（惰性创建；若数据层未就绪则退回直接开战）。
var _character_select: CanvasLayer = null


func _ready() -> void:
	# 角色选择会暂停游戏树，主菜单需在暂停下仍能响应关闭回调。
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	RunState.end_run()
	_build_ui()
	_meta_panel = MetaPanel.new()
	_meta_panel.name = "MetaPanel"
	add_child(_meta_panel)
	_meta_panel.closed.connect(_refresh_stats)
	# 无人值守模式（AUTOPLAY=1）跳过菜单与角色选择，直接开一局。
	if OS.get_environment("AUTOPLAY") == "1":
		call_deferred("_autoplay_boot")


## 无人值守启动：用第一个角色直接进入战斗场景。
func _autoplay_boot() -> void:
	var characters := _load_characters()
	if not characters.is_empty():
		RunState.pending_character_id = characters[0].id
	get_tree().change_scene_to_file(GAME_SCENE)


## 读取角色列表；数据层缺失时返回空数组。
func _load_characters() -> Array:
	if not ClassDB.class_exists("CharacterPool"):
		return []
	var pool: Object = ClassDB.instantiate("CharacterPool")
	if pool == null:
		return []
	pool.call(&"load_from_dir", "res://resources/characters")
	return pool.call(&"all")


func _build_ui() -> void:
	var menu_tex := ArtAssets.menu_bg()
	if menu_tex != null:
		var bg := TextureRect.new()
		bg.name = "MenuKeyArt"
		bg.texture = menu_tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.z_index = -2
		add_child(bg)

		var scrim := ColorRect.new()
		scrim.color = Color(0.03, 0.04, 0.08, 0.44)
		scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
		scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scrim.z_index = -1
		add_child(scrim)
	else:
		var background := ArenaBackground.new()
		background.name = "ArenaBackground"
		background.z_index = -1
		add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)

	var crest := ArtAssets.ui_crest()
	if crest != null:
		var crest_rect := TextureRect.new()
		crest_rect.texture = crest
		crest_rect.custom_minimum_size = Vector2(72, 72)
		crest_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		crest_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(crest_rect)

	var eyebrow := Label.new()
	eyebrow.text = "守线行动  /  最后一道防线"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 19)
	eyebrow.add_theme_color_override("font_color", Color(0.98, 0.72, 0.36))
	column.add_child(eyebrow)

	var title := Label.new()
	title.text = "最后防线"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 78)
	title.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	title.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.12, 0.96))
	title.add_theme_constant_override("outline_size", 10)
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "每一波，都把防线推向极限"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(0.74, 0.82, 0.92))
	column.add_child(subtitle)

	_preview = MenuArenaPreview.new()
	_preview.name = "MenuArenaPreview"
	_preview.custom_minimum_size = Vector2(0, 250)
	column.add_child(_preview)

	var records := PanelContainer.new()
	records.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	records.add_theme_stylebox_override("panel", _panel_style())
	column.add_child(records)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	records.add_child(grid)

	var metric_colors := [
		Color(0.45, 0.84, 1.0),
		Color(0.45, 0.92, 0.62),
		Color(1.0, 0.84, 0.36),
		Color(0.94, 0.96, 1.0),
		Color(0.78, 0.84, 0.95),
	]
	var captions := ["最佳波次", "通关", "记忆点", "累计击杀", "作战分钟"]
	for i in captions.size():
		var metric := VBoxContainer.new()
		metric.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		metric.add_theme_constant_override("separation", 2)
		var value := Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_font_size_override("font_size", 28)
		if ArtAssets.hud_font() != null:
			value.add_theme_font_override("font", ArtAssets.hud_font())
		value.add_theme_color_override("font_color", metric_colors[i])
		metric.add_child(value)
		var label := Label.new()
		label.text = captions[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84))
		metric.add_child(label)
		grid.add_child(metric)
		_record_values.append(value)

	_start_button = _make_button("开始游戏", _on_start_pressed, true)
	column.add_child(_start_button)
	var secondary := HBoxContainer.new()
	secondary.add_theme_constant_override("separation", 12)
	column.add_child(secondary)
	secondary.add_child(_make_button("永久升级", _on_meta_pressed))
	secondary.add_child(_make_button("退出", _on_quit_pressed))

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 20)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.46))
	_status_label.text = ""
	column.add_child(_status_label)

	_refresh_stats()


func _make_button(text: String, handler: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 76 if primary else 62)
	button.add_theme_font_size_override("font_size", 30 if primary else 23)
	if primary:
		UiStyle.apply_primary_button(button)
	else:
		UiStyle.apply_secondary_button(button)
	button.pressed.connect(handler)
	return button


func _panel_style() -> StyleBoxFlat:
	return UiStyle.panel_box(Color(0.045, 0.065, 0.11, 0.88), Color(0.32, 0.52, 0.78, 0.62), 14, 2, 16, 14)


func _refresh_stats() -> void:
	var save := get_node_or_null("/root/Save")
	if save == null or _record_values.size() != 5:
		return
	var minutes := int(float(save.get("total_play_time"))) / 60
	var values := [
		str(int(save.get("best_wave"))),
		str(int(save.get("clears"))),
		str(int(save.get("points"))),
		str(int(save.get("total_kills"))),
		str(minutes),
	]
	for i in _record_values.size():
		_record_values[i].text = values[i]


func _on_start_pressed() -> void:
	if _start_pending:
		return
	# 首局：新存档且没有任何游玩记录，直接用铁壁开战，把角色选择留到玩家主动换角色时。
	if _is_first_run_guided():
		_start_first_run()
		return
	# 老玩家优先走角色选择；若角色选择脚本尚未落地，直接进入战斗。
	if _open_character_select():
		return
	_enter_battle()


## 读存档判断是否走首局引导；存档层缺失时按老玩家处理。
func _is_first_run_guided() -> bool:
	var save := get_node_or_null("/root/Save")
	if save == null or not save.has_method(&"is_first_run_guided"):
		return false
	return bool(save.call(&"is_first_run_guided"))


## 首局引导入口：显式指定铁壁，不依赖 Main 的角色回退顺序。
func _start_first_run() -> void:
	RunState.pending_character_id = GameConfig.FIRST_RUN_CHARACTER_ID
	_enter_battle()


## 锁定按钮并进入战斗；切换失败时回到首页并允许重试。
func _enter_battle() -> void:
	_lock_start_button()
	var err := get_tree().change_scene_to_file(GAME_SCENE)
	if err == OK:
		return
	_unlock_start_button("进入战斗失败，请重试")


func _lock_start_button() -> void:
	_start_pending = true
	if _start_button != null:
		_start_button.text = "进入战斗…"
		_start_button.disabled = true
	if _status_label != null:
		_status_label.text = ""


## 失败后恢复原按钮与提示，让玩家能再点一次。
func _unlock_start_button(message: String) -> void:
	_start_pending = false
	if _start_button != null:
		_start_button.text = "开始游戏"
		_start_button.disabled = false
	if _status_label != null:
		_status_label.text = message


## 尝试打开角色选择界面。成功返回 true。
## 用 ResourceLoader.exists 探测，避免角色选择脚本缺失时整个主菜单加载失败。
func _open_character_select() -> bool:
	if not ResourceLoader.exists("res://scripts/ui/character_select.gd"):
		return false
	if _character_select != null and _character_select.has_method("is_open") and _character_select.call("is_open"):
		return true
	if _character_select == null:
		var script := load("res://scripts/ui/character_select.gd") as Script
		if script == null:
			return false
		var node: Object = script.new()
		if node == null:
			return false
		_character_select = node as CanvasLayer
		if _character_select == null:
			return false
		_character_select.name = "CharacterSelect"
		add_child(_character_select)
		_character_select.connect("character_chosen", _on_character_chosen)
	if _character_select.has_method("open"):
		_character_select.call("open")
		return true
	return false


func _on_character_chosen(character_id: StringName) -> void:
	RunState.pending_character_id = character_id
	_enter_battle()


func _on_meta_pressed() -> void:
	if _meta_panel != null and not _meta_panel.is_open():
		_meta_panel.open()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") and not (_meta_panel != null and _meta_panel.is_open()):
		_on_start_pressed()
