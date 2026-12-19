class_name WarehouseMap
extends MapBase

func _ready() -> void:
	map_id = "warehouse"
	map_display_name = "Warehouse"
	world_bounds = Rect2(-32.0, -28.0, 64.0, 56.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material, record_mini: bool = true) -> StaticBody3D:
	var b: StaticBody3D = MapBuilderHelper.add_box(self, n, pos, size, mat, true)
	if record_mini:
		record_wall_for_minimap(pos, size, Color(0.32, 0.35, 0.40))
	return b

func _crate(n: String, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var b: StaticBody3D = MapBuilderHelper.add_box(self, n, pos, size, mat, true)
	record_wall_for_minimap(pos, size, Color(0.56, 0.46, 0.32))
	return b

func _build_map() -> void:
	var m_floor: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.56, 0.57, 0.59), 0.92)
	var m_floor_alt: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.49, 0.51, 0.54), 0.90)
	var m_wall: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.73, 0.74, 0.76), 0.85)
	var m_wall_trim: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.42, 0.46, 0.52), 0.78)
	var m_crate_warm: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.68, 0.54, 0.38), 0.80)
	var m_crate_steel: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.36, 0.44, 0.52), 0.62, 0.25)
	var m_crate_att: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.72, 0.38, 0.28), 0.65)
	var m_barrier: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.24, 0.68, 0.92, 0.35), 0.2)
	m_barrier.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_barrier.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	MapBuilderHelper.add_lighting(self, Vector3(-54, 34, 0))

	# Main concrete slab (64 x 56, top surface at y=0)
	MapBuilderHelper.add_box(self, "Floor", Vector3(0, -0.5, 0), Vector3(64, 1.0, 56), m_floor)
	# Subtle center strip to aid spatial readability
	MapBuilderHelper.add_box(self, "FloorMidStrip", Vector3(0, -0.49, 0), Vector3(12, 1.0, 56), m_floor_alt, false)

	# Outer perimeter walls (height 6.5)
	_wall("Wall_N", Vector3(0, 3.25, -28.0), Vector3(64, 6.5, 1.0), m_wall)
	_wall("Wall_S", Vector3(0, 3.25, 28.0), Vector3(64, 6.5, 1.0), m_wall)
	_wall("Wall_W", Vector3(-32.0, 3.25, 0), Vector3(1.0, 6.5, 56), m_wall)
	_wall("Wall_E", Vector3(32.0, 3.25, 0), Vector3(1.0, 6.5, 56), m_wall)

	# Subtle warehouse base trim strips
	MapBuilderHelper.add_box(self, "Trim_N", Vector3(0, 0.6, -27.4), Vector3(62, 1.2, 0.2), m_wall_trim, false)
	MapBuilderHelper.add_box(self, "Trim_S", Vector3(0, 0.6, 27.4), Vector3(62, 1.2, 0.2), m_wall_trim, false)

	# === SOUTH: ATTACKER SPAWN (Z = 20..26) ===
	# Left & Right divider walls shaping 3 clear lanes (A-Main, Mid, B-Main)
	_wall("AttDiv_W", Vector3(-11.0, 2.5, 17.5), Vector3(12.0, 5.0, 1.0), m_wall)
	_wall("AttDiv_E", Vector3(11.0, 2.5, 17.5), Vector3(12.0, 5.0, 1.0), m_wall)
	_crate("AttSpawnBox", Vector3(0.0, 0.7, 21.5), Vector3(2.4, 1.4, 1.6), m_crate_warm)

	# === NORTH: DEFENDER SPAWN (Z = -26..-18) ===
	_wall("DefDiv_W", Vector3(-11.0, 2.5, -17.5), Vector3(12.0, 5.0, 1.0), m_wall)
	_wall("DefDiv_E", Vector3(11.0, 2.5, -17.5), Vector3(12.0, 5.0, 1.0), m_wall)
	_crate("DefSpawnBox", Vector3(0.0, 0.7, -21.5), Vector3(2.4, 1.4, 1.6), m_crate_steel)

	# === WEST: SITE A (X = -29..-12, Z = -12..6) ===
	# Wall separating A-Main & Mid with connector doorway
	_wall("MidWall_W_S", Vector3(-9.5, 2.5, 9.0), Vector3(1.2, 5.0, 10.0), m_wall)
	_wall("MidWall_W_N", Vector3(-9.5, 2.5, -11.5), Vector3(1.2, 5.0, 10.0), m_wall)
	# Elevated A platform (height 1.2) + smooth ramp on South & North sides
	MapBuilderHelper.add_box(self, "SiteA_Platform", Vector3(-24.5, 0.6, -4.0), Vector3(10.0, 1.2, 10.0), m_floor_alt)
	MapBuilderHelper.add_ramp(self, "SiteA_RampS", Vector3(-24.5, 0.0, 3.0), Vector3(4.2, 1.2, 4.0), 0.0, m_floor_alt)
	MapBuilderHelper.add_ramp(self, "SiteA_RampN", Vector3(-24.5, 0.0, -11.0), Vector3(4.2, 1.2, 4.0), 180.0, m_floor_alt)
	# A site cover crates
	_crate("SiteA_Crate1", Vector3(-22.0, 2.1, -4.0), Vector3(2.0, 1.8, 2.0), m_crate_att)
	_crate("SiteA_Crate2", Vector3(-16.5, 0.9, -1.5), Vector3(2.2, 1.8, 1.8), m_crate_warm)
	_crate("SiteA_Crate3", Vector3(-18.0, 0.7, 9.0), Vector3(1.8, 1.4, 2.2), m_crate_steel)
	_crate("SiteA_CoverBack", Vector3(-27.0, 0.9, -13.5), Vector3(2.0, 1.8, 1.4), m_crate_warm)

	# === EAST: SITE B (X = 12..29, Z = -12..6) ===
	# Wall separating Mid & B with connector gap (Z = -4..1)
	_wall("MidWall_E_S", Vector3(9.5, 2.5, 9.0), Vector3(1.2, 5.0, 10.0), m_wall)
	_wall("MidWall_E_N", Vector3(9.5, 2.5, -11.5), Vector3(1.2, 5.0, 10.0), m_wall)
	# Site B industrial bay cover
	_wall("SiteB_Pillar", Vector3(21.0, 3.0, -4.0), Vector3(2.6, 6.0, 2.6), m_wall_trim)
	_crate("SiteB_Crate1", Vector3(17.5, 0.9, -7.0), Vector3(2.4, 1.8, 1.8), m_crate_att)
	_crate("SiteB_Crate2", Vector3(25.5, 0.9, 1.0), Vector3(2.2, 1.8, 2.2), m_crate_warm)
	_crate("SiteB_Crate3", Vector3(15.5, 0.7, 8.5), Vector3(2.2, 1.4, 1.6), m_crate_steel)
	_crate("SiteB_Crate4", Vector3(24.5, 0.9, -12.5), Vector3(2.8, 1.8, 1.6), m_crate_warm)
	# Slight B side flank wall for peek duels
	_wall("SiteB_BackWall", Vector3(27.5, 1.6, -4.0), Vector3(1.2, 3.2, 5.0), m_wall)

	# === CENTER: MID ===
	# Central shipping container + flanking low cover
	_crate("Mid_Container", Vector3(0.0, 1.3, 0.0), Vector3(3.4, 2.6, 7.6), m_crate_steel)
	_crate("Mid_BoxS", Vector3(-4.2, 0.65, 8.2), Vector3(2.0, 1.3, 1.6), m_crate_warm)
	_crate("Mid_BoxN", Vector3(4.2, 0.65, -8.2), Vector3(2.0, 1.3, 1.6), m_crate_warm)

	# === SPAWN BARRIERS (active during preparation phase) ===
	var b_att_a: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AttA", Vector3(-24.0, 2.5, 17.5), Vector3(14.0, 5.0, 0.4), m_barrier, true, GameEnums.LAYER_BARRIER)
	var b_att_m: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AttM", Vector3(0.0, 2.5, 17.5), Vector3(10.0, 5.0, 0.4), m_barrier, true, GameEnums.LAYER_BARRIER)
	var b_att_b: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AttB", Vector3(24.0, 2.5, 17.5), Vector3(14.0, 5.0, 0.4), m_barrier, true, GameEnums.LAYER_BARRIER)
	var b_def_a: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_DefA", Vector3(-24.0, 2.5, -17.5), Vector3(14.0, 5.0, 0.4), m_barrier, true, GameEnums.LAYER_BARRIER)
	var b_def_m: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_DefM", Vector3(0.0, 2.5, -17.5), Vector3(10.0, 5.0, 0.4), m_barrier, true, GameEnums.LAYER_BARRIER)
	var b_def_b: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_DefB", Vector3(24.0, 2.5, -17.5), Vector3(14.0, 5.0, 0.4), m_barrier, true, GameEnums.LAYER_BARRIER)
	spawn_barriers = [b_att_a, b_att_m, b_att_b, b_def_a, b_def_m, b_def_b]

	# === OBJECTIVE SITES ===
	site_zones = [
		{"name": "A", "pos": Vector3(-21.0, 0.0, -4.0), "size": Vector2(12.0, 12.0), "radius": 6.0},
		{"name": "B", "pos": Vector3(21.0, 0.0, -3.5), "size": Vector2(11.0, 11.0), "radius": 5.5},
	]
	MapBuilderHelper.add_site_floor_decal(self, "SITE A", Vector3(-19.5, 0.0, -4.0), Vector2(8.0, 8.0), Color(0.95, 0.42, 0.24))
	MapBuilderHelper.add_site_floor_decal(self, "SITE B", Vector3(21.0, 0.0, -3.5), Vector2(9.0, 9.0), Color(0.95, 0.42, 0.24))

	# Wall callout signs
	MapBuilderHelper.add_callout_sign(self, "MID", Vector3(0.0, 3.8, 17.0), 0.0)
	MapBuilderHelper.add_callout_sign(self, "SITE A →", Vector3(-24.0, 3.8, 17.0), 0.0, Color(1.0, 0.72, 0.45))
	MapBuilderHelper.add_callout_sign(self, "← SITE B", Vector3(24.0, 3.8, 17.0), 0.0, Color(1.0, 0.72, 0.45))
	MapBuilderHelper.add_callout_sign(self, "MID", Vector3(0.0, 3.8, -17.0), 180.0)

	callouts = [
		{"name": "Attacker Spawn", "pos": Vector3(0, 0, 23)},
		{"name": "Defender Spawn", "pos": Vector3(0, 0, -23)},
		{"name": "Site A", "pos": Vector3(-21, 0, -4)},
		{"name": "Site B", "pos": Vector3(21, 0, -3.5)},
		{"name": "A Main", "pos": Vector3(-22, 0, 11)},
		{"name": "B Main", "pos": Vector3(22, 0, 11)},
		{"name": "Mid", "pos": Vector3(0, 0, 0)},
		{"name": "A Link", "pos": Vector3(-11, 0, -2)},
		{"name": "B Link", "pos": Vector3(11, 0, -2)},
	]

	# === SPAWN POINTS (facing inward) ===
	var att_basis: Basis = Basis(Vector3.UP, 0.0) # faces -Z (North)
	attacker_spawns = [
		Transform3D(att_basis, Vector3(-4.0, 0.1, 24.0)),
		Transform3D(att_basis, Vector3(4.0, 0.1, 24.0)),
		Transform3D(att_basis, Vector3(-8.0, 0.1, 23.0)),
		Transform3D(att_basis, Vector3(8.0, 0.1, 23.0)),
		Transform3D(att_basis, Vector3(0.0, 0.1, 25.0)),
	]
	objective_spawn_pos = Vector3(0.0, 0.4, 22.8)

	var def_basis: Basis = Basis(Vector3.UP, PI) # faces +Z (South)
	defender_spawns = [
		Transform3D(def_basis, Vector3(-4.0, 0.1, -24.0)),
		Transform3D(def_basis, Vector3(4.0, 0.1, -24.0)),
		Transform3D(def_basis, Vector3(-8.0, 0.1, -23.0)),
		Transform3D(def_basis, Vector3(8.0, 0.1, -23.0)),
		Transform3D(def_basis, Vector3(0.0, 0.1, -25.0)),
	]

	deathmatch_spawns = [
		Transform3D(att_basis, Vector3(-25.0, 0.1, 22.0)),
		Transform3D(def_basis, Vector3(25.0, 0.1, -22.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-25.0, 0.1, -14.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(25.0, 0.1, 14.0)),
		Transform3D(att_basis, Vector3(-6.0, 0.1, 12.0)),
		Transform3D(def_basis, Vector3(6.0, 0.1, -12.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-16.0, 0.1, 4.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(16.0, 0.1, -10.0)),
	]

	# Clean waypoint network for bots
	nav_waypoints = [
		Vector3(0, 0, 22), Vector3(-22, 0, 21), Vector3(22, 0, 21),
		Vector3(0, 0, 14), Vector3(-22, 0, 13), Vector3(22, 0, 13),
		Vector3(-5, 0, 0), Vector3(5, 0, 0),
		Vector3(-19, 0, -4), Vector3(21, 0, -3.5),
		Vector3(-10, 0, -2), Vector3(10, 0, -2),
		Vector3(0, 0, -14), Vector3(-22, 0, -14), Vector3(22, 0, -14),
		Vector3(0, 0, -22),
	]
