class_name HUD
extends CanvasLayer
## 顶部状态栏：生命、经验、等级、波次、击杀、金币、时间。

var _health_bar: ProgressBar
var _xp_bar: ProgressBar
var _level_label: Label
var _wave_label: Label
var _countdown_label: Label
var _kill_label: Label
var _gold_label: Label
var _time_label: Label
var _notice: Label
var _notice_timer: float = 0.0
var _wave_bar: ProgressBar
var _wave_bar_fill: StyleBoxFlat
var _boss_box: VBoxContainer
var _boss_bar: ProgressBar
var _gear_label: Label
var _bottom_label: Label
var _spawner: EnemySpawner
var _fx_layer: Node2D
# 追加：羁绊指示区 + 角色名（构建与刷新见文件末尾的追加函数）
var _character_label: Label
var _bond_box: VBoxContainer
var _bond_button: Button
var _bond_panel: BondPanel
var _bond_ui_ready: bool = false
var _bond_refresh_timer: float = 0.0
# 首局引导：角色上方的「自动开火，守住防线」提示
var _autofire_hint: Label
var _autofire_hint_alpha: float = 0.0
var _autofire_hint_done: bool = false


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 连击计数器：独立节点自己订阅 RunState，只挂一层，不侵入 HUD 主体布局。
	var combo := ComboCounter.new()
	combo.name = "ComboCounter"
	root.add_child(combo)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.custom_minimum_size = Vector2(0, 150)
	panel.offset_bottom = 150
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# HUD 用半透明底：敌人会从顶部区域压下来，不透明的面板会把它们整个盖住，
	# 玩家看不到「怪已经在头顶了」。留一点透光度，信息可读同时不丢战场感知。
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.045, 0.060, 0.105, 0.86)
	hud_style.border_width_bottom = 2
	hud_style.border_color = Color(0.32, 0.62, 1.0, 0.52)
	hud_style.corner_radius_bottom_left = 16
	hud_style.corner_radius_bottom_right = 16
	hud_style.shadow_color = Color(0, 0, 0, 0.35)
	hud_style.shadow_size = 10
	panel.add_theme_stylebox_override("panel", hud_style)
	root.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)


	# 生命条
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	vbox.add_child(hp_row)
	hp_row.add_child(UiStyle.make_icon(ArtAssets.icon_heart(), 20.0, Color(0.36, 0.88, 0.54)))
	var hp_title := Label.new()
	hp_title.text = "生命"
	hp_title.custom_minimum_size = Vector2(46, 0)
	# 深色底上必须显式给亮色，否则继承主题的深色字会看不见
	hp_title.add_theme_color_override("font_color", Color(0.84, 0.92, 1.0))
	hp_row.add_child(hp_title)
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.custom_minimum_size = Vector2(0, 22)
	_health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_health_bar.add_theme_stylebox_override("background", _bar_bg())
	_health_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.32, 0.88, 0.52)))
	for pct in [0.25, 0.50, 0.75]:
		var tick := ColorRect.new()
		tick.anchor_left = pct
		tick.anchor_right = pct
		tick.anchor_top = 0.0
		tick.anchor_bottom = 1.0
		tick.offset_right = 1.0
		tick.color = Color(0.02, 0.04, 0.07, 0.45)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_health_bar.add_child(tick)
	hp_row.add_child(_health_bar)

	# 经验条
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	vbox.add_child(xp_row)
	var xp_title := Label.new()
	xp_title.text = "经验"
	xp_title.custom_minimum_size = Vector2(74, 0)
	xp_title.add_theme_color_override("font_color", Color(0.76, 0.86, 0.98))
	xp_row.add_child(xp_title)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(0, 14)
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.add_theme_stylebox_override("background", _bar_bg())
	_xp_bar.add_theme_stylebox_override("fill", _bar_fill(Color(0.38, 0.74, 1.0)))
	xp_row.add_child(_xp_bar)

	# 信息行
	var info_row := HBoxContainer.new()
	info_row.add_theme_constant_override("separation", 14)
	vbox.add_child(info_row)
	_level_label = Label.new()
	_level_label.text = "Lv.1"
	info_row.add_child(_level_label)
	_wave_label = Label.new()
	_wave_label.text = "第 1／10 波"
	info_row.add_child(_wave_label)
	_countdown_label = Label.new()
	_countdown_label.text = "剩余 30s"
	_countdown_label.add_theme_font_size_override("font_size", 20)
	_countdown_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	info_row.add_child(_countdown_label)
	_kill_label = Label.new()
	_kill_label.text = "击杀 0"
	info_row.add_child(_kill_label)
	info_row.add_child(UiStyle.make_icon(ArtAssets.icon_gold(), 20.0, Color(1.0, 0.84, 0.35)))
	_gold_label = Label.new()
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.35))
	info_row.add_child(_gold_label)
	_time_label = Label.new()
	_time_label.text = "00:00"
	_time_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if ArtAssets.hud_font() != null:
		_time_label.add_theme_font_override("font", ArtAssets.hud_font())
		_gold_label.add_theme_font_override("font", ArtAssets.hud_font())
		_level_label.add_theme_font_override("font", ArtAssets.hud_font())
	info_row.add_child(_time_label)

	# 波次进度条（本波剩余时间）
	_wave_bar = ProgressBar.new()
	_wave_bar.show_percentage = false
	_wave_bar.custom_minimum_size = Vector2(0, 10)
	_wave_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_bar.max_value = GameConfig.WAVE_INTERVAL
	_wave_bar.value = GameConfig.WAVE_INTERVAL
	var wave_bg := StyleBoxFlat.new()
	wave_bg.bg_color = Color(0.12, 0.14, 0.20, 1.0)
	wave_bg.set_corner_radius_all(5)
	_wave_bar_fill = StyleBoxFlat.new()
	_wave_bar_fill.bg_color = Color(0.35, 0.85, 1.0, 1.0)
	_wave_bar_fill.set_corner_radius_all(5)
	_wave_bar.add_theme_stylebox_override("background", wave_bg)
	_wave_bar.add_theme_stylebox_override("fill", _wave_bar_fill)
	vbox.add_child(_wave_bar)

	# Boss 血条（Boss 波时显示）
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_box.offset_left = 120
	_boss_box.offset_right = -120
	_boss_box.offset_top = 214
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_theme_constant_override("separation", 4)
	_boss_box.visible = false
	root.add_child(_boss_box)
	var boss_name := Label.new()
	boss_name.text = "首领"
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_name.add_theme_font_size_override("font_size", 26)
	boss_name.add_theme_color_override("font_color", Color(0.85, 0.55, 1.0))
	_boss_box.add_child(boss_name)
	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(0, 26)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss_bg := StyleBoxFlat.new()
	boss_bg.bg_color = Color(0.08, 0.06, 0.12, 0.95)
	boss_bg.set_corner_radius_all(6)
	var boss_fill := StyleBoxFlat.new()
	boss_fill.bg_color = Color(0.85, 0.28, 0.72, 1.0)
	boss_fill.set_corner_radius_all(6)
	_boss_bar.add_theme_stylebox_override("background", boss_bg)
	_boss_bar.add_theme_stylebox_override("fill", boss_fill)
	_boss_box.add_child(_boss_bar)

	# 底部：装备一览 + 射击 DPS / 击杀
	# 注意：左下角有「羁绊 [B]」按钮，这一行要抬高到按钮上方，避免文字被压住。
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 22
	bottom.offset_right = -22
	bottom.offset_top = -104
	bottom.offset_bottom = -70
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	_gear_label = Label.new()
	_gear_label.text = "装备：-"
	_gear_label.add_theme_font_size_override("font_size", 18)
	_gear_label.add_theme_color_override("font_color", Color(0.60, 0.66, 0.76))
	_gear_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_gear_label)
	_bottom_label = Label.new()
	_bottom_label.add_theme_font_size_override("font_size", 18)
	_bottom_label.add_theme_color_override("font_color", Color(0.60, 0.66, 0.76))
	_bottom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bottom.add_child(_bottom_label)

	# 中部提示
	_notice = Label.new()
	_notice.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_notice.offset_left = 16.0
	_notice.offset_right = -16.0
	_notice.offset_top = 188.0
	_notice.offset_bottom = 248.0
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 36)
	_notice.add_theme_color_override("font_color", Color(1.0, 0.92, 0.48))
	_notice.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.95))
	_notice.add_theme_constant_override("outline_size", 5)
	_notice.modulate = Color(1, 1, 1, 0)
	root.add_child(_notice)

	GameEvents.player_health_changed.connect(_on_health_changed)
	GameEvents.wave_started.connect(_on_wave_started)
	GameEvents.notice.connect(_on_notice)
	GameEvents.enemy_hit.connect(_on_enemy_hit)
	GameEvents.gold_collected.connect(_on_gold_collected)
	RunState.xp_changed.connect(_on_xp_changed)
	RunState.gold_changed.connect(_on_gold_changed)
	RunState.stat_changed.connect(_refresh_gear)
	GameEvents.enemy_died.connect(_on_enemy_died)

	_setup_world_extras()
	_setup_autofire_hint()
	_on_health_changed(GameConfig.PLAYER_MAX_HEALTH, GameConfig.PLAYER_MAX_HEALTH)
	_on_xp_changed(0, GameConfig.XP_BASE_TO_LEVEL, 1)
	_on_gold_changed(RunState.gold)
	_refresh_gear()


## 进度条底色：半透明深槽，让填充色跳出来。
func _bar_bg() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.07, 0.82)
	sb.border_color = Color(0.24, 0.34, 0.50, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	return sb


## 进度条填充色。
func _bar_fill(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = color.lightened(0.32)
	sb.border_width_top = 1
	sb.set_corner_radius_all(6)
	return sb


## 把浮动文字图层挂到 World 下，并创建波次横幅。
func _setup_world_extras() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var world := parent.get_node_or_null("World")
	if world != null:
		_fx_layer = Node2D.new()
		_fx_layer.name = "FloatingText"
		_fx_layer.z_index = 200
		world.add_child(_fx_layer)
	if get_node_or_null("WaveBanner") == null:
		var banner := WaveBanner.new()
		banner.name = "WaveBanner"
		add_child(banner)


## 角色上方的首次开火提示：位置跟随玩家锚点，只在引导局第一波出现。
func _setup_autofire_hint() -> void:
	var root := get_node_or_null("Root") as Control
	if root == null:
		root = get_child(0) as Control
	if root == null:
		return
	_autofire_hint = Label.new()
	_autofire_hint.name = "AutofireHint"
	_autofire_hint.text = "自动开火，守住防线"
	_autofire_hint.add_theme_font_size_override("font_size", 26)
	_autofire_hint.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0))
	_autofire_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_autofire_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_autofire_hint.size = Vector2(GameConfig.VIEW_SIZE.x, 34.0)
	_autofire_hint.position = Vector2(0.0, GameConfig.PLAYER_ANCHOR_Y - 132.0)
	_autofire_hint.modulate.a = 0.0
	_autofire_hint.visible = false
	root.add_child(_autofire_hint)


## 首次开火满 3 秒后淡出；未开火前保持可见，让玩家先看到这句话。
func _update_autofire_hint(delta: float) -> void:
	if _autofire_hint == null or _autofire_hint_done:
		return
	if not RunState.guided:
		_autofire_hint.visible = false
		_autofire_hint_done = true
		return
	if not _autofire_hint.visible:
		_autofire_hint.visible = true
		_autofire_hint_alpha = 1.0
		_autofire_hint.modulate.a = 1.0
	var player := get_tree().get_first_node_in_group("player") as Player
	var elapsed := 0.0 if player == null else player.time_since_first_fire
	if elapsed < GameConfig.GUIDED_AUTOFIRE_HINT_SECONDS:
		return
	_autofire_hint_alpha = maxf(0.0, _autofire_hint_alpha - delta * 1.6)
	_autofire_hint.modulate.a = _autofire_hint_alpha
	if _autofire_hint_alpha <= 0.0:
		_autofire_hint.visible = false
		_autofire_hint_done = true


func _process(delta: float) -> void:
	_time_label.text = _fmt_time(RunState.survival_time)
	_kill_label.text = "击杀 %d" % RunState.kills
	if _notice_timer > 0.0:
		_notice_timer -= delta
		_notice.modulate.a = clampf(_notice_timer, 0.0, 1.0)
	_update_wave_bar()
	_update_boss_bar()
	_update_countdown()
	_update_autofire_hint(delta)
	_bottom_label.text = "DPS %d    击杀 %d" % [int(round(_estimate_dps())), RunState.kills]


## 波次倒计时：直接读刷怪器的剩余时间，暂停时随波次一起冻结。
func _update_countdown() -> void:
	if _countdown_label == null:
		return
	if _spawner == null or not is_instance_valid(_spawner):
		_spawner = get_tree().get_first_node_in_group("wave_spawner") as EnemySpawner
	if _spawner == null:
		return
	_countdown_label.text = "剩余 %ds" % int(ceil(maxf(0.0, _spawner.wave_time_left)))


func _update_wave_bar() -> void:
	if _spawner == null or not is_instance_valid(_spawner):
		_spawner = get_tree().get_first_node_in_group("wave_spawner") as EnemySpawner
	if _spawner == null:
		return
	var remaining: float = _spawner.wave_time_left
	_wave_bar.max_value = GameConfig.WAVE_INTERVAL
	_wave_bar.value = remaining
	var danger: bool = _spawner.wave_active \
		and _spawner.wave_index != GameConfig.BOSS_WAVE \
		and remaining <= 5.0
	if danger:
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012)
		_wave_bar_fill.bg_color = Color(1.0, 0.16 + 0.20 * pulse, 0.16, 1.0)
	else:
		_wave_bar_fill.bg_color = Color(0.35, 0.85, 1.0, 1.0)


func _update_boss_bar() -> void:
	var boss: Enemy = null
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy != null and enemy.is_alive() and enemy.kind == Enemy.Kind.BOSS:
			boss = enemy
			break
	if boss == null:
		_boss_box.visible = false
		return
	_boss_box.visible = true
	_boss_bar.max_value = boss.max_health
	_boss_bar.value = boss.health


## 期望 DPS：单发伤害 × 射速 × 弹道数 × 暴击期望。
func _estimate_dps() -> float:
	var per_shot := GameConfig.BASE_WEAPON_DAMAGE * RunState.total_damage_mult()
	var crit_bonus := RunState.total_crit_chance() * (RunState.crit_mult * (1.0 + RunState.equip_crit_damage) + RunState.total_crit_damage_bonus() - 1.0)
	var shots_per_sec := RunState.total_fire_rate_mult() / GameConfig.BASE_FIRE_INTERVAL
	return per_shot * (1.0 + crit_bonus) * shots_per_sec * RunState.total_projectile_count()


func _refresh_gear() -> void:
	var names: PackedStringArray = []
	for slot in RunState.equip_slots:
		names.append("-" if slot == null else String(slot.display_name))
	_gear_label.text = "装备：" + " · ".join(names)


func _on_enemy_hit(pos: Vector2, damage: float, is_crit: bool) -> void:
	if _fx_layer == null:
		return
	var text := str(int(round(damage)))
	if is_crit:
		text += "!"
	var jitter := Vector2(randf_range(-14.0, 14.0), randf_range(-6.0, 6.0))
	var color := Color(1.0, 0.92, 0.45) if is_crit else Color(0.95, 0.97, 1.0)
	FloatText.spawn(_fx_layer, text, color, pos + jitter, is_crit)


func _on_gold_collected(amount: int, pos: Vector2) -> void:
	if _fx_layer == null:
		return
	FloatText.spawn(_fx_layer, "+%d" % amount, Color(1.0, 0.84, 0.35), pos)


func _fmt_time(t: float) -> String:
	var total := int(t)
	return "%02d:%02d" % [total / 60, total % 60]


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _on_xp_changed(current: int, required: int, level: int) -> void:
	_xp_bar.max_value = maxi(required, 1)
	_xp_bar.value = current
	_level_label.text = "Lv.%d" % level


func _on_wave_started(index: int) -> void:
	_wave_label.text = "第 %d／%d 波" % [index, GameConfig.TOTAL_WAVES]


func _on_enemy_died(pos: Vector2, xp: int) -> void:
	_kill_label.text = "击杀 %d" % RunState.kills
	if _fx_layer != null:
		FloatText.spawn(_fx_layer, "+%d XP" % xp, Color(0.55, 0.95, 0.60), pos + Vector2(0, 30))


func _on_gold_changed(current: int) -> void:
	_gold_label.text = "金币 %d" % current


func _on_notice(text: String) -> void:
	_notice.text = text
	_notice_timer = 1.6
	_notice.modulate.a = 1.0


# ---------------------------------------------------------------- 羁绊指示（追加）
## 追加的羁绊 UI 不在 _ready 里建，改用 _physics_process 懒初始化，
## 这样无需改动 HUD 既有的 _ready / _process 逻辑。

func _physics_process(delta: float) -> void:
	if not _bond_ui_ready:
		_setup_bond_ui()
	_bond_refresh_timer -= delta
	if _bond_refresh_timer <= 0.0:
		_bond_refresh_timer = 0.5
		_refresh_bonds()


func _setup_bond_ui() -> void:
	_bond_ui_ready = true
	var character_name := RunState.character_name
	if _level_label != null and character_name != "":
		_level_label.text = "%s  Lv.%d" % [character_name, RunState.level]

	_bond_box = VBoxContainer.new()
	_bond_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bond_box.offset_top = 156
	_bond_box.offset_left = 22
	_bond_box.offset_right = -240
	_bond_box.add_theme_constant_override("separation", 2)
	_bond_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bond_box.visible = false
	add_child(_bond_box)

	_bond_button = Button.new()
	_bond_button.text = "羁绊 [B]"
	_bond_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bond_button.offset_left = 22
	_bond_button.offset_bottom = -18
	_bond_button.offset_top = -62
	_bond_button.offset_right = 148
	_bond_button.add_theme_font_size_override("font_size", 20)
	UiStyle.apply_secondary_button(_bond_button, Color(0.36, 0.68, 0.98))
	_bond_button.pressed.connect(_on_bond_button)
	add_child(_bond_button)


func _character_display_name(id) -> String:
	var pool := CharacterPool.new()
	var character := pool.get_by_id(id)
	if character != null:
		return character.display_name
	return String(id)


## 当前波次；取不到刷怪器时按第 1 波处理。
func _current_wave() -> int:
	if _spawner == null or not is_instance_valid(_spawner):
		_spawner = get_tree().get_first_node_in_group("wave_spawner") as EnemySpawner
	if _spawner == null:
		return 1
	return _spawner.wave_index


func _refresh_bonds() -> void:
	if _bond_box == null:
		return
	# 首局引导第一波不弹羁绊说明：新玩家此时还没建立「羁绊」这个概念，
	# 场上多一层解释只会盖住战场。引导结束（第 2 波起）恢复正常显示。
	if RunState.guided and _current_wave() <= 1:
		_bond_box.visible = false
		return
	var bonds := get_node_or_null("/root/Bonds")
	var entries: Array = []
	if bonds != null and bonds.has_method(&"active_bonds"):
		var result: Variant = bonds.call(&"active_bonds")
		entries = result if result is Array else []

	for child in _bond_box.get_children():
		child.queue_free()
	if entries.is_empty():
		_bond_box.visible = false
		return

	_bond_box.visible = true
	for i in mini(entries.size(), 4):
		var entry = entries[i]
		var bond = entry.get("bond")
		var tier: int = int(entry.get("tier"))
		var label := Label.new()
		label.text = "%s  %d 档" % [bond.display_name, tier]
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", BondPanel.TIER_COLORS[clampi(tier, 0, 3)])
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bond_box.add_child(label)


func _on_bond_button() -> void:
	if _bond_panel == null or not is_instance_valid(_bond_panel):
		_bond_panel = BondPanel.new()
		add_child(_bond_panel)
	if _bond_panel.is_open():
		_bond_panel.close()
	else:
		_bond_panel.open()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B:
		_on_bond_button()
