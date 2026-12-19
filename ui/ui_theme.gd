class_name UITheme
extends RefCounted

const BG_DARK: Color = Color(0.06, 0.08, 0.11, 0.90)
const BG_PANEL: Color = Color(0.10, 0.13, 0.17, 0.94)
const BG_CARD: Color = Color(0.14, 0.18, 0.23, 0.95)
const BORDER: Color = Color(0.26, 0.31, 0.38, 0.85)
const ACCENT: Color = Color(0.95, 0.45, 0.26)
const ACCENT_BLUE: Color = Color(0.26, 0.66, 0.94)
const ACCENT_GREEN: Color = Color(0.26, 0.84, 0.56)
const TEXT_MAIN: Color = Color(0.94, 0.96, 0.98)
const TEXT_MUTED: Color = Color(0.64, 0.69, 0.76)

static func panel_style(bg: Color = BG_PANEL, border_col: Color = BORDER, radius: int = 4, border_w: int = 1) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

static func make_button(text: String, accent: bool = false, min_h: int = 38) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_color_override("font_color", TEXT_MAIN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	var normal: StyleBoxFlat = panel_style(
		Color(0.84, 0.36, 0.20, 0.95) if accent else Color(0.16, 0.20, 0.26, 0.95),
		Color(0.98, 0.56, 0.38) if accent else BORDER,
		4, 1
	)
	var hover: StyleBoxFlat = panel_style(
		Color(0.94, 0.44, 0.26, 1.0) if accent else Color(0.23, 0.29, 0.37, 1.0),
		Color(1.0, 0.68, 0.48) if accent else ACCENT_BLUE,
		4, 1
	)
	var pressed: StyleBoxFlat = panel_style(
		Color(0.72, 0.28, 0.14, 1.0) if accent else Color(0.11, 0.14, 0.19, 1.0),
		ACCENT if accent else ACCENT_BLUE,
		4, 1
	)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	return b

static func make_label(text: String, size: int = 14, color: Color = TEXT_MAIN, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
