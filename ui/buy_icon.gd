class_name BuyIcon
extends Control

# Draws crisp Valorant-style side-profile vector silhouettes for every weapon,
# shield tier, and utility ability using normalized coordinates with adaptive
# stroke scaling so icons stay razor-sharp at both 24px badges and 120px cards.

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

func _stroke(r: Rect2, base: float = 1.0) -> float:
	var ref_sz: float = minf(r.size.x, r.size.y)
	return clampf(ref_sz / 30.0, 0.75, 2.2) * base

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

func _polyline_n(parent_rect: Rect2, pts: Array, col: Color, width: float = 1.4, closed: bool = false) -> void:
	var out: PackedVector2Array = PackedVector2Array()
	var count: int = pts.size() + (1 if closed else 0)
	out.resize(count)
	for i: int in range(pts.size()):
		var p: Vector2 = pts[i] as Vector2
		out[i] = Vector2(
			parent_rect.position.x + p.x * parent_rect.size.x,
			parent_rect.position.y + p.y * parent_rect.size.y
		)
	if closed and pts.size() > 0:
		var p0: Vector2 = pts[0] as Vector2
		out[count - 1] = Vector2(
			parent_rect.position.x + p0.x * parent_rect.size.x,
			parent_rect.position.y + p0.y * parent_rect.size.y
		)
	draw_polyline(out, col, width, true)

func _line_n(parent_rect: Rect2, a: Vector2, b: Vector2, col: Color, width: float = 1.4) -> void:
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
	var dark: Color = Color(0.045, 0.068, 0.102, c.a * 0.90)
	var hi: Color = Color(c.r, c.g, c.b, c.a * 0.58)
	var mid: Color = Color(c.r, c.g, c.b, c.a * 0.80)
	var acc: Color = accent_tint if accent_tint.a > 0.01 else c

	match icon_id:
		# === SHIELDS ===
		"shield_light":
			var r: Rect2 = _fit_box(0.86)
			_draw_shield(r, false, c, dark, hi, acc)
		"shield_heavy":
			var r: Rect2 = _fit_box(0.86)
			_draw_shield(r, true, c, dark, hi, acc)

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
			var r: Rect2 = _fit_box(2.15)
			var lw: float = _stroke(r, 1.3)
			# Slide + frame + angled grip
			_poly(r, [
				Vector2(0.18, 0.22), Vector2(0.78, 0.22), Vector2(0.78, 0.40),
				Vector2(0.74, 0.43), Vector2(0.45, 0.43), Vector2(0.41, 0.54),
				Vector2(0.32, 0.84), Vector2(0.17, 0.80), Vector2(0.24, 0.43),
				Vector2(0.17, 0.38),
			], c)
			# Under-rail bevel & muzzle tip
			_rect(r, 0.58, 0.39, 0.16, 0.05, hi)
			_rect(r, 0.78, 0.27, 0.055, 0.075, mid)
			# Slide serrations & ejection port
			_rect(r, 0.42, 0.25, 0.14, 0.06, dark)
			_rect(r, 0.24, 0.25, 0.025, 0.11, dark)
			_rect(r, 0.29, 0.25, 0.025, 0.11, dark)
			_rect(r, 0.34, 0.25, 0.025, 0.11, dark)
			# Front sight post
			_rect(r, 0.72, 0.17, 0.04, 0.05, c)
			# Rear sight
			_rect(r, 0.21, 0.17, 0.05, 0.05, c)
			# Crisp trigger guard & trigger
			_polyline_n(r, [Vector2(0.44, 0.43), Vector2(0.55, 0.43), Vector2(0.54, 0.55), Vector2(0.40, 0.56)], c, lw)
			_line_n(r, Vector2(0.47, 0.44), Vector2(0.44, 0.52), hi, lw * 0.8)
			# Grip baseplate & notch
			_poly(r, [Vector2(0.16, 0.80), Vector2(0.33, 0.84), Vector2(0.31, 0.89), Vector2(0.14, 0.84)], hi)
			_line_n(r, Vector2(0.27, 0.50), Vector2(0.22, 0.74), dark, lw * 0.9)

		"shorty":
			var r: Rect2 = _fit_box(2.55)
			var lw: float = _stroke(r, 1.2)
			# Curved sawed-off grip
			_poly(r, [
				Vector2(0.10, 0.54), Vector2(0.22, 0.34), Vector2(0.36, 0.32),
				Vector2(0.34, 0.52), Vector2(0.20, 0.84), Vector2(0.08, 0.76),
			], mid)
			_line_n(r, Vector2(0.22, 0.50), Vector2(0.14, 0.72), dark, lw)
			# Break-action receiver
			_rect(r, 0.32, 0.28, 0.17, 0.24, c)
			# Heavy twin barrels
			_rect(r, 0.48, 0.26, 0.42, 0.13, c)
			_rect(r, 0.48, 0.41, 0.39, 0.085, hi)
			# Break seam & muzzle band
			_rect(r, 0.46, 0.28, 0.025, 0.22, dark)
			_rect(r, 0.85, 0.26, 0.055, 0.23, c)
			_rect(r, 0.86, 0.30, 0.03, 0.06, dark)
			# Top bead sight & trigger guard
			_rect(r, 0.84, 0.21, 0.035, 0.05, c)
			_polyline_n(r, [Vector2(0.35, 0.52), Vector2(0.45, 0.52), Vector2(0.43, 0.62), Vector2(0.33, 0.62)], c, lw)

		"frenzy":
			var r: Rect2 = _fit_box(2.05)
			var lw: float = _stroke(r, 1.2)
			# Compact machine pistol receiver
			_poly(r, [
				Vector2(0.17, 0.20), Vector2(0.76, 0.20), Vector2(0.76, 0.42),
				Vector2(0.64, 0.44), Vector2(0.40, 0.44), Vector2(0.33, 0.82),
				Vector2(0.19, 0.79), Vector2(0.25, 0.44), Vector2(0.17, 0.38),
			], c)
			# Extended front magazine with floorplate
			_poly(r, [Vector2(0.55, 0.44), Vector2(0.65, 0.44), Vector2(0.61, 0.86), Vector2(0.51, 0.86)], c)
			_rect(r, 0.50, 0.84, 0.13, 0.05, hi)
			_line_n(r, Vector2(0.58, 0.48), Vector2(0.55, 0.79), dark, lw * 0.8)
			# Vent cuts & slide rail
			_rect(r, 0.24, 0.26, 0.42, 0.05, dark)
			_rect(r, 0.68, 0.31, 0.05, 0.06, dark)
			# Stubby compensator barrel
			_rect(r, 0.76, 0.26, 0.11, 0.09, mid)
			_rect(r, 0.81, 0.26, 0.025, 0.09, dark)
			# Top reflex lip
			_rect(r, 0.21, 0.14, 0.08, 0.06, hi)
			_rect(r, 0.70, 0.15, 0.04, 0.05, c)
			# Trigger guard
			_polyline_n(r, [Vector2(0.39, 0.44), Vector2(0.52, 0.44), Vector2(0.50, 0.55), Vector2(0.37, 0.56)], c, lw)

		"ghost":
			var r: Rect2 = _fit_box(2.9)
			var lw: float = _stroke(r, 1.2)
			# Sleek silenced sidearm frame
			_poly(r, [
				Vector2(0.08, 0.24), Vector2(0.54, 0.24), Vector2(0.54, 0.42),
				Vector2(0.31, 0.43), Vector2(0.24, 0.84), Vector2(0.11, 0.80),
				Vector2(0.17, 0.44), Vector2(0.08, 0.39),
			], c)
			# Slide bevel & serrations
			_rect(r, 0.15, 0.28, 0.32, 0.045, dark)
			_rect(r, 0.14, 0.24, 0.022, 0.13, dark)
			_rect(r, 0.19, 0.24, 0.022, 0.13, dark)
			# Sights
			_rect(r, 0.10, 0.18, 0.05, 0.06, c)
			_rect(r, 0.49, 0.18, 0.035, 0.06, c)
			# Signature long sleek suppressor with collar seams
			_rect(r, 0.54, 0.26, 0.39, 0.115, c)
			_rect(r, 0.59, 0.26, 0.025, 0.115, dark)
			_rect(r, 0.86, 0.26, 0.025, 0.115, dark)
			_rect(r, 0.65, 0.30, 0.16, 0.025, hi)
			# Trigger guard & grip accent
			_polyline_n(r, [Vector2(0.31, 0.43), Vector2(0.41, 0.43), Vector2(0.39, 0.55), Vector2(0.28, 0.55)], c, lw)
			_line_n(r, Vector2(0.19, 0.50), Vector2(0.15, 0.74), dark, lw * 0.85)

		"sheriff":
			var r: Rect2 = _fit_box(2.4)
			var lw: float = _stroke(r, 1.2)
			# Swept revolver grip
			_poly(r, [
				Vector2(0.17, 0.48), Vector2(0.31, 0.42), Vector2(0.33, 0.56),
				Vector2(0.22, 0.87), Vector2(0.10, 0.82), Vector2(0.15, 0.56),
			], c)
			_line_n(r, Vector2(0.22, 0.55), Vector2(0.16, 0.78), dark, lw * 0.9)
			# Heavy revolver frame & vented barrel underlug
			_poly(r, [
				Vector2(0.26, 0.22), Vector2(0.56, 0.22), Vector2(0.56, 0.49), Vector2(0.26, 0.49),
			], c)
			_rect(r, 0.55, 0.22, 0.35, 0.135, c)
			_rect(r, 0.55, 0.365, 0.31, 0.075, hi)
			_rect(r, 0.62, 0.27, 0.16, 0.035, dark)
			# Front sight ramp & muzzle crown
			_poly(r, [Vector2(0.83, 0.22), Vector2(0.88, 0.16), Vector2(0.90, 0.22)], c)
			_rect(r, 0.90, 0.25, 0.035, 0.08, mid)
			# Fluted cylinder cutout
			_rect(r, 0.34, 0.27, 0.16, 0.17, dark)
			_rect(r, 0.36, 0.29, 0.12, 0.13, c)
			_rect(r, 0.38, 0.32, 0.08, 0.025, dark)
			_rect(r, 0.38, 0.37, 0.08, 0.025, dark)
			# Hammer spur & trigger guard
			_poly(r, [Vector2(0.24, 0.23), Vector2(0.28, 0.13), Vector2(0.32, 0.22)], c)
			_polyline_n(r, [Vector2(0.34, 0.49), Vector2(0.45, 0.49), Vector2(0.44, 0.61), Vector2(0.32, 0.61)], c, lw)

		# === SMGs ===
		"stinger":
			var r: Rect2 = _fit_box(2.65)
			var lw: float = _stroke(r, 1.35)
			# Wire skeleton stock
			_line_n(r, Vector2(0.05, 0.29), Vector2(0.26, 0.29), c, lw * 1.4)
			_line_n(r, Vector2(0.05, 0.27), Vector2(0.05, 0.56), c, lw * 1.7)
			_line_n(r, Vector2(0.05, 0.52), Vector2(0.26, 0.41), c, lw * 1.0)
			# Compact receiver + upper rail + optic
			_rect(r, 0.25, 0.23, 0.44, 0.24, c)
			_rect(r, 0.39, 0.13, 0.14, 0.10, mid)
			_rect(r, 0.42, 0.16, 0.08, 0.05, dark)
			_rect(r, 0.31, 0.29, 0.24, 0.05, dark)
			# Handguard vents & stubby barrel
			_rect(r, 0.60, 0.29, 0.04, 0.11, dark)
			_rect(r, 0.69, 0.29, 0.22, 0.085, c)
			_rect(r, 0.89, 0.26, 0.045, 0.13, hi)
			# Grip & slim forward-swept mag
			_poly(r, [Vector2(0.33, 0.47), Vector2(0.42, 0.47), Vector2(0.38, 0.81), Vector2(0.29, 0.79)], c)
			_poly(r, [Vector2(0.55, 0.47), Vector2(0.62, 0.47), Vector2(0.66, 0.87), Vector2(0.59, 0.88)], c)
			_line_n(r, Vector2(0.59, 0.52), Vector2(0.62, 0.82), dark, lw * 0.7)

		"spectre":
			var r: Rect2 = _fit_box(2.95)
			var lw: float = _stroke(r, 1.35)
			# Folding skeleton stock
			_line_n(r, Vector2(0.05, 0.28), Vector2(0.24, 0.28), c, lw * 1.6)
			_line_n(r, Vector2(0.05, 0.26), Vector2(0.05, 0.58), c, lw * 1.9)
			_line_n(r, Vector2(0.05, 0.54), Vector2(0.24, 0.41), c, lw * 1.15)
			# Sleek SMG receiver + red-dot optic
			_rect(r, 0.23, 0.24, 0.40, 0.23, c)
			_rect(r, 0.36, 0.13, 0.13, 0.11, mid)
			_rect(r, 0.39, 0.16, 0.07, 0.055, dark)
			_rect(r, 0.29, 0.30, 0.25, 0.05, dark)
			# Signature thick SMG suppressor
			_rect(r, 0.63, 0.27, 0.31, 0.135, c)
			_rect(r, 0.69, 0.27, 0.025, 0.135, dark)
			_rect(r, 0.85, 0.27, 0.025, 0.135, dark)
			# Grip, curved mag, vertical foregrip
			_poly(r, [Vector2(0.30, 0.47), Vector2(0.38, 0.47), Vector2(0.35, 0.79), Vector2(0.27, 0.77)], c)
			_poly(r, [Vector2(0.47, 0.47), Vector2(0.535, 0.47), Vector2(0.58, 0.87), Vector2(0.515, 0.88)], c)
			_rect(r, 0.595, 0.47, 0.05, 0.21, hi)

		# === SHOTGUNS ===
		"bucky":
			var r: Rect2 = _fit_box(3.45)
			# Classic sloped shotgun stock with buttpad
			_poly(r, [Vector2(0.03, 0.36), Vector2(0.27, 0.31), Vector2(0.29, 0.50), Vector2(0.03, 0.73)], c)
			_rect(r, 0.02, 0.36, 0.03, 0.37, hi)
			# Receiver + ejection port
			_rect(r, 0.27, 0.27, 0.27, 0.22, c)
			_rect(r, 0.37, 0.31, 0.12, 0.06, dark)
			# Long barrel + bead sight + mag tube
			_rect(r, 0.54, 0.285, 0.42, 0.085, c)
			_rect(r, 0.92, 0.23, 0.03, 0.055, c)
			_rect(r, 0.54, 0.395, 0.35, 0.075, hi)
			# Ribbed pump forend
			_rect(r, 0.60, 0.375, 0.19, 0.145, c)
			_rect(r, 0.64, 0.395, 0.022, 0.105, dark)
			_rect(r, 0.69, 0.395, 0.022, 0.105, dark)
			_rect(r, 0.74, 0.395, 0.022, 0.105, dark)
			# Angled grip
			_poly(r, [Vector2(0.29, 0.49), Vector2(0.37, 0.49), Vector2(0.31, 0.77), Vector2(0.23, 0.73)], c)

		"judge":
			var r: Rect2 = _fit_box(2.95)
			# Heavy tactical stock with cutout
			_poly(r, [Vector2(0.04, 0.27), Vector2(0.25, 0.27), Vector2(0.25, 0.47), Vector2(0.04, 0.60)], c)
			_rect(r, 0.08, 0.37, 0.11, 0.08, dark)
			# Chunky receiver + top rail + optic
			_rect(r, 0.24, 0.23, 0.44, 0.25, c)
			_rect(r, 0.36, 0.14, 0.11, 0.09, mid)
			_rect(r, 0.30, 0.29, 0.22, 0.05, dark)
			# Wide shrouded vented barrel
			_rect(r, 0.68, 0.26, 0.27, 0.17, c)
			_rect(r, 0.71, 0.30, 0.045, 0.045, dark)
			_rect(r, 0.78, 0.30, 0.045, 0.045, dark)
			_rect(r, 0.85, 0.30, 0.045, 0.045, dark)
			# Signature drum magazine
			var drum_c: Vector2 = r.position + Vector2(0.55 * r.size.x, 0.66 * r.size.y)
			draw_circle(drum_c, r.size.y * 0.23, c)
			draw_circle(drum_c, r.size.y * 0.13, dark)
			draw_circle(drum_c, r.size.y * 0.055, hi)
			# Pistol grip + front stub grip
			_poly(r, [Vector2(0.29, 0.48), Vector2(0.37, 0.48), Vector2(0.33, 0.81), Vector2(0.25, 0.79)], c)
			_rect(r, 0.71, 0.43, 0.05, 0.18, hi)

		# === RIFLES ===
		"bulldog":
			var r: Rect2 = _fit_box(2.9)
			# Iconic bullpup chassis (compact rear-mag silhouette)
			_poly(r, [
				Vector2(0.08, 0.29), Vector2(0.77, 0.29), Vector2(0.77, 0.51),
				Vector2(0.54, 0.52), Vector2(0.08, 0.55),
			], c)
			_rect(r, 0.07, 0.29, 0.03, 0.26, hi)
			# Elevated carry rail + reflex sight
			_rect(r, 0.23, 0.19, 0.36, 0.055, c)
			_rect(r, 0.25, 0.245, 0.055, 0.05, c)
			_rect(r, 0.50, 0.245, 0.055, 0.05, c)
			_rect(r, 0.36, 0.105, 0.13, 0.085, mid)
			_rect(r, 0.39, 0.13, 0.07, 0.04, dark)
			# Barrel + muzzle brake
			_rect(r, 0.77, 0.335, 0.15, 0.075, c)
			_rect(r, 0.90, 0.31, 0.05, 0.125, mid)
			# Rear bullpup magazine + center grip + front grip
			_poly(r, [Vector2(0.18, 0.52), Vector2(0.265, 0.52), Vector2(0.23, 0.87), Vector2(0.15, 0.85)], c)
			_poly(r, [Vector2(0.41, 0.52), Vector2(0.49, 0.52), Vector2(0.46, 0.83), Vector2(0.38, 0.81)], c)
			_poly(r, [Vector2(0.64, 0.51), Vector2(0.70, 0.51), Vector2(0.72, 0.72), Vector2(0.66, 0.72)], hi)
			_rect(r, 0.15, 0.36, 0.49, 0.048, dark)

		"guardian":
			var r: Rect2 = _fit_box(3.75)
			# Precision skeleton stock
			_poly(r, [Vector2(0.03, 0.29), Vector2(0.24, 0.29), Vector2(0.24, 0.44), Vector2(0.03, 0.61)], c)
			_rect(r, 0.07, 0.38, 0.11, 0.075, dark)
			# Sleek DMR receiver + compact scope
			_rect(r, 0.24, 0.27, 0.39, 0.20, c)
			_rect(r, 0.34, 0.15, 0.14, 0.12, mid)
			_rect(r, 0.37, 0.18, 0.08, 0.06, dark)
			_rect(r, 0.28, 0.32, 0.24, 0.045, dark)
			# Long DMR barrel + stepped compensator
			_rect(r, 0.63, 0.315, 0.27, 0.07, c)
			_rect(r, 0.90, 0.285, 0.07, 0.13, c)
			_rect(r, 0.925, 0.31, 0.025, 0.08, dark)
			_rect(r, 0.63, 0.395, 0.15, 0.055, hi)
			# Grip + straight short DMR magazine
			_poly(r, [Vector2(0.31, 0.47), Vector2(0.375, 0.47), Vector2(0.34, 0.79), Vector2(0.275, 0.77)], c)
			_rect(r, 0.48, 0.47, 0.065, 0.24, c)

		"phantom":
			var r: Rect2 = _fit_box(3.4)
			# Crane tactical stock
			_poly(r, [Vector2(0.03, 0.27), Vector2(0.18, 0.27), Vector2(0.18, 0.52), Vector2(0.03, 0.54)], c)
			_rect(r, 0.18, 0.32, 0.08, 0.09, mid)
			# Sleek carbine receiver + continuous top rail + holo optic
			_rect(r, 0.26, 0.27, 0.39, 0.20, c)
			_rect(r, 0.37, 0.15, 0.12, 0.12, mid)
			_rect(r, 0.40, 0.18, 0.06, 0.06, dark)
			_rect(r, 0.29, 0.32, 0.31, 0.045, dark)
			# Integrated long thick suppressor with seam rings
			_rect(r, 0.65, 0.29, 0.31, 0.125, c)
			_rect(r, 0.74, 0.29, 0.022, 0.125, dark)
			_rect(r, 0.90, 0.29, 0.022, 0.125, dark)
			# Grip, straight sleek mag, angled foregrip
			_poly(r, [Vector2(0.30, 0.47), Vector2(0.37, 0.47), Vector2(0.335, 0.81), Vector2(0.265, 0.79)], c)
			_poly(r, [Vector2(0.465, 0.47), Vector2(0.535, 0.47), Vector2(0.56, 0.85), Vector2(0.485, 0.85)], c)
			_poly(r, [Vector2(0.58, 0.47), Vector2(0.67, 0.47), Vector2(0.64, 0.56), Vector2(0.565, 0.54)], hi)

		"vandal":
			var r: Rect2 = _fit_box(3.35)
			# Iconic angular AK-inspired silhouette
			_poly(r, [Vector2(0.03, 0.30), Vector2(0.24, 0.29), Vector2(0.24, 0.46), Vector2(0.03, 0.63)], c)
			_rect(r, 0.075, 0.39, 0.105, 0.08, dark)
			# Angular receiver + gas tube slant
			_poly(r, [
				Vector2(0.24, 0.24), Vector2(0.55, 0.24), Vector2(0.71, 0.285),
				Vector2(0.71, 0.465), Vector2(0.24, 0.465),
			], c)
			# Barrel + angled front sight tower + slant muzzle brake
			_rect(r, 0.71, 0.325, 0.19, 0.07, c)
			_poly(r, [Vector2(0.83, 0.18), Vector2(0.88, 0.18), Vector2(0.87, 0.325), Vector2(0.81, 0.325)], c)
			_poly(r, [Vector2(0.90, 0.29), Vector2(0.97, 0.28), Vector2(0.955, 0.42), Vector2(0.90, 0.42)], c)
			# Unmistakable curved banana magazine
			_poly(r, [
				Vector2(0.475, 0.465), Vector2(0.555, 0.465), Vector2(0.59, 0.67),
				Vector2(0.655, 0.855), Vector2(0.57, 0.89), Vector2(0.495, 0.68),
			], c)
			# Pistol grip
			_poly(r, [Vector2(0.275, 0.465), Vector2(0.355, 0.465), Vector2(0.315, 0.81), Vector2(0.235, 0.78)], c)
			# Receiver dust-cover slit & handguard vents
			_rect(r, 0.28, 0.315, 0.27, 0.042, dark)
			_rect(r, 0.585, 0.325, 0.085, 0.052, dark)

		# === SNIPER RIFLES ===
		"marshal":
			var r: Rect2 = _fit_box(3.9)
			var lw: float = _stroke(r, 1.25)
			# Slim contoured rifle stock
			_poly(r, [Vector2(0.03, 0.38), Vector2(0.25, 0.34), Vector2(0.25, 0.50), Vector2(0.03, 0.67)], c)
			# Sleek receiver + slender barrel + tube mag
			_rect(r, 0.25, 0.325, 0.26, 0.165, c)
			_rect(r, 0.51, 0.335, 0.45, 0.06, c)
			_rect(r, 0.51, 0.415, 0.31, 0.05, hi)
			# Iconic lever-action loop
			_polyline_n(r, [Vector2(0.29, 0.49), Vector2(0.29, 0.65), Vector2(0.40, 0.59), Vector2(0.375, 0.49)], c, lw)
			# Scope mounts + precision scope with turrets
			_rect(r, 0.30, 0.245, 0.04, 0.08, c)
			_rect(r, 0.45, 0.245, 0.04, 0.08, c)
			_poly(r, [
				Vector2(0.23, 0.15), Vector2(0.56, 0.15), Vector2(0.60, 0.115),
				Vector2(0.60, 0.265), Vector2(0.56, 0.23), Vector2(0.23, 0.23),
			], c)
			_rect(r, 0.38, 0.11, 0.05, 0.045, mid)

		"outlaw":
			var r: Rect2 = _fit_box(3.6)
			# Skeleton stock with cheek cut
			_poly(r, [Vector2(0.03, 0.29), Vector2(0.24, 0.29), Vector2(0.24, 0.46), Vector2(0.03, 0.63)], c)
			_rect(r, 0.075, 0.39, 0.105, 0.075, dark)
			# Heavy break-action receiver + twin stacked barrels
			_rect(r, 0.24, 0.27, 0.30, 0.23, c)
			_rect(r, 0.36, 0.33, 0.12, 0.045, dark)
			_rect(r, 0.54, 0.28, 0.39, 0.095, c)
			_rect(r, 0.54, 0.40, 0.39, 0.08, hi)
			_rect(r, 0.87, 0.27, 0.055, 0.22, c)
			# Large sniper scope
			_rect(r, 0.30, 0.195, 0.04, 0.075, c)
			_rect(r, 0.45, 0.195, 0.04, 0.075, c)
			_poly(r, [
				Vector2(0.21, 0.11), Vector2(0.55, 0.11), Vector2(0.60, 0.08),
				Vector2(0.60, 0.235), Vector2(0.55, 0.205), Vector2(0.21, 0.205),
			], c)
			_rect(r, 0.37, 0.07, 0.055, 0.045, mid)
			_poly(r, [Vector2(0.26, 0.50), Vector2(0.34, 0.50), Vector2(0.30, 0.81), Vector2(0.22, 0.79)], c)

		"operator":
			var r: Rect2 = _fit_box(3.95)
			var lw: float = _stroke(r, 1.2)
			# Heavy anti-materiel stock with cheek riser
			_poly(r, [Vector2(0.02, 0.27), Vector2(0.25, 0.27), Vector2(0.25, 0.50), Vector2(0.02, 0.62)], c)
			_rect(r, 0.07, 0.38, 0.115, 0.095, dark)
			_rect(r, 0.06, 0.23, 0.12, 0.04, hi)
			# Massive receiver + long barrel + giant 2-chamber muzzle brake
			_rect(r, 0.25, 0.27, 0.36, 0.23, c)
			_rect(r, 0.29, 0.335, 0.25, 0.045, dark)
			_rect(r, 0.61, 0.325, 0.275, 0.08, c)
			_rect(r, 0.885, 0.28, 0.095, 0.17, c)
			_rect(r, 0.915, 0.315, 0.028, 0.10, dark)
			_rect(r, 0.955, 0.315, 0.018, 0.10, dark)
			# Oversized dual-zoom scope + elevation turret
			_rect(r, 0.31, 0.20, 0.04, 0.07, c)
			_rect(r, 0.47, 0.20, 0.04, 0.07, c)
			_poly(r, [
				Vector2(0.21, 0.095), Vector2(0.555, 0.095), Vector2(0.625, 0.055),
				Vector2(0.625, 0.235), Vector2(0.555, 0.195), Vector2(0.21, 0.195),
			], c)
			_rect(r, 0.38, 0.05, 0.055, 0.05, mid)
			# Folded bipod + heavy box mag + grip
			_line_n(r, Vector2(0.58, 0.49), Vector2(0.76, 0.465), hi, lw * 1.2)
			_rect(r, 0.44, 0.50, 0.115, 0.27, c)
			_rect(r, 0.465, 0.56, 0.065, 0.035, dark)
			_poly(r, [Vector2(0.28, 0.50), Vector2(0.35, 0.50), Vector2(0.31, 0.81), Vector2(0.24, 0.79)], c)

		# === MACHINE GUNS ===
		"ares":
			var r: Rect2 = _fit_box(3.3)
			# Squad LMG skeleton buttstock
			_poly(r, [Vector2(0.03, 0.27), Vector2(0.23, 0.27), Vector2(0.23, 0.48), Vector2(0.03, 0.61)], c)
			_rect(r, 0.075, 0.38, 0.10, 0.08, dark)
			# Long vented receiver + barrel + brake
			_rect(r, 0.23, 0.25, 0.44, 0.245, c)
			_rect(r, 0.28, 0.31, 0.22, 0.045, dark)
			_rect(r, 0.54, 0.31, 0.04, 0.08, dark)
			_rect(r, 0.60, 0.31, 0.04, 0.08, dark)
			_rect(r, 0.67, 0.315, 0.25, 0.10, c)
			_rect(r, 0.90, 0.28, 0.055, 0.17, c)
			# Chunky box magazine + grip + optic
			_rect(r, 0.455, 0.495, 0.145, 0.29, c)
			_rect(r, 0.485, 0.555, 0.085, 0.045, dark)
			_poly(r, [Vector2(0.275, 0.495), Vector2(0.355, 0.495), Vector2(0.315, 0.81), Vector2(0.235, 0.79)], c)
			_rect(r, 0.34, 0.15, 0.13, 0.10, mid)

		"odin":
			var r: Rect2 = _fit_box(3.25)
			# Extra chunky armored chassis
			_poly(r, [Vector2(0.02, 0.25), Vector2(0.22, 0.25), Vector2(0.22, 0.50), Vector2(0.02, 0.65)], c)
			_rect(r, 0.065, 0.38, 0.10, 0.095, dark)
			_rect(r, 0.22, 0.21, 0.47, 0.31, c)
			_rect(r, 0.26, 0.29, 0.36, 0.05, dark)
			# Heavy vented shroud + giant brake
			_rect(r, 0.69, 0.27, 0.22, 0.17, c)
			_rect(r, 0.73, 0.31, 0.04, 0.085, dark)
			_rect(r, 0.80, 0.31, 0.04, 0.085, dark)
			_rect(r, 0.90, 0.235, 0.075, 0.24, c)
			# Massive ammo drum box + carry optic
			_rect(r, 0.425, 0.52, 0.19, 0.33, c)
			_rect(r, 0.455, 0.58, 0.13, 0.055, dark)
			_rect(r, 0.455, 0.69, 0.13, 0.05, dark)
			_poly(r, [Vector2(0.26, 0.52), Vector2(0.35, 0.52), Vector2(0.31, 0.85), Vector2(0.22, 0.83)], c)
			_rect(r, 0.33, 0.11, 0.15, 0.10, mid)
			_rect(r, 0.36, 0.135, 0.09, 0.05, dark)

		# === MELEE ===
		"knife":
			var r: Rect2 = _fit_box(3.45)
			var lw: float = _stroke(r, 1.2)
			# Ergonomic handle (right side, blade pointing left)
			_poly(r, [
				Vector2(0.61, 0.36), Vector2(0.92, 0.38), Vector2(0.96, 0.55),
				Vector2(0.89, 0.69), Vector2(0.61, 0.62),
			], mid)
			# Finger guard
			_rect(r, 0.55, 0.26, 0.07, 0.44, c)
			# Tactical clip-point blade pointing left
			_poly(r, [
				Vector2(0.04, 0.49), Vector2(0.23, 0.30), Vector2(0.555, 0.30),
				Vector2(0.555, 0.60), Vector2(0.20, 0.60),
			], c)
			# Subtle bevel highlight & fuller groove
			_line_n(r, Vector2(0.11, 0.51), Vector2(0.53, 0.54), hi, lw * 0.85)
			_line_n(r, Vector2(0.25, 0.42), Vector2(0.50, 0.42), dark, lw * 1.1)
			# Grip notches
			_rect(r, 0.69, 0.43, 0.04, 0.15, dark)
			_rect(r, 0.78, 0.43, 0.04, 0.15, dark)

		_:
			var r: Rect2 = _fit_box(3.0)
			_rect(r, 0.15, 0.36, 0.70, 0.22, c)

func _draw_shield(r: Rect2, heavy: bool, c: Color, dark: Color, hi: Color, acc: Color) -> void:
	var lw: float = _stroke(r, 1.35)
	# Crisp symmetrical tactical crest shield
	var outer: Array = [
		Vector2(0.50, 0.05),
		Vector2(0.89, 0.19),
		Vector2(0.82, 0.60),
		Vector2(0.50, 0.95),
		Vector2(0.18, 0.60),
		Vector2(0.11, 0.19),
	]
	_poly(r, outer, c)
	var inner: Array = [
		Vector2(0.50, 0.15),
		Vector2(0.78, 0.26),
		Vector2(0.72, 0.57),
		Vector2(0.50, 0.84),
		Vector2(0.28, 0.57),
		Vector2(0.22, 0.26),
	]
	_poly(r, inner, dark)
	if heavy:
		# Twin armored chevron plates + bright center seam
		_poly(r, [
			Vector2(0.50, 0.23), Vector2(0.70, 0.31), Vector2(0.655, 0.55),
			Vector2(0.50, 0.745), Vector2(0.345, 0.55), Vector2(0.30, 0.31),
		], c)
		_line_n(r, Vector2(0.50, 0.20), Vector2(0.50, 0.78), dark, lw * 1.4)
		var bar_col: Color = acc if acc != c else dark
		_line_n(r, Vector2(0.31, 0.45), Vector2(0.69, 0.45), bar_col, lw * 1.2)
		_line_n(r, Vector2(0.34, 0.57), Vector2(0.50, 0.67), hi, lw * 0.8)
		_line_n(r, Vector2(0.66, 0.57), Vector2(0.50, 0.67), hi, lw * 0.8)
	else:
		# Half-plate Light Shield (+25) with clean right outline
		_poly(r, [
			Vector2(0.50, 0.23), Vector2(0.50, 0.745), Vector2(0.345, 0.55), Vector2(0.30, 0.31),
		], c)
		_polyline_n(r, [
			Vector2(0.50, 0.23), Vector2(0.70, 0.31), Vector2(0.655, 0.55), Vector2(0.50, 0.745),
		], hi, lw * 0.95)
		_line_n(r, Vector2(0.50, 0.20), Vector2(0.50, 0.78), c, lw * 1.1)

func _draw_smoke(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	var ctr: Vector2 = r.position + r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y)
	var lw: float = _stroke(r, 1.3)
	# Layered crisp cloud sphere + clean orbital rings
	draw_arc(ctr, rad * 0.41, -PI * 0.82, -PI * 0.18, 18, hi, lw, true)
	draw_arc(ctr, rad * 0.41, PI * 0.18, PI * 0.82, 18, hi, lw, true)
	draw_circle(ctr + Vector2(-rad * 0.18, rad * 0.08), rad * 0.185, hi)
	draw_circle(ctr + Vector2(rad * 0.18, rad * 0.08), rad * 0.185, hi)
	draw_circle(ctr + Vector2(0.0, -rad * 0.07), rad * 0.25, c)
	draw_circle(ctr + Vector2(0.0, rad * 0.11), rad * 0.19, c)
	draw_circle(ctr + Vector2(0.0, -rad * 0.02), rad * 0.09, dark)

func _draw_flash(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	var ctr: Vector2 = r.position + r.size * 0.5
	var outer: float = minf(r.size.x, r.size.y) * 0.43
	var mid: float = outer * 0.62
	var inner: float = outer * 0.22
	var lw: float = _stroke(r, 1.0)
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
	draw_circle(ctr, inner * 0.82, dark)
	draw_circle(ctr, inner * 0.36, c)
	draw_arc(ctr, outer * 0.86, PI * 0.18, PI * 0.42, 10, hi, lw, true)
	draw_arc(ctr, outer * 0.86, -PI * 0.82, -PI * 0.58, 10, hi, lw, true)

func _draw_disrupt(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	var ctr: Vector2 = r.position + r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y) * 0.40
	var hex: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0 - PI * 0.5
		hex.append(ctr + Vector2(cos(a), sin(a)) * rad)
	draw_colored_polygon(hex, hi)
	var inner: PackedVector2Array = PackedVector2Array()
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0 - PI * 0.5
		inner.append(ctr + Vector2(cos(a), sin(a)) * rad * 0.72)
	draw_colored_polygon(inner, dark)
	# Crisp centered lightning bolt
	_poly(r, [
		Vector2(0.55, 0.22), Vector2(0.36, 0.54), Vector2(0.49, 0.54),
		Vector2(0.44, 0.79), Vector2(0.65, 0.45), Vector2(0.51, 0.45),
	], c)

func _draw_molly(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	# Stylized layered flame crest + clean ground ember bar
	_poly(r, [
		Vector2(0.50, 0.08), Vector2(0.65, 0.29), Vector2(0.76, 0.41),
		Vector2(0.77, 0.62), Vector2(0.64, 0.78), Vector2(0.50, 0.80),
		Vector2(0.36, 0.78), Vector2(0.23, 0.62), Vector2(0.24, 0.41),
		Vector2(0.35, 0.29),
	], c)
	_poly(r, [
		Vector2(0.50, 0.30), Vector2(0.62, 0.49), Vector2(0.59, 0.68),
		Vector2(0.50, 0.75), Vector2(0.41, 0.68), Vector2(0.38, 0.49),
	], dark)
	_poly(r, [
		Vector2(0.50, 0.45), Vector2(0.57, 0.59), Vector2(0.50, 0.70), Vector2(0.43, 0.59),
	], c)
	_rect(r, 0.14, 0.84, 0.72, 0.075, hi)

func _draw_heal(r: Rect2, c: Color, dark: Color, hi: Color) -> void:
	var ctr: Vector2 = r.position + r.size * 0.5
	var rad: float = minf(r.size.x, r.size.y) * 0.40
	var lw: float = _stroke(r, 1.35)
	draw_arc(ctr, rad, 0.0, TAU, 28, hi, lw, true)
	draw_circle(ctr, rad * 0.78, c)
	draw_circle(ctr, rad * 0.58, dark)
	_rect(r, 0.43, 0.30, 0.14, 0.40, c)
	_rect(r, 0.30, 0.43, 0.40, 0.14, c)
