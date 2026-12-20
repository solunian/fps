class_name UITheme
extends RefCounted

# Valorant-inspired crisp tactical palette
const BG_DARK: Color = Color(0.055, 0.075, 0.105, 0.90)
const BG_PANEL: Color = Color(0.078, 0.106, 0.145, 0.95)
const BG_CARD: Color = Color(0.114, 0.153, 0.204, 0.96)
const BG_INPUT: Color = Color(0.051, 0.070, 0.098, 0.96)
const BORDER: Color = Color(0.24, 0.30, 0.38, 0.85)
const BORDER_SUBTLE: Color = Color(0.18, 0.23, 0.30, 0.72)
const ACCENT: Color = Color(1.0, 0.275, 0.333) # Radiant coral-red (#FF4655)
const ACCENT_HOVER: Color = Color(1.0, 0.38, 0.42)
const ACCENT_BLUE: Color = Color(0.28, 0.68, 0.96)
const ACCENT_TEAL: Color = Color(0.18, 0.88, 0.72)
const ACCENT_GREEN: Color = Color(0.26, 0.86, 0.56)
const ACCENT_AMBER: Color = Color(1.0, 0.76, 0.24)
const TEXT_MAIN: Color = Color(0.925, 0.910, 0.882) # Warm tactical ivory (#ECE8E1)
const TEXT_MUTED: Color = Color(0.58, 0.64, 0.72)

static var _cached_theme: Theme = null
static var _cb_checked_tex: ImageTexture = null
static var _cb_unchecked_tex: ImageTexture = null
static var _fonts_initialized: bool = false
static var _base_oswald: Font = null
static var _base_barlow_reg: Font = null
static var _base_barlow_med: Font = null
static var _base_barlow_semi: Font = null
static var _base_barlow_bold: Font = null
static var _base_outfit: Font = null
static var _base_dm_sans: Font = null
static var _base_arimo: Font = null
static var _fallback_chain: Array[Font] = []
static var _font_cache: Dictionary = {} # key "role:spacing" -> Font

# Valorant-inspired 5-font typographic hierarchy (bundled SIL OFL equivalents):
#   Tungsten     -> Oswald (tall condensed display titles & giant HUD counters)
#   DIN Next     -> Barlow (industrial UI sans, tabular numerals, buttons/tabs/badges/stats)
#   FF Mark      -> Outfit (modern geometric sans, modal titles/inspector name/player names)
#   Proxima Nova -> DM Sans (clean humanist body text, descriptions/chat/hints/inputs)
#   Arial        -> Arimo (metric-compatible universal utility/diagnostics & fallback chain)
enum FontRole {
	DISPLAY,
	DISPLAY_SEMI,
	HEADING,
	HEADING_BOLD,
	UI,
	UI_SEMI,
	UI_BOLD,
	BODY,
	BODY_MEDIUM,
	UTILITY,
	UTILITY_BOLD,
}

static func _load_font_file(res_path: String) -> Font:
	if ResourceLoader.exists(res_path):
		var loaded: Resource = load(res_path)
		if loaded is Font:
			return loaded as Font
	if FileAccess.file_exists(res_path):
		var ff: FontFile = FontFile.new()
		var err: Error = ff.load_dynamic_font(res_path)
		if err == OK:
			return ff
		push_warning("UITheme: failed to load dynamic font at %s (err=%d)" % [res_path, err])
	else:
		push_warning("UITheme: font file missing at %s" % res_path)
	return null

static func _ensure_fonts() -> void:
	if _fonts_initialized:
		return
	_fonts_initialized = true
	_base_arimo = _load_font_file("res://assets/fonts/Arimo.ttf")
	_base_oswald = _load_font_file("res://assets/fonts/Oswald.ttf")
	_base_barlow_reg = _load_font_file("res://assets/fonts/Barlow-Regular.ttf")
	_base_barlow_med = _load_font_file("res://assets/fonts/Barlow-Medium.ttf")
	_base_barlow_semi = _load_font_file("res://assets/fonts/Barlow-SemiBold.ttf")
	_base_barlow_bold = _load_font_file("res://assets/fonts/Barlow-Bold.ttf")
	_base_outfit = _load_font_file("res://assets/fonts/Outfit.ttf")
	_base_dm_sans = _load_font_file("res://assets/fonts/DMSans.ttf")

	# Build shared fallback chain: Arimo (bundled Arial-compatible) -> OS Arial/sans-serif
	_fallback_chain.clear()
	if _base_arimo != null:
		var arimo_fb: FontVariation = FontVariation.new()
		arimo_fb.base_font = _base_arimo
		var ts_fb: TextServer = TextServerManager.get_primary_interface()
		if ts_fb != null:
			arimo_fb.variation_opentype = {ts_fb.name_to_tag("wght"): 400}
		_fallback_chain.append(arimo_fb)
	var sys_fb: SystemFont = SystemFont.new()
	sys_fb.font_names = PackedStringArray(["Arial", "Helvetica Neue", "Helvetica", "Segoe UI", "Apple Symbols", "DejaVu Sans", "sans-serif"])
	sys_fb.allow_system_fallback = true
	_fallback_chain.append(sys_fb)

	# Attach fallbacks to base fonts once (except Arimo itself so no cycle occurs)
	for bf: Font in [_base_oswald, _base_barlow_reg, _base_barlow_med, _base_barlow_semi, _base_barlow_bold, _base_outfit, _base_dm_sans]:
		if bf != null:
			bf.fallbacks = _fallback_chain
	if _base_arimo != null:
		var arimo_only_sys: Array[Font] = [sys_fb]
		_base_arimo.fallbacks = arimo_only_sys

static func _default_spacing_for_role(role: int) -> int:
	match role:
		FontRole.DISPLAY:
			return 1
		FontRole.DISPLAY_SEMI:
			return 0
		FontRole.HEADING_BOLD:
			return 0
		FontRole.UI_BOLD:
			return 1
		_:
			return 0

static func get_font(role: int = FontRole.BODY, letter_spacing: int = -999) -> Font:
	_ensure_fonts()
	var sp: int = _default_spacing_for_role(role) if letter_spacing == -999 else letter_spacing
	var key: String = "%d:%d" % [role, sp]
	if _font_cache.has(key):
		return _font_cache[key] as Font

	var base: Font = null
	var wght: int = -1
	var opsz: int = -1
	var use_tnum: bool = false

	match role:
		FontRole.DISPLAY:
			# Tungsten -> Oswald Bold (700)
			base = _base_oswald
			wght = 700
		FontRole.DISPLAY_SEMI:
			# Tungsten -> Oswald SemiBold (600)
			base = _base_oswald
			wght = 600
		FontRole.HEADING:
			# FF Mark -> Outfit SemiBold (600)
			base = _base_outfit
			wght = 600
			use_tnum = true
		FontRole.HEADING_BOLD:
			# FF Mark -> Outfit Bold (700)
			base = _base_outfit
			wght = 700
			use_tnum = true
		FontRole.UI:
			# DIN Next -> Barlow Medium (500)
			base = _base_barlow_med
			use_tnum = true
		FontRole.UI_SEMI:
			# DIN Next -> Barlow SemiBold (600)
			base = _base_barlow_semi
			use_tnum = true
		FontRole.UI_BOLD:
			# DIN Next -> Barlow Bold (700)
			base = _base_barlow_bold
			use_tnum = true
		FontRole.BODY:
			# Proxima Nova -> DM Sans Regular (400)
			base = _base_dm_sans
			wght = 400
			opsz = 14
		FontRole.BODY_MEDIUM:
			# Proxima Nova -> DM Sans Medium (500)
			base = _base_dm_sans
			wght = 500
			opsz = 14
		FontRole.UTILITY:
			# Arial -> Arimo Regular (400)
			base = _base_arimo
			wght = 400
		FontRole.UTILITY_BOLD:
			# Arial -> Arimo Bold (700)
			base = _base_arimo
			wght = 700
		_:
			base = _base_dm_sans
			wght = 400
			opsz = 14

	if base == null:
		return ThemeDB.fallback_font

	var fv: FontVariation = FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = sp

	var ts: TextServer = TextServerManager.get_primary_interface()
	if ts != null:
		var axes: Dictionary = {}
		if wght > 0:
			axes[ts.name_to_tag("wght")] = wght
		if opsz > 0:
			axes[ts.name_to_tag("opsz")] = opsz
		if not axes.is_empty():
			fv.variation_opentype = axes
		if use_tnum:
			fv.opentype_features = {ts.name_to_tag("tnum"): 1}

	_font_cache[key] = fv
	return fv

static func apply_font(ctrl: Control, role: int, size: int = -1, letter_spacing: int = -999) -> void:
	var f: Font = get_font(role, letter_spacing)
	if f != null:
		ctrl.add_theme_font_override("font", f)
	if size > 0:
		ctrl.add_theme_font_size_override("font_size", size)

static func _ensure_checkbox_icons() -> void:
	if _cb_checked_tex != null:
		return
	var sz: int = 16
	# Unchecked: crisp dark square with visible steel border
	var img_u: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img_u.fill(Color(0.06, 0.08, 0.12, 0.95))
	var bcol: Color = Color(0.45, 0.54, 0.66, 1.0)
	img_u.fill_rect(Rect2i(0, 0, sz, 2), bcol)
	img_u.fill_rect(Rect2i(0, sz - 2, sz, 2), bcol)
	img_u.fill_rect(Rect2i(0, 0, 2, sz), bcol)
	img_u.fill_rect(Rect2i(sz - 2, 0, 2, sz), bcol)
	_cb_unchecked_tex = ImageTexture.create_from_image(img_u)

	# Checked: bright coral-red box with crisp white inner checkmark/pip
	var img_c: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img_c.fill(ACCENT)
	var hi: Color = Color(1.0, 0.55, 0.58, 1.0)
	img_c.fill_rect(Rect2i(0, 0, sz, 1), hi)
	img_c.fill_rect(Rect2i(0, 0, 1, sz), hi)
	# Crisp white checkmark
	var w: Color = Color.WHITE
	for i: int in range(3):
		img_c.fill_rect(Rect2i(3 + i, 8 + i, 2, 2), w)
	for i: int in range(6):
		img_c.fill_rect(Rect2i(6 + i, 10 - i, 2, 2), w)
	_cb_checked_tex = ImageTexture.create_from_image(img_c)

static func panel_style(
	bg: Color = BG_PANEL,
	border_col: Color = BORDER,
	radius: int = 4,
	border_w: int = 1,
	pad_h: int = 12,
	pad_v: int = 10
) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func accent_panel_style(
	bg: Color = BG_PANEL,
	_border_col: Color = BORDER,
	top_accent: Color = ACCENT,
	radius: int = 5,
	accent_w: int = 2,
	pad_h: int = 14,
	pad_v: int = 12
) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.border_width_top = accent_w
	s.border_color = top_accent
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func build_app_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t: Theme = Theme.new()
	t.default_font = get_font(FontRole.BODY)
	t.default_font_size = 13
	t.set_font("font", "Button", get_font(FontRole.UI_SEMI, 1))
	t.set_font("font", "Label", get_font(FontRole.BODY))
	t.set_font("normal_font", "RichTextLabel", get_font(FontRole.BODY))
	t.set_font("bold_font", "RichTextLabel", get_font(FontRole.HEADING_BOLD))
	t.set_font("mono_font", "RichTextLabel", get_font(FontRole.UTILITY))
	t.set_font("font", "TooltipLabel", get_font(FontRole.BODY))

	var tab_panel: StyleBoxFlat = panel_style(Color(0.066, 0.090, 0.125, 0.90), BORDER_SUBTLE, 5, 1, 16, 14)
	tab_panel.corner_radius_top_left = 0
	t.set_stylebox("panel", "TabContainer", tab_panel)

	var tab_sel: StyleBoxFlat = panel_style(BG_CARD, ACCENT, 4, 0, 18, 9)
	tab_sel.border_width_bottom = 2
	tab_sel.border_color = ACCENT
	tab_sel.corner_radius_bottom_left = 0
	tab_sel.corner_radius_bottom_right = 0
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_selected", "TabBar", tab_sel)

	var tab_unsel: StyleBoxFlat = panel_style(Color(0.06, 0.08, 0.11, 0.65), BORDER_SUBTLE, 4, 0, 16, 9)
	tab_unsel.corner_radius_bottom_left = 0
	tab_unsel.corner_radius_bottom_right = 0
	t.set_stylebox("tab_unselected", "TabContainer", tab_unsel)
	t.set_stylebox("tab_unselected", "TabBar", tab_unsel)

	var tab_hov: StyleBoxFlat = panel_style(Color(0.11, 0.14, 0.19, 0.92), BORDER, 4, 0, 16, 9)
	tab_hov.border_width_bottom = 2
	tab_hov.border_color = ACCENT_BLUE
	tab_hov.corner_radius_bottom_left = 0
	tab_hov.corner_radius_bottom_right = 0
	t.set_stylebox("tab_hovered", "TabContainer", tab_hov)
	t.set_stylebox("tab_hovered", "TabBar", tab_hov)

	t.set_color("font_selected_color", "TabContainer", TEXT_MAIN)
	t.set_color("font_unselected_color", "TabContainer", TEXT_MUTED)
	t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
	t.set_font("font", "TabContainer", get_font(FontRole.UI_SEMI, 1))
	t.set_font("font", "TabBar", get_font(FontRole.UI_SEMI, 1))
	t.set_font_size("font_size", "TabContainer", 13)
	t.set_font_size("font_size", "TabBar", 13)

	var le_norm: StyleBoxFlat = panel_style(BG_INPUT, BORDER, 4, 1, 10, 7)
	var le_focus: StyleBoxFlat = panel_style(BG_INPUT, ACCENT_BLUE, 4, 1, 10, 7)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", TEXT_MAIN)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.42, 0.48, 0.56))
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_font("font", "LineEdit", get_font(FontRole.BODY_MEDIUM))
	t.set_font_size("font_size", "LineEdit", 13)

	var opt_norm: StyleBoxFlat = panel_style(Color(0.12, 0.16, 0.21, 0.95), BORDER, 4, 1, 12, 7)
	var opt_hov: StyleBoxFlat = panel_style(Color(0.17, 0.22, 0.29, 1.0), ACCENT_BLUE, 4, 1, 12, 7)
	t.set_stylebox("normal", "OptionButton", opt_norm)
	t.set_stylebox("hover", "OptionButton", opt_hov)
	t.set_stylebox("pressed", "OptionButton", opt_hov)
	t.set_stylebox("focus", "OptionButton", opt_hov)
	t.set_color("font_color", "OptionButton", TEXT_MAIN)
	t.set_color("font_hover_color", "OptionButton", Color.WHITE)
	t.set_font("font", "OptionButton", get_font(FontRole.UI))
	t.set_font_size("font_size", "OptionButton", 13)

	var pm_panel: StyleBoxFlat = panel_style(Color(0.08, 0.11, 0.15, 0.98), BORDER, 4, 1, 6, 6)
	var pm_hov: StyleBoxFlat = panel_style(Color(0.19, 0.26, 0.35, 1.0), ACCENT, 3, 0, 8, 5)
	t.set_stylebox("panel", "PopupMenu", pm_panel)
	t.set_stylebox("hover", "PopupMenu", pm_hov)
	t.set_color("font_color", "PopupMenu", TEXT_MAIN)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_font("font", "PopupMenu", get_font(FontRole.UI))
	t.set_font_size("font_size", "PopupMenu", 13)

	var cb_empty: StyleBoxEmpty = StyleBoxEmpty.new()
	cb_empty.content_margin_left = 4
	cb_empty.content_margin_right = 6
	cb_empty.content_margin_top = 4
	cb_empty.content_margin_bottom = 4
	t.set_stylebox("normal", "CheckBox", cb_empty)
	t.set_stylebox("hover", "CheckBox", cb_empty)
	t.set_stylebox("pressed", "CheckBox", cb_empty)
	t.set_stylebox("hover_pressed", "CheckBox", cb_empty)
	t.set_stylebox("focus", "CheckBox", cb_empty)
	t.set_color("font_color", "CheckBox", TEXT_MAIN)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", TEXT_MAIN)
	t.set_color("font_hover_pressed_color", "CheckBox", Color.WHITE)
	t.set_font("font", "CheckBox", get_font(FontRole.BODY_MEDIUM))
	t.set_font_size("font_size", "CheckBox", 13)
	_ensure_checkbox_icons()
	t.set_icon("checked", "CheckBox", _cb_checked_tex)
	t.set_icon("unchecked", "CheckBox", _cb_unchecked_tex)
	t.set_icon("checked_disabled", "CheckBox", _cb_checked_tex)
	t.set_icon("unchecked_disabled", "CheckBox", _cb_unchecked_tex)
	t.set_constant("h_separation", "CheckBox", 8)

	var sl_track: StyleBoxFlat = StyleBoxFlat.new()
	sl_track.bg_color = Color(0.15, 0.20, 0.27, 0.95)
	sl_track.set_corner_radius_all(3)
	sl_track.content_margin_top = 3
	sl_track.content_margin_bottom = 3
	var sl_fill: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill.bg_color = ACCENT
	sl_fill.set_corner_radius_all(3)
	sl_fill.content_margin_top = 3
	sl_fill.content_margin_bottom = 3
	var sl_fill_hi: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill_hi.bg_color = ACCENT_HOVER
	sl_fill_hi.set_corner_radius_all(3)
	sl_fill_hi.content_margin_top = 3
	sl_fill_hi.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", sl_track)
	t.set_stylebox("grabber_area", "HSlider", sl_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", sl_fill_hi)

	var pb_bg: StyleBoxFlat = StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.05, 0.07, 0.10, 0.85)
	pb_bg.set_corner_radius_all(2)
	var pb_fill: StyleBoxFlat = StyleBoxFlat.new()
	pb_fill.bg_color = ACCENT_TEAL
	pb_fill.set_corner_radius_all(2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	var sb_track: StyleBoxFlat = StyleBoxFlat.new()
	sb_track.bg_color = Color(0.06, 0.08, 0.11, 0.45)
	sb_track.set_corner_radius_all(4)
	sb_track.content_margin_left = 3
	sb_track.content_margin_right = 3
	var sb_grab: StyleBoxFlat = StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.28, 0.35, 0.44, 0.82)
	sb_grab.set_corner_radius_all(4)
	var sb_grab_h: StyleBoxFlat = StyleBoxFlat.new()
	sb_grab_h.bg_color = Color(0.40, 0.48, 0.59, 0.96)
	sb_grab_h.set_corner_radius_all(4)
	t.set_stylebox("scroll", "VScrollBar", sb_track)
	t.set_stylebox("grabber", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_h)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_h)

	_cached_theme = t
	return _cached_theme

static func make_button(
	text: String,
	accent: bool = false,
	min_h: int = 38,
	role: int = -1,
	letter_spacing: int = 1
) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var btn_role: int = role if role >= 0 else (FontRole.UI_BOLD if accent else FontRole.UI_SEMI)
	apply_font(b, btn_role, 13, letter_spacing)
	b.add_theme_color_override("font_color", Color.WHITE if accent else TEXT_MAIN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.52))
	var normal: StyleBoxFlat = panel_style(
		Color(0.90, 0.23, 0.29, 0.96) if accent else Color(0.13, 0.175, 0.23, 0.95),
		Color(1.0, 0.42, 0.46, 0.95) if accent else BORDER,
		4, 1, 12, 6
	)
	var hover: StyleBoxFlat = panel_style(
		Color(1.0, 0.31, 0.37, 1.0) if accent else Color(0.19, 0.25, 0.33, 1.0),
		Color(1.0, 0.62, 0.64, 1.0) if accent else ACCENT_BLUE,
		4, 1, 12, 6
	)
	var pressed: StyleBoxFlat = panel_style(
		Color(0.74, 0.17, 0.22, 1.0) if accent else Color(0.09, 0.12, 0.17, 1.0),
		ACCENT if accent else ACCENT_BLUE,
		4, 1, 12, 6
	)
	var disabled_s: StyleBoxFlat = panel_style(
		Color(0.09, 0.11, 0.14, 0.72),
		Color(0.18, 0.21, 0.26, 0.60),
		4, 1, 12, 6
	)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("disabled", disabled_s)
	return b

static func make_label(
	text: String,
	size: int = 14,
	color: Color = TEXT_MAIN,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	role: int = FontRole.BODY,
	letter_spacing: int = -999
) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = align
	apply_font(l, role, size, letter_spacing)
	l.add_theme_color_override("font_color", color)
	return l

static func make_section_header(text: String) -> Control:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	var l: Label = make_label(text.to_upper(), 11, ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, FontRole.UI_BOLD, 2)
	vb.add_child(l)
	var line: ColorRect = ColorRect.new()
	line.custom_minimum_size = Vector2(0, 1)
	line.color = Color(0.24, 0.30, 0.38, 0.65)
	vb.add_child(line)
	return vb

static func make_badge(text: String, color: Color = ACCENT) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(color.r, color.g, color.b, 0.18)
	s.border_color = Color(color.r, color.g, color.b, 0.65)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.add_child(make_label(text, 10, color, HORIZONTAL_ALIGNMENT_LEFT, FontRole.UI_BOLD, 1))
	return p

static func style_progress_bar(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(0.05, 0.07, 0.10, 0.85)) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(2)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
