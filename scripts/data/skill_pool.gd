class_name SkillPool
extends RefCounted
## 技能池：从目录扫描 SkillData .tres，提供全部/按类别/按标签查询，
## 以及带稀有度加权的抽卡（已满级技能自动过滤）。

var _skills: Array[SkillData] = []

## 扫描目录下全部 .tres 并加载为 SkillData。
## 单个文件加载失败只跳过并告警，不让整个技能池崩掉。
func load_from_dir(dir: String) -> void:
	_skills.clear()
	var d := DirAccess.open(dir)
	assert(d != null, "技能目录不存在: %s" % dir)
	for file_name in d.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var skill := load(dir.path_join(file_name)) as SkillData
		if skill == null:
			push_warning("技能加载失败，已跳过: %s" % file_name)
			continue
		_skills.append(skill)

func all() -> Array[SkillData]:
	return _skills.duplicate()

func by_category(cat: int) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for s in _skills:
		if s.category == cat:
			result.append(s)
	return result

func by_tag(tag: String) -> Array[SkillData]:
	var result: Array[SkillData] = []
	for s in _skills:
		if s.tags.has(tag):
			result.append(s)
	return result

## 抽 count 张技能卡。已满级技能（Skills.level_of(skill.id) >= skill.max_level）
## 会被过滤掉。权重按稀有度，复用 GameConfig.RARITY_WEIGHTS。
func draw(count: int, run: RunState, rng: RandomNumberGenerator) -> Array[SkillData]:
	var candidates: Array[SkillData] = []
	for s in _skills:
		var lv := Skills.level_of(s.id)
		if lv >= s.max_level:
			continue
		candidates.append(s)

	var picked: Array[SkillData] = []
	while picked.size() < count and not candidates.is_empty():
		var chosen := _pick_weighted(candidates, rng)
		picked.append(chosen)
		candidates.erase(chosen)
	return picked

func _pick_weighted(candidates: Array[SkillData], rng: RandomNumberGenerator) -> SkillData:
	var total := 0.0
	for s in candidates:
		total += _weight_of(s)
	if total <= 0.0:
		return candidates[rng.randi_range(0, candidates.size() - 1)]
	var roll := rng.randf() * total
	for s in candidates:
		roll -= _weight_of(s)
		if roll <= 0.0:
			return s
	return candidates[candidates.size() - 1]

func _weight_of(skill: SkillData) -> float:
	match skill.rarity:
		SkillData.Rarity.COMMON:
			return float(GameConfig.RARITY_WEIGHTS["common"])
		SkillData.Rarity.RARE:
			return float(GameConfig.RARITY_WEIGHTS["rare"])
		SkillData.Rarity.EPIC:
			return float(GameConfig.RARITY_WEIGHTS["epic"])
	return 1.0
