# Build 系统 P0 落地单（基于实测复核，非推算）

复核时间：2026-12-07。环境 Godot 4.7.2 headless，探针脚本用完即删，git status 干净。
测试基线：`pwsh -File tests/run_all.ps1` → **全部测试通过**（19 组，含新增 summon_aura_test 8 项）。**测试全绿但下面这些问题一个都测不出来**——这是本轮最重要的一句话。

---

## 一句话结论

骨架（数据层 / 羁绊 / 道具 / 光环实体 / 召唤物实体）已经能跑，但**「学了技能到底加了多少」这条链路整条是断的**。现在玩家点技能卡，只有 4 个召唤技能和 2 个光环技能真的产生伤害；9 个被动技能、2 个功能光环、3 个角色天赋全是死卡。

---

## P0-1 被动技能属性零消费（最严重，9 张卡全废）

`grep -rn "stat_bonus_key" --include=*.gd scripts/` 只命中 `scripts/data/skill_data.gd:27`（声明）、`:85-86`（拼描述）、`:92`（label）。**零消费点。**
`scripts/game/main.gd:_on_skill_chosen()` 只做 `_sync_bonds_from_skills()` + notice，不累加任何属性。

探针实测：`Skills.learn(body_iron_skin)` ×3 → `Skills.level_of == 3`，但 `RunState.total_damage_reduction()` 仍 **0.0**（期望 0.12）。

受影响的 9 个技能：

| id | max_lv | stat_bonus_key | 每级 |
|---|---|---|---|
| body_iron_skin | 6 | damage_reduction | 0.04 |
| body_golden_bell | 3 | damage_reduction | 0.10 |
| body_blood_rage | 5 | fire_rate_mult | 0.08 |
| body_breath | 6 | regen_per_second | 0.50 |
| phys_rapid_shot | 6 | fire_rate_mult | 0.10 |
| phys_heavy_bolt | 6 | damage_mult | 0.12 |
| single_boss_slayer | 3 | damage_mult | 0.25 |
| phys_armor_pierce | 5 | pierce | 1.00 |
| phys_executioner | 3 | crit_chance | 0.08 |

**修法（必须照这个做，别用别的）**：不要在 `_on_skill_chosen()` 里 `+=` 到 RunState——升级会重复叠加。改成 RunState 新增 `skill_bonus(key: StringName) -> float`，遍历 `Skills.learned` 把同 key 的 `stat_bonus_per_level × level` 求和，然后在各 `total_*()` 里加进去。

```gdscript
# scripts/autoload/run_state.gd
func skill_bonus(key: StringName) -> float:
	var sum := 0.0
	if not is_instance_valid(Skills):
		return 0.0
	for id in Skills.learned.keys():
		var s: SkillData = Skills.get_skill(id)
		if s != null and s.stat_bonus_key == key:
			sum += s.stat_bonus_per_level * float(Skills.level_of(id))
	return sum
```

然后 `total_damage_mult()` / `total_fire_rate_mult()` / `total_regen()` / `total_damage_reduction()` / `total_pierce()` / `total_crit_chance()` 各自加一项 `skill_bonus(&"对应key")`。注意 `total_damage_reduction()` 已有 0.8 上限、`total_crit_chance()` 已有 [0,1] 夹紧，加进去即可。

---

## P0-2 秘术师天赋完全无效

`talent_skill_damage_mult` / `talent_aura_radius_mult` 在 `scripts/combat/`、`scripts/game/` 下**零消费**（只在 `character_data.gd:75-76` 赋值、`character_select.gd` 展示、`tests/build_test.gd` 断言存在）。

探针：秘术师 `talent_skill_damage_mult = 1.8`、`talent_aura_radius_mult = 1.6`，但 `RunState.total_damage_mult()` 仍是 1.0，技能伤害一点没加。

三处结算点全都不读天赋：
- `scripts/combat/skill_runner.gd:73` 光环半径写死 `maxf(60.0, skill.aura_radius_per_level * lv)`
- `scripts/combat/skill_runner.gd:95` 召唤物伤害写死 `skill.summon_damage_per_level * lv`
- `scripts/combat/skill_runner.gd:160` 技能伤害写死 `skill.damage_per_level * lv`

**修法**：加一个统一入口，三处都走它。

```gdscript
# scripts/autoload/run_state.gd
## 技能类伤害（主动技能/召唤物/光环）的统一缩放：天赋 × 全局平衡旋钮。
func skill_damage_scale() -> float:
	return talent_skill_damage_mult * GameConfig.SKILL_DAMAGE_SCALE

func skill_aura_radius(per_level: float, lv: int) -> float:
	return maxf(60.0, per_level * lv * talent_aura_radius_mult)
```

---

## P0-3 断刃天赋「暴击伤害 ×2.0」无效

`RunState.total_crit_mult()`（`scripts/autoload/run_state.gd:334-335` = `crit_mult * talent_crit_mult`）返回 4.0，但 `scripts/combat/player.gd:133` 实际写的是：

```gdscript
dmg *= RunState.crit_mult * (1.0 + RunState.equip_crit_damage) + RunState.total_crit_damage_bonus()
```

完全绕过 `total_crit_mult()`。探针实测实际倍率 **2.0**，天赋没吃到。

**修法**：`player.gd:133` 改成 `dmg *= RunState.total_crit_mult() + RunState.total_crit_damage_bonus()`，并让 `total_crit_mult()` 自己乘上 `(1.0 + equip_crit_damage)`。

---

## P0-4 战鼓 / 圣域是「有圈没效果」的空卡

`is_passive` 已由实现方改成 `false`，实体能生成了（`summon_aura_test` 8 项全过，实测学光环后场上光环 0→1）。但 `scripts/combat/aura.gd` **只有一条伤害通路**：`_tick()` 里 `enemy.take_damage(damage_per_sec * tick_interval)`。

而这两张卡的 `aura_damage_per_level = 0.00`：
- `aura_war_drum`：radius 12/lv，damage 0/lv
- `aura_sanctuary`：radius 20/lv，damage 0/lv

设计定义（`design/build-system.md:296-297`）：
- 战鼓 = 光环内自身**攻速 +5%/级**，`加成 = 5% × level × (120 / 实际半径)`
- 圣域 = 光环内**每秒回血 +1.2、减伤 +3%**

**修法**：`Aura` 增加功能型分支（`enum AuraKind { DAMAGE, FIRE_RATE, HEAL }`），`SkillData` 增加 `aura_effect_kind` 与 `aura_effect_per_level` 两个字段，`aura.gd` 按 kind 分流。功能型光环不 tick 敌人，改成在玩家 `_process()` 里读 `RunState` 的临时层（新加 `aura_fire_rate_bonus` / `aura_regen_bonus` / `aura_damage_reduction` 三个字段，每帧由 SkillRunner 重算），别直接改 `damage_mult` 之类的持久值。

另外两张伤害光环半径也偏小：烈焰 Lv6 = 108px、霜寒 Lv6 = 96px，对 720 宽屏太小。建议 `aura_radius_per_level` 烈焰 18→28、霜寒 16→24。

---

## P0-5 召唤物不吃任何乘子，敌人也不打它

`scripts/combat/summon.gd` 内 **`RunState` 零引用**（`grep -c RunState` = 0）。`skill_runner.gd:89` 只做 `dmg := maxf(1.0, skill.summon_damage_per_level * lv)` 就塞进去，不乘 `total_damage_mult`、不暴击、不吃羁绊。

`scripts/combat/enemy.gd` / `enemy_spawner.gd` 里 `grep summon` **零命中**——敌人不会打召唤物，召唤物的 20~30 血 `max_health` 完全没用，设计要求的「有碰撞体积，敌人优先打召唤物」没做。

**修法**：
1. `skill_runner.gd:89` 的 dmg 走 `RunState.skill_damage_scale()`，再乘 `RunState.total_damage_mult()`。
2. 召唤物发射的子弹带 `RunState.total_crit_chance()` 判定。
3. `enemy.gd` 增加召唤物索敌：`get_tree().get_nodes_in_group("summons")` 里取最近的，若距离小于玩家距离则打召唤物（`summon.take_damage(...)`）。

---

## P0-6 技能伤害缺全局缩放，单卡 = 主武器 4 倍

`SKILL_DAMAGE_SCALE` 在 `scripts/` 下**不存在**（design 定的 0.25 是唯一平衡旋钮）。

实测满级 DPS（`damage_per_level × max_level ÷ cooldown`），对照主武器裸装 **18.2**：

| 技能 | 满级 DPS | 相对主武器 |
|---|---|---|
| single_pierce_shot | 73.3 | 4.0× |
| single_assassinate | 58.3 | 3.2× |
| spell_frost_bolt | 53.3 | 2.9× |
| spell_fireball | 51.4 | 2.8× |
| spell_lightning | 35.0 | 1.9× |
| single_judgement | 32.0 | 1.8× |
| spell_void_ray | 32.0 | 1.8× |
| spell_meteor | 22.5 | 1.2× |
| aoe_shockwave | 20.0 | 1.1× |
| aoe_blade_storm | 11.2 | 0.6× |
| aoe_meteor_rain | 6.8 | 0.4× |
| aoe_poison_cloud | 5.0 | 0.3× |

**修法**：`game_config.gd` 加 `const SKILL_DAMAGE_SCALE := 0.25`，在 P0-2 的 `skill_damage_scale()` 里乘上。AOE 三个本来就低，乘 0.25 会更没存在感——建议 AOE 类单独用 0.45，或者把这三个的 `damage_per_level` 抬到 15~25 再乘 0.25。

---

## P0-7 经验曲线没改，一局凑不出羁绊档位

`scripts/autoload/game_config.gd:32 XP_BASE_TO_LEVEL := 5`、`:33 XP_GROWTH := 3`、`:117 ENEMY_XP_REWARD := 1` —— 全是设计前的原值。design 要求 3 / 1.8 / 2。

本轮实测（两局，纯挂机无操作）：r1 **236 杀 → lv12**、r2 **177 杀 → lv10**。设计目标 14–16 级。
羁绊实测最多到 2 档（r1 奥术2/烈焰2/守护2/疾风2，r2 疾风3），**4 档线一次都没摸到**。

**修法**：三个常量按 design 改。改完重跑一局确认 lv 落在 14–16、至少一条羁绊能到 3 档。

---

## P1-1 已持有技能权重 ×1.5 没做

`scripts/data/skill_pool.gd:_weight_of()` 只按 `RARITY_WEIGHTS` 加权，不读 `Skills.level_of`。47 张池子摊薄，玩家很难把某个技能推到高等级，也就很难凑羁绊。

**修法**：`_weight_of()` 里，若 `Skills.level_of(skill.id) > 0 and lv < skill.max_level`，返回值 ×1.5。

---

## P1-2 负面效果纯文本，3 张卡实际是纯收益

`negative_effect` 是 String（`scripts/data/skill_data.gd:29`），只在 `:87-88` 拼描述、`upgrade_panel.gd:115-116` 显示。`grep penalty_ scripts/` **零命中**，`negative_key` / `negative_per_level` 字段也不存在。

三张带负面的卡（`body_blood_rage` 每级最大生命 -8、`body_golden_bell` 每级攻速 -6%、`summon_spirit` 每级最大生命 -5%）现在全是白拿。

**修法**：按 design D6 加 3 个惩罚层 `penalty_damage_mult` / `penalty_fire_rate_mult` / `penalty_damage_taken_mult`，clamp 下限 0.4；加算型（生命）直接走 `max_health_bonus` 的负值。

---

## P1-3 召唤系没有羁绊接收

`resources/bonds/` 只有 6 条，tag 分别是 `spell / berserk / fire / ice / guard / hunter`。**`summon` 没有任何羁绊接收**，4 个召唤技能（`summon_wolf` / `summon_spirit` / `summon_arrow_tower` / `summon_legion`）全是孤儿。

另有 3 个技能也不带任何羁绊 tag：`aoe_blade_storm`(physical,aoe)、`aoe_shockwave`(physical,aoe)、`aoe_poison_cloud`(poison,aoe)、`single_judgement`(holy,single)。

**修法**：新建 `resources/bonds/summon.tres`（id `bond_summon`，display_name「召唤羁绊」，tag `summon`，3 档 2/3/4）。设计文档 §4 有完整数值。

---

## P1-4 移动模块：撤销（用户明确要求「不需要移动」）

~~移动模块仍未落地~~ **本条目作废。**

用户原话（老板转述 m00134）：「角色位于屏幕最下面 然后不需要移动 自动攻击 玩家只需要选择装备以及天赋 还有升级之后点技能点就行了」。老板定调：**不要改操作方式**。

因此 v4 基线里的横向拖动方案（`PLAYER_MOVE_SPEED` / `PLAYER_MOVE_MIN_X` / `PLAYER_MOVE_MAX_X`、`InputEventScreenDrag`）**全部取消，不要实现**。`player.gd` 的 `position.x` 保持固定。

代价必须由设计承担：玩家零操作空间 → 决策密度必须全压在 Build 上（角色 / 技能 / 羁绊 / 装备）。这正是 `design/decision-density.md` 要解决的问题。**这也是难度必须偏高的原因**——没有走位躲伤害，只能靠构筑硬扛，所以「纯挂机打到第 10 波」是必须修的平衡问题，不是可以接受的。

---

## P1-5 Kind.FAST 与 RUNNER 叠乘

`scripts/combat/enemy_spawner.gd:146` `var kind := Enemy.Kind.FAST if _roll_fast() else Enemy.Kind.NORMAL`；`:154 func _roll_fast()`（W4 10% / W6 20% / W8-9 30% / W10 20%）。
`scripts/combat/enemy.gd:71` 与 `:365` 的 `Kind.FAST` 分支 `max_health *= FAST_ENEMY_HP_MULT`、`speed *= FAST_ENEMY_SPEED_MULT`，而 `:56` 已 `speed *= def.speed_mult`（RUNNER 1.7）→ 抽中时叠乘 ×1.35×1.7 = **×2.3**，直接穿过防线。

**修法**：整套删掉，要更快的怪改 `enemy_spawner.gd:12-18` 的 `ARCHETYPE_WEIGHTS`。对应测试改成「第 4 波能抽到 RUNNER 原型」。

---

## 本轮顺带确认已经正常的部分（不用再动）

- 光环实体生成：`is_passive=false` 已改，学光环后场上光环 0→1，`summon_aura_test` 8/8 通过
- 召唤物实体生成与攻击：2.5s 内对远处敌人造成 40 伤害
- `SkillRunner.reset()` 已补召唤物清理（未提交改动里）
- 金币倍率平方 bug 已修
- 天赋「受伤 ×1.25」已接线：`scripts/combat/player.gd:63` `reduced *= RunState.total_damage_taken_mult()`
- 道具掉落已接线：`enemy.gd:170 _try_spawn_relic()`
- `Relics.reset()` / `Skills.reset()` / `Bonds.set_source` 都在 `main.gd:46-56` 调用了
- HUD 调试 print 已删
- `delivery_acceptance_test.tscn` 与 `summon_aura_test.tscn` 都已挂进 `run_all.ps1`

---

## 本轮 AUTOPLAY 实测（两局，纯挂机无操作）

| | 结局 | 死亡时刻 | 等级 | 击杀 | 金币 | 装备 | 技能 | 道具 | 羁绊 |
|---|---|---|---|---|---|---|---|---|---|
| r1 | 失败 | wave=10 t=293.6 | 12 | 236 | 41 | 4 | 9 | 7 | 4 条均 2 档 |
| r2 | 失败 | wave=10 t=287.5 | 10 | 177 | 45 | 4 | 8 | 6 | 奥术1/烈焰2/疾风3 |

两局都推进到第 10 波 Boss 并在那里阵亡 —— 曲线形态是对的（前面顺、最后卡住），但**纯挂机就能打到 Boss 波**说明整体难度仍偏低。

注意：玩家不会走位（用户要求不移动），所以**这个难度就是玩家的真实难度，不存在「等移动做出来再校准」**。要在 P0-1…P0-7 全部落地后直接调敌人曲线，目标是纯挂机在第 5–6 波阵亡、合理构筑能打到第 10 波。

---

## 建议落地顺序

1. P0-1 被动技能属性（`skill_bonus` + 各 `total_*`）— 影响 9 张卡
2. P0-2 + P0-6 技能伤害统一入口（`skill_damage_scale()` + `SKILL_DAMAGE_SCALE`）— 影响全部主动技能
3. P0-3 断刃暴击、P0-5 召唤物乘子 — 两处小改
4. P0-4 战鼓/圣域功能型光环 — 需要动 `Aura` 和 `SkillData`
5. P0-7 经验曲线三常量
6. 跑一局确认 lv 14–16、至少一条羁绊到 3 档
7. P1-1 / P1-2 / P1-3 / P1-5

（P1-4 移动模块已作废，见上。）

第 1–5 步做完就该能看到「点技能真的变强」，这是本轮的核心验收点。
