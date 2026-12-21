class_name WarehouseMap
extends MapBase

func _ready() -> void:
	map_id = "warehouse"
	map_display_name = "Warehouse"
	world_bounds = Rect2(-32.0, -28.0, 64.0, 56.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material, cap_mat: Material = null, record_mini: bool = true) -> StaticBody3D:
	var b: StaticBody3D = MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, 2.8, true)
	if cap_mat != null:
		MapBuilderHelper.add_wall_cap(self, n + "_Cap", Vector3(pos.x, pos.y + size.y * 0.5 + 0.08, pos.z), Vector3(size.x + 0.14, 0.16, size.z + 0.14), cap_mat)
	if record_mini:
		record_wall_for_minimap(pos, size, Color(0.32, 0.37, 0.44))
	return b

func _crate(n: String, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var tile: float = maxf(size.x, size.y)
	if size.z > 4.0:
		tile = 2.6
	var b: StaticBody3D = MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, tile, true)
	record_wall_for_minimap(pos, size, Color(0.58, 0.46, 0.32))
	return b

func _build_map() -> void:
	var m_floor: Material = ProceduralTextures.get_material("concrete_floor")
	var m_floor_alt: Material = ProceduralTextures.get_material("concrete_mid")
	var m_wall: Material = ProceduralTextures.get_material("wall_plaster")
	var m_wall_trim: Material = ProceduralTextures.get_material("wall_trim")
	var m_pillar: Material = ProceduralTextures.get_material("pillar")
	var m_deck: Material = ProceduralTextures.get_material("deck_metal")
	var m_crate_warm: Material = ProceduralTextures.get_material("crate_wood")
	var m_crate_steel: Material = ProceduralTextures.get_material("crate_steel")
	var m_crate_att: Material = ProceduralTextures.get_material("crate_att")
	var m_barrier: Material = ProceduralTextures.get_material("barrier_shader")
	var m_hazard: Material = ProceduralTextures.get_material("hazard_trim")

	MapBuilderHelper.add_lighting(self, Vector3(-46, 38, 0), "industrial")

	MapBuilderHelper.add_box(self, "Floor", Vector3(0, -0.5, 0), Vector3(64, 1.0, 56), m_floor, true, GameEnums.LAYER_WORLD, 4.0, false)
	MapBuilderHelper.add_box(self, "FloorMidStrip", Vector3(0, -0.492, 0), Vector3(12, 1.0, 56), m_floor_alt, false, GameEnums.LAYER_WORLD, 4.0, false)

	# Visual-only painted lane guide stripes & site approach markings
	MapBuilderHelper.add_floor_stripe(self, "MidLaneLine_W", Vector3(-6.05, 0.0, 0.0), Vector2(0.16, 54.0), Color(0.86, 0.72, 0.36), 0.38)
	MapBuilderHelper.add_floor_stripe(self, "MidLaneLine_E", Vector3(6.05, 0.0, 0.0), Vector2(0.16, 54.0), Color(0.86, 0.72, 0.36), 0.38)
	MapBuilderHelper.add_floor_stripe(self, "LeadStripe_A", Vector3(-20.0, 0.0, 8.5), Vector2(0.24, 11.0), Color(0.95, 0.42, 0.28), 0.46)
	MapBuilderHelper.add_floor_stripe(self, "LeadStripe_B", Vector3(20.0, 0.0, 8.5), Vector2(0.24, 11.0), Color(0.95, 0.42, 0.28), 0.46)

	_wall("Wall_N", Vector3(0, 3.25, -28.0), Vector3(64, 6.5, 1.0), m_wall, m_wall_trim)
	_wall("Wall_S", Vector3(0, 3.25, 28.0), Vector3(64, 6.5, 1.0), m_wall, m_wall_trim)
	_wall("Wall_W", Vector3(-32.0, 3.25, 0), Vector3(1.0, 6.5, 56), m_wall, m_wall_trim)
	_wall("Wall_E", Vector3(32.0, 3.25, 0), Vector3(1.0, 6.5, 56), m_wall, m_wall_trim)

	MapBuilderHelper.add_box(self, "Trim_N", Vector3(0, 0.55, -27.4), Vector3(62, 1.1, 0.2), m_wall_trim, true, GameEnums.LAYER_WORLD, 2.5, false)
	MapBuilderHelper.add_box(self, "Trim_S", Vector3(0, 0.55, 27.4), Vector3(62, 1.1, 0.2), m_wall_trim, true, GameEnums.LAYER_WORLD, 2.5, false)
	MapBuilderHelper.add_box(self, "Trim_W", Vector3(-31.4, 0.55, 0), Vector3(0.2, 1.1, 54), m_wall_trim, true, GameEnums.LAYER_WORLD, 2.5, false)
	MapBuilderHelper.add_box(self, "Trim_E", Vector3(31.4, 0.55, 0), Vector3(0.2, 1.1, 54), m_wall_trim, true, GameEnums.LAYER_WORLD, 2.5, false)

	for cx: float in [-31.0, 31.0]:
		for cz: float in [-27.0, 27.0]:
			MapBuilderHelper.add_box(self, "CornerCol", Vector3(cx, 3.35, cz), Vector3(1.8, 6.7, 1.8), m_pillar, true, GameEnums.LAYER_WORLD, 2.0, true)

	for bx: float in [-20.0, 0.0, 20.0]:
		MapBuilderHelper.add_box(self, "Beam", Vector3(bx, 6.25, 0), Vector3(0.45, 0.42, 54.5), m_wall_trim, false, 0, 3.0, true)
		for lz: float in [-14.0, 0.0, 14.0]:
			MapBuilderHelper.add_light_fixture(self, "BayLamp", Vector3(bx, 5.95, lz), Vector3(0.68, 0.22, 2.2), 0.0, Color(1.0, 0.94, 0.80))

	# Baseboard trims along perimeter & interior divider walls (visual only)
	MapBuilderHelper.add_trim_strip(self, "Cornice_N", Vector3(0, 6.0, -27.42), Vector3(62, 0.22, 0.16), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "Cornice_S", Vector3(0, 6.0, 27.42), Vector3(62, 0.22, 0.16), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "AttDiv_W_Base", Vector3(-11.0, 0.32, 17.5), Vector3(12.06, 0.64, 1.12), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "AttDiv_E_Base", Vector3(11.0, 0.32, 17.5), Vector3(12.06, 0.64, 1.12), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "DefDiv_W_Base", Vector3(-11.0, 0.32, -17.5), Vector3(12.06, 0.64, 1.12), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "DefDiv_E_Base", Vector3(11.0, 0.32, -17.5), Vector3(12.06, 0.64, 1.12), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "MidWall_W_S_Base", Vector3(-9.5, 0.32, 9.0), Vector3(1.32, 0.64, 10.06), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "MidWall_W_N_Base", Vector3(-9.5, 0.32, -11.5), Vector3(1.32, 0.64, 10.06), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "MidWall_E_S_Base", Vector3(9.5, 0.32, 9.0), Vector3(1.32, 0.64, 10.06), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "MidWall_E_N_Base", Vector3(9.5, 0.32, -11.5), Vector3(1.32, 0.64, 10.06), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "SiteB_Pillar_Base", Vector3(21.0, 0.35, -4.0), Vector3(2.82, 0.70, 2.82), m_wall_trim)
	MapBuilderHelper.add_trim_strip(self, "SiteB_Pillar_Band", Vector3(21.0, 3.0, -4.0), Vector3(2.74, 0.18, 2.74), m_hazard)

	_wall("AttDiv_W", Vector3(-11.0, 2.5, 17.5), Vector3(12.0, 5.0, 1.0), m_wall, m_wall_trim)
	_wall("AttDiv_E", Vector3(11.0, 2.5, 17.5), Vector3(12.0, 5.0, 1.0), m_wall, m_wall_trim)
	_crate("AttSpawnBox", Vector3(0.0, 0.7, 21.5), Vector3(2.4, 1.4, 1.6), m_crate_warm)

	_wall("DefDiv_W", Vector3(-11.0, 2.5, -17.5), Vector3(12.0, 5.0, 1.0), m_wall, m_wall_trim)
	_wall("DefDiv_E", Vector3(11.0, 2.5, -17.5), Vector3(12.0, 5.0, 1.0), m_wall, m_wall_trim)
	_crate("DefSpawnBox", Vector3(0.0, 0.7, -21.5), Vector3(2.4, 1.4, 1.6), m_crate_steel)

	_wall("MidWall_W_S", Vector3(-9.5, 2.5, 9.0), Vector3(1.2, 5.0, 10.0), m_wall, m_wall_trim)
	_wall("MidWall_W_N", Vector3(-9.5, 2.5, -11.5), Vector3(1.2, 5.0, 10.0), m_wall, m_wall_trim)
	MapBuilderHelper.add_box(self, "SiteA_Platform", Vector3(-24.5, 0.6, -4.0), Vector3(10.0, 1.2, 10.0), m_deck, true, GameEnums.LAYER_WORLD, 2.5, true)
	MapBuilderHelper.add_box(self, "SiteA_EdgeHazard", Vector3(-19.45, 1.12, -4.0), Vector3(0.14, 0.18, 10.0), m_hazard, false, 0, 1.2, false)
	MapBuilderHelper.add_ramp(self, "SiteA_RampS", Vector3(-24.5, 0.0, 3.0), Vector3(4.2, 1.2, 4.0), 0.0, m_deck, 2.0)
	MapBuilderHelper.add_ramp(self, "SiteA_RampN", Vector3(-24.5, 0.0, -11.0), Vector3(4.2, 1.2, 4.0), 180.0, m_deck, 2.0)
	_crate("SiteA_Crate1", Vector3(-22.0, 2.1, -4.0), Vector3(2.0, 1.8, 2.0), m_crate_att)
	_crate("SiteA_Crate2", Vector3(-16.5, 0.9, -1.5), Vector3(2.2, 1.8, 1.8), m_crate_warm)
	_crate("SiteA_Crate3", Vector3(-18.0, 0.7, 9.0), Vector3(1.8, 1.4, 2.2), m_crate_steel)
	_crate("SiteA_CoverBack", Vector3(-27.0, 0.9, -13.5), Vector3(2.0, 1.8, 1.4), m_crate_warm)

	_wall("MidWall_E_S", Vector3(9.5, 2.5, 9.0), Vector3(1.2, 5.0, 10.0), m_wall, m_wall_trim)
	_wall("MidWall_E_N", Vector3(9.5, 2.5, -11.5), Vector3(1.2, 5.0, 10.0), m_wall, m_wall_trim)
	_wall("SiteB_Pillar", Vector3(21.0, 3.0, -4.0), Vector3(2.6, 6.0, 2.6), m_pillar, m_wall_trim)
	_crate("SiteB_Crate1", Vector3(17.5, 0.9, -7.0), Vector3(2.4, 1.8, 1.8), m_crate_att)
	_crate("SiteB_Crate2", Vector3(25.5, 0.9, 1.0), Vector3(2.2, 1.8, 2.2), m_crate_warm)
	_crate("SiteB_Crate3", Vector3(15.5, 0.7, 8.5), Vector3(2.2, 1.4, 1.6), m_crate_steel)
	_crate("SiteB_Crate4", Vector3(24.5, 0.9, -12.5), Vector3(2.8, 1.8, 1.6), m_crate_warm)
	_wall("SiteB_BackWall", Vector3(27.5, 1.6, -4.0), Vector3(1.2, 3.2, 5.0), m_wall, m_wall_trim)

	_crate("Mid_Container", Vector3(0.0, 1.3, 0.0), Vector3(3.4, 2.6, 7.6), m_crate_steel)
	_crate("Mid_BoxS", Vector3(-4.2, 0.65, 8.2), Vector3(2.0, 1.3, 1.6), m_crate_warm)
	_crate("Mid_BoxN", Vector3(4.2, 0.65, -8.2), Vector3(2.0, 1.3, 1.6), m_crate_warm)

	var b_att_a: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AttA", Vector3(-24.0, 2.5, 17.5), Vector3(14.0, 5.0, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_att_m: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AttM", Vector3(0.0, 2.5, 17.5), Vector3(10.0, 5.0, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_att_b: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AttB", Vector3(24.0, 2.5, 17.5), Vector3(14.0, 5.0, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def_a: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_DefA", Vector3(-24.0, 2.5, -17.5), Vector3(14.0, 5.0, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def_m: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_DefM", Vector3(0.0, 2.5, -17.5), Vector3(10.0, 5.0, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def_b: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_DefB", Vector3(24.0, 2.5, -17.5), Vector3(14.0, 5.0, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	spawn_barriers = [b_att_a, b_att_m, b_att_b, b_def_a, b_def_m, b_def_b]

	site_zones = [
		{"name": "A", "pos": Vector3(-21.0, 0.0, -4.0), "size": Vector2(12.0, 12.0), "radius": 6.0},
		{"name": "B", "pos": Vector3(21.0, 0.0, -3.5), "size": Vector2(11.0, 11.0), "radius": 5.5},
	]
	MapBuilderHelper.add_site_floor_decal(self, "SITE A", Vector3(-19.5, 0.0, -4.0), Vector2(8.0, 8.0), Color(1.0, 0.34, 0.24))
	MapBuilderHelper.add_site_floor_decal(self, "SITE B", Vector3(21.0, 0.0, -3.5), Vector2(9.0, 9.0), Color(1.0, 0.34, 0.24))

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

	var att_basis: Basis = Basis(Vector3.UP, 0.0)
	attacker_spawns = [
		Transform3D(att_basis, Vector3(-4.0, 0.1, 24.0)),
		Transform3D(att_basis, Vector3(4.0, 0.1, 24.0)),
		Transform3D(att_basis, Vector3(-8.0, 0.1, 23.0)),
		Transform3D(att_basis, Vector3(8.0, 0.1, 23.0)),
		Transform3D(att_basis, Vector3(0.0, 0.1, 25.0)),
	]
	objective_spawn_pos = Vector3(0.0, 0.4, 22.8)

	var def_basis: Basis = Basis(Vector3.UP, PI)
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

	nav_waypoints = [
		Vector3(0, 0, 22), Vector3(-22, 0, 21), Vector3(22, 0, 21),
		Vector3(0, 0, 14), Vector3(-22, 0, 13), Vector3(22, 0, 13),
		Vector3(-5, 0, 0), Vector3(5, 0, 0),
		Vector3(-19, 0, -4), Vector3(21, 0, -3.5),
		Vector3(-10, 0, -2), Vector3(10, 0, -2),
		Vector3(0, 0, -14), Vector3(-22, 0, -14), Vector3(22, 0, -14),
		Vector3(0, 0, -22),
	]
