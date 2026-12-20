class_name CrosshairUI
extends Control

const HM_DUR_BODY: float = 0.145
const HM_DUR_HEAD: float = 0.185

var movement_error_deg: float = 0.0
var firing_error_deg: float = 0.0
var dynamic_spread_deg: float = 0.0
var is_scoped: bool = false
var zoom_level: int = 0
var is_preview: bool = false
var _hitmarker_timer: float = 0.0
var _hitmarker_dur: float = HM_DUR_BODY
var _hitmarker_head: bool = false

static var _scope_vignette_tex: ImageTexture = null

func _ready() -> void:
	if not is_preview:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func trigger_hitmarker(is_headshot: bool) -> void:
	_hitmarker_head = is_headshot
	_hitmarker_dur = HM_DUR_HEAD if is_headshot else HM_DUR_BODY
	_hitmarker_timer = _hitmarker_dur
	queue_redraw()

func refresh_preview() -> void:
	queue_redraw()

func set_state(spread_deg: float, scoped: bool) -> void:
	if absf(dynamic_spread_deg - spread_deg) < 0.01 and is_scoped == scoped:
		return
	dynamic_spread_deg = spread_deg
	is_scoped = scoped
	queue_redraw()

func set_error_state(move_err: float, fire_err: float, total_err: float, scoped: bool, z_level: int) -> void:
	if (absf(movement_error_deg - move_err) < 0.015
		and absf(firing_error_deg - fire_err) < 0.015
		and absf(dynamic_spread_deg - total_err) < 0.015
		and is_scoped == scoped
		and zoom_level == z_level):
		return
	movement_error_deg = move_err
	firing_error_deg = fire_err
	dynamic_spread_deg = total_err
	is_scoped = scoped
	zoom_level = z_level
	queue_redraw()

func _process(delta: float) -> void:
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
		queue_redraw()

static func _ensure_scope_texture() -> void:
	if _scope_vignette_tex != null:
		return
	var sz: int = 256
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		var ny: float = (float(y) - half) / half
		for x: int in range(sz):
			var nx: float = (float(x) - half) / half
			var d: float = sqrt(nx * nx + ny * ny)
			var a: float = 0.0
			if d >= 0.992:
				a = 1.0
			elif d > 0.72:
				# Smooth subtle optical edge darkening ramping into crisp matte aperture bezel
				var vt: float = clampf((d - 0.72) / 0.272, 0.0, 1.0)
				var lens_falloff: float = vt * vt * 0.34
				var rim_t: float = clampf((d - 0.955) / 0.037, 0.0, 1.0)
				var rim_smooth: float = rim_t * rim_t * (3.0 - 2.0 * rim_t)
				a = lerpf(lens_falloff, 1.0, rim_smooth)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, clampf(a, 0.0, 1.0)))
	_scope_vignette_tex = ImageTexture.create_from_image(img)

func _snap_axis(val: float, thickness_px: float) -> float:
	if int(roundf(thickness_px)) % 2 == 1:
		return floorf(val) + 0.5
	return floorf(val + 0.5)

func _draw() -> void:
	var center: Vector2 = size * 0.5
	if is_scoped and not is_preview:
		_draw_sniper_scope(center)
	else:
		_draw_standard_crosshair(center)

	if _hitmarker_timer > 0.0 and not is_preview:
		_draw_hitmarker(center)

func _draw_sniper_scope(center: Vector2) -> void:
	_ensure_scope_texture()
	var radius: float = minf(size.x, size.y) * (0.43 if zoom_level == 1 else 0.39)
	var mask_col: Color = Color(0.0, 0.0, 0.0, 1.0)
	var lx: float = center.x - radius
	var rx: float = center.x + radius
	var ty: float = center.y - radius
	var by: float = center.y + radius

	# Matte-black outer aperture frame covering full aspect ratio seamlessly
	draw_rect(Rect2(0.0, 0.0, lx + 1.0, size.y), mask_col)
	draw_rect(Rect2(rx - 1.0, 0.0, size.x - rx + 1.0, size.y), mask_col)
	draw_rect(Rect2(lx, 0.0, radius * 2.0, ty + 1.0), mask_col)
	draw_rect(Rect2(lx, by - 1.0, radius * 2.0, size.y - by + 1.0), mask_col)

	# Smooth radial vignette optical lens mask (eliminates harsh boxy edges)
	if _scope_vignette_tex != null:
		draw_texture_rect(_scope_vignette_tex, Rect2(lx, ty, radius * 2.0, radius * 2.0), false)

	# Crisp machined scope bezel & subtle inner chamfer highlight
	draw_arc(center, radius * 0.985, 0.0, TAU, 96, Color(0.09, 0.11, 0.14, 0.95), 2.4, true)
	draw_arc(center, radius * 0.968, 0.0, TAU, 96, Color(0.72, 0.80, 0.88, 0.08), 1.0, true)

	# Crisp pixel-aligned hairline stadia cross + heavier outer mil-posts
	var cx: float = floorf(center.x) + 0.5
	var cy: float = floorf(center.y) + 0.5
	var stadia_col: Color = Color(0.05, 0.06, 0.07, 0.90)
	draw_line(Vector2(lx, cy), Vector2(rx, cy), stadia_col, 1.0, false)
	draw_line(Vector2(cx, ty), Vector2(cx, by), stadia_col, 1.0, false)

	var post_inner: float = radius * 0.62
	var post_col: Color = Color(0.04, 0.05, 0.06, 0.96)
	draw_line(Vector2(lx, cy), Vector2(cx - post_inner, cy), post_col, 2.8, false)
	draw_line(Vector2(cx + post_inner, cy), Vector2(rx, cy), post_col, 2.8, false)
	draw_line(Vector2(cx, ty), Vector2(cx, cy - post_inner), post_col, 2.8, false)
	draw_line(Vector2(cx, cy + post_inner), Vector2(cx, by), post_col, 2.8, false)

	# Subtle symmetric stadia range ticks along lower vertical and horizontal inner axes
	var tick_col: Color = Color(0.06, 0.07, 0.08, 0.86)
	for idx: int in range(1, 5):
		var off: float = float(idx) * radius * 0.11
		var half_w: float = 5.0 if (idx % 2 == 0) else 3.0
		draw_line(Vector2(cx - half_w, cy + off), Vector2(cx + half_w, cy + off), tick_col, 1.1, false)
		draw_line(Vector2(cx - off, cy - half_w), Vector2(cx - off, cy + half_w), tick_col, 1.1, false)
		draw_line(Vector2(cx + off, cy - half_w), Vector2(cx + off, cy + half_w), tick_col, 1.1, false)

	# Smoothly fading precision center dot (crisp red lock when still, soft amber halo while moving)
	var move_t: float = clampf(movement_error_deg / 0.55, 0.0, 1.0)
	var dot_col: Color = Color(1.0, 0.25, 0.24, 0.96).lerp(Color(1.0, 0.66, 0.22, 0.42), move_t)
	var halo_r: float = lerpf(4.4, 7.2, move_t)
	var halo_a: float = lerpf(0.26, 0.12, move_t)
	draw_circle(center, halo_r, Color(dot_col.r, dot_col.g, dot_col.b, halo_a))
	draw_circle(center, lerpf(2.2, 3.0, move_t), dot_col)
	if move_t < 0.25:
		draw_circle(center, 1.0, Color(1.0, 0.92, 0.90, 0.92 * (1.0 - move_t * 4.0)))

	# Sharp magnification badge
	var mag_lbl: String = "5.0x" if zoom_level >= 2 else "2.5x"
	var font_m: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 1)
	if font_m == null:
		font_m = ThemeDB.fallback_font
	if font_m != null:
		var badge_pos: Vector2 = Vector2(cx + 16.0, cy - 14.0)
		draw_string_outline(font_m, badge_pos, mag_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 2, Color(0.0, 0.0, 0.0, 0.72))
		draw_string(font_m, badge_pos, mag_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.96, 0.97, 0.76))

func _draw_standard_crosshair(center: Vector2) -> void:
	var base_col: Color = SettingsManager.crosshair_color
	var col: Color = Color(base_col.r, base_col.g, base_col.b, clampf(SettingsManager.crosshair_inner_opacity, 0.1, 1.0))
	var sz: float = roundf(maxf(0.0, SettingsManager.crosshair_size))
	var thick: float = maxf(1.0, roundf(SettingsManager.crosshair_thickness))
	var gap: float = SettingsManager.crosshair_gap

	# Valorant-style separated Movement Error and Firing Error expansion
	if SettingsManager.crosshair_movement_error:
		gap += clampf(movement_error_deg * 4.8 * SettingsManager.crosshair_movement_error_mult, 0.0, 38.0)
	if SettingsManager.crosshair_firing_error:
		gap += clampf(firing_error_deg * 5.6 * SettingsManager.crosshair_firing_error_mult, 0.0, 28.0)
	gap = roundf(gap)

	var ox: float = _snap_axis(center.x, thick)
	var oy: float = _snap_axis(center.y, thick)
	var half_t: float = thick * 0.5
	var x_lo: float = ox - half_t
	var x_hi: float = ox + half_t
	var y_lo: float = oy - half_t
	var y_hi: float = oy + half_t
	var rects: Array[Rect2] = [
		Rect2(x_lo - gap - sz, y_lo, sz, thick),
		Rect2(x_hi + gap, y_lo, sz, thick),
		Rect2(x_lo, y_lo - gap - sz, thick, sz),
		Rect2(x_lo, y_hi + gap, thick, sz),
	]
	var outline_col: Color = Color(0.0, 0.0, 0.0, clampf(SettingsManager.crosshair_outline_opacity, 0.0, 1.0))
	if sz > 0.1:
		if SettingsManager.crosshair_outline and outline_col.a > 0.01:
			for r: Rect2 in rects:
				draw_rect(r.grow(1.0), outline_col)
		for r: Rect2 in rects:
			draw_rect(r, col)

	if SettingsManager.crosshair_center_dot:
		var ds: float = maxf(1.0, roundf(SettingsManager.crosshair_center_dot_size))
		var dx: float = _snap_axis(center.x, ds)
		var dy: float = _snap_axis(center.y, ds)
		var dot_r: Rect2 = Rect2(dx - ds * 0.5, dy - ds * 0.5, ds, ds)
		if SettingsManager.crosshair_outline and outline_col.a > 0.01:
			draw_rect(dot_r.grow(1.0), outline_col)
		draw_rect(dot_r, col)

func _draw_hitmarker(center: Vector2) -> void:
	var t_rem: float = clampf(_hitmarker_timer / maxf(0.001, _hitmarker_dur), 0.0, 1.0)
	var elapsed_t: float = 1.0 - t_rem
	var pop_e: float = 1.0 - pow(1.0 - minf(1.0, elapsed_t * 3.0), 3.0)
	var fade: float = pow(t_rem, 1.15)

	var d1: float = lerpf(4.2, 6.2 if _hitmarker_head else 5.4, pop_e)
	var d2: float = lerpf(10.0, 15.0 if _hitmarker_head else 12.2, pop_e)
	var w_core: float = 2.2 if _hitmarker_head else 1.7
	var hm_col: Color = Color(1.0, 0.30, 0.28, fade * 0.98) if _hitmarker_head else Color(0.96, 0.97, 0.98, fade * 0.88)
	var sh_col: Color = Color(0.0, 0.0, 0.0, fade * 0.45)

	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p1: Vector2 = center + Vector2(sx * d1, sy * d1)
			var p2: Vector2 = center + Vector2(sx * d2, sy * d2)
			draw_line(p1, p2, sh_col, w_core + 1.6, true)
			draw_line(p1, p2, hm_col, w_core, true)
			if _hitmarker_head and t_rem > 0.55:
				var tip: Vector2 = p1.lerp(p2, 0.32)
				draw_line(p1, tip, Color(1.0, 0.94, 0.90, fade * 0.80), w_core * 0.65, true)
