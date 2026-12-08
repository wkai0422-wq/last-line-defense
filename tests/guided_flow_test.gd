extends Node
## 首局引导端到端流程测试（A2–A6）：在真实 Main 场景里跑引导局第 1 波，
## 逐节点核对「首选出现窗口 → 固定三卡 → 战果提示 → 首店两件 6 金 → 第 2 波开始」。
## 三种选法各跑一遍，确保战果提示由各自的实际战斗事件触发。

const MAIN_SCENE := preload("res://scenes/game/main.tscn")
const SAVE_PATH := "user://guided_flow_test_save.json"

var _pass: int = 0
var _fail: int = 0
var _main: Node
var _pick_index: int = 0
var _expect_id: StringName = &""
var _stage: int = 0
var _first_pick_at: float = -1.0
var _demo_notice: String = ""
var _shop_items: Array = []
var _wave2_at: float = -1.0
var _guided_after_wave2: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("==== 首局引导端到端（A2–A6）====")
	for i in 3:
		await _run_once(i)
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  %s" % label)
	else:
		_fail += 1
		print("  FAIL  %s" % label)


func _run_once(pick_index: int) -> void:
	_pick_index = pick_index
	_stage = 0
	_first_pick_at = -1.0
	_demo_notice = ""
	_shop_items = []
	_wave2_at = -1.0
	_guided_after_wave2 = true

	Save.save_path = SAVE_PATH
	Save.reset_progress()
	GameEvents.notice.connect(_on_notice)
	GameEvents.wave_started.connect(_on_wave_started)

	_main = MAIN_SCENE.instantiate()
	add_child(_main)
	await get_tree().process_frame
	await get_tree().process_frame

	# 推进到第 2 波开始（由 _on_wave_started 收尾）。无头模式下帧率很高，
	# 所以用战斗秒数而不是帧数做上限，否则 30 秒的波次跑不完。
	var guard := 0
	while _stage != 9 and RunState.survival_time < 60.0 and guard < 200000:
		guard += 1
		await get_tree().process_frame

	var names := ["穿甲弹", "分裂弹", "急速扳机"]
	_check(_first_pick_at >= GameConfig.GUIDED_FIRST_PICK_WINDOW_MIN
		and _first_pick_at <= GameConfig.GUIDED_FIRST_PICK_WINDOW_MAX,
		"%s：首选在 10–18 秒窗口内出现（t=%.2f）" % [names[pick_index], _first_pick_at])
	_check(_demo_notice != "", "%s：出现对应的战果提示（%s）" % [names[pick_index], _demo_notice])
	_check(_shop_items.size() == 2, "%s：首店并列两件商品" % names[pick_index])
	_check(_shop_items.size() == 2 and _shop_items[0].price == GameConfig.GUIDED_SHOP_PRICE
		and _shop_items[1].price == GameConfig.GUIDED_SHOP_PRICE,
		"%s：两件商品均 6 金" % names[pick_index])
	_check(_wave2_at >= 0.0, "%s：推进到第 2 波" % names[pick_index])
	_check(not _guided_after_wave2, "%s：第 2 波开始后引导结束" % names[pick_index])

	GameEvents.notice.disconnect(_on_notice)
	GameEvents.wave_started.disconnect(_on_wave_started)
	_main.queue_free()
	_main = null
	await get_tree().process_frame


func _on_notice(text: String) -> void:
	if _stage != 2:
		return
	if _demo_notice != "":
		return
	if text.contains("贯穿") or text.contains("一轮") or text.contains("连发间隔"):
		_demo_notice = text


func _on_wave_started(index: int) -> void:
	if index != 2 or _stage == 9:
		return
	_wave2_at = RunState.survival_time
	# 等 Main 与 Save 的 _on_wave_started 都跑完再读引导完成态，再放行主循环。
	await get_tree().process_frame
	_guided_after_wave2 = Save.is_first_run_guided()
	_stage = 9


func _process(_delta: float) -> void:
	if _main == null or _stage == 9:
		return
	var panel = _main.get("_upgrade_panel")
	var shop = _main.get("_shop")
	if panel == null or shop == null:
		return

	if _stage == 0 and panel.is_open():
		_first_pick_at = RunState.survival_time
		_stage = 1
		panel._on_card_pressed(panel.get("_views")[_pick_index])
		_stage = 2
		return

	# 首卡之后第 1 波的升级排队到波末，自动选第一张继续推进。
	if _stage == 2 and panel.is_open() and not shop.is_open():
		panel._on_card_pressed(panel.get("_views")[0])
		return

	if _stage == 2 and shop.is_open():
		for item in shop.get("_guided_items"):
			_shop_items.append(item)
		_stage = 3
		shop._on_continue(false)
