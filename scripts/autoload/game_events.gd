extends Node
## 全局事件总线：战斗层只负责发信号，UI 层只负责监听，互不引用。
## 新增事件时只改这里，避免脚本之间互相 get_node 硬引用。

## 受击来源类型：结算页按来源归因（B2），缺来源时按 UNKNOWN 记为不可追溯。
enum HitSource { ENEMY_CONTACT, ENEMY_SHOT, UNKNOWN }

signal player_health_changed(current: float, maximum: float)
signal player_hit(amount: float)
## 带来源的受击：amount 为实际扣血（已过减伤与易伤），wave_index / archetype / source 供结算归因。
signal player_damaged(amount: float, wave_index: int, archetype: int, source: int)
signal enemy_died(position: Vector2, xp_reward: int)
signal enemy_hit(position: Vector2, damage: float, is_crit: bool)
signal gold_collected(amount: int, position: Vector2)
## 一次开火：bullet_count 为本次发射的弹数，interval 为与上一次开火的间隔（秒）。
signal weapon_fired(bullet_count: int, interval: float)
## 同一发子弹累计有效命中数达到 count（贯穿战果）。
signal projectile_pierced(hit_count: int, position: Vector2)
signal wave_started(wave_index: int)
signal wave_cleared(wave_index: int)
signal boss_died
signal run_started
signal run_ended(kills: int, survival_time: float, level: int)
signal run_won(kills: int, survival_time: float, level: int)
signal upgrade_applied(upgrade_id: StringName, title: String)
signal notice(text: String)
