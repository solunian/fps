class_name ArenaMap
extends MapBase

func _ready() -> void:
	map_id = "arena"
	map_display_name = "Arena"
	world_bounds = Rect2(-24.0, -24.0, 48.0, 48.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material, cap_mat: Material = null) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, 2.8, true)
	if cap_mat != null:
		MapBuilderHelper.add_wall_cap(self, n + "_Cap", Vector3(pos.x, pos.y + size.y * 0.5 + 0.08, pos.z), Vector3(size.x + 0.14, 0.16, size.z + 0.14), cap_mat)
	record_wall_for_minimap(pos, size, Color(0.32, 0.37, 0.44))

func _cover(n: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var tile: float = maxf(size.x, size.y)
	MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, tile, true)
	record_wall_for_minimap(pos, size, Color(0.58, 0.48, 0.34))

func _build_map() -> void:
	var m_floor: Material = ProceduralTextures.get_material("concrete_floor")
	var m_lane: Material = ProceduralTextures.get_material("concrete_mid")
	var m_wall: Material = ProceduralTextures.get_material("wall_plaster_arena")
	var m_trim: Material = ProceduralTextures.get_material("wall_trim")
	var m_deck: Material = ProceduralTextures.get_material("deck_metal")
	var m_crate: Material = ProceduralTextures.get_material("crate_wood")
	var m_crate_att: Material = ProceduralTextures.get_material("crate_att")
	var m_pillar: Material = ProceduralTextures.get_material("pillar")
	var m_hazard: Material = ProceduralTextures.get_material("hazard_trim")

	MapBuilderHelper.add_lighting(self, Vector3(-36, 56, 0), "industrial")

	MapBuilderHelper.add_box(self, "Floor", Vector3(0, -0.5, 0), Vector3(48, 1.0, 48), m_floor, true, GameEnums.LAYER_WORLD, 4.0, false)
	MapBuilderHelper.add_box(self, "LaneFloor", Vector3(0, -0.49, -16), Vector3(34, 1.0, 12), m_lane, false, 0, 4.0, false)

	# Visual-only tactical training floor markings & distance ticks
	MapBuilderHelper.add_floor_stripe(self, "GalleryBorder_S", Vector3(0.0, 0.0, -9.95), Vector2(34.0, 0.18), Color(0.92, 0.76, 0.32), 0.52)
	MapBuilderHelper.add_floor_stripe(self, "GalleryTick_15", Vector3(0.0, 0.0, -15.0), Vector2(32.0, 0.10), Color(0.84, 0.88, 0.94), 0.24)
	MapBuilderHelper.add_floor_stripe(self, "GalleryTick_20", Vector3(0.0, 0.0, -20.0), Vector2(32.0, 0.10), Color(0.84, 0.88, 0.94), 0.24)
	for lx: float in [-8.5, 0.0, 8.5]:
		MapBuilderHelper.add_floor_stripe(self, "GalleryLaneTick", Vector3(lx, 0.0, -16.0), Vector2(0.10, 11.4), Color(0.82, 0.86, 0.92), 0.18)
	MapBuilderHelper.add_floor_stripe(self, "CenterRing_N", Vector3(0.0, 0.0, -0.45), Vector2(4.4, 0.14), Color(0.32, 0.76, 0.94), 0.36)
	MapBuilderHelper.add_floor_stripe(self, "CenterRing_S", Vector3(0.0, 0.0, 4.45), Vector2(4.4, 0.14), Color(0.32, 0.76, 0.94), 0.36)
	MapBuilderHelper.add_floor_stripe(self, "CenterRing_W", Vector3(-2.15, 0.0, 2.0), Vector2(0.14, 4.9), Color(0.32, 0.76, 0.94), 0.36)
	MapBuilderHelper.add_floor_stripe(self, "CenterRing_E", Vector3(2.15, 0.0, 2.0), Vector2(0.14, 4.9), Color(0.32, 0.76, 0.94), 0.36)

	_wall("Wall_N", Vector3(0, 3.0, -24), Vector3(48, 6.0, 1.0), m_wall, m_trim)
	_wall("Wall_S", Vector3(0, 3.0, 24), Vector3(48, 6.0, 1.0), m_wall, m_trim)
	_wall("Wall_W", Vector3(-24, 3.0, 0), Vector3(1.0, 6.0, 48), m_wall, m_trim)
	_wall("Wall_E", Vector3(24, 3.0, 0), Vector3(1.0, 6.0, 48), m_wall, m_trim)

	MapBuilderHelper.add_box(self, "Base_N", Vector3(0, 0.45, -23.4), Vector3(46.5, 0.9, 0.2), m_trim, true, GameEnums.LAYER_WORLD, 2.5, false)
	MapBuilderHelper.add_box(self, "Base_S", Vector3(0, 0.45, 23.4), Vector3(46.5, 0.9, 0.2), m_trim, true, GameEnums.LAYER_WORLD, 2.5, false)
	MapBuilderHelper.add_box(self, "Base_W", Vector3(-23.4, 0.45, 0), Vector3(0.2, 0.9, 46.5), m_trim, true, GameEnums.LAYER_WORLD, 2.5, false)
	MapBuilderHelper.add_box(self, "Base_E", Vector3(23.4, 0.45, 0), Vector3(0.2, 0.9, 46.5), m_trim, true, GameEnums.LAYER_WORLD, 2.5, false)

	_cover("CenterPillar", Vector3(0, 1.5, 2.0), Vector3(3.0, 3.0, 3.0), m_pillar)
	MapBuilderHelper.add_wall_cap(self, "CenterCap", Vector3(0, 3.08, 2.0), Vector3(3.2, 0.16, 3.2), m_trim)
	MapBuilderHelper.add_trim_strip(self, "CenterBase", Vector3(0, 0.28, 2.0), Vector3(3.22, 0.56, 3.22), m_trim)
	MapBuilderHelper.add_trim_strip(self, "CenterBand", Vector3(0, 1.55, 2.0), Vector3(3.10, 0.14, 3.10), m_hazard)
	_cover("Cover_NW", Vector3(-8.5, 0.9, -2.5), Vector3(2.2, 1.8, 2.2), m_crate)
	_cover("Cover_NE", Vector3(8.5, 0.9, -2.5), Vector3(2.2, 1.8, 2.2), m_crate)
	_cover("Cover_SW", Vector3(-8.5, 0.9, 8.5), Vector3(2.2, 1.8, 2.2), m_crate_att)
	_cover("Cover_SE", Vector3(8.5, 0.9, 8.5), Vector3(2.2, 1.8, 2.2), m_crate_att)

	_wall("Corridor_W", Vector3(-16.5, 2.2, 3.0), Vector3(1.0, 4.4, 14.0), m_wall, m_trim)
	_wall("Corridor_E", Vector3(16.5, 2.2, 3.0), Vector3(1.0, 4.4, 14.0), m_wall, m_trim)
	MapBuilderHelper.add_trim_strip(self, "Corridor_W_Base", Vector3(-16.5, 0.30, 3.0), Vector3(1.16, 0.60, 14.08), m_trim)
	MapBuilderHelper.add_trim_strip(self, "Corridor_E_Base", Vector3(16.5, 0.30, 3.0), Vector3(1.16, 0.60, 14.08), m_trim)

	# Gallery floodlight accents mounted flush to north wall (visual only)
	for gx: float in [-12.0, -4.0, 4.0, 12.0]:
		MapBuilderHelper.add_light_fixture(self, "GalleryLight", Vector3(gx, 5.25, -23.15), Vector3(2.2, 0.24, 0.62), 0.0, Color(1.0, 0.96, 0.86))
	for wx: float in [-18.0, 0.0, 18.0]:
		MapBuilderHelper.add_trim_strip(self, "WallN_Pilaster", Vector3(wx, 3.0, -23.38), Vector3(0.72, 6.0, 0.24), m_trim)

	MapBuilderHelper.add_box(self, "SouthDeck", Vector3(0, 0.6, 18.5), Vector3(16.0, 1.2, 6.0), m_deck, true, GameEnums.LAYER_WORLD, 2.5, true)
	MapBuilderHelper.add_box(self, "DeckHazard", Vector3(0, 1.12, 15.46), Vector3(16.0, 0.16, 0.12), m_hazard, false, 0, 1.2, false)
	MapBuilderHelper.add_ramp(self, "DeckRamp_W", Vector3(-10.0, 0.0, 18.5), Vector3(4.0, 1.2, 4.0), -90.0, m_deck, 2.0)
	MapBuilderHelper.add_ramp(self, "DeckRamp_E", Vector3(10.0, 0.0, 18.5), Vector3(4.0, 1.2, 4.0), 90.0, m_deck, 2.0)

	if GameState.game_mode == GameEnums.GameModeType.PRACTICE:
		_cover("RangeDesk", Vector3(0, 0.5, -8.5), Vector3(18.0, 1.0, 0.8), m_pillar)
		MapBuilderHelper.add_callout_sign(self, "PRACTICE RANGE — SHOOTING GALLERY", Vector3(0, 4.2, -23.0), 0.0, Color(1.0, 0.86, 0.36))
		_spawn_practice_targets()

	callouts = [
		{"name": "Center", "pos": Vector3(0, 0, 2)},
		{"name": "Gallery", "pos": Vector3(0, 0, -16)},
		{"name": "West Lane", "pos": Vector3(-20, 0, 3)},
		{"name": "East Lane", "pos": Vector3(20, 0, 3)},
		{"name": "South Deck", "pos": Vector3(0, 1.2, 18.5)},
	]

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

	for i: int in range(2):
		var mt: PracticeTarget = PracticeTarget.new()
		add_child(mt)
		mt.setup(Vector3(0.0, 0.0, -19.5 - float(i) * 2.2), true, 5.5, float(i) * 2.1)
		practice_targets.append(mt)
