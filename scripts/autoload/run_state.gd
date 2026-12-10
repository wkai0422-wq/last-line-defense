extends Node
## 单局运行状态：等级、经验、已获得的装备/天赋等级、生存时间。
## 只在“开始新一局”时重置，避免把状态散落在 UI 与战斗脚本里。

signal xp_changed(current: int, required: int, level: int)
signal level_up(level: int)
signal stat_changed
signal combo_changed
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

## 扩展维度（由升级卡累加；装备层在 recompute_equip_bonus() 中并入）。
var lifesteal: float = 0.0
var fire_range_bonus: float = 0.0
var projectile_speed_bonus: float = 0.0
var slow_on_hit: float = 0.0
var kill_heal: float = 0.0
var crit_damage_bonus: float = 0.0
var armor_pen: float = 0.0
var gold_bonus: float = 0.0
var chain: int = 0
## 弹道反弹次数：子弹撞到边界或飞出射程后折返，每次反弹伤害衰减。
var ricochet: int = 0
## 散射角度加成（弧度）：在基础扇形上额外张开，0 表示只有多重弹道。
var spread_bonus: float = 0.0
## 元素伤害加成（按元素 id 加算，例如 {Element.Type.FIRE: 0.25}）。
var element_damage_bonus: Dictionary = {}
## 角色主元素：玩家子弹默认携带的元素，NONE 表示无属性。
var character_element: int = Element.Type.NONE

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
var equip_lifesteal: float = 0.0
var equip_slow: float = 0.0
var equip_armor_pen: float = 0.0
var equip_gold_mult: float = 0.0
var equip_chain: int = 0
var equip_ricochet: int = 0
var equip_spread: float = 0.0

## 4 个通用装备槽，元素为 EquipItem 或 null。
var equip_slots: Array = [null, null, null, null]

## 主菜单选定的角色 id；start_run() 时由 main 读取并应用，读取后保持不清空
## （重开一局沿用同一角色），仅在返回主菜单时由选择界面覆盖。
var pending_character_id: StringName = &""

## 本局实际生效的角色 id（供 HUD / 结算页显示）。
var character_id: StringName = &""
var character_name: String = ""

## 角色天赋层（由 CharacterData.apply_to_run() 写入，独立于升级卡 / 装备 / 羁绊）。
var talent_damage_mult: float = 1.0
var talent_fire_rate_mult: float = 1.0
var talent_crit_mult: float = 1.0
var talent_crit_chance: float = 0.0
var talent_crit_damage: float = 0.0
var talent_max_health: float = 0.0
var talent_regen: float = 0.0
## 受到伤害的倍率：>1 表示更脆，由玩家受击结算读取。
var talent_damage_taken_mult: float = 1.0
var talent_aura_radius_mult: float = 1.0
var talent_skill_damage_mult: float = 1.0

## 羁绊层（由 Relics 汇总收集品 bonus 后写入）。
var bond_damage_mult: float = 1.0
var bond_fire_rate_mult: float = 1.0
var bond_crit_chance: float = 0.0
var bond_crit_damage: float = 0.0
var bond_max_health: float = 0.0
var bond_regen: float = 0.0
var bond_xp_mult: float = 1.0
var bond_damage_reduction: float = 0.0
var bond_projectile_count: int = 0
var bond_pierce: int = 0
var bond_fire_range: float = 0.0
var bond_projectile_speed: float = 0.0
var bond_pickup: float = 0.0
var bond_lifesteal: float = 0.0
var bond_slow: float = 0.0
var bond_armor_pen: float = 0.0
var bond_gold_mult: float = 0.0
var bond_chain: int = 0
var bond_ricochet: int = 0
var bond_spread: float = 0.0

## 消耗品触发的临时伤害增益（加算层，由 Relics 在持续到期后撤回）。
var temp_damage_buff: float = 0.0

## upgrade_id -> 已叠加层数
var taken_upgrades: Dictionary[StringName, int] = {}

## 本局受击记录（B2 结算归因）：每次有效受击一条，字段为
## {wave, archetype, source, amount, traceable}。amount 为实际扣血，回血不冲减。
var damage_log: Array[Dictionary] = []

## ---- 首局引导（只作用于引导局的第 1 波）----
## 本局是否为引导局。
var guided: bool = false
## 引导首次三选一是否已展示。
var guided_first_pick_shown: bool = false
## 引导首次三选一是否已确认。
var guided_first_pick_done: bool = false
## 引导首次三选一选中的升级 id；首店据此给「延续打法」商品。
var guided_first_pick_id: StringName = &""
## 等待战场验证的强化 id；空表示当前没有待验证的战果。
var guided_demo_id: StringName = &""
## 战果验证的截止战斗秒（恢复战斗后 GUIDED_DEMO_SECONDS 内必须出现可见变化）。
var guided_demo_deadline: float = 0.0
## 战果提示是否已经出现过（只提示一次，避免连续浮字遮住战场）。
var guided_demo_shown: bool = false

## 连击：短时间内连续击杀积攒，提供递增伤害加成。断连（超时或重开）归零。
var combo: int = 0
var combo_timer: float = 0.0


func start_run() -> void:
	level = 1
	xp = 0
	xp_required = GameConfig.XP_BASE_TO_LEVEL
	survival_time = 0.0
	kills = 0
	combo = 0
	combo_timer = 0.0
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
	lifesteal = 0.0
	fire_range_bonus = 0.0
	projectile_speed_bonus = 0.0
	slow_on_hit = 0.0
	kill_heal = 0.0
	crit_damage_bonus = 0.0
	armor_pen = 0.0
	gold_bonus = 0.0
	chain = 0
	ricochet = 0
	spread_bonus = 0.0
	element_damage_bonus.clear()
	character_element = Element.Type.NONE
	gold = 0
	gold_mult = 1.0
	equip_slots = [null, null, null, null]
	_reset_equip_bonus()
	taken_upgrades.clear()
	damage_log.clear()
	guided_first_pick_shown = false
	guided_first_pick_done = false
	guided_first_pick_id = &""
	guided_demo_id = &""
	guided_demo_deadline = 0.0
	guided_demo_shown = false
	_reset_talent_and_bond()
	xp_changed.emit(xp, xp_required, level)
	stat_changed.emit()
	combo_changed.emit()
	gold_changed.emit(gold)


## 记录一次有效受击：wave / archetype / source 供结算归因，amount 为实际扣血。
## traceable=false 表示来源不可追溯（结算页据此退回到「守过该波」目标）。
func record_damage(wave: int, archetype: int, source: int, amount: float, traceable: bool) -> void:
	if amount <= 0.0:
		return
	damage_log.append({
		"wave": wave,
		"archetype": archetype,
		"source": source,
		"amount": amount,
		"traceable": traceable,
	})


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


## 连击：击杀刷新连击窗口，连击越高伤害加成越高（封顶）。
func register_combo() -> void:
	combo += 1
	combo_timer = GameConfig.COMBO_WINDOW
	combo_changed.emit()


## 连击窗口倒计时；归零就断连。由 Main 每帧驱动。
func tick_combo(delta: float) -> void:
	if combo <= 0:
		return
	combo_timer -= delta
	if combo_timer <= 0.0:
		combo = 0
		combo_timer = 0.0
		combo_changed.emit()


## 连击伤害加成：每 5 连击 +10%，封顶 +50%。
func combo_damage_mult() -> float:
	var bonus_steps := floori(float(maxi(combo, 0)) / 5.0)
	return 1.0 + minf(float(bonus_steps) * 0.10, 0.50)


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
		equip_lifesteal += item.bonus_lifesteal
		equip_slow += item.bonus_slow
		equip_armor_pen += item.bonus_armor_pen
		equip_gold_mult += item.bonus_gold_mult
		equip_chain += item.bonus_chain
		equip_ricochet += item.bonus_ricochet
		equip_spread += item.bonus_spread
	# 减伤上限必须在循环外夹取：放在循环内会把每件装备的累计值反复截断，
	# 导致「装备越多减伤反而越低」。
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
	equip_lifesteal = 0.0
	equip_slow = 0.0
	equip_armor_pen = 0.0
	equip_gold_mult = 0.0
	equip_chain = 0
	equip_ricochet = 0
	equip_spread = 0.0


## 重置角色天赋层与羁绊层（开局时调用）。
func _reset_talent_and_bond() -> void:
	talent_damage_mult = 1.0
	talent_fire_rate_mult = 1.0
	talent_crit_mult = 1.0
	talent_crit_chance = 0.0
	talent_crit_damage = 0.0
	talent_max_health = 0.0
	talent_regen = 0.0
	talent_damage_taken_mult = 1.0
	talent_aura_radius_mult = 1.0
	talent_skill_damage_mult = 1.0
	temp_damage_buff = 0.0
	bond_damage_mult = 1.0
	bond_fire_rate_mult = 1.0
	bond_crit_chance = 0.0
	bond_crit_damage = 0.0
	bond_max_health = 0.0
	bond_regen = 0.0
	bond_xp_mult = 1.0
	bond_damage_reduction = 0.0
	bond_projectile_count = 0
	bond_pierce = 0
	bond_fire_range = 0.0
	bond_projectile_speed = 0.0
	bond_pickup = 0.0
	bond_lifesteal = 0.0
	bond_slow = 0.0
	bond_armor_pen = 0.0
	bond_gold_mult = 0.0
	bond_chain = 0
	bond_ricochet = 0
	bond_spread = 0.0


## 把收集品 / 羁绊的 bonus 字典写入 bond_* 层，键名对应 RelicData 的 bonus_* 字段。
func recompute_bond_bonus(bonus: Dictionary) -> void:
	bond_damage_mult = 1.0 + float(bonus.get("bonus_damage_mult", 0.0))
	bond_fire_rate_mult = 1.0 + float(bonus.get("bonus_fire_rate_mult", 0.0))
	bond_crit_chance = float(bonus.get("bonus_crit_chance", 0.0))
	bond_crit_damage = float(bonus.get("bonus_crit_damage", 0.0))
	bond_max_health = float(bonus.get("bonus_max_health", 0.0))
	bond_regen = float(bonus.get("bonus_regen", 0.0))
	bond_xp_mult = 1.0 + float(bonus.get("bonus_xp_mult", 0.0))
	bond_damage_reduction = float(bonus.get("bonus_damage_reduction", 0.0))
	bond_projectile_count = int(bonus.get("bonus_projectile_count", 0))
	bond_pierce = int(bonus.get("bonus_pierce", 0))
	bond_fire_range = float(bonus.get("bonus_fire_range", 0.0))
	bond_projectile_speed = float(bonus.get("bonus_projectile_speed", 0.0))
	bond_pickup = float(bonus.get("bonus_pickup", 0.0))
	bond_lifesteal = float(bonus.get("bonus_lifesteal", 0.0))
	bond_slow = float(bonus.get("bonus_slow", 0.0))
	bond_armor_pen = float(bonus.get("bonus_armor_pen", 0.0))
	bond_gold_mult = float(bonus.get("bonus_gold_mult", 0.0))
	bond_chain = int(bonus.get("bonus_chain", 0))
	bond_ricochet = int(bonus.get("bonus_ricochet", 0))
	bond_spread = float(bonus.get("bonus_spread", 0.0))
	stat_changed.emit()


## 最终生效值（升级卡 × 装备 × 角色天赋 × 羁绊 × 临时增益）。
func total_damage_mult() -> float:
	return damage_mult * equip_damage_mult * talent_damage_mult * bond_damage_mult + temp_damage_buff


func total_fire_rate_mult() -> float:
	return fire_rate_mult * equip_fire_rate_mult * talent_fire_rate_mult * bond_fire_rate_mult


func total_crit_chance() -> float:
	return clampf(crit_chance + equip_crit_chance + talent_crit_chance + bond_crit_chance, 0.0, 1.0)


func total_crit_mult() -> float:
	return crit_mult * talent_crit_mult


func total_max_health_bonus() -> float:
	return max_health_bonus + equip_max_health + talent_max_health + bond_max_health


func total_regen() -> float:
	return regen_per_second + equip_regen + talent_regen + bond_regen


func total_xp_mult() -> float:
	return xp_mult * equip_xp_mult * bond_xp_mult


func total_damage_reduction() -> float:
	return clampf(damage_reduction + equip_damage_reduction + bond_damage_reduction, 0.0, 0.8)


func total_projectile_count() -> int:
	return projectile_count + equip_projectile_count + bond_projectile_count


func total_pierce() -> int:
	return pierce + equip_pierce + bond_pierce


func total_fire_range_mult() -> float:
	return 1.0 + equip_fire_range + fire_range_bonus + bond_fire_range


func total_projectile_speed_mult() -> float:
	return 1.0 + equip_projectile_speed + projectile_speed_bonus + bond_projectile_speed


func total_pickup_mult() -> float:
	return 1.0 + equip_pickup + bond_pickup


func total_lifesteal() -> float:
	return lifesteal + equip_lifesteal + bond_lifesteal


func total_slow_on_hit() -> float:
	return clampf(slow_on_hit + equip_slow + bond_slow, 0.0, 0.7)


func total_armor_pen() -> float:
	return clampf(armor_pen + equip_armor_pen + bond_armor_pen, 0.0, 0.9)


func total_crit_damage_bonus() -> float:
	return crit_damage_bonus + equip_crit_damage + talent_crit_damage + bond_crit_damage


func total_chain() -> int:
	return chain + equip_chain + bond_chain


## 弹道反弹次数（升级卡 + 装备 + 羁绊），上限 3 次防止无脑刷屏。
func total_ricochet() -> int:
	return clampi(ricochet + equip_ricochet + bond_ricochet, 0, 3)


## 额外散射角度（弧度）。基础扇形由弹道数量决定，这里叠加装备与羁绊的额外张角。
func total_spread() -> float:
	return maxf(0.0, spread_bonus + equip_spread + bond_spread)


## 当前元素对该敌人的伤害倍率（克制 1.5 倍、被克制 0.6 倍、同属性 0.6 倍）。
func element_multiplier(defend_element: int) -> float:
	var mult := Element.multiplier(character_element, defend_element)
	var bonus := float(element_damage_bonus.get(character_element, 0.0))
	return mult * (1.0 + bonus)


func total_gold_mult() -> float:
	return (1.0 + gold_bonus) * (1.0 + equip_gold_mult) * (1.0 + bond_gold_mult)


## 受到伤害的实际倍率（角色天赋层）；由玩家受击结算读取。
func total_damage_taken_mult() -> float:
	return talent_damage_taken_mult


func record_upgrade(upgrade_id: StringName) -> void:
	taken_upgrades[upgrade_id] = taken_upgrades.get(upgrade_id, 0) + 1


func upgrade_stacks(upgrade_id: StringName) -> int:
	return taken_upgrades.get(upgrade_id, 0)


func _required_for_level(current_level: int) -> int:
	return GameConfig.XP_BASE_TO_LEVEL + (current_level - 1) * GameConfig.XP_GROWTH


# ---------------------------------------------------------------- 局外成长（永久升级）

## 局外「财富嗅觉」的金币倍率。局内金币加成（升级卡 / 装备词条）走 total_gold_mult()，
## 两者只在 gold_gain() 里合并一次，避免重复计数。
var gold_mult: float = 1.0


## 把永久升级叠加到本局基础值上。必须在 start_run() 之后调用，
## 由 Main.start_new_run() 负责，保证单测直接调 start_run() 时仍是纯净基线。
func apply_meta_bonuses(save: Node) -> void:
	gold_mult = 1.0
	if save == null:
		return

	var power := int(save.call(&"upgrade_level", MetaUpgrade.POWER))
	var rapid := int(save.call(&"upgrade_level", MetaUpgrade.RAPID))
	var vigor := int(save.call(&"upgrade_level", MetaUpgrade.VIGOR))
	var fortune := int(save.call(&"upgrade_level", MetaUpgrade.FORTUNE))
	var insight := int(save.call(&"upgrade_level", MetaUpgrade.INSIGHT))
	var arsenal := int(save.call(&"upgrade_level", MetaUpgrade.ARSENAL))

	damage_mult += MetaUpgrade.effect_for(MetaUpgrade.POWER, power)
	fire_rate_mult += MetaUpgrade.effect_for(MetaUpgrade.RAPID, rapid)
	max_health_bonus += MetaUpgrade.effect_for(MetaUpgrade.VIGOR, vigor)
	xp_mult += MetaUpgrade.effect_for(MetaUpgrade.INSIGHT, insight)
	gold_mult += MetaUpgrade.effect_for(MetaUpgrade.FORTUNE, fortune)

	if arsenal > 0:
		equip_slots[0] = EquipPool.new().roll(1)
	recompute_equip_bonus()
	stat_changed.emit()


## 拾取金币的唯一结算入口：局外倍率 × 局内倍率。
func gold_gain(amount: int) -> int:
	return maxi(0, int(round(float(amount) * gold_mult * total_gold_mult())))


# ---------------------------------------------------------------- 结算归因（B2）

## 最后一波的总实际扣血与按来源拆分的扣血。
## 返回 {wave, total, by_archetype: {archetype: amount}, hits, traceable}。
func damage_summary() -> Dictionary:
	var by_archetype := {}
	var total := 0.0
	var hits := 0
	var traceable := true
	var last_wave := 0
	for entry in damage_log:
		last_wave = maxi(last_wave, int(entry["wave"]))
	for entry in damage_log:
		if int(entry["wave"]) != last_wave:
			continue
		var amount := float(entry["amount"])
		total += amount
		hits += 1
		if not bool(entry["traceable"]):
			traceable = false
			continue
		var key := int(entry["archetype"])
		by_archetype[key] = float(by_archetype.get(key, 0.0)) + amount
	return {
		"wave": last_wave,
		"total": total,
		"by_archetype": by_archetype,
		"hits": hits,
		"traceable": traceable,
	}


## 装甲敌人（重甲兵）在最后一波的伤害占比；样本不足或来源缺失时返回 -1。
func armor_damage_share() -> float:
	var summary := damage_summary()
	var total := float(summary["total"])
	if not bool(summary["traceable"]) or int(summary["hits"]) < GameConfig.ARMOR_HINT_MIN_HITS:
		return -1.0
	if total <= 0.0:
		return -1.0
	var by_archetype: Dictionary = summary["by_archetype"]
	var armor := float(by_archetype.get(EnemyKindDef.Archetype.BRUTE, 0.0))
	return armor / total
