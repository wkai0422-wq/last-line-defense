class_name Summon
extends Node2D
## 召唤物基类（最小可用版）：按间隔锁定最近敌人并发射投射物，或近身攻击。
## 视觉先用程序化圆形占位，不同类别用不同颜色区分；不依赖外部美术资源。

signal died

enum AttackType { PROJECTILE, MELEE }

var max_health: float = 100.0
var health: float = 100.0
var damage: float = 10.0
var interval: float = 1.0
var range: float = 900.0
var attack_type: int = AttackType.PROJECTILE
var team: int = 1  # 1 = 玩家阵营，-1 = 敌方

var skill_id: StringName = &""
var _timer: float = 0.0
var _dead: bool = false
var _aim_angle: float = -PI * 0.5
var _recoil: float = 0.0
var _bob: float = 0.0

const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")

## p_damage, p_interval(秒), p_range(像素), p_health(生命)
func setup(p_damage: float, p_interval: float, p_range: float, p_health: float) -> void:
	damage = p_damage
	interval = maxf(p_interval, 0.1)
	range = p_range
	max_health = p_health
	health = p_health
	add_to_group("summons")

func take_damage(amount: float) -> void:
	if _dead or health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	queue_redraw()
	if health <= 0.0:
		_die()

func _die() -> void:
	if _dead:
		return
	_dead = true
	died.emit()
	queue_free()

func _process(delta: float) -> void:
	if _dead:
		return
	_bob = fmod(_bob + delta * 3.2, TAU)
	_recoil = maxf(0.0, _recoil - delta * 6.0)
	_timer = maxf(0.0, _timer - delta)
	var target := _nearest_enemy()
	if target != null:
		var origin := global_position if is_inside_tree() else position
		var target_pos := target.global_position if target.is_inside_tree() else target.position
		_aim_angle = (target_pos - origin).angle()
		if _timer <= 0.0:
			_attack(target)
			_timer = interval
	queue_redraw()

func _attack(target: Node2D) -> void:
	var origin := global_position if is_inside_tree() else position
	var target_pos := target.global_position if target.is_inside_tree() else target.position
	_aim_angle = (target_pos - origin).angle()
	_recoil = 1.0
	if attack_type == AttackType.PROJECTILE:
		var world := _world_parent()
		var bullet := PROJECTILE_SCENE.instantiate() as Projectile
		var dir := (target_pos - origin).normalized()
		var speed := GameConfig.BASE_PROJECTILE_SPEED
		bullet.position = world.to_local(origin) if world is Node2D and world.is_inside_tree() else origin
		bullet.setup(dir, speed, damage, false, 0)
		world.add_child(bullet)
	else:
		# 近身：直接结算一次伤害（先做无敌占位，后续接碰撞体）
		var enemy := target as Enemy
		if enemy != null:
			enemy.take_damage(damage)

func _world_parent() -> Node:
	var cur := get_parent()
	while cur != null:
		if cur.name == "World":
			return cur
		cur = cur.get_parent()
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.get_parent() != null:
		return player.get_parent()
	return get_parent()

func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	var max_dist := range * range
	var origin := global_position if is_inside_tree() else position
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var enemy_pos := enemy.global_position if enemy.is_inside_tree() else enemy.position
		var d := origin.distance_squared_to(enemy_pos)
		if d <= max_dist and d < best_dist:
			best_dist = d
			best = enemy
	return best

func _draw() -> void:
	var color := Color(0.42, 0.84, 1.0, 0.95)
	match String(skill_id):
		"summon_wolf":
			color = Color(0.45, 0.92, 0.65, 0.95)
		"summon_spirit":
			color = Color(0.76, 0.52, 1.0, 0.95)
		"summon_legion":
			color = Color(0.86, 0.42, 0.55, 0.95)
		"summon_arrow_tower":
			color = Color(0.45, 0.82, 1.0, 0.95)
		_:
			match category_tag():
				"summon":
					color = Color(0.45, 0.92, 0.58, 0.95)
				"spell":
					color = Color(0.86, 0.55, 1.0, 0.95)
				"physical":
					color = Color(0.55, 0.78, 1.0, 0.95)
	var r := 20.0
	draw_set_transform(Vector2(0, r * 0.78), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, r * 1.15, Color(0, 0, 0, 0.46))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var tex := ArtAssets.summon_sprite(skill_id)
	if tex != null:
		var circle_tex := ArtAssets.vfx_magic_circle()
		if circle_tex != null:
			var csz := r * 3.1
			draw_set_transform(Vector2.ZERO, _bob * 0.35, Vector2.ONE)
			draw_texture_rect(circle_tex, Rect2(-csz * 0.5, -csz * 0.5, csz, csz), false,
				Color(color.r, color.g, color.b, 0.36))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var dir := Vector2.RIGHT.rotated(_aim_angle)
		var off := -dir * (_recoil * 4.0)
		if skill_id == &"summon_spirit":
			off.y += sin(_bob) * 4.0
		var sz := r * (3.7 if skill_id == &"summon_arrow_tower" else 3.55)
		var rot := 0.0 if skill_id == &"summon_spirit" else (_aim_angle + PI * 0.5)
		draw_set_transform(off, rot, Vector2.ONE)
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _recoil > 0.45:
			draw_circle(dir * (r * 1.35), 6.0 * _recoil, Color(1.0, 0.96, 0.78, 0.9))
	else:
		DrawKit.glow_circle(self, Vector2.ZERO, r, color, 1.55, 0.18)
		DrawKit.circle_ol(self, Vector2.ZERO, r, color, 2.5)
		draw_circle(Vector2(-r * 0.18, -r * 0.2), r * 0.55, color.lightened(0.32))
		draw_circle(Vector2.ZERO, r * 0.32, Color(1, 1, 1, 0.92))
	if health < max_health - 0.1:
		var bar_y := -r * 1.4 - 8.0
		var w := r * 2.0
		draw_rect(Rect2(-w * 0.5 - 1.0, bar_y - 1.0, w + 2.0, 6.0), Color(0.02, 0.03, 0.06, 0.85))
		draw_rect(Rect2(-w * 0.5, bar_y, w * clampf(health / maxf(max_health, 0.001), 0.0, 1.0), 4.0),
			Color(0.45, 0.95, 0.58))

## 供子类覆写返回标签，用于 _draw 配色；基类返回 "summon"。
func category_tag() -> String:
	return "summon"
