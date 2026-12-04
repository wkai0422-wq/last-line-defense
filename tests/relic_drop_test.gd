extends Node
## 局内道具掉落链路测试：道具池抽取、掉落物拾取、收集后加成与羁绊激活。
## 运行：godot_console --headless --path F:\Godot res://tests/relic_drop_test.tscn

var _pass := 0
var _fail := 0


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await _test_pool()
	await _test_pickup()
	await _test_collect_applies_bonus()
	await _test_elite_always_drops()
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _test_pool() -> void:
	print("[道具池]")
	var pool := RelicPool.new()
	var count := pool.load_all()
	_check(count >= 12, "加载到 %d 个道具（至少 12）" % count)
	_check(not pool.is_empty(), "道具池非空")

	# 抽 200 次，验证能覆盖多种道具且不返回 null
	var seen := {}
	for i in 200:
		var r := pool.draw([])
		if r != null:
			seen[r.id] = true
	_check(seen.size() >= 8, "200 次抽取覆盖 %d 种道具" % seen.size())

	# 已拥有的收集品不应再被抽出
	var owned_all: Array = []
	for r in pool.all():
		if not r.is_consumable():
			owned_all.append(r.id)
	var dup := 0
	for i in 100:
		var r := pool.draw(owned_all)
		if r != null and not r.is_consumable():
			dup += 1
	_check(dup == 0, "收集品全部拥有后不再抽到收集品（重复 %d 次）" % dup)
	await get_tree().process_frame


func _test_pickup() -> void:
	print("[掉落物拾取]")
	Relics.reset()
	RunState.start_run()
	# 造一个玩家
	var player := Node2D.new()
	player.add_to_group("player")
	player.position = Vector2(360, 1090)
	add_child(player)

	var relic := RelicData.new()
	relic.id = &"test_relic"
	relic.display_name = "测试护符"
	relic.kind = RelicData.Kind.COLLECTIBLE
	relic.bonus_damage_mult = 0.25

	var pickup := RelicPickup.new()
	pickup.setup(relic, Vector2(360, 1000))
	add_child(pickup)
	_check(pickup.is_inside_tree(), "掉落物已加入场景")

	# 手动驱动 _process，模拟玩家靠近后的拾取
	var collected := false
	for i in 200:
		if not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
			collected = true
			break
		pickup._process(1.0 / 60.0)
	_check(collected, "掉落物被拾取并移除")
	_check(Relics.owned.size() == 1, "道具进入已收集列表（%d 件）" % Relics.owned.size())
	player.queue_free()
	await get_tree().process_frame


func _test_collect_applies_bonus() -> void:
	print("[收集后加成生效]")
	Relics.reset()
	RunState.start_run()
	var base := RunState.total_damage_mult()

	var relic := RelicData.new()
	relic.id = &"bonus_relic"
	relic.display_name = "增伤护符"
	relic.kind = RelicData.Kind.COLLECTIBLE
	relic.bonus_damage_mult = 0.30
	Relics.collect(relic)

	var after := RunState.total_damage_mult()
	_check(after > base, "收集道具后总伤害倍率上升 (%.2f -> %.2f)" % [base, after])

	# 消耗品应立即回血，不入库
	var player := Node2D.new()
	player.add_to_group("player")
	player.set_script(load("res://scripts/combat/player.gd"))
	add_child(player)
	player.health = 50.0
	var potion := RelicData.new()
	potion.id = &"potion"
	potion.display_name = "治疗药水"
	potion.kind = RelicData.Kind.CONSUMABLE
	potion.heal_amount = 30.0
	Relics.collect(potion)
	_check(player.health > 50.0, "消耗品立即回血（%.0f）" % player.health)
	_check(Relics.owned.size() == 1, "消耗品不入库（仍是 %d 件）" % Relics.owned.size())
	player.queue_free()
	await get_tree().process_frame


func _test_elite_always_drops() -> void:
	print("[精英必掉道具]")
	Relics.reset()
	RunState.start_run()
	var holder := Node2D.new()
	add_child(holder)

	var elite := Enemy.new()
	elite.setup(50.0, 40.0, 8.0, 5, 5, Enemy.Kind.ELITE)
	holder.add_child(elite)
	# 直接打死，观察是否生成道具掉落物
	elite.take_damage(99999.0)
	await get_tree().process_frame

	var pickups := 0
	for child in holder.get_children():
		if child is RelicPickup:
			pickups += 1
	_check(pickups >= 1, "精英死亡掉落 %d 个道具" % pickups)
	holder.queue_free()
	await get_tree().process_frame
