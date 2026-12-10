class_name SkillRunner
extends Node2D
## 技能运行时：把 Skills 里已学的技能翻译成战斗行为。
##
## 设计约束：玩家不移动、不做操作，所以所有技能都必须自动施放。
## - is_passive = true 的技能：不产生实体，效果走 RunState 的 skill_* 层（练体等）
## - AURA：挂一个常驻 Aura 子节点，跟着玩家走
## - SUMMON：在玩家周围生成 Summon，数量由 summon_count 决定
## - SPELL / PHYSICAL / SINGLE：冷却到点对最近的敌人发射投射物
## - AOE：冷却到点对敌人最密集处造成一次范围伤害

signal summon_spawned(summon: Summon)

const AURA_SCRIPT := preload("res://scripts/combat/aura.gd")
const SUMMON_SCRIPT := preload("res://scripts/combat/summon.gd")
const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")

## skill_id -> 冷却剩余
var _cooldowns: Dictionary = {}
## skill_id -> 已挂载的实体节点（光环/召唤物），用于等级变化后刷新
var _bodies: Dictionary = {}
## skill_id -> 已生成的召唤物数量
var _summon_counts: Dictionary = {}

var _player: Node2D = null


func _ready() -> void:
	add_to_group("skill_runner")
	_player = get_parent() as Node2D
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if Skills.skill_learned.connect(_on_skill_changed) != OK:
		push_warning("SkillRunner 无法连接 skill_learned")
	Skills.skill_upgraded.connect(_on_skill_changed)


## 重置：清空所有冷却与已挂载实体（新一局开始时调用）。
func reset() -> void:
	_cooldowns.clear()
	# 召唤物记录在 _summon_counts 里而不是 _bodies，必须单独清理，
	# 否则新一局开始时会残留上一局的召唤物（它们不会随场景重载消失）。
	for id in _summon_counts.keys():
		for s in _summon_counts[id]:
			if is_instance_valid(s):
				s.queue_free()
	_summon_counts.clear()
	for id in _bodies.keys():
		var node: Node = _bodies[id]
		if is_instance_valid(node):
			node.queue_free()
	_bodies.clear()


func _on_skill_changed(skill_id: StringName, _level: int) -> void:
	# 学过新技能或升级：光环/召唤物需要重建以吃到新数值
	_rebuild_persistent(skill_id)


## 为光环与召唤物这类常驻技能重建实体。
func _rebuild_persistent(skill_id: StringName) -> void:
	var skill := Skills.get_skill(skill_id)
	if skill == null or skill.is_passive:
		return
	if skill.category == SkillData.Category.AURA:
		var old: Node = _bodies.get(skill_id)
		if is_instance_valid(old):
			old.queue_free()
		var aura := AURA_SCRIPT.new() as Aura
		var lv := Skills.level_of(skill_id)
		var aura_r := maxf(60.0, skill.aura_radius_per_level * lv) * RunState.talent_aura_radius_mult
		var aura_dmg := maxf(1.0, skill.aura_damage_per_level * lv) * RunState.talent_skill_damage_mult
		aura.skill_id = skill_id
		aura.setup(aura_r, aura_dmg, 0.5)
		aura.name = "Aura_%s" % String(skill_id)
		add_child(aura)
		_bodies[skill_id] = aura
	elif skill.category == SkillData.Category.SUMMON:
		_refresh_summons(skill_id, skill)


## 召唤物数量按 summon_count 与已学等级决定，多出来的复用已有的。
func _refresh_summons(skill_id: StringName, skill: SkillData) -> void:
	var lv := Skills.level_of(skill_id)
	var want := maxi(1, skill.summon_count)
	var list: Array = _summon_counts.get(skill_id, [])
	# 清理已死节点
	var alive: Array = []
	for s in list:
		if is_instance_valid(s) and not (s as Summon)._dead:
			alive.append(s)
	list = alive

	var dmg := maxf(1.0, skill.summon_damage_per_level * lv) * RunState.talent_skill_damage_mult
	var hp := maxf(20.0, skill.summon_health_per_level * lv)
	while list.size() < want:
		var s := SUMMON_SCRIPT.new() as Summon
		s.skill_id = skill_id
		s.setup(dmg, 0.9, GameConfig.BASE_FIRE_RANGE, hp)
		# 在玩家周围摆开，避免与玩家圆形重叠
		var idx := list.size()
		var angle := -PI * 0.5 + float(idx - (want - 1) * 0.5) * 0.55
		s.position = Vector2(cos(angle), sin(angle)) * 82.0 + Vector2(0.0, 26.0)
		s.name = "Summon_%s_%d" % [String(skill_id), idx]
		add_child(s)
		list.append(s)
		summon_spawned.emit(s)
	# 数量调整：多的移除
	while list.size() > want:
		var extra: Summon = list.pop_back()
		if is_instance_valid(extra):
			extra.queue_free()
	_summon_counts[skill_id] = list
	for s in list:
		(s as Summon).damage = dmg
		(s as Summon).max_health = hp


func _process(delta: float) -> void:
	if not RunState.is_run_active:
		return
	if _player == null or not is_instance_valid(_player):
		return
	for id in Skills.learned.keys():
		var skill := Skills.get_skill(id)
		if skill == null or skill.is_passive:
			continue
		if skill.category == SkillData.Category.AURA or skill.category == SkillData.Category.SUMMON:
			continue
		var cd := float(_cooldowns.get(id, 0.0)) - delta
		if cd > 0.0:
			_cooldowns[id] = cd
			continue
		var interval := _cast_interval(skill, int(Skills.learned[id]))
		if _cast(skill, int(Skills.learned[id])):
			_cooldowns[id] = interval
		else:
			# 没有目标时短轮询，避免冷却空转
			_cooldowns[id] = 0.1


## 主动技能的施放间隔：优先取 SkillData.cooldown，缺省按类别给。
func _cast_interval(skill: SkillData, _lv: int) -> float:
	if skill.cooldown > 0.0:
		return skill.cooldown
	match skill.category:
		SkillData.Category.AOE:
			return 3.0
		SkillData.Category.SINGLE:
			return 1.4
		SkillData.Category.SPELL:
			return 1.2
		SkillData.Category.PHYSICAL:
			return 1.0
	return 1.5


## 施放一次；返回是否真的产生了效果（用于决定是否进冷却）。
func _cast(skill: SkillData, lv: int) -> bool:
	var dmg := skill.damage_per_level * lv
	if skill.category == SkillData.Category.AOE:
		return _cast_aoe(skill, lv, dmg)
	var target := _nearest_enemy()
	if target == null:
		return false
	return _fire_at(target, dmg, skill)


func _fire_at(target: Node2D, dmg: float, skill: SkillData) -> bool:
	var world := _world_node()
	if world == null:
		return false
	var bullet := PROJECTILE_SCENE.instantiate() as Projectile
	if bullet == null:
		return false
	var origin := _player.global_position if _player.is_inside_tree() else _player.position
	var target_pos := target.global_position if target.is_inside_tree() else target.position
	bullet.position = world.to_local(origin) if world is Node2D and world.is_inside_tree() else origin
	var dir := (target_pos - origin).normalized()
	var speed := GameConfig.BASE_PROJECTILE_SPEED
	# 物理类子弹更慢更粗，法术更快，视觉上可区分
	if skill.category == SkillData.Category.PHYSICAL:
		speed *= 0.8
	elif skill.category == SkillData.Category.SPELL:
		speed *= 1.15
	var scaled := dmg * RunState.total_damage_mult() * RunState.talent_skill_damage_mult
	var elem := _skill_element(skill)
	bullet.setup(dir, speed, scaled, false, 0, 0, 0, elem)
	world.add_child(bullet)
	if skill.id in [&"spell_lightning", &"spell_void_ray", &"spell_meteor",
			&"single_judgement", &"single_assassinate", &"single_pierce_shot"]:
		var col := Element.color_of(elem) if elem != Element.Type.NONE else _category_color(skill)
		SkillVfx.spawn(world, skill.id, bullet.position,
			world.to_local(target_pos) if world is Node2D and world.is_inside_tree() else target_pos, col)
	return true


## 群体技能：找敌人最密集的位置，对半径内所有敌人结算一次伤害。
func _cast_aoe(skill: SkillData, _lv: int, dmg: float) -> bool:
	var enemies := get_tree().get_nodes_in_group("enemies")
	if enemies.is_empty():
		return false
	var center: Vector2 = (enemies[0] as Node2D).position
	var best_count := -1
	for a in enemies:
		var na := a as Node2D
		if na == null:
			continue
		var count := 0
		for b in enemies:
			var nb := b as Node2D
			if nb != null and na.position.distance_to(nb.position) <= 140.0:
				count += 1
		if count > best_count:
			best_count = count
			center = na.position
	var radius := 150.0
	var scaled := dmg * RunState.total_damage_mult() * RunState.talent_skill_damage_mult
	for node in enemies:
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		if enemy.position.distance_to(center) <= radius:
			enemy.take_damage(scaled)
	_spawn_burst(center, radius, skill)
	return true


## 群体技能的地面爆点表现（短暂存在的圆环，自毁）；纯表现，伤害已在 _cast_aoe 结算。
func _spawn_burst(center: Vector2, radius: float, skill: SkillData) -> void:
	var world := _world_node()
	if world == null:
		return
	var origin := _player.global_position if _player.is_inside_tree() else _player.position
	if skill.id in [&"aoe_meteor_rain", &"aoe_blade_storm", &"aoe_poison_cloud", &"aoe_shockwave"]:
		SkillVfx.spawn(world, skill.id, origin, center, _category_color(skill), radius)
		return
	var burst := BurstFx.new()
	burst.setup(radius, _category_color(skill))
	burst.position = center
	world.add_child(burst)


func _world_node() -> Node:
	if _player != null and _player.get_parent() != null:
		return _player.get_parent()
	return get_parent()


func _skill_element(skill: SkillData) -> int:
	if skill.tags.has("fire"):
		return Element.Type.FIRE
	if skill.tags.has("ice"):
		return Element.Type.ICE
	if skill.tags.has("lightning"):
		return Element.Type.LIGHTNING
	if skill.tags.has("void"):
		return Element.Type.VOID
	if skill.tags.has("holy"):
		return Element.Type.HOLY
	if skill.tags.has("poison"):
		return Element.Type.POISON
	if skill.tags.has("dark"):
		return Element.Type.DARK
	if skill.tags.has("physical"):
		return Element.Type.PHYSICAL
	return Element.Type.NONE


func _category_color(skill: SkillData) -> Color:
	match skill.category:
		SkillData.Category.AOE:
			return Color(1.0, 0.55, 0.25)
		SkillData.Category.SPELL:
			return Color(0.55, 0.45, 1.0)
		SkillData.Category.PHYSICAL:
			return Color(0.9, 0.9, 0.95)
		SkillData.Category.SINGLE:
			return Color(1.0, 0.85, 0.3)
	return Color(0.8, 0.9, 1.0)


func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	var max_range := GameConfig.BASE_FIRE_RANGE * RunState.total_fire_range_mult()
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var d := _player.position.distance_squared_to(enemy.position)
		if d <= max_range * max_range and d < best_dist:
			best_dist = d
			best = enemy
	return best
