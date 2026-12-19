class_name MapBase
extends Node3D

var map_id: String = "warehouse"
var map_display_name: String = "Warehouse"
var world_bounds: Rect2 = Rect2(-32.0, -28.0, 64.0, 56.0) # X/Z bounds for minimap

var attacker_spawns: Array[Transform3D] = []
var defender_spawns: Array[Transform3D] = []
var deathmatch_spawns: Array[Transform3D] = []
var site_zones: Array[Dictionary] = [] # {"name": "A", "pos": Vector3, "radius": float, "size": Vector2}
var spawn_barriers: Array[StaticBody3D] = []
var practice_targets: Array[Node3D] = []
var minimap_rects: Array[Dictionary] = [] # {"rect": Rect2, "color": Color} for crisp top-down minimap
var nav_waypoints: Array[Vector3] = [] # Lightweight clean waypoint graph for bots (works in headless too!)
var callouts: Array[Dictionary] = [] # {"name": String, "pos": Vector3}
var objective_spawn_pos: Vector3 = Vector3.ZERO
var nav_region: NavigationRegion3D = null

func record_wall_for_minimap(pos: Vector3, size: Vector3, color: Color = Color(0.28, 0.30, 0.34)) -> void:
	if size.y < 0.7 or size.y > 12.0:
		return
	var r: Rect2 = Rect2(pos.x - size.x * 0.5, pos.z - size.z * 0.5, size.x, size.z)
	minimap_rects.append({"rect": r, "color": color})

func set_barriers_active(active: bool) -> void:
	for b: StaticBody3D in spawn_barriers:
		if is_instance_valid(b):
			b.visible = active
			b.collision_layer = GameEnums.LAYER_BARRIER if active else 0

func is_in_site(pos: Vector3) -> String:
	for sz: Dictionary in site_zones:
		var center: Vector3 = sz["pos"] as Vector3
		var half: Vector2 = (sz["size"] as Vector2) * 0.5
		if absf(pos.x - center.x) <= half.x and absf(pos.z - center.z) <= half.y and absf(pos.y - center.y) <= 3.5:
			return str(sz["name"])
	return ""

func get_nearest_callout(pos: Vector3) -> String:
	var best: String = ""
	var best_d: float = INF
	for c: Dictionary in callouts:
		var d: float = pos.distance_squared_to(c["pos"] as Vector3)
		if d < best_d:
			best_d = d
			best = str(c["name"])
	return best

func is_in_spawn_area(pos: Vector3, team: int) -> bool:
	var list: Array[Transform3D] = attacker_spawns if team == GameEnums.Team.ATTACKERS else defender_spawns
	for xf: Transform3D in list:
		if pos.distance_to(xf.origin) <= 10.5:
			return true
	return false

func get_spawn_for(team: int, index: int) -> Transform3D:
	if team == GameEnums.Team.ATTACKERS and not attacker_spawns.is_empty():
		return attacker_spawns[index % attacker_spawns.size()]
	if team == GameEnums.Team.DEFENDERS and not defender_spawns.is_empty():
		return defender_spawns[index % defender_spawns.size()]
	if not deathmatch_spawns.is_empty():
		return deathmatch_spawns[index % deathmatch_spawns.size()]
	return Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))

func get_safe_deathmatch_spawn(occupied_positions: Array[Vector3]) -> Transform3D:
	if deathmatch_spawns.is_empty():
		return Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
	if occupied_positions.is_empty():
		return deathmatch_spawns[randi() % deathmatch_spawns.size()]
	var best_xf: Transform3D = deathmatch_spawns[0]
	var best_min_dist: float = -1.0
	for xf: Transform3D in deathmatch_spawns:
		var min_d: float = INF
		for op: Vector3 in occupied_positions:
			var d: float = xf.origin.distance_to(op)
			if d < min_d:
				min_d = d
		if min_d > best_min_dist:
			best_min_dist = min_d
			best_xf = xf
	return best_xf
