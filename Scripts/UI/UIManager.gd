class_name UIManager
extends RefCounted
## Shared tropical-premium UI theme helpers + SafeArea notch/punch-hole margin adapter.

const COL_BG_GLASS: Color = Color(0.03, 0.12, 0.11, 0.80)
const COL_BG_CARD: Color = Color(0.05, 0.18, 0.16, 0.90)
const COL_GOLD: Color = Color(0.98, 0.78, 0.22)
const COL_TEAL: Color = Color(0.14, 0.86, 0.78)
const COL_CORAL: Color = Color(0.98, 0.36, 0.22)
const COL_TEXT: Color = Color(0.95, 0.99, 0.98)
const COL_MUTED: Color = Color(0.66, 0.82, 0.79)

static func make_panel_style(bg: Color = COL_BG_GLASS, border: Color = Color(0.18, 0.78, 0.70, 0.45), radius: int = 16, border_w: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb

static func make_button_style(bg: Color, radius: int = 12) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func style_button(btn: Button, bg: Color = Color(0.09, 0.48, 0.42), text_col: Color = COL_TEXT, font_size: int = 20) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(bg))
	btn.add_theme_stylebox_override("hover", make_button_style(bg.lightened(0.16)))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.18)))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.22, 0.26, 0.26, 0.65)))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui", -6.0, 1.0)
		HapticManager.pulse_ui_click()
	)

static func make_label(text: String, size: int = 20, color: Color = COL_TEXT) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl

static func apply_safe_area_margins(margin_node: MarginContainer, base_pad: int = 18) -> void:
	var vp: Viewport = margin_node.get_viewport()
	if vp == null:
		return
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var left: int = base_pad
	var top: int = base_pad
	var right: int = base_pad
	var bottom: int = base_pad
	if win_size.x > 0 and win_size.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var scale_x: float = vp.get_visible_rect().size.x / float(win_size.x)
		var scale_y: float = vp.get_visible_rect().size.y / float(win_size.y)
		left = maxi(base_pad, int(float(safe.position.x) * scale_x) + 8)
		top = maxi(base_pad, int(float(safe.position.y) * scale_y) + 6)
		right = maxi(base_pad, int(float(win_size.x - safe.end.x) * scale_x) + 8)
		bottom = maxi(base_pad, int(float(win_size.y - safe.end.y) * scale_y) + 6)
	margin_node.add_theme_constant_override("margin_left", left)
	margin_node.add_theme_constant_override("margin_top", top)
	margin_node.add_theme_constant_override("margin_right", right)
	margin_node.add_theme_constant_override("margin_bottom", bottom)
