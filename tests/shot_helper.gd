extends Node
## 视觉验证助手：加载真实主场景，跑到没有面板挡屏时截图。
## 用法（必须窗口模式，headless 下 get_texture() 返回 null）：
##   godot --path F:\Godot res://tests/shot_helper.tscn
## 输出：user://shot_art.png

const MAIN_SCENE := preload("res://scenes/game/main.tscn")
## 至少要跑这么多帧才开始考虑截图（约 20 秒 @60fps），让敌人铺开、玩家开火
const MIN_FRAMES := 1200
## 最多等这么多帧，超时也强制截图，避免死等
const MAX_FRAMES := 5400


func _ready() -> void:
	var main := MAIN_SCENE.instantiate()
	add_child(main)
	var frames := 0
	while frames < MAX_FRAMES:
		await get_tree().process_frame
		frames += 1
		if frames >= MIN_FRAMES and not _panel_open(main):
			break
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "user://shot_art.png"
	img.save_png(path)
	print("saved after %d frames: %s" % [frames, ProjectSettings.globalize_path(path)])
	get_tree().quit()


## 升级/商店/结算面板打开时整屏被盖住，此时截图没有意义。
## 按节点名判断，比递归扫描 Control 可靠（递归会误判 HUD 等常驻面板）。
func _panel_open(main: Node) -> bool:
	for panel_name in ["UpgradePanel", "ShopPanel", "GameOver"]:
		var panel := main.get_node_or_null(panel_name) as CanvasLayer
		if panel == null or not panel.visible:
			continue
		for sub in panel.get_children():
			if sub is Control and (sub as Control).visible:
				return true
	return false
