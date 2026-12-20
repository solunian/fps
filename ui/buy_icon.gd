class_name BuyIcon
extends Control

# Draws crisp Valorant-style white/ivory side-profile vector silhouettes
# for every weapon, shield tier, and utility ability using normalized coordinates.

var icon_id: String = "vandal"
var tint: Color = UITheme.TEXT_MAIN
var accent_tint: Color = Color(1.0, 0.275, 0.333, 0.0)
var pad_x: float = 8.0
var pad_y: float = 6.0

func setup(id: String, color: Color = UITheme.TEXT_MAIN, px: float = 8.0, py: float = 6.0) -> void:
	icon_id = id
	tint = color
	pad_x = px
	pad_y = py
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func set_tint(color: Color, accent: Color = Color(0, 0, 0, 0)) -> void:
	if tint == color and accent_tint == accent:
		return
	tint = color
	accent_tint = accent
	queue_redraw()

func _rect(parent_rect: Rect2, nx: float, ny: float, nw: float, nh: float, col: Color) -> void:
	var r: Rect2 = Rect2(
		parent_rect.position.x + nx * parent_rect.size.x,
		parent_rect.position.y + ny * parent_rect.size.y,
		nw * parent_rect.size.x,
		nh * parent_rect.size.y
	)
	draw_rect(r, col, true)

func _poly(parent_rect: Rect2, pts: Array, col: Color) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(pts.size())
	for i: int in range(pts.size()):
		var p: Vector2 = pts[i] as Vector2
		out[i] = Vector2(
			parent_rect.position.x + p.x * parent_rect.size.x,
			parent_rect.position.y + p.y * parent_rect.size.y
		)
	draw_colored_polygon(out, col)

func _line_n(parent_rect: Rect2, a: Vector2, b: Vector2, col: Color, width: float = 1.6) -> void:
	var pa: Vector2 = parent_rect.position + Vector2(a.x * parent_rect.size.x, a.y * parent_rect.size.y)
	var pb: Vector2 = parent_rect.position + Vector2(b.x * parent_rect.size.x, b.y * parent_rect.size.y)
	draw_line(pa, pb, col, width, true)

func _fit_box(target_aspect: float) -> Rect2:
	var avail: Vector2 = Vector2(maxf(8.0, size.x - pad_x * 2.0), maxf(8.0, size.y - pad_y * 2.0))
	var cur_aspect: float = avail.x / avail.y
	var draw_sz: Vector2
	if cur_aspect > target_aspect:
		draw_sz = Vector2(avail.y * target_aspect, avail.y)
	else:
		draw_sz = Vector2(avail.x, avail.x / target_aspect)
	return Rect2((size - draw_sz) * 0.5, draw_sz)

func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	var c: Color = tint
	var dark: Color = Color(0.05, 0.075, 0.105, c.a * 0.85)
	var hi: Color = Color(c.r, c.g, c.b, c.a * 0.55)
	var acc: Color = accent_tint if accent_tint.a > 0.01 else c

	match icon_id:
		# === SHIELDS ===
		"shield_light":
			var r: Rect2 = _fit_box(0.88)
			_draw_shield(r, false, c, dark, acc)
		"shield_heavy":
			var r: Rect2 = _fit_box(0.88)
			_draw_shield(r, true, c, dark, acc)

		# === UTILITIES ===
		"util_smoke":
			var r: Rect2 = _fit_box(1.0)
			_draw_smoke(r, c, dark, hi)
		"util_flash":
			var r: Rect2 = _fit_box(1.0)
			_draw_flash(r, c, dark, hi)
		"util_disrupt":
			var r: Rect2 = _fit_box(1.0)
			_draw_disrupt(r, c, dark, hi)
		"util_molly":
			var r: Rect2 = _fit_box(1.0)
			_draw_molly(r, c, dark, hi)
		"util_heal":
			var r: Rect2 = _fit_box(1.0)
			_draw_heal(r, c, dark, hi)

		# === SIDEARMS ===
		"classic":
			var r: Rect2 = _fit_box(2.1)
			_poly(r, [Vector2(0.18, 0.24), Vector2(0.76, 0.24), Vector2(0.76, 0.42), Vector2(0.45, 0.42), Vector2(0.42, 0.54), Vector2(0.32, 0.84), Vector2(0.18, 0.80), Vector2(0.24, 0.44), Vector2(0.18, 0.40)], c)
			_rect(r, 0.76, 0.29, 0.07, 0.07, hi)
			_rect(r, 0.26, 0.30, 0.40, 0.04, dark)
			_line_n(r, Vector2(0.44, 0.42), Vector2(0.54, 0.52), c, 2.0)
			_line_n(r, Vector2(0.54, 0.52), Vector2(0.40, 0.54), c, 2.0)

		"shorty":
			var r: Rect2 = _fit_box(2.5)
			_poly(r, [Vector2(0.10, 0.58), Vector2(0.24, 0.38), Vector2(0.38, 0.38), Vector2(0.34, 0.62), Vector2(0.18, 0.84), Vector2(0.08, 0.78)], hi)
			_rect(r, 0.34, 0.29, 0.54, 0.14, c)
			_rect(r, 0.34, 0.45, 0.50, 0.08, c)
			_rect(r, 0.36, 0.40, 0.24, 0.06, dark)
			_rect(r, 0.86, 0.30, 0.04, 0.12, dark)

		"frenzy":
			var r: Rect2 = _fit_box(2.0)
			_poly(r, [Vector2(0.20, 0.20), Vector2(0.76, 0.20), Vector2(0.76, 0.44), Vector2(0.64, 0.44), Vector2(0.61, 0.78), Vector2(0.52, 0.78), Vector2(0.54, 0.44), Vector2(0.39, 0.44), Vector2(0.33, 0.84), Vector2(0.20, 0.80), Vector2(0.26, 0.44), Vector2(0.20, 0.38)], c)
			_rect(r, 0.76, 0.27, 0.09, 0.08, hi)
			_rect(r, 0.28, 0.27, 0.36, 0.05, dark)
			_rect(r, 0.56, 0.46, 0.03, 0.26, dark)

		"ghost":
			var r: Rect2 = _fit_box(2.85)
			_poly(r, [Vector2(0.10, 0.25), Vector2(0.56, 0.25), Vector2(0.56, 0.44), Vector2(0.30, 0.44), Vector2(0.23, 0.84), Vector2(0.11, 0.80), Vector2(0.17, 0.46), Vector2(0.10, 0.40)], c)
			# Signature long sleek suppressor
			_rect(r, 0.56, 0.27, 0.35, 0.11, c)
			_rect(r, 0.62, 0.30, 0.03, 0.05, dark)
			_rect(r, 0.84, 0.27, 0.02, 0.11, dark)
			_line_n(r, Vector2(0.30, 0.44), Vector2(0.38, 0.54), c, 1.8)
			_line_n(r, Vector2(0.38, 0.54), Vector2(0.27, 0.56), c, 1.8)

		"sheriff":
			var r: Rect2 = _fit_box(2.35)
			# Revolver grip
			_poly(r, [Vector2(0.18, 0.48), Vector2(0.33, 0.42), Vector2(0.34, 0.56), Vector2(0.22, 0.86), Vector2(0.11, 0.82), Vector2(0.17, 0.56)], c)
			# Frame + thick barrel + underlug
			_rect(r, 0.28, 0.24, 0.28, 0.26, c)
			_rect(r, 0.54, 0.24, 0.34, 0.14, c)
			_rect(r, 0.54, 0.38, 0.30, 0.07, hi)
			# Fluted cylinder cutout
			_rect(r, 0.36, 0.29, 0.14, 0.15, dark)
			_rect(r, 0.38, 0.31, 0.10, 0.11, c)
			_rect(r, 0.40, 0.34, 0.06, 0.02, dark)
			# Hammer spur
			_poly(r, [Vector2(0.26, 0.25), Vector2(0.30, 0.17), Vector2(0.33, 0.24)], c)
			_rect(r, 0.88, 0.27, 0.04, 0.07, hi)

		# === SMGs ===
		"stinger":
			var r: Rect2 = _fit_box(2.6)
			# Thin wire stock
			_line_n(r, Vector2(0.06, 0.30), Vector2(0.28, 0.30), c, 2.5)
			_line_n(r, Vector2(0.06, 0.30), Vector2(0.06, 0.56), c, 3.0)
			_line_n(r, Vector2(0.06, 0.52), Vector2(0.28, 0.42), c, 1.8)
			# Body + optic
			_rect(r, 0.26, 0.24, 0.42, 0.24, c)
			_rect(r, 0.40, 0.14, 0.13, 0.10, hi)
			_rect(r, 0.43, 0.17, 0.07, 0.05, dark)
			# Stubby barrel
			_rect(r, 0.68, 0.30, 0.22, 0.08, c)
			# Grip & slim mag
			_poly(r, [Vector2(0.34, 0.48), Vector2(0.43, 0.48), Vector2(0.39, 0.80), Vector2(0.30, 0.78)], c)
			_poly(r, [Vector2(0.56, 0.48), Vector2(0.62, 0.48), Vector2(0.64, 0.86), Vector2(0.58, 0.86)], c)
			_rect(r, 0.32, 0.30, 0.24, 0.05, dark)

		"spectre":
			var r: Rect2 = _fit_box(2.9)
			# Skeleton stock
			_line_n(r, Vector2(0.06, 0.30), Vector2(0.25, 0.30), c, 3.0)
			_line_n(r, Vector2(0.06, 0.30), Vector2(0.06, 0.58), c, 3.5)
			_line_n(r, Vector2(0.06, 0.54), Vector2(0.25, 0.42), c, 2.2)
			# Receiver + optic
			_rect(r, 0.24, 0.25, 0.40, 0.22, c)
			_rect(r, 0.38, 0.14, 0.12, 0.11, hi)
			_rect(r, 0.41, 0.17, 0.06, 0.06, dark)
			# Signature thick SMG suppressor
			_rect(r, 0.64, 0.28, 0.29, 0.13, c)
			_rect(r, 0.84, 0.28, 0.02, 0.13, dark)
			# Grip, curved mag, vert foregrip
			_poly(r, [Vector2(0.31, 0.47), Vector2(0.39, 0.47), Vector2(0.36, 0.78), Vector2(0.28, 0.76)], c)
			_poly(r, [Vector2(0.49, 0.47), Vector2(0.55, 0.47), Vector2(0.59, 0.86), Vector2(0.53, 0.86)], c)
			_rect(r, 0.60, 0.47, 0.05, 0.20, hi)
			_rect(r, 0.30, 0.31, 0.24, 0.05, dark)

		# === SHOTGUNS ===
		"bucky":
			var r: Rect2 = _fit_box(3.4)
			# Sloped shotgun stock
			_poly(r, [Vector2(0.04, 0.36), Vector2(0.28, 0.32), Vector2(0.30, 0.50), Vector2(0.04, 0.72)], c)
			# Receiver
			_rect(r, 0.28, 0.28, 0.26, 0.22, c)
			# Long barrel + lower tube
			_rect(r, 0.54, 0.29, 0.42, 0.09, c)
			_rect(r, 0.54, 0.40, 0.34, 0.08, hi)
			# Ribbed pump
			_rect(r, 0.60, 0.38, 0.18, 0.14, c)
			_rect(r, 0.64, 0.40, 0.02, 0.10, dark)
			_rect(r, 0.69, 0.40, 0.02, 0.10, dark)
			_rect(r, 0.74, 0.40, 0.02, 0.10, dark)
			# Grip
			_poly(r, [Vector2(0.30, 0.50), Vector2(0.38, 0.50), Vector2(0.32, 0.76), Vector2(0.24, 0.72)], c)

		"judge":
			var r: Rect2 = _fit_box(2.9)
			# Tactical stock
			_poly(r, [Vector2(0.05, 0.28), Vector2(0.25, 0.28), Vector2(0.25, 0.46), Vector2(0.05, 0.58)], c)
			_rect(r, 0.08, 0.38, 0.12, 0.08, dark)
			# Heavy receiver + wide shrouded barrel
			_rect(r, 0.24, 0.24, 0.44, 0.24, c)
			_rect(r, 0.68, 0.27, 0.26, 0.17, c)
			_rect(r, 0.71, 0.31, 0.05, 0.04, dark)
			_rect(r, 0.78, 0.31, 0.05, 0.04, dark)
			# Signature drum mag
			draw_circle(r.position + Vector2(0.55 * r.size.x, 0.66 * r.size.y), r.size.y * 0.22, c)
			draw_circle(r.position + Vector2(0.55 * r.size.x, 0.66 * r.size.y), r.size.y * 0.11, dark)
			# Grip
			_poly(r, [Vector2(0.30, 0.48), Vector2(0.38, 0.48), Vector2(0.34, 0.80), Vector2(0.26, 0.78)], c)

		# === RIFLES ===
		"bulldog":
			var r: Rect2 = _fit_box(2.85)
			# Iconic bullpup chassis (compact body, rear magazine!)
			_poly(r, [Vector2(0.10, 0.30), Vector2(0.76, 0.30), Vector2(0.76, 0.52), Vector2(0.10, 0.54)], c)
			# Elevated carry rail + reflex sight
			_rect(r, 0.24, 0.20, 0.34, 0.06, c)
			_rect(r, 0.26, 0.26, 0.06, 0.04, c)
			_rect(r, 0.48, 0.26, 0.06, 0.04, c)
			_rect(r, 0.36, 0.12, 0.12, 0.08, hi)
			# Barrel
			_rect(r, 0.76, 0.34, 0.17, 0.08, c)
			# Rear bullpup magazine
			_poly(r, [Vector2(0.19, 0.52), Vector2(0.27, 0.52), Vector2(0.24, 0.86), Vector2(0.16, 0.84)], c)
			# Center pistol grip & front grip
			_poly(r, [Vector2(0.42, 0.52), Vector2(0.50, 0.52), Vector2(0.47, 0.82), Vector2(0.39, 0.80)], c)
			_poly(r, [Vector2(0.64, 0.52), Vector2(0.70, 0.52), Vector2(0.72, 0.72), Vector2(0.66, 0.72)], hi)
			_rect(r, 0.16, 0.36, 0.48, 0.05, dark)

		"guardian":
			var r: Rect2 = _fit_box(3.7)
			# Skeleton stock
			_poly(r, [Vector2(0.04, 0.30), Vector2(0.24, 0.30), Vector2(0.24, 0.44), Vector2(0.04, 0.60)], c)
			_rect(r, 0.08, 0.39, 0.11, 0.07, dark)
			# Receiver + compact optic
			_rect(r, 0.24, 0.28, 0.38, 0.20, c)
			_rect(r, 0.36, 0.16, 0.10, 0.12, hi)
			# Long DMR barrel + compensator
			_rect(r, 0.62, 0.32, 0.29, 0.07, c)
			_rect(r, 0.91, 0.29, 0.06, 0.12, c)
			_rect(r, 0.62, 0.40, 0.14, 0.06, hi)
			# Short DMR mag + grip
			_poly(r, [Vector2(0.32, 0.48), Vector2(0.38, 0.48), Vector2(0.35, 0.78), Vector2(0.28, 0.76)], c)
			_rect(r, 0.48, 0.48, 0.06, 0.24, c)
			_rect(r, 0.28, 0.33, 0.22, 0.04, dark)

		"phantom":
			var r: Rect2 = _fit_box(3.35)
			# Crane stock
			_rect(r, 0.04, 0.28, 0.14, 0.24, c)
			_rect(r, 0.18, 0.33, 0.08, 0.09, hi)
			# Sleek receiver + continuous rail + optic
			_rect(r, 0.26, 0.28, 0.39, 0.20, c)
			_rect(r, 0.37, 0.16, 0.11, 0.12, hi)
			_rect(r, 0.40, 0.19, 0.05, 0.06, dark)
			# Integrated long thick suppressor
			_rect(r, 0.65, 0.30, 0.30, 0.12, c)
			_rect(r, 0.74, 0.30, 0.02, 0.12, dark)
			_rect(r, 0.90, 0.30, 0.02, 0.12, dark)
			# Grip, angled foregrip, straight sleek mag
			_poly(r, [Vector2(0.30, 0.48), Vector2(0.37, 0.48), Vector2(0.34, 0.80), Vector2(0.27, 0.78)], c)
			_poly(r, [Vector2(0.47, 0.48), Vector2(0.54, 0.48), Vector2(0.56, 0.84), Vector2(0.49, 0.84)], c)
			_poly(r, [Vector2(0.58, 0.48), Vector2(0.66, 0.48), Vector2(0.63, 0.56), Vector2(0.57, 0.54)], hi)
			_rect(r, 0.29, 0.33, 0.32, 0.04, dark)

		"vandal":
			var r: Rect2 = _fit_box(3.3)
			# Iconic angular AK-style silhouette!
			_poly(r, [Vector2(0.04, 0.31), Vector2(0.24, 0.30), Vector2(0.24, 0.46), Vector2(0.04, 0.62)], c)
			_rect(r, 0.08, 0.40, 0.10, 0.08, dark)
			# Angular receiver + dust cover
			_poly(r, [Vector2(0.24, 0.25), Vector2(0.54, 0.25), Vector2(0.70, 0.29), Vector2(0.70, 0.47), Vector2(0.24, 0.47)], c)
			# Barrel + angled front sight tower + muzzle brake
			_rect(r, 0.70, 0.33, 0.20, 0.07, c)
			_poly(r, [Vector2(0.84, 0.20), Vector2(0.88, 0.20), Vector2(0.87, 0.33), Vector2(0.82, 0.33)], c)
			_rect(r, 0.90, 0.30, 0.06, 0.12, c)
			# Signature curved banana magazine!
			_poly(r, [Vector2(0.48, 0.47), Vector2(0.56, 0.47), Vector2(0.59, 0.66), Vector2(0.65, 0.85), Vector2(0.57, 0.88), Vector2(0.50, 0.68)], c)
			# Pistol grip
			_poly(r, [Vector2(0.28, 0.47), Vector2(0.36, 0.47), Vector2(0.32, 0.80), Vector2(0.24, 0.77)], c)
			# Receiver accent slit
			_rect(r, 0.28, 0.32, 0.28, 0.04, dark)
			_rect(r, 0.58, 0.33, 0.09, 0.05, dark)

		# === SNIPER RIFLES ===
		"marshal":
			var r: Rect2 = _fit_box(3.85)
			# Slim stock
			_poly(r, [Vector2(0.04, 0.38), Vector2(0.25, 0.35), Vector2(0.25, 0.50), Vector2(0.04, 0.66)], c)
			# Sleek receiver + slender long barrel + tube mag
			_rect(r, 0.25, 0.33, 0.26, 0.16, c)
			_rect(r, 0.51, 0.34, 0.44, 0.06, c)
			_rect(r, 0.51, 0.42, 0.30, 0.05, hi)
			# Lever loop!
			_line_n(r, Vector2(0.29, 0.49), Vector2(0.29, 0.64), c, 2.0)
			_line_n(r, Vector2(0.29, 0.64), Vector2(0.39, 0.58), c, 2.0)
			_line_n(r, Vector2(0.39, 0.58), Vector2(0.37, 0.49), c, 2.0)
			# Scope
			_rect(r, 0.31, 0.25, 0.04, 0.08, c)
			_rect(r, 0.44, 0.25, 0.04, 0.08, c)
			_poly(r, [Vector2(0.24, 0.15), Vector2(0.56, 0.15), Vector2(0.59, 0.12), Vector2(0.59, 0.26), Vector2(0.56, 0.23), Vector2(0.24, 0.23)], c)

		"outlaw":
			var r: Rect2 = _fit_box(3.55)
			# Skeleton stock
			_poly(r, [Vector2(0.04, 0.30), Vector2(0.24, 0.30), Vector2(0.24, 0.46), Vector2(0.04, 0.62)], c)
			_rect(r, 0.08, 0.40, 0.10, 0.07, dark)
			# Wide break-action receiver + twin heavy barrels
			_rect(r, 0.24, 0.28, 0.30, 0.22, c)
			_rect(r, 0.54, 0.29, 0.39, 0.10, c)
			_rect(r, 0.54, 0.41, 0.39, 0.08, hi)
			_rect(r, 0.87, 0.28, 0.05, 0.22, c)
			# Scope
			_rect(r, 0.30, 0.20, 0.04, 0.08, c)
			_rect(r, 0.44, 0.20, 0.04, 0.08, c)
			_poly(r, [Vector2(0.22, 0.12), Vector2(0.55, 0.12), Vector2(0.59, 0.09), Vector2(0.59, 0.24), Vector2(0.55, 0.21), Vector2(0.22, 0.21)], c)
			_poly(r, [Vector2(0.26, 0.50), Vector2(0.34, 0.50), Vector2(0.30, 0.80), Vector2(0.22, 0.78)], c)

		"operator":
			var r: Rect2 = _fit_box(3.9)
			# Heavy sniper stock with cheek rest
			_poly(r, [Vector2(0.03, 0.28), Vector2(0.25, 0.28), Vector2(0.25, 0.50), Vector2(0.03, 0.62)], c)
			_rect(r, 0.08, 0.39, 0.11, 0.09, dark)
			# Massive receiver + long barrel + giant 2-chamber brake
			_rect(r, 0.25, 0.28, 0.36, 0.22, c)
			_rect(r, 0.61, 0.33, 0.28, 0.08, c)
			_rect(r, 0.89, 0.29, 0.09, 0.16, c)
			_rect(r, 0.92, 0.32, 0.03, 0.10, dark)
			# Oversized dual-zoom scope
			_rect(r, 0.31, 0.21, 0.04, 0.07, c)
			_rect(r, 0.47, 0.21, 0.04, 0.07, c)
			_poly(r, [Vector2(0.22, 0.10), Vector2(0.56, 0.10), Vector2(0.62, 0.06), Vector2(0.62, 0.24), Vector2(0.56, 0.20), Vector2(0.22, 0.20)], c)
			# Folded bipod legs + heavy box mag + grip
			_line_n(r, Vector2(0.58, 0.48), Vector2(0.75, 0.46), hi, 2.0)
			_rect(r, 0.44, 0.50, 0.11, 0.26, c)
			_poly(r, [Vector2(0.28, 0.50), Vector2(0.35, 0.50), Vector2(0.31, 0.80), Vector2(0.24, 0.78)], c)
			_rect(r, 0.29, 0.34, 0.26, 0.04, dark)

		# === MACHINE GUNS ===
		"ares":
			var r: Rect2 = _fit_box(3.25)
			_poly(r, [Vector2(0.04, 0.28), Vector2(0.23, 0.28), Vector2(0.23, 0.48), Vector2(0.04, 0.60)], c)
			_rect(r, 0.08, 0.39, 0.10, 0.08, dark)
			_rect(r, 0.23, 0.26, 0.44, 0.24, c)
			_rect(r, 0.67, 0.32, 0.26, 0.10, c)
			_rect(r, 0.90, 0.29, 0.05, 0.16, c)
			# Heavy box mag
			_rect(r, 0.46, 0.50, 0.14, 0.28, c)
			_rect(r, 0.49, 0.55, 0.08, 0.05, dark)
			_poly(r, [Vector2(0.28, 0.50), Vector2(0.36, 0.50), Vector2(0.32, 0.80), Vector2(0.24, 0.78)], c)
			_rect(r, 0.34, 0.16, 0.12, 0.10, hi)

		"odin":
			var r: Rect2 = _fit_box(3.2)
			_poly(r, [Vector2(0.03, 0.26), Vector2(0.22, 0.26), Vector2(0.22, 0.50), Vector2(0.03, 0.64)], c)
			_rect(r, 0.07, 0.39, 0.10, 0.09, dark)
			# Extra chunky armored chassis
			_rect(r, 0.22, 0.22, 0.47, 0.30, c)
			_rect(r, 0.69, 0.28, 0.22, 0.16, c)
			_rect(r, 0.90, 0.25, 0.07, 0.22, c)
			# Massive ammo drum box
			_rect(r, 0.43, 0.52, 0.18, 0.32, c)
			_rect(r, 0.46, 0.58, 0.12, 0.06, dark)
			_rect(r, 0.46, 0.69, 0.12, 0.05, dark)
			_poly(r, [Vector2(0.26, 0.52), Vector2(0.35, 0.52), Vector2(0.31, 0.84), Vector2(0.22, 0.82)], c)
			_rect(r, 0.34, 0.12, 0.14, 0.10, hi)
			_rect(r, 0.26, 0.30, 0.36, 0.05, dark)

		"knife":
			var r: Rect2 = _fit_box(3.4)
			# Handle (right side, matching Valorant right-edge loadout facing left)
			_poly(r, [
				Vector2(0.60, 0.36),
				Vector2(0.92, 0.38),
				Vector2(0.95, 0.56),
				Vector2(0.88, 0.68),
				Vector2(0.60, 0.62),
			], hi)
			# Finger guard
			_rect(r, 0.55, 0.28, 0.07, 0.42, c)
			# Serrated tactical blade pointing left
			_poly(r, [
				Vector2(0.05, 0.50),
				Vector2(0.24, 0.32),
				Vector2(0.56, 0.32),
				Vector2(0.56, 0.60),
				Vector2(0.20, 0.60),
			], c)
			# Fuller groove
			_line_n(r, Vector2(0.26, 0.44), Vector2(0.50, 0.44), dark, 1.8)
			# Handle grip notches
			_rect(r, 0.68, 0.43, 0.04, 0.15, dark)
			_rect(r, 0.77, 0.43, 0.04, 0.15, dark)

		_:
			var r: Rect2 = _fit_box(3.0)
			_rect(r, 0.15, 0.34, 0.70, 0.24, c)

func _draw_shield(r: Rect2, heavy: bool, c: Color, dark: Color, acc: Color) -> void:
	# Iconic tactical chevron shield emblem
	var outer: Array = [
		Vector2(0.50, 0.06),
		Vector2(0.88, 0.20),
		Vector2(0.82, 0.60),
		Vector2(0.50, 0.94),
		Vector2(0.18, 0.60),
		Vector2(0.12, 0.20),
	]
	_poly(r, outer, c)
	var inner: Array = [
		Vector2(0.50, 0.16),
		Vector2(0.77, 0.27),
		Vector2(0.72, 0.57),
		Vector2(0.50, 0.83),
		Vector2(0.28, 0.57),
		Vector2(0.23, 0.27),
	]
	_poly(r, inner, dark)
	if heavy:
		# Full filled twin armored plates
		_poly(r, [Vector2(0.50, 0.24), Vector2(0.69, 0.32), Vector2(0.65, 0.55), Vector2(0.50, 0.74), Vector2(0.35, 0.55), Vector2(0.31, 0.32)], c)
		_line_n(r, Vector2(0.50, 0.20), Vector2(0.50, 0.78), dark, 2.4)
		_line_n(r, Vector2(0.30, 0.44), Vector2(0.70, 0.44), acc if acc != c else dark, 2.0)
	else:
		# Half-filled diagonal plate for Light Shields (+25)
		_poly(r, [Vector2(0.50, 0.24), Vector2(0.50, 0.74), Vector2(0.35, 0.55), Vector2(0.31, 0.32)], c)
		_line_n(r, Vector2(0.50, 0.22), Vector2(0.50, 0.76), c, 1.8)

func _draw_smoke(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	var ctr: Vector2 = r.position + r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y)
	draw_circle(ctr + Vector2(-rad * 0.16, rad * 0.08), rad * 0.20, hi)
	draw_circle(ctr + Vector2(rad * 0.16, rad * 0.08), rad * 0.20, hi)
	draw_circle(ctr + Vector2(0.0, -rad * 0.08), rad * 0.26, c)
	draw_circle(ctr + Vector2(0.0, rad * 0.10), rad * 0.22, c)
	draw_circle(ctr, rad * 0.09, dark)
	draw_arc(ctr, rad * 0.38, -PI * 0.85, -PI * 0.15, 16, hi, 2.0, true)
	draw_arc(ctr, rad * 0.38, PI * 0.15, PI * 0.85, 16, hi, 2.0, true)

func _draw_flash(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	# Radiant 8-point starburst flashbang icon
	var ctr: Vector2 = r.position + r.size * 0.5
	var outer: float = minf(r.size.x, r.size.y) * 0.44
	var mid: float = outer * 0.62
	var inner: float = outer * 0.24
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(16):
		var ang: float = float(i) * TAU / 16.0 - PI * 0.5
		var rad: float = inner
		if i % 4 == 0:
			rad = outer
		elif i % 2 == 0:
			rad = mid
		pts.append(ctr + Vector2(cos(ang), sin(ang)) * rad)
	draw_colored_polygon(pts, c)
	draw_circle(ctr, inner * 0.85, dark)
	draw_circle(ctr, inner * 0.38, hi)

func _draw_disrupt(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	# Concentric hazard hex + crackling disruption ring
	var ctr: Vector2 = r.position + r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y) * 0.36
	var hex: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0 - PI * 0.5
		hex.append(ctr + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(hex, hi)
	var inner: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0 - PI * 0.5
		inner.append(ctr + Vector2(cos(a), sin(a)) * rad * 0.62)
	draw_colored_polygon(inner, dark)
	# Lightning bolt inside
	_poly(r, [Vector2(0.54, 0.24), Vector2(0.38, 0.54), Vector2(0.50, 0.54), Vector2(0.45, 0.78), Vector2(0.64, 0.46), Vector2(0.51, 0.46)], c)

func _draw_molly(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	# Phoenix-style flame burst over fiery pool
	_poly(r, [
		Vector2(0.50, 0.08), Vector2(0.64, 0.28), Vector2(0.76, 0.40),
		Vector2(0.78, 0.62), Vector2(0.64, 0.78), Vector2(0.50, 0.80),
		Vector2(0.36, 0.78), Vector2(0.22, 0.62), Vector2(0.24, 0.40),
		Vector2(0.36, 0.28),
	], c)
	_poly(r, [
		Vector2(0.50, 0.30), Vector2(0.62, 0.50), Vector2(0.60, 0.68),
		Vector2(0.50, 0.74), Vector2(0.40, 0.68), Vector2(0.38, 0.50),
	], dark)
	_poly(r, [
		Vector2(0.50, 0.44), Vector2(0.57, 0.58), Vector2(0.50, 0.70), Vector2(0.43, 0.58),
	], hi)
	_rect(r, 0.14, 0.82, 0.72, 0.08, hi)

func _draw_heal(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	# Sage-style glowing orb with crisp cross emblem
	var ctr: Vector2 = r.position + r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y) * 0.38
	draw_arc(ctr, rad, 0.0, TAU, 24, hi, 2.2, true)
	draw_circle(ctr, rad * 0.76, c)
	draw_circle(ctr, rad * 0.56, dark)
	_rect(r, 0.43, 0.30, 0.14, 0.40, c)
	_rect(r, 0.30, 0.43, 0.40, 0.14, c)
