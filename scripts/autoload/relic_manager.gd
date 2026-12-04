extends Node
## 局内道具管理器（autoload 名 Relics）：持有已收集的羁绊收集品，
## 提供标签计数（喂给 Bonds）与收集品总 bonus，消耗品在此立即结算。

signal relic_collected(relic: RelicData)

## 已收集的羁绊收集品（不含一次性消耗品）。
var owned: Array[RelicData] = []


## 收集一个道具：收集品永久持有并重算羁绊，消耗品不入库。
func collect(relic: RelicData) -> void:
	if relic == null:
		return
	if relic.is_consumable():
		# 消耗品拾取即用：回血 / 临时增伤当场结算，不入库。
		use_consumable(relic)
		return
	owned.append(relic)
	# 用 set_source 只更新「道具」这一来源，技能标签仍然保留，不会被覆盖掉。
	Bonds.set_source(&"relics", tag_counts())
	_run_state().recompute_bond_bonus(_merged_bonus())
	relic_collected.emit(relic)


## 收集品加成 + 已激活羁绊加成，合并成一份 bonus 字典交给 RunState。
## 分开算再合并，是因为羁绊档位由 Bonds 判定，与收集品自身词条互不相干。
func _merged_bonus() -> Dictionary:
	var total: Dictionary = collectible_bonus()
	var bond_bonus: Dictionary = Bonds.total_bonus()
	for key in bond_bonus:
		total[key] = float(total.get(key, 0.0)) + float(bond_bonus[key])
	return total


## 立即使用一个消耗品：回血 + 临时伤害增益。
func use_consumable(relic: RelicData) -> void:
	if relic == null or not relic.is_consumable():
		return
	if relic.heal_amount > 0.0:
		for node in _run_state().get_tree().get_nodes_in_group("player"):
			node.heal(relic.heal_amount)
	if relic.damage_buff > 0.0:
		var run := _run_state()
		run.temp_damage_buff += relic.damage_buff
		run.stat_changed.emit()
		_schedule_buff_expiry(relic.damage_buff, relic.duration)
	relic_collected.emit(relic)


## 汇总所有已收集收集品的标签计数。
func tag_counts() -> Dictionary:
	var counts: Dictionary = {}
	for relic in owned:
		for tag in relic.tags:
			counts[tag] = int(counts.get(tag, 0)) + 1
	return counts


## 汇总所有已收集收集品的 bonus_* 字段（key 对应 RunState 的 bond 层读取名）。
func collectible_bonus() -> Dictionary:
	var total: Dictionary = {}
	for relic in owned:
		_add_bonus(total, relic)
	return total


func reset() -> void:
	owned.clear()
	Bonds.set_source(&"relics", {})
	_run_state().recompute_bond_bonus({})


## 把单个收集品的非零 bonus 字段并入 total。
func _add_bonus(total: Dictionary, relic: RelicData) -> void:
	var fields := [
		"bonus_damage_mult", "bonus_fire_rate_mult", "bonus_crit_chance",
		"bonus_crit_damage", "bonus_max_health", "bonus_regen", "bonus_xp_mult",
		"bonus_damage_reduction", "bonus_projectile_count", "bonus_pierce",
		"bonus_fire_range", "bonus_projectile_speed", "bonus_pickup",
		"bonus_lifesteal", "bonus_slow", "bonus_armor_pen",
		"bonus_gold_mult", "bonus_chain", "bonus_ricochet", "bonus_spread",
	]
	for field in fields:
		var value: Variant = relic.get(field)
		if value is float and not is_zero_approx(value):
			total[field] = float(total.get(field, 0.0)) + float(value)
		elif value is int and int(value) != 0:
			total[field] = int(total.get(field, 0)) + int(value)


## 临时伤害增益到期后撤回对应增量。
func _schedule_buff_expiry(amount: float, duration: float) -> void:
	var timer := _run_state().get_tree().create_timer(maxf(duration, 0.01))
	timer.timeout.connect(func() -> void:
		var run := _run_state()
		run.temp_damage_buff = maxf(0.0, run.temp_damage_buff - amount)
		run.stat_changed.emit())


func _run_state() -> Node:
	return get_node("/root/RunState")
