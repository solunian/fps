class_name DocksideMap
extends MapBase

func _ready() -> void:
	map_id = "dockside"
	map_display_name = "Dockside"
	world_bounds = Rect2(-19.0, -15.0, 38.0, 30.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material, cap_mat: Material = null) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, 2.8, true)
	if cap_mat != null:
		MapBuilderHelper.add_wall_cap(self, n + "_Cap", Vector3(pos.x, pos.y + size.y * 0.5 + 0.1, pos.z), Vector3(size.x + 0.18, 0.2, size.z + 0.18), cap_mat)
	record_wall_for_minimap(pos, size, Color(0.28, 0.34, 0.40))

func _container(n: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, 2.6, true)
	record_wall_for_minimap(pos, size, Color(0.20, 0.44, 0.48))

func _build_map() -> void:
	var m_floor: Material = ProceduralTextures.get_material("dock_asphalt")
	var m_deck: Material = ProceduralTextures.get_material("deck_metal")
	var m_wall: Material = ProceduralTextures.get_material("wall_plaster_arena")
	var m_trim: Material = ProceduralTextures.get_material("wall_trim")
	var m_teal: Material = ProceduralTextures.get_material("dock_container_teal")
	var m_ochre: Material = ProceduralTextures.get_material("dock_container_ochre")
	var m_att: Material = ProceduralTextures.get_material("crate_att")
	var m_hazard: Material = ProceduralTextures.get_material("hazard_trim")
	var m_barrier: Material = ProceduralTextures.get_material("barrier_shader")

	MapBuilderHelper.add_lighting(self, Vector3(-48, 34, 0), "coastal")

	# Compact 38x30 industrial container yard
	MapBuilderHelper.add_box(self, "Floor", Vector3(0, -0.5, 0), Vector3(38, 1.0, 30), m_floor, true, GameEnums.LAYER_WORLD, 4.0, false)

	# Visual-only harbor asphalt parking bay & lane markings
	MapBuilderHelper.add_floor_stripe(self, "AisleCenter", Vector3(0.0, 0.0, 0.0), Vector2(0.16, 26.0), Color(0.88, 0.82, 0.56), 0.34)
	MapBuilderHelper.add_floor_stripe(self, "BayLine_SW", Vector3(-10.5, 0.0, 8.75), Vector2(6.8, 0.14), Color(0.92, 0.72, 0.24), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "BayLine_SE", Vector3(10.5, 0.0, 8.75), Vector2(6.8, 0.14), Color(0.92, 0.72, 0.24), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "BayLine_NW", Vector3(-10.5, 0.0, -8.75), Vector2(6.8, 0.14), Color(0.92, 0.72, 0.24), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "BayLine_NE", Vector3(10.5, 0.0, -8.75), Vector2(6.8, 0.14), Color(0.92, 0.72, 0.24), 0.42)
	MapBuilderHelper.add_floor_stripe(self, "RampCue_W", Vector3(-10.9, 0.0, 0.0), Vector2(0.18, 5.2), Color(0.94, 0.74, 0.24), 0.48)
	MapBuilderHelper.add_floor_stripe(self, "RampCue_E", Vector3(10.9, 0.0, 0.0), Vector2(0.18, 5.2), Color(0.94, 0.74, 0.24), 0.48)

	# Perimeter harbor floodlight brackets & baseboard trim (visual only)
	for lx: float in [-11.0, 0.0, 11.0]:
		MapBuilderHelper.add_light_fixture(self, "DockLamp_N", Vector3(lx, 5.25, -14.22), Vector3(1.8, 0.24, 0.56), 0.0, Color(0.98, 0.95, 0.86))
		MapBuilderHelper.add_light_fixture(self, "DockLamp_S", Vector3(lx, 5.25, 14.22), Vector3(1.8, 0.24, 0.56), 0.0, Color(0.98, 0.95, 0.86))
	MapBuilderHelper.add_trim_strip(self, "DockBase_N", Vector3(0, 0.34, -14.42), Vector3(36.8, 0.68, 0.18), m_trim)
	MapBuilderHelper.add_trim_strip(self, "DockBase_S", Vector3(0, 0.34, 14.42), Vector3(36.8, 0.68, 0.18), m_trim)
	MapBuilderHelper.add_trim_strip(self, "DockBase_W", Vector3(-18.42, 0.34, 0), Vector3(0.18, 0.68, 28.8), m_trim)
	MapBuilderHelper.add_trim_strip(self, "DockBase_E", Vector3(18.42, 0.34, 0), Vector3(0.18, 0.68, 28.8), m_trim)

	_wall("Wall_N", Vector3(0, 3.0, -15.0), Vector3(38, 6.0, 1.0), m_wall, m_trim)
	_wall("Wall_S", Vector3(0, 3.0, 15.0), Vector3(38, 6.0, 1.0), m_wall, m_trim)
	_wall("Wall_W", Vector3(-19.0, 3.0, 0), Vector3(1.0, 6.0, 30), m_wall, m_trim)
	_wall("Wall_E", Vector3(19.0, 3.0, 0), Vector3(1.0, 6.0, 30), m_wall, m_trim)

	# Central raised shipping deck bridge running East-West
	MapBuilderHelper.add_box(self, "CenterDeck", Vector3(0.0, 0.7, 0.0), Vector3(12.0, 1.4, 5.2), m_deck, true, GameEnums.LAYER_WORLD, 2.4, true)
	MapBuilderHelper.add_box(self, "DeckHazard_S", Vector3(0.0, 1.32, 2.55), Vector3(12.0, 0.16, 0.16), m_hazard, false, 0, 1.4, false)
	MapBuilderHelper.add_box(self, "DeckHazard_N", Vector3(0.0, 1.32, -2.55), Vector3(12.0, 0.16, 0.16), m_hazard, false, 0, 1.4, false)
	MapBuilderHelper.add_ramp(self, "DeckRamp_W", Vector3(-8.2, 0.0, 0.0), Vector3(5.2, 1.4, 4.4), -90.0, m_deck, 2.0)
	MapBuilderHelper.add_ramp(self, "DeckRamp_E", Vector3(8.2, 0.0, 0.0), Vector3(5.2, 1.4, 4.4), 90.0, m_deck, 2.0)

	# Symmetrical shipping containers for snappy jiggle-peek duels
	_container("Cont_SW", Vector3(-10.5, 1.35, 7.2), Vector3(6.2, 2.7, 2.4), m_teal)
	_container("Cont_SE", Vector3(10.5, 1.35, 7.2), Vector3(6.2, 2.7, 2.4), m_ochre)
	_container("Cont_NW", Vector3(-10.5, 1.35, -7.2), Vector3(6.2, 2.7, 2.4), m_ochre)
	_container("Cont_NE", Vector3(10.5, 1.35, -7.2), Vector3(6.2, 2.7, 2.4), m_teal)

	# Low cover crates flanking center bridge
	_container("Crate_S_Mid", Vector3(0.0, 0.75, 6.2), Vector3(2.8, 1.5, 1.6), m_att)
	_container("Crate_N_Mid", Vector3(0.0, 0.75, -6.2), Vector3(2.8, 1.5, 1.6), m_att)

	# Prep barriers
	var b_att: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_Att", Vector3(0.0, 2.2, 9.2), Vector3(36.0, 4.4, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_Def", Vector3(0.0, 2.2, -9.2), Vector3(36.0, 4.4, 0.3), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	spawn_barriers = [b_att, b_def]

	MapBuilderHelper.add_callout_sign(self, "BRIDGE", Vector3(0.0, 3.8, 2.0), 0.0, Color(1.0, 0.86, 0.42))
	MapBuilderHelper.add_callout_sign(self, "BRIDGE", Vector3(0.0, 3.8, -2.0), 180.0, Color(1.0, 0.86, 0.42))

	callouts = [
		{"name": "South Dock", "pos": Vector3(0, 0, 12)},
		{"name": "North Dock", "pos": Vector3(0, 0, -12)},
		{"name": "Bridge", "pos": Vector3(0, 1.4, 0)},
		{"name": "West Yard", "pos": Vector3(-15, 0, 0)},
		{"name": "East Yard", "pos": Vector3(15, 0, 0)},
	]

	var att_basis: Basis = Basis(Vector3.UP, 0.0)
	attacker_spawns = [
		Transform3D(att_basis, Vector3(-3.5, 0.1, 12.2)),
		Transform3D(att_basis, Vector3(3.5, 0.1, 12.2)),
		Transform3D(att_basis, Vector3(0.0, 0.1, 13.0)),
		Transform3D(att_basis, Vector3(-8.0, 0.1, 12.2)),
		Transform3D(att_basis, Vector3(8.0, 0.1, 12.2)),
	]

	var def_basis: Basis = Basis(Vector3.UP, PI)
	defender_spawns = [
		Transform3D(def_basis, Vector3(-3.5, 0.1, -12.2)),
		Transform3D(def_basis, Vector3(3.5, 0.1, -12.2)),
		Transform3D(def_basis, Vector3(0.0, 0.1, -13.0)),
		Transform3D(def_basis, Vector3(-8.0, 0.1, -12.2)),
		Transform3D(def_basis, Vector3(8.0, 0.1, -12.2)),
	]

	deathmatch_spawns = [
		Transform3D(att_basis, Vector3(0.0, 0.1, 11.5)),
		Transform3D(def_basis, Vector3(0.0, 0.1, -11.5)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-15.5, 0.1, 0.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(15.5, 0.1, 0.0)),
		Transform3D(att_basis, Vector3(-14.0, 0.1, 11.0)),
		Transform3D(att_basis, Vector3(14.0, 0.1, 11.0)),
		Transform3D(def_basis, Vector3(-14.0, 0.1, -11.0)),
		Transform3D(def_basis, Vector3(14.0, 0.1, -11.0)),
	]

	nav_waypoints = [
		Vector3(0, 0, 11), Vector3(-14, 0, 10), Vector3(14, 0, 10),
		Vector3(-15, 0, 0), Vector3(0, 1.4, 0), Vector3(15, 0, 0),
		Vector3(-4, 0, 4.5), Vector3(4, 0, 4.5),
		Vector3(-4, 0, -4.5), Vector3(4, 0, -4.5),
		Vector3(-14, 0, -10), Vector3(14, 0, -10), Vector3(0, 0, -11),
	]
