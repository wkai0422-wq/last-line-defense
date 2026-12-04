class_name Enemy
extends Node2D
## 敌人：从屏幕上方垂直向下推进，撞到玩家扣血。
## 普通、快速、精英和 Boss 敌人都用 _draw 绘制，血条在头顶。

enum Kind { NORMAL, ELITE, BOSS, FAST }

var kind: int = Kind.NORMAL
var max_health: float = 18.0
var health: float = 18.0
var speed: float = 52.0
var touch_damage: float = 8.0
var xp_reward: int = 1
var gold_reward: int = GameConfig.GOLD_NORMAL
var body_radius: float = 26.0
var wave_index: int = 1

var _touch_timer: float = 0.0
## 是否顶在玩家身上（此时停止前进，持续施压）
var _blocking: bool = false
var _hit_flash: float = 0.0
var _wobble: float = 0.0


func setup(p_health: float, p_speed: float, p_damage: float, p_xp: int, p_wave: int, p_kind: int = Kind.NORMAL) -> void:
	kind = p_kind
	max_health = p_health
	health = p_health
	speed = p_speed
	touch_damage = p_damage
	xp_reward = p_xp
	wave_index = p_wave
	_wobble = randf() * TAU

	match kind:
		Kind.ELITE:
			body_radius = 26.0 * GameConfig.ELITE_SIZE_MULT
			gold_reward = GameConfig.GOLD_ELITE
		Kind.BOSS:
			body_radius = 26.0 * GameConfig.BOSS_SIZE_MULT
			gold_reward = GameConfig.GOLD_BOSS
		_:
			body_radius = 26.0 * (0.9 if kind == Kind.FAST else 1.0)
			gold_reward = GameConfig.GOLD_NORMAL
	queue_redraw()


func is_alive() -> bool:
	return health > 0.0


func is_special() -> bool:
	return kind == Kind.ELITE or kind == Kind.BOSS


func health_ratio() -> float:
	return clampf(health / maxf(max_health, 0.001), 0.0, 1.0)


func display_name() -> String:
	match kind:
		Kind.ELITE:
			return "精英"
		Kind.BOSS:
			return "首领"
		_:
			return "敌人"


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health -= amount
	_hit_flash = 0.12
	if health <= 0.0:
		_die()
	queue_redraw()


func _die() -> void:
	GameEvents.enemy_died.emit(position, xp_reward)
	RunState.register_kill()
	# 击杀给玩家加经验（会触发 level_up → 三选一升级卡）
	RunState.add_xp(xp_reward)
	_spawn_gold()
	Sfx.play(&"die")
	ScreenFx.shake(GameConfig.SHAKE_KILL_SPECIAL if is_special() else GameConfig.SHAKE_KILL)
	if kind == Kind.BOSS:
		GameEvents.boss_died.emit()
	queue_free()


func _spawn_gold() -> void:
	if gold_reward <= 0:
		return
	var drop := GoldPickup.new()
	drop.setup(gold_reward, position)
	get_parent().add_child(drop)


func _process(delta: float) -> void:
	if health <= 0.0:
		return
	_wobble += delta * (2.0 if is_special() else 4.0)
	var drift := sin(_wobble) * 14.0

	# 贴到玩家身上就停下持续施压，不再穿过防线继续下滑
	if _blocking:
		_touch_timer = maxf(0.0, _touch_timer - delta)
		if _hit_flash > 0.0:
			_hit_flash -= delta
			queue_redraw()
		else:
			queue_redraw()
		_check_player_contact()
		return

	position.y += speed * delta
	position.x = clampf(position.x + drift * delta, GameConfig.ARENA_LEFT, GameConfig.ARENA_RIGHT)

	if _hit_flash > 0.0:
		_hit_flash -= delta
		queue_redraw()

	_touch_timer = maxf(0.0, _touch_timer - delta)
	_check_player_contact()

	if position.y > GameConfig.DESPAWN_Y:
		queue_free()


func _check_player_contact() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	# 只有真的贴上了才算"顶住"，被推开或玩家死亡后继续前进
	var reach := body_radius + GameConfig.PLAYER_RADIUS
	_blocking = position.distance_to(player.position) <= reach
	if not _blocking:
		return
	if _touch_timer > 0.0:
		return
	_touch_timer = GameConfig.ENEMY_TOUCH_COOLDOWN
	player.take_damage(touch_damage)
	# 普通怪被撞击时受伤，精英/Boss 只吃少量反伤
	take_damage(touch_damage * (0.15 if is_special() else 0.5))


func _base_color() -> Color:
	match kind:
		Kind.ELITE:
			return Color(0.95, 0.62, 0.18)
		Kind.BOSS:
			return Color(0.72, 0.30, 0.92)
		Kind.FAST:
			return Color(0.20, 0.83, 0.69)
		_:
			return Color(0.86, 0.32, 0.38)


func _draw() -> void:
	var base := _base_color()
	if _hit_flash > 0.0:
		base = base.lerp(Color(1, 1, 1), 0.6)

	if is_special():
		# 外圈光环，突出危险度
		draw_circle(Vector2.ZERO, body_radius + 8.0, Color(base.r, base.g, base.b, 0.20))

	draw_circle(Vector2.ZERO, body_radius, base)
	draw_circle(Vector2.ZERO, body_radius * 0.62, base.darkened(0.28))

	# 眼睛
	var eye_x := body_radius * 0.3
	var eye_y := -body_radius * 0.22
	var eye_r := body_radius * 0.15
	draw_circle(Vector2(-eye_x, eye_y), eye_r, Color(1, 1, 1, 0.9))
	draw_circle(Vector2(eye_x, eye_y), eye_r, Color(1, 1, 1, 0.9))

	if kind == Kind.BOSS:
		# Boss 加冠
		draw_colored_polygon(PackedVector2Array([
			Vector2(-body_radius * 0.6, -body_radius * 0.75),
			Vector2(-body_radius * 0.3, -body_radius * 1.15),
			Vector2(0, -body_radius * 0.8),
			Vector2(body_radius * 0.3, -body_radius * 1.15),
			Vector2(body_radius * 0.6, -body_radius * 0.75),
		]), Color(1.0, 0.85, 0.3))

	# 血条（精英/Boss 更粗）
	var w := body_radius * 2.0
	var bar_h := 9.0 if is_special() else 5.0
	var bar_y := -body_radius - 14.0
	var ratio := health_ratio()
	draw_rect(Rect2(-w * 0.5, bar_y, w, bar_h), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-w * 0.5, bar_y, w * ratio, bar_h), Color(0.45, 0.95, 0.55))
