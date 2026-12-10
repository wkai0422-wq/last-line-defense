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
## 呼吸光晕的相位，驱动玩家常驻光环的缩放。
var _pulse: float = 0.0
var _last_tier: int = 1
var _aim_angle: float = -PI * 0.5
## 上一次开火的时刻（战斗秒），用于算连发间隔给战果提示（A4）。
var _last_fire_time: float = -1.0
## 累计开火次数：HUD 用它判断「自动开火」提示何时淡出（A2）。
var fire_count: int = 0
## 距本局第一次开火的战斗秒数。
var time_since_first_fire: float = 0.0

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
	_pulse = 0.0
	_last_tier = 1
	_aim_angle = -PI * 0.5
	_last_fire_time = -1.0
	fire_count = 0
	time_since_first_fire = 0.0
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


## 受到伤害。wave / archetype / source 记录来源供结算归因（B2）；
## traceable=false 表示来源不可追溯（例如测试直接调用），结算页会退回到「守过该波」目标。
func take_damage(amount: float, wave: int = -1, archetype: int = -1,
		source: int = GameEvents.HitSource.UNKNOWN, traceable: bool = false) -> void:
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
	GameEvents.player_damaged.emit(reduced, wave, archetype, source)
	RunState.record_damage(maxi(wave, 0), archetype, source, reduced, traceable)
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
	_pulse = fmod(_pulse + delta * 2.2, TAU)

	var tier := _turret_tier()
	if tier > _last_tier:
		_last_tier = tier
		CombatFx.burst(get_tree(), position, _accent_color(), &"elite")
		GameEvents.notice.emit("炮台觉醒 · 形态升级" if tier == 2 else "炮台突破 · 终极形态")

	var target := _nearest_enemy()
	if target != null:
		_aim_angle = (target.position - position).angle()
		_fire_timer -= delta
		if _fire_timer <= 0.0:
			_fire_timer = GameConfig.BASE_FIRE_INTERVAL / maxf(RunState.total_fire_rate_mult(), 0.05)
			_fire_at(target)
	# 首次开火后的计时只在开过火之后走，HUD 用它决定「自动开火」提示何时淡出；
	# 与有没有目标无关，否则一路都有敌人时提示永远不消失。
	if fire_count > 0:
		time_since_first_fire += delta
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
			dmg *= RunState.total_crit_mult() * (1.0 + RunState.equip_crit_damage) + RunState.total_crit_damage_bonus()
		var bullet := PROJECTILE_SCENE.instantiate() as Projectile
		bullet.position = position + Vector2(0, -GameConfig.PLAYER_RADIUS * 0.8)
		bullet.setup(dir, speed, dmg, crit, RunState.total_pierce(), RunState.total_chain(),
			ricochet, RunState.character_element, fire_range)
		get_parent().add_child(bullet)
	_recoil = 1.0
	Sfx.play(&"fire")
	# 战果事件：本次弹数与连发间隔由实际开火数据给出（A4）。
	var now := RunState.survival_time
	var interval := now - _last_fire_time if _last_fire_time >= 0.0 else -1.0
	_last_fire_time = now
	if fire_count == 0:
		time_since_first_fire = 0.0
	fire_count += 1
	GameEvents.weapon_fired.emit(count, interval)


func _turret_tier() -> int:
	var eq := 0
	for slot in RunState.equip_slots:
		if slot != null:
			eq += 1
	if RunState.level >= 8 or eq >= 4 or RunState.total_projectile_count() >= 4:
		return 3
	if RunState.level >= 4 or eq >= 2 or RunState.total_projectile_count() >= 2:
		return 2
	return 1


func _draw() -> void:
	var r := GameConfig.PLAYER_RADIUS
	var tier := _turret_tier()
	# 脚下椭圆阴影：把玩家「按」在地面上，避免像浮空的圆
	draw_set_transform(Vector2(0, r * 0.86), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, r * (1.05 + float(tier - 1) * 0.12), Color(0.0, 0.0, 0.0, 0.48))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 常驻呼吸光晕：随炮台进阶提升能量场层次
	var pulse := 1.0 + sin(_pulse) * 0.06
	var accent := _accent_color()
	draw_circle(Vector2.ZERO, (r + 16.0 + float(tier - 1) * 6.0) * pulse, Color(accent.r, accent.g, accent.b, 0.11))
	draw_circle(Vector2.ZERO, (r + 8.0) * pulse, Color(accent.r, accent.g, accent.b, 0.22))
	draw_arc(Vector2.ZERO, (r + 6.0) * pulse, 0.0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.45), 2.0)

	var circle_tex := ArtAssets.vfx_magic_circle()
	if tier >= 2 and circle_tex != null:
		var csz := r * (3.9 if tier == 2 else 4.3) * pulse
		draw_set_transform(Vector2.ZERO, _pulse * 0.4, Vector2.ONE)
		draw_texture_rect(circle_tex, Rect2(-csz * 0.5, -csz * 0.5, csz, csz), false,
			Color(accent.r, accent.g, accent.b, 0.48))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if tier >= 3:
		if circle_tex != null:
			var osz := r * 5.1
			draw_set_transform(Vector2.ZERO, -_pulse * 0.25, Vector2.ONE)
			draw_texture_rect(circle_tex, Rect2(-osz * 0.5, -osz * 0.5, osz, osz), false,
				Color(1.0, 0.86, 0.45, 0.32))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		for i in 3:
			var orb_a := _pulse * 1.4 + TAU * float(i) / 3.0
			var orb_p := Vector2.RIGHT.rotated(orb_a) * (r + 22.0)
			draw_circle(orb_p, 7.0, Color(accent.r, accent.g, accent.b, 0.35))
			draw_circle(orb_p, 3.8, Color(1.0, 0.96, 0.82, 0.95))

	var dir := Vector2.RIGHT.rotated(_aim_angle)
	var recoil_offset := -dir * (_recoil * 5.0)
	var turret_tex := ArtAssets.player_turret_for(RunState.character_id, tier)
	if turret_tex != null:
		var sprite_size := r * (3.15 if tier == 1 else (3.45 if tier == 2 else 3.72))
		var tint := Color.WHITE.lerp(Color(1.0, 0.45, 0.45), 0.45 if _invuln > 0.0 else 0.0)
		draw_set_transform(recoil_offset, _aim_angle + PI * 0.5, Vector2.ONE)
		draw_texture_rect(
			turret_tex,
			Rect2(-sprite_size * 0.5, -sprite_size * 0.5, sprite_size, sprite_size),
			false,
			tint
		)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _recoil > 0.45:
			var muzzle := dir * (r * (1.48 + float(tier - 1) * 0.14) - _recoil * 4.0)
			draw_circle(muzzle, (9.0 + float(tier - 1) * 3.0) * _recoil, Color(accent.r, accent.g, accent.b, 0.58))
			draw_circle(muzzle, (4.5 + float(tier - 1) * 1.5) * _recoil, Color(1.0, 0.98, 0.85, 0.96))
	else:
		# 深蓝描边 + 双层高光底座
		draw_circle(Vector2.ZERO, r + 3.5, Color(0.03, 0.07, 0.16, 0.95))
		draw_circle(Vector2.ZERO, r, Color(0.22, 0.45, 0.86))
		draw_circle(Vector2.ZERO, r * 0.78, Color(0.38, 0.64, 1.0))
		draw_circle(Vector2(0, -r * 0.22), r * 0.42, Color(0.62, 0.84, 1.0, 0.75))

		# 炮管：梯形，朝向最近敌人
		var perp := dir.orthogonal()
		var muzzle := dir * (r + 8.0 - _recoil * 4.0)
		draw_colored_polygon(PackedVector2Array([
			perp * 8.0, muzzle + perp * 4.5, muzzle - perp * 4.5, -perp * 8.0,
		]), Color(0.90, 0.95, 1.0))
		draw_circle(muzzle, 4.5, Color(1.0, 0.95, 0.62))

	# 受击闪烁
	if _invuln > 0.0:
		draw_circle(Vector2.ZERO, r + 6.0, Color(1, 0.35, 0.35, 0.32))


func _accent_color() -> Color:
	match RunState.character_id:
		&"blade":
			return Color(0.96, 0.44, 0.38)
		&"arcanist":
			return Color(0.62, 0.50, 1.0)
		&"guardian":
			return Color(0.36, 0.82, 0.62)
	return Color(0.38, 0.74, 1.0)
