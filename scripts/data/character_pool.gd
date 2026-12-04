class_name CharacterPool
extends RefCounted
## 角色池：从 resources/characters 扫描 CharacterData，按 id 查询。

var _characters: Array[CharacterData] = []


func load_from_dir(dir_path: String) -> void:
	_characters.clear()
	var dir := DirAccess.open(dir_path)
	assert(dir != null, "角色目录不存在: %s" % dir_path)
	for file_name in dir.get_files():
		if not file_name.ends_with(".tres"):
			continue
		var character := load(dir_path.path_join(file_name)) as CharacterData
		assert(character != null, "角色加载失败: %s" % file_name)
		_characters.append(character)


func all() -> Array[CharacterData]:
	return _characters


func get_by_id(id: StringName) -> CharacterData:
	for character in _characters:
		if character.id == id:
			return character
	return null
