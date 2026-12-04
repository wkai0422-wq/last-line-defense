extends Node
## 受击链路测试：验证怪物接触玩家时能否正确扣血。
## 运行：godot_console --headless --path F:\Godot res://tests/damage_test.tscn

var _pass := 0
var _fail := 0


func _ready() -> void:
	var world := Node2D.new()
	add_child(world)
	var player: Node2D = load("res://scenes/actors/player.tscn").instantiate()
	world.add_child(player)
	await get_tree().process_frame

	await _test_direct_damage(player)
	await _test_contact_damage(world, player)
	await _test_touch_cooldown(world, player)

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


func _test_direct_damage(player: Player) -> void:
	print("[直接扣血]")
	RunState.start_run()
	player.reset()
	await get_tree().process_frame
	var before: float = player.health
	player.take_damage(10.0)
	_check(is_equal_approx(player.health, before - 10.0),
		"take_damage(10) 让生命 %.0f → %.0f" % [before, player.health])


func _test_contact_damage(world: Node2D, player: Player) -> void:
	print("[怪物接触扣血]")
	RunState.start_run()
	player.reset()
	await get_tree().process_frame
	var enemy: Enemy = load("res://scenes/combat/enemy.tscn").instantiate()
	world.add_child(enemy)
	# 直接叠在玩家身上，speed=0 保证不移动
	enemy.setup(100.0, 0.0, 8.0, 1, 1)
	enemy.position = player.position
	enemy.add_to_group("enemies")
	var before: float = player.health
	await get_tree().create_timer(0.3).timeout
	_check(player.health < before,
		"重叠 0.3s 后玩家掉血 %.0f → %.0f" % [before, player.health])
	if is_instance_valid(enemy):
		enemy.queue_free()


func _test_touch_cooldown(world: Node2D, player: Player) -> void:
	print("[接触冷却]")
	RunState.start_run()
	player.reset()
	await get_tree().process_frame
	var enemy: Enemy = load("res://scenes/combat/enemy.tscn").instantiate()
	world.add_child(enemy)
	enemy.setup(9999.0, 0.0, 1.0, 1, 1)
	enemy.position = player.position
	enemy.add_to_group("enemies")
	var before: float = player.health
	# 冷却 0.8s，1 秒内最多 2 次
	await get_tree().create_timer(1.0).timeout
	var lost: float = before - player.health
	_check(lost > 0.0 and lost <= 4.0,
		"1 秒内受到 %.0f 点伤害（冷却生效，应 ≤ 4）" % lost)
	if is_instance_valid(enemy):
		enemy.queue_free()
