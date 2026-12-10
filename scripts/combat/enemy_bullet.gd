class_name EnemyBullet
extends Node2D
## 远程兵弹丸：直线飞向玩家，命中扣血后消失。
## 只与玩家判定，不进入 "enemies" 组，所以玩家子弹不会打到它。

const HIT_RADIUS := 9.0

var velocity: Vector2 = Vector2.ZERO
var damage: float = 6.0
## 发射来源：结算页按原型归因（B2）。
var source_wave: int = -1
var source_archetype: int = -1

var _life: float = 6.0
var _spin: float = 0.0


func setup(dir: Vector2, speed: float, p_damage: float) -> void:
	velocity = dir.normalized() * speed
	damage = p_damage
	_spin = randf() * TAU


func _process(delta: float) -> void:
	position += velocity * delta
	_spin += delta * 6.0
	_life -= delta
	if _life <= 0.0 or position.y > GameConfig.DESPAWN_Y or position.y < -200.0:
		queue_free()
		return
	_check_player_hit()


func _check_player_hit() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return
	if position.distance_to(player.position) > HIT_RADIUS + GameConfig.PLAYER_RADIUS:
		return
	player.take_damage(damage, source_wave, source_archetype,
		GameEvents.HitSource.ENEMY_SHOT, source_archetype >= 0)
	queue_free()


func _draw() -> void:
	var core := Color(0.76, 0.44, 0.98)
	draw_circle(Vector2.ZERO, HIT_RADIUS + 5.0, Color(core.r, core.g, core.b, 0.24))
	var orb_tex := ArtAssets.vfx_proj_orb()
	if orb_tex != null:
		var sz := HIT_RADIUS * 3.1
		draw_set_transform(Vector2.ZERO, _spin, Vector2.ONE)
		draw_texture_rect(orb_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		draw_circle(Vector2.ZERO, HIT_RADIUS, core)
		draw_circle(Vector2.ZERO, HIT_RADIUS * 0.5, Color(1, 1, 1, 0.85))
		# 旋转尖刺，和玩家子弹一眼区分
		for i in 3:
			var a := _spin + TAU * float(i) / 3.0
			draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(a) * (HIT_RADIUS + 5.0),
				Color(core.r, core.g, core.b, 0.75), 2.0)
