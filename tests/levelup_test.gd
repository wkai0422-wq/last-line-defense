extends Node
## 升级链路测试：击杀 → 加经验 → 升级 → 三选一弹卡（验证 P0 级"永远 Lv.1"问题已修）。
## 运行：godot_console --headless --path F:\Godot res://tests/levelup_test.tscn

var _pass := 0
var _fail := 0


func _ready() -> void:
	var world := Node2D.new()
	add_child(world)
	var player: Node2D = load("res://scenes/actors/player.tscn").instantiate()
	world.add_child(player)
	var enemy_scene: PackedScene = load("res://scenes/combat/enemy.tscn")
	await get_tree().process_frame

	await _test_kill_gives_xp(world, enemy_scene)
	await _test_enough_kills_level_up(world, enemy_scene)
	await _test_upgrade_panel_opens()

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


func _spawn(world: Node2D, scene: PackedScene) -> Enemy:
	var e: Enemy = scene.instantiate()
	world.add_child(e)
	e.setup(10.0, 0.0, 0.0, GameConfig.ENEMY_XP_REWARD, 1)
	e.add_to_group("enemies")
	return e


func _test_kill_gives_xp(world: Node2D, scene: PackedScene) -> void:
	print("[击杀给经验]")
	RunState.start_run()
	var e: Enemy = _spawn(world, scene)
	await get_tree().process_frame
	var xp_before: int = RunState.xp
	e.take_damage(999.0)
	_check(RunState.xp == xp_before + GameConfig.ENEMY_XP_REWARD,
		"击杀 1 只获得 %d 经验（%d → %d）" % [GameConfig.ENEMY_XP_REWARD, xp_before, RunState.xp])


func _test_enough_kills_level_up(world: Node2D, scene: PackedScene) -> void:
	print("[积累击杀可升级]")
	RunState.start_run()
	var survived := 0
	var need: int = RunState.xp_required
	while survived < need:
		var e: Enemy = _spawn(world, scene)
		await get_tree().process_frame
		e.take_damage(999.0)
		survived += 1
	_check(RunState.level >= 2, "击杀 %d 只后升到 Lv.%d（需要 %d 经验）" % [survived, RunState.level, need])


func _test_upgrade_panel_opens() -> void:
	print("[升级弹出三选一]")
	RunState.start_run()
	var panel: UpgradePanel = UpgradePanel.new()
	add_child(panel)
	await get_tree().process_frame
	panel.open()
	await get_tree().process_frame
	_check(panel.is_open(), "升级面板已打开")
	_check(panel._views.size() == GameConfig.UPGRADE_CHOICES, "共 %d 张卡可选" % panel._views.size())
	_check(get_tree().paused, "打开面板时游戏暂停")
	# 选一张后应关闭并恢复
	var picked: UpgradePanel.CardView = panel._views[0]
	panel._on_card_pressed(picked)
	await get_tree().process_frame
	_check(not panel.is_open(), "选卡后面板关闭")
	_check(not get_tree().paused, "选卡后游戏恢复")
