class_name ArenaMap
extends MapBase

func _ready() -> void:
	map_id = "arena"
	map_display_name = "Arena"
	world_bounds = Rect2(-24.0, -24.0, 48.0, 48.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true)
	record_wall_for_minimap(pos, size, Color(0.32, 0.35, 0.40))

func _cover(n: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true)
	record_wall_for_minimap(pos, size, Color(0.56, 0.48, 0.34))

func _build_map() -> void:
	var m_floor: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.58, 0.59, 0.61), 0.90)
	var m_lane: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.48, 0.50, 0.54), 0.90)
	var m_wall: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.74, 0.75, 0.78), 0.84)
	var m_trim: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.34, 0.46, 0.58), 0.72)
	var m_crate: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.68, 0.53, 0.36), 0.78)
	var m_pillar: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.38, 0.42, 0.48), 0.68)

	MapBuilderHelper.add_lighting(self, Vector3(-50, 42, 0))

	# Main arena floor (48 x 48)
	MapBuilderHelper.add_box(self, "Floor", Vector3(0, -0.5, 0), Vector3(48, 1.0, 48), m_floor)
	# Shooting lane accent floor (north gallery)
	MapBuilderHelper.add_box(self, "LaneFloor", Vector3(0, -0.48, -16), Vector3(34, 1.0, 12), m_lane, false)

	# Perimeter walls
	_wall("Wall_N", Vector3(0, 3.0, -24), Vector3(48, 6.0, 1.0), m_wall)
	_wall("Wall_S", Vector3(0, 3.0, 24), Vector3(48, 6.0, 1.0), m_wall)
	_wall("Wall_W", Vector3(-24, 3.0, 0), Vector3(1.0, 6.0, 48), m_wall)
	_wall("Wall_E", Vector3(24, 3.0, 0), Vector3(1.0, 6.0, 48), m_wall)

	# Symmetrical cover blocks & flanking corridors
	_cover("CenterPillar", Vector3(0, 1.5, 2.0), Vector3(3.0, 3.0, 3.0), m_pillar)
	_cover("Cover_NW", Vector3(-8.5, 0.9, -2.5), Vector3(2.2, 1.8, 2.2), m_crate)
	_cover("Cover_NE", Vector3(8.5, 0.9, -2.5), Vector3(2.2, 1.8, 2.2), m_crate)
	_cover("Cover_SW", Vector3(-8.5, 0.9, 8.5), Vector3(2.2, 1.8, 2.2), m_crate)
	_cover("Cover_SE", Vector3(8.5, 0.9, 8.5), Vector3(2.2, 1.8, 2.2), m_crate)

	# Corridor walls (east & west)
	_wall("Corridor_W", Vector3(-16.5, 2.2, 3.0), Vector3(1.0, 4.4, 14.0), m_wall)
	_wall("Corridor_E", Vector3(16.5, 2.2, 3.0), Vector3(1.0, 4.4, 14.0), m_wall)

	# South elevated shooting deck + ramps
	MapBuilderHelper.add_box(self, "SouthDeck", Vector3(0, 0.6, 18.5), Vector3(16.0, 1.2, 6.0), m_trim)
	MapBuilderHelper.add_ramp(self, "DeckRamp_W", Vector3(-10.0, 0.0, 18.5), Vector3(4.0, 1.2, 4.0), -90.0, m_trim)
	MapBuilderHelper.add_ramp(self, "DeckRamp_E", Vector3(10.0, 0.0, 18.5), Vector3(4.0, 1.2, 4.0), 90.0, m_trim)

	# Practice range low shooting rail
	if GameState.game_mode == GameEnums.GameModeType.PRACTICE:
		_cover("RangeDesk", Vector3(0, 0.5, -8.5), Vector3(18.0, 1.0, 0.8), m_pillar)
		MapBuilderHelper.add_callout_sign(self, "PRACTICE RANGE — SHOOTING GALLERY", Vector3(0, 4.2, -23.0), 0.0, Color(0.95, 0.85, 0.35))
		_spawn_practice_targets()

	callouts = [
		{"name": "Center", "pos": Vector3(0, 0, 2)},
		{"name": "Gallery", "pos": Vector3(0, 0, -16)},
		{"name": "West Lane", "pos": Vector3(-20, 0, 3)},
		{"name": "East Lane", "pos": Vector3(20, 0, 3)},
		{"name": "South Deck", "pos": Vector3(0, 1.2, 18.5)},
	]

	# Distributed deathmatch & practice spawns
	deathmatch_spawns = [
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 0.1, 14.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.1, -13.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-20.0, 0.1, 3.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.0, 0.1, 3.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.25), Vector3(-18.0, 0.1, 18.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(18.0, 0.1, 18.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.75), Vector3(-18.0, 0.1, -18.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.75), Vector3(18.0, 0.1, -18.0)),
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(-6.0, 0.1, 13.0)),
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(6.0, 0.1, 13.0)),
	]
	attacker_spawns = [
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(0.0, 0.1, -2.0)),
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(-4.0, 0.1, 14.0)),
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(4.0, 0.1, 14.0)),
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(-2.0, 0.1, 12.0)),
		Transform3D(Basis(Vector3.UP, 0.0), Vector3(2.0, 0.1, 12.0)),
	]
	defender_spawns = [
		Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.1, -18.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(-6.0, 0.1, -18.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(6.0, 0.1, -18.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(-3.0, 0.1, -20.0)),
		Transform3D(Basis(Vector3.UP, PI), Vector3(3.0, 0.1, -20.0)),
	]

	nav_waypoints = [
		Vector3(0, 0, 12), Vector3(-12, 0, 12), Vector3(12, 0, 12),
		Vector3(-12, 0, 2), Vector3(12, 0, 2),
		Vector3(-20, 0, 2), Vector3(20, 0, 2),
		Vector3(0, 0, -6), Vector3(-12, 0, -10), Vector3(12, 0, -10),
		Vector3(0, 0, -16), Vector3(-10, 0, -16), Vector3(10, 0, -16),
	]

func _spawn_practice_targets() -> void:
	# Stationary targets at 10m, 16m, 22m
	var positions: Array[Vector3] = [
		Vector3(-6.5, 0.0, -14.0),
		Vector3(0.0, 0.0, -16.0),
		Vector3(6.5, 0.0, -14.0),
		Vector3(-11.0, 0.0, -21.0),
		Vector3(11.0, 0.0, -21.0),
	]
	for p: Vector3 in positions:
		var t: PracticeTarget = PracticeTarget.new()
		add_child(t)
		t.setup(p, false)
		practice_targets.append(t)

	# Moving targets across the north gallery
	for i: int in range(2):
		var mt: PracticeTarget = PracticeTarget.new()
		add_child(mt)
		mt.setup(Vector3(0.0, 0.0, -19.5 - float(i) * 2.2), true, 5.5, float(i) * 2.1)
		practice_targets.append(mt)
