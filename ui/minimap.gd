class_name MinimapUI
extends Control

var map_ref: MapBase = null
var local_pos: Vector3 = Vector3.ZERO
var local_yaw: float = 0.0
var local_team: int = GameEnums.Team.ATTACKERS
var teammates: Array[Dictionary] = [] # {"pos": Vector3, "alive": bool, "name": String}
var revealed_enemies: Array[Vector3] = []
var objective_pos: Vector3 = Vector3.ZERO
var objective_visible: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(180, 160)
	size = Vector2(180, 160)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_map(m: MapBase) -> void:
	map_ref = m
	queue_redraw()

func update_data(p_pos: Vector3, p_yaw: float, p_team: int, mates: Array[Dictionary], enemies: Array[Vector3], obj_pos: Vector3, obj_vis: bool) -> void:
	local_pos = p_pos
	local_yaw = p_yaw
	local_team = p_team
	teammates = mates
	revealed_enemies = enemies
	objective_pos = obj_pos
	objective_visible = obj_vis
	queue_redraw()

func _world_to_map(wx: float, wz: float) -> Vector2:
	var b: Rect2 = map_ref.world_bounds if map_ref != null else Rect2(-32, -28, 64, 56)
	var pad: float = 8.0
	var uw: float = size.x - pad * 2.0
	var uh: float = size.y - pad * 2.0
	var nx: float = (wx - b.position.x) / maxf(1.0, b.size.x)
	var nz: float = (wz - b.position.y) / maxf(1.0, b.size.y)
	return Vector2(pad + nx * uw, pad + nz * uh)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.10, 0.80))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.28, 0.34, 0.42, 0.90), false, 1.5)
	if map_ref == null:
		return

	var b: Rect2 = map_ref.world_bounds
	var sx: float = (size.x - 16.0) / maxf(1.0, b.size.x)
	var sz: float = (size.y - 16.0) / maxf(1.0, b.size.y)

	for item: Dictionary in map_ref.minimap_rects:
		var r: Rect2 = item["rect"] as Rect2
		var p: Vector2 = _world_to_map(r.position.x, r.position.y)
		draw_rect(Rect2(p, Vector2(maxf(2.0, r.size.x * sx), maxf(2.0, r.size.y * sz))), item["color"] as Color)

	# Site zones
	for site: Dictionary in map_ref.site_zones:
		var sp: Vector3 = site["pos"] as Vector3
		var ssz: Vector2 = site["size"] as Vector2
		var p: Vector2 = _world_to_map(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5)
		draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(0.95, 0.45, 0.24, 0.26))
		draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(0.95, 0.45, 0.24, 0.72), false, 1.0)
		var cp: Vector2 = _world_to_map(sp.x, sp.z)
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, cp + Vector2(-4, 4), str(site["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.80, 0.60))

	# Objective icon
	if objective_visible:
		var op: Vector2 = _world_to_map(objective_pos.x, objective_pos.z)
		draw_circle(op, 5.0, Color(1.0, 0.82, 0.18))
		draw_arc(op, 6.5, 0.0, TAU, 16, Color(0.1, 0.1, 0.1), 1.5)

	# Revealed enemies (only when legitimately visible!)
	for ep: Vector3 in revealed_enemies:
		var mp: Vector2 = _world_to_map(ep.x, ep.z)
		draw_circle(mp, 4.0, Color(0.95, 0.25, 0.22))

	# Teammates
	for m: Dictionary in teammates:
		if not bool(m.get("alive", false)):
			continue
		var tp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
		draw_circle(tp, 3.8, Color(0.32, 0.85, 0.65))

	# Local player arrow + FOV cone
	var lp: Vector2 = _world_to_map(local_pos.x, local_pos.z)
	var fwd: Vector2 = Vector2(-sin(local_yaw), -cos(local_yaw)).normalized()
	var left: Vector2 = fwd.rotated(-0.48)
	var right: Vector2 = fwd.rotated(0.48)
	draw_colored_polygon(PackedVector2Array([lp, lp + left * 18.0, lp + right * 18.0]), Color(0.95, 0.98, 1.0, 0.20))
	draw_circle(lp, 4.2, Color(1.0, 1.0, 1.0))
	draw_line(lp, lp + fwd * 8.0, Color(1.0, 0.92, 0.38), 2.0)
