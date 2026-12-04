class_name Player
extends Node2D
## 玩家：固定在屏幕底部，不移动。自动瞄准最近的敌人开火。
## 属性全部读 RunState 的累计加成，玩家自身只保存当前生命。

signal died

var max_health: float = 100.0
var health: float = 100.0

var _fire_timer: float = 0.0
var _invuln: float = 0.0
var _recoil: float = 0.0
var _aim_angle: float = -PI * 0.5

const PROJECTILE_SCENE := preload("res://scenes/combat/projectile.tscn")


func _ready() -> void:
	add_to_group("player")
	position = Vector2(GameConfig.VIEW_SIZE.x * 0.5, GameConfig.PLAYER_ANCHOR_Y)
	RunState.stat_changed.connect(_refresh_max_health)
	_refresh_max_health()
	health = max_health
	GameEvents.player_health_changed.emit(health, max_health)


## 重开一局时把玩家状态清干净。
func reset() -> void:
	max_health = GameConfig.PLAYER_MAX_HEALTH + RunState.total_max_health_bonus()
	health = max_health
	_fire_timer = 0.0
	_invuln = 0.0
	_recoil = 0.0
	_aim_angle = -PI * 0.5
	position = Vector2(GameConfig.VIEW_SIZE.x * 0.5, GameConfig.PLAYER_ANCHOR_Y)
	show()
	GameEvents.player_health_changed.emit(health, max_health)
	queue_redraw()


func _refresh_max_health() -> void:
	var new_max := GameConfig.PLAYER_MAX_HEALTH + RunState.total_max_health_bonus()
	if not is_equal_approx(new_max, max_health):
		var delta := new_max - max_health
		max_health = new_max
		if delta > 0.0:
			health = minf(max_health, health + delta)
		health = minf(health, max_health)
		GameEvents.player_health_changed.emit(health, max_health)


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	# 受击无敌帧：避免多只怪同帧叠加导致秒杀（原 0.15s 只用于闪烁，未真正生效）
	if _invuln > 0.0:
		return
	var reduced := amount * (1.0 - RunState.total_damage_reduction())
	# 角色天赋的受伤倍率（铁壁「所受伤害 ×1.25」这类负面代价）在这里生效。
	reduced *= RunState.total_damage_taken_mult()
	health = maxf(0.0, health - reduced)
	_invuln = GameConfig.PLAYER_HIT_INVULN
	GameEvents.player_hit.emit(reduced)
	GameEvents.player_health_changed.emit(health, max_health)
	Sfx.play(&"hurt")
	ScreenFx.shake(GameConfig.SHAKE_HURT)
	queue_redraw()
	if health <= 0.0:
		died.emit()


func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	GameEvents.player_health_changed.emit(health, max_health)


func _process(delta: float) -> void:
	if not RunState.is_run_active or health <= 0.0:
		return

	if RunState.total_regen() > 0.0:
		heal(RunState.total_regen() * delta)

	_invuln = maxf(0.0, _invuln - delta)
	_recoil = maxf(0.0, _recoil - delta * 6.0)

	var target := _nearest_enemy()
	if target != null:
		_aim_angle = (target.position - position).angle()
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = GameConfig.BASE_FIRE_INTERVAL / maxf(RunState.total_fire_rate_mult(), 0.05)
			_fire_at(target)
	queue_redraw()


func _nearest_enemy() -> Enemy:
	var max_range := GameConfig.BASE_FIRE_RANGE * RunState.total_fire_range_mult()
	var max_dist := max_range * max_range
	var best: Enemy = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		if enemy.position.y > position.y:
			continue
		var d := position.distance_squared_to(enemy.position)
		if d <= max_dist and d < best_dist:
			best_dist = d
			best = enemy
	return best


func _fire_at(target: Enemy) -> void:
	var count := maxi(1, RunState.total_projectile_count())
	var speed := GameConfig.BASE_PROJECTILE_SPEED * RunState.total_projectile_speed_mult()
	var base_dir := (target.position - position).normalized()
	# 散射：弹道越多基础张角越大，再叠加装备/羁绊提供的额外散射。
	var spread := deg_to_rad(GameConfig.SPREAD_PER_EXTRA_BULLET) + RunState.total_spread() / float(maxi(count - 1, 1))
	var fire_range := GameConfig.BASE_FIRE_RANGE * RunState.total_fire_range_mult()
	var ricochet := RunState.total_ricochet()
	for i in count:
		var offset := (float(i) - (count - 1) * 0.5) * spread
		var dir := base_dir.rotated(offset)
		var crit := randf() < RunState.total_crit_chance()
		var dmg := GameConfig.BASE_WEAPON_DAMAGE * RunState.total_damage_mult()
		if crit:
			dmg *= RunState.crit_mult * (1.0 + RunState.equip_crit_damage) + RunState.total_crit_damage_bonus()
		var bullet := PROJECTILE_SCENE.instantiate() as Projectile
		bullet.position = position + Vector2(0, -GameConfig.PLAYER_RADIUS * 0.8)
		bullet.setup(dir, speed, dmg, crit, RunState.total_pierce(), RunState.total_chain(),
			ricochet, RunState.character_element, fire_range)
		get_parent().add_child(bullet)
	_recoil = 1.0
	Sfx.play(&"fire")


func _draw() -> void:
	var r := GameConfig.PLAYER_RADIUS
	# 光环
	draw_circle(Vector2.ZERO, r + 8.0, Color(0.35, 0.75, 1.0, 0.14))
	# 底座
	draw_circle(Vector2.ZERO, r, Color(0.28, 0.52, 0.92))
	draw_circle(Vector2.ZERO, r * 0.72, Color(0.42, 0.68, 1.0))
	# 炮口（朝向最近敌人）
	var muzzle := Vector2.RIGHT.rotated(_aim_angle) * (r + 6.0 - _recoil * 4.0)
	draw_line(Vector2.ZERO, muzzle, Color(0.92, 0.96, 1.0), 9.0)
	draw_circle(muzzle, 5.0, Color(1.0, 0.95, 0.6))
	# 受击闪烁
	if _invuln > 0.0:
		draw_circle(Vector2.ZERO, r + 4.0, Color(1, 0.35, 0.35, 0.35))
