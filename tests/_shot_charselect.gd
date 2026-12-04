extends Node
func _ready() -> void:
	var win := get_window()
	win.size = Vector2i(720, 1280)
	win.mode = Window.MODE_WINDOWED
	var select := CharacterSelect.new()
	add_child(select)
	await get_tree().process_frame
	select.open()
	for i in 8:
		await get_tree().process_frame
	var buttons: Array = []
	for node in select._cards_box.get_children():
		if node is Button:
			buttons.append(node)
	if buttons.size() >= 2:
		buttons[1].pressed.emit()
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("F:/Godot/shot_character_select.png")
	print("SAVED shot_character_select.png")
	get_tree().paused = false
	get_tree().quit()
