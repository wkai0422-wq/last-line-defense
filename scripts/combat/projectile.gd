class_name Projectile
extends Node2D
## 玩家子弹：直线向上飞行，命中敌人后结算伤害。
## 用 _draw 画占位图形，不依赖任何美术资源。

const HIT_RADIUS := 10.0

var velocity: Vector2 = Vector2.ZERO
var damage: float = 10.0
var is_crit: bool = false
var pierce_left: int = 0

var _hit_ids: Dictionary[int, bool] = {}
var _life: float = 3.0


func setup(dir: Vector2, speed: float, p_damage: float, p_crit: bool, p_pierce: int) -> void:
	velocity = dir.normalized() * speed
	damage = p_damage
	is_crit = p_crit
	pierce_left = p_pierce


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
		enemy.take_damage(damage)
		Sfx.play(&"hit")
		if is_crit:
			ScreenFx.flash()

		if pierce_left <= 0:
			queue_free()
			return
		pierce_left -= 1


func _draw() -> void:
	var color := Color(1.0, 0.92, 0.35) if is_crit else Color(0.55, 0.92, 1.0)
	draw_circle(Vector2.ZERO, GameConfig.BASE_PROJECTILE_RADIUS, color)
	draw_circle(Vector2.ZERO, GameConfig.BASE_PROJECTILE_RADIUS * 0.45, Color(1, 1, 1, 0.9))
