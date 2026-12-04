class_name UpgradePool
extends RefCounted
## 升级池：按稀有度权重抽取不重复的候选卡，并过滤已满层的卡。
## 抽取逻辑独立成类，便于无头测试（不依赖场景树）。

var _upgrades: Array[UpgradeData] = []


func load_from_dir(dir_path: String) -> void:
	_upgrades.clear()
	var dir := DirAccess.open(dir_path)
	assert(dir != null, "升级卡目录不存在: %s" % dir_path)
	for file_name in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var upgrade := load(dir_path.path_join(file_name)) as UpgradeData
		assert(upgrade != null, "升级卡加载失败: %s" % file_name)
		_upgrades.append(upgrade)


func all() -> Array[UpgradeData]:
	return _upgrades


func draw(count: int, run: RunState, rng: RandomNumberGenerator) -> Array[UpgradeData]:
	var candidates: Array[UpgradeData] = []
	for upgrade in _upgrades:
		if upgrade.can_stack(run.upgrade_stacks(upgrade.id)):
			candidates.append(upgrade)

	var picked: Array[UpgradeData] = []
	while picked.size() < count and not candidates.is_empty():
		var chosen := _pick_weighted(candidates, rng)
		picked.append(chosen)
		candidates.erase(chosen)
	return picked


func _pick_weighted(candidates: Array[UpgradeData], rng: RandomNumberGenerator) -> UpgradeData:
	var total := 0.0
	for upgrade in candidates:
		total += _weight_of(upgrade)
	var roll := rng.randf() * total
	for upgrade in candidates:
		roll -= _weight_of(upgrade)
		if roll <= 0.0:
			return upgrade
	return candidates[candidates.size() - 1]


func _weight_of(upgrade: UpgradeData) -> float:
	match upgrade.rarity:
		UpgradeData.Rarity.COMMON:
			return GameConfig.RARITY_WEIGHTS["common"]
		UpgradeData.Rarity.RARE:
			return GameConfig.RARITY_WEIGHTS["rare"]
		UpgradeData.Rarity.EPIC:
			return GameConfig.RARITY_WEIGHTS["epic"]
	return 1.0
