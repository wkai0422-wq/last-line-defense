extends Node
## 单局运行状态：等级、经验、已获得的装备/天赋等级、生存时间。
## 只在“开始新一局”时重置，避免把状态散落在 UI 与战斗脚本里。

signal xp_changed(current: int, required: int, level: int)
signal level_up(level: int)
signal stat_changed
signal gold_changed(current: int)

var level: int = 1
var xp: int = 0
var xp_required: int = GameConfig.XP_BASE_TO_LEVEL
var survival_time: float = 0.0
var kills: int = 0
var is_run_active: bool = false
var gold: int = 0

## 累计属性加成，由升级卡片累加。
var damage_mult: float = 1.0
var fire_rate_mult: float = 1.0
var projectile_count: int = 1
var crit_chance: float = 0.0
var crit_mult: float = 2.0
var pierce: int = 0
var max_health_bonus: float = 0.0
var regen_per_second: float = 0.0
var xp_mult: float = 1.0
var damage_reduction: float = 0.0

## 装备层加成（与升级卡分开累加，最后合并生效）。
var equip_damage_mult: float = 1.0
var equip_fire_rate_mult: float = 1.0
var equip_crit_chance: float = 0.0
var equip_crit_damage: float = 0.0
var equip_max_health: float = 0.0
var equip_regen: float = 0.0
var equip_xp_mult: float = 1.0
var equip_damage_reduction: float = 0.0
var equip_projectile_count: int = 0
var equip_pierce: int = 0
var equip_fire_range: float = 0.0
var equip_projectile_speed: float = 0.0
var equip_pickup: float = 0.0

## 4 个通用装备槽，元素为 EquipItem 或 null。
var equip_slots: Array = [null, null, null, null]

## upgrade_id -> 已叠加层数
var taken_upgrades: Dictionary[StringName, int] = {}


func start_run() -> void:
	level = 1
	xp = 0
	xp_required = GameConfig.XP_BASE_TO_LEVEL
	survival_time = 0.0
	kills = 0
	is_run_active = true
	damage_mult = 1.0
	fire_rate_mult = 1.0
	projectile_count = 1
	crit_chance = 0.0
	crit_mult = 2.0
	pierce = 0
	max_health_bonus = 0.0
	regen_per_second = 0.0
	xp_mult = 1.0
	damage_reduction = 0.0
	gold = 0
	equip_slots = [null, null, null, null]
	_reset_equip_bonus()
	taken_upgrades.clear()
	xp_changed.emit(xp, xp_required, level)
	stat_changed.emit()
	gold_changed.emit(gold)


func end_run() -> void:
	is_run_active = false


func tick(delta: float) -> void:
	if is_run_active:
		survival_time += delta


func add_xp(amount: int) -> void:
	if not is_run_active:
		return
	var gained := int(round(amount * total_xp_mult()))
	xp += gained
	while xp >= xp_required:
		xp -= xp_required
		level += 1
		xp_required = _required_for_level(level)
		level_up.emit(level)
	xp_changed.emit(xp, xp_required, level)


func register_kill() -> void:
	kills += 1


func add_gold(amount: int) -> void:
	if not is_run_active:
		return
	gold = maxi(0, gold + amount)
	gold_changed.emit(gold)


func try_spend_gold(amount: int) -> bool:
	if amount <= 0:
		return true
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit(gold)
	return true


## 把装备层加成并入总加成；每次装备变化后调用。
func recompute_equip_bonus() -> void:
	_reset_equip_bonus()
	for item in equip_slots:
		if item == null:
			continue
		equip_damage_mult += item.bonus_damage_mult
		equip_fire_rate_mult += item.bonus_fire_rate_mult
		equip_crit_chance += item.bonus_crit_chance
		equip_crit_damage += item.bonus_crit_damage
		equip_max_health += item.bonus_max_health
		equip_regen += item.bonus_regen
		equip_xp_mult += item.bonus_xp_mult
		equip_damage_reduction += item.bonus_damage_reduction
		equip_projectile_count += item.bonus_projectile_count
		equip_pierce += item.bonus_pierce
		equip_fire_range += item.bonus_fire_range
		equip_projectile_speed += item.bonus_projectile_speed
		equip_pickup += item.bonus_pickup
	equip_damage_reduction = minf(equip_damage_reduction, 0.6)
	stat_changed.emit()


func _reset_equip_bonus() -> void:
	equip_damage_mult = 1.0
	equip_fire_rate_mult = 1.0
	equip_crit_chance = 0.0
	equip_crit_damage = 0.0
	equip_max_health = 0.0
	equip_regen = 0.0
	equip_xp_mult = 1.0
	equip_damage_reduction = 0.0
	equip_projectile_count = 0
	equip_pierce = 0
	equip_fire_range = 0.0
	equip_projectile_speed = 0.0
	equip_pickup = 0.0


## 最终生效值（升级卡 × 装备）。
func total_damage_mult() -> float:
	return damage_mult * equip_damage_mult


func total_fire_rate_mult() -> float:
	return fire_rate_mult * equip_fire_rate_mult


func total_crit_chance() -> float:
	return clampf(crit_chance + equip_crit_chance, 0.0, 1.0)


func total_max_health_bonus() -> float:
	return max_health_bonus + equip_max_health


func total_regen() -> float:
	return regen_per_second + equip_regen


func total_xp_mult() -> float:
	return xp_mult * equip_xp_mult


func total_damage_reduction() -> float:
	return clampf(damage_reduction + equip_damage_reduction, 0.0, 0.8)


func total_projectile_count() -> int:
	return projectile_count + equip_projectile_count


func total_pierce() -> int:
	return pierce + equip_pierce


func total_fire_range_mult() -> float:
	return 1.0 + equip_fire_range


func total_projectile_speed_mult() -> float:
	return 1.0 + equip_projectile_speed


func total_pickup_mult() -> float:
	return 1.0 + equip_pickup


func record_upgrade(upgrade_id: StringName) -> void:
	taken_upgrades[upgrade_id] = taken_upgrades.get(upgrade_id, 0) + 1


func upgrade_stacks(upgrade_id: StringName) -> int:
	return taken_upgrades.get(upgrade_id, 0)


func _required_for_level(current_level: int) -> int:
	return GameConfig.XP_BASE_TO_LEVEL + (current_level - 1) * GameConfig.XP_GROWTH
