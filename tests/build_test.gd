extends Node
## 角色 / 羁绊 / 道具数据层验收：加载、apply_to_run、档位边界、recompute、
## 消耗品效果与 RunState 四层合并。
## 运行：godot_console --headless --path F:\Godot res://tests/build_test.tscn

const CHARACTER_DIR := "res://resources/characters"
const BONDS_DIR := "res://resources/bonds"

var _pass := 0
var _fail := 0


func _ready() -> void:
	RunState.start_run()
	_test_character_load()
	_test_character_distinct()
	_test_apply_to_run()
	_test_bond_active_tier_boundaries()
	_test_bonds_recompute()
	_test_relics_collect_and_tag_counts()
	_test_consumable_effect()
	_test_runstate_layer_merge()

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _near(a: float, b: float, eps: float = 0.0001) -> bool:
	return absf(a - b) <= eps


# ---------------------------------------------------------------- 角色加载

func _test_character_load() -> void:
	print("[角色加载]")
	var pool := CharacterPool.new()
	pool.load_from_dir(CHARACTER_DIR)
	var all := pool.all()
	_check(all.size() == 3, "加载到 3 个角色（实得 %d）" % all.size())

	var ids := {}
	for c in all:
		ids[c.id] = true
		_check(c.id != &"" and c.display_name != "" and c.description != "",
			"角色 %s 的 id/名称/描述非空" % c.id)
		_check(c.talent_name != "" and c.talent_positive != "", "角色 %s 天赋完整" % c.display_name)
	_check(ids.size() == all.size(), "角色 id 互不重复")

	var blade := pool.get_by_id(&"blade")
	var guardian := pool.get_by_id(&"guardian")
	var arcanist := pool.get_by_id(&"arcanist")
	_check(blade != null and guardian != null and arcanist != null, "三个角色按 id 可查询")
	_check(pool.get_by_id(&"nonexistent") == null, "未知 id 返回 null")


func _test_character_distinct() -> void:
	print("[三个角色定位差异]")
	var pool := CharacterPool.new()
	pool.load_from_dir(CHARACTER_DIR)
	var blade := pool.get_by_id(&"blade")
	var guardian := pool.get_by_id(&"guardian")
	var arcanist := pool.get_by_id(&"arcanist")

	_check(blade.start_damage_mult > guardian.start_damage_mult
		and blade.start_damage_mult > arcanist.start_damage_mult,
		"断刃初始伤害最高（%.2f）" % blade.start_damage_mult)
	_check(blade.talent_crit_mult > 1.0, "断刃天赋暴击倍率 ×%.1f" % blade.talent_crit_mult)

	_check(guardian.start_max_health > 0.0 and guardian.start_regen > 0.0,
		"铁壁高生命 +%.0f 回血 +%.1f" % [guardian.start_max_health, guardian.start_regen])
	_check(guardian.talent_regen > 0.0 and guardian.talent_damage_taken_mult > 1.0,
		"铁壁天赋持续回血但受伤 ×%.2f" % guardian.talent_damage_taken_mult)

	_check(arcanist.talent_aura_radius_mult > guardian.talent_aura_radius_mult,
		"秘术师光环范围 ×%.1f 最大" % arcanist.talent_aura_radius_mult)
	_check(arcanist.talent_skill_damage_mult > 1.0, "秘术师技能伤害 ×%.1f" % arcanist.talent_skill_damage_mult)
	_check(arcanist.start_damage_mult < 0.0, "秘术师普攻偏弱（%.2f）" % arcanist.start_damage_mult)


func _test_apply_to_run() -> void:
	print("[apply_to_run 写入 RunState]")
	RunState.start_run()
	var pool := CharacterPool.new()
	pool.load_from_dir(CHARACTER_DIR)
	var guardian := pool.get_by_id(&"guardian")

	var hp_before := RunState.max_health_bonus
	var regen_before := RunState.regen_per_second
	var dr_before := RunState.damage_reduction
	guardian.apply_to_run(RunState)

	_check(RunState.character_id == guardian.id, "character_id 写入 = %s" % RunState.character_id)
	_check(_near(RunState.max_health_bonus, hp_before + guardian.start_max_health),
		"生命加成 = %.0f + %.0f" % [hp_before, guardian.start_max_health])
	_check(_near(RunState.regen_per_second, regen_before + guardian.start_regen),
		"回血 = %.1f + %.1f" % [regen_before, guardian.start_regen])
	_check(_near(RunState.damage_reduction, dr_before + guardian.start_damage_reduction),
		"减伤写入升级卡层")
	_check(_near(RunState.talent_regen, guardian.talent_regen), "天赋回血写入天赋层")
	_check(_near(RunState.talent_damage_taken_mult, guardian.talent_damage_taken_mult),
		"受伤倍率写入天赋层")
	_check(_near(RunState.total_max_health_bonus(), guardian.start_max_health),
		"total_max_health_bonus 合并角色初始 + 天赋层")

	# 换角色：清空后再应用断刃，天赋层应更新
	RunState.start_run()
	var blade := pool.get_by_id(&"blade")
	blade.apply_to_run(RunState)
	_check(RunState.character_id == blade.id, "换角色后 character_id 更新")
	_check(_near(RunState.talent_crit_mult, blade.talent_crit_mult), "断刃暴击倍率天赋生效")
	_check(_near(RunState.total_crit_mult(), 2.0 * blade.talent_crit_mult),
		"total_crit_mult = 基准 ×%.1f" % blade.talent_crit_mult)
	RunState.start_run()


# ---------------------------------------------------------------- 羁绊档位

func _test_bond_active_tier_boundaries() -> void:
	print("[BondData 档位边界]")
	var fire := load("res://resources/bonds/fire.tres") as BondData
	_check(fire != null, "fire.tres 加载为 BondData")
	_check(fire.tiers.size() == 3, "烈焰羁绊有 3 档")
	_check(fire.active_tier(0) == 0, "0 个未激活")
	_check(fire.active_tier(1) == 0, "1 个未达 2 档阈值，未激活")
	_check(fire.active_tier(2) == 1, "2 个激活第 1 档")
	_check(fire.active_tier(3) == 2, "3 个激活第 2 档")
	_check(fire.active_tier(4) == 3, "4 个激活第 3 档")
	_check(fire.active_tier(10) == 3, "10 个仍封顶第 3 档")

	var t1 := fire.bonus_at_tier(1)
	var t2 := fire.bonus_at_tier(2)
	_check(float(t1.get("bonus_damage_mult", 0.0)) > 0.0, "第 1 档含伤害加成")
	_check(float(t2.get("bonus_fire_rate_mult", 0.0)) > 0.0, "第 2 档含射速加成")
	_check(fire.bonus_at_tier(0).is_empty(), "第 0 档无 bonus")
	_check(fire.bonus_at_tier(99).is_empty(), "越界档位无 bonus")
	_check(fire.tier_count(1) == 2 and fire.tier_count(3) == 4, "档位阈值 2/4 正确")


func _test_bonds_recompute() -> void:
	print("[Bonds.recompute 汇总]")
	Bonds.load_bonds()
	_check(Bonds.bonds.size() == 6, "加载到 6 条羁绊（实得 %d）" % Bonds.bonds.size())

	Bonds.recompute({"fire": 3, "guard": 1})
	var actives := Bonds.active_bonds()
	_check(actives.size() == 1, "只有烈焰激活（实得 %d）" % actives.size())
	_check(Bonds.tier_of(&"bond_fire") == 2, "烈焰激活第 2 档")
	_check(Bonds.tier_of(&"bond_guard") == 0, "守护 1 个未激活")

	var total := Bonds.total_bonus()
	_check(_near(float(total.get("bonus_fire_rate_mult", 0.0)), 0.1), "第 2 档射速 +10% 汇总")
	_check(float(total.get("bonus_damage_mult", 0.0)) == 0.0, "第 2 档不含额外伤害（仅第 1 档有）")

	Bonds.recompute({"ice": 4, "berserk": 2, "hunter": 3})
	_check(Bonds.active_bonds().size() == 3, "3 条羁绊激活")
	var total2 := Bonds.total_bonus()
	_check(int(total2.get("bonus_pierce", 0)) == 1, "霜寒第 3 档穿透 +1 汇总")
	_check(_near(float(total2.get("bonus_regen", 0.0)), 0.5), "血契第 1 档回血汇总")
	_check(_near(float(total2.get("bonus_crit_chance", 0.0)), 0.05), "疾风第 3 档暴击汇总")

	Bonds.recompute({})
	_check(Bonds.active_bonds().is_empty(), "清空后无激活羁绊")
	_check(Bonds.total_bonus().is_empty(), "清空后无 bonus")


# ---------------------------------------------------------------- 道具与标签

func _test_relics_collect_and_tag_counts() -> void:
	print("[Relics 收集与标签计数]")
	RunState.start_run()
	Relics.reset()

	var ember := load("res://resources/relics/ember_heart.tres") as RelicData
	var flame := load("res://resources/relics/flame_sigil.tres") as RelicData
	var bulwark := load("res://resources/relics/bulwark_plate.tres") as RelicData
	Relics.collect(ember)
	Relics.collect(flame)
	Relics.collect(bulwark)

	var counts := Relics.tag_counts()
	_check(int(counts.get("fire", 0)) == 2, "fire 标签计数 = 2")
	_check(int(counts.get("guard", 0)) == 1, "guard 标签计数 = 1")
	_check(Relics.owned.size() == 3, "已收集 3 件收集品")

	_check(Bonds.tier_of(&"bond_fire") == 1, "2 个 fire 触发烈焰第 1 档")
	_check(Bonds.tier_of(&"bond_guard") == 0, "1 个 guard 未触发守护")

	var total := Bonds.total_bonus()
	_check(_near(float(total.get("bonus_damage_mult", 0.0)), 0.1), "烈焰第 1 档伤害 +10%")
	_check(Relics.collectible_bonus().has("bonus_damage_mult"), "收集品 bonus 汇总含伤害字段")

	# 收集信号
	var collected := [null]
	var on_collected := func(r: RelicData) -> void:
		collected[0] = r
	Relics.relic_collected.connect(on_collected)
	var potion := load("res://resources/relics/healing_draught.tres") as RelicData
	Relics.collect(potion)
	_check(collected[0] == potion, "消耗品 collect 也发信号")
	_check(Relics.owned.size() == 3, "消耗品不入库（仍 3 件）")
	Relics.relic_collected.disconnect(on_collected)
	Relics.reset()
	_check(Relics.owned.is_empty() and Relics.tag_counts().is_empty(), "reset 清空收集品")


func _test_consumable_effect() -> void:
	print("[消耗品使用]")
	RunState.start_run()
	var heal := load("res://resources/relics/healing_draught.tres") as RelicData
	_check(heal.is_consumable(), "回春药剂是消耗品")

	var player := Player.new()
	add_child(player)
	player.add_to_group("player")
	player.max_health = 100.0
	player.health = 50.0
	Relics.use_consumable(heal)
	_check(_near(player.health, 90.0), "回血 40 后生命 = %.0f" % player.health)
	_check(_near(RunState.temp_damage_buff, 0.0), "回血药不加伤害")

	var fury := load("res://resources/relics/fury_elixir.tres") as RelicData
	Relics.use_consumable(fury)
	_check(_near(RunState.temp_damage_buff, 0.4), "狂怒药剂临时伤害 +40%")
	_check(RunState.total_damage_mult() > RunState.damage_mult, "临时增益计入总伤害")
	Relics.reset()
	RunState.start_run()


func _test_runstate_layer_merge() -> void:
	print("[RunState 四层合并]")
	RunState.start_run()
	var pool := CharacterPool.new()
	pool.load_from_dir(CHARACTER_DIR)
	pool.get_by_id(&"arcanist").apply_to_run(RunState)

	# 装备层
	var item := EquipItem.new()
	item.bonus_damage_mult = 0.2
	RunState.equip_slots[0] = item
	RunState.recompute_equip_bonus()

	# 羁绊层
	Relics.reset()
	Relics.collect(load("res://resources/relics/ember_heart.tres"))
	Relics.collect(load("res://resources/relics/flame_sigil.tres"))

	# 期望：升级卡 0.75（秘术师初始伤害 ×0.75）× 装备 1.2 × 天赋 1.0 × 羁绊 (1+0.27 收集品+0.10 烈焰第1档) + 临时 0
	var expected := 0.75 * 1.2 * 1.0 * (1.0 + 0.27 + 0.10)
	_check(_near(RunState.total_damage_mult(), expected),
		"总伤害合并四层 = %.4f（期望 %.4f）" % [RunState.total_damage_mult(), expected])

	# 回血合并角色初始 + 天赋 + 羁绊
	var arcanist := pool.get_by_id(&"arcanist")
	var frost_shard := load("res://resources/relics/frost_shard.tres") as RelicData
	_check(frost_shard != null, "霜寒碎片可加载")
	_check(RunState.total_regen() >= arcanist.talent_regen, "总回血含角色天赋层")
	# 秘术师天赋只影响光环，但角色本身带 1.35 倍射程（远程法师定位），
	# 所以这里断言的是「射程等于角色配置值」而不是「等于基准 1.0」。
	_check(_near(RunState.total_fire_range_mult(), arcanist.start_fire_range_mult),
		"秘术师射程 = 角色配置 %.2f（实得 %.2f）" % [
			arcanist.start_fire_range_mult, RunState.total_fire_range_mult()])

	var guard_dr := RunState.total_damage_reduction()
	_check(guard_dr >= 0.0, "总减伤非负")
	_check(_near(RunState.total_damage_taken_mult(), 1.0), "秘术师受伤倍率 ×1.0")
	_runstate_merge_crit()
	RunState.start_run()
	Relics.reset()


func _runstate_merge_crit() -> void:
	# 断刃天赋暴击倍率 ×2，叠加基准 2.0 = 4.0
	RunState.start_run()
	var pool := CharacterPool.new()
	pool.load_from_dir(CHARACTER_DIR)
	pool.get_by_id(&"blade").apply_to_run(RunState)
	_check(_near(RunState.total_crit_mult(), 4.0), "断刃 total_crit_mult = 4.0")
	Relics.reset()
