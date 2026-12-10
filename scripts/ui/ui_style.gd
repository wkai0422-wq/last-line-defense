class_name UiStyle
extends RefCounted
## 统一 UI 样式工厂：提供暗夜魔导风格的面板、卡片、主/次按钮、徽章与图标控件。
## 集中在这里避免 7 个界面各自手写重复的 StyleBoxFlat。


static func panel_box(bg: Color = Color(0.055, 0.075, 0.125, 0.94),
		border: Color = Color(0.28, 0.44, 0.68, 0.72), radius: int = 16,
		border_w: int = 2, pad_h: int = 22, pad_v: int = 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func card_style(accent: Color, border_w: int = 2, tint: float = 1.0,
		radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(
		clampf(0.05 + accent.r * 0.13 * tint, 0.0, 1.0),
		clampf(0.065 + accent.g * 0.13 * tint, 0.0, 1.0),
		clampf(0.105 + accent.b * 0.16 * tint, 0.0, 1.0),
		0.96
	)
	sb.border_color = accent.lerp(Color.WHITE, clampf((tint - 1.0) * 0.42, 0.0, 0.38))
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func button_style(fill: Color, border: Color, radius: int = 12,
		border_w: int = 2, shadow: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	if shadow:
		sb.shadow_color = Color(border.r, border.g, border.b, 0.22)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func apply_primary_button(btn: Button, accent: Color = Color(0.94, 0.67, 0.26)) -> void:
	var border := accent.lightened(0.28)
	btn.add_theme_color_override("font_color", Color(0.09, 0.08, 0.06))
	btn.add_theme_color_override("font_hover_color", Color(0.05, 0.05, 0.04))
	btn.add_theme_color_override("font_pressed_color", Color(0.05, 0.05, 0.04))
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.47, 0.52))
	btn.add_theme_stylebox_override("normal", button_style(accent, border, 12, 2, true))
	btn.add_theme_stylebox_override("hover", button_style(accent.lightened(0.10), border.lightened(0.15), 12, 2, true))
	btn.add_theme_stylebox_override("pressed", button_style(accent.darkened(0.12), border, 12, 2, false))
	btn.add_theme_stylebox_override("disabled", button_style(Color(0.16, 0.18, 0.24, 0.8), Color(0.28, 0.32, 0.40), 12, 1, false))
	var focus := button_style(accent, Color(0.50, 0.86, 1.0), 12, 3, false)
	focus.draw_center = false
	btn.add_theme_stylebox_override("focus", focus)


static func apply_secondary_button(btn: Button, accent: Color = Color(0.36, 0.56, 0.82)) -> void:
	var fill := Color(0.075, 0.105, 0.175, 0.96)
	btn.add_theme_color_override("font_color", Color(0.86, 0.91, 0.98))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.90, 0.95, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.54))
	btn.add_theme_stylebox_override("normal", button_style(fill, accent, 12, 2, false))
	btn.add_theme_stylebox_override("hover", button_style(fill.lightened(0.08), accent.lightened(0.20), 12, 2, true))
	btn.add_theme_stylebox_override("pressed", button_style(fill.darkened(0.08), accent, 12, 2, false))
	btn.add_theme_stylebox_override("disabled", button_style(Color(0.06, 0.08, 0.12, 0.72), Color(0.20, 0.24, 0.32), 12, 1, false))
	var focus := button_style(fill, Color(0.50, 0.86, 1.0), 12, 3, false)
	focus.draw_center = false
	btn.add_theme_stylebox_override("focus", focus)


static func make_pill(text: String, accent: Color, font_size: int = 18) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r * 0.22, accent.g * 0.22, accent.b * 0.28, 0.95)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.80)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", sb)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", accent.lightened(0.22))
	pill.add_child(lbl)
	return pill


static func make_icon(tex: Texture2D, size_px: float = 24.0, fallback_color: Color = Color(1.0, 0.84, 0.35)) -> Control:
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(size_px, size_px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(size_px * 0.72, size_px * 0.72)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = fallback_color
	sb.set_corner_radius_all(int(size_px))
	dot.add_theme_stylebox_override("panel", sb)
	return dot


static func make_divider(color: Color = Color(0.32, 0.52, 0.82, 0.35), height: float = 2.0) -> ColorRect:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, height)
	line.color = color
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line
