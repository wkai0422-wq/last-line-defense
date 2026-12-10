class_name UpgradePanel
extends CanvasLayer
## 升级三选一面板。暂停游戏，展示 3 张卡，点选后应用并继续。
## 卡片有两种来源：升级卡（UpgradeData，加属性）与技能卡（SkillData，学/升技能）。
## 每次打开保证至少 1 张技能卡，其余按池子权重混合，避免全程只加数值。

signal upgrade_chosen(upgrade: UpgradeData)
signal skill_chosen(skill: SkillData, new_level: int)

## 统一的卡片视图，屏蔽两种数据源的差异。
class CardView:
	var is_skill: bool = false
	var upgrade: UpgradeData = null
	var skill: SkillData = null
	var level: int = 0          ## 技能卡：本张会把技能升到第几级
	var title: String = ""
	## 战术标签：引导首卡用它解释「这张卡打什么」；为空时不显示。
	var tactic_tag: String = ""
	var desc: String = ""
	var rarity: int = 0
	var color: Color = Color.WHITE
	var footer: String = ""
	var progress: float = 0.0
	var progress_max: float = 1.0

var _views: Array[CardView] = []
var _upgrade_pool: UpgradePool
var _rng := RandomNumberGenerator.new()
var _root: Control
## 引导首卡：标题与牌池都走固定内容（A3）。由 Main 在开局时写入。
var guided_first_pick: bool = false
## 面板标题：引导首卡用「选择强化」。
var _title_text: String = "升级！选择一项强化或技能"
## 单次输入只应用一张卡：已选过就忽略后续输入。
var _chosen: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_upgrade_pool = UpgradePool.new()
	_upgrade_pool.load_from_dir("res://resources/upgrades")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	visible = false


func is_open() -> bool:
	return visible


func close() -> void:
	visible = false
	get_tree().paused = false


func open(choices: int = GameConfig.UPGRADE_CHOICES) -> void:
	_chosen = false
	_title_text = "升级！选择一项强化或技能"
	if guided_first_pick:
		_title_text = "选择强化"
		_views = _roll_guided_views()
		if _views.is_empty():
			# 引导牌池缺资源：回退常规抽牌并记录配置错误。
			push_error("引导首卡资源缺失：%s" % [", ".join(GameConfig.GUIDED_UPGRADE_IDS)])
			_views = _roll_views(choices)
	else:
		_views = _roll_views(choices)
	if _views.is_empty():
		return
	_build_ui()
	visible = true
	get_tree().paused = true


## 引导首卡：固定用 pierce / multishot / fire_rate，顺序与资源一致。
func _roll_guided_views() -> Array[CardView]:
	var views: Array[CardView] = []
	var fixed := _upgrade_pool.draw_fixed(GameConfig.GUIDED_UPGRADE_IDS, RunState)
	if fixed.is_empty():
		return views
	for up in fixed:
		views.append(_make_upgrade_view(up))
	return views


## 抽卡：技能与升级卡混合。技能池可用时至少给 1 张技能卡。
func _roll_views(count: int) -> Array[CardView]:
	var views: Array[CardView] = []
	var skill_cards := _draw_skills(count)
	for skill in skill_cards:
		views.append(_make_skill_view(skill))
	var upgrade_count := count - views.size()
	if upgrade_count > 0:
		for up in _upgrade_pool.draw(upgrade_count, RunState, _rng):
			views.append(_make_upgrade_view(up))
	# 技能池未就绪时不强留技能卡，全部退回升级卡。
	if views.is_empty():
		for up in _upgrade_pool.draw(count, RunState, _rng):
			views.append(_make_upgrade_view(up))
	return views


## 抽技能卡：保证 1 张，剩余名额按概率给。
func _draw_skills(count: int) -> Array[SkillData]:
	var result: Array[SkillData] = []
	if Skills == null or Skills.pool == null:
		return result
	var guaranteed := 1
	for i in count:
		var want := i < guaranteed or _rng.randf() < GameConfig.SKILL_CARD_CHANCE
		if not want:
			continue
		var drawn := Skills.pool.draw(1, RunState, _rng)
		if drawn.is_empty():
			break
		var skill: SkillData = drawn[0]
		# 同一轮里不重复给同一技能
		var dup := false
		for r in result:
			if r.id == skill.id:
				dup = true
				break
		if dup:
			continue
		result.append(skill)
	return result


func _make_skill_view(skill: SkillData) -> CardView:
	var v := CardView.new()
	v.is_skill = true
	v.skill = skill
	v.level = Skills.level_of(skill.id) + 1
	v.title = skill.display_name
	v.desc = skill.description_at_level(v.level)
	v.rarity = skill.rarity
	v.color = skill.rarity_color()
	v.footer = "%s · Lv.%d/%d" % [skill.category_name(), v.level, skill.max_level]
	v.progress = v.level
	v.progress_max = skill.max_level
	return v


func _make_upgrade_view(up: UpgradeData) -> CardView:
	var v := CardView.new()
	v.is_skill = false
	v.upgrade = up
	v.title = up.title
	v.tactic_tag = up.tactic_tag
	v.desc = up.description
	v.rarity = up.rarity
	v.color = up.rarity_color()
	var stacks := RunState.upgrade_stacks(up.id)
	v.footer = "已叠 %d/%d" % [stacks, up.max_stacks]
	v.progress = stacks
	v.progress_max = up.max_stacks
	return v


func _build_ui() -> void:
	for child in _root.get_children():
		child.queue_free()

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.022, 0.048, 0.88)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 180)
	margin.add_theme_constant_override("margin_bottom", 80)
	_root.add_child(margin)

	# 卡片内容会随技能等级文本变长，包一层滚动容器防止被裁掉。
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	var title := Label.new()
	title.text = _title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vbox.add_child(title)

	var hint := Label.new()
	hint.text = "点击选择一项立即生效"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_color", Color(0.62, 0.72, 0.86))
	vbox.add_child(hint)

	for i in _views.size():
		var slot := _make_card_slot(_views[i])
		vbox.add_child(slot)
		_play_card_entrance(slot.get_child(0) as Button, i)


## 一张卡片的容器：外层 Control 交给 VBox 排版，内层按钮自由上浮。
func _make_card_slot(card: CardView) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(0, 186)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.add_theme_stylebox_override("normal", _card_style(card.color, 1.0))
	btn.add_theme_stylebox_override("hover", _card_style(card.color, 1.25))
	btn.add_theme_stylebox_override("pressed", _card_style(card.color, 1.45))
	btn.add_theme_stylebox_override("focus", _card_style(card.color, 1.2))
	slot.add_child(btn)

	var strip := ColorRect.new()
	strip.set_anchors_preset(Control.PRESET_TOP_WIDE)
	strip.offset_bottom = 6
	strip.color = card.color
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(strip)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.offset_left = 24
	box.offset_right = -24
	box.offset_top = 16
	box.offset_bottom = -14
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	btn.add_child(box)

	var head_row := HBoxContainer.new()
	head_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_theme_constant_override("separation", 10)
	box.add_child(head_row)

	var head := Label.new()
	var tag := "技能" if card.is_skill else "强化"
	# 引导首卡：正式名称独占一行，战术标签与效果另起，顺序固定为
	# 正式名称 / 战术标签 / 效果。常规卡沿用原有的「名称 [类型·稀有度]」。
	if card.tactic_tag != "":
		head.text = card.title
	else:
		head.text = "%s  [%s·%s]" % [card.title, tag, _rarity_name(card.rarity)]
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_font_size_override("font_size", 32)
	head.add_theme_color_override("font_color", card.color.lightened(0.12))
	head_row.add_child(head)

	head_row.add_child(UiStyle.make_pill("%s · %s" % [tag, _rarity_name(card.rarity)], card.color, 17))

	if card.tactic_tag != "":
		var tactic := Label.new()
		tactic.text = "［%s］" % card.tactic_tag
		tactic.add_theme_font_size_override("font_size", 24)
		tactic.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
		box.add_child(tactic)

	var desc := Label.new()
	desc.text = card.desc
	desc.add_theme_font_size_override("font_size", 24)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)

	var footer := Label.new()
	footer.text = card.footer
	footer.add_theme_font_size_override("font_size", 20)
	footer.add_theme_color_override("font_color", Color(0.70, 0.76, 0.86))
	box.add_child(footer)

	var stack_bar := ProgressBar.new()
	stack_bar.show_percentage = false
	stack_bar.custom_minimum_size = Vector2(0, 8)
	stack_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack_bar.max_value = maxf(card.progress_max, 1.0)
	stack_bar.value = card.progress
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.10, 0.12, 0.17, 0.9)
	bar_bg.set_corner_radius_all(4)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = card.color
	bar_fill.set_corner_radius_all(4)
	stack_bar.add_theme_stylebox_override("background", bar_bg)
	stack_bar.add_theme_stylebox_override("fill", bar_fill)
	box.add_child(stack_bar)

	btn.pressed.connect(_on_card_pressed.bind(card))
	btn.mouse_entered.connect(_hover_card.bind(btn, true))
	btn.mouse_exited.connect(_hover_card.bind(btn, false))
	return slot


func _rarity_name(rarity: int) -> String:
	match rarity:
		SkillData.Rarity.RARE:
			return "稀有"
		SkillData.Rarity.EPIC:
			return "史诗"
	return "普通"


## 悬停时卡片轻微上浮。
func _hover_card(btn: Button, entered: bool) -> void:
	if not is_instance_valid(btn):
		return
	var target := -8.0 if entered else 0.0
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "offset_top", target, 0.12)
	tw.parallel().tween_property(btn, "offset_bottom", target, 0.12)


## 打开面板时卡片依次淡入。
## 面板打开会暂停场景树，tween 默认在暂停下不推进，必须显式指定
## TWEEN_PAUSE_PROCESS，否则卡片会停在 alpha=0 完全看不见。
func _play_card_entrance(btn: Button, index: int) -> void:
	if btn == null:
		return
	btn.modulate.a = 0.0
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(index * 0.06)
	tw.tween_property(btn, "modulate:a", 1.0, 0.22)


func _card_style(card_color: Color, tint: float) -> StyleBoxFlat:
	var sb := UiStyle.card_style(card_color, 2 if tint <= 1.0 else 3, tint, 16)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _on_card_pressed(card: CardView) -> void:
	# 连点 + 键鼠组合只应用一次：面板收起后直接忽略后续输入。
	if _chosen or not visible:
		return
	_chosen = true
	visible = false
	get_tree().paused = false
	if card.is_skill:
		var lv := Skills.learn(card.skill)
		skill_chosen.emit(card.skill, lv)
	else:
		upgrade_chosen.emit(card.upgrade)
