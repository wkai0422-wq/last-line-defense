class_name Enemy
extends Node2D
## 敌人：从屏幕上方垂直向下推进，撞到玩家扣血。
## 普通、快速、精英和 Boss 敌人都用 _draw 绘制，血条在头顶。
## kind 决定「档位」（普通 / 快速 / 精英 / Boss），archetype 决定「原型」（杂兵 / 疾行 / 重甲 / 远程 / 分裂）。

enum Kind { NORMAL, ELITE, BOSS, FAST }

## 精英词缀：给精英随机一个战斗特性，让同档敌人也有变化。普通怪 / Boss 不带词缀。
enum Affix { NONE, HASTY, HARDENED, VAMPIRIC, SPLITTING }

const ENEMY_BULLET_SCENE := preload("res://scenes/combat/enemy_bullet.tscn")
const AFFIX_SPEED_MULT := 1.30
const AFFIX_ARMOR := 0.22
const AFFIX_VAMP_HEAL_RATIO := 0.04
const AFFIX_SPLIT_COUNT := 2
const AFFIX_SPLIT_HEALTH_RATIO := 0.14

## 普通怪掉血后血条显示多久（秒）。精英/Boss 不受此限制，始终显示。
const BAR_SHOW_SECONDS := 2.5

var kind: int = Kind.NORMAL
var archetype: int = EnemyKindDef.Archetype.GRUNT
var max_health: float = 18.0
var health: float = 18.0
var speed: float = 52.0
var touch_damage: float = 8.0
var xp_reward: int = 1
var gold_reward: int = GameConfig.GOLD_NORMAL
var body_radius: float = 26.0
var wave_index: int = 1
var affix: int = Affix.NONE
## 按比例抵消伤害（0.25 = 减伤 25%）。
var armor: float = 0.0
## 演示用：原地待命不推进（首选后的战果演示敌群）。
var freeze_movement: bool = false

var _touch_timer: float = 0.0
## 是否顶在玩家身上（此时停止前进，持续施压）
var _blocking: bool = false
var _hit_flash: float = 0.0
## 受伤后血条显示的剩余时长。按需显示而非常驻：
## 同屏几十只怪都挂血条是最大的视觉噪声，而且满血血条不携带任何信息。
var _bar_timer: float = 0.0
var _wobble: float = 0.0
var _shot_timer: float = 0.0
## 元素属性：玩家子弹按克制表结算伤害倍率，BOSS 固定为虚空（无克制关系）。
var _element: int = Element.Type.NONE
## 命中减速：比例与剩余时间，取最强的一次覆盖。
var _slow_ratio: float = 0.0
var _slow_timer: float = 0.0


func setup(p_health: float, p_speed: float, p_damage: float, p_xp: int, p_wave: int,
		p_kind: int = Kind.NORMAL, p_archetype: int = EnemyKindDef.Archetype.GRUNT,
		p_affix: int = Affix.NONE) -> void:
	kind = p_kind
	archetype = p_archetype
	affix = Affix.NONE
	if kind == Kind.ELITE:
		if p_affix < Affix.NONE:
			affix = randi_range(Affix.HASTY, Affix.SPLITTING)
		else:
			affix = clampi(p_affix, Affix.NONE, Affix.SPLITTING)
	max_health = p_health
	health = p_health
	speed = p_speed
	touch_damage = p_damage
	xp_reward = p_xp
	wave_index = p_wave
	_wobble = randf() * TAU
	_shot_timer = 0.0
	_slow_ratio = 0.0
	_slow_timer = 0.0

	var def := kind_def()
	armor = def.armor
	max_health *= def.health_mult
	health = max_health
	speed *= def.speed_mult
	touch_damage *= def.damage_mult
	if def.shot_interval > 0.0:
		_shot_timer = def.shot_interval * randf_range(0.4, 1.0)

	match kind:
		Kind.ELITE:
			body_radius = 26.0 * GameConfig.ELITE_SIZE_MULT
			gold_reward = GameConfig.GOLD_ELITE
		Kind.BOSS:
			body_radius = 26.0 * GameConfig.BOSS_SIZE_MULT
			gold_reward = GameConfig.GOLD_BOSS
			# Boss 移动极慢，如果只会往下走就只是个大靶子。
			# 给它周期性炮击，让「打得久」的同时也有真实压力。
			_shot_timer = GameConfig.BOSS_SHOT_INTERVAL
		Kind.FAST:
			body_radius = 26.0 * def.size_mult * 0.9
			gold_reward = GameConfig.GOLD_NORMAL
			max_health *= GameConfig.FAST_ENEMY_HP_MULT
			health = max_health
			speed *= GameConfig.FAST_ENEMY_SPEED_MULT
		_:
			body_radius = 26.0 * def.size_mult
			gold_reward = GameConfig.GOLD_NORMAL
	_apply_affix()
	_element = _default_element()
	queue_redraw()


func _apply_affix() -> void:
	match affix:
		Affix.HASTY:
			speed *= AFFIX_SPEED_MULT
		Affix.HARDENED:
			armor = maxf(armor, AFFIX_ARMOR)


## 敌人元素按原型分配：普通杂兵无属性，快速兵雷，重甲兵物理，远程兵毒，
## 分裂兵自然，精英固定火（高威胁），BOSS 固定虚空（不被任何元素克制）。
func _default_element() -> int:
	match kind:
		Kind.BOSS:
			return Element.Type.VOID
		Kind.ELITE:
			return Element.Type.FIRE
	match archetype:
		EnemyKindDef.Archetype.RUNNER:
			return Element.Type.LIGHTNING
		EnemyKindDef.Archetype.BRUTE:
			return Element.Type.PHYSICAL
		EnemyKindDef.Archetype.SHOOTER:
			return Element.Type.POISON
		EnemyKindDef.Archetype.SPLITTER:
			return Element.Type.NATURE
	return Element.Type.NONE


func kind_def() -> EnemyKindDef:
	return EnemyKindDef.def_of(archetype)


func is_alive() -> bool:
	return health > 0.0


func is_special() -> bool:
	return kind == Kind.ELITE or kind == Kind.BOSS


func health_ratio() -> float:
	return clampf(health / maxf(max_health, 0.001), 0.0, 1.0)


func display_name() -> String:
	match kind:
		Kind.ELITE:
			return "%s精英" % _affix_name() if affix != Affix.NONE else "精英"
		Kind.BOSS:
			return "首领"
		_:
			return kind_def().label


func _affix_name() -> String:
	match affix:
		Affix.HASTY:
			return "迅捷"
		Affix.HARDENED:
			return "坚甲"
		Affix.VAMPIRIC:
			return "嗜血"
		Affix.SPLITTING:
			return "分裂"
		_:
			return ""


func affix_notice() -> String:
	match affix:
		Affix.HASTY:
			return "迅捷精英来袭 · 移速提升"
		Affix.HARDENED:
			return "坚甲精英来袭 · 受到的伤害降低"
		Affix.VAMPIRIC:
			return "嗜血精英来袭 · 接触防线时恢复生命"
		Affix.SPLITTING:
			return "分裂精英来袭 · 击破后会分裂"
		_:
			return "首领出现" if kind == Kind.BOSS else "精英来袭"


## armor_pen 为无视护甲的比例（0.2 = 目标 25% 护甲只剩 5% 生效）。
## 元素克制由调用方（Projectile）先乘进 amount，这里只处理护甲。
func take_damage(amount: float, armor_pen: float = 0.0) -> void:
	if health <= 0.0:
		return
	var effective_armor := maxf(0.0, armor * (1.0 - clampf(armor_pen, 0.0, 1.0)))
	health -= amount * (1.0 - effective_armor)
	_hit_flash = 0.12
	_bar_timer = BAR_SHOW_SECONDS
	if health <= 0.0:
		_die()
	queue_redraw()


## 敌人携带的元素属性，默认由原型决定（见 _default_element）。
func element() -> int:
	return _element


## 叠加减速：比例取较大值，持续时间取较长值，避免多段命中互相打断。
func apply_slow(ratio: float, duration: float) -> void:
	if ratio <= 0.0 or duration <= 0.0:
		return
	_slow_ratio = maxf(_slow_ratio, clampf(ratio, 0.0, 0.8))
	_slow_timer = maxf(_slow_timer, duration)


func is_slowed() -> bool:
	return _slow_timer > 0.0


func current_speed() -> float:
	return speed * (1.0 - _slow_ratio if _slow_timer > 0.0 else 1.0)


func _die() -> void:
	CombatFx.kill(get_tree(), position, _base_color(), is_special())
	GameEvents.enemy_died.emit(position, xp_reward)
	RunState.register_kill()
	RunState.register_combo()
	# 击杀给玩家加经验（会触发 level_up → 三选一升级卡）
	RunState.add_xp(xp_reward)
	_spawn_gold()
	_try_spawn_relic()
	_spawn_split()
	_heal_on_kill()
	Sfx.play(&"die")
	ScreenFx.shake(GameConfig.SHAKE_KILL_SPECIAL if is_special() else GameConfig.SHAKE_KILL)
	if is_special():
		ScreenFx.hitstop(GameConfig.HITSTOP_KILL_SPECIAL)
	if kind == Kind.BOSS:
		GameEvents.boss_died.emit()
	queue_free()


## 击杀回血：数值来自升级卡 / 装备，由 RunState 汇总。
func _heal_on_kill() -> void:
	if RunState.kill_heal <= 0.0:
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		player.heal(RunState.kill_heal)


## 分裂兵死亡时炸成若干小杂兵；小怪不再提供经验与金币，避免变成刷分点。
func _spawn_split() -> void:
	var def := kind_def()
	var split_count := maxi(def.split_count, AFFIX_SPLIT_COUNT if affix == Affix.SPLITTING else 0)
	if split_count <= 0 or get_parent() == null:
		return
	var scene := load("res://scenes/combat/enemy.tscn") as PackedScene
	var split_ratio := def.split_health_ratio if def.split_count > 0 else AFFIX_SPLIT_HEALTH_RATIO
	for i in split_count:
		var child := scene.instantiate() as Enemy
		var spread := TAU * float(i) / float(split_count)
		child.position = position + Vector2(cos(spread), 0.6 + sin(spread) * 0.4) * body_radius * 1.1
		child.setup(max_health * split_ratio, speed * 1.1, touch_damage * 0.7,
			0, wave_index, Kind.NORMAL, EnemyKindDef.Archetype.GRUNT)
		child.gold_reward = 0
		child.add_to_group("enemies")
		get_parent().add_child(child)


func _spawn_gold() -> void:
	if gold_reward <= 0:
		return
	var drop := GoldPickup.new()
	drop.setup(gold_reward, position)
	get_parent().add_child(drop)


## 道具掉落：精英与 Boss 必掉，普通怪按概率掉（随波次略微提高）。
## 道具落在死亡位置附近，RelicPickup 会自己漂向玩家。
func _try_spawn_relic() -> void:
	var chance := 0.0
	match kind:
		Kind.BOSS:
			chance = 1.0
		Kind.ELITE:
			chance = 1.0
		_:
			chance = minf(GameConfig.RELIC_DROP_BASE + (wave_index - 1) * GameConfig.RELIC_DROP_GROWTH,
				GameConfig.RELIC_DROP_MAX)
	if randf() > chance:
		return
	var pool := _relic_pool()
	if pool == null:
		return
	var owned_ids: Array = []
	for relic in Relics.owned:
		owned_ids.append(relic.id)
	var picked: RelicData = pool.draw(owned_ids)
	if picked == null:
		return
	var drop := RelicPickup.new()
	drop.setup(picked, position)
	get_parent().add_child(drop)


## 道具池是懒加载的单例：第一次需要掉落时才扫描目录，避免每只怪都扫盘。
static var _shared_pool: RelicPool = null


static func _relic_pool() -> RelicPool:
	if _shared_pool == null:
		_shared_pool = RelicPool.new()
		if _shared_pool.load_all() == 0:
			_shared_pool = null
	return _shared_pool


func _process(delta: float) -> void:
	if health <= 0.0:
		return
	_wobble += delta * (2.0 if is_special() else 4.0)
	if _bar_timer > 0.0:
		_bar_timer = maxf(0.0, _bar_timer - delta)
	var drift := sin(_wobble) * 14.0
	_tick_slow(delta)

	if is_special() and Engine.get_process_frames() % 3 == 0:
		queue_redraw()

	if kind_def().hover_ratio > 0.0:
		_process_hover(delta, drift)
		return

	# 演示敌群（首选后的对齐组 / 横向组）原地待命，让战果在稳定画面里被看清。
	if freeze_movement:
		_tick_timers(delta)
		queue_redraw()
		return

	# 贴到玩家身上就停下持续施压，不再穿过防线继续下滑
	if _blocking:
		_tick_timers(delta)
		queue_redraw()
		_check_player_contact()
		return

	position.y += current_speed() * delta
	position.x = clampf(position.x + drift * delta, GameConfig.ARENA_LEFT, GameConfig.ARENA_RIGHT)

	# Boss 在推进途中周期性向玩家炮击，血越少间隔越短。
	if kind == Kind.BOSS:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			var rage := clampf(1.0 - health_ratio(), 0.0, 1.0)
			_shot_timer = lerpf(GameConfig.BOSS_SHOT_INTERVAL, GameConfig.BOSS_SHOT_INTERVAL_MIN, rage)
			_fire_at_player()

	_tick_timers(delta)
	_check_player_contact()

	if position.y > GameConfig.DESPAWN_Y:
		queue_free()


func _tick_timers(delta: float) -> void:
	if _hit_flash > 0.0:
		_hit_flash -= delta
		queue_redraw()
	_touch_timer = maxf(0.0, _touch_timer - delta)


func _tick_slow(delta: float) -> void:
	if _slow_timer <= 0.0:
		return
	_slow_timer = maxf(0.0, _slow_timer - delta)
	if _slow_timer <= 0.0:
		_slow_ratio = 0.0


## 远程兵：降到屏幕上半部指定高度后横向游走，并按周期向玩家射击。
func _process_hover(delta: float, drift: float) -> void:
	var hold_y := GameConfig.VIEW_SIZE.y * kind_def().hover_ratio
	if position.y < hold_y:
		position.y = minf(hold_y, position.y + current_speed() * delta)
	else:
		position.y = hold_y
		position.x = clampf(position.x + drift * delta, GameConfig.ARENA_LEFT, GameConfig.ARENA_RIGHT)

	if _hit_flash > 0.0:
		_hit_flash -= delta
		queue_redraw()
	# 减速光环属于绘制内容，必须交给 _draw() 画，不能在这里直接调 draw_circle。
	if _slow_timer > 0.0:
		queue_redraw()

	_shot_timer -= delta
	if _shot_timer <= 0.0:
		_shot_timer = kind_def().shot_interval
		_fire_at_player()


func _fire_at_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or get_parent() == null:
		return
	var def := kind_def()
	var bullet := ENEMY_BULLET_SCENE.instantiate() as EnemyBullet
	bullet.position = position + Vector2(0, body_radius * 0.9)
	# Boss 的 shot_* 字段来自原型定义（可能为 0），用专属参数兜底。
	var shot_speed := def.shot_speed if def.shot_speed > 0.0 else GameConfig.BOSS_SHOT_SPEED
	var shot_mult := def.shot_damage_mult if def.shot_damage_mult > 0.0 else GameConfig.BOSS_SHOT_DAMAGE_MULT
	bullet.setup(player.position - bullet.position, shot_speed, touch_damage * shot_mult)
	bullet.source_wave = wave_index
	bullet.source_archetype = archetype
	get_parent().add_child(bullet)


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
	# 来源可追溯：结算页据此把伤害归因到具体原型（装甲敌人等）。
	player.take_damage(touch_damage, wave_index, archetype,
		GameEvents.HitSource.ENEMY_CONTACT, true)
	# 普通怪被撞击时受伤，精英/Boss 只吃少量反伤
	take_damage(touch_damage * (0.15 if is_special() else 0.5))
	if affix == Affix.VAMPIRIC and is_alive():
		health = minf(max_health, health + max_health * AFFIX_VAMP_HEAL_RATIO)
		queue_redraw()


func _base_color() -> Color:
	match kind:
		Kind.ELITE:
			match affix:
				Affix.HASTY:
					return Color(0.20, 0.83, 0.87)
				Affix.HARDENED:
					return Color(0.88, 0.72, 0.38)
				Affix.VAMPIRIC:
					return Color(0.92, 0.32, 0.40)
				Affix.SPLITTING:
					return Color(0.54, 0.82, 0.42)
				_:
					return Color(0.95, 0.62, 0.18)
		Kind.BOSS:
			return Color(0.72, 0.30, 0.92)
		Kind.FAST:
			return Color(0.20, 0.83, 0.69)
		_:
			return kind_def().body_color


func _draw() -> void:
	var base := _base_color()
	if _hit_flash > 0.0:
		base = base.lerp(Color(1, 1, 1), 0.6)

	# 脚下椭圆阴影，提升立体接地感
	draw_set_transform(Vector2(0, body_radius * 0.82), 0.0, Vector2(1.0, 0.34))
	draw_circle(Vector2.ZERO, body_radius * 0.96, Color(0.0, 0.0, 0.0, 0.44))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var tex := ArtAssets.enemy_sprite(archetype, kind == Kind.BOSS)

	if is_special():
		var circle_tex := ArtAssets.vfx_magic_circle()
		if tex != null and circle_tex != null:
			var c_col := Color(0.82, 0.46, 1.0, 0.42) if kind == Kind.BOSS else Color(base.r, base.g, base.b, 0.38)
			var c_sz := body_radius * (3.15 if kind == Kind.BOSS else 2.8)
			draw_set_transform(Vector2.ZERO, _wobble * (0.35 if kind == Kind.BOSS else 0.55), Vector2.ONE)
			draw_texture_rect(circle_tex, Rect2(-c_sz * 0.5, -c_sz * 0.5, c_sz, c_sz), false, c_col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(Vector2.ZERO, body_radius + 10.0, Color(base.r, base.g, base.b, 0.16))
		if kind == Kind.ELITE:
			var spin := _wobble * 0.9
			for seg in 4:
				var a0 := spin + float(seg) * (TAU * 0.25)
				draw_arc(Vector2.ZERO, body_radius + 9.0, a0, a0 + TAU * 0.16,
					10, Color(base.r, base.g, base.b, 0.85), 2.5)
		else:
			draw_arc(Vector2.ZERO, body_radius + 13.0, 0.0, TAU,
				28, Color(0.82, 0.46, 1.0, 0.58), 2.5)

	# 被减速时套一圈冰蓝色光环，让玩家看得出控制生效
	if _slow_timer > 0.0:
		draw_circle(Vector2.ZERO, body_radius + 5.0, Color(0.45, 0.85, 1.0, 0.22))
		draw_arc(Vector2.ZERO, body_radius + 5.0, 0.0, TAU, 20, Color(0.55, 0.90, 1.0, 0.72), 2.0)

	if tex != null:
		var scale_f := 2.55
		if kind == Kind.BOSS:
			scale_f = 2.65 * (1.0 + sin(_wobble) * 0.03)
		elif archetype == EnemyKindDef.Archetype.RUNNER:
			scale_f = 3.35
		var sz := body_radius * scale_f
		var tint := Color.WHITE
		if kind == Kind.FAST:
			tint = Color(0.75, 1.0, 0.92)
		elif kind == Kind.ELITE:
			tint = Color.WHITE.lerp(base, 0.35)
		if _slow_timer > 0.0:
			tint = tint.lerp(Color(0.65, 0.90, 1.0), 0.35)
		draw_texture_rect(tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, tint)
		if _hit_flash > 0.0:
			draw_circle(Vector2.ZERO, body_radius * 0.9, Color(1.0, 0.96, 0.90, clampf(_hit_flash * 4.5, 0.0, 0.55)))
	else:
		# 统一深色描边：先画一圈略大的深色圆，把实体从暗底里「抠」出来。
		# 描边画在 body_radius 外侧，不影响碰撞判定半径。
		var ol_w := 4.0 if kind != Kind.NORMAL else 3.0
		draw_circle(Vector2.ZERO, body_radius + ol_w, Color(0.02, 0.03, 0.05, 0.92))

		_draw_body(base)
		_draw_eyes()

		if kind == Kind.BOSS:
			# Boss 加冠
			draw_colored_polygon(PackedVector2Array([
				Vector2(-body_radius * 0.6, -body_radius * 0.75),
				Vector2(-body_radius * 0.3, -body_radius * 1.15),
				Vector2(0, -body_radius * 0.8),
				Vector2(body_radius * 0.3, -body_radius * 1.15),
				Vector2(body_radius * 0.6, -body_radius * 0.75),
			]), Color(1.0, 0.85, 0.3))

	# 血条：按需显示。精英/Boss 常驻（它们的存在感需要血条撑着），
	# 普通怪只有掉血后 2.5 秒内才显示，避免满屏血条噪声。
	if not _should_show_bar():
		return
	var w := body_radius * 2.0
	var bar_h := 9.0 if is_special() else 5.0
	var bar_y := -body_radius * (1.42 if tex != null else 1.0) - 14.0
	var ratio := health_ratio()
	draw_rect(Rect2(-w * 0.5 - 1.0, bar_y - 1.0, w + 2.0, bar_h + 2.0), Color(0.02, 0.03, 0.06, 0.85))
	draw_rect(Rect2(-w * 0.5, bar_y, w * ratio, bar_h),
		Color(0.85, 0.42, 0.98) if kind == Kind.BOSS else Color(0.38, 0.92, 0.54))


func _should_show_bar() -> bool:
	if is_special():
		return true
	return _bar_timer > 0.0


## 每种原型的轮廓都不同，保证不看颜色也能区分。
func _draw_body(base: Color) -> void:
	var r := body_radius
	match archetype:
		EnemyKindDef.Archetype.RUNNER:
			var spike := PackedVector2Array([
				Vector2(0, -r * 1.55), Vector2(r * 0.62, 0), Vector2(0, r * 1.55), Vector2(-r * 0.62, 0),
			])
			draw_colored_polygon(spike, base)
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -r * 0.95), Vector2(r * 0.36, 0), Vector2(0, r * 0.95), Vector2(-r * 0.36, 0),
			]), base.darkened(0.28))
		EnemyKindDef.Archetype.BRUTE:
			draw_rect(Rect2(-r, -r * 0.92, r * 2.0, r * 1.84), base)
			draw_rect(Rect2(-r * 0.72, -r * 0.64, r * 1.44, r * 1.28), base.darkened(0.28))
			# 肩甲铆钉
			for i in 3:
				var px := -r * 0.62 + float(i) * r * 0.62
				draw_circle(Vector2(px, -r * 0.72), r * 0.11, base.lightened(0.35))
		EnemyKindDef.Archetype.SHOOTER:
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, r * 1.15), Vector2(-r * 1.05, -r * 0.55), Vector2(-r * 0.42, -r * 0.9),
				Vector2(r * 0.42, -r * 0.9), Vector2(r * 1.05, -r * 0.55),
			]), base)
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, r * 0.62), Vector2(-r * 0.6, -r * 0.4), Vector2(r * 0.6, -r * 0.4),
			]), base.darkened(0.3))
			# 发射口
			draw_rect(Rect2(-r * 0.22, r * 0.55, r * 0.44, r * 0.72), base.darkened(0.55))
			draw_rect(Rect2(-r * 0.14, r * 0.72, r * 0.28, r * 0.5), Color(1.0, 0.95, 0.75, 0.9))
		EnemyKindDef.Archetype.SPLITTER:
			draw_circle(Vector2(-r * 0.34, -r * 0.12), r * 0.72, base)
			draw_circle(Vector2(r * 0.36, r * 0.16), r * 0.66, base.darkened(0.22))
			draw_circle(Vector2(-r * 0.05, -r * 0.02), r * 0.30, base.lightened(0.30))
		_:
			draw_circle(Vector2.ZERO, r, base)
			draw_circle(Vector2.ZERO, r * 0.62, base.darkened(0.28))


func _draw_eyes() -> void:
	var r := body_radius
	var eye_x := r * 0.3
	var eye_y := -r * 0.22
	var eye_r := r * 0.15
	if archetype == EnemyKindDef.Archetype.SHOOTER:
		eye_y = -r * 0.52
		eye_r = r * 0.12
	draw_circle(Vector2(-eye_x, eye_y), eye_r, Color(1, 1, 1, 0.9))
	draw_circle(Vector2(eye_x, eye_y), eye_r, Color(1, 1, 1, 0.9))
