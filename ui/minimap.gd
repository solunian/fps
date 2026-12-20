class_name MinimapUI
extends Control

var map_ref: MapBase = null
var local_pos: Vector3 = Vector3.ZERO
var local_yaw: float = 0.0
var local_team: int = GameEnums.Team.ATTACKERS
var teammates: Array[Dictionary] = []
var revealed_enemies: Array[Vector3] = []
var pings: Array[Vector3] = []
var objective_pos: Vector3 = Vector3.ZERO
var objective_visible: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(194, 174)
	size = Vector2(194, 174)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_map(m: MapBase) -> void:
	map_ref = m
	queue_redraw()

func update_data(p_pos: Vector3, p_yaw: float, p_team: int, mates: Array[Dictionary], enemies: Array[Vector3], obj_pos: Vector3, obj_vis: bool, active_pings: Array[Vector3] = []) -> void:
	local_pos = p_pos
	local_yaw = p_yaw
	local_team = p_team
	teammates = mates
	revealed_enemies = enemies
	objective_pos = obj_pos
	objective_visible = obj_vis
	pings = active_pings
	queue_redraw()

func _world_to_map(wx: float, wz: float) -> Vector2:
	var b: Rect2 = map_ref.world_bounds if map_ref != null else Rect2(-32, -28, 64, 56)
	var pad: float = 12.0
	var uw: float = size.x - pad * 2.0
	var uh: float = size.y - pad * 2.0
	var nx: float = (wx - b.position.x) / maxf(1.0, b.size.x)
	var nz: float = (wz - b.position.y) / maxf(1.0, b.size.y)
	return Vector2(pad + nx * uw, pad + nz * uh)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var center: Vector2 = size * 0.5

	# Subtle outer ambient drop halo for crisp separation over bright skies
	draw_rect(Rect2(Vector2(-1, -1), size + Vector2(2, 3)), Color(0.0, 0.0, 0.0, 0.28), true)

	# Sleek dark slate-navy glass backdrop
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.044, 0.062, 0.090, 0.84), true)

	# Soft inner tactical radar sheen
	draw_rect(Rect2(Vector2(1, 1), Vector2(w - 2.0, h * 0.42)), Color(0.16, 0.24, 0.34, 0.10), true)

	# Subtle tactical grid + soft center range rings
	var grid_col: Color = Color(0.32, 0.42, 0.54, 0.14)
	for gx: int in range(1, 4):
		var x: float = w * float(gx) * 0.25
		draw_line(Vector2(x, 2.0), Vector2(x, h - 2.0), grid_col, 1.0)
	for gy: int in range(1, 4):
		var y: float = h * float(gy) * 0.25
		draw_line(Vector2(2.0, y), Vector2(w - 2.0, y), grid_col, 1.0)
	draw_arc(center, minf(w, h) * 0.26, 0.0, TAU, 36, Color(0.34, 0.46, 0.58, 0.14), 1.0, true)
	draw_arc(center, minf(w, h) * 0.42, 0.0, TAU, 48, Color(0.34, 0.46, 0.58, 0.10), 1.0, true)

	if map_ref != null:
		var b: Rect2 = map_ref.world_bounds
		var pad: float = 12.0
		var sx: float = (w - pad * 2.0) / maxf(1.0, b.size.x)
		var sz: float = (h - pad * 2.0) / maxf(1.0, b.size.y)

		# Map geometry: dark grounding pass + crisp fill
		for item: Dictionary in map_ref.minimap_rects:
			var r: Rect2 = item["rect"] as Rect2
			var p: Vector2 = _world_to_map(r.position.x, r.position.y)
			var rw: float = maxf(2.0, r.size.x * sx)
			var rh: float = maxf(2.0, r.size.y * sz)
			var col: Color = item["color"] as Color
			draw_rect(Rect2(p + Vector2(-0.5, -0.5), Vector2(rw + 1.0, rh + 1.0)), Color(0.015, 0.022, 0.036, 0.42), true)
			draw_rect(Rect2(p, Vector2(rw, rh)), Color(col.r, col.g, col.b, minf(1.0, col.a * 0.96)), true)

		# Site zones with clean centered letter badges
		var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
		for site: Dictionary in map_ref.site_zones:
			var sp: Vector3 = site["pos"] as Vector3
			var ssz: Vector2 = site["size"] as Vector2
			var p: Vector2 = _world_to_map(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5)
			var srect: Rect2 = Rect2(p, Vector2(ssz.x * sx, ssz.y * sz))
			draw_rect(srect, Color(1.0, 0.30, 0.30, 0.18), true)
			draw_rect(srect, Color(1.0, 0.42, 0.38, 0.72), false, 1.1)
			if font != null:
				var cp: Vector2 = _world_to_map(sp.x, sp.z)
				var sname: String = str(site["name"])
				var tsz: Vector2 = font.get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
				draw_circle(cp, 8.0, Color(0.05, 0.07, 0.10, 0.76))
				draw_arc(cp, 8.0, 0.0, TAU, 18, Color(1.0, 0.50, 0.40, 0.65), 1.0, true)
				draw_string(font, cp + Vector2(-tsz.x * 0.5, tsz.y * 0.34), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.70))

	# Objective icon (gold diamond with dark backing + crisp halo)
	if objective_visible:
		var op: Vector2 = _world_to_map(objective_pos.x, objective_pos.z)
		var outer_pts: PackedVector2Array = PackedVector2Array([
			op + Vector2(0, -7.2), op + Vector2(6.6, 0), op + Vector2(0, 7.2), op + Vector2(-6.6, 0)
		])
		var inner_pts: PackedVector2Array = PackedVector2Array([
			op + Vector2(0, -5.4), op + Vector2(4.9, 0), op + Vector2(0, 5.4), op + Vector2(-4.9, 0)
		])
		draw_arc(op, 8.6, 0.0, TAU, 20, Color(1.0, 0.82, 0.22, 0.42), 1.2, true)
		draw_colored_polygon(outer_pts, Color(0.08, 0.06, 0.02, 0.90))
		draw_colored_polygon(inner_pts, Color(1.0, 0.82, 0.22, 0.98))
		draw_circle(op, 1.5, Color(1.0, 0.98, 0.88))

	# Revealed enemies (coral-red with dark ring + crisp center pip)
	for ep: Vector3 in revealed_enemies:
		var mp: Vector2 = _world_to_map(ep.x, ep.z)
		draw_arc(mp, 6.2, 0.0, TAU, 16, Color(1.0, 0.28, 0.32, 0.35), 1.0, true)
		draw_circle(mp, 5.0, Color(0.08, 0.02, 0.03, 0.88))
		draw_circle(mp, 3.6, UITheme.ACCENT)
		draw_circle(mp, 1.2, Color(1.0, 0.88, 0.88, 0.85))

	# Teammates (mint-teal with dark ring + crisp highlight dot)
	for m: Dictionary in teammates:
		if not bool(m.get("alive", false)):
			continue
		var tp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
		draw_circle(tp, 4.9, Color(0.02, 0.09, 0.09, 0.86))
		draw_circle(tp, 3.5, UITheme.ACCENT_TEAL)
		draw_circle(tp, 1.1, Color(0.86, 1.0, 0.96, 0.85))

	# Tactical pings
	for pg: Vector3 in pings:
		var pp: Vector2 = _world_to_map(pg.x, pg.z)
		draw_arc(pp, 7.6, 0.0, TAU, 20, Color(0.26, 0.92, 1.0, 0.38), 1.1, true)
		draw_arc(pp, 5.2, 0.0, TAU, 16, Color(0.32, 0.96, 1.0, 0.90), 1.5, true)
		draw_circle(pp, 2.2, Color(0.90, 1.0, 1.0))

	# Local player soft vertex-faded FOV cone + outlined chevron arrow
	var lp: Vector2 = _world_to_map(local_pos.x, local_pos.z)
	var fwd: Vector2 = Vector2(-sin(local_yaw), -cos(local_yaw)).normalized()
	var left: Vector2 = fwd.rotated(-0.52)
	var right: Vector2 = fwd.rotated(0.52)
	var cone_len: float = 24.0
	draw_polygon(
		PackedVector2Array([lp, lp + left * cone_len, lp + right * cone_len]),
		PackedColorArray([
			Color(0.95, 0.97, 1.0, 0.24),
			Color(0.95, 0.97, 1.0, 0.0),
			Color(0.95, 0.97, 1.0, 0.0),
		])
	)
	var perp: Vector2 = Vector2(-fwd.y, fwd.x)
	var arrow_outline: PackedVector2Array = PackedVector2Array([
		lp + fwd * 8.6,
		lp - fwd * 5.2 + perp * 5.7,
		lp - fwd * 2.4,
		lp - fwd * 5.2 - perp * 5.7,
	])
	var arrow: PackedVector2Array = PackedVector2Array([
		lp + fwd * 7.2,
		lp - fwd * 4.2 + perp * 4.4,
		lp - fwd * 1.9,
		lp - fwd * 4.2 - perp * 4.4,
	])
	draw_colored_polygon(arrow_outline, Color(0.03, 0.05, 0.08, 0.90))
	draw_colored_polygon(arrow, Color(1.0, 0.97, 0.90))

	# Crisp outer 1px glass frame + subtle top accent split (teal -> coral hairline)
	draw_rect(Rect2(Vector2(0.5, 0.5), Vector2(w - 1.0, h - 1.0)), Color(0.28, 0.36, 0.46, 0.78), false, 1.0)
	draw_line(Vector2(1.0, 1.0), Vector2(w * 0.5, 1.0), Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.85), 2.0)
	draw_line(Vector2(w * 0.5, 1.0), Vector2(w - 1.0, 1.0), Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.85), 2.0)

	# Sleek corner bracket accents
	var blen: float = 9.0
	var bcol: Color = Color(0.93, 0.92, 0.89, 0.65)
	draw_line(Vector2(0.5, h - 0.5 - blen), Vector2(0.5, h - 0.5), bcol, 1.5)
	draw_line(Vector2(0.5, h - 0.5), Vector2(0.5 + blen, h - 0.5), bcol, 1.5)
	draw_line(Vector2(w - 0.5, h - 0.5 - blen), Vector2(w - 0.5, h - 0.5), bcol, 1.5)
	draw_line(Vector2(w - 0.5, h - 0.5), Vector2(w - 0.5 - blen, h - 0.5), bcol, 1.5)

	# Compact North badge centered on top rim
	var n_font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
	if n_font != null:
		var nw: float = 16.0
		var nh: float = 11.0
		var nx: float = (w - nw) * 0.5
		draw_rect(Rect2(nx, 0.0, nw, nh), Color(0.05, 0.07, 0.10, 0.94), true)
		draw_rect(Rect2(nx, 0.0, nw, nh), Color(0.32, 0.40, 0.50, 0.68), false, 1.0)
		var ns: Vector2 = n_font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		draw_string(n_font, Vector2(w * 0.5 - ns.x * 0.5, 8.2), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.94, 0.93, 0.90, 0.88))
