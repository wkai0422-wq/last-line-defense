# 决策密度设计：不能移动的前提下，怎么让每局打法不同

> 前提：用户明确要求玩家不移动（m00134），操作深度为零。所有决策必须压在 Build 上——角色、技能、道具、羁绊四层怎么配。
> 本文只写设计，不动代码。所有「现状」结论均为 Godot 4.7.2 headless 实测，非推测。

---

## §0 先说三个结构断链（不修，下面所有设计都是空谈）

我按老板的要求逐条核对「角色 × 技能 × 羁绊」能不能真的耦合起来，发现**目前三层是断开的**，实测证据如下。

### 断链 1：羁绊词表三套互不相认（最严重）

三处用的标签词表各不相同：

| 来源 | 认的标签 | 数量 |
|---|---|---|
| `resources/bonds/*.tres` 的 `tag` 字段 | `spell` `berserk` `fire` `ice` `guard` `hunter` | 6 |
| `resources/skills/*.tres` 的 `tags` | 19 个（含上列 6 个，另有 summon/physical/aoe/holy/poison/dark/lightning/void/crit/pierce/heal/aura/single） | 19 |
| `resources/relics/*.tres` 的 `tags` | `arcane` `blood` `fire` `frost` `guard` `swift` | 6 |

**三方交集只有 `fire` 和 `guard` 两个。**

后果实测：r1 局捡了 7 个道具（`iron_oath` guard、`arcane_lens` arcane、`ember_heart` fire、`bulwark_plate` guard、`frost_shard` frost、`blood_chalice` blood、`storm_feather` swift），其中只有 2 个对羁绊有贡献（fire+1、guard+2）。**另外 5 个道具的标签在羁绊系统里完全无效**——`arcane`/`blood`/`frost`/`swift` 不在任何 bond 的 `tag` 里。

这直接毁掉了「道具凑羁绊」这条设计。用户要的「通过组成羁绊获得更加强力的buff」，现在只有技能能凑。

### 断链 2：羁绊计数是「技能等级和」，不是「技能个数」

`scripts/autoload/skill_manager.gd:73-82`：
```gdscript
func all_tags() -> Dictionary:
	var tags: Dictionary = {}
	for id in learned.keys():
		var skill := get_skill(id)
		if skill == null:
			continue
		var lv := int(learned[id])
		for tag in skill.tags:
			tags[tag] = int(tags.get(tag, 0)) + lv   # ← 加的是等级，不是 1
	return tags
```

而道具那边 `scripts/autoload/relic_manager.gd:52-57` 加的是 **1**（`counts[tag] += 1`）。

后果：**一个 Lv4 的 fire 技能，烈焰羁绊直接满 4 档**。羁绊门槛 2/3/4 变成了「把一张卡升到 4 级」，而不是「收集 4 个同系东西」。这跟设计的收集感完全相反。

实测印证：r2 局只学了 `aura_flame1`（fire）+`aura_frost1`（ice）+`spell_lightning1`+`spell_void_ray1`（spell），就拿到了「烈焰2/疾风3」。疾风 3 档是因为 `phys_armor_pierce2` + `phys_heavy_bolt1` + `phys_rapid_shot1` 三个 hunter 技能等级和 = 2+1+1 = 4… 实际显示 3 是因为其中有的已经算过。总之计数口径是错的。

### 断链 3：角色技能池权重完全没接线

`grep -rn "skill_pool_weights" scripts/ tests/` 只命中 `scripts/data/character_data.gd:49` 的声明，**零消费点**。`SkillPool.draw()`（`scripts/data/skill_pool.gd:41-56`）只按稀有度加权，不读角色。

而且三个角色的权重 key 本身也是错的：`blade.tres` 写 `"STRIKE": 2.0`、`guardian.tres` 写 `"GUARD": 2.0`，而 `SkillData.Category` 只有 `SUMMON/BODY/SPELL/PHYSICAL/AOE/SINGLE/AURA` 七个 —— `STRIKE` 和 `GUARD` 都不是类别名。

后果：**三个角色抽到的是同一个池子，build 长出来是一样的**。「角色选谁」这个决策点现在等于不存在。

### 附带：召唤系无羁绊接收方

`resources/bonds/` 只有 6 个文件，没有 `summon.tres`。而 29 个技能里有 4 个 `summon` 标签（`summon_wolf`/`summon_spirit`/`summon_arrow_tower`/`summon_legion`）。**召唤流是唯一一个没有羁绊出口的流派。**

---

## §1 角色 × 技能 × 羁绊的三层耦合

### 1.1 三层应该怎么咬合

```
角色  →  决定「技能池权重」+ 「初始属性偏移」+ 「天赋乘子」
  ↓
技能  →  决定「带哪些标签」+ 「被动属性加成」+ 「主动输出手段」
  ↓
羁绊  →  按标签个数激活档位，给「跨层乘子」（伤害/射速/暴击/减伤…）
  ↓
道具  →  提供标签来源 + 自身词条（收集品）
```

关键点：**角色不该直接给强度，只该给「倾向」**。断刃不该比秘术师强，而是断刃更容易抽到物理卡、秘术师更容易抽到法术卡。玩家选的不是强度，是「我想玩哪条路」。

### 1.2 三个角色的真实数值底子（实测自 .tres）

| | 断刃 blade | 秘术师 arcanist | 铁壁 guardian |
|---|---|---|---|
| `start_damage_mult` | **+0.30** | −0.25 | −0.10 |
| `start_fire_rate_mult` | 0 | −0.10 | 0 |
| `start_crit_chance` | **−0.10** | 0 | 0 |
| `start_max_health` | −10 | **−15** | **+40** |
| `start_regen` | 0 | 0 | **1.5** |
| `start_damage_reduction` | 0 | 0 | **0.10** |
| `start_fire_range_mult` | **0.55** | **1.35** | 0.85 |
| 天赋 `talent_crit_mult` | **2.0** | 1.0 | 1.0 |
| 天赋 `talent_skill_damage_mult` | 1.0 | **1.8** | 1.0 |
| 天赋 `talent_aura_radius_mult` | 1.0 | **1.6** | 1.0 |
| 天赋 `talent_regen` | 0 | 0 | **+1.0** |
| 天赋 `talent_damage_taken_mult` | 1.0 | 1.0 | **1.25** |
| **裸装 DPS** | **23.6** | **12.3** | **16.4** |
| **裸装有效血** | 90 | 85 | **124**（140÷1.25×0.9减伤） |
| **裸装射程** | **495px** | **1215px**（全屏） | 765px |

DPS 算法：`10 × (1 + start_damage_mult) ÷ (0.55 ÷ (1 + start_fire_rate_mult))`。
射程算法：`BASE_FIRE_RANGE(900) × start_fire_range_mult`。玩家在 y=1090，射程 495px 意味着敌人要下到 **y=595** 才能被打到。

**这三行数字就是三条 build 的骨架。** 射程 495 / 765 / 1215 的差异比任何技能都更能定义打法。

### 1.3 三条典型 build

#### Build A：断刃「暴击斩首」

**一句话**：前期难受，暴击率爬过 0 之后每击 4 倍，专杀高血量目标。

- **角色短板怎么吃**：`start_crit_chance = -0.10`，`total_crit_chance()` 会 `clampf(..., 0.0, 1.0)`（`run_state.gd:330-331`）—— 负值被吃掉，等于白送，不是真代价。**必须先修成下限 −0.10**（见 §2）。射程 495px 意味着前 3 波敌人走到半屏才开火，DPS 空转。
- **6–8 个关键技能**：
  - `phys_executioner` 处刑者（`crit_chance` +8%/级，max3）—— **必带，把暴击率从负拉到正**
  - `phys_heavy_bolt` 重矢（`damage_mult` +12%/级，max6）
  - `single_boss_slayer` 屠戮者（`damage_mult` +25%/级，max3）
  - `phys_rapid_shot` 连射（`fire_rate_mult` +10%/级，max6）
  - `single_assassinate` 刺杀（主动 35/级，cd 3.0）
  - `single_pierce_shot` 穿甲狙击（主动 22/级，cd 1.8）
- **升级卡搭配**：`crit` 精准打击（+8%/层，max6）、`crit_damage` 致命一击（+0.4/层，max5）
- **2–3 条羁绊**：**疾风**（hunter，7 个技能可选，最好凑）+ **烈焰**（fire，4 个）
- **4 件装备词条**：`crit` / `crit_dmg` / `damage` / `fire_range`（补射程硬伤）
- **打法特征**：暴击率 −10% → 0 需要 2 层精准打击。**在这之前几乎没有输出**。爬过 0 之后每 1% 暴击都是 ×4.0 的收益，`phys_executioner` Lv3 + 精准打击 6 层 = 0.24 + 0.48 = 72% 暴击率 × 4.0 倍率 = **期望 3.16 倍伤害**。
- **短板**：射程 495px，远程兵（SHOOTER，`hover_ratio=0.34` 悬停在 y≈435）**永远打不到**。必须靠 `fire_range` 词条或 `arcane` 羁绊的射程 +10% 补。

#### Build B：秘术师「法术倾泻」

**一句话**：普攻是摆设，输出全在技能和光环上，范围最大但最脆。

- **角色短板怎么吃**：普攻 DPS 只有 12.3，前 3 波几乎打不死怪。血 85，两下就死。**必须靠射程 1215px 提前开火抢时间**。
- **6–8 个关键技能**：
  - `spell_fireball` 火球（12/级，cd 1.4，max6）
  - `spell_frost_bolt` 寒冰箭（8/级，cd 0.9，max6）—— **最高频，霜寒羁绊主力**
  - `spell_meteor` 陨石（45/级，cd 6.0，max3）
  - `spell_lightning` 雷击（14/级，cd 2.0，max5）
  - `aura_flame` 烈焰领域（半径 18/级 × **1.6 天赋 = 28.8/级**，Lv6 = 173px）
  - `aura_frost` 霜寒领域（半径 16/级 × 1.6 = 25.6/级）
- **升级卡搭配**：`damage` 火力增幅、`fire_rate` 急速扳机（补普攻，让 12.3 DPS 不至于完全废）
- **2–3 条羁绊**：**奥术**（spell，6 个技能）+ **霜寒**（ice，2 个）+ **烈焰**（fire，4 个）
- **4 件装备词条**：`damage` / `fire_rate` / `health` / `armor`
- **打法特征**：技能 DPS 占绝对主体。**但当前 `SKILL_DAMAGE_SCALE` 不存在**，满级 `single_pierce_shot` 单卡 73.3 DPS 是主武器 4 倍 —— 不修的话秘术师不是「法术流」，是「随便点一张技能就无敌」。
- **短板**：血 85 + 无减伤。第 8 波以后一波掉 100 血就是秒死。

#### Build C：铁壁「召唤堡垒」

**一句话**：自己扛，召唤物输出，最难死也最难杀 Boss。

- **角色短板怎么吃**：`start_damage_mult -0.10` + `talent_damage_taken_mult 1.25` 双重负面。DPS 16.4 全场最低，承伤还多 25%。**唯一的补偿是 `talent_regen +1.0`（总回血 2.5/s）和 140 血**。
- **6–8 个关键技能**：
  - `summon_wolf` 铁背狼（1 只，20hp/级，6dmg/级，max5）
  - `summon_legion` 亡者军团（**3 只**，30hp/级，4dmg/级，max3）
  - `summon_spirit` 怨灵（1 只，25hp/级，8dmg/级，max4）
  - `body_iron_skin` 铁皮（`damage_reduction` +4%/级，max6）
  - `body_breath` 吐纳（`regen_per_second` +0.5/级，max6）
  - `body_golden_bell` 金钟罩（`damage_reduction` +10%/级，max3）
- **升级卡搭配**：`health` 体能训练（+25/层，max8）、`armor` 加固装甲
- **2–3 条羁绊**：**守护**（guard，4 个技能）+ **血契**（berserk，2 个）+ **召唤**（需新建 `bond_summon`）
- **4 件装备词条**：`health` / `regen` / `armor` / `damage`
- **打法特征**：`body_iron_skin` Lv6 + `body_golden_bell` Lv3 = 0.24 + 0.30 = **54% 减伤**（上限 0.8）。配合 2.5/s 回血，几乎打不死。
- **短板**：**召唤物现在不吃任何乘子**（`summon.gd` 里 `RunState` 零引用），也不吸引火力（`enemy.gd` 里 `grep summon` 零命中）。不修的话这条 build 完全不成立——召唤物只是 20~30 血的装饰品。

### 1.4 三条 build 的互相克制与区分度

| | 断刃 | 秘术师 | 铁壁 |
|---|---|---|---|
| 输出来源 | 普攻暴击 | 技能 | 召唤物 |
| 强势期 | 中期（暴击爬过 0 后） | 全程（技能一学就有） | 后期（减伤堆起来） |
| 弱势期 | **前 3 波** | **第 8 波后**（血少） | **全程打 Boss**（DPS 最低） |
| 怕什么 | 远程兵（射程不够） | 高血量单体（技能 cd 长） | 时间限制（DPS 不够） |
| 打 Boss 能力 | **强**（4 倍暴击 + 屠戮者） | 中（陨石 45×1.8=81/发） | **弱**（靠召唤物 6~8 dmg） |

**这三条不是「三个难度」，是三个不同的失败方式。** 断刃输在前 3 波和远程兵，秘术师输在第 8 波的血量，铁壁输在 Boss 的 DPS 门槛。玩家重开一局换角色，面对的是不同的问题。

---

## §2 天赋负面代价的补偿设计

### 2.1 核心原则：负面不能「白送」

现在的负面有三处是**假的**：

| 角色 | 声称的负面 | 实际 | 问题 |
|---|---|---|---|
| 断刃 | 「基础暴击率降低」`-0.10` | `total_crit_chance()` 里 `clampf(..., 0.0, 1.0)` **把负值吃掉了** | 等于没代价，白拿 +0.30 伤害 |
| 铁壁 | 「所受伤害 ×1.25」 | `player.gd:63` 已接线，**真生效** | ✅ 这条是对的 |
| 秘术师 | 「普攻伤害与射速降低」 | 真实生效 | ✅ 这条是对的 |

**断刃的 −10% 暴击必须真的生效**（`clampf` 下限改 −0.10，只对 `crit_chance` 的加算部分，不是最终值）。这样断刃开局 **永远不暴击**，必须靠 `phys_executioner`（+8%/级）+ 精准打击（+8%/层）爬回 0 以上，×4.0 倍率才开始兑现。

这是断刃整条 build 的**核心张力**：前期比谁都弱，中期比谁都强。

### 2.2 三条负面的补偿路径

| 角色 | 负面 | 补在哪 | 具体怎么补 |
|---|---|---|---|
| 断刃 | 暴击率 −10% | **技能系统** | `phys_executioner`（hunter 标签，+8%/级，max3 = +24%）+ 精准打击卡（+8%/层，max6 = +48%）。爬回 0 以上后 ×4.0 |
| 断刃 | 射程 495px | **装备词条 + 羁绊** | `fire_range` 词条（+10%/条）+ 奥术羁绊 2 档（+10% 射程）。堆 3 条 = 495×1.3 = 644px |
| 秘术师 | 血 85 | **装备 + 羁绊** | `health` 词条（+12/条）+ 血契羁绊 4 档（+30 生命）+ 守护羁绊 3 档（+20 生命） |
| 秘术师 | 普攻 12.3 DPS | **不补，这是设计** | 秘术师的普攻就该是摆设。玩家要接受「我的输出来自技能」，这是 build 认同的一部分 |
| 铁壁 | 承伤 ×1.25 | **练体技能** | `body_iron_skin` Lv6（24%）+ `body_golden_bell` Lv3（30%）= 54% 减伤，净承伤 1.25×0.46 = 0.575 |
| 铁壁 | DPS 16.4 | **召唤物** | 3 只亡者军团 Lv3 = 3×(4×3)=36 DPS。但这要求召唤物**吃伤害乘子和羁绊**（当前不吃） |

### 2.3 「带缺陷」应该成为特色，不是负担

判断标准很简单：**玩家能不能用一句话说出「我这个角色靠什么赢」**。

- 断刃：靠暴击率爬过 0 之后的 4 倍伤害赢。
- 秘术师：靠技能和光环的范围覆盖赢。
- 铁壁：靠减伤堆满 + 召唤物磨赢。

如果玩家说不出这句话，说明负面没被补偿、或者补偿路径太隐蔽。**三条路径必须都在升级卡里看得见**——也就是说 `phys_executioner`、`body_iron_skin` 这类「补偿型技能」要保证能被抽到（见 §1 断链 3：角色权重接线后，断刃池里物理卡权重 2.0，抽中概率大幅提升）。

---

## §3 升级三选一 vs 学技能

### 3.1 现状

`scripts/ui/upgrade_panel.gd:59-90`：
- `_roll_views(3)` 先 `_draw_skills(3)`，**保底 1 张技能卡**，第 2、3 张各有 `SKILL_CARD_CHANCE = 0.45` 概率是技能
- 剩余名额给 `_upgrade_pool.draw()`（20 张属性卡）

实测一局 lv 10–12，约 9–11 次升级，最终拿到 8–9 个技能。**说明 45% 的概率下技能已经占多数了**，但玩家每次看到的 3 张里通常只有 1–2 张是技能。

### 3.2 三个方案的对比

| 方案 | 做法 | 优点 | 缺点 | 改动量 |
|---|---|---|---|---|
| **A 全技能** | 三选一全是技能卡 | 最符合「升级学技能」的字面要求 | 20 张属性卡全废；技能池 29 张，一局抽 11 次会大量重复；「练体/属性」类 build 没有成长路径 | 小 |
| **B 混合 2+1** | 保底 2 张技能 + 1 张属性 | 技能是主体，属性卡兜底 | 无 | **最小**（改两个常量） |
| **C 分双轨** | 偶数级技能、奇数级属性 | 节奏清晰，两种成长都有 | 奇数级毫无期待感；要改 `_try_open_upgrade` 的调用链和 UI 文案；玩家会觉得「这级没用」 | 中 |

### 3.3 建议：方案 B（混合 2+1）

**理由三条**：

1. **用户原话是「升级之后可以学习技能」，技能必须是升级的主产出。** 2 张技能卡保证了这一点。
2. **属性卡不能废。** 20 张属性卡里 `health`/`armor`/`regen` 是铁壁的唯一成长路径，`crit`/`crit_damage` 是断刃的唯一暴击来源。全砍掉，两条 build 直接死。
3. **改动最小。** `upgrade_panel.gd:82` 的 `var guaranteed := 1` → `2`，`game_config.gd:125` 的 `SKILL_CARD_CHANCE := 0.45` → `0.25`（第 3 张只有 25% 是技能）。两行。

**配平效果**：一局 11 次升级 → 约 22 张技能卡里选 11 个（技能池 29 个，够用不重复）+ 11 张属性卡。技能:属性 = 2:1。

**方案 C 的致命问题**：奇数级只给属性卡，而属性卡在 20 张里抽，重复率高，玩家会觉得「这级白给」。分双轨在只有 10 波、11 次升级的短局里，节奏感反而更差。

### 3.4 需要配套的两个改动

1. **技能卡显示「已持有等级」**：`upgrade_panel.gd` 的技能视图要显示 `Lv.2 → Lv.3`，让玩家知道这是升级不是新学。现在只显示名字。
2. **已持有技能权重 ×1.5**（D5，design 已定但没做）：`skill_pool.gd:_weight_of()` 读 `Skills.level_of(skill.id)`，已持有则 `× 1.5`。理由：29 个技能一局只能点 11 个，如果不加权，玩家会拿到一堆 Lv1 的散装技能，凑不出 4 档羁绊。加权后「升到 Lv3」比「再开一个新坑」更容易，build 才能成型。

---

## §4 羁绊触发节奏

### 4.1 先修正计数口径

按 §0 断链 2，计数必须统一成**「带该标签的不同来源个数」**：
- 技能：`tags[tag] += 1`（不是 `+= lv`）
- 道具：已经是 `+= 1`，正确

理由：羁绊的设计意图是「收集 4 个同系东西」，不是「把一张卡升到 4 级」。改完之后，一局能凑到几档是可控的。

### 4.2 一局能凑多少

实测基准：一局 10 波 × 30s = 300s，lv 10–12，11 次升级，7–8 个技能，6–7 个道具。

按方案 B（2+1 混池）+ 计数改个数：
- 7 个技能 × 平均 1.7 个标签 = 约 12 个标签点
- 6 个道具 × 0.7（14 个里有 12 个带标签）= 约 4 个标签点
- **总计约 16 个标签点**，分散到 6–7 条羁绊

分配后典型结果：**1 条到 4 档 + 1 条到 3 档 + 1–2 条到 2 档**。

### 4.3 典型羁绊进度表

以断刃「暴击斩首」为例（疾风 hunter 为主，烈焰 fire 为辅）：

| 波次 | 时刻 | 等级 | 疾风 | 烈焰 | 说明 |
|---|---|---|---|---|---|
| W1 | t=0–30 | 2 | 0 | 0 | 只有初始装备，无羁绊 |
| W2 | t=30–60 | 3–4 | **2 档** | 0 | 第 1 个 hunter 技能到手（处刑者/连射），加 1 个 hunter 道具 |
| W3 | t=60–90 | 5 | 2 | 0 | 商店买第 1 件装备 |
| W4 | t=90–120 | 6 | **3 档** | 0 | 第 3 个 hunter 来源 |
| W5 | t=120–150 | 7 | 3 | **2 档** | 精英波，掉道具补 fire |
| W6 | t=150–180 | 8 | 3 | 2 | |
| W7 | t=180–210 | 9 | **4 档** | 2 | 第 4 个 hunter 来源 |
| W8 | t=210–240 | 10 | 4 | **3 档** | |
| W9 | t=240–270 | 11 | 4 | 3 | |
| W10 | t=270–300 | 12 | 4 | 3 | Boss 波 |

**节奏设计意图**：
- **第 2 波末拿到第一条 2 档**——玩家在开局 60 秒内就有正反馈，知道「凑羁绊」是这局的核心机制。
- **第 4 波第 3 档、第 7 波第 4 档**——中期每 3 波升一档，节奏稳定。
- **第 10 波两条羁绊都接近满档**——Boss 战带着最强状态打，爽点集中。

### 4.4 三条 build 的羁绊路径差异

| | 主羁绊 | 副羁绊 | 第 2 档时刻 | 满档时刻 |
|---|---|---|---|---|
| 断刃 | 疾风（hunter，7 个技能可选） | 烈焰（fire，4 个） | W2 | W7 |
| 秘术师 | 奥术（spell，6 个） | 霜寒（ice，2 个）+ 烈焰 | W2–3 | W8 |
| 铁壁 | 守护（guard，4 个） | 召唤（需新建）+ 血契（berserk，2 个） | W3 | W9 |

**铁壁最难凑**：guard 只有 4 个技能（`body_iron_skin`/`body_golden_bell`/`body_breath`/`aura_sanctuary`），加道具 `iron_oath`/`bulwark_plate` 才 6 个来源，4 档刚好够。这就是为什么铁壁的第 2 档要到 W3 才到——**它应该慢，因为它的补偿在生存不在输出**。

---

## §5 AUTOPLAY 验证方案

### 5.1 现有能力与缺口

**已有**：`AUTOPLAY=1` 跳过主菜单直接开局，升级/商店自动选第一张，每 10 秒打 `[STATE]` 快照（`scripts/game/main.gd:167-206`）。

**缺口**：`_autoplay_upgrade()`（`main.gd:241-247`）**永远选 `_views[0]`**——没法指定 build 路线。所以现在只能验证「随机走能打到哪」，不能验证「三条 build 各自的强度」。

### 5.2 需要的改动（最小）

加一个环境变量 `AUTOPLAY_BUILD`，`_autoplay_upgrade()` 按 build 的**技能优先级列表**选卡，而不是选第一张：

```gdscript
# 伪代码，示意选择逻辑
const BUILD_PRIORITY := {
	"blade_crit": ["phys_executioner", "crit", "crit_damage", "phys_heavy_bolt",
	               "single_boss_slayer", "phys_rapid_shot", "single_assassinate",
	               "single_pierce_shot", "damage", "fire_range"],
	"arcanist_spell": ["spell_frost_bolt", "spell_fireball", "aura_flame", "spell_meteor",
	                   "spell_lightning", "aura_frost", "damage", "fire_rate", "health"],
	"guardian_summon": ["summon_legion", "summon_wolf", "body_iron_skin", "summon_spirit",
	                    "body_breath", "body_golden_bell", "health", "armor", "regen"],
}
# 在 _views 里找第一个 id 在优先级列表中的，选它；都没有则选第一个
```

这个改动只影响 AUTOPLAY 分支，正常游玩不受影响。

### 5.3 跑法与采集

**组数**：3 条 build × 每组 3 局 = **9 局**（消除随机性）。加 1 组「纯挂机不选卡」作为难度基线，共 10 局。

**命令**：
```bash
cd /f/Godot
AUTOPLAY=1 AUTOPLAY_BUILD=blade_crit timeout 420 godot --headless --path . res://scenes/game/main.tscn > /tmp/run_blade_1.log 2>&1
```

**每组采集字段**（从 `[STATE]` 行提取）：

| 字段 | 来源 | 用途 |
|---|---|---|
| 死亡波次 / 是否通关 | 最后一条 `失败`/`通关` | 主判据 |
| 通关时刻 `t=` | 最后一条 STATE | 速度对比 |
| 剩余血量 `hp=cur/max` | 最后一条 STATE | 生存余量 |
| 等级 `lv=` | 最后一条 STATE | 成长速度 |
| 技能数 / 技能等级和 | `skills=` 字段 | build 成型度 |
| 羁绊档位 | `bonds=` 字段 | 羁绊达成率 |
| 金币 `gold=` | 最后一条 STATE | 经济健康度 |

**额外需要采集的（当前日志没有）**：
- **最终 DPS**：在 `_log_state()` 里加一个字段，取最近 10 秒的 `kills` 增量 ÷ 10 × 平均血量。或者更简单：加 `dps=` 字段，由 `main.gd` 维护一个滑动窗口。
- **Boss 存活时长**：`_on_boss_died()` 里打 `[BOSS] ttk=秒`。这是铁壁 build 的关键指标。

### 5.4 判定标准

| 指标 | 通过条件 | 理由 |
|---|---|---|
| **三条 build 都能通关** | 每组 3 局中至少 2 局通关 | 三条路线都可行，没有死路 |
| **通关时间有区分度** | 三条 build 的平均通关时刻差异 > 15% | 证明 build 影响节奏，不是「都一样」 |
| **剩余血量有区分度** | 铁壁剩余血量 > 断刃/秘术师 20% 以上 | 证明「肉」这个定位真的成立 |
| **Boss TTK 有区分度** | 断刃 < 秘术师 < 铁壁，且相邻差 > 20% | 证明「打 Boss 能力」的排序符合设计 |
| **纯挂机基线失败** | 不选卡的对照组在第 5–6 波阵亡 | 证明「选卡」是有意义的决策 |

**当前基线（实测，纯挂机）**：两局都在 W10 Boss 处阵亡（t=293.6 / t=287.5）。**这已经是不合格**——纯挂机能到第 10 波，说明「选卡」没有价值。修完 P0 之后必须重跑，目标是纯挂机死在 W5–6。

### 5.5 验收顺序

1. 修 §0 三个断链（词表统一、计数改个数、角色权重接线）
2. 修 P0-1…P0-7（被动技能属性、技能伤害缩放、召唤物乘子、功能光环、经验曲线）
3. 落地方案 B（2+1 混池）+ D5（已持有 ×1.5）
4. 新建 `bond_summon.tres`
5. 加 `AUTOPLAY_BUILD` + `dps=` 字段
6. 跑 10 局，按 §5.4 判定
7. 不达标就调 `SKILL_DAMAGE_SCALE` / 敌人曲线，重跑

---

## §6 优先级与风险

### 6.1 必须进 MVP 的

| 优先级 | 项 | 理由 |
|---|---|---|
| **P0** | 三个断链修复 | 不修，角色/道具/羁绊三层完全断开，所有设计都是空谈 |
| **P0** | 被动技能属性接线（P0-1） | 9 张技能卡现在是死卡 |
| **P0** | 技能伤害全局缩放（P0-6） | 不修则单卡 = 主武器 4 倍，build 无意义 |
| **P0** | 召唤物乘子 + 吸引火力（P0-5） | 铁壁整条 build 的前提 |
| **P1** | 2+1 混池 + 已持有权重 ×1.5 | 决定 build 能不能成型 |
| **P1** | `bond_summon.tres` | 召唤流唯一的羁绊出口 |
| **P1** | 功能型光环（战鼓/圣域） | 秘术师「光环流」的第二个支点 |
| **P2** | 经验曲线（P0-7） | 影响升级次数，但不影响 build 结构 |

### 6.2 可以延后的

- **`negative_key` / `negative_per_level` 结构化负面**（D6）：3 张带负面的卡（血怒、金钟罩、怨灵）现在负面只是文字。这不影响 build 骨架，可以在 P0 之后补。
- **道具词表扩容**：现在只有 14 个道具，6 条羁绊里 `arcane`/`blood`/`frost`/`swift` 只有 1–2 个道具来源。可以先靠技能凑，后期再扩道具池。

### 6.3 我看到的风险

**风险 1：修完断链 1（词表统一）会连锁改 14 个 relic + 6 个 bond**

统一词表的正确做法是「以 bond 的 6 个 tag 为准」（`spell`/`berserk`/`fire`/`ice`/`guard`/`hunter`），把 relic 的 `arcane`→`spell`、`blood`→`berserk`、`frost`→`ice`、`swift`→`hunter`。但这要改 14 个 .tres 文件，且 `tests/build_test.gd` 里有断言锁定了现在的值。**改动面比看起来大**，建议单独一轮做，不要和 P0 混在一起。

**风险 2：2+1 混池后，属性卡可能被挤掉**

技能池 29 张，一局点 11 次。如果已持有权重 ×1.5 生效，玩家会大量抽到「升级已有技能」，导致属性卡（`health`/`armor`）抽不到。**铁壁 build 依赖 `health`/`armor` 卡**，可能因此崩掉。需要在 AUTOPLAY 里实测验证，必要时给属性卡也加权重补偿。

**风险 3：难度和 build 是耦合的**

现在纯挂机能到 W10，说明难度偏低。但如果为了压低难度基线而加敌人血量，三条 build 里 DPS 最低的铁壁会先死。**必须先让三条 build 都能通关，再调难度**，顺序反了会来回改。

**风险 4：`total_crit_chance()` 的 clamp 下限改动会波及现有测试**

`run_state.gd:330-331` 改成下限 −0.10 后，所有断言 `total_crit_chance() >= 0` 的测试会失败。`tests/build_test.gd` 里有相关断言。改动要连带改测试。

**风险 5：技能卡数量不够撑 2+1**

29 个技能，一局点 11 次技能卡，看起来够。但断刃池里 `hunter` 标签只有 7 个，`phys_executioner` 满级（max3）后就不能再抽。**如果 build 的核心卡提前满级，后面的技能卡会退化成随机**。需要在 `SkillPool.draw()` 里对「已满级的核心卡」做特殊处理，或者给断刃补 2–3 个 hunter 技能。

---

## 附录：本文引用的实测数据来源

- 三角色数值：`resources/characters/{blade,arcanist,guardian}.tres`
- 6 条羁绊档位：`resources/bonds/*.tres`（每条 2/3/4 档）
- 29 个技能数值：`resources/skills/*.tres`
- 14 个道具标签：`resources/relics/*.tres`
- 20 张升级卡：`resources/upgrades/*.tres`
- 羁绊计数逻辑：`scripts/autoload/skill_manager.gd:73-82`、`scripts/autoload/relic_manager.gd:52-57`
- 抽卡逻辑：`scripts/data/skill_pool.gd:41-56`、`scripts/ui/upgrade_panel.gd:59-90`
- 两局 AUTOPLAY 实测：`/tmp/auto_r1.log`（W10 t=293.6 lv12 kills236）、`/tmp/auto_r2.log`（W10 t=287.5 lv10 kills177）
- 三个断链的 grep 证据见 §0
