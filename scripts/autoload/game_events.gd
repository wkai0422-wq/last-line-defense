extends Node
## 全局事件总线：战斗层只负责发信号，UI 层只负责监听，互不引用。
## 新增事件时只改这里，避免脚本之间互相 get_node 硬引用。

signal player_health_changed(current: float, maximum: float)
signal player_hit(amount: float)
signal enemy_died(position: Vector2, xp_reward: int)
signal enemy_hit(position: Vector2, damage: float, is_crit: bool)
signal gold_collected(amount: int, position: Vector2)
signal wave_started(wave_index: int)
signal wave_cleared(wave_index: int)
signal boss_died
signal run_started
signal run_ended(kills: int, survival_time: float, level: int)
signal run_won(kills: int, survival_time: float, level: int)
signal upgrade_applied(upgrade_id: StringName, title: String)
signal notice(text: String)
