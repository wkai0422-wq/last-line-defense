extends Node
## 全局可调数值。所有魔法数字集中在这里，战斗/UI 脚本只引用常量名。

const VIEW_SIZE := Vector2(720.0, 1280.0)

# --- 场地布局 ---
const PLAYER_ANCHOR_Y := 1090.0
const ENEMY_SPAWN_Y := -60.0
const ARENA_LEFT := 40.0
const ARENA_RIGHT := 680.0
const DESPAWN_Y := 1250.0

# --- 玩家 ---
const PLAYER_MAX_HEALTH := 100.0
const PLAYER_RADIUS := 34.0

# --- 武器基线 ---
const BASE_WEAPON_DAMAGE := 10.0
const BASE_FIRE_INTERVAL := 0.55
const BASE_FIRE_RANGE := 900.0
## 每多一发弹道额外张开的角度（度）。单发时散射为 0，全弹道都打在准星上。
const SPREAD_PER_EXTRA_BULLET := 7.0
## 元素克制：克制时伤害倍率，被克制 / 同属性时的倍率。
const ELEMENT_WEAK_MULT := 1.5
const ELEMENT_RESIST_MULT := 0.6
## 反弹每次衰减的伤害比例。
const RICOCHET_DAMAGE_DECAY := 0.75
const BASE_PROJECTILE_SPEED := 900.0
const BASE_PROJECTILE_RADIUS := 7.0

# --- 经验 ---
const XP_BASE_TO_LEVEL := 5
const XP_GROWTH := 3

# --- 波次 ---
const TOTAL_WAVES := 10
const WAVE_INTERVAL := 30.0
## 本波剩余时间低于该值时停止刷新普通怪（留出清场窗口）。
const WAVE_STOP_SPAWN_AT := 1.0
const SPAWN_INTERVAL_START := 1.15
const SPAWN_INTERVAL_MIN := 0.42
## 每波刷怪间隔的递减量。原为 0.075，第 6 波时涌入速度是玩家清场速度的 2.8 倍，
## 导致「前 5 波满血、第 6 波 9 秒内暴毙」的断崖。降到 0.05 让曲线线性可控。
const SPAWN_INTERVAL_DECAY := 0.05

# --- 精英 / Boss ---
const ELITE_WAVE := 5
const BOSS_WAVE := 10
const ELITE_SPAWN_AT := 10.0
const BOSS_SPAWN_AT := 2.0
const ELITE_HEALTH_MULT := 8.0
const ELITE_SPEED_MULT := 0.8
const ELITE_DAMAGE_MULT := 2.0
const ELITE_SIZE_MULT := 1.6
const BOSS_HEALTH_MULT := 60.0
const BOSS_SPEED_MULT := 0.22
const BOSS_DAMAGE_MULT := 3.0
const BOSS_SIZE_MULT := 2.5
## Boss 战的目标时长（秒）：Boss 血量按玩家当前 DPS × 这个秒数反推。
## 固定血量倍率在成型 build 面前会让 Boss 几秒融化，所以要跟着玩家成长走。
const BOSS_FIGHT_SECONDS := 26.0
## Boss 血量相对固定倍率血量的最大放大倍数（防止低输出局把 Boss 顶成打不死的墙）。
const BOSS_HEALTH_CAP_MULT := 2.2
## Boss 炮击：移动慢，靠周期性弹幕施加压力；血量越低间隔越短（狂暴）。
const BOSS_SHOT_INTERVAL := 2.6
const BOSS_SHOT_INTERVAL_MIN := 1.1
const BOSS_SHOT_SPEED := 340.0
const BOSS_SHOT_DAMAGE_MULT := 0.55

# --- 金币 ---
const GOLD_NORMAL := 2
const GOLD_ELITE := 15
const GOLD_BOSS := 40
const BASE_PICKUP_RADIUS := 420.0
const GOLD_MAGNET_DELAY := 0.4
const GOLD_MAGNET_SPEED := 1400.0
const GOLD_DRIFT_SPEED := 220.0

# --- 局内道具掉落 ---
## 普通怪掉落道具的基础概率，随波次线性提高，上限 RELIC_DROP_MAX。
## 精英与 Boss 必掉（概率 1.0），不读这两个常量。
## 一局约 130-180 次击杀，取 4%~12% 意味着期望 6-15 件道具，能撑起羁绊构筑。
const RELIC_DROP_BASE := 0.04
const RELIC_DROP_GROWTH := 0.008
const RELIC_DROP_MAX := 0.12

# --- 商店 ---
const SHOP_EQUIP_OFFERS := 4
const SHOP_REFRESH_BASE := 10
const SHOP_REFRESH_STEP := 5
const SHOP_HEAL_PRICE := 30
## 回血按最大生命百分比（0.3 = 30%）。
const SHOP_HEAL_RATIO := 0.3
const EQUIP_SLOT_COUNT := 4
const EQUIP_SELL_RATIO := 0.5
## 金币溢出出口：永久强化（每层提升伤害，价格递增）
const TRAIN_PRICE_BASE := 40
const TRAIN_PRICE_STEP := 25
const TRAIN_DAMAGE_STEP := 0.10

# --- 敌人 ---
const ENEMY_BASE_HEALTH := 18.0
const ENEMY_HEALTH_GROWTH := 6.5
const ENEMY_HEALTH_LATE_BASE := 50.0
const ENEMY_HEALTH_GROWTH_LATE := 2.0
const ENEMY_BASE_SPEED := 52.0
## 每波怪物加速量。原为 4.5，配合旧的刷怪衰减会让第 6 波同时「又多又快」；
## 降到 3.0 把压力增长摊到 10 波里。
const ENEMY_SPEED_GROWTH := 3.0
const ENEMY_BASE_DAMAGE := 8.0
## 每波接触伤害增长。原为 1.5，第 6 波 15.5 点伤害配合 0.45s 无敌帧，
## 7 次命中就打死满血玩家；降到 1.0 让中期的每次失误都可挽回。
const ENEMY_DAMAGE_GROWTH := 1.0
const FAST_ENEMY_HP_MULT := 0.6
const FAST_ENEMY_SPEED_MULT := 1.35
const ENEMY_TOUCH_COOLDOWN := 0.8
const ENEMY_XP_REWARD := 1
## 玩家受击无敌帧：防止多只怪同帧叠加造成秒杀
const PLAYER_HIT_INVULN := 0.45

# --- 首局引导（只作用于引导局的第 1 波） ---
## 引导局默认角色：首次直接用铁壁开战，角色天赋留到玩家主动换角色时介绍。
const FIRST_RUN_CHARACTER_ID := &"guardian"
## 引导局首次升级的固定牌池（按显示顺序），数值读取对应资源而非硬编码。
const GUIDED_UPGRADE_IDS: Array[StringName] = [&"pierce", &"multishot", &"fire_rate"]
## 目标：第 N 次有效击杀触发首次三选一，且落在 10~18 秒的「空档不碰屏幕」窗口内。
const GUIDED_FIRST_PICK_KILLS := 5
const GUIDED_FIRST_PICK_WINDOW_MIN := 10.0
const GUIDED_FIRST_PICK_WINDOW_MAX := 18.0
## 引导局第 1 波的刷怪节奏：固定间隔、只用普通杂兵，保证击杀数随时间线性增长。
const GUIDED_SPAWN_INTERVAL := 2.6
## 引导局首批杂兵的落位：必须在铁壁实际射程内（900 × 0.85 ≈ 765 像素）形成稳定节奏。
const GUIDED_SPAWN_Y := 320.0
## 选卡后战果演示窗口：恢复战斗后这么多战斗秒内必须出现对应可见变化。
const GUIDED_DEMO_SECONDS := 5.0
## 「自动开火，守住防线」提示在开火后保留的秒数。
const GUIDED_AUTOFIRE_HINT_SECONDS := 3.0
## 首店：两件商品固定 6 金，同店限购一件。
const GUIDED_SHOP_PRICE := 6
const GUIDED_SHOP_BUY_LIMIT := 1
## 首店商品映射：首选卡 id -> [延续打法的商品, 补足短板的商品]。
## 资源缺失时回退到「输出 / 生存」两条选择。
const GUIDED_SHOP_PAIRS := {
	&"pierce": [&"pierce_mag", &"steady_trigger"],
	&"multishot": [&"split_mag", &"steady_trigger"],
	&"fire_rate": [&"steady_trigger", &"pierce_mag"],
}
const GUIDED_SHOP_FALLBACK_PAIR: Array[StringName] = [&"power_cell", &"plate_vest"]
## 结算归因：至少这么多次可追溯受击、且装甲伤害占比过半才给「带破甲强化」的目标。
const ARMOR_HINT_MIN_HITS := 3
const ARMOR_HINT_MIN_SHARE := 0.5

# --- 升级 ---
const UPGRADE_CHOICES := 3
const RARITY_WEIGHTS := {"common": 62.0, "rare": 28.0, "epic": 10.0}
## 每次升级额外出现技能卡的独立概率（第 1 张技能卡保底，不受此值影响）。
const SKILL_CARD_CHANCE := 0.45

# --- 音效 / 打击感 ---
## 播放器池大小：同帧多个音效轮流占位，防止互相打断。
const SFX_POOL_SIZE := 12
## 各音效音量（dB）。
const SFX_VOLUMES := {
	&"fire": -16.0, &"hit": -15.0, &"die": -11.0,
	&"levelup": -7.0, &"coin": -9.0, &"boss": -4.0, &"hurt": -9.0,
	&"pickup": -6.0,
}
## 屏幕震动：玩家受击 / 普通怪死亡 / 精英·Boss 死亡（像素）。
const SHAKE_HURT := 6.0
const SHAKE_KILL := 1.2
const SHAKE_KILL_SPECIAL := 10.0
const SHAKE_DURATION := 0.18
## 击杀精英/Boss 的顿帧时长（秒）。
const HITSTOP_KILL_SPECIAL := 0.09
## 连击窗口：这段时间内再次击杀则连击 +1，否则断连。
const COMBO_WINDOW := 2.5
## 暴击白闪。
const FLASH_ALPHA := 0.28
const FLASH_DURATION := 0.09
