extends Node
## 屏幕反馈：对 World 节点做位移抖动（不碰相机，便于竖屏 UI 保持稳定），
## 以及全屏白闪。全部用 tween，幅度读 GameConfig，克制为主。

var _target: Node2D = null
var _base_position := Vector2.ZERO
var _shake_tween: Tween = null
var _flash_rect: ColorRect = null
var _hitstop_timer: Timer
var _time_scale_before_hitstop: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_flash_rect)
	_hitstop_timer = Timer.new()
	_hitstop_timer.one_shot = true
	_hitstop_timer.ignore_time_scale = true
	_hitstop_timer.timeout.connect(_restore_time_scale)
	add_child(_hitstop_timer)


## 由 Main 在 _ready 里绑定世界根节点（抖动只作用于它）。
func attach_target(node: Node2D) -> void:
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	if _target != null and is_instance_valid(_target):
		_target.position = _base_position
	_target = node
	_base_position = node.position


func shake(strength: float) -> void:
	if _target == null or not is_instance_valid(_target) or strength <= 0.0:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	_target.position = _base_position
	_shake_tween = create_tween()
	_shake_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var steps := 4
	var step_time := GameConfig.SHAKE_DURATION / (steps + 1)
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		var offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength * falloff
		_shake_tween.tween_property(_target, "position", _base_position + offset, step_time)
	_shake_tween.tween_property(_target, "position", _base_position, step_time)


func flash() -> void:
	flash_color(Color(1, 1, 1))


## 指定颜色的闪光：元素克制命中时用元素色，让玩家看到「打对了属性」。
func flash_color(color: Color) -> void:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flash_rect.color = Color(color.r, color.g, color.b, GameConfig.FLASH_ALPHA)
	t.tween_property(_flash_rect, "color:a", 0.0, GameConfig.FLASH_DURATION)


## 顿帧：把全局时间_scale 砸到接近 0 再弹回，给重击一个「停一拍」的重量感。
## Timer 不受暂停或倍率影响；连续顿帧会延长同一计时段，结束时恢复原倍率。
func hitstop(duration: float = 0.08, scale: float = 0.05) -> void:
	if duration <= 0.0 or scale <= 0.0 or scale >= 1.0:
		return
	if _hitstop_timer.is_stopped():
		_time_scale_before_hitstop = Engine.time_scale
	else:
		duration = maxf(duration, _hitstop_timer.time_left)
	_hitstop_timer.start(duration)
	Engine.time_scale = minf(Engine.time_scale, scale)


func _restore_time_scale() -> void:
	Engine.time_scale = _time_scale_before_hitstop
