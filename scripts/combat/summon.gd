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

var _timer: float = 0.0
var _dead: bool = false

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
	_timer = maxf(0.0, _timer - delta)
	if _timer <= 0.0:
		var target := _nearest_enemy()
		if target != null:
			_attack(target)
			_timer = interval

func _attack(target: Node2D) -> void:
	if attack_type == AttackType.PROJECTILE:
		var bullet := PROJECTILE_SCENE.instantiate() as Projectile
		var dir := (target.position - position).normalized()
		var speed := GameConfig.BASE_PROJECTILE_SPEED
		bullet.position = position
		bullet.setup(dir, speed, damage, false, 0)
		get_parent().add_child(bullet)
	else:
		# 近身：直接结算一次伤害（先做无敌占位，后续接碰撞体）
		var enemy := target as Enemy
		if enemy != null:
			enemy.take_damage(damage)

func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	var max_dist := range * range
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var d := position.distance_squared_to(enemy.position)
		if d <= max_dist and d < best_dist:
			best_dist = d
			best = enemy
	return best

func _draw() -> void:
	var color := Color(0.4, 0.8, 1.0, 0.9)
	match category_tag():
		"summon":
			color = Color(0.5, 0.9, 0.5, 0.9)
		"spell":
			color = Color(1.0, 0.5, 0.5, 0.9)
		"physical":
			color = Color(0.5, 0.5, 1.0, 0.9)
	var r := 14.0
	draw_circle(Vector2.ZERO, r, color)
	draw_circle(Vector2.ZERO, r * 0.5, Color(1, 1, 1, 0.9))
	var bar_y := -r - 6.0
	var w := r * 2.0
	draw_rect(Rect2(-w * 0.5, bar_y, w, 4.0), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-w * 0.5, bar_y, w * clampf(health / maxf(max_health, 0.001), 0.0, 1.0), 4.0),
		Color(0.5, 1.0, 0.5))

## 供子类覆写返回标签，用于 _draw 配色；基类返回 "summon"。
func category_tag() -> String:
	return "summon"
