class_name CourtyardMap
extends MapBase

func _ready() -> void:
	map_id = "courtyard"
	map_display_name = "Courtyard"
	world_bounds = Rect2(-18.0, -16.0, 36.0, 32.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material, cap_mat: Material = null) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, 2.8, true)
	if cap_mat != null:
		MapBuilderHelper.add_wall_cap(self, n + "_Cap", Vector3(pos.x, pos.y + size.y * 0.5 + 0.12, pos.z), Vector3(size.x + 0.22, 0.24, size.z + 0.22), cap_mat)
	record_wall_for_minimap(pos, size, Color(0.50, 0.44, 0.36))

func _cover(n: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, maxf(size.x, size.y), true)
	record_wall_for_minimap(pos, size, Color(0.24, 0.48, 0.50))

func _build_map() -> void:
	var m_cobble: Material = ProceduralTextures.get_material("ascent_cobble")
	var m_stone: Material = ProceduralTextures.get_material("ascent_stone_light")
	var m_stucco: Material = ProceduralTextures.get_material("ascent_stucco_cream")
	var m_stucco_warm: Material = ProceduralTextures.get_material("ascent_stucco_warm")
	var m_roof: Material = ProceduralTextures.get_material("ascent_terracotta")
	var m_teal: Material = ProceduralTextures.get_material("ascent_teal_accent")
	var m_wood: Material = ProceduralTextures.get_material("ascent_wood_beam")
	var m_foliage: Material = ProceduralTextures.get_material("ascent_foliage")
	var m_crate: Material = ProceduralTextures.get_material("crate_wood")
	var m_barrier: Material = ProceduralTextures.get_material("barrier_shader")

	MapBuilderHelper.add_lighting(self, Vector3(-40, 44, 0), "mediterranean")

	# Compact 36x32 cobblestone piazza
	MapBuilderHelper.add_box(self, "Floor", Vector3(0, -0.5, 0), Vector3(36, 1.0, 32), m_cobble, true, GameEnums.LAYER_WORLD, 3.5, false)
	MapBuilderHelper.add_box(self, "FloorCenter", Vector3(0, -0.49, 0), Vector3(14, 1.0, 14), m_stone, false, 0, 3.5, false)
	# Visual-only inlaid courtyard border stripes
	MapBuilderHelper.add_floor_stripe(self, "CenterFrame_N", Vector3(0.0, 0.0, -7.02), Vector2(14.3, 0.20), Color(0.22, 0.44, 0.46), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "CenterFrame_S", Vector3(0.0, 0.0, 7.02), Vector2(14.3, 0.20), Color(0.22, 0.44, 0.46), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "CenterFrame_W", Vector3(-7.02, 0.0, 0.0), Vector2(0.20, 14.3), Color(0.22, 0.44, 0.46), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "CenterFrame_E", Vector3(7.02, 0.0, 0.0), Vector2(0.20, 14.3), Color(0.22, 0.44, 0.46), 0.42)

	_wall("Wall_N", Vector3(0, 3.0, -16.0), Vector3(36, 6.0, 1.2), m_stucco, m_roof)
	_wall("Wall_S", Vector3(0, 3.0, 16.0), Vector3(36, 6.0, 1.2), m_stucco, m_roof)
	_wall("Wall_W", Vector3(-18.0, 3.0, 0), Vector3(1.2, 6.0, 32), m_stucco_warm, m_roof)
	_wall("Wall_E", Vector3(18.0, 3.0, 0), Vector3(1.2, 6.0, 32), m_stucco_warm, m_roof)

	# Symmetrical spawn dividers creating Mid + West/East duel lanes
	_wall("Div_S_W", Vector3(-7.0, 2.2, 9.5), Vector3(5.0, 4.4, 1.0), m_stucco, m_roof)
	_wall("Div_S_E", Vector3(7.0, 2.2, 9.5), Vector3(5.0, 4.4, 1.0), m_stucco, m_roof)
	_wall("Div_N_W", Vector3(-7.0, 2.2, -9.5), Vector3(5.0, 4.4, 1.0), m_stucco, m_roof)
	_wall("Div_N_E", Vector3(7.0, 2.2, -9.5), Vector3(5.0, 4.4, 1.0), m_stucco, m_roof)
	MapBuilderHelper.add_trim_strip(self, "Div_S_W_Base", Vector3(-7.0, 0.34, 9.5), Vector3(5.12, 0.68, 1.14), m_stone)
	MapBuilderHelper.add_trim_strip(self, "Div_S_E_Base", Vector3(7.0, 0.34, 9.5), Vector3(5.12, 0.68, 1.14), m_stone)
	MapBuilderHelper.add_trim_strip(self, "Div_N_W_Base", Vector3(-7.0, 0.34, -9.5), Vector3(5.12, 0.68, 1.14), m_stone)
	MapBuilderHelper.add_trim_strip(self, "Div_N_E_Base", Vector3(7.0, 0.34, -9.5), Vector3(5.12, 0.68, 1.14), m_stone)

	# Central fountain pillar + dual half-cover boxes
	_cover("Center_Base", Vector3(0.0, 0.55, 0.0), Vector3(3.4, 1.1, 3.4), m_stone)
	MapBuilderHelper.add_floor_stripe(self, "Center_Water", Vector3(0.0, 1.10, 0.0), Vector2(2.7, 2.7), Color(0.18, 0.56, 0.68), 0.78)
	_wall("Center_Pillar", Vector3(0.0, 1.75, 0.0), Vector3(1.5, 2.4, 1.5), m_stucco, m_teal)
	MapBuilderHelper.add_trim_strip(self, "Center_Band", Vector3(0.0, 2.0, 0.0), Vector3(1.62, 0.16, 1.62), m_teal)
	_cover("Box_SW", Vector3(-11.5, 0.85, 3.8), Vector3(2.2, 1.7, 1.8), m_crate)
	_cover("Box_SE", Vector3(11.5, 0.85, 3.8), Vector3(2.2, 1.7, 1.8), m_crate)
	_cover("Box_NW", Vector3(-11.5, 0.85, -3.8), Vector3(2.2, 1.7, 1.8), m_crate)
	_cover("Box_NE", Vector3(11.5, 0.85, -3.8), Vector3(2.2, 1.7, 1.8), m_crate)

	# Elevated flank alcoves on West & East edges
	MapBuilderHelper.add_box(self, "WestLedge", Vector3(-15.0, 0.55, 0.0), Vector3(4.8, 1.1, 7.0), m_stone, true, GameEnums.LAYER_WORLD, 2.2, true)
	MapBuilderHelper.add_ramp(self, "WestRamp_S", Vector3(-15.0, 0.0, 5.2), Vector3(4.8, 1.1, 3.4), 0.0, m_stone, 2.0)
	MapBuilderHelper.add_ramp(self, "WestRamp_N", Vector3(-15.0, 0.0, -5.2), Vector3(4.8, 1.1, 3.4), 180.0, m_stone, 2.0)

	MapBuilderHelper.add_box(self, "EastLedge", Vector3(15.0, 0.55, 0.0), Vector3(4.8, 1.1, 7.0), m_stone, true, GameEnums.LAYER_WORLD, 2.2, true)
	MapBuilderHelper.add_ramp(self, "EastRamp_S", Vector3(15.0, 0.0, 5.2), Vector3(4.8, 1.1, 3.4), 0.0, m_stone, 2.0)
	MapBuilderHelper.add_ramp(self, "EastRamp_N", Vector3(15.0, 0.0, -5.2), Vector3(4.8, 1.1, 3.4), 180.0, m_stone, 2.0)

	# Accent cypress trees in back corners with stone planter curb & tapered canopy
	for tx: float in [-15.5, 15.5]:
		for tz: float in [-13.5, 13.5]:
			MapBuilderHelper.add_box(self, "Tree_T", Vector3(tx, 1.2, tz), Vector3(0.45, 2.4, 0.45), m_wood, true, GameEnums.LAYER_WORLD, 1.4, true)
			MapBuilderHelper.add_box(self, "Tree_Planter", Vector3(tx, 0.22, tz), Vector3(1.55, 0.44, 1.55), m_stone, true, GameEnums.LAYER_WORLD, 2.5, true)
			MapBuilderHelper.add_box(self, "Tree_C1", Vector3(tx, 2.95, tz), Vector3(1.65, 1.7, 1.65), m_foliage, false, 0, 1.5, true)
			MapBuilderHelper.add_box(self, "Tree_C2", Vector3(tx, 4.25, tz), Vector3(1.15, 1.5, 1.15), m_foliage, false, 0, 1.3, true)
			MapBuilderHelper.add_box(self, "Tree_C3", Vector3(tx, 5.20, tz), Vector3(0.60, 0.9, 0.60), m_foliage, false, 0, 1.1, true)
	for lx: float in [-4.5, 4.5]:
		MapBuilderHelper.add_light_fixture(self, "Lantern_S", Vector3(lx, 3.8, 8.82), Vector3(0.42, 0.26, 0.34), 0.0, Color(1.0, 0.88, 0.62))
		MapBuilderHelper.add_light_fixture(self, "Lantern_N", Vector3(lx, 3.8, -8.82), Vector3(0.42, 0.26, 0.34), 0.0, Color(1.0, 0.88, 0.62))

	# Prep barriers for Skirmish
	var b_att: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_Att", Vector3(0.0, 2.2, 9.5), Vector3(34.0, 4.4, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_Def", Vector3(0.0, 2.2, -9.5), Vector3(34.0, 4.4, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	spawn_barriers = [b_att, b_def]

	MapBuilderHelper.add_callout_sign(self, "MID", Vector3(0.0, 3.6, 8.8), 0.0, Color(1.0, 0.90, 0.72))
	MapBuilderHelper.add_callout_sign(self, "MID", Vector3(0.0, 3.6, -8.8), 180.0, Color(1.0, 0.90, 0.72))

	callouts = [
		{"name": "South Spawn", "pos": Vector3(0, 0, 13)},
		{"name": "North Spawn", "pos": Vector3(0, 0, -13)},
		{"name": "Fountain", "pos": Vector3(0, 0, 0)},
		{"name": "West Ledge", "pos": Vector3(-15, 1.1, 0)},
		{"name": "East Ledge", "pos": Vector3(15, 1.1, 0)},
	]

	var att_basis: Basis = Basis(Vector3.UP, 0.0)
	attacker_spawns = [
		Transform3D(att_basis, Vector3(-3.0, 0.1, 13.0)),
		Transform3D(att_basis, Vector3(3.0, 0.1, 13.0)),
		Transform3D(att_basis, Vector3(0.0, 0.1, 14.0)),
		Transform3D(att_basis, Vector3(-7.0, 0.1, 13.0)),
		Transform3D(att_basis, Vector3(7.0, 0.1, 13.0)),
	]

	var def_basis: Basis = Basis(Vector3.UP, PI)
	defender_spawns = [
		Transform3D(def_basis, Vector3(-3.0, 0.1, -13.0)),
		Transform3D(def_basis, Vector3(3.0, 0.1, -13.0)),
		Transform3D(def_basis, Vector3(0.0, 0.1, -14.0)),
		Transform3D(def_basis, Vector3(-7.0, 0.1, -13.0)),
		Transform3D(def_basis, Vector3(7.0, 0.1, -13.0)),
	]

	deathmatch_spawns = [
		Transform3D(att_basis, Vector3(0.0, 0.1, 12.5)),
		Transform3D(def_basis, Vector3(0.0, 0.1, -12.5)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-14.5, 1.2, 0.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(14.5, 1.2, 0.0)),
		Transform3D(att_basis, Vector3(-12.0, 0.1, 11.0)),
		Transform3D(att_basis, Vector3(12.0, 0.1, 11.0)),
		Transform3D(def_basis, Vector3(-12.0, 0.1, -11.0)),
		Transform3D(def_basis, Vector3(12.0, 0.1, -11.0)),
	]

	nav_waypoints = [
		Vector3(0, 0, 12), Vector3(-12, 0, 10), Vector3(12, 0, 10),
		Vector3(-6, 0, 3), Vector3(6, 0, 3),
		Vector3(-15, 1.1, 0), Vector3(15, 1.1, 0),
		Vector3(-6, 0, -3), Vector3(6, 0, -3),
		Vector3(-12, 0, -10), Vector3(12, 0, -10), Vector3(0, 0, -12),
	]
