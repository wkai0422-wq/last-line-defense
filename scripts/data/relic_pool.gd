class_name RelicPool
extends RefCounted
## 局内道具池：开局从 resources/relics 加载全部道具，按稀有度权重随机抽取。
## 不抽重复的收集品（同一件道具收集两次没意义），消耗品可以重复出现。

var _all: Array[RelicData] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func load_all(dir_path: String = "res://resources/relics") -> int:
	_all.clear()
	var probe := DirAccess.open(dir_path)
	if probe == null:
		return 0
	for file in probe.get_files():
		if not file.ends_with(".tres"):
			continue
		var res := load(dir_path.path_join(file))
		var relic := res as RelicData
		if relic != null:
			_all.append(relic)
	return _all.size()


func all() -> Array[RelicData]:
	return _all


func is_empty() -> bool:
	return _all.is_empty()


## 抽一个道具。already_owned 是已收集的收集品 id，用来避免重复给同一件。
## 抽不到可用项（收集品全拿完）时退回消耗品。
func draw(already_owned: Array = []) -> RelicData:
	if _all.is_empty():
		return null
	var candidates: Array[RelicData] = []
	for relic in _all:
		if relic.is_consumable():
			candidates.append(relic)
		elif not already_owned.has(relic.id):
			candidates.append(relic)
	if candidates.is_empty():
		return null
	return _pick_weighted(candidates)


## 按稀有度加权：普通权重 62、稀有 28、史诗 10（与装备池一致）。
func _pick_weighted(pool: Array[RelicData]) -> RelicData:
	var total := 0.0
	for relic in pool:
		total += _weight_of(relic)
	if total <= 0.0:
		return pool[_rng.randi() % pool.size()]
	var roll := _rng.randf() * total
	for relic in pool:
		roll -= _weight_of(relic)
		if roll <= 0.0:
			return relic
	return pool[pool.size() - 1]


func _weight_of(relic: RelicData) -> float:
	match relic.rarity:
		RelicData.Rarity.EPIC:
			return float(GameConfig.RARITY_WEIGHTS.get("epic", 10))
		RelicData.Rarity.RARE:
			return float(GameConfig.RARITY_WEIGHTS.get("rare", 28))
	return float(GameConfig.RARITY_WEIGHTS.get("common", 62))
