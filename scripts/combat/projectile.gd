class_name Projectile
extends Node2D
## 玩家子弹：直线向上飞行，命中敌人后结算伤害。
## 用 _draw 画占位图形，不依赖任何美术资源。

const HIT_RADIUS := 10.0

var velocity: Vector2 = Vector2.ZERO
var damage: float = 10.0
var is_crit: bool = false
var pierce_left: int = 0
var chain_left: int = 0

var _hit_ids: Dictionary[int, bool] = {}
var _life: float = 3.0


func setup(dir: Vector2, speed: float, p_damage: float, p_crit: bool, p_pierce: int,
		p_chain: int = 0) -> void:
	velocity = dir.normalized() * speed
	damage = p_damage
	is_crit = p_crit
	pierce_left = p_pierce
	chain_left = p_chain


func _process(delta: float) -> void:
	position += velocity * delta
	_life -= delta
	if _life <= 0.0 or position.y < -80.0:
		queue_free()
		return
	_check_hits()


func _check_hits() -> void:
	var enemies := get_tree().get_nodes_in_group("enemies")
	for node in enemies:
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var id := enemy.get_instance_id()
		if _hit_ids.has(id):
			continue
		if position.distance_to(enemy.position) > HIT_RADIUS + enemy.body_radius:
			continue

		_hit_ids[id] = true
		GameEvents.enemy_hit.emit(enemy.position, damage, is_crit)
		enemy.take_damage(damage, RunState.total_armor_pen())
		_apply_on_hit(enemy)
		Sfx.play(&"hit")
		if is_crit:
			ScreenFx.flash()

		if pierce_left <= 0:
			if not _chain_to(enemy):
				queue_free()
			return
		pierce_left -= 1


## 命中效果：减速与吸血。
func _apply_on_hit(enemy: Enemy) -> void:
	if RunState.total_slow_on_hit() > 0.0:
		enemy.apply_slow(RunState.total_slow_on_hit(), 2.0)
	var steal := damage * RunState.total_lifesteal()
	if steal > 0.0:
		var player := get_tree().get_first_node_in_group("player") as Player
		if player != null:
			player.heal(steal)


## 连锁弹射：命中后折向最近的未命中敌人，后续伤害递减。
func _chain_to(from_enemy: Enemy) -> bool:
	if chain_left <= 0:
		return false
	var next := _nearest_unhit(from_enemy.position)
	if next == null:
		return false
	chain_left -= 1
	damage *= 0.6
	var dir := (next.position - position).normalized()
	velocity = dir * velocity.length()
	position = from_enemy.position + dir * (from_enemy.body_radius + HIT_RADIUS)
	return true


func _nearest_unhit(origin: Vector2) -> Enemy:
	var best: Enemy = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or _hit_ids.has(enemy.get_instance_id()):
			continue
		var d := origin.distance_squared_to(enemy.position)
		if d < best_dist and d <= 320.0 * 320.0:
			best_dist = d
			best = enemy
	return best


func _draw() -> void:
	var color := Color(1.0, 0.92, 0.35) if is_crit else Color(0.55, 0.92, 1.0)
	draw_circle(Vector2.ZERO, GameConfig.BASE_PROJECTILE_RADIUS, color)
	draw_circle(Vector2.ZERO, GameConfig.BASE_PROJECTILE_RADIUS * 0.45, Color(1, 1, 1, 0.9))
