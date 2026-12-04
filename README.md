# Last Line Defense · 最后防线

一个 Godot 4.7 写的竖屏割草守关游戏原型。

角色固定在屏幕底部不移动，自动向最近的敌人开火。你只需要做三件事：**选装备、选升级、花金币**。怪物从上方源源不断压下来，守住 10 波就算赢。

全部美术由 `_draw()` 程序化绘制，不依赖任何外部素材文件。

---

## 快速开始

```bash
# 需要 Godot 4.7+（GL Compatibility 渲染）
godot --path .

# 首次运行前建议先让编辑器扫描一次，生成 class_name 缓存
godot --headless --editor --quit --path .
```

## 玩法

| 环节 | 说明 |
| --- | --- |
| 战斗 | 角色固定在底部，自动锁定上方最近的敌人开火，无需操作 |
| 升级 | 击杀获得经验，升级时暂停游戏，从 3 张升级卡中选 1 张 |
| 商店 | 每波结束（30 秒）自动弹出并暂停，可购买装备、回血、刷新、永久强化 |
| 装备 | 4 个通用槽位，3 档稀有度，1–3 条词条（伤害 / 射速 / 暴击 / 生命 / 回血 / 经验 / 减伤 / 弹道 / 穿透等） |
| 精英 | 第 5 波刷出精英，血量与伤害显著更高 |
| Boss | 第 10 波刷出首领，击杀即通关；玩家血量归零则失败 |

### 波次与胜负

- 共 10 波，普通波每波 30 秒，Boss 波不限时直到分出胜负。
- 每波结束暂停并打开商店，关闭商店后进入下一波。
- 击杀第 10 波 Boss → **防线守住了**；生命归零 → **防线失守**。

### 金币

| 来源 | 金币 |
| --- | --- |
| 普通怪 | 2 |
| 精英 | 15 |
| Boss | 40 |

金币掉落物生成后短暂停留，随后飞向玩家（有拾取距离/速度词条影响）。

## 操作

| 操作 | 说明 |
| --- | --- |
| 鼠标点击 | 选择升级卡 / 购买商店物品 |
| `Enter` / `Space` | 结算页面重开一局 |
| `F9` | 调试：导出当前状态与截图 |

## 项目结构

```
project.godot               # 工程配置（竖屏 720x1280，GL Compatibility）
scenes/
  game/main.tscn            # 主场景
  actors/player.tscn        # 玩家
  combat/enemy.tscn         # 敌人（含精英 / Boss）
  combat/projectile.tscn    # 子弹
scripts/
  autoload/                 # GameConfig / GameEvents / RunState 三个单例
  data/                     # 升级卡与装备的数据模型与抽取逻辑
  combat/                   # 玩家、敌人、子弹、刷怪器、金币掉落
  ui/                       # HUD、升级面板、商店、结算页、背景
  game/                     # 主控流程
resources/
  theme/prototype_theme.tres
  upgrades/*.tres           # 9 张升级卡
tests/                      # 自动化测试
tools/                      # 升级卡生成器等工具
```

## 架构要点

- **三个 autoload 单例**：`GameConfig`（全部数值常量）、`GameEvents`（全局信号总线）、`RunState`（单局状态与属性叠加）。
- **属性分两层叠加**：升级卡层与装备层各自累加，最终由 `total_*()` 系列方法合并，互不干扰。
- **波次状态机**在 `EnemySpawner` 中，只负责刷怪与计时；何时开商店、何时结算由 `Main` 决定。
- **暂停安全**：所有会暂停游戏的 UI 都设置 `process_mode = PROCESS_MODE_ALWAYS`，并通过 `call_deferred` 在信号回调之外切换暂停状态。

## 运行测试

```powershell
# 一键跑全部测试（会先重建 class_name 缓存）
.\tests\run_all.ps1
```

测试覆盖：数值逻辑、波次状态机、商店流程、战斗数值联动、精英与 Boss、升级链路、受击链路、交付验收。

> **注意**：Godot 4.7 首次运行前必须让编辑器扫描一次（`godot --headless --editor --quit`），否则所有 `class_name` 类型都会解析失败。

## 无人值守自动游玩

用于无界面环境验证一整局是否跑得通：

```powershell
$env:AUTOPLAY = "1"
godot --headless --path .
```

会自动选升级卡、自动买东西，并按 10 秒间隔打印 `[STATE]` 状态快照（波次 / 等级 / 生命 / 击杀 / 金币 / 装备）。

## 已知限制

- 使用程序化占位图形，没有正式美术与音效。
- 单人单武器原型，不含多角色、多武器、成就、云存档与局外成长。
