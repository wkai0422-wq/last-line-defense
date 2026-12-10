extends Node
## 召唤物与光环集成验收：验证这两类技能真的会在场上生成实体并造成伤害。
## 运行：godot_console --headless --path F:\Godot res://tests/summon_aura_test.tscn
##
## 背景：SkillRunner 负责把已学技能翻译成战斗实体，此前只有单元测试覆盖数据层，
## 没有验证「学了召唤/光环技能后，场上是否真的多出东西、是否真的打到怪」。

var _pass := 0
var _fail := 0
var _world: Node2D = null
var _player: Node2D = null
var _runner: SkillRunner = null

## 场景引用统一用 preload，避免 headless 首帧 load() 拿到未导入的空 PackedScene
## （会报 "Failed to instantiate scene state of "", node count is 0"）。
const PLAYER_SCENE := preload("res://scenes/actors/player.tscn")
const ENEMY_SCENE := preload("res://scenes/combat/enemy.tscn")


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_build_world()
	await _test_aura_spawns()
	await _test_aura_damages_enemy()
	await _test_summon_spawns()
	await _test_summon_shoots()
	await _test_spell_hits_enemy()
	await _test_reset_clears()
	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


## 手搭一个最小战场：World -> Player(SkillRunner) + 敌人挂载点。
func _build_world() -> void:
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)
	_player = PLAYER_SCENE.instantiate()
	_player.name = "Player"
	_world.add_child(_player)
	_runner = SkillRunner.new()
	_runner.name = "SkillRunner"
	_player.add_child(_runner)
	RunState.start_run()
	Skills.reset()


func _find_children_of_type(node: Node, cls: String) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child.get_class() == cls or child.name.begins_with(cls):
			out.append(child)
		out.append_array(_find_children_of_type(child, cls))
	return out


func _test_aura_spawns() -> void:
	print("[光环技能生成实体]")
	RunState.start_run()
	Skills.reset()
	_runner.reset()
	await get_tree().process_frame

	var aura_skills: Array = []
	for skill in Skills.pool.all() if Skills.pool != null else []:
		if skill.category == SkillData.Category.AURA:
			aura_skills.append(skill)
	_check(aura_skills.size() >= 2, "技能池里有 %d 个光环技能" % aura_skills.size())
	if aura_skills.is_empty():
		return

	var before := _count_auras()
	Skills.learn(aura_skills[0])
	await get_tree().process_frame
	var after := _count_auras()
	_check(after > before, "学光环后场上光环数 %d → %d" % [before, after])


func _count_auras() -> int:
	var n := 0
	for child in _runner.get_children():
		if child is Aura:
			n += 1
	return n


func _test_aura_damages_enemy() -> void:
	print("[光环对范围内敌人造成伤害]")
	# 造一只贴在玩家身边的怪，看光环是否扣它血
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	_world.add_child(enemy)
	enemy.setup(9999.0, 0.0, 0.0, 1, 1)
	enemy.position = _player.position + Vector2(0, -40)
	enemy.add_to_group("enemies")
	var before := enemy.health

	# 驱动若干帧让光环结算
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1200:
		await get_tree().process_frame

	var lost := before - enemy.health
	_check(lost > 0.0, "光环在 1.2s 内对近身敌人造成 %.0f 伤害" % lost)
	if is_instance_valid(enemy):
		enemy.queue_free()
	await get_tree().process_frame


func _test_summon_spawns() -> void:
	print("[召唤技能生成召唤物]")
	RunState.start_run()
	Skills.reset()
	_runner.reset()
	await get_tree().process_frame

	var summon_skills: Array = []
	if Skills.pool != null:
		for skill in Skills.pool.all():
			if skill.category == SkillData.Category.SUMMON:
				summon_skills.append(skill)
	_check(summon_skills.size() >= 2, "技能池里有 %d 个召唤技能" % summon_skills.size())
	if summon_skills.is_empty():
		return

	var before := _count_summons()
	Skills.learn(summon_skills[0])
	await get_tree().process_frame
	var after := _count_summons()
	_check(after > before, "学召唤后场上召唤物数 %d → %d" % [before, after])
	_check(after >= 1, "召唤物至少 1 个")


func _count_summons() -> int:
	var n := 0
	for child in _runner.get_children():
		if child is Summon:
			n += 1
	return n


func _test_summon_shoots() -> void:
	print("[召唤物会攻击敌人]")
	# 场上已有召唤物（上一条测试留下的），放一只远处的怪
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	_world.add_child(enemy)
	enemy.setup(9999.0, 0.0, 0.0, 1, 1)
	enemy.position = _player.position + Vector2(0, -420)
	enemy.add_to_group("enemies")
	var before := enemy.health

	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame

	var lost := before - enemy.health
	_check(lost > 0.0, "召唤物在 2.5s 内对远处敌人造成 %.0f 伤害" % lost)
	if is_instance_valid(enemy):
		enemy.queue_free()
	await get_tree().process_frame


func _test_spell_hits_enemy() -> void:
	print("[主动法术技能从玩家位置命中敌人]")
	RunState.start_run()
	Skills.reset()
	_runner.reset()
	await get_tree().process_frame

	var spell_skill: SkillData = null
	if Skills.pool != null:
		for skill in Skills.pool.all():
			if skill.category == SkillData.Category.SPELL and not skill.is_passive:
				spell_skill = skill
				break
	_check(spell_skill != null, "技能池里有主动法术技能")
	if spell_skill == null:
		return

	Skills.learn(spell_skill)
	var enemy: Enemy = ENEMY_SCENE.instantiate()
	_world.add_child(enemy)
	enemy.setup(9999.0, 0.0, 0.0, 1, 1)
	enemy.position = _player.position + Vector2(0, -240)
	enemy.add_to_group("enemies")
	var before := enemy.health

	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000 and is_instance_valid(enemy) and enemy.health >= before:
		await get_tree().process_frame

	_check(is_instance_valid(enemy) and enemy.health < before,
		"主动法术弹道在世界坐标命中前方敌人（%.1f -> %.1f）" % [before, enemy.health])
	if is_instance_valid(enemy):
		enemy.queue_free()
	await get_tree().process_frame


func _test_reset_clears() -> void:
	print("[reset 清空常驻实体]")
	_runner.reset()
	# queue_free 要到帧末才真正移除节点，这里多等几帧再数。
	for i in 4:
		await get_tree().process_frame
	_check(_count_auras() == 0 and _count_summons() == 0,
		"reset 后光环 %d 个、召唤物 %d 个" % [_count_auras(), _count_summons()])
