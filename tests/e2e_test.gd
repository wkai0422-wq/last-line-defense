extends Node
## AUTOPLAY 自动验收：跑完整一局，按硬性规则判定 pass/fail，不靠人看日志。
## 用法：$env:AUTOPLAY="1"; godot_console --headless --path F:\Godot res://tests/e2e_test.tscn
## 退出码 0 = 全部断言通过，1 = 有失败项。

var _pass := 0
var _fail := 0
var _run: Node = null
var _samples: Array[Dictionary] = []
var _last_t := -100.0
var _finished := false


func _ready() -> void:
	OS.set_environment("AUTOPLAY", "1")
	var scene := load("res://scenes/game/main.tscn") as PackedScene
	_run = scene.instantiate()
	add_child(_run)
	await get_tree().process_frame
	await get_tree().process_frame
	# 让一局真正跑完：最多 15 分钟游戏内时间
	var t0 := Time.get_ticks_msec()
	var limit_ms := 900_000
	while not _finished and Time.get_ticks_msec() - t0 < limit_ms:
		await get_tree().process_frame
		_sample()
		if not RunState.is_run_active and _samples.size() > 2:
			_finished = true
	_report()
	get_tree().quit(0 if _fail == 0 else 1)


## 每 10 秒采一个点，记录整局的成长曲线。
func _sample() -> void:
	if not RunState.is_run_active:
		return
	if RunState.survival_time - _last_t < 10.0:
		return
	_last_t = RunState.survival_time
	var bond_count := 0
	if is_instance_valid(Bonds):
		bond_count = Bonds.active_bonds().size()
	var relic_count := 0
	if is_instance_valid(Relics):
		relic_count = Relics.owned.size()
	var skill_count := 0
	if is_instance_valid(Skills):
		skill_count = Skills.learned.size()
	_samples.append({
		"t": RunState.survival_time,
		"wave": _wave(),
		"lv": RunState.level,
		"kills": RunState.kills,
		"gold": RunState.gold,
		"bonds": bond_count,
		"relics": relic_count,
		"skills": skill_count,
	})


func _wave() -> int:
	var sp := _run.get_node_or_null("World/Spawner")
	if sp != null and "wave_index" in sp:
		return int(sp.wave_index)
	return 0


func _check(ok: bool, label: String) -> void:
	if ok:
		_pass += 1
		print("  PASS  ", label)
	else:
		_fail += 1
		print("  FAIL  ", label)


func _report() -> void:
	print("")
	print("[整局采样 %d 点]" % _samples.size())
	for s in _samples:
		if int(float(s["t"])) % 60 < 10:
			print("  t=%3d wave=%2d lv=%2d kills=%3d gold=%3d relics=%d skills=%d bonds=%d" % [
				int(float(s["t"])), int(s["wave"]), int(s["lv"]), int(s["kills"]),
				int(s["gold"]), int(s["relics"]), int(s["skills"]), int(s["bonds"])])

	print("")
	print("[自动验收断言]")
	_check(_samples.size() >= 6, "整局至少采样 6 个点（实际 %d）" % _samples.size())

	# 1. 必须真的在打：有击杀、有金币、有等级成长
	var last: Dictionary = _samples.back() if _samples.size() > 0 else {}
	_check(int(last.get("kills", 0)) >= 30, "整局击杀 ≥ 30（实际 %d）" % int(last.get("kills", 0)))
	_check(int(last.get("lv", 0)) >= 4, "整局等级 ≥ 4（实际 %d）" % int(last.get("lv", 0)))

	# 2. 成长系统必须都动起来：技能、道具、羁绊
	var max_skills := 0
	var max_relics := 0
	var max_bonds := 0
	for s in _samples:
		max_skills = maxi(max_skills, int(s["skills"]))
		max_relics = maxi(max_relics, int(s["relics"]))
		max_bonds = maxi(max_bonds, int(s["bonds"]))
	_check(max_skills >= 2, "学到技能 ≥ 2 个（实际 %d）" % max_skills)
	_check(max_relics >= 2, "拾取道具 ≥ 2 件（实际 %d）" % max_relics)
	_check(max_bonds >= 1, "激活羁绊 ≥ 1 条（实际 %d）" % max_bonds)

	# 3. 羁绊只能增不能减（历史 bug：技能与道具两个来源互相覆盖）
	var bond_ok := true
	var prev := 0
	for s in _samples:
		var cur := int(s["bonds"])
		if cur < prev:
			bond_ok = false
			print("    羁绊在 t=%.0f 从 %d 掉到 %d" % [float(s["t"]), prev, cur])
		prev = cur
	_check(bond_ok, "已激活羁绊数量全程不下降")

	# 4. 必须推进到中后段（说明难度不是一上来就死）
	_check(int(last.get("wave", 0)) >= 5,
		"推进到第 5 波及以后（实际第 %d 波）" % int(last.get("wave", 0)))

	# 5. 一局必须有明确结局（死亡或通关），不能无限跑
	_check(_finished, "一局在时限内结束（死亡或通关）")

	print("")
	print("==== %d passed, %d failed ====" % [_pass, _fail])
