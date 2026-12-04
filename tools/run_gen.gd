extends SceneTree
## 开发期工具入口：godot --headless --path . --script tools/gen_upgrades.gd

const Gen := preload("res://tools/gen_upgrades.gd")


func _init() -> void:
	var count := Gen.new().write_all(ProjectSettings.globalize_path("res://"))
	print("generated %d upgrade cards" % count)
	quit(0)
