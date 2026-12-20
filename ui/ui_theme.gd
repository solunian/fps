class_name UITheme
extends RefCounted

# Valorant-inspired crisp tactical palette
const BG_DARK: Color = Color(0.048, 0.066, 0.096, 0.90)
const BG_PANEL: Color = Color(0.068, 0.094, 0.132, 0.95)
const BG_CARD: Color = Color(0.102, 0.138, 0.188, 0.96)
const BG_INPUT: Color = Color(0.045, 0.062, 0.088, 0.96)
const BG_GLASS: Color = Color(0.052, 0.072, 0.104, 0.78)
const BORDER: Color = Color(0.24, 0.31, 0.40, 0.86)
const BORDER_SUBTLE: Color = Color(0.18, 0.24, 0.32, 0.68)
const BORDER_STRONG: Color = Color(0.36, 0.45, 0.56, 0.92)
const ACCENT: Color = Color(1.0, 0.275, 0.333) # Radiant coral-red (#FF4655)
const ACCENT_HOVER: Color = Color(1.0, 0.39, 0.435)
const ACCENT_BLUE: Color = Color(0.28, 0.69, 0.96)
const ACCENT_TEAL: Color = Color(0.18, 0.88, 0.72)
const ACCENT_GREEN: Color = Color(0.26, 0.86, 0.56)
const ACCENT_AMBER: Color = Color(1.0, 0.76, 0.24)
const ACCENT_GOLD: Color = Color(0.98, 0.81, 0.36)
const TEXT_MAIN: Color = Color(0.935, 0.918, 0.888) # Warm tactical ivory (#EEEAE2)
const TEXT_MUTED: Color = Color(0.58, 0.645, 0.73)
const TEXT_DIM: Color = Color(0.45, 0.51, 0.60)

static var _cached_theme: Theme = null
static var _cb_checked_tex: ImageTexture = null
static var _cb_unchecked_tex: ImageTexture = null
static var _cb_checked_dis_tex: ImageTexture = null
static var _cb_unchecked_dis_tex: ImageTexture = null
static var _sl_grabber_tex: ImageTexture = null
static var _sl_grabber_hi_tex: ImageTexture = null
static var _sl_grabber_dis_tex: ImageTexture = null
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

static func _make_circle_tex(sz: int, fill_col: Color, ring_col: Color, ring_w: float = 1.6) -> ImageTexture:
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: Vector2 = Vector2(float(sz) * 0.5, float(sz) * 0.5)
	var outer_r: float = float(sz) * 0.5 - 0.8
	var inner_r: float = outer_r - ring_w
	for y: int in range(sz):
		for x: int in range(sz):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(c)
			var outer_a: float = clampf(outer_r + 0.6 - d, 0.0, 1.0)
			if outer_a <= 0.0:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var ring_t: float = clampf(d - inner_r + 0.5, 0.0, 1.0)
			var col: Color = fill_col.lerp(ring_col, ring_t)
			col.a *= outer_a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

static func _ensure_checkbox_icons() -> void:
	if _cb_checked_tex != null:
		return
	var sz: int = 16
	# Unchecked: crisp anti-aliased dark rounded square with steel border
	var img_u: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var img_ud: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var px: float = float(x) + 0.5
			var py: float = float(y) + 0.5
			var dx: float = maxf(0.0, absf(px - 8.0) - 4.8)
			var dy: float = maxf(0.0, absf(py - 8.0) - 4.8)
			var sd: float = Vector2(dx, dy).length() - 2.4
			var fill_a: float = clampf(0.6 - sd, 0.0, 1.0)
			var border_t: float = clampf(1.3 + sd, 0.0, 1.0)
			var cu: Color = Color(0.048, 0.068, 0.098, 0.96).lerp(Color(0.42, 0.52, 0.64, 1.0), border_t)
			cu.a *= fill_a
			img_u.set_pixel(x, y, cu)
			var cud: Color = Color(0.055, 0.072, 0.096, 0.60).lerp(Color(0.28, 0.34, 0.42, 0.65), border_t)
			cud.a *= fill_a
			img_ud.set_pixel(x, y, cud)
	_cb_unchecked_tex = ImageTexture.create_from_image(img_u)
	_cb_unchecked_dis_tex = ImageTexture.create_from_image(img_ud)

	# Checked: coral-red rounded square with smooth diagonal checkmark
	var img_c: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var img_cd: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var p0: Vector2 = Vector2(3.8, 8.2)
	var p1: Vector2 = Vector2(6.6, 11.2)
	var p2: Vector2 = Vector2(12.2, 5.0)
	for y: int in range(sz):
		for x: int in range(sz):
			var pt: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var dx: float = maxf(0.0, absf(pt.x - 8.0) - 4.8)
			var dy: float = maxf(0.0, absf(pt.y - 8.0) - 4.8)
			var sd: float = Vector2(dx, dy).length() - 2.4
			var fill_a: float = clampf(0.6 - sd, 0.0, 1.0)
			var border_t: float = clampf(1.2 + sd, 0.0, 1.0)
			var d1: float = pt.distance_to(Geometry2D.get_closest_point_to_segment(pt, p0, p1))
			var d2: float = pt.distance_to(Geometry2D.get_closest_point_to_segment(pt, p1, p2))
			var ck: float = clampf(1.45 - minf(d1, d2), 0.0, 1.0)
			var cc: Color = ACCENT.lerp(Color(1.0, 0.58, 0.62, 1.0), border_t * 0.85).lerp(Color.WHITE, ck)
			cc.a *= fill_a
			img_c.set_pixel(x, y, cc)
			var ccd: Color = Color(0.45, 0.22, 0.26, 0.72).lerp(Color(0.62, 0.34, 0.38, 0.72), border_t * 0.6).lerp(Color(0.84, 0.84, 0.86, 0.80), ck)
			ccd.a *= fill_a
			img_cd.set_pixel(x, y, ccd)
	_cb_checked_tex = ImageTexture.create_from_image(img_c)
	_cb_checked_dis_tex = ImageTexture.create_from_image(img_cd)

	# Slider grabbers: crisp ivory disc with coral / bright ring
	_sl_grabber_tex = _make_circle_tex(14, TEXT_MAIN, ACCENT, 2.2)
	_sl_grabber_hi_tex = _make_circle_tex(16, Color.WHITE, ACCENT_HOVER, 2.6)
	_sl_grabber_dis_tex = _make_circle_tex(14, Color(0.42, 0.48, 0.56, 0.80), Color(0.24, 0.29, 0.36, 0.75), 1.8)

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
	s.anti_aliasing = true
	s.anti_aliasing_size = 0.75
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func glass_panel_style(
	bg: Color = BG_GLASS,
	border_col: Color = BORDER_SUBTLE,
	radius: int = 5,
	border_w: int = 1,
	pad_h: int = 12,
	pad_v: int = 10,
	shadow_alpha: float = 0.34,
	shadow_size: int = 8
) -> StyleBoxFlat:
	var s: StyleBoxFlat = panel_style(bg, border_col, radius, border_w, pad_h, pad_v)
	if shadow_alpha > 0.0 and shadow_size > 0:
		s.shadow_color = Color(0.0, 0.0, 0.0, shadow_alpha)
		s.shadow_size = shadow_size
		s.shadow_offset = Vector2(0, 3)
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
	s.border_color = Color(top_accent.r, top_accent.g, top_accent.b, 0.88)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.anti_aliasing_size = 0.75
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func keycap_style(
	active: bool = false,
	highlight_col: Color = ACCENT_TEAL,
	enabled: bool = true
) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	if not enabled:
		s.bg_color = Color(0.05, 0.068, 0.092, 0.56)
		s.border_color = Color(0.30, 0.36, 0.44, 0.34)
	elif active:
		s.bg_color = Color(highlight_col.r * 0.24, highlight_col.g * 0.24, highlight_col.b * 0.24, 0.90)
		s.border_color = Color(highlight_col.r, highlight_col.g, highlight_col.b, 0.92)
	else:
		s.bg_color = Color(0.065, 0.088, 0.124, 0.82)
		s.border_color = Color(0.54, 0.62, 0.72, 0.52)
	s.set_border_width_all(1)
	s.border_width_bottom = 2
	s.set_corner_radius_all(3)
	s.anti_aliasing = true
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 1
	s.content_margin_bottom = 2
	return s

static func make_keycap(
	key_text: String,
	active: bool = false,
	highlight_col: Color = ACCENT_TEAL,
	enabled: bool = true,
	font_size: int = 10
) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", keycap_style(active, highlight_col, enabled))
	var col: Color = Color.WHITE if active else (TEXT_MAIN if enabled else TEXT_DIM)
	var l: Label = make_label(key_text, font_size, col, HORIZONTAL_ALIGNMENT_CENTER, FontRole.UI_BOLD, 1)
	apply_text_shadow(l, 0.70, 0, 1)
	p.add_child(l)
	return p

static func make_divider(vertical: bool = false, alpha: float = 0.55, color: Color = BORDER) -> ColorRect:
	var line: ColorRect = ColorRect.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.color = Color(color.r, color.g, color.b, alpha)
	if vertical:
		line.custom_minimum_size = Vector2(1, 0)
	else:
		line.custom_minimum_size = Vector2(0, 1)
	return line

static func apply_text_shadow(ctrl: Control, alpha: float = 0.82, offset_x: int = 0, offset_y: int = 1) -> void:
	ctrl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, alpha))
	ctrl.add_theme_constant_override("shadow_offset_x", offset_x)
	ctrl.add_theme_constant_override("shadow_offset_y", offset_y)

static func make_linear_gradient_texture(
	width: int,
	height: int,
	col_start: Color,
	col_end: Color,
	horizontal: bool = true
) -> ImageTexture:
	var w: int = maxi(2, width)
	var h: int = maxi(2, height)
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y: int in range(h):
		var ty: float = float(y) / float(h - 1)
		for x: int in range(w):
			var tx: float = float(x) / float(w - 1)
			var t: float = tx if horizontal else ty
			var smooth_t: float = t * t * (3.0 - 2.0 * t)
			img.set_pixel(x, y, col_start.lerp(col_end, smooth_t))
	return ImageTexture.create_from_image(img)

static func make_radial_vignette_texture(
	sz: int,
	edge_color: Color,
	inner_radius: float = 0.44,
	outer_radius: float = 1.06,
	power: float = 1.75
) -> ImageTexture:
	var s: int = maxi(16, sz)
	var img: Image = Image.create(s, s, false, Image.FORMAT_RGBA8)
	var denom: float = maxf(0.001, outer_radius - inner_radius)
	for y: int in range(s):
		var ny: float = (float(y) + 0.5) / float(s) * 2.0 - 1.0
		for x: int in range(s):
			var nx: float = (float(x) + 0.5) / float(s) * 2.0 - 1.0
			var d: float = Vector2(nx, ny).length()
			var t: float = clampf((d - inner_radius) / denom, 0.0, 1.0)
			var a: float = pow(t, power) * edge_color.a
			img.set_pixel(x, y, Color(edge_color.r, edge_color.g, edge_color.b, a))
	return ImageTexture.create_from_image(img)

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
	t.set_font("font", "TooltipLabel", get_font(FontRole.BODY_MEDIUM))
	t.set_font_size("font_size", "TooltipLabel", 12)
	t.set_color("font_color", "TooltipLabel", TEXT_MAIN)
	t.set_stylebox("panel", "TooltipPanel", glass_panel_style(Color(0.055, 0.076, 0.110, 0.96), BORDER_STRONG, 4, 1, 10, 6, 0.42, 8))

	# Default fallback Button theme so plain buttons match UITheme
	var bt_norm: StyleBoxFlat = panel_style(Color(0.115, 0.155, 0.208, 0.95), BORDER, 4, 1, 12, 6)
	var bt_hov: StyleBoxFlat = panel_style(Color(0.168, 0.224, 0.298, 1.0), ACCENT_BLUE, 4, 1, 12, 6)
	var bt_prs: StyleBoxFlat = panel_style(Color(0.082, 0.112, 0.156, 1.0), ACCENT_BLUE, 4, 1, 12, 6)
	var bt_dis: StyleBoxFlat = panel_style(Color(0.075, 0.098, 0.130, 0.65), BORDER_SUBTLE, 4, 1, 12, 6)
	t.set_stylebox("normal", "Button", bt_norm)
	t.set_stylebox("hover", "Button", bt_hov)
	t.set_stylebox("pressed", "Button", bt_prs)
	t.set_stylebox("focus", "Button", bt_hov)
	t.set_stylebox("disabled", "Button", bt_dis)
	t.set_color("font_color", "Button", TEXT_MAIN)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)

	var tab_panel: StyleBoxFlat = glass_panel_style(Color(0.060, 0.084, 0.118, 0.92), BORDER_SUBTLE, 5, 1, 16, 14, 0.30, 8)
	tab_panel.corner_radius_top_left = 0
	t.set_stylebox("panel", "TabContainer", tab_panel)

	var tab_sel: StyleBoxFlat = panel_style(BG_CARD, ACCENT, 4, 0, 18, 9)
	tab_sel.border_width_bottom = 2
	tab_sel.border_color = ACCENT
	tab_sel.corner_radius_bottom_left = 0
	tab_sel.corner_radius_bottom_right = 0
	t.set_stylebox("tab_selected", "TabContainer", tab_sel)
	t.set_stylebox("tab_selected", "TabBar", tab_sel)

	var tab_unsel: StyleBoxFlat = panel_style(Color(0.055, 0.076, 0.106, 0.68), BORDER_SUBTLE, 4, 0, 16, 9)
	tab_unsel.border_width_bottom = 1
	tab_unsel.border_color = Color(0.22, 0.28, 0.36, 0.45)
	tab_unsel.corner_radius_bottom_left = 0
	tab_unsel.corner_radius_bottom_right = 0
	t.set_stylebox("tab_unselected", "TabContainer", tab_unsel)
	t.set_stylebox("tab_unselected", "TabBar", tab_unsel)

	var tab_hov: StyleBoxFlat = panel_style(Color(0.112, 0.150, 0.205, 0.94), BORDER, 4, 0, 16, 9)
	tab_hov.border_width_bottom = 2
	tab_hov.border_color = ACCENT_TEAL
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
	var le_focus: StyleBoxFlat = panel_style(Color(0.056, 0.078, 0.112, 0.98), ACCENT_TEAL, 4, 1, 10, 7)
	var le_ro: StyleBoxFlat = panel_style(Color(0.042, 0.058, 0.082, 0.72), BORDER_SUBTLE, 4, 1, 10, 7)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_stylebox("read_only", "LineEdit", le_ro)
	t.set_color("font_color", "LineEdit", TEXT_MAIN)
	t.set_color("font_placeholder_color", "LineEdit", TEXT_DIM)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT_TEAL.r, ACCENT_TEAL.g, ACCENT_TEAL.b, 0.30))
	t.set_font("font", "LineEdit", get_font(FontRole.BODY_MEDIUM))
	t.set_font_size("font_size", "LineEdit", 13)

	var opt_norm: StyleBoxFlat = panel_style(Color(0.105, 0.142, 0.192, 0.95), BORDER, 4, 1, 12, 7)
	var opt_hov: StyleBoxFlat = panel_style(Color(0.155, 0.205, 0.272, 1.0), ACCENT_TEAL, 4, 1, 12, 7)
	var opt_dis: StyleBoxFlat = panel_style(Color(0.072, 0.095, 0.128, 0.65), BORDER_SUBTLE, 4, 1, 12, 7)
	t.set_stylebox("normal", "OptionButton", opt_norm)
	t.set_stylebox("hover", "OptionButton", opt_hov)
	t.set_stylebox("pressed", "OptionButton", opt_hov)
	t.set_stylebox("focus", "OptionButton", opt_hov)
	t.set_stylebox("disabled", "OptionButton", opt_dis)
	t.set_color("font_color", "OptionButton", TEXT_MAIN)
	t.set_color("font_hover_color", "OptionButton", Color.WHITE)
	t.set_color("font_disabled_color", "OptionButton", TEXT_DIM)
	t.set_font("font", "OptionButton", get_font(FontRole.UI))
	t.set_font_size("font_size", "OptionButton", 13)

	var pm_panel: StyleBoxFlat = glass_panel_style(Color(0.068, 0.094, 0.132, 0.98), BORDER_STRONG, 4, 1, 6, 6, 0.48, 12)
	var pm_hov: StyleBoxFlat = panel_style(Color(0.165, 0.225, 0.305, 1.0), ACCENT, 3, 0, 8, 5)
	pm_hov.border_width_left = 2
	pm_hov.border_color = ACCENT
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
	t.set_color("font_disabled_color", "CheckBox", TEXT_DIM)
	t.set_font("font", "CheckBox", get_font(FontRole.BODY_MEDIUM))
	t.set_font_size("font_size", "CheckBox", 13)
	_ensure_checkbox_icons()
	t.set_icon("checked", "CheckBox", _cb_checked_tex)
	t.set_icon("unchecked", "CheckBox", _cb_unchecked_tex)
	t.set_icon("checked_disabled", "CheckBox", _cb_checked_dis_tex)
	t.set_icon("unchecked_disabled", "CheckBox", _cb_unchecked_dis_tex)
	t.set_constant("h_separation", "CheckBox", 8)

	var sl_track: StyleBoxFlat = StyleBoxFlat.new()
	sl_track.bg_color = Color(0.125, 0.168, 0.230, 0.96)
	sl_track.border_color = Color(0.24, 0.30, 0.39, 0.65)
	sl_track.set_border_width_all(1)
	sl_track.set_corner_radius_all(3)
	sl_track.anti_aliasing = true
	sl_track.content_margin_top = 3
	sl_track.content_margin_bottom = 3
	var sl_fill: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill.bg_color = ACCENT
	sl_fill.set_corner_radius_all(3)
	sl_fill.anti_aliasing = true
	sl_fill.content_margin_top = 3
	sl_fill.content_margin_bottom = 3
	var sl_fill_hi: StyleBoxFlat = StyleBoxFlat.new()
	sl_fill_hi.bg_color = ACCENT_HOVER
	sl_fill_hi.set_corner_radius_all(3)
	sl_fill_hi.anti_aliasing = true
	sl_fill_hi.content_margin_top = 3
	sl_fill_hi.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", sl_track)
	t.set_stylebox("grabber_area", "HSlider", sl_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", sl_fill_hi)
	t.set_icon("grabber", "HSlider", _sl_grabber_tex)
	t.set_icon("grabber_highlight", "HSlider", _sl_grabber_hi_tex)
	t.set_icon("grabber_disabled", "HSlider", _sl_grabber_dis_tex)

	var pb_bg: StyleBoxFlat = StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.045, 0.064, 0.092, 0.88)
	pb_bg.border_color = Color(0.22, 0.28, 0.36, 0.45)
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(3)
	pb_bg.anti_aliasing = true
	var pb_fill: StyleBoxFlat = StyleBoxFlat.new()
	pb_fill.bg_color = ACCENT_TEAL
	pb_fill.set_corner_radius_all(3)
	pb_fill.anti_aliasing = true
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	var sb_track: StyleBoxFlat = StyleBoxFlat.new()
	sb_track.bg_color = Color(0.05, 0.07, 0.10, 0.42)
	sb_track.set_corner_radius_all(4)
	sb_track.content_margin_left = 2
	sb_track.content_margin_right = 2
	var sb_grab: StyleBoxFlat = StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.30, 0.38, 0.48, 0.78)
	sb_grab.set_corner_radius_all(4)
	var sb_grab_h: StyleBoxFlat = StyleBoxFlat.new()
	sb_grab_h.bg_color = Color(0.46, 0.56, 0.68, 0.96)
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
	b.add_theme_color_override("font_disabled_color", TEXT_DIM)
	var normal: StyleBoxFlat = panel_style(
		Color(0.92, 0.235, 0.295, 0.97) if accent else Color(0.118, 0.160, 0.214, 0.95),
		Color(1.0, 0.48, 0.52, 0.95) if accent else BORDER,
		4, 1, 14, 6
	)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.24 if accent else 0.18)
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(0, 2)
	var hover: StyleBoxFlat = panel_style(
		Color(1.0, 0.33, 0.39, 1.0) if accent else Color(0.175, 0.234, 0.310, 1.0),
		Color(1.0, 0.68, 0.70, 1.0) if accent else ACCENT_TEAL,
		4, 1, 14, 6
	)
	hover.shadow_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.22) if accent else Color(0.0, 0.0, 0.0, 0.26)
	hover.shadow_size = 6
	hover.shadow_offset = Vector2(0, 2)
	var pressed: StyleBoxFlat = panel_style(
		Color(0.72, 0.16, 0.21, 1.0) if accent else Color(0.082, 0.112, 0.156, 1.0),
		ACCENT if accent else ACCENT_BLUE,
		4, 1, 14, 6
	)
	var focus_s: StyleBoxFlat = panel_style(
		Color(0.98, 0.30, 0.36, 1.0) if accent else Color(0.155, 0.210, 0.280, 1.0),
		Color(1.0, 0.74, 0.76, 1.0) if accent else ACCENT_BLUE,
		4, 1, 14, 6
	)
	var disabled_s: StyleBoxFlat = panel_style(
		Color(0.075, 0.096, 0.128, 0.66),
		Color(0.18, 0.22, 0.28, 0.48),
		4, 1, 14, 6
	)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", focus_s)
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
	vb.add_theme_constant_override("separation", 4)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	var pip: ColorRect = ColorRect.new()
	pip.custom_minimum_size = Vector2(3, 12)
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip.color = ACCENT_TEAL
	pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(pip)
	var l: Label = make_label(text.to_upper(), 11, ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, FontRole.UI_BOLD, 2)
	hb.add_child(l)
	vb.add_child(hb)
	vb.add_child(make_divider(false, 0.55, BORDER))
	return vb

static func make_badge(text: String, color: Color = ACCENT) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(color.r, color.g, color.b, 0.16)
	s.border_color = Color(color.r, color.g, color.b, 0.62)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.anti_aliasing = true
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.add_child(make_label(text, 10, color, HORIZONTAL_ALIGNMENT_LEFT, FontRole.UI_BOLD, 1))
	return p

static func style_progress_bar(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(0.045, 0.064, 0.092, 0.88)) -> void:
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = Color(0.22, 0.28, 0.36, 0.45)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	bg.anti_aliasing = true
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(3)
	fill.anti_aliasing = true
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
