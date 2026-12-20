class_name KillIndicatorUI
extends Control

# Clean, restrained stylized split-shaded skull kill indicator (1K -> 6K).
# Focused strictly on the crisp skull emblem, 6-segment rounded-cap circle,
# diamond streak pips, headshot precision chevron, and refined typography.

const MAX_TIER: int = 6
const TIER_DURATIONS: Array[float] = [0.0, 1.65, 1.75, 1.90, 2.05, 2.25, 2.55]
const TIER_RING_RADIUS: float = 36.5
const TIER_SKULL_RADIUS: float = 22.0

# Restrained, cohesive tactical palette (aligns with UITheme.ACCENT_TEAL)
const COL_SEAFOAM: Color = Color(0.38, 0.78, 0.76)     # calm muted slate-teal (1K)
const COL_TEAL: Color = Color(0.18, 0.84, 0.71)        # crisp tactical teal-mint (2K-4K)
const COL_TEAL_RICH: Color = Color(0.14, 0.90, 0.75)   # refined luminous mint-teal (5K-6K)
const COL_GOLD: Color = Color(0.95, 0.82, 0.50)        # subtle champagne-gold prestige accent (5K-6K)
const COL_EYE_GLOW: Color = Color(0.45, 0.88, 0.98)    # restrained icy-cyan iris glow
const COL_CORE: Color = Color(0.96, 0.99, 0.99)        # crisp luminous highlight
const COL_SKULL_L: Color = Color(0.955, 0.960, 0.962)  # bright cool ivory left half
const COL_SKULL_R: Color = Color(0.795, 0.815, 0.838)  # crisp silver-slate right half
const COL_SHADOW: Color = Color(0.025, 0.040, 0.060)   # clean slate contrast shadow

var _timer: float = 0.0
var _max_time: float = 1.65
var _streak: int = 0
var _is_headshot: bool = false
var _victim_name: String = ""

static var _glow_tex: ImageTexture = null

func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -132
	offset_right = 132
	offset_top = -258
	offset_bottom = -94
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_assets()

func trigger_kill(streak: int, is_headshot: bool, victim_name: String = "") -> void:
	_streak = clampi(streak, 1, MAX_TIER)
	_is_headshot = is_headshot
	_victim_name = victim_name
	_max_time = TIER_DURATIONS[_streak]
	_timer = _max_time
	_ensure_assets()
	queue_redraw()

# Helper for preview / automated visual capture tools.
func set_preview_state(streak: int, is_headshot: bool, elapsed_sec: float = 0.40) -> void:
	_streak = clampi(streak, 1, MAX_TIER)
	_is_headshot = is_headshot
	_max_time = TIER_DURATIONS[_streak]
	_timer = clampf(_max_time - elapsed_sec, 0.001, _max_time)
	_ensure_assets()
	queue_redraw()

func get_streak() -> int:
	return _streak

func _process(delta: float) -> void:
	if _timer > 0.0:
		_timer = maxf(0.0, _timer - delta)
		queue_redraw()

static func _ensure_assets() -> void:
	if _glow_tex == null:
		_glow_tex = _build_gaussian_glow_texture(64)

static func _build_gaussian_glow_texture(sz: int) -> ImageTexture:
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var nx: float = (float(x) - half) / half
			var ny: float = (float(y) - half) / half
			var d2: float = nx * nx + ny * ny
			var a: float = 0.0
			if d2 < 1.0:
				var edge: float = 1.0 - d2
				a = exp(-d2 * 3.8) * edge * edge
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))

func _tier_accent(tier: int, t_norm: float) -> Color:
	if tier <= 1:
		return COL_SEAFOAM
	if tier <= 4:
		return COL_SEAFOAM.lerp(COL_TEAL, clampf((t_norm - 0.10) / 0.55, 0.0, 1.0))
	return COL_TEAL.lerp(COL_TEAL_RICH, clampf((t_norm - 0.60) / 0.40, 0.0, 1.0))

func _draw_glow(pos: Vector2, radius: float, col: Color) -> void:
	if _glow_tex == null or radius <= 0.5 or col.a <= 0.004:
		return
	draw_texture_rect(_glow_tex, Rect2(pos - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)), false, col)

func _draw() -> void:
	if _timer <= 0.0 or _streak <= 0:
		return
	_ensure_assets()

	var tier: int = clampi(_streak, 1, MAX_TIER)
	var t_norm: float = float(tier - 1) / float(MAX_TIER - 1) # 0.0 at 1K -> 1.0 at 6K
	var elapsed: float = _max_time - _timer
	var fade_in_t: float = clampf(elapsed / 0.055, 0.0, 1.0)
	var fade_in: float = 1.0 - pow(1.0 - fade_in_t, 2.0)
	var fade_out_t: float = clampf(_timer / 0.42, 0.0, 1.0)
	var fade_out: float = fade_out_t * fade_out_t * (3.0 - 2.0 * fade_out_t)
	var alpha: float = fade_in * fade_out

	# Tame, crisp pop settle (no bounce-house inflation)
	var pop_amp: float = lerpf(0.045, 0.090, t_norm)
	var pop: float = 1.0 + exp(-elapsed * 20.0) * pop_amp
	var settle_t: float = 1.0 - pow(1.0 - clampf(elapsed / 0.12, 0.0, 1.0), 3.0)

	var accent: Color = _tier_accent(tier, t_norm)
	var center: Vector2 = Vector2(size.x * 0.5, size.y * 0.46)
	var ring_r: float = TIER_RING_RADIUS * lerpf(0.96, 1.03, t_norm) * pop
	var skull_r: float = TIER_SKULL_RADIUS * lerpf(0.96, 1.02, t_norm) * pop

	# 1. Tight soft halo strictly hugging the ring/skull (no wide aura or dark oval)
	var halo_r: float = ring_r * lerpf(1.18, 1.32, t_norm)
	var halo_a: float = alpha * lerpf(0.06, 0.14, t_norm)
	_draw_glow(center, halo_r, _with_alpha(accent, halo_a))

	# 2. Single restrained expanding ring pulse on impact
	var pulse_dur: float = lerpf(0.22, 0.32, t_norm)
	if elapsed < pulse_dur:
		var rt: float = elapsed / pulse_dur
		var re: float = 1.0 - pow(1.0 - rt, 2.6)
		var ra: float = pow(1.0 - rt, 1.8) * alpha * lerpf(0.20, 0.36, t_norm)
		draw_arc(
			center,
			ring_r + re * lerpf(8.0, 16.0, t_norm),
			0.0,
			TAU,
			56,
			_with_alpha(accent, ra),
			lerpf(1.1, 1.7, t_norm),
			true
		)

	# 3. Hairline inner precision guide ring
	draw_arc(
		center,
		ring_r - 5.2,
		0.0,
		TAU,
		56,
		_with_alpha(COL_CORE, alpha * lerpf(0.09, 0.18, t_norm)),
		1.0,
		true
	)

	# 4. Crisp 6-segment rounded-cap circle with tight dark backing rim
	_draw_six_arc_circle(center, ring_r, tier, t_norm, accent, settle_t, alpha)

	# 5. Refined split-shaded tactical skull emblem
	_draw_skull(center, skull_r, t_norm, elapsed, alpha)

	# 6. Crisp minimal headshot precision chevron above top arc
	if _is_headshot:
		_draw_headshot_accent(center, ring_r, tier, elapsed, alpha)

	# 7. Diamond streak pips + crisp UITheme footer label
	_draw_footer(center, ring_r, tier, t_norm, accent, alpha)

func _draw_rounded_arc(
	center: Vector2,
	radius: float,
	a0: float,
	a1: float,
	col: Color,
	width: float,
	glow_col: Color,
	shadow_col: Color
) -> void:
	var segs: int = maxi(14, int(absf(a1 - a0) * 26.0))
	var p0: Vector2 = center + Vector2(cos(a0), sin(a0)) * radius
	var p1: Vector2 = center + Vector2(cos(a1), sin(a1)) * radius

	# Crisp dark backing stroke so arcs always read cleanly over sunlit maps
	if shadow_col.a > 0.004:
		var sw: float = width + 2.4
		draw_arc(center, radius, a0, a1, segs, shadow_col, sw, true)
		draw_circle(p0, sw * 0.5, shadow_col)
		draw_circle(p1, sw * 0.5, shadow_col)

	# Tight rim glow strictly hugging the arc stroke
	if glow_col.a > 0.004:
		var gw: float = width * 1.65
		draw_arc(center, radius, a0, a1, segs, glow_col, gw, true)
		draw_circle(p0, gw * 0.5, glow_col)
		draw_circle(p1, gw * 0.5, glow_col)

	draw_arc(center, radius, a0, a1, segs, col, width, true)
	draw_circle(p0, width * 0.5, col)
	draw_circle(p1, width * 0.5, col)

func _draw_six_arc_circle(
	center: Vector2,
	ring_r: float,
	tier: int,
	t_norm: float,
	accent: Color,
	settle_t: float,
	alpha: float
) -> void:
	var arc_w: float = lerpf(2.5, 3.8, t_norm)
	var arc_alpha: float = alpha * lerpf(0.84, 0.98, pow(t_norm, 0.65))
	var glow_alpha: float = alpha * lerpf(0.05, 0.14, t_norm)
	var shadow_col: Color = _with_alpha(COL_SHADOW, alpha * lerpf(0.54, 0.66, t_norm))
	var span_scale: float = lerpf(0.80, 1.0, settle_t)

	var top_span: float = lerpf(0.21, 0.24, t_norm) * span_scale
	var side_span: float = lerpf(0.30, 0.33, t_norm) * span_scale
	var defs6: Array[Array] = [
		[-PI * 0.5 - top_span, -PI * 0.5 + top_span, true],     # top cap
		[PI * 0.5 - top_span, PI * 0.5 + top_span, false],      # bottom cap
		[-PI * 0.81 - side_span, -PI * 0.81 + side_span, false], # upper-left
		[-PI * 0.19 - side_span, -PI * 0.19 + side_span, false], # upper-right
		[PI * 0.81 - side_span, PI * 0.81 + side_span, false],   # lower-left
		[PI * 0.19 - side_span, PI * 0.19 + side_span, false],   # lower-right
	]
	for d: Array in defs6:
		var is_top: bool = bool(d[2])
		var seg_col: Color = accent
		if tier >= 5 and is_top:
			seg_col = accent.lerp(COL_GOLD, 0.38)
		_draw_rounded_arc(
			center,
			ring_r,
			float(d[0]),
			float(d[1]),
			_with_alpha(seg_col, arc_alpha),
			arc_w,
			_with_alpha(seg_col, glow_alpha if tier >= 2 else 0.0),
			shadow_col
		)

func _skull_half_outline(center: Vector2, r: float, side: float) -> PackedVector2Array:
	var profile: Array[Vector2] = [
		Vector2(0.00, -1.00),
		Vector2(0.31, -0.99),
		Vector2(0.57, -0.90),
		Vector2(0.71, -0.71),
		Vector2(0.70, -0.52),
		Vector2(0.64, -0.35), # crisp concave temple scoop
		Vector2(0.85, -0.19), # upper cheekbone flare
		Vector2(0.94, 0.00),  # cheekbone peak
		Vector2(0.87, 0.21),
		Vector2(0.71, 0.36),
		Vector2(0.49, 0.42),  # scalloped jaw notch
		Vector2(0.58, 0.57),  # lower jaw corner
		Vector2(0.50, 0.70),
		Vector2(0.27, 0.88),
		Vector2(0.00, 1.07),  # clean pointed V-chin
	]
	var pts: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in profile:
		pts.append(center + Vector2(p.x * side * r, p.y * r))
	return pts

func _draw_skull(center: Vector2, r: float, t_norm: float, elapsed: float, alpha: float) -> void:
	var left_pts: PackedVector2Array = _skull_half_outline(center, r, -1.0)
	var right_pts: PackedVector2Array = _skull_half_outline(center, r, 1.0)

	# Tight ~1.055x crisp silhouette shadow strictly hugging the skull (no wide blotch)
	var full_shadow: PackedVector2Array = PackedVector2Array()
	var sr: float = r * 1.055
	var shadow_off: Vector2 = Vector2(0.0, 1.0)
	var sl_pts: PackedVector2Array = _skull_half_outline(center + shadow_off, sr, -1.0)
	var sr_pts: PackedVector2Array = _skull_half_outline(center + shadow_off, sr, 1.0)
	for p: Vector2 in sl_pts:
		full_shadow.append(p)
	for i: int in range(sr_pts.size() - 2, 0, -1):
		full_shadow.append(sr_pts[i])
	draw_colored_polygon(full_shadow, _with_alpha(COL_SHADOW, alpha * 0.68))

	# Clean split-shaded skull halves (left bright ivory / right cool silver-slate)
	draw_colored_polygon(left_pts, _with_alpha(COL_SKULL_L, alpha))
	draw_colored_polygon(right_pts, _with_alpha(COL_SKULL_R, alpha))

	# Subtle sculpted highlight along left cranium crown for crisp enamel polish
	var rim_pts: PackedVector2Array = PackedVector2Array([
		left_pts[0] + Vector2(0.0, 1.0),
		left_pts[1] + Vector2(0.3, 1.0),
		left_pts[2] + Vector2(0.8, 0.9),
		left_pts[3] + Vector2(1.0, 0.5),
	])
	draw_polyline(rim_pts, _with_alpha(Color.WHITE, alpha * 0.42), 1.1, true)

	# Subtle center vertical split suture
	draw_line(
		center + Vector2(0.0, -r * 0.98),
		center + Vector2(0.0, r * 1.05),
		_with_alpha(Color(0.30, 0.35, 0.41), alpha * 0.14),
		1.0,
		true
	)

	# Crisp slanted eye sockets + restrained contained inner iris glint
	var hs_flash: float = exp(-elapsed * 16.0) * 0.24 if _is_headshot else 0.0
	for side: float in [-1.0, 1.0]:
		var eye_outer_p: Array[Vector2] = [
			Vector2(0.13, 0.09),
			Vector2(0.16, 0.24),
			Vector2(0.38, 0.31),
			Vector2(0.62, 0.25),
			Vector2(0.72, 0.04),
			Vector2(0.64, -0.10),
			Vector2(0.40, -0.01),
			Vector2(0.20, 0.05),
		]
		var eo_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in eye_outer_p:
			eo_pts.append(center + Vector2(p.x * side * r, p.y * r))
		draw_colored_polygon(eo_pts, _with_alpha(Color(0.09, 0.11, 0.14), alpha * 0.40))

		var eye_in_p: Array[Vector2] = [
			Vector2(0.17, 0.10),
			Vector2(0.21, 0.21),
			Vector2(0.39, 0.26),
			Vector2(0.58, 0.21),
			Vector2(0.65, 0.06),
			Vector2(0.59, -0.05),
			Vector2(0.38, 0.03),
		]
		var ei_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in eye_in_p:
			ei_pts.append(center + Vector2(p.x * side * r, p.y * r))
		draw_colored_polygon(ei_pts, _with_alpha(Color(0.035, 0.045, 0.058), alpha * 0.98))

		# Tightly contained cool icy-cyan socket glow (zero spill outside skull)
		var iris_center: Vector2 = center + Vector2(0.31 * side * r, 0.08 * r)
		var brow_r: float = r * lerpf(0.18, 0.34, t_norm)
		var brow_a: float = alpha * (lerpf(0.10, 0.34, t_norm) + hs_flash * 0.65)
		_draw_glow(iris_center, brow_r, _with_alpha(COL_EYE_GLOW, brow_a))

		# Crisp small inner iris glint in upper-inner socket corner
		var iris_p: Array[Vector2] = [
			Vector2(0.20, 0.10),
			Vector2(0.32, 0.04),
			Vector2(0.44, 0.07),
			Vector2(0.35, 0.16),
			Vector2(0.22, 0.14),
		]
		var ir_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in iris_p:
			ir_pts.append(center + Vector2(p.x * side * r, p.y * r))
		var iris_a: float = alpha * (lerpf(0.46, 0.94, t_norm) + hs_flash)
		draw_colored_polygon(ir_pts, _with_alpha(COL_CORE.lerp(COL_EYE_GLOW, 0.38), iris_a))

	# Twin crisp dark teardrop nostrils separated by thin septum along center split
	for side: float in [-1.0, 1.0]:
		var nose_p: Array[Vector2] = [
			Vector2(0.045, 0.33),
			Vector2(0.15, 0.44),
			Vector2(0.135, 0.52),
			Vector2(0.065, 0.51),
			Vector2(0.032, 0.42),
		]
		var n_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in nose_p:
			n_pts.append(center + Vector2(p.x * side * r, p.y * r))
		draw_colored_polygon(n_pts, _with_alpha(Color(0.04, 0.05, 0.068), alpha * 0.96))

func _draw_headshot_accent(center: Vector2, ring_r: float, tier: int, elapsed: float, alpha: float) -> void:
	# Clean tactical precision chevron centered above the top arc + flanking ticks
	var drop_t: float = 1.0 - pow(1.0 - clampf(elapsed / 0.10, 0.0, 1.0), 3.0)
	var base_y: float = center.y - ring_r - 9.0 - lerpf(2.5, 0.0, drop_t)
	var chev_col: Color = COL_CORE.lerp(COL_GOLD, 0.48 if tier >= 5 else 0.0)
	var sh_col: Color = _with_alpha(COL_SHADOW, alpha * 0.72)
	var fg_col: Color = _with_alpha(chev_col, alpha * 0.95)

	var chev: PackedVector2Array = PackedVector2Array([
		Vector2(center.x - 6.5, base_y + 1.5),
		Vector2(center.x, base_y - 4.5),
		Vector2(center.x + 6.5, base_y + 1.5),
	])
	draw_polyline(chev, sh_col, 3.2, true)
	draw_polyline(chev, fg_col, 1.6, true)

	for side: float in [-1.0, 1.0]:
		var tx: float = center.x + side * 12.5
		var p1: Vector2 = Vector2(tx, base_y + 2.5)
		var p2: Vector2 = Vector2(tx + side * 2.5, base_y - 0.5)
		draw_line(p1, p2, sh_col, 2.8, true)
		draw_line(p1, p2, _with_alpha(COL_CORE, alpha * 0.78), 1.3, true)

func _draw_footer(center: Vector2, ring_r: float, tier: int, t_norm: float, accent: Color, alpha: float) -> void:
	# Crisp diamond streak pips (1..6) beneath the bottom arc
	var pip_y: float = center.y + ring_r + 14.0
	var pip_gap: float = 12.0
	var start_x: float = center.x - float(tier - 1) * pip_gap * 0.5
	var pip_sz: float = 3.5

	for i: int in range(tier):
		var px: float = start_x + float(i) * pip_gap
		var pp: Vector2 = Vector2(px, pip_y)
		var is_latest_prestige: bool = (tier >= 5 and i == tier - 1)

		var d_out: PackedVector2Array = PackedVector2Array([
			pp + Vector2(0.0, -pip_sz - 1.2),
			pp + Vector2(pip_sz + 1.2, 0.0),
			pp + Vector2(0.0, pip_sz + 1.2),
			pp + Vector2(-pip_sz - 1.2, 0.0),
		])
		draw_colored_polygon(d_out, _with_alpha(COL_SHADOW, alpha * 0.78))

		var d_in: PackedVector2Array = PackedVector2Array([
			pp + Vector2(0.0, -pip_sz),
			pp + Vector2(pip_sz, 0.0),
			pp + Vector2(0.0, pip_sz),
			pp + Vector2(-pip_sz, 0.0),
		])
		if tier >= 3:
			var g_col: Color = COL_GOLD if is_latest_prestige else accent
			_draw_glow(pp, pip_sz * 1.9, _with_alpha(g_col, alpha * lerpf(0.08, 0.20, t_norm)))
		var fill_col: Color = COL_GOLD if is_latest_prestige else accent
		draw_colored_polygon(d_in, _with_alpha(fill_col, alpha * lerpf(0.78, 0.98, t_norm)))

	# Refined tactical footer typography via UITheme (graceful fallback)
	var lbl: String = "ELIMINATED" if tier == 1 else ("%dK" % tier)
	if _is_headshot:
		lbl = "HEADSHOT" if tier == 1 else ("%dK  •  HS" % tier)
	var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 2)
	if font == null:
		font = ThemeDB.fallback_font
	if font != null:
		var lbl_y: float = pip_y + 18.0
		var fsize: int = 11 if tier <= 3 else 12
		var txt_col: Color = Color(0.955, 0.962, 0.968, alpha * lerpf(0.84, 0.98, t_norm))
		if tier >= 5 and _is_headshot:
			txt_col = txt_col.lerp(_with_alpha(COL_GOLD, txt_col.a), 0.22)
		draw_string_outline(font, Vector2(0.0, lbl_y), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsize, 3, _with_alpha(COL_SHADOW, alpha * 0.86))
		draw_string(font, Vector2(0.0, lbl_y), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsize, txt_col)
