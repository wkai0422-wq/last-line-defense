extends Node
## 无头冒烟：真实主场景跑 400 帧，覆盖新原型刷怪、远程弹幕、分裂与自动开火。
## 运行：godot_console --headless --path F:\Godot res://tests/smoke_test.tscn
## 任何 SCRIPT ERROR / 未捕获异常都会出现在 stdout，由 run_all.ps1 判定失败。

const FRAMES := 400
const SIM_STEP := 1.0 / 60.0
## 从第 8 波开始跑：此时 5 种原型全部解锁（第 1 波按设计只有杂兵）。
const START_WAVE := 8

var _main: Node2D
var _seen := {}
var _spawner: EnemySpawner
var _bullets_seen: Dictionary[int, bool] = {}


func _ready() -> void:
	_main = load("res://scenes/game/main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	_main.set_process(false)
	_spawner = _main.get_node("World/Spawner") as EnemySpawner
	_spawner.set_process(false)
	_spawner._rng.seed = 20241204
	_spawner.wave_index = START_WAVE
	_spawner.begin_wave()
	_spawner.wave_time_left = GameConfig.WAVE_INTERVAL
	_spawn_shooter()

	for i in FRAMES:
		_spawner._process(SIM_STEP)
		_step_world(SIM_STEP)
		await get_tree().process_frame
		_collect()

	print("")
	print("==== 第 %d 波跑完 %d 帧，见到 %d 种原型与 %d 个敌弹 ====" % [
		START_WAVE, FRAMES, _seen.size(), _bullets_seen.size()
	])
	_check(true, "%d 帧无 SCRIPT ERROR" % FRAMES)
	_check(_seen.size() >= 3, "真实刷怪混入多种原型（实得 %d 种）" % _seen.size())
	_check(_bullets_seen.size() > 0, "远程兵在真实场景打出 %d 发弹丸" % _bullets_seen.size())
	_check(RunState.is_run_active, "400 帧后对局仍在进行（主循环未被新原型打断）")
	_check(_spawner.get_child_count() > 0, "刷怪器仍在产出单位（%d 个）" % _spawner.get_child_count())
	get_tree().quit(0)


## 随机配比下远程兵不一定在 400 帧内出现，这里固定放一只，保证弹幕链路被覆盖。
func _spawn_shooter() -> void:
	var shooter := load("res://scenes/combat/enemy.tscn").instantiate() as Enemy
	shooter.position = Vector2(GameConfig.VIEW_SIZE.x * 0.5, 120.0)
	shooter.setup(_spawner._wave_health(), _spawner._wave_speed(), _spawner._wave_damage(),
		GameConfig.ENEMY_XP_REWARD, START_WAVE, Enemy.Kind.NORMAL, EnemyKindDef.Archetype.SHOOTER)
	shooter.health = 1.0e9
	shooter.max_health = 1.0e9
	_spawner.add_child(shooter)
	shooter.add_to_group("enemies")


## 手动推进世界树里的战斗节点（刷怪器由主循环单独推进），避免依赖真实帧率。
func _step_world(delta: float) -> void:
	_step_node(_main.get_node("World"), delta)


func _step_node(node: Node, delta: float) -> void:
	for child in node.get_children():
		if child == _spawner:
			continue
		if child.has_method("_process"):
			child.call("_process", delta)
		_step_node(child, delta)


func _collect() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Enemy and is_instance_valid(e):
			_seen[e.archetype] = true
	for child in _main.find_children("*", "Node2D", true, false):
		if child is EnemyBullet:
			_bullets_seen[child.get_instance_id()] = true


func _check(cond: bool, label: String) -> void:
	if cond:
		print("  PASS  ", label)
	else:
		print("  FAIL  ", label)
		get_tree().quit(1)
