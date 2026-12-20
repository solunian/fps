class_name KillIndicatorUI
extends Control

# Minimal, tasteful stylized split-shaded skull kill indicator (1K -> 6K).
# 1K is toned all the way down (same 6-segment circle + one subtle glow).
# 6K (max) matches the full organic mint-cyan splatter reference design.

const MAX_TIER: int = 6
const TIER_DURATIONS: Array[float] = [0.0, 1.9, 2.0, 2.15, 2.35, 2.6, 3.0]
const TIER_RING_RADIUS: float = 38.0
const TIER_SKULL_RADIUS: float = 23.0
const SPLATTER_W: int = 560
const SPLATTER_H: int = 240

# Signature cohesive mint-cyan-turquoise palette from the reference design
const COL_MINT: Color = Color(0.02, 0.95, 0.76)        # vibrant ring & crisp splashes
const COL_AQUA_SOFT: Color = Color(0.32, 0.96, 0.85)   # mid painterly wisps
const COL_MIST: Color = Color(0.68, 0.99, 0.94)        # pale translucent outer watercolor mist
const COL_EYE_GLOW: Color = Color(0.38, 0.88, 1.0)     # cool icy-cyan brow bloom
const COL_CORE: Color = Color(0.92, 1.0, 0.98)         # tiny luminous glint
const COL_SKULL_L: Color = Color(0.935, 0.945, 0.950)  # bright cool ivory left half
const COL_SKULL_R: Color = Color(0.790, 0.805, 0.822)  # crisp silver-gray right half

var _timer: float = 0.0
var _max_time: float = 1.9
var _streak: int = 0
var _is_headshot: bool = false
var _victim_name: String = ""

static var _glow_tex: ImageTexture = null
static var _splatter_tex_cache: Dictionary = {} # tier (2..6) -> ImageTexture

func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -290
	offset_right = 290
	offset_top = -270
	offset_bottom = -88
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
	if _splatter_tex_cache.is_empty():
		for t: int in range(2, MAX_TIER + 1):
			_splatter_tex_cache[t] = _build_splatter_texture(t)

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
				a = exp(-d2 * 3.1) * edge * edge
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

# Soft alpha-over stamp helper for organic watercolor / ink splatter textures.
static func _stamp_dab(
	buf: PackedFloat32Array,
	w: int,
	h: int,
	cx: float,
	cy: float,
	rad: float,
	col: Color,
	alpha: float,
	softness: float = 0.45
) -> void:
	if alpha <= 0.003 or rad <= 0.3:
		return
	var outer_r: float = rad * (1.0 + softness * 0.85)
	var x0: int = maxi(0, int(floorf(cx - outer_r)))
	var x1: int = mini(w - 1, int(ceilf(cx + outer_r)))
	var y0: int = maxi(0, int(floorf(cy - outer_r)))
	var y1: int = mini(h - 1, int(ceilf(cy + outer_r)))
	var inv_r: float = 1.0 / maxf(0.001, outer_r)
	var inner_cut: float = clampf(1.0 - softness, 0.0, 0.92)
	for py: int in range(y0, y1 + 1):
		var dy: float = (float(py) - cy)
		var row_off: int = py * w
		for px: int in range(x0, x1 + 1):
			var dx: float = (float(px) - cx)
			var d: float = sqrt(dx * dx + dy * dy) * inv_r
			if d >= 1.0:
				continue
			var mask: float = 1.0
			if d > inner_cut:
				var st: float = (d - inner_cut) / maxf(0.001, 1.0 - inner_cut)
				mask = 1.0 - st * st * (3.0 - 2.0 * st)
			var sa: float = alpha * mask
			if sa <= 0.001:
				continue
			var idx: int = (row_off + px) * 4
			var da: float = buf[idx + 3]
			var out_a: float = sa + da * (1.0 - sa)
			if out_a <= 0.0001:
				continue
			var inv_oa: float = 1.0 / out_a
			buf[idx]     = (col.r * sa + buf[idx]     * da * (1.0 - sa)) * inv_oa
			buf[idx + 1] = (col.g * sa + buf[idx + 1] * da * (1.0 - sa)) * inv_oa
			buf[idx + 2] = (col.b * sa + buf[idx + 2] * da * (1.0 - sa)) * inv_oa
			buf[idx + 3] = out_a

static func _build_splatter_texture(tier: int) -> ImageTexture:
	# Generate organic painterly cyan splatter on the right half, then mirror cleanly!
	var hw: int = SPLATTER_W / 2
	var hh: int = SPLATTER_H
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(hw * hh * 4)
	buf.fill(0.0)

	var cy: float = float(hh) * 0.5
	var t_norm: float = float(tier - 2) / float(MAX_TIER - 2) # 0.0 at 2K -> 1.0 at 6K
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261 + tier * 4099

	# Horizontal reach scales tastefully from tiny wisps (2K) -> full reference wings (6K)
	var wing_reach: float = lerpf(58.0, 226.0, pow(t_norm, 0.88))
	var vein_count: int = int(roundf(lerpf(2.0, 14.0, t_norm)))
	var mist_blobs: int = int(roundf(lerpf(6.0, 38.0, t_norm)))
	var splash_count: int = int(roundf(lerpf(5.0, 42.0, t_norm)))
	var cradle_veins: int = int(roundf(lerpf(2.0, 8.0, t_norm)))
	var vert_flecks: int = int(roundf(lerpf(0.0, 10.0, t_norm)))
	var opacity_mul: float = lerpf(0.44, 1.0, pow(t_norm, 0.72))

	# Layer A: Soft translucent pale-mint watercolor wash cloud (reference background mist)
	for i: int in range(mist_blobs):
		var frac: float = pow(rng.randf(), 0.82)
		var dist: float = lerpf(32.0, wing_reach * 0.90, frac)
		var ang: float = rng.randf_range(-0.62, 0.58)
		if tier >= 5 and i % 4 == 0:
			ang = rng.randf_range(-0.92, 0.86)
		var px: float = cos(ang) * dist
		var py: float = cy + sin(ang) * dist * lerpf(0.65, 0.78, t_norm)
		var rad: float = rng.randf_range(10.0, 22.0 + t_norm * 14.0) * lerpf(1.15, 0.72, frac * 0.55)
		_stamp_dab(buf, hw, hh, px, py, rad, COL_MIST, rng.randf_range(0.06, 0.14) * opacity_mul, 0.92)

	# Layer B: Organic random-walk branching ink/energy trails (swollen & pinched liquid look!)
	for v: int in range(vein_count):
		var v_frac: float = float(v) / maxf(1.0, float(vein_count - 1)) if vein_count > 1 else 0.5
		var ang: float = lerpf(-0.56, 0.52, v_frac) + rng.randf_range(-0.14, 0.14)
		var x: float = cos(ang) * rng.randf_range(34.0, 44.0)
		var y: float = cy + sin(ang) * rng.randf_range(32.0, 42.0)
		var len_steps: int = int(roundf(lerpf(12.0, wing_reach * 0.42, rng.randf_range(0.45, 1.0))))
		var wobble_freq: float = rng.randf_range(0.28, 0.65)
		var phase: float = rng.randf_range(0.0, TAU)
		var base_r: float = rng.randf_range(1.6, 3.6 + t_norm * 1.4)
		for s: int in range(len_steps):
			var st: float = float(s) / maxf(1.0, float(len_steps - 1))
			# Organic gentle meander + slight upward/downward flow
			var da: float = sin(float(s) * wobble_freq + phase) * 0.14 + rng.randf_range(-0.12, 0.12)
			ang = clampf(ang + da * 0.55, -0.95, 0.90)
			var step_len: float = rng.randf_range(2.2, 3.6)
			x += cos(ang) * step_len
			y += sin(ang) * step_len
			if x > float(hw - 8) or y < 8.0 or y > float(hh - 8):
				break
			var swell: float = 0.62 + 0.48 * (0.5 + 0.5 * sin(float(s) * 0.72 + phase))
			var taper: float = lerpf(1.0, 0.35, st * st)
			var dab_r: float = base_r * swell * taper
			var is_mist: bool = (st < 0.25 or rng.randf() < 0.40)
			var col_v: Color = COL_MIST if is_mist else (COL_AQUA_SOFT if rng.randf() < 0.65 else COL_MINT)
			var al_v: float = (0.14 if is_mist else rng.randf_range(0.20, 0.44)) * lerpf(1.0, 0.42, st) * opacity_mul
			_stamp_dab(buf, hw, hh, x, y, dab_r * 1.45, COL_MIST, al_v * 0.35, 0.85)
			_stamp_dab(buf, hw, hh, x, y, dab_r, col_v, al_v, 0.52)
			# Occasional tiny branching offshoot bead for genuine organic splatter!
			if rng.randf() < (0.09 + t_norm * 0.09):
				var bx: float = x + rng.randf_range(-6.0, 10.0)
				var by: float = y + rng.randf_range(-8.0, 8.0)
				var br: float = rng.randf_range(1.6, 3.4 + t_norm * 1.2)
				var bcol: Color = COL_MINT if rng.randf() < 0.45 else COL_AQUA_SOFT
				_stamp_dab(buf, hw, hh, bx, by, br, bcol, rng.randf_range(0.28, 0.68) * opacity_mul, 0.38)

	# Layer C: Soft curling plasma cradle around the lower jaw / inside lower circle arcs
	for c: int in range(cradle_veins):
		var a0: float = rng.randf_range(0.32, 1.34)
		var a_dir: float = -1.0 if (c % 2 == 0) else 1.0
		var r_cur: float = rng.randf_range(26.0, 34.5)
		var steps_c: int = int(roundf(lerpf(10.0, 22.0, t_norm)))
		var cr_base: float = rng.randf_range(1.6, 3.2 + t_norm * 0.9)
		for s: int in range(steps_c):
			var st: float = float(s) / maxf(1.0, float(steps_c - 1))
			var ac: float = a0 + a_dir * st * 0.55
			var rr: float = r_cur + sin(st * PI * 2.5 + float(c)) * 2.6
			var cx_c: float = cos(ac) * rr
			var cy_c: float = cy + sin(ac) * rr * 0.95 + 3.0
			var c_col: Color = COL_MINT if rng.randf() < 0.52 else COL_AQUA_SOFT
			_stamp_dab(buf, hw, hh, cx_c, cy_c, cr_base * lerpf(1.1, 0.45, st), c_col, rng.randf_range(0.18, 0.48) * opacity_mul, 0.58)
			if s % 4 == 2 and rng.randf() < 0.55:
				_stamp_dab(buf, hw, hh, cx_c + rng.randf_range(-2.5, 2.5), cy_c + rng.randf_range(-3.0, 3.0), cr_base * 0.95, COL_MINT, 0.52 * opacity_mul, 0.30)

	# Layer D: Crisp rounded vibrant mint-cyan splash droplets & far flecks (iconic reference look!)
	for d: int in range(splash_count):
		var df: float = pow(rng.randf(), 0.72)
		var dist_d: float = lerpf(36.0, wing_reach * 1.02, df)
		var ang_d: float = rng.randf_range(-0.52, 0.46)
		if df > 0.72:
			ang_d *= 0.60
		var px: float = cos(ang_d) * dist_d
		var py: float = cy + sin(ang_d) * dist_d * 0.78
		var is_far_drop: bool = (df > 0.78 and rng.randf() < 0.50)
		var rad_d: float = rng.randf_range(2.2, 5.2 + t_norm * 1.8) if is_far_drop else rng.randf_range(1.3, 3.6 + t_norm * 1.3)
		if px > float(hw - 10) or py < 10.0 or py > float(hh - 10):
			continue
		var bright_dot: bool = (rng.randf() < (0.48 + t_norm * 0.18))
		var col_d: Color = COL_MINT if bright_dot else COL_AQUA_SOFT
		var al_d: float = (rng.randf_range(0.55, 0.92) if bright_dot else rng.randf_range(0.18, 0.46)) * opacity_mul
		# Soft tiny glow halo around brighter droplets
		if bright_dot:
			_stamp_dab(buf, hw, hh, px, py, rad_d * 1.9, COL_MIST, al_d * 0.28, 0.85)
		_stamp_dab(buf, hw, hh, px, py, rad_d, col_d, al_d, 0.30)

	# Layer E: Delicate faint vertical mist flecks above top arc & below bottom arc (3K..6K)
	for v: int in range(vert_flecks):
		var up: bool = (v % 2 == 0)
		var px: float = rng.randf_range(3.0, 26.0 + t_norm * 18.0)
		var py: float = cy + (-rng.randf_range(46.0, 74.0 + t_norm * 20.0) if up else rng.randf_range(46.0, 68.0 + t_norm * 16.0))
		if py < 6.0 or py > float(hh - 6):
			continue
		var rad_v: float = rng.randf_range(1.5, 3.4)
		var col_vv: Color = COL_MIST if rng.randf() < 0.6 else COL_AQUA_SOFT
		_stamp_dab(buf, hw, hh, px, py, rad_v, col_vv, rng.randf_range(0.14, 0.42) * opacity_mul, 0.65)
		if rng.randf() < 0.55:
			var step_y: float = -3.0 if up else 3.0
			_stamp_dab(buf, hw, hh, px, py + step_y, rad_v * 0.78, col_vv, rng.randf_range(0.12, 0.30) * opacity_mul, 0.70)

	# Mirror right half cleanly onto left half & keep immediate skull interior clear!
	var img: Image = Image.create(SPLATTER_W, SPLATTER_H, false, Image.FORMAT_RGBA8)
	var center_x: int = SPLATTER_W / 2
	for y: int in range(SPLATTER_H):
		var dy: float = float(y) - cy
		for rx: int in range(hw):
			var idx: int = (y * hw + rx) * 4
			var a: float = buf[idx + 3]
			if a <= 0.002:
				continue
			# Soft inner clear right behind skull center so the white bone reads razor crisp
			var dist_c: float = sqrt(float(rx * rx) + dy * dy)
			if dist_c < 22.0:
				var clear_t: float = clampf((dist_c - 12.0) / 10.0, 0.0, 1.0)
				a *= clear_t * clear_t
			if a <= 0.002:
				continue
			var c: Color = Color(buf[idx], buf[idx + 1], buf[idx + 2], clampf(a, 0.0, 1.0))
			img.set_pixel(center_x + rx, y, c)
			var lx: int = center_x - 1 - rx
			if lx >= 0:
				img.set_pixel(lx, y, c)
	return ImageTexture.create_from_image(img)

func _with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))

func _draw_glow(pos: Vector2, radius: float, col: Color) -> void:
	if _glow_tex == null or radius <= 0.5 or col.a <= 0.004:
		return
	draw_texture_rect(_glow_tex, Rect2(pos - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)), false, col)

func _draw_glow_ellipse(pos: Vector2, rx: float, ry: float, col: Color) -> void:
	if _glow_tex == null or rx <= 0.5 or ry <= 0.5 or col.a <= 0.004:
		return
	draw_texture_rect(_glow_tex, Rect2(pos - Vector2(rx, ry), Vector2(rx * 2.0, ry * 2.0)), false, col)

func _draw() -> void:
	if _timer <= 0.0 or _streak <= 0:
		return
	_ensure_assets()

	var tier: int = clampi(_streak, 1, MAX_TIER)
	var t_norm: float = float(tier - 1) / float(MAX_TIER - 1) # 0.0 at 1K -> 1.0 at 6K
	var elapsed: float = _max_time - _timer
	var fade_in: float = clampf(elapsed / 0.06, 0.0, 1.0)
	var fade_out: float = clampf(_timer / 0.52, 0.0, 1.0)
	var alpha: float = fade_in * (fade_out * fade_out * (3.0 - 2.0 * fade_out) if fade_out < 1.0 else 1.0)

	# Restrained tasteful pop & outward splatter settle
	var pop_amp: float = lerpf(0.08, 0.16, t_norm)
	var pop: float = 1.0 + exp(-elapsed * 16.0) * pop_amp
	var burst_t: float = 1.0 - pow(1.0 - clampf(elapsed / 0.30, 0.0, 1.0), 3.0)
	var drift: float = 1.0 + clampf(elapsed / _max_time, 0.0, 1.0) * lerpf(0.0, 0.04, t_norm)

	var center: Vector2 = Vector2(size.x * 0.5, size.y * 0.48)
	var ring_r: float = TIER_RING_RADIUS * lerpf(0.95, 1.04, t_norm) * pop
	var skull_r: float = TIER_SKULL_RADIUS * lerpf(0.94, 1.03, t_norm) * pop

	# 1. Soft dark backing vignette so white skull & cyan glow read cleanly on bright maps
	_draw_glow_ellipse(center, 58.0 + t_norm * 20.0, 48.0 + t_norm * 10.0, Color(0.02, 0.04, 0.06, alpha * lerpf(0.36, 0.48, t_norm)))

	# 2. The ONE subtle core glow (restrained at 1K, smoothly richer up to 6K)
	var core_glow_r: float = lerpf(42.0, 74.0, t_norm)
	var core_glow_a: float = alpha * lerpf(0.16, 0.34, t_norm)
	_draw_glow(center, core_glow_r, _with_alpha(COL_MINT, core_glow_a))

	# 3. Organic mint-cyan splatter wings (NONE at 1K -> gradually blooming up to full reference at 6K!)
	if tier >= 2 and _splatter_tex_cache.has(tier):
		var stex: ImageTexture = _splatter_tex_cache[tier]
		var sx: float = (0.72 + 0.28 * burst_t) * drift
		var sy: float = (0.84 + 0.16 * burst_t)
		var draw_w: float = float(SPLATTER_W) * sx
		var draw_h: float = float(SPLATTER_H) * sy
		var splat_alpha: float = alpha * burst_t * lerpf(0.78, 1.0, t_norm)
		draw_texture_rect(
			stex,
			Rect2(center - Vector2(draw_w * 0.5, draw_h * 0.5), Vector2(draw_w, draw_h)),
			false,
			Color(1.0, 1.0, 1.0, splat_alpha)
		)

	# 4. Single subtle expanding ring pulse on impact
	var pulse_dur: float = lerpf(0.34, 0.48, t_norm)
	if elapsed < pulse_dur:
		var rt: float = elapsed / pulse_dur
		var re: float = 1.0 - pow(1.0 - rt, 2.5)
		var ra: float = pow(1.0 - rt, 1.7) * alpha * lerpf(0.24, 0.52, t_norm)
		draw_arc(center, ring_r + re * lerpf(16.0, 34.0, t_norm), 0.0, TAU, 48, _with_alpha(COL_MINT, ra), lerpf(1.4, 2.4, t_norm), true)

	# 5. The iconic 6-segment rounded-cap circle (EXACT same circle from 1K toned down -> 6K full glow!)
	_draw_six_arc_circle(center, ring_r, tier, t_norm, alpha)

	# 6. Stylized split-shaded tactical skull emblem
	_draw_skull(center, skull_r, t_norm, elapsed, alpha)

	# 7. Subtle minimal headshot indicator (tiny delicate top ticks matching the palette)
	if _is_headshot:
		_draw_headshot_accent(center, ring_r, alpha)

	# 8. Minimal streak diamond pips + clean restrained label
	_draw_footer(center, ring_r, tier, t_norm, alpha)

func _draw_rounded_arc(center: Vector2, radius: float, a0: float, a1: float, col: Color, width: float, glow_col: Color) -> void:
	var segs: int = maxi(10, int(absf(a1 - a0) * 20.0))
	if glow_col.a > 0.004:
		draw_arc(center, radius, a0, a1, segs, glow_col, width * 2.1, true)
		var g0: Vector2 = center + Vector2(cos(a0), sin(a0)) * radius
		var g1: Vector2 = center + Vector2(cos(a1), sin(a1)) * radius
		draw_circle(g0, width * 1.02, glow_col)
		draw_circle(g1, width * 1.02, glow_col)
	draw_arc(center, radius, a0, a1, segs, col, width, true)
	var p0: Vector2 = center + Vector2(cos(a0), sin(a0)) * radius
	var p1: Vector2 = center + Vector2(cos(a1), sin(a1)) * radius
	draw_circle(p0, width * 0.5, col)
	draw_circle(p1, width * 0.5, col)

func _draw_six_arc_circle(center: Vector2, ring_r: float, tier: int, t_norm: float, alpha: float) -> void:
	# Same 6-segment rounded-cap circle geometry at every tier:
	# 1K = thin, toned down, one soft glow. 6K = bold luminous mint-cyan reference arcs.
	var arc_w: float = lerpf(2.4, 5.2, t_norm)
	var arc_alpha: float = alpha * lerpf(0.62, 0.98, pow(t_norm, 0.65))
	var glow_alpha: float = alpha * lerpf(0.08, 0.24, t_norm)
	var arc_col: Color = COL_MINT.lerp(Color(0.55, 0.85, 0.80), lerpf(0.32, 0.0, t_norm))

	var top_span: float = lerpf(0.20, 0.25, t_norm)
	var side_span: float = lerpf(0.30, 0.34, t_norm)
	var defs6: Array[Array] = [
		[-PI * 0.5 - top_span, -PI * 0.5 + top_span],  # top cap
		[PI * 0.5 - top_span, PI * 0.5 + top_span],    # bottom cap
		[-PI * 0.81 - side_span, -PI * 0.81 + side_span], # upper-left
		[-PI * 0.19 - side_span, -PI * 0.19 + side_span], # upper-right
		[PI * 0.81 - side_span, PI * 0.81 + side_span],   # lower-left
		[PI * 0.19 - side_span, PI * 0.19 + side_span],   # lower-right
	]
	for d: Array in defs6:
		_draw_rounded_arc(
			center,
			ring_r,
			float(d[0]),
			float(d[1]),
			_with_alpha(arc_col, arc_alpha),
			arc_w,
			_with_alpha(COL_MINT, glow_alpha if tier >= 2 else 0.0)
		)

func _skull_half_outline(center: Vector2, r: float, side: float) -> PackedVector2Array:
	# Exact stylized tactical skull silhouette from the reference image, mirrored cleanly on x = 0.
	var profile: Array[Vector2] = [
		Vector2(0.00, -1.00),
		Vector2(0.32, -0.99),
		Vector2(0.58, -0.90),
		Vector2(0.71, -0.71),
		Vector2(0.70, -0.52),
		Vector2(0.64, -0.36), # concave temple scoop
		Vector2(0.86, -0.20), # upper cheekbone flare
		Vector2(0.95, 0.00),  # wide cheekbone peak
		Vector2(0.88, 0.21),
		Vector2(0.72, 0.36),
		Vector2(0.50, 0.42),  # scalloped jaw notch
		Vector2(0.59, 0.57),  # lower jaw corner
		Vector2(0.51, 0.70),
		Vector2(0.28, 0.88),
		Vector2(0.00, 1.08),  # pointed V-chin
	]
	var pts: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in profile:
		pts.append(center + Vector2(p.x * side * r, p.y * r))
	return pts

func _draw_skull(center: Vector2, r: float, t_norm: float, elapsed: float, alpha: float) -> void:
	var left_pts: PackedVector2Array = _skull_half_outline(center, r, -1.0)
	var right_pts: PackedVector2Array = _skull_half_outline(center, r, 1.0)

	# Soft dark outer contrast shadow so the ivory skull reads crisp on bright sand/walls
	var full_shadow: PackedVector2Array = PackedVector2Array()
	var sr: float = r * 1.11
	var sl_pts: PackedVector2Array = _skull_half_outline(center + Vector2(0.0, 1.5), sr, -1.0)
	var sr_pts: PackedVector2Array = _skull_half_outline(center + Vector2(0.0, 1.5), sr, 1.0)
	for p: Vector2 in sl_pts:
		full_shadow.append(p)
	for i: int in range(sr_pts.size() - 2, 0, -1):
		full_shadow.append(sr_pts[i])
	draw_colored_polygon(full_shadow, Color(0.02, 0.04, 0.06, alpha * 0.44))

	# Clean split-shaded skull halves (left bright ivory / right cool silver-gray)
	draw_colored_polygon(left_pts, _with_alpha(COL_SKULL_L, alpha))
	draw_colored_polygon(right_pts, _with_alpha(COL_SKULL_R, alpha))

	# Subtle center vertical split crease
	draw_line(center + Vector2(0.0, -r * 0.99), center + Vector2(0.0, r * 1.07), _with_alpha(Color(0.32, 0.36, 0.40), alpha * 0.14), 1.0, true)

	# Fierce slanted eye sockets + soft feathered rim + cool cyan brow glow
	var hs_flash: float = exp(-elapsed * 12.0) * 0.22 if _is_headshot else 0.0
	for side: float in [-1.0, 1.0]:
		var eye_outer_p: Array[Vector2] = [
			Vector2(0.13, 0.09),
			Vector2(0.16, 0.24),
			Vector2(0.38, 0.31),
			Vector2(0.62, 0.25),
			Vector2(0.73, 0.04),
			Vector2(0.65, -0.10),
			Vector2(0.40, -0.01),
			Vector2(0.20, 0.05),
		]
		var eo_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in eye_outer_p:
			eo_pts.append(center + Vector2(p.x * side * r, p.y * r))
		draw_colored_polygon(eo_pts, Color(0.08, 0.10, 0.12, alpha * 0.46))

		var eye_in_p: Array[Vector2] = [
			Vector2(0.17, 0.10),
			Vector2(0.21, 0.21),
			Vector2(0.39, 0.26),
			Vector2(0.58, 0.21),
			Vector2(0.66, 0.06),
			Vector2(0.60, -0.05),
			Vector2(0.38, 0.03),
		]
		var ei_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in eye_in_p:
			ei_pts.append(center + Vector2(p.x * side * r, p.y * r))
		draw_colored_polygon(ei_pts, Color(0.035, 0.045, 0.055, alpha * 0.98))

		# Cool icy-cyan brow bloom spilling softly upward (toned all the way down at 1K!)
		var brow_pos: Vector2 = center + Vector2(0.30 * side * r, -0.06 * r)
		var brow_r: float = r * lerpf(0.26, 0.56, t_norm)
		var brow_a: float = alpha * (lerpf(0.12, 0.52, t_norm) + hs_flash)
		_draw_glow(brow_pos, brow_r, _with_alpha(COL_EYE_GLOW, brow_a))

		# Crisp small glowing inner iris glint tucked in upper-inner socket corner
		var iris_p: Array[Vector2] = [
			Vector2(0.19, 0.10),
			Vector2(0.32, 0.04),
			Vector2(0.45, 0.07),
			Vector2(0.36, 0.17),
			Vector2(0.22, 0.15),
		]
		var ir_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in iris_p:
			ir_pts.append(center + Vector2(p.x * side * r, p.y * r))
		var iris_a: float = alpha * (lerpf(0.38, 0.92, t_norm) + hs_flash)
		draw_colored_polygon(ir_pts, _with_alpha(COL_CORE.lerp(COL_EYE_GLOW, 0.45), iris_a))

	# Twin crisp dark teardrop nostrils separated by thin septum along center split
	for side: float in [-1.0, 1.0]:
		var nose_p: Array[Vector2] = [
			Vector2(0.045, 0.33),
			Vector2(0.155, 0.44),
			Vector2(0.14, 0.52),
			Vector2(0.065, 0.51),
			Vector2(0.032, 0.42),
		]
		var n_pts: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in nose_p:
			n_pts.append(center + Vector2(p.x * side * r, p.y * r))
		draw_colored_polygon(n_pts, Color(0.04, 0.05, 0.065, alpha * 0.96))

func _draw_headshot_accent(center: Vector2, ring_r: float, alpha: float) -> void:
	# Minimal tasteful pale-aqua precision ticks above top arc
	var base_off: float = ring_r + 8.0
	for ang_d: float in [-0.26, 0.0, 0.26]:
		var ang: float = -PI * 0.5 + ang_d
		var dvec: Vector2 = Vector2(cos(ang), sin(ang))
		var l: float = 8.0 if absf(ang_d) < 0.05 else 5.5
		var p1: Vector2 = center + dvec * base_off
		var p2: Vector2 = center + dvec * (base_off + l)
		draw_line(p1, p2, Color(0.02, 0.04, 0.06, alpha * 0.42), 3.0, true)
		draw_line(p1, p2, _with_alpha(COL_CORE, alpha * 0.92), 1.5, true)

func _draw_footer(center: Vector2, ring_r: float, tier: int, t_norm: float, alpha: float) -> void:
	# Small tasteful diamond streak pips (1..6) beneath the bottom arc
	var pip_y: float = center.y + ring_r + 16.0
	var pip_gap: float = 12.5
	var start_x: float = center.x - float(tier - 1) * pip_gap * 0.5
	var pip_sz: float = 3.8
	var pip_col: Color = COL_MINT.lerp(Color(0.60, 0.88, 0.83), lerpf(0.35, 0.0, t_norm))
	for i: int in range(tier):
		var px: float = start_x + float(i) * pip_gap
		var pp: Vector2 = Vector2(px, pip_y)
		var d_out: PackedVector2Array = PackedVector2Array([
			pp + Vector2(0.0, -pip_sz - 1.2),
			pp + Vector2(pip_sz + 1.2, 0.0),
			pp + Vector2(0.0, pip_sz + 1.2),
			pp + Vector2(-pip_sz - 1.2, 0.0),
		])
		draw_colored_polygon(d_out, Color(0.02, 0.04, 0.06, alpha * 0.65))
		var d_in: PackedVector2Array = PackedVector2Array([
			pp + Vector2(0.0, -pip_sz),
			pp + Vector2(pip_sz, 0.0),
			pp + Vector2(0.0, pip_sz),
			pp + Vector2(-pip_sz, 0.0),
		])
		if tier >= 3:
			_draw_glow(pp, pip_sz * 2.1, _with_alpha(COL_MINT, alpha * lerpf(0.10, 0.28, t_norm)))
		draw_colored_polygon(d_in, _with_alpha(COL_CORE if (tier >= 5 and i == tier - 1) else pip_col, alpha * lerpf(0.68, 0.96, t_norm)))

	# Clean minimal kill text
	var lbl: String = "ELIMINATED" if tier == 1 else ("%dK" % tier)
	if _is_headshot:
		lbl = "HEADSHOT" if tier == 1 else ("%dK  •  HS" % tier)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var lbl_y: float = pip_y + 17.5
		var fsize: int = 11 if tier <= 3 else 12
		draw_string_outline(font, Vector2(0.0, lbl_y), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsize, 3, Color(0.02, 0.04, 0.06, alpha * 0.72))
		draw_string(font, Vector2(0.0, lbl_y), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, fsize, Color(0.95, 0.98, 0.97, alpha * lerpf(0.80, 0.96, t_norm)))
