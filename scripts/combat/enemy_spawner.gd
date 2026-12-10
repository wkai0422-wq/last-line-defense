class_name EnemySpawner
extends Node2D
## 刷怪器 / 波次状态机。
## 普通波和精英波限时，结束后通知主控开商店；Boss 波由击杀决定结束。
## 第 ELITE_WAVE 波额外刷 1 只精英，第 BOSS_WAVE 波刷 1 只 Boss（Boss 死亡即通关）。

signal wave_changed(wave_index: int)

const ENEMY_SCENE := preload("res://scenes/combat/enemy.tscn")
## 各原型首次出现的波次，以及此后每只怪的抽取权重。
## 权重不是百分比，会随波次自然归一化：第 1-2 波只有杂兵。
const ARCHETYPE_WEIGHTS := {
	EnemyKindDef.Archetype.GRUNT: {"from": 1, "weight": 62.0},
	EnemyKindDef.Archetype.RUNNER: {"from": 3, "weight": 22.0},
	EnemyKindDef.Archetype.BRUTE: {"from": 4, "weight": 14.0},
	EnemyKindDef.Archetype.SHOOTER: {"from": 6, "weight": 11.0},
	EnemyKindDef.Archetype.SPLITTER: {"from": 8, "weight": 10.0},
}

var wave_index: int = 1
var spawn_interval: float = GameConfig.SPAWN_INTERVAL_START
var wave_time_left: float = GameConfig.WAVE_INTERVAL
var wave_active: bool = false
## 引导参数只作用于该局的第 1 波；由 Main 在开局时写入。
var guided: bool = false
## 首选后编排一次「对齐杂兵组 + 横向分开杂兵组」，三种选法共享同一组敌人。
var demo_groups_pending: bool = false

var _wave_elapsed: float = 0.0
var _spawn_timer: float = 0.6
var _special_spawned: bool = false
var _guided_spawned: int = 0
## 引导波已结算的击杀数；暂停期间不推进，保证击杀数与战斗秒数对齐。
var _guided_kills: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("wave_spawner")
	_rng.randomize()


func _process(delta: float) -> void:
	if not RunState.is_run_active or not wave_active:
		return

	_wave_elapsed += delta
	if wave_index != GameConfig.BOSS_WAVE:
		wave_time_left = maxf(0.0, GameConfig.WAVE_INTERVAL - _wave_elapsed)
		if is_zero_approx(wave_time_left):
			wave_time_left = 0.0
			_end_wave()
			return

	_tick_spawn(delta)


## 处理精英/Boss 出场与普通怪刷新节拍。
func _tick_spawn(delta: float) -> void:
	var is_boss_wave := wave_index == GameConfig.BOSS_WAVE
	if not _special_spawned and (is_boss_wave or wave_index == GameConfig.ELITE_WAVE):
		var spawn_at := GameConfig.BOSS_SPAWN_AT if is_boss_wave else GameConfig.ELITE_SPAWN_AT
		if _wave_elapsed >= spawn_at or is_equal_approx(_wave_elapsed, spawn_at):
			_special_spawned = true
			spawn_special(Enemy.Kind.BOSS if is_boss_wave else Enemy.Kind.ELITE)
			if is_boss_wave:
				GameEvents.notice.emit("首领降临，击杀它即可守住防线")

	# Boss 登场后停刷普通怪，战斗持续到 Boss 死亡或玩家阵亡
	if is_boss_wave and _special_spawned:
		return
	# 本波最后 1 秒停刷，给玩家清场时间
	if wave_time_left <= GameConfig.WAVE_STOP_SPAWN_AT:
		return

	# 引导局第 1 波：固定节奏、只用普通杂兵，让第 N 次击杀落在指定窗口内。
	if guided and wave_index == 1:
		_tick_guided_spawn(delta)
		return

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = spawn_interval * _rng.randf_range(0.8, 1.2)
		spawn_one()


## 引导局第 1 波的刷怪：按固定间隔在铁壁射程内出普通杂兵，击杀数随时间线性增长。
func _tick_guided_spawn(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return
	_spawn_timer = GameConfig.GUIDED_SPAWN_INTERVAL
	_guided_spawned += 1
	spawn_guided_grunt(_guided_x())


## 引导杂兵的落位 x：在铁壁射程覆盖的横向范围内轮转，形成稳定节奏。
func _guided_x() -> float:
	var span := GameConfig.ARENA_RIGHT - GameConfig.ARENA_LEFT - 120.0
	var step := span / 4.0
	return GameConfig.ARENA_LEFT + 60.0 + step * float(_guided_spawned % 5)


## 在指定位置刷一只引导杂兵（普通杂兵，无护甲）。
func spawn_guided_grunt(x: float, y: float = GameConfig.GUIDED_SPAWN_Y, frozen: bool = false) -> Enemy:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	enemy.position = Vector2(clampf(x, GameConfig.ARENA_LEFT + 40.0, GameConfig.ARENA_RIGHT - 40.0), y)
	enemy.setup(_wave_health(), _wave_speed(), _wave_damage(), GameConfig.ENEMY_XP_REWARD,
		wave_index, Enemy.Kind.NORMAL, EnemyKindDef.Archetype.GRUNT)
	enemy.freeze_movement = frozen
	add_child(enemy)
	enemy.add_to_group("enemies")
	return enemy


## 首选后编排两组敌群：一组竖直对齐（贯穿可见），一组横向分开（并射可见）。
## 三种选法共享同一组敌人，所以只在首次确认选卡时调用一次。
## 敌群原地待命，常规引导节奏在演示窗口内让位，避免额外杂兵干扰战果辨认。
func spawn_demo_groups() -> void:
	demo_groups_pending = false
	_spawn_timer = GameConfig.GUIDED_DEMO_SECONDS
	var center_x := GameConfig.VIEW_SIZE.x * 0.5
	for i in 3:
		spawn_guided_grunt(center_x, GameConfig.GUIDED_SPAWN_Y - float(i) * 62.0, true)
	var left_x := GameConfig.ARENA_LEFT + 90.0
	var right_x := GameConfig.ARENA_RIGHT - 90.0
	for i in 3:
		spawn_guided_grunt(left_x if i % 2 == 0 else right_x, GameConfig.GUIDED_SPAWN_Y - float(i) * 40.0, true)


## 开始当前波次（由主控在开局 / 商店关闭后调用）。
func begin_wave() -> void:
	_wave_elapsed = 0.0
	wave_time_left = GameConfig.WAVE_INTERVAL
	wave_active = true
	_spawn_timer = 0.6
	_special_spawned = false
	demo_groups_pending = false
	wave_changed.emit(wave_index)
	GameEvents.wave_started.emit(wave_index)


## 立即结束本波并通知主控。
func _end_wave() -> void:
	wave_active = false
	GameEvents.wave_cleared.emit(wave_index)
	wave_changed.emit(wave_index)


## 结束本波后进入下一波；超过总波数返回 false。
func advance_wave() -> bool:
	if wave_index >= GameConfig.TOTAL_WAVES:
		return false
	wave_index += 1
	spawn_interval = maxf(
		GameConfig.SPAWN_INTERVAL_MIN,
		GameConfig.SPAWN_INTERVAL_START - (wave_index - 1) * GameConfig.SPAWN_INTERVAL_DECAY
	)
	return true


## 重开一局时重置波次与计时。
func reset() -> void:
	wave_index = 1
	spawn_interval = GameConfig.SPAWN_INTERVAL_START
	_wave_elapsed = 0.0
	wave_time_left = GameConfig.WAVE_INTERVAL
	wave_active = false
	_spawn_timer = 0.6
	_special_spawned = false
	_guided_spawned = 0
	_guided_kills = 0
	demo_groups_pending = false
	wave_changed.emit(wave_index)


## 血量两段式：1-5 波线性上涨，6 波起放缓（避免后期过肉）。
func _wave_health() -> float:
	if wave_index <= 5:
		return GameConfig.ENEMY_BASE_HEALTH + (wave_index - 1) * GameConfig.ENEMY_HEALTH_GROWTH
	return GameConfig.ENEMY_HEALTH_LATE_BASE + (wave_index - 5) * GameConfig.ENEMY_HEALTH_GROWTH_LATE


## 玩家当前的理论 DPS，用来给 Boss 定血量。
## 固定倍率会让 Boss 在成型 build 面前几秒融化，在裸装面前又硬得离谱；
## 按 DPS 反推才能保证每局的 Boss 战都落在「打得动但有压力」的区间。
func _player_dps() -> float:
	var per_shot := GameConfig.BASE_WEAPON_DAMAGE * RunState.total_damage_mult()
	var crit_bonus := RunState.total_crit_chance() * (RunState.crit_mult * (1.0 + RunState.equip_crit_damage) + RunState.total_crit_damage_bonus() - 1.0)
	var shots_per_sec := RunState.total_fire_rate_mult() / GameConfig.BASE_FIRE_INTERVAL
	return per_shot * (1.0 + crit_bonus) * shots_per_sec * RunState.total_projectile_count()


func _wave_speed() -> float:
	return GameConfig.ENEMY_BASE_SPEED + (wave_index - 1) * GameConfig.ENEMY_SPEED_GROWTH


func _wave_damage() -> float:
	return GameConfig.ENEMY_BASE_DAMAGE + (wave_index - 1) * GameConfig.ENEMY_DAMAGE_GROWTH


func spawn_one() -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	var x := _rng.randf_range(GameConfig.ARENA_LEFT + 40.0, GameConfig.ARENA_RIGHT - 40.0)
	enemy.position = Vector2(x, GameConfig.ENEMY_SPAWN_Y - _rng.randf_range(0.0, 60.0))
	var kind := Enemy.Kind.FAST if _roll_fast() else Enemy.Kind.NORMAL
	enemy.setup(_wave_health(), _wave_speed(), _wave_damage(), GameConfig.ENEMY_XP_REWARD,
		wave_index, kind, _roll_archetype())
	add_child(enemy)
	enemy.add_to_group("enemies")


## 按波次概率判定快怪：W4 10% / W6 20% / W8-9 30% / W10 20%。
func _roll_fast() -> bool:
	var chance := 0.0
	match wave_index:
		4:
			chance = 0.10
		6:
			chance = 0.20
		8, 9:
			chance = 0.30
		10:
			chance = 0.20
	if chance <= 0.0:
		return false
	return _rng.randf() < chance


## 按当前波次从已解锁的原型里加权抽取一种。
func _roll_archetype() -> int:
	var total := 0.0
	for archetype_id in ARCHETYPE_WEIGHTS:
		if wave_index >= int(ARCHETYPE_WEIGHTS[archetype_id]["from"]):
			total += float(ARCHETYPE_WEIGHTS[archetype_id]["weight"])
	var pick := _rng.randf() * total
	for archetype_id in ARCHETYPE_WEIGHTS:
		var entry: Dictionary = ARCHETYPE_WEIGHTS[archetype_id]
		if wave_index < int(entry["from"]):
			continue
		pick -= float(entry["weight"])
		if pick <= 0.0:
			return archetype_id
	return EnemyKindDef.Archetype.GRUNT


## 刷出精英 / Boss。
func spawn_special(kind: int) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Enemy
	var x := _rng.randf_range(GameConfig.ARENA_LEFT + 80.0, GameConfig.ARENA_RIGHT - 80.0)
	enemy.position = Vector2(x, GameConfig.ENEMY_SPAWN_Y - 20.0)

	var hp := _wave_health()
	var sp := _wave_speed()
	var dmg := _wave_damage()
	if kind == Enemy.Kind.BOSS:
		# Boss 血量 = max(固定倍率血量, 玩家 DPS × 目标秒数)，并封顶。
		# 只按固定倍率算，成型 build 会几秒融化它；只按 DPS 算，低输出局又会打不死。
		# 所以两者取大再封顶，保证每局都在「打得动但有压力」的区间。
		var base_boss := hp * GameConfig.BOSS_HEALTH_MULT
		var scaled := _player_dps() * GameConfig.BOSS_FIGHT_SECONDS
		hp = minf(maxf(base_boss, scaled), base_boss * GameConfig.BOSS_HEALTH_CAP_MULT)
		sp *= GameConfig.BOSS_SPEED_MULT
		dmg *= GameConfig.BOSS_DAMAGE_MULT
	else:
		hp = GameConfig.ENEMY_HEALTH_LATE_BASE * GameConfig.ELITE_HEALTH_MULT
		sp *= GameConfig.ELITE_SPEED_MULT
		dmg *= GameConfig.ELITE_DAMAGE_MULT

	var affix := -1 if kind == Enemy.Kind.ELITE else Enemy.Affix.NONE
	enemy.setup(hp, sp, dmg, GameConfig.ENEMY_XP_REWARD * 5, wave_index, kind,
		EnemyKindDef.Archetype.GRUNT, affix)
	add_child(enemy)
	enemy.add_to_group("enemies")
	Sfx.play(&"boss")
	GameEvents.notice.emit(enemy.affix_notice())
