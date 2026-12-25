class_name UiThemeHelper
extends RefCounted


static func make_panel_style(bg: Color = Color(0.07, 0.10, 0.18, 0.90), border: Color = Color(0.85, 0.71, 0.42, 0.95), border_w: int = 2, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


static func style_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_panel_style(Color(0.10, 0.14, 0.25, 0.92), Color(0.65, 0.56, 0.36, 0.9), 2, 3))
	btn.add_theme_stylebox_override("hover", make_panel_style(Color(0.18, 0.24, 0.40, 0.96), Color(0.98, 0.84, 0.48, 1.0), 2, 3))
	btn.add_theme_stylebox_override("focus", make_panel_style(Color(0.20, 0.27, 0.45, 0.98), Color(1.0, 0.88, 0.52, 1.0), 2, 3))
	btn.add_theme_stylebox_override("pressed", make_panel_style(Color(0.24, 0.31, 0.48, 1.0), Color(1.0, 0.92, 0.65, 1.0), 2, 3))
	btn.add_theme_stylebox_override("disabled", make_panel_style(Color(0.08, 0.09, 0.14, 0.75), Color(0.32, 0.32, 0.38, 0.6), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.75))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.75))
	btn.add_theme_color_override("font_disabled_color", Color(0.50, 0.50, 0.56))
	btn.add_theme_font_size_override("font_size", 18)


static func style_bar(bar: ProgressBar, fill_color: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.07, 0.12, 0.95)
	bg.border_color = Color(0.45, 0.40, 0.30, 0.85)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.show_percentage = false
