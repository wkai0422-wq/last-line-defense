extends Node
## 波次状态机测试（场景方式运行，autoload 可用）。
## 运行：godot_console --headless --path F:\Godot res://tests/wave_test.tscn --quit-after 3000

var _pass := 0
var _fail := 0
var _spawner: EnemySpawner


func _ready() -> void:
	RunState.start_run()
	_spawner = EnemySpawner.new()
	add_child(_spawner)
	_spawner.set_process(false)
	await get_tree().process_frame

	_test_advance()
	_test_boss_wave_untimed()
	_test_health_curve()
	_test_wave_timeout()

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


func _test_advance() -> void:
	print("[波次推进]")
	_spawner.reset()
	_check(_spawner.wave_index == 1, "reset 后回到第 1 波")
	var n := 0
	while _spawner.advance_wave():
		n += 1
	_check(_spawner.wave_index == GameConfig.TOTAL_WAVES, "推进到第 %d 波" % GameConfig.TOTAL_WAVES)
	_check(n == GameConfig.TOTAL_WAVES - 1, "共推进 %d 次" % n)
	_check(not _spawner.advance_wave(), "第 10 波后无法再推进")


func _test_boss_wave_untimed() -> void:
	print("[第 10 波不限时]")
	RunState.start_run()
	_spawner.reset()
	while _spawner.advance_wave():
		pass
	_spawner.begin_wave()
	_check(_spawner.wave_index == GameConfig.BOSS_WAVE, "当前为 Boss 波")

	var cleared := [false]
	var cb := func(_i): cleared[0] = true
	GameEvents.wave_cleared.connect(cb)
	_spawner._process(1.99)
	_check(not _spawner._special_spawned, "Boss 在 2 秒前未出现")
	_spawner._process(0.01)
	var boss: Enemy = _spawner.get_child(_spawner.get_child_count() - 1) as Enemy
	_check(boss != null and boss.kind == Enemy.Kind.BOSS, "Boss 在第 2 秒出现")
	var spawned := _spawner.get_child_count()
	_spawner._process(58.0)
	GameEvents.wave_cleared.disconnect(cb)
	_check(_spawner.get_child_count() == spawned, "Boss 登场后停刷小怪")
	_check(not cleared[0], "Boss 波跑满 60 秒未自动结束（不限时）")
	_check(_spawner.wave_active, "Boss 波仍在进行")


func _test_wave_timeout() -> void:
	print("[普通波按时结束]")
	_spawner.reset()
	_spawner.begin_wave()
	var cleared := [false]
	var cb := func(_i): cleared[0] = true
	GameEvents.wave_cleared.connect(cb)
	for i in 1900:  # 约 31.6 秒
		_spawner._process(1.0 / 60.0)
	GameEvents.wave_cleared.disconnect(cb)
	_check(cleared[0], "普通波 30 秒后触发 wave_cleared")
	_check(not _spawner.wave_active, "普通波结束后 wave_active=false")


func _test_health_curve() -> void:
	print("[血量曲线]")
	var expected := [18.0, 24.5, 31.0, 37.5, 44.0, 52.0, 54.0, 56.0, 58.0, 60.0]
	for i in expected.size():
		_spawner.wave_index = i + 1
		var hp: float = _spawner._wave_health()
		_check(is_equal_approx(hp, expected[i]), "第 %d 波血量 %.1f（期望 %.1f）" % [i + 1, hp, expected[i]])
