extends Node
func _ready() -> void:
	var win := get_window()
	win.size = Vector2i(720, 1280)
	win.mode = Window.MODE_WINDOWED
	var relics := get_node("/root/Relics")
	relics.collect(load("res://resources/relics/ember_heart.tres"))
	relics.collect(load("res://resources/relics/flame_sigil.tres"))
	relics.collect(load("res://resources/relics/frost_shard.tres"))
	relics.collect(load("res://resources/relics/arcane_lens.tres"))
	relics.collect(load("res://resources/relics/wind_boots.tres"))
	await get_tree().process_frame
	var panel := BondPanel.new()
	add_child(panel)
	await get_tree().process_frame
	panel.open()
	for i in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("F:/Godot/shot_bond_panel.png")
	print("SAVED shot_bond_panel.png")
	get_node("/root/Relics").reset()
	get_tree().quit()
