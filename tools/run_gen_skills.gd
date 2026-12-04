extends SceneTree
## 生成技能 .tres：godot_console --headless --path F:\Godot --script res://tools/run_gen_skills.gd


func _init() -> void:
	var gen: Object = load("res://tools/gen_skills.gd").new()
	var count: int = gen.call("write_all", ProjectSettings.globalize_path("res://"))
	print("generated %d skill cards" % count)
	quit()
