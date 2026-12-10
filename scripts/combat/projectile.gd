class_name Projectile
extends Node2D
## 玩家子弹：直线飞行，命中敌人后结算伤害。
## 支持穿透、连锁弹射、边界反弹、元素克制与射程限制。
## 用 _draw 画占位图形，不依赖任何美术资源。

const HIT_RADIUS := 10.0

var velocity: Vector2 = Vector2.ZERO
var damage: float = 10.0
var is_crit: bool = false
var pierce_left: int = 0
var chain_left: int = 0
var ricochet_left: int = 0
## 携带元素，命中时按克制表放大或衰减伤害。
var element_type: int = Element.Type.NONE

var _hit_ids: Dictionary[int, bool] = {}
var _life: float = 3.0
## 出生点与最大飞行距离：超出射程就消失，体现「不同角色射程不同」。
var _origin: Vector2 = Vector2.ZERO
var _max_distance: float = 900.0
var _travelled: float = 0.0


func setup(dir: Vector2, speed: float, p_damage: float, p_crit: bool, p_pierce: int,
		p_chain: int = 0, p_ricochet: int = 0,
		p_element: int = Element.Type.NONE, p_range: float = 900.0) -> void:
	velocity = dir.normalized() * speed
	damage = p_damage
	is_crit = p_crit
	pierce_left = p_pierce
	chain_left = p_chain
	ricochet_left = p_ricochet
	element_type = p_element
	_origin = position
	_max_distance = maxf(p_range, 60.0)


func _process(delta: float) -> void:
	var step := velocity * delta
	position += step
	_travelled += step.length()
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if _travelled >= _max_distance:
		# 射程耗尽：有反弹次数就在射程边缘折返，否则直接消失。
		if not _try_ricochet():
			queue_free()
			return
	_check_hits()
	queue_redraw()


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
		var mult := Element.multiplier(element_type, enemy.element())
		var final_damage := damage * mult * RunState.combo_damage_mult()
		GameEvents.enemy_hit.emit(enemy.position, final_damage, is_crit)
		CombatFx.hit(get_tree(), enemy.position, Element.color_of(element_type), is_crit)
		enemy.take_damage(final_damage, RunState.total_armor_pen())
		_apply_on_hit(enemy)
		Sfx.play(&"hit")
		# 贯穿战果：同一发子弹的有效命中数达到 2 时通知一次（A4）。
		if _hit_ids.size() >= 2:
			GameEvents.projectile_pierced.emit(_hit_ids.size(), enemy.position)
		if mult > 1.0:
			# 克制命中给一次元素色闪光，让玩家能感知到克制生效。
			ScreenFx.flash_color(Element.color_of(element_type))
		elif is_crit:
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


## 反弹：把飞行方向沿竖直轴翻转并回到射程内，伤害每次衰减 25%。
func _try_ricochet() -> bool:
	if ricochet_left <= 0:
		return false
	ricochet_left -= 1
	damage *= 0.75
	velocity.y = -velocity.y
	# 把位置拉回射程边界内侧，避免同一帧反复触发。
	var overflow := _travelled - _max_distance
	position -= velocity.normalized() * overflow
	_travelled = 0.0
	_origin = position
	_life = maxf(_life, 1.2)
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
	var base := Element.color_of(element_type)
	var color := base.lightened(0.32) if is_crit else base
	var r := GameConfig.BASE_PROJECTILE_RADIUS * (1.28 if is_crit else 1.0)
	var speed := velocity.length()
	if speed > 1.0:
		var back := -velocity / speed
		var trail_len := clampf(speed * 0.024, 14.0, 32.0)
		for i in 4:
			var t := float(i + 1) / 4.0
			draw_circle(back * trail_len * t, r * (1.0 - t * 0.65),
				Color(base.r, base.g, base.b, 0.44 * (1.0 - t * 0.72)))
	var bolt_tex := ArtAssets.vfx_proj_bolt()
	if bolt_tex != null:
		var ang := velocity.angle() if speed > 1.0 else -PI * 0.5
		var sz := r * 5.2
		draw_circle(Vector2.ZERO, r * 1.25, Color(color.r, color.g, color.b, 0.20))
		draw_set_transform(Vector2.ZERO, ang + PI * 0.5, Vector2.ONE)
		draw_texture_rect(bolt_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, color.lightened(0.22))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, r * 1.45, Color(color.r, color.g, color.b, 0.22))
		draw_circle(Vector2.ZERO, r, color)
		draw_circle(Vector2.ZERO, r * 0.48, Color(1, 1, 1, 0.94))
	if is_crit:
		draw_arc(Vector2.ZERO, r + 3.0, 0.0, TAU, 16, Color(1, 0.96, 0.75, 0.88), 1.6)
	# 有反弹次数时画一圈描边，方便肉眼确认反弹弹。
	if ricochet_left > 0:
		draw_arc(Vector2.ZERO, r + 4.5, 0.0, TAU, 16,
			Color(1, 1, 1, 0.7), 1.5)
