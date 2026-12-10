class_name FloatText
extends Node2D
## 战斗内浮动文字：向上飘、淡出，生命周期结束后自毁。
## 由 HUD 挂到 World 下的独立图层，z_index 保证盖在敌人之上。

const LIFETIME := 0.7
const CRIT_LIFETIME := 0.85
const RISE_SPEED := 90.0
const NORMAL_FONT := 30
const CRIT_FONT := 46

var label: Label
var _lifetime := LIFETIME
var _age := 0.0


func setup(text: String, color: Color, world_position: Vector2, is_crit: bool = false) -> void:
	position = world_position
	_lifetime = CRIT_LIFETIME if is_crit else LIFETIME
	label = Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", CRIT_FONT if is_crit else NORMAL_FONT)
	if ArtAssets.hud_font() != null:
		label.add_theme_font_override("font", ArtAssets.hud_font())
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 6 if is_crit else 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(label)


func _ready() -> void:
	label.reset_size()
	label.position = Vector2(-label.size.x * 0.5, -label.size.y * 0.5)
	_clamp_to_screen()


## 把文字整体拉回可视区内。
## 敌人贴在屏幕左右边缘时，居中的浮动文字会有一半溢出屏外（实测右上角「破甲箭」
## 只露出一半）。这里按文字实际宽度做一次水平夹取，保证整段文字始终可见。
func _clamp_to_screen() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 0.0:
		return
	var half_w := label.size.x * 0.5
	var margin := 8.0
	# 屏幕太窄放不下整段文字时，退化为居中，不做无效夹取
	if label.size.x >= vp.x - margin * 2.0:
		return
	position.x = clampf(position.x, half_w + margin, vp.x - half_w - margin)


func _process(delta: float) -> void:
	_age += delta
	position.y -= RISE_SPEED * delta * (1.0 - 0.4 * clampf(_age / _lifetime, 0.0, 1.0))
	modulate.a = clampf(1.0 - _age / _lifetime, 0.0, 1.0)
	if _age >= _lifetime:
		queue_free()


static func spawn(parent: Node, text: String, color: Color, world_position: Vector2, is_crit: bool = false) -> FloatText:
	var fx := FloatText.new()
	fx.setup(text, color, world_position, is_crit)
	parent.add_child(fx)
	return fx
