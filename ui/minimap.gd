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
	custom_minimum_size = Vector2(188, 168)
	size = Vector2(188, 168)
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
	var pad: float = 10.0
	var uw: float = size.x - pad * 2.0
	var uh: float = size.y - pad * 2.0
	var nx: float = (wx - b.position.x) / maxf(1.0, b.size.x)
	var nz: float = (wz - b.position.y) / maxf(1.0, b.size.y)
	return Vector2(pad + nx * uw, pad + nz * uh)

func _draw() -> void:
	# Sleek dark tactical radar backing
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.055, 0.075, 0.105, 0.86))

	# Subtle tactical grid
	var grid_col: Color = Color(0.24, 0.30, 0.38, 0.22)
	for gx: int in range(1, 4):
		var x: float = size.x * float(gx) * 0.25
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), grid_col, 1.0)
	for gy: int in range(1, 4):
		var y: float = size.y * float(gy) * 0.25
		draw_line(Vector2(0.0, y), Vector2(size.x, y), grid_col, 1.0)

	# Outer crisp frame + coral top accent line
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.26, 0.32, 0.40, 0.90), false, 1.5)
	draw_line(Vector2(0.0, 1.0), Vector2(size.x, 1.0), UITheme.ACCENT, 2.0)

	if map_ref == null:
		return

	var b: Rect2 = map_ref.world_bounds
	var sx: float = (size.x - 20.0) / maxf(1.0, b.size.x)
	var sz: float = (size.y - 20.0) / maxf(1.0, b.size.y)

	for item: Dictionary in map_ref.minimap_rects:
		var r: Rect2 = item["rect"] as Rect2
		var p: Vector2 = _world_to_map(r.position.x, r.position.y)
		var col: Color = item["color"] as Color
		draw_rect(Rect2(p, Vector2(maxf(2.0, r.size.x * sx), maxf(2.0, r.size.y * sz))), col)

	# Site zones
	var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
	for site: Dictionary in map_ref.site_zones:
		var sp: Vector3 = site["pos"] as Vector3
		var ssz: Vector2 = site["size"] as Vector2
		var p: Vector2 = _world_to_map(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5)
		draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(1.0, 0.30, 0.28, 0.24))
		draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(1.0, 0.36, 0.32, 0.78), false, 1.2)
		if font != null:
			var cp: Vector2 = _world_to_map(sp.x, sp.z)
			draw_string(font, cp + Vector2(-4, 4), str(site["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.84, 0.65))

	# Objective icon
	if objective_visible:
		var op: Vector2 = _world_to_map(objective_pos.x, objective_pos.z)
		var pts: PackedVector2Array = PackedVector2Array([
			op + Vector2(0, -6.0), op + Vector2(5.5, 0), op + Vector2(0, 6.0), op + Vector2(-5.5, 0)
		])
		draw_colored_polygon(pts, Color(1.0, 0.82, 0.18))
		draw_arc(op, 7.5, 0.0, TAU, 16, Color(1.0, 0.82, 0.18, 0.45), 1.4)

	# Revealed enemies (only when legitimately visible!)
	for ep: Vector3 in revealed_enemies:
		var mp: Vector2 = _world_to_map(ep.x, ep.z)
		draw_circle(mp, 5.2, Color(0.10, 0.02, 0.02, 0.75))
		draw_circle(mp, 3.8, Color(1.0, 0.26, 0.26))

	# Teammates
	for m: Dictionary in teammates:
		if not bool(m.get("alive", false)):
			continue
		var tp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
		draw_circle(tp, 5.0, Color(0.04, 0.12, 0.12, 0.75))
		draw_circle(tp, 3.6, Color(0.20, 0.90, 0.72))

	# Tactical pings
	for pg: Vector3 in pings:
		var pp: Vector2 = _world_to_map(pg.x, pg.z)
		draw_arc(pp, 6.5, 0.0, TAU, 16, Color(0.25, 0.95, 1.0, 0.85), 1.6)
		draw_circle(pp, 2.8, Color(0.85, 1.0, 1.0))

	# Local player sleek FOV cone + chevron arrow
	var lp: Vector2 = _world_to_map(local_pos.x, local_pos.z)
	var fwd: Vector2 = Vector2(-sin(local_yaw), -cos(local_yaw)).normalized()
	var left: Vector2 = fwd.rotated(-0.50)
	var right: Vector2 = fwd.rotated(0.50)
	draw_colored_polygon(PackedVector2Array([lp, lp + left * 20.0, lp + right * 20.0]), Color(0.95, 0.96, 1.0, 0.18))
	var perp: Vector2 = Vector2(-fwd.y, fwd.x)
	var arrow: PackedVector2Array = PackedVector2Array([
		lp + fwd * 7.5,
		lp - fwd * 4.5 + perp * 4.8,
		lp - fwd * 2.0,
		lp - fwd * 4.5 - perp * 4.8,
	])
	draw_colored_polygon(arrow, Color(1.0, 0.96, 0.88))
