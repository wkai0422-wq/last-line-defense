class_name MainMenu
extends Control
## 主菜单：标题、开始游戏 / 永久升级 / 退出，以及累计战绩。

const GAME_SCENE := "res://scenes/game/main.tscn"

var _meta_panel: MetaPanel
var _stats_label: Label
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
	var background := ColorRect.new()
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.color = Color(0.055, 0.063, 0.086)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 140)
	margin.add_theme_constant_override("margin_bottom", 120)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(column)

	var title := Label.new()
	title.text = "最后防线"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "守住十波，别让它们越过底线"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 28)
	subtitle.add_theme_color_override("font_color", Color(0.66, 0.72, 0.82))
	column.add_child(subtitle)

	column.add_child(_spacer(60))

	_stats_label = Label.new()
	_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_label.add_theme_font_size_override("font_size", 26)
	_stats_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92))
	column.add_child(_stats_label)

	column.add_child(_spacer(30))

	_start_button = _make_button("开始游戏", _on_start_pressed)
	column.add_child(_start_button)
	column.add_child(_make_button("永久升级", _on_meta_pressed))
	column.add_child(_make_button("退出", _on_quit_pressed))

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 24)
	_status_label.add_theme_color_override("font_color", Color(1.0, 0.52, 0.46))
	_status_label.text = ""
	column.add_child(_status_label)

	_refresh_stats()


func _spacer(height: int) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


func _make_button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 104)
	button.add_theme_font_size_override("font_size", 36)
	button.pressed.connect(handler)
	return button


func _refresh_stats() -> void:
	var save := get_node_or_null("/root/Save")
	if save == null or _stats_label == null:
		return
	var minutes := int(float(save.get("total_play_time"))) / 60
	_stats_label.text = "最高波次 %d    通关 %d 次    记忆点 %d    累计击杀 %d    总时长 %d 分钟" % [
		int(save.get("best_wave")), int(save.get("clears")), int(save.get("points")),
		int(save.get("total_kills")), minutes,
	]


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
