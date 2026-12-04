# Build 系统设计文档（角色 / 技能 / 道具 / 羁绊）

> 版本 v1.0 · 主策划 · 适用 `F:\Godot`（Godot 4.7.2）
> 本文是**设计**，不是代码。数据表可直接灌进 `.tres`，公式与接线要求写在 §5、§6。
> 前置：`design/skill-content.md`（29 技能内容表）与工作区已落地的 Build 骨架。本文**取代**其中冲突的部分，冲突裁决见 §0。

---

## §0 复核结论与拍板（先看这一节）

工作区里已经有别的 bot 写了一半的 Build 骨架：`character_data/pool`、`bond_data` + `Bonds` autoload、`relic_data` + `Relics` autoload、`3 个角色 .tres`、`6 条羁绊 .tres`、`14 个道具 .tres`、`character_select`/`bond_panel` UI。**但它们与 `skill-content.md` 对不上，且技能数据层完全不存在**。以下 8 条裁决必须先拍，否则实现方会做两遍。

### D1 技能数据层：`SkillData extends UpgradeData`

`scripts/data/skill_data.gd` 目前不存在，`resources/skills/` 不存在，`tools/gen_skills.gd` 一跑就崩。

**裁决：`SkillData extends UpgradeData`，不另起一套字段。** 理由：

- `UpgradeData` 已有 18 个 `*_add` 字段（damage_mult / fire_rate_mult / crit_chance / pierce / max_health / regen / damage_reduction / lifesteal / fire_range / projectile_speed / slow_on_hit / kill_heal / crit_damage / armor_pen / gold_mult / chain / projectile_count / xp_mult），正好覆盖全部 9 个「被动属性技能」的 `stat_bonus_key`。
- `main.gd:_on_upgrade_chosen(upgrade: UpgradeData)` 那 18 行累加逻辑**一行都不用改**就能吃被动技能。
- `UpgradePool.draw()` 的稀有度加权抽取逻辑直接复用。

`SkillData` 只**追加**这些字段：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `category` | int | 0=SUMMON 1=BODY 2=SPELL 3=PHYSICAL 4=AOE 5=SINGLE 6=AURA |
| `passive` | bool | true = 被动常驻；false = 主动自动施放 |
| `cooldown` | float | 主动技能冷却秒数；被动填 0 |
| `tags` | PackedStringArray | **羁绊标签，取值只能是 §4 的 7 个之一** |
| `damage_per_level` | float | 主动技能每级单发/单次伤害增量 |
| `summon_count` | int | 召唤物数量 |
| `summon_damage_per_level` | float | 召唤物每级伤害增量 |
| `summon_health_per_level` | float | 召唤物每级生命增量 |
| `aura_radius_per_level` | float | 光环每级半径增量（像素） |
| `aura_damage_per_level` | float | 光环每级每秒伤害增量 |
| `negative_key` | StringName | 负面作用的目标字段（§5.4） |
| `negative_per_level` | float | 每级负面量（带符号） |

`negative` 从 `skill-content.md` 的**纯文本**升级为**结构化**（`negative_key` + `negative_per_level`），文本描述由 `negative_key` 自动生成，不再手写。

### D2 18 张升级卡不退役，作为「无标签通用被动」与技能共池

用户要的是「升级后学技能」，不是「删掉数值成长」。18 张升级卡 = 没有羁绊标签的纯属性卡，保留在池里。共池后总池 = 29 技能 + 18 升级卡 = 47 项。羁绊只统计**带标签**的（技能与收集品），升级卡不参与计数。

### D3 羁绊标签从 19 个收敛到 7 个

这是最严重的一处断链，**三套标签互相不认**：

| 来源 | 标签集合 |
| --- | --- |
| `resources/bonds/*.tres`（已落地、已被 `tests/build_test.gd` 断言锁定） | `arcane` `blood` `fire` `frost` `guard` `swift` |
| `resources/relics/*.tres`（已落地 14 个） | 同上 6 个 |
| `tools/gen_skills.gd` + `skill-content.md` | `fire` `ice` `lightning` `void` `poison` `holy` `dark` `summon` `spell` `physical` `hunter` `guard` `heal` `berserk` `crit` `pierce` `aoe` `single` `aura`（19 个） |

只有 `fire` 和 `guard` 两边同名。`skill-content.md` 的 6 条线（烈焰之息 / 寒霜之心 / 召唤军团 / 猎手本能 / 不朽守护 / 狂战之血）与已落地的 6 条线（烈焰 / 霜寒 / 守护 / 疾风 / 血契 / 奥术）只有 3 条能对上。

**裁决：以已落地的 6 条为基准（改它要动 6 个 bond .tres + 14 个 relic .tres + build_test 断言，成本最高且已通过测试），新增第 7 条 `summon`，共 7 条线。** `gen_skills.gd` 的 19 个标签按 §4.3 映射表收敛到 7 个；`skill-content.md` 的 6 条线作废。

用户点名的 6 个方向如何落位：

| 用户原话 | 落位 |
| --- | --- |
| 火焰（火系道具+火系技能） | `bond_fire` 烈焰 ✓ 原样 |
| 守护（护甲+回血） | `bond_guard` 守护 ✓ 原样 |
| 猎手（暴击+穿透） | 拆进 `bond_swift`（暴击）+ `bond_frost`（穿透）——两条线共同承担，不单开 hunter，否则与 swift 语义重复 |
| 召唤（召唤物数量） | **`bond_summon` 新增**，第 2 档就是「召唤物数量 +1」 |
| 秘法（法术伤害） | `bond_arcane` 奥术 ✓ 原样 |
| 狂战（攻速+低血增伤） | 攻速由 `bond_swift` 承担；低血增伤作为 `bond_blood` 第 3 档的特殊效果（§4.2） |

### D4 一局升级点从 7–9 提到 14–16

实测一局只有 91 杀 → 91 XP → 7–9 级。14 个选择点才够「学 6–8 个技能 + 拿 4–6 个道具」，凑出 1–2 条 3 档羁绊。7 个选择点凑不出任何 4 档线，整个羁绊系统等于不存在。

**裁决：`ENEMY_XP_REWARD` 1 → 2，`XP_BASE_TO_LEVEL` 5 → 3，`XP_GROWTH` 3 → 1.8。** 曲线 3/4.8/6.6/8.4/10.2/12/13.8/15.6/17.4/19.2/21/22.8/24.6，累计到 14 级需 179 XP ≈ 90 杀 × 2。目标 14–16 级，实测校准。

### D5 三选一改为「技能三选一」，已有技能可升级

抽取顺序：先按 `can_stack` 过滤（技能用 `level < max_level`，升级卡用 `stacks < max_stacks`），再按 `角色权重 × 稀有度权重 × 已持有加权` 抽 3 张不重复。已持有且未满级的技能权重 ×1.5，让「升技能」比「开新坑」更容易——这是构筑成型的关键，否则 47 张池子摊薄到永远凑不出羁绊。

### D6 负面效果分两类，新增 3 个惩罚乘子层

`skill-content.md` 的 3 条负面全是纯文本，无法生效。而负面里既有「-8 生命」（加算）也有「攻速 -6%」（乘算），现有 `RunState` 的 `max_health_bonus` 是加算、`damage_mult` 是乘算，混在一起会算错。

**裁决**：加算型负面（`max_health_bonus` / `regen_per_second` / `crit_chance`）直接累加负值；乘算型负面走新增的 3 个独立层（§5.4）。

### D7 角色天赋层已写进 RunState，但战斗结算一处都没读

`grep` 结果：`total_crit_mult()`、`total_damage_taken_mult()`、`talent_skill_damage_mult`、`talent_aura_radius_mult` 在 `scripts/combat/`、`scripts/ui/`、`scripts/game/` 下**零调用**（只命中 `character_select.gd` 的 UI 文本）。后果：

- 断刃 `talent_crit_mult=2.0` 无效——`player.gd:_fire_at()` 写的是 `RunState.crit_mult * (1.0 + RunState.equip_crit_damage) + RunState.total_crit_damage_bonus()`，没走 `total_crit_mult()`。
- 铁壁 `talent_damage_taken_mult=1.25` 无效——`player.gd:take_damage()` 只乘 `(1.0 - RunState.total_damage_reduction())`。**铁壁只有正面（回血）生效，负面不生效，三个角色实际不平衡。**

这是 P0 必修，不是优化项。

### D8 道具系统已落地但没接线

`resources/relics/` 有 14 个 `.tres`、`Relics` autoload 已注册、`collect()` / `use_consumable()` / `tag_counts()` / `collectible_bonus()` 全部实现——但：

- `enemy.gd:_die()` **没有任何掉落逻辑**，道具永远进不来。
- `Relics.reset()` **无调用点**，开新局不清空，第二局继承第一局道具。
- 商店 `shop_panel.gd` 只卖装备，不卖道具。

P0 必须补：`enemy._die()` 掉落 + `main.start_new_run()` 里 `Relics.reset()`。

### 已知遗留 bug（与本系统无关但会污染验收，顺手修）

| bug | 位置 | 影响 |
| --- | --- | --- |
| 金币倍率平方 | `gold_pickup.gd:41-42` 写 `RunState.add_gold(RunState.gold_gain(value))`，而 `gold_gain()` 内部已乘 `total_gold_mult()` | gold_bonus=0.45 时应 15 实 22；0.90 时应 19 实 36 |
| `Kind.FAST` 与 RUNNER 叠乘 | `enemy_spawner.gd:_roll_fast()` + `enemy.gd:Kind.FAST` | 抽中 RUNNER 时速度 ×1.35×1.7 = ×2.3，直接穿过去 |
| 玩家不能移动 | `player.gd` 无任何 `position.x` 写入 | 全项目 `Input.` 只在 `main.gd:246`（F8/F9/重开）与 `main_menu.gd:111` |
| HUD 调试输出 | `hud.gd:400` `print("[HUD-debug] bonds=...")` | 每 0.5s 刷屏 |

---

## §1 角色系统

### 1.1 设计原则

三个角色**不能只是数值微调**，差异必须来自三处：

1. **初始属性偏移**——决定开局前 3 波的体感（谁开局就顺、谁要熬）
2. **天赋被动（1 正 + 1 负）**——决定整局的强项与死穴，负面必须真能杀死你
3. **技能池权重**——决定这一局你会看到什么卡，三个角色的升级选项几乎不重叠

数据已落在 `resources/characters/{blade,arcanist,guardian}.tres`，字段与 `CharacterData` 完全对应。下表是**定稿值**，与现有 `.tres` 一致的部分标注「已落地」，需要改的标注「改」。

### 1.2 角色总表

| | 断刃 `blade` | 秘术师 `arcanist` | 铁壁 `guardian` |
| --- | --- | --- | --- |
| **定位** | 物理单体爆发，靠暴击吃 Boss | 法术/召唤/光环，靠持续输出与召唤物挡刀 | 练体坦克，靠高血量与回血硬抗 |
| **一句话** | 一击必杀，但脆且慢热 | 铺场压线，但自身火力弱 | 站着不动也死不了，但打不死人 |
| **主题色** | `Color(0.95,0.42,0.38)` 赤红 | `Color(0.55,0.45,0.95)` 紫 | `Color(0.45,0.75,0.55)` 青绿 |

### 1.3 初始属性偏移

| 字段 | 断刃 | 秘术师 | 铁壁 | 说明 |
| --- | --- | --- | --- | --- |
| `start_damage_mult` | **+0.30** | **−0.25** | **−0.10** | 断刃基础伤害 13 vs 秘术师 7.5，开局差 73% |
| `start_fire_rate_mult` | 0 | **−0.10** | 0 | 秘术师出手更慢，必须靠技能补 |
| `start_crit_chance` | **−0.10** | 0 | 0 | 断刃的暴击率代价（与天赋配合见 1.4） |
| `start_max_health` | **−10** | **−15** | **+40** | 铁壁 140 血 vs 秘术师 85 血，差 65% |
| `start_regen` | 0 | 0 | **+1.5** | 铁壁每秒回 1.5 |
| `start_damage_reduction` | 0 | 0 | **+0.10** | 铁壁 10% 减伤 |
| `start_projectile_count` | 0 | 0 | 0 | 三人都单发起手，多重靠升级 |
| `start_pierce` | 0 | 0 | 0 | 同上 |

**开局 DPS 对比**（基础武器 10 伤害 / 0.55s）：

| | 伤害 | 间隔 | 裸 DPS | 有效血量 |
| --- | --- | --- | --- | --- |
| 断刃 | 13.0 | 0.55s | **23.6** | 90 |
| 秘术师 | 7.5 | 0.61s | **12.3** | 85 |
| 铁壁 | 9.0 | 0.55s | **16.4** | 140（+10% 减伤 = 155 等效） |

断刃 DPS 是秘术师的 1.92 倍，秘术师有效血量是断刃的 0.94 倍——**断刃必须靠「打得快、杀得早」避免挨打**，秘术师必须靠召唤物与光环铺场。手感差异来自「杀敌速度」而非数字大小。

### 1.4 天赋被动（1 正 + 1 负）

#### 断刃「破军」
- **正面**：`talent_crit_mult = 2.0` —— 暴击倍率从 2.0 变 **4.0**（基准 × 天赋）
- **负面**：`start_crit_chance = −0.10` —— 基础暴击率从 0 变 **−0.10，clamp 到 0**

  ⚠️ **这里有个设计陷阱**：`total_crit_chance()` 会 clamp 到 `[0, 1]`，负 10% 会被直接吃掉，等于没有代价。**裁决：`total_crit_chance()` 的 clamp 下限改为 −0.10**，让断刃开局暴击率真的是 −10%（即永远不暴击），必须靠「精准打击」升级卡（+8%/层）与 `bond_swift`（+5%）把它拉回正数。拉到 0 之前，`talent_crit_mult=2.0` 完全白给——**这就是「先还债再收益」的手感**。
- **实现**：`player.gd:_fire_at()` 必须改走 `RunState.total_crit_mult()`（D7）

#### 秘术师「奥能」
- **正面**：`talent_skill_damage_mult = 1.8`（技能伤害 ×1.8）、`talent_aura_radius_mult = 1.6`（光环半径 ×1.6）
- **负面**：`start_damage_mult = −0.25`、`start_fire_rate_mult = −0.10`、`start_max_health = −15`

  秘术师的负面已经写在初始偏移里（DPS 只有 12.3，最低），不再叠第二个负面。**它靠技能活，不学技能就是三个角色里最弱的**——这是设计意图。
- **实现**：`talent_skill_damage_mult` 要进技能伤害公式（§5.1）；`talent_aura_radius_mult` 要进光环半径（§5.3）。目前两者零调用（D7）。

#### 铁壁「磐石」
- **正面**：`talent_regen = 1.0`（叠加 `start_regen=1.5` → 每秒回 **2.5**）
- **负面**：`talent_damage_taken_mult = 1.25` —— 所受伤害 **×1.25**

  即：140 血、10% 减伤，但挨打要 ×1.25。实际等效血量 = 140 / 1.25 / 0.9 = **124**，比断刃的 90 高 38%，但没有想象中肉。**回血必须真的能跑起来**（2.5/s × 30s 一波 = 75 血/波），否则铁壁就是「血厚但一直掉」。
- **实现**：`player.gd:take_damage()` 必须乘 `RunState.total_damage_taken_mult()`（D7）

### 1.5 技能池权重

`skill_pool_weights` 的 key 目前写的是 `"STRIKE"` / `"SPELL"` / `"SUMMON"` / `"AURA"` / `"GUARD"`——**`STRIKE` 和 `GUARD` 不是任何技能类别名**（类别只有 SUMMON/BODY/SPELL/PHYSICAL/AOE/SINGLE/AURA 七个），这两个 key 会被静默忽略。**必须改成类别名**：

| 类别 | 断刃 | 秘术师 | 铁壁 |
| --- | --- | --- | --- |
| SUMMON 召唤 | 0.3 | **2.5** | 1.2 |
| BODY 练体 | 0.5 | 0.4 | **2.5** |
| SPELL 法术 | 0.4 | **2.5** | 0.3 |
| PHYSICAL 物理 | **2.5** | 0.3 | 0.6 |
| AOE 群体 | 0.8 | **1.5** | 1.0 |
| SINGLE 单体 | **2.0** | 0.6 | 0.5 |
| AURA 光环 | 0.5 | **2.0** | 1.5 |

未列出的类别按 1.0。权重只影响抽取概率，不影响上限。断刃看到的池子以物理/单体为主（打 Boss），秘术师以召唤/法术/光环为主（铺场），铁壁以练体为主（活着）——**同一局、同一个玩家，三个角色的升级选项几乎不重叠**。

---

## §2 技能系统

### 2.1 类别定义（7 类）

| 代号 | 类别 | 定位 | 数量 | 主动/被动 |
| --- | --- | --- | --- | --- |
| 0 | SUMMON 召唤物 | 自动作战单位，提供额外火力与挡刀 | 4 | 全主动（常驻存在） |
| 1 | BODY 练体 | 纯属性成长（生命/减伤/回血/攻速） | 4 | 全被动 |
| 2 | SPELL 法术攻击 | 带元素标签的主动弹道 | 5 | 全主动（冷却触发） |
| 3 | PHYSICAL 物理攻击 | 高单发/穿透/暴击向强化 | 4 | 全被动 |
| 4 | AOE 群体 | 范围清杂兵 | 4 | 全主动（冷却触发） |
| 5 | SINGLE 单体 | 高倍率打精英/Boss | 4 | 3 主动 + 1 被动 |
| 6 | AURA 光环 | 常驻范围效果，无需操作 | 4 | 全被动（常驻场） |

共 **29 个**，每类 ≥4，满足「至少 28 个，每类 ≥3」。

### 2.2 主动技能的自动施放规则

角色不移动、玩家只做选择，**主动技能必须自动施放**。统一规则：

| 项 | 规则 |
| --- | --- |
| 触发 | 冷却归零即施放，不等玩家输入 |
| 目标选择 | 按类别定：SPELL/AOE 打「最近的敌人群」；SINGLE 打「血量最高」或「血量最低」（技能表指定） |
| 无目标 | 场上无敌人时冷却**不推进**（避免空放浪费） |
| 开局 | 所有主动技能进入战斗时冷却 = 满值的 50%（避免开局齐射） |
| 暂停 | `get_tree().paused` 时不推进 |
| 与基础武器 | 独立冷却，互不影响；基础武器（扇形 7°）永远保留 |

### 2.3 技能总表（29 个，定稿值）

> `damage_per_level` 等为**设计值**，实现时统一乘 `SKILL_DAMAGE_SCALE`（§5.1，初始 0.25）缩放，调平衡只动这一个常量。
> 标签列取值为 §4 的 7 个羁绊标签之一（可多个），空表示不参与羁绊。

#### SUMMON 召唤物（4）

| id | 名称 | 稀有度 | 满级 | 冷却 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `summon_wolf` | 铁背狼 | 普通 | 5 | 常驻 | 召唤 1 只狼近身撕咬；召唤物伤害 +6、生命 +20 | summon | — |
| `summon_arrow_tower` | 箭塔 | 普通 | 5 | 常驻 | 玩家两侧固定箭塔，1.2s 射一发；伤害 +5、攻击间隔 −0.08s | summon, swift | — |
| `summon_spirit` | 怨灵 | 稀有 | 4 | 常驻 | 穿透弹道 + 命中减速 5%；伤害 +8 | summon, arcane | 存在时玩家最大生命 −5%/级 |
| `summon_legion` | 亡者军团 | 史诗 | 3 | 常驻 | 3 只骷髅环形布阵；数量 +1/级、伤害 +4 | summon, blood | — |

#### BODY 练体（4，全被动）

| id | 名称 | 稀有度 | 满级 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- |
| `body_iron_skin` | 铁皮 | 普通 | 6 | 减伤 +4%、最大生命 +12 | guard | — |
| `body_breath` | 吐纳 | 普通 | 6 | 每秒回血 +0.5 | guard, blood | — |
| `body_blood_rage` | 血怒 | 稀有 | 5 | 攻速 +8% | swift, blood | 最大生命 −8/级 |
| `body_golden_bell` | 金钟罩 | 史诗 | 3 | 减伤 +10%、生命 +30 | guard | 攻速 −6%/级 |

#### SPELL 法术攻击（5，全主动）

| id | 名称 | 稀有度 | 满级 | 冷却 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `spell_fireball` | 火球 | 普通 | 6 | 1.4s | 命中爆炸小范围溅射；伤害 +12、溅射半径 +6 | fire, arcane | — |
| `spell_frost_bolt` | 寒冰箭 | 普通 | 6 | 0.9s | 命中减速 40% / 1.5s；伤害 +8、减速时长 +0.1s | frost, arcane | — |
| `spell_lightning` | 雷击 | 稀有 | 5 | 2.0s | 链式跳跃 3 目标；伤害 +14、跳跃数 +0.4 | arcane | — |
| `spell_void_ray` | 虚空射线 | 稀有 | 4 | 2.5s | 贯穿全屏直线，穿透所有敌人；伤害 +20 | arcane | — |
| `spell_meteor` | 陨石 | 史诗 | 3 | 6.0s | 大范围砸落；伤害 +45、半径 +20 | fire, arcane | — |

#### PHYSICAL 物理攻击（4，全被动）

| id | 名称 | 稀有度 | 满级 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- |
| `phys_rapid_shot` | 连射 | 普通 | 6 | 攻速 +10% | swift | — |
| `phys_heavy_bolt` | 重矢 | 普通 | 6 | 伤害 +12%、弹速 +8% | fire, swift | — |
| `phys_armor_pierce` | 破甲箭 | 稀有 | 5 | 穿透 +1、无视护甲 +10% | frost, swift | — |
| `phys_executioner` | 处刑者 | 史诗 | 3 | 暴击率 +8%、暴击伤害 +25% | swift | — |

#### AOE 群体（4，全主动）

| id | 名称 | 稀有度 | 满级 | 冷却 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `aoe_shockwave` | 冲击波 | 普通 | 6 | 3.0s | 以玩家为中心扩散环，击退 + 伤害；伤害 +10、半径 +14 | guard, swift | — |
| `aoe_blade_storm` | 剑刃风暴 | 稀有 | 5 | 4.0s | 玩家上方旋转刃风 2s；伤害 +9、持续 +0.1s | swift, fire | — |
| `aoe_poison_cloud` | 毒雾 | 稀有 | 5 | 5.0s | 敌群中心生成毒雾持续伤害；每秒伤害 +5、半径 +10 | arcane, blood | — |
| `aoe_meteor_rain` | 流星雨 | 史诗 | 3 | 8.0s | 全屏随机落点小陨石；每颗伤害 +18、数量 +2 | fire | — |

#### SINGLE 单体（4）

| id | 名称 | 稀有度 | 满级 | 类型 | 冷却 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `single_pierce_shot` | 穿甲狙击 | 普通 | 6 | 主动 | 1.8s | 打**最远**敌人，穿透 +2；伤害 +22 | frost, swift | — |
| `single_assassinate` | 刺杀 | 稀有 | 5 | 主动 | 3.0s | 打**血量最低**敌人；伤害 +35 | swift | — |
| `single_judgement` | 审判 | 稀有 | 4 | 主动 | 5.0s | 打**血量最高**敌人，附加目标最大生命 1.5%/级；伤害 +40 | guard, arcane | — |
| `single_boss_slayer` | 屠戮者 | 史诗 | 3 | 被动 | — | 对精英与 Boss 伤害 +25%/级 | swift | — |

#### AURA 光环（4，全被动常驻）

| id | 名称 | 稀有度 | 满级 | 每级效果 | 标签 | 负面 |
| --- | --- | --- | --- | --- | --- | --- |
| `aura_flame` | 烈焰领域 | 普通 | 6 | 范围内每秒伤害 +6、半径 +18 | fire | — |
| `aura_frost` | 霜寒领域 | 普通 | 6 | 范围内敌人移速 −6%、每秒伤害 +3 | frost | — |
| `aura_war_drum` | 战鼓 | 稀有 | 5 | 光环内自身攻速 +5%/级（半径越小越强，见 §5.3） | swift, blood | — |
| `aura_sanctuary` | 圣域 | 史诗 | 3 | 光环内每秒回血 +1.2、减伤 +3% | guard, blood | — |

### 2.4 技能升级规则

| 项 | 规则 |
| --- | --- |
| 等级上限 | 各技能 `max_level` 不同（3–6） |
| 升级表现 | 已持有技能再次被抽中且被选中 → `level += 1`，效果按「每级增量」线性叠加 |
| 满级后 | 从抽取池移除（`can_stack` 返回 false） |
| 重复上限 | 同一技能最多出现在 3 张候选里 1 次 |
| 界面 | 卡片显示「Lv.2 → Lv.3」，以及本级的增量（只显示这一级的变化，不是总和） |

### 2.5 技能点来源

**只有升级给技能点**（替代原三选一），不另开资源。一局 14–16 级 = 14–16 个选择点（D4）。此外：

- 精英怪（第 5 波）击杀 → 额外 1 次三选一
- Boss（第 10 波）不额外给（打完就结算）
- 商店「金币强化」（`TRAIN_PRICE_BASE=40`，已存在）保留，作为金币溢出口，只加伤害不给技能点

---

## §3 局内道具系统

### 3.1 与装备的分工

| | 装备 `EquipItem` | 道具 `RelicData` |
| --- | --- | --- |
| 槽位 | 4 个固定槽 | **不占槽** |
| 数量 | 最多 4 件 | 无上限（实际 8–12 件） |
| 来源 | 商店购买 | 击杀掉落 / 商店 / 波次奖励 |
| 属性 | 18 类词条，按稀有度 1/2/3 条 | 固定 1–2 条 |
| 核心作用 | 数值 | **羁绊材料**（带标签）+ 即时消耗 |
| 可替换 | 可以（卖出返还 50%） | 不可 |

设计意图：装备是「怎么变强」，道具是「往哪个方向变强」。玩家攒同标签道具，凑羁绊。

### 3.2 两种道具

`RelicData.Kind` 已有两个枚举：

- `CONSUMABLE`（0）即时消耗：拾取瞬间生效，**不入库**（`Relics.collect()` 已实现此行为），不占标签
- `COLLECTIBLE`（1）收集品：入库、累计标签、参与羁绊、常驻提供 `bonus_*` 属性

### 3.3 道具总表（16 个）

已落地 14 个（`resources/relics/`），新增 2 个召唤标签道具（否则 `bond_summon` 只能靠技能凑，而召唤技能只有 4 个，凑 4 档不可能）。

#### 收集品（14）

| id | 名称 | 稀有度 | 价格 | 标签 | 属性 | 状态 |
| --- | --- | --- | --- | --- | --- | --- |
| `ember_heart` | 余烬之心 | 普通 | 25 | fire | 伤害 +12%、暴击伤害 +10% | 已落地 |
| `flame_sigil` | 烈焰印记 | 稀有 | 40 | fire | 伤害 +15%、射速 +8% | 已落地 |
| `frost_shard` | 霜寒碎片 | 普通 | 25 | frost | 减速 +6%、破甲 +8% | 已落地 |
| `winter_crown` | 凛冬之冠 | 稀有 | 40 | frost | 减速 +5%、伤害 +10% | 已落地 |
| `bulwark_plate` | 壁垒胸甲 | 普通 | 25 | guard | 减伤 +6%、最大生命 +20 | 已落地 |
| `iron_oath` | 钢铁誓约 | 稀有 | 40 | guard | 回血 +0.8/s、减伤 +5% | 已落地 |
| `wind_boots` | 疾风之靴 | 普通 | 25 | swift | 射速 +12%、拾取 +10% | 已落地 |
| `storm_feather` | 风暴之羽 | 稀有 | 40 | swift | 射速 +10%、暴击 +5% | 已落地 |
| `blood_chalice` | 血之圣杯 | 普通 | 25 | blood | 吸血 +1%、回血 +0.4/s | 已落地 |
| `vampire_fang` | 吸血獠牙 | 稀有 | 40 | blood | 吸血 +1.2%、最大生命 +10 | 已落地 |
| `arcane_lens` | 奥术透镜 | 普通 | 25 | arcane | 射程 +12%、弹速 +12% | 已落地 |
| `arcane_orb` | 奥术宝珠 | 稀有 | 40 | arcane | 伤害 +10%、弹道 +1 | 已落地 |
| `bone_fetish` | 骨雕图腾 | 普通 | 25 | **summon** | 召唤物伤害 +15%、召唤物生命 +25% | **新增** |
| `spirit_lantern` | 引魂灯 | 稀有 | 40 | **summon** | 召唤物伤害 +20%、召唤物数量 +1 | **新增** |

> `bone_fetish` / `spirit_lantern` 需要 `RelicData` 追加 2 个字段：`bonus_summon_damage`、`bonus_summon_health`（以及 `bonus_summon_count`）。这两个字段要进 `RunState` 的 bond_* 或新增 `summon_*` 层。

#### 消耗品（2）

| id | 名称 | 稀有度 | 价格 | 效果 | 状态 |
| --- | --- | --- | --- | --- | --- |
| `healing_draught` | 回春药剂 | 普通 | 15 | 立即回复 40 生命 | 已落地 |
| `fury_elixir` | 狂怒药剂 | 普通 | 30 | 10 秒内伤害 +40% | 已落地 |

### 3.4 掉落规则

| 来源 | 掉落 | 概率 |
| --- | --- | --- |
| 普通怪 | — | 0 |
| 精英（第 5 波） | 1 个收集品 | 100% |
| Boss（第 10 波） | 2 个收集品 | 100% |
| 每波结束 | 1 个消耗品（回春或狂怒，随机） | 60% |
| 商店 | 4 件装备位中，**1 个位置随机变成道具** | 25% |

标签分布：掉落时按 `Relics.tag_counts()` **反加权**——已有 3 个 fire 就降 fire 权重，让玩家能凑出多条线而不是全堆一条。权重公式：`w(tag) = 1.0 / (1.0 + count(tag) × 0.6)`。

### 3.5 掉落表现

- 掉落物为地面小图标，原地漂浮，**不受拾取半径影响**（必须走过去，但角色只能左右移动 → 掉在 y=900~1100 的区间，`ARENA_LEFT..ARENA_RIGHT`）
- 拾取半径 = `BASE_PICKUP_RADIUS × total_pickup_mult()`（复用金币的磁吸逻辑）
- 拾取瞬间飘字 + 音效 + `Relics.relic_collected` 信号

---

## §4 羁绊系统

### 4.1 机制

- 羁绊 = 集齐 N 个**同标签**的技能等级 + 道具件数，触发全队 buff
- 计数来源：**技能按等级计**（`summon_wolf` Lv.3 贡献 3 个 `summon`），**收集品按件数计**（1 件 = 1 个标签）
- 阈值 2 / 3 / 4，共 3 档；达到即生效，**逐档累加**（第 3 档包含第 1、2 档的效果）
- 已达成的档位**不会掉**（技能不会掉级，道具不能卖），所以只有「往上爬」

### 4.2 七条羁绊线（定稿）

已落地 6 条，新增 `bond_summon`。

| 羁绊 | id | tag | 2 个（第 1 档） | 3 个（第 2 档） | 4 个（第 3 档） | 状态 |
| --- | --- | --- | --- | --- | --- | --- |
| **烈焰** | `bond_fire` | fire | 伤害 +10% | 伤害 +10%、射速 +10% | 暴击伤害 +20% | 已落地 |
| **霜寒** | `bond_frost` | frost | 减速 +5% | 破甲 +8% | 穿透 +1 | 已落地 |
| **守护** | `bond_guard` | guard | 减伤 +5% | 最大生命 +20 | 减伤 +8% | 已落地 |
| **疾风** | `bond_swift` | swift | 射速 +8% | 暴击率 +5% | 射速 +12% | 已落地 |
| **血契** | `bond_blood` | blood | 回血 +0.5/s | 吸血 +1% | 最大生命 +30 | 已落地 |
| **奥术** | `bond_arcane` | arcane | 射程 +10% | 弹道 +1 | 伤害 +15% | 已落地 |
| **召唤** | `bond_summon` | summon | 召唤物伤害 +20% | 召唤物数量 +1 | 召唤物生命 +100% | **新增** |

**用户点名的「狂战：攻速 + 低血增伤」**：攻速已在 `bond_swift` 第 3 档（+12%）。「低血增伤」作为 `bond_blood` 第 3 档的**附加效果**（P2 实现）：血量低于 40% 时伤害额外 +30%。理由：血契线（吸血 + 回血 + 生命）与「越残越强」是同一套叙事，塞进 blood 比另开第 8 条线干净。

### 4.3 技能标签映射表（19 → 7）

`gen_skills.gd` 里每个技能的 `tags` 按此表重写：

| 原标签 | 映射到 | 说明 |
| --- | --- | --- |
| `fire` | fire | 直接对应 |
| `ice` | **frost** | 冰霜 → 霜寒 |
| `lightning` | arcane | 雷电归入奥术 |
| `void` | arcane | 虚空归入奥术 |
| `poison` | **blood** | 毒=持续侵蚀，归入血契 |
| `holy` | guard | 圣光归入守护 |
| `dark` | blood | 暗影归入血契 |
| `summon` | **summon** | 直接对应 |
| `spell` | arcane | 法术归入奥术 |
| `physical` | swift | 物理归入疾风（猎手感） |
| `hunter` | **swift** | 猎手 → 疾风 |
| `guard` | guard | 直接对应 |
| `heal` | blood | 治疗归入血契 |
| `berserk` | swift | 狂战 → 疾风 |
| `crit` | swift | 暴击 → 疾风 |
| `pierce` | frost | 穿透 → 霜寒 |
| `aoe` | — | 丢弃（类别信息已由 category 表达） |
| `single` | — | 丢弃（同上） |
| `aura` | — | 丢弃（同上） |

映射后的 29 技能标签分布（已在 §2.3 表中逐条落地）：

| 羁绊 | 技能数 | 可凑档位 |
| --- | --- | --- |
| fire | 6 | 4 档可凑 |
| frost | 4 | 4 档可凑（配合 2 件道具） |
| guard | 6 | 4 档可凑 |
| swift | 9 | 4 档轻松 |
| blood | 6 | 4 档可凑 |
| arcane | 8 | 4 档轻松 |
| summon | 4 | 4 档需配合 2 件道具（骨雕 + 引魂灯） |

**设计意图**：swift / arcane 是大众线（好凑，收益温和），summon / frost 是专精线（难凑，收益强）。玩家要在「稳」与「赌」之间选。

### 4.4 与升级卡、装备的共存

三套系统各管一段，**不互相打架**：

| 系统 | 提供 | 是否参与羁绊 | 可叠加 |
| --- | --- | --- | --- |
| 升级卡（18） | 无标签纯属性 | ❌ | 是（层数上限 4–8） |
| 技能（29） | 属性 + 主动效果 + 标签 | ✅（按等级计） | 是（等级上限 3–6） |
| 装备（4 槽） | 词条属性 | ❌ | 是（4 件） |
| 道具（14 收集品） | 属性 + 标签 | ✅（按件数计） | 是（无上限） |

**数值分层**（`RunState` 已有 4 个乘子层，全部相乘）：

```
最终伤害 = 基础 × (1 + 升级卡层) × (1 + 装备层) × 天赋层 × (1 + 羁绊层) + 消耗品临时
```

四层相乘而非相加，是为了避免「后期某一层独大」。当前 `total_damage_mult()` 已实现为 `damage_mult * equip_damage_mult * talent_damage_mult * bond_damage_mult + temp_damage_buff`，**架构正确，不用改**。

---

## §5 数值框架

### 5.1 技能伤害公式

```
技能单次伤害 = (base + level × damage_per_level)
             × SKILL_DAMAGE_SCALE
             × RunState.total_skill_damage_mult()
             × RunState.total_damage_mult()      ← 复用主伤害乘子（升级卡/装备/羁绊）
```

- `SKILL_DAMAGE_SCALE`：**新增全局常量，初始 0.25**。这是唯一平衡旋钮。
- `base` = `damage_per_level × 1.0`（即 Lv.1 的单发伤害 = 2 × 每级增量）
- `total_skill_damage_mult()` = `talent_skill_damage_mult`（秘术师 1.8），**新增到 RunState**，其他角色 1.0
- 技能 DPS = 单次伤害 / `cooldown`

**为什么要有 SCALE**：`skill-content.md` 的数字（火球每级 +12）是「设计表原值」，直接实现的话 Lv.6 火球单发 72、cd 1.4s = **51 DPS**，等于整个基础武器满配输出，会彻底淹没主武器。乘 0.25 后 Lv.6 火球 = 12.9 DPS，占满配总 DPS（约 110）的 12%，合理。

**技能 DPS 目标**（一局 14–16 个选择点，其中 6–8 个是主动技能）：

| 阶段 | 基础武器 DPS | 技能 DPS | 总 DPS | 对应波次 |
| --- | --- | --- | --- | --- |
| 开局（Lv.1，无技能） | 16–24 | 0 | 16–24 | 第 1–2 波 |
| 中期（Lv.7，3 技能） | 35–45 | 12–18 | 47–63 | 第 5–6 波 |
| 后期（Lv.14，6 技能） | 55–70 | 35–45 | 90–115 | 第 9–10 波 |

Boss 3600 血 ÷ 90–115 DPS = **31–40s**，加上 Boss 从 y=−60 走到 y=1006 需要 `1066/20.35 = 52s`（`BOSS_SPEED_MULT=0.22`）——**玩家有 52s 输出窗口，需要 31–40s 打死，留 12–21s 容错**。这个余量是对的。

### 5.2 召唤物属性继承

```
召唤物伤害 = summon_damage_per_level × level × SKILL_DAMAGE_SCALE
           × total_skill_damage_mult() × total_damage_mult()
           × (1 + bonus_summon_damage)

召唤物生命 = summon_health_per_level × level × (1 + bond_summon 生命加成)

召唤物攻速 = 固定（狼 0.8s / 箭塔 1.2s / 怨灵 1.0s / 骷髅 1.1s）
召唤物移速 = 固定（狼 180 / 怨灵 150 / 骷髅 120；箭塔不动）
召唤物护甲 = 0
召唤物存在时间 = 常驻（死亡后 3s 重生，重生不耗冷却）
```

**继承规则要点**：
- 召唤物**继承**：伤害乘子、暴击率、暴击倍率、羁绊加成
- 召唤物**不继承**：多重弹道（`projectile_count`）、穿透（`pierce`）、射程、弹速、吸血
- 理由：多重/穿透/射程是「玩家的枪」的属性，召唤物是自己的武器。否则 4 个召唤物 × 3 发弹道 = 12 发/秒，屏幕直接爆。

**挡刀**：召唤物有碰撞体积，敌人撞上召唤物时**优先打召唤物**（`enemy._check_player_contact()` 改为先检查召唤物）。这是召唤流的核心价值——秘术师靠这个活。

### 5.3 光环范围与效果

```
光环半径 = (aura_radius_per_level × level + 基础半径 120)
         × talent_aura_radius_mult()      ← 秘术师 1.6
         × (1 + bond 光环加成)

光环每秒伤害 = aura_damage_per_level × level × SKILL_DAMAGE_SCALE
             × total_skill_damage_mult() × total_damage_mult()

光环 tick 间隔 = 0.5s（每 0.5s 结算一次，伤害 = 每秒伤害 × 0.5）
```

**光环以玩家为中心**（角色只能左右移动，光环跟着走 → 走位就是调整光环覆盖范围，这是移动模块存在的意义）。

`aura_war_drum` 的「光环越小越强」：`攻速加成 = 5% × level × (120 / 实际半径)`，半径 120 时 ×1.0，半径 300 时 ×0.4。鼓励不堆光环半径。

**同标签光环不叠加**：`aura_flame` 与 `spell_fireball` 都算 fire 标签，但光环的**伤害**不与技能共享冷却，各自独立结算。

### 5.4 负面效果实现

#### 三类负面

| 类型 | 作用字段 | 实现 | 例子 |
| --- | --- | --- | --- |
| **A 加算型** | `max_health_bonus` / `regen_per_second` / `crit_chance` | 直接累加负值，走现有 `*_add` 字段 | 血怒「最大生命 −8/级」→ `max_health_add = −8` |
| **B 乘算型** | 新增 3 个惩罚层 | 独立乘子，默认 1.0，并入 `total_*()` | 金钟罩「攻速 −6%/级」→ `penalty_fire_rate_mult` |
| **C 条件型** | 由技能自身逻辑判断 | 在施放器里判断，不进 RunState | 怨灵「存在时最大生命 −5%」→ 召唤物存活时动态扣 |

#### 新增的 3 个惩罚乘子层（`RunState`）

```
penalty_damage_mult       默认 1.0     ← 伤害惩罚（如"伤害 -20%"）
penalty_fire_rate_mult    默认 1.0     ← 攻速惩罚（如"攻速 -6%/级"）
penalty_damage_taken_mult 默认 1.0     ← 受伤惩罚（如"受击伤害 +25%"）
```

并入方式：

```
total_damage_mult()        ×= penalty_damage_mult
total_fire_rate_mult()     ×= penalty_fire_rate_mult
total_damage_taken_mult()  ×= penalty_damage_taken_mult
```

**惩罚层的下限**：`penalty_*` clamp 到 `[0.4, 1.0]`——伤害/攻速最低只能被削到 40%，避免玩家把自己削成 0 输出打不动怪（那是死局，不是构筑）。

#### 角色天赋的负面

铁壁 `talent_damage_taken_mult = 1.25` 走**独立的 `talent_*` 层**（不是 `penalty_*`），因为它是天赋不是技能，且不设下限（铁壁就是要挨打疼）。

`total_damage_taken_mult()` 最终：

```
total_damage_taken_mult() = talent_damage_taken_mult × penalty_damage_taken_mult
```

### 5.5 10 波难度曲线适配

现有怪血：18 / 24.5 / 31 / 37.5 / 44 / 52 / 54 / 56 / 58 / 60（`_wave_health()` 两段式）。

#### 保线 DPS 需求 vs 供给

| 波次 | 怪血 | 同时在场 | 需要 DPS | 基础武器 DPS | 技能 DPS | 总供给 | 余量 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 18 | 2–3 | 12 | 16–24 | 0 | 16–24 | +33% |
| 2 | 24.5 | 3–4 | 20 | 20–28 | 0–6 | 20–34 | +0% ~ +70% |
| 3 | 31 | 4–5 | 28 | 24–32 | 6–10 | 30–42 | +7% |
| 4 | 37.5 | 5–6 | 38 | 28–38 | 10–14 | 38–52 | +0% ~ +37% |
| 5（精英） | 44 / **352** | 5–6 + 精英 | 55 | 32–42 | 14–18 | 46–60 | **−16% ~ +9%** |
| 6 | 52 | 6–7 | 60 | 38–48 | 18–24 | 56–72 | −7% ~ +20% |
| 7 | 54 | 7–8 | 68 | 42–54 | 22–30 | 64–84 | −6% ~ +24% |
| 8 | 56 | 8–9 | 78 | 48–60 | 26–34 | 74–94 | −5% ~ +21% |
| 9 | 58 | 9–10 | 88 | 52–66 | 30–40 | 82–106 | −7% ~ +20% |
| 10（Boss） | 60 / **3600** | 10 + Boss | 95 | 55–70 | 35–45 | 90–115 | −5% ~ +21% |

**读法**：每波「余量」在 0% 附近摆动意味着**卡线**——玩家稍微少拿一张卡就打不过。这是刻意的：第 5 波（精英）与第 6 波是**第一个卡点**，第 10 波 Boss 是**第二个卡点**。

#### 三个卡点的调法

| 卡点 | 症状 | 调法 |
| --- | --- | --- |
| 第 5 波精英 352 血 | 玩家打不死精英 → 精英贴脸 → 秒 | 精英血 = `ENEMY_HEALTH_LATE_BASE(50) × ELITE_HEALTH_MULT(8) = 400`。若实测打不动，降 `ELITE_HEALTH_MULT` 到 6.5（325 血） |
| 第 6 波怪血跳变 | 44 → 52，跳 18%（两段式曲线断点） | `ENEMY_HEALTH_LATE_BASE` 50 → 47（第 6 波 47，连续） |
| 第 10 波 Boss | 输出窗口 52s，需 31–40s 打死 | 若实测超时，`SKILL_DAMAGE_SCALE` 0.25 → 0.30（全体技能 +20%） |

#### 与 D4 升级曲线的联动

14–16 级要求 90 杀 × 2 XP。实测一局 91 杀是在「无技能、裸装、8 级」的条件下。加了技能后杀怪更快，可能到 18–20 级。**必须实测校准**，若超过 18 级就回调 `XP_GROWTH` 到 2.2。

**验收标准**：三个角色各跑 1 局 AUTOPLAY，等级落在 14–16，死亡波次：纯挂机（不动）应死在第 5–6 波，正常走位应打到第 10 波。

---

## §6 实现拆分

### 6.1 文件清单

#### 新建

| 文件 | 作用 | 优先级 |
| --- | --- | --- |
| `scripts/data/skill_data.gd` | `SkillData extends UpgradeData`，追加 §0-D1 的 13 个字段 + `can_level_up()` / `apply_level(run, level)` | **P0** |
| `scripts/data/skill_pool.gd` | `SkillPool extends RefCounted`，`load_from_dir` / `draw(count, run, weights, rng)`，复用 UpgradePool 的加权逻辑 + 角色权重 + 已持有 ×1.5 | **P0** |
| `resources/skills/*.tres` | 29 个技能资源（修好 `tools/gen_skills.gd` 后生成） | **P0** |
| `scripts/combat/skill_caster.gd` | 主动技能自动施放器：冷却管理、目标选择、施放分发 | **P0** |
| `scripts/combat/summon_unit.gd` | 召唤物：索敌、移动、攻击、受伤、死亡重生 | **P0** |
| `scripts/combat/summon_manager.gd` | 召唤物生命周期管理（上限、重生、清理） | **P0** |
| `scripts/combat/aura_field.gd` | 光环：半径计算、0.5s tick、范围内敌人筛选 | **P0** |
| `scripts/combat/relic_pickup.gd` | 掉落物：地面漂浮、磁吸、拾取 | **P0** |
| `resources/bonds/summon.tres` | `bond_summon` 第 7 条羁绊 | **P0** |
| `resources/relics/bone_fetish.tres` / `spirit_lantern.tres` | 2 个召唤标签道具 | **P0** |
| `scripts/ui/skill_panel.gd` | 技能三选一面板（可改造 `upgrade_panel.gd`，见 6.2） | **P0** |
| `tests/skill_test.tscn` / `.gd` | 技能数据层 + 抽取 + 升级 | **P0** |
| `tests/summon_test.tscn` / `.gd` | 召唤物生成/攻击/挡刀/重生 | **P1** |
| `tests/bond_system_test.tscn` / `.gd` | 7 条羁绊 × 3 档 + 技能等级计数 | **P0** |
| `tests/build_integration_test.tscn` / `.gd` | 端到端：选角色 → 学技能 → 凑羁绊 → 打 Boss | **P1** |

#### 追加/修改

| 文件 | 改动 | 优先级 |
| --- | --- | --- |
| `scripts/autoload/run_state.gd` | 新增 `skill_levels: Dictionary`、`summon_*` 层、`penalty_*` 三层、`total_skill_damage_mult()`、`total_aura_radius_mult()`、`total_summon_*()`；`total_crit_chance()` clamp 下限改 −0.10（D-1.4）；`total_damage_taken_mult()` 并入 penalty | **P0** |
| `scripts/autoload/game_config.gd` | `ENEMY_XP_REWARD` 1→2、`XP_BASE_TO_LEVEL` 5→3、`XP_GROWTH` 3→1.8、新增 `SKILL_DAMAGE_SCALE := 0.25`、`SUMMON_RESPAWN_DELAY := 3.0`、`AURA_TICK_INTERVAL := 0.5`、`AURA_BASE_RADIUS := 120.0` | **P0** |
| `scripts/game/main.gd` | `start_new_run()` 加 `Relics.reset()` + `Bonds.recompute({})` + 清技能；`_on_level_up` 走技能池；`_on_upgrade_chosen` 支持 SkillData（升级已有技能）；精英击杀额外 1 次选择 | **P0** |
| `scripts/combat/player.gd` | `_fire_at()` 改走 `total_crit_mult()`（D7）；`take_damage()` 乘 `total_damage_taken_mult()`（D7）；挂 `SkillCaster`；**加横向拖动**（v4 基线） | **P0** |
| `scripts/combat/enemy.gd` | `_check_player_contact()` 先检查召唤物；`_die()` 加道具掉落 | **P0** |
| `scripts/combat/enemy_spawner.gd` | **删除 `_roll_fast()` 与 `Kind.FAST`**（D8 遗留 bug） | **P0** |
| `scripts/combat/gold_pickup.gd` | 修金币平方 bug（`gold_gain()` 内已乘，外层不要重复） | **P0** |
| `scripts/ui/hud.gd` | 删 `:400` 调试 print；加技能栏（已学技能 + 等级）、召唤物计数、羁绊档位 | **P1** |
| `scripts/ui/upgrade_panel.gd` | 改造成 `skill_panel` 或加 SkillData 分支 | **P0** |
| `scripts/ui/shop_panel.gd` | 1 个装备位随机变道具（25%） | **P1** |
| `resources/characters/*.tres` | `skill_pool_weights` 的 key 改成类别名（§1.5） | **P0** |
| `scripts/data/relic_data.gd` | 追加 `bonus_summon_damage` / `bonus_summon_health` / `bonus_summon_count` | **P0** |
| `tools/gen_skills.gd` | 标签按 §4.3 映射重写；`negative` 改成 `negative_key` + `negative_per_level` 结构化 | **P0** |
| `tests/run_all.ps1` | 挂新测试组 | **P0** |

### 6.2 关键实现要求

#### 技能池抽取

```
draw(count, run, weights, rng):
  候选 = 所有技能 + 18 张升级卡
  过滤 = 满级的技能 / 满层的升级卡
  权重 = 稀有度权重(GameConfig.RARITY_WEIGHTS) × 角色类别权重 × (已持有 ? 1.5 : 1.0)
  抽 3 张不重复
```

#### 升级已有技能

`_on_upgrade_chosen` 分两路：

- `SkillData` 且 `RunState.skill_levels.has(id)` → `skill_levels[id] += 1`，**不重复累加属性**（属性由 `total_*()` 按 `skill_levels[id]` 动态算）
- 否则 → 首次学习，`skill_levels[id] = 1`

⚠️ **这是最容易做错的地方**：被动技能的属性**不能**在选中时一次性 `+=` 到 `RunState.damage_mult`（那样升级时会重复叠加）。必须改成 `total_*()` 里按 `skill_levels` 动态求和。这意味着 `RunState` 要新增一个 `skill_bonus(key) -> float` 方法，遍历 `skill_levels` 累加对应技能的每级增量 × 等级。

#### 召唤物挡刀

`enemy._check_player_contact()` 改为：

1. 先查 `get_tree().get_nodes_in_group("summons")`，找半径内的召唤物
2. 有 → 打召唤物（召唤物扣血，`ENEMY_TOUCH_COOLDOWN` 生效）
3. 无 → 打玩家

召唤物血量见 §5.2，被打破后 3s 重生。

### 6.3 工作量估算

| 阶段 | 内容 | 人日 |
| --- | --- | --- |
| **P0** | SkillData + SkillPool + 29 技能资源 + 技能面板改造 + RunState 技能层/惩罚层 + 角色天赋接线 + 7 条羁绊 + 道具掉落 + 召唤物/光环/施放器 + 5 个测试组 + 3 个遗留 bug | **9–12** |
| **P1** | 道具商店位、HUD 技能栏/召唤物/羁绊显示、召唤物挡刀细节、数值校准（3 角色 × 3 局） | **4–6** |
| **P2** | 低血增伤（bond_blood 第 3 档）、技能满级升华（Lv.max 追加特效）、角色专属技能（每角色 2 个独占）、羁绊特殊效果（燃烧/冰冻/反弹） | **5–8** |

**P0 必须先做的原因**：没有 P0，技能系统根本不存在，羁绊只有 6 条道具线（技能不计），召唤物不存在，`bond_summon` 是死线。P0 完成即可玩通一局。

### 6.4 P0 落地顺序（严格按此顺序，每步可验证）

| # | 步骤 | 验证 |
| --- | --- | --- |
| 1 | 修 3 个遗留 bug（金币平方 / `Kind.FAST` / HUD print） | 现有 14 组测试全绿 |
| 2 | `SkillData` + `SkillPool` + 修好 `gen_skills.gd` 生成 29 个 `.tres` | `resources/skills/` 有 29 个文件，`SkillPool.all().size() == 29` |
| 3 | `RunState` 加技能层/惩罚层/`skill_bonus()`，`total_*()` 按等级动态算 | 单测：学 Lv.3 铁皮 → 减伤 = 12% |
| 4 | 角色天赋接线（`total_crit_mult` / `total_damage_taken_mult` 补调用） | 断刃暴击倍率 = 4.0；铁壁受伤 ×1.25 |
| 5 | 技能面板三选一 + 升级已有技能 + XP 曲线调 D4 | 一局能到 14–16 级 |
| 6 | 被动技能生效（BODY / PHYSICAL 8 个） | 学满级铁皮，减伤正确 |
| 7 | 主动技能施放器（SPELL / AOE / SINGLE 12 个） | 火球按 1.4s 自动打最近敌人 |
| 8 | 召唤物（4 个 + 挡刀） | 狼能打死怪；怪撞狼不撞玩家 |
| 9 | 光环（4 个） | 烈焰领域半径内每秒掉血 |
| 10 | 道具掉落 + `Relics.reset()` 接线 | 精英必掉 1 个；第二局道具清空 |
| 11 | `bond_summon` + 2 个召唤道具 + 技能等级计羁绊 | 3 级狼 + 1 件骨雕 = summon 4 档 |
| 12 | 3 角色 × 3 局 AUTOPLAY 校准 | 等级 14–16；挂机死第 5–6 波；走位打到第 10 波 |

---

## 附录 A 三个角色的完整体验描述

### 断刃（`blade`）
开局 13 伤害、0.55s 一发，前两波怪一枪一个。但暴击率 −10%，**前 4 波永远不暴击**——天赋 `talent_crit_mult=2.0` 是张空头支票。玩家必须在升级时优先抢「精准打击」把暴击率拉回正数，拉到 0 以上的那一刻，暴击倍率直接是 4.0（普通角色 2.0）。断刃的整局节奏是「还债 → 爆发」：前 6 波憋着，第 7 波后一枪一个精英。

死穴：90 血，第 5 波精英贴脸两下就死。必须靠走位。

### 秘术师（`arcanist`）
开局 7.5 伤害、0.61s 一发，**三个角色里最弱**，第 2 波就吃力。但技能池权重把 SUMMON/SPELL/AURA 全部拉到 2.0–2.5，第 3 波就能拿到第一个召唤技能。一旦有了铁背狼挡刀 + 烈焰领域铺场，节奏立刻反转——秘术师不靠自己的枪，靠场上 6 个单位。

死穴：85 血，而且**不学技能就是废物**。如果前 3 次三选一都抽不到召唤/法术，这一局基本废了。这是赌博型角色。

### 铁壁（`guardian`）
140 血、10% 减伤、每秒回 2.5，站着不动也死不了。但伤害只有 9、还要 ×1.25 挨打。前 5 波打得很慢，靠回血硬耗。技能池偏向 BODY，第 5 波能叠出 30%+ 减伤 + 高回血，**成为场上唯一不会死的单位**。铁壁的胜利方式不是打死怪，是熬到第 10 波。

死穴：Boss 3600 血，铁壁的 DPS 是所有角色里最低的，可能打不完 52s 的窗口。必须靠「屠戮者」这类对 Boss 增伤的技能。

---

## 附录 B 与现有系统的兼容性检查

| 现有系统 | 是否受影响 | 说明 |
| --- | --- | --- |
| 18 张升级卡 | 保留，共池 | 无标签，不参与羁绊 |
| 4 槽装备 | 不受影响 | 商店照常 |
| 商店流程 | P1 加 1 个道具位 | 其余不变 |
| 波次状态机 | 不受影响 | 只在升级点接入技能池 |
| 局外成长（6 项） | 不受影响 | `apply_meta_bonuses` 顺序不变 |
| 存档 | 需追加 `skill_levels`? | **不需要**——技能是局内状态，不存 |
| 主菜单/角色选择 | 已接线 | 只需修 `skill_pool_weights` 的 key |
| 音效/震屏 | 可复用 | 技能施放复用 `Sfx` 与 `ScreenFx.shake` |
| 现有 14 组测试 | 需同步更新 | `build_test` 的羁绊断言不变；`content_test:134` 的 `Kind.FAST` 断言需删 |
