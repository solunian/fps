class_name AscentMap
extends MapBase

const CELL: float = 2.0
const GRID_MIN_X: int = -56
const GRID_MIN_Z: int = -60
const GRID_COLS: int = 58 # x in [-56, 60)
const GRID_ROWS: int = 60 # z in [-60, 60)

func _ready() -> void:
	map_id = "ascent"
	map_display_name = "Ascent"
	world_bounds = Rect2(-56.0, -60.0, 114.0, 120.0)
	_build_map()

func _wall(n: String, pos: Vector3, size: Vector3, mat: Material, cap_mat: Material = null, record_mini: bool = true) -> StaticBody3D:
	var b: StaticBody3D = MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, 3.2, true)
	if cap_mat != null:
		MapBuilderHelper.add_wall_cap(self, n + "_Cap", Vector3(pos.x, pos.y + size.y * 0.5 + 0.14, pos.z), Vector3(size.x + 0.28, 0.28, size.z + 0.28), cap_mat)
	if record_mini:
		record_wall_for_minimap(pos, size, Color(0.46, 0.42, 0.37))
	return b

func _crate(n: String, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var tile: float = clampf(maxf(size.x, size.y), 1.8, 3.0)
	var b: StaticBody3D = MapBuilderHelper.add_box(self, n, pos, size, mat, true, GameEnums.LAYER_WORLD, tile, true)
	record_wall_for_minimap(pos, size, Color(0.24, 0.48, 0.50))
	return b

func _roof_overhang(n: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	MapBuilderHelper.add_box(self, n, pos, size, mat, false, 0, 2.4, true)

func _cypress_tree(n: String, base_pos: Vector3, trunk_mat: Material, foliage_mat: Material) -> void:
	MapBuilderHelper.add_box(self, n + "_Trunk", base_pos + Vector3(0.0, 1.4, 0.0), Vector3(0.55, 2.8, 0.55), trunk_mat, true, GameEnums.LAYER_WORLD, 1.5, true)
	var curb_mat: Material = ProceduralTextures.get_material("ascent_stone_light")
	MapBuilderHelper.add_box(self, n + "_Planter", base_pos + Vector3(0.0, 0.24, 0.0), Vector3(1.85, 0.48, 1.85), curb_mat, true, GameEnums.LAYER_WORLD, 2.5, true)
	MapBuilderHelper.add_box(self, n + "_Crown1", base_pos + Vector3(0.0, 3.3, 0.0), Vector3(1.95, 1.9, 1.95), foliage_mat, false, 0, 1.8, true)
	MapBuilderHelper.add_box(self, n + "_Crown2", base_pos + Vector3(0.0, 4.9, 0.0), Vector3(1.50, 1.9, 1.50), foliage_mat, false, 0, 1.6, true)
	MapBuilderHelper.add_box(self, n + "_Crown3", base_pos + Vector3(0.0, 6.25, 0.0), Vector3(0.95, 1.6, 0.95), foliage_mat, false, 0, 1.4, true)
	MapBuilderHelper.add_box(self, n + "_Tip", base_pos + Vector3(0.0, 7.25, 0.0), Vector3(0.50, 0.95, 0.50), foliage_mat, false, 0, 1.2, true)
	record_wall_for_minimap(base_pos + Vector3(0.0, 1.4, 0.0), Vector3(1.2, 2.8, 1.2), Color(0.22, 0.46, 0.25))

func _carve_rect(grid: PackedByteArray, x0: int, z0: int, x1: int, z1: int) -> void:
	var c0: int = clampi(int((x0 - GRID_MIN_X) / CELL), 0, GRID_COLS)
	var c1: int = clampi(int((x1 - GRID_MIN_X) / CELL), 0, GRID_COLS)
	var r0: int = clampi(int((z0 - GRID_MIN_Z) / CELL), 0, GRID_ROWS)
	var r1: int = clampi(int((z1 - GRID_MIN_Z) / CELL), 0, GRID_ROWS)
	for r: int in range(r0, r1):
		for c: int in range(c0, c1):
			grid[r * GRID_COLS + c] = 1

func _add_region_floor(n: String, x0: float, z0: float, x1: float, z1: float, y: float, mat: Material) -> void:
	var cx: float = (x0 + x1) * 0.5
	var cz: float = (z0 + z1) * 0.5
	MapBuilderHelper.add_box(self, n, Vector3(cx, y - 0.5, cz), Vector3(x1 - x0, 1.0, z1 - z0), mat, false, 0, 4.0, false)

func _emit_merged_perimeter_walls(grid: PackedByteArray, mat: Material, cap_mat: Material) -> void:
	var wall_mask: PackedByteArray = PackedByteArray()
	wall_mask.resize(GRID_COLS * GRID_ROWS)
	wall_mask.fill(0)

	# Mark any unwalkable cell adjacent (8-way) to a walkable cell as a perimeter wall.
	for r: int in range(GRID_ROWS):
		for c: int in range(GRID_COLS):
			if grid[r * GRID_COLS + c] != 0:
				continue
			var touches_floor: bool = false
			for dr: int in range(-1, 2):
				for dc: int in range(-1, 2):
					if dr == 0 and dc == 0:
						continue
					var nr: int = r + dr
					var nc: int = c + dc
					if nr >= 0 and nr < GRID_ROWS and nc >= 0 and nc < GRID_COLS:
						if grid[nr * GRID_COLS + nc] == 1:
							touches_floor = true
							break
				if touches_floor:
					break
			if touches_floor:
				wall_mask[r * GRID_COLS + c] = 1

	# Greedy horizontal run merge for low draw call count and crisp minimap edges.
	var wall_idx: int = 0
	for r: int in range(GRID_ROWS):
		var c: int = 0
		while c < GRID_COLS:
			if wall_mask[r * GRID_COLS + c] == 0:
				c += 1
				continue
			var start_c: int = c
			while c < GRID_COLS and wall_mask[r * GRID_COLS + c] == 1:
				c += 1
			var run_len: int = c - start_c
			var wx: float = GRID_MIN_X + (start_c + run_len * 0.5) * CELL
			var wz: float = GRID_MIN_Z + (r + 0.5) * CELL
			var w: float = run_len * CELL
			wall_idx += 1
			var use_mat: Material = mat
			_wall("PWall_%d" % wall_idx, Vector3(wx, 4.0, wz), Vector3(w, 8.0, CELL), use_mat, cap_mat, true)

func _build_map() -> void:
	var m_cobble: Material = ProceduralTextures.get_material("ascent_cobble")
	var m_stone: Material = ProceduralTextures.get_material("ascent_stone_light")
	var m_stucco: Material = ProceduralTextures.get_material("ascent_stucco_cream")
	var m_stucco_warm: Material = ProceduralTextures.get_material("ascent_stucco_warm")
	var m_roof: Material = ProceduralTextures.get_material("ascent_terracotta")
	var m_trim: Material = ProceduralTextures.get_material("ascent_slate_trim")
	var m_teal: Material = ProceduralTextures.get_material("ascent_teal_accent")
	var m_wood: Material = ProceduralTextures.get_material("ascent_wood_beam")
	var m_foliage: Material = ProceduralTextures.get_material("ascent_foliage")
	var m_crate_wood: Material = ProceduralTextures.get_material("crate_wood")
	var m_barrier: Material = ProceduralTextures.get_material("barrier_shader")
	var m_hazard: Material = ProceduralTextures.get_material("hazard_trim")

	MapBuilderHelper.add_lighting(self, Vector3(-42, 48, 0), "mediterranean")

	# Solid base collision floor beneath the entire map footprint
	MapBuilderHelper.add_box(self, "Floor_Base", Vector3(1.0, -0.5, 0.0), Vector3(116.0, 1.0, 120.0), m_cobble, true, GameEnums.LAYER_WORLD, 4.0, false)

	# Carve the exact Ascent floorplan matching the top-down schematic (B = West, A = East)
	var grid: PackedByteArray = PackedByteArray()
	grid.resize(GRID_COLS * GRID_ROWS)
	grid.fill(0)

	# North / Defender side
	_carve_rect(grid, -4, -56, 14, -38)   # Defender Spawn
	_carve_rect(grid, -26, -46, -4, -38)  # Def -> B Hall
	_carve_rect(grid, -26, -38, -16, -34) # Def -> B Entry
	_carve_rect(grid, -4, -38, 10, -28)   # Def -> Mid Plaza
	_carve_rect(grid, -6, -28, 6, -18)    # Mid Plaza
	_carve_rect(grid, -16, -30, -6, -18)  # Mid Market

	# West / B Site & B Lobby
	_carve_rect(grid, -52, -34, -42, -22) # B Boat House
	_carve_rect(grid, -42, -36, -16, -18) # B Site
	_carve_rect(grid, -34, -18, -18, -4)  # B Main
	_carve_rect(grid, -36, -4, -20, 14)   # B Lobby
	_carve_rect(grid, -30, 14, -20, 36)   # B Lobby -> Attacker Spawn

	# Center / Mid
	_carve_rect(grid, -10, -18, 6, -8)    # Mid Bottom
	_carve_rect(grid, -10, -8, 8, 10)     # Mid Courtyard
	_carve_rect(grid, -20, 0, -10, 8)     # Mid Link
	_carve_rect(grid, 4, -8, 12, 18)      # Mid Catwalk
	_carve_rect(grid, 4, 14, 18, 22)      # Mid Top
	_carve_rect(grid, 12, -8, 22, -2)     # Mid Cubby

	# East / A Site, Garden, Tree, Main, Wine, Lobby
	_carve_rect(grid, 14, -46, 30, -38)   # Def -> A Hall
	_carve_rect(grid, 14, -38, 20, -28)   # Def -> Garden
	_carve_rect(grid, 24, -38, 32, -28)   # A Window
	_carve_rect(grid, 16, -28, 26, -18)   # A Garden
	_carve_rect(grid, 30, -36, 50, -28)   # A Rafters
	_carve_rect(grid, 14, -18, 28, -8)    # A Tree
	_carve_rect(grid, 28, -28, 50, -8)    # A Site
	_carve_rect(grid, 22, -8, 42, 0)      # A Main
	_carve_rect(grid, 42, -8, 52, 0)      # A Wine
	_carve_rect(grid, 22, 0, 32, 8)       # A Main -> A Lobby
	_carve_rect(grid, 18, 8, 32, 24)      # A Lobby
	_carve_rect(grid, 14, 24, 24, 32)     # A Lobby -> Attacker Spawn

	# South / Attacker Spawn
	_carve_rect(grid, -24, 30, 24, 44)    # Attacker Spawn
	_carve_rect(grid, -18, 44, -4, 54)    # Attacker Spawn south alcove

	# Visual floor zones for readability
	_add_region_floor("Floor_DefSpawn", -4, -56, 14, -38, 0.012, m_stone)
	_add_region_floor("Floor_AttSpawn", -24, 30, 24, 44, 0.012, m_stone)
	_add_region_floor("Floor_BSite", -42, -36, -16, -18, 0.012, m_stone)
	_add_region_floor("Floor_ASite", 28, -28, 50, -8, 0.012, m_stone)
	_add_region_floor("Floor_MidPlaza", -6, -28, 6, -18, 0.012, m_stone)
	_add_region_floor("Floor_MidCourt", -10, -8, 8, 10, 0.012, m_stone)
	_add_region_floor("Floor_BLobby", -36, -4, -20, 14, 0.012, m_stone)
	_add_region_floor("Floor_ALobby", 18, 8, 32, 24, 0.012, m_stone)

	# Perimeter stucco walls with terracotta roof caps derived directly from the carved grid
	_emit_merged_perimeter_walls(grid, m_stucco, m_roof)

	# === INTERIOR CHOKE DIVIDERS (preserving exact schematic doorways) ===
	# B Site <-> B Main: two choke doorways at x=[-34,-29] and x=[-25,-18]
	_wall("B_MainPillar", Vector3(-27.0, 3.6, -18.0), Vector3(4.0, 7.2, 1.8), m_stucco_warm, m_roof)
	_roof_overhang("B_MainLintel", Vector3(-26.0, 6.8, -18.0), Vector3(16.0, 1.0, 2.2), m_stucco_warm)

	# Mid Market <-> Mid Bottom solid wall (market opens only to Mid Plaza and B Site)
	_wall("Market_SouthWall", Vector3(-11.0, 3.6, -18.0), Vector3(10.0, 7.2, 1.8), m_stucco_warm, m_roof)
	# Mid Plaza doorway frame
	_roof_overhang("MidPlaza_Arch", Vector3(0.0, 6.8, -18.0), Vector3(12.0, 1.0, 2.2), m_stucco)

	# Mid Cubby <-> A Tree: narrow doorway at x=[16, 22]
	_wall("Tree_CubbyWallW", Vector3(14.0, 3.4, -8.0), Vector3(4.0, 6.8, 1.6), m_stucco, m_roof)
	_wall("Tree_CubbyWallE", Vector3(25.0, 3.4, -8.0), Vector3(6.0, 6.8, 1.6), m_stucco, m_roof)

	# A Site <-> A Main: doorway at x=[34, 42]
	_wall("A_MainWallW", Vector3(31.0, 3.6, -8.0), Vector3(6.0, 7.2, 1.6), m_stucco_warm, m_roof)
	_roof_overhang("A_MainLintel", Vector3(38.0, 6.8, -8.0), Vector3(8.5, 1.0, 2.2), m_stucco_warm)

	# === SITE B (WEST) DETAILS ===
	# Elevated B Lane divider & platform along east edge of plant zone
	MapBuilderHelper.add_box(self, "B_LaneDeck", Vector3(-26.5, 0.55, -27.5), Vector3(3.0, 1.1, 13.0), m_wood, true, GameEnums.LAYER_WORLD, 2.2, true)
	MapBuilderHelper.add_ramp(self, "B_LaneRampS", Vector3(-26.5, 0.0, -19.5), Vector3(3.0, 1.1, 3.0), 0.0, m_wood, 2.0)
	MapBuilderHelper.add_ramp(self, "B_LaneRampN", Vector3(-26.5, 0.0, -35.5), Vector3(3.0, 1.1, 3.0), 180.0, m_wood, 2.0)
	# B Boat House overhang & interior cover
	_roof_overhang("B_BoatRoof", Vector3(-47.0, 5.2, -28.0), Vector3(10.5, 0.6, 12.6), m_roof)
	_crate("B_BoatBox", Vector3(-45.5, 0.9, -28.0), Vector3(2.4, 1.8, 2.4), m_crate_wood)
	# B Site cover (center green/teal box + logs)
	_crate("B_SiteCenterBox", Vector3(-34.5, 1.15, -26.5), Vector3(3.2, 2.3, 3.0), m_teal)
	_crate("B_SiteLogs", Vector3(-22.5, 0.9, -26.5), Vector3(2.2, 1.8, 4.2), m_crate_wood)
	_crate("B_SiteStairsBox", Vector3(-39.0, 0.95, -33.0), Vector3(2.4, 1.9, 2.0), m_crate_wood)
	_crate("B_MainBox", Vector3(-22.5, 0.9, -11.0), Vector3(2.8, 1.8, 2.2), m_crate_wood)

	# === MID MARKET / MID PLAZA / COURTYARD / CATWALK ===
	_crate("Market_Crate", Vector3(-11.0, 0.95, -24.5), Vector3(2.6, 1.9, 2.2), m_crate_wood)
	_crate("MidPlaza_Box", Vector3(3.0, 0.85, -22.5), Vector3(2.2, 1.7, 2.2), m_teal)

	# Central Mid Courtyard landmark pillar/fountain
	_crate("Mid_FountainBase", Vector3(-1.0, 0.65, 1.0), Vector3(4.6, 1.3, 4.6), m_trim)
	MapBuilderHelper.add_floor_stripe(self, "Mid_FountainWater", Vector3(-1.0, 1.30, 1.0), Vector2(3.8, 3.8), Color(0.18, 0.56, 0.68), 0.78)
	_wall("Mid_FountainSpire", Vector3(-1.0, 2.0, 1.0), Vector3(1.8, 2.6, 1.8), m_stucco, m_teal)
	_crate("MidBottom_Box", Vector3(-7.0, 0.8, -11.5), Vector3(2.2, 1.6, 2.0), m_crate_wood)
	_crate("MidLink_Box", Vector3(-14.5, 0.85, 6.0), Vector3(2.2, 1.7, 1.8), m_crate_wood)

	# Elevated Mid Catwalk along east side of Mid Courtyard
	MapBuilderHelper.add_box(self, "Catwalk_Deck", Vector3(8.0, 0.6, 4.0), Vector3(4.4, 1.2, 18.0), m_stone, true, GameEnums.LAYER_WORLD, 2.5, true)
	MapBuilderHelper.add_box(self, "Catwalk_Edge", Vector3(5.85, 1.25, 4.0), Vector3(0.22, 0.35, 18.0), m_trim, true, GameEnums.LAYER_WORLD, 2.0, false)
	MapBuilderHelper.add_ramp(self, "Catwalk_RampS", Vector3(8.0, 0.0, 15.0), Vector3(4.4, 1.2, 4.0), 0.0, m_stone, 2.2)
	MapBuilderHelper.add_ramp(self, "Catwalk_RampN", Vector3(8.0, 0.0, -7.0), Vector3(4.4, 1.2, 4.0), 180.0, m_stone, 2.2)
	_crate("MidCubby_Box", Vector3(15.0, 0.8, -3.5), Vector3(2.0, 1.6, 1.8), m_crate_wood)

	# === SITE A (EAST) DETAILS ===
	# Elevated A Rafters / Heaven overlooking A Site from North
	MapBuilderHelper.add_box(self, "A_RaftersDeck", Vector3(40.0, 1.3, -32.0), Vector3(20.0, 2.6, 8.0), m_stone, true, GameEnums.LAYER_WORLD, 2.5, true)
	MapBuilderHelper.add_box(self, "A_RaftersRail", Vector3(40.0, 2.95, -28.2), Vector3(12.0, 0.7, 0.36), m_trim, true, GameEnums.LAYER_WORLD, 2.0, true)
	MapBuilderHelper.add_box(self, "A_RaftersHazard", Vector3(40.0, 2.58, -28.05), Vector3(20.0, 0.16, 0.16), m_hazard, false, 0, 1.5, false)
	MapBuilderHelper.add_ramp(self, "A_RaftersRamp", Vector3(29.0, 0.0, -32.0), Vector3(8.0, 2.6, 5.0), -90.0, m_stone, 2.5)
	_roof_overhang("A_RaftersRoof", Vector3(40.0, 7.6, -32.0), Vector3(20.5, 0.6, 8.4), m_roof)

	# A Site iconic cover: Generator, Dice, Switch
	_crate("SiteA_Generator", Vector3(34.5, 1.4, -20.5), Vector3(3.8, 2.8, 3.8), m_teal)
	_crate("SiteA_Dice1", Vector3(42.5, 1.1, -18.5), Vector3(2.8, 2.2, 2.8), m_crate_wood)
	_crate("SiteA_Dice2", Vector3(42.5, 2.85, -18.5), Vector3(1.8, 1.3, 1.8), m_crate_wood)
	_crate("SiteA_Switch", Vector3(29.8, 1.0, -14.0), Vector3(2.2, 2.0, 1.8), m_teal)
	_crate("SiteA_WineCrate", Vector3(48.5, 0.9, -4.0), Vector3(2.4, 1.8, 2.4), m_crate_wood)
	_cypress_tree("Tree_ATree", Vector3(20.5, 0.0, -13.0), m_wood, m_foliage)
	_cypress_tree("Tree_AGarden", Vector3(18.5, 0.0, -23.0), m_wood, m_foliage)

	# Spawn props & cypress landmarks
	_crate("AttSpawn_Crate", Vector3(-6.0, 0.85, 39.0), Vector3(3.0, 1.7, 2.0), m_crate_wood)
	_cypress_tree("Tree_AttW", Vector3(-20.0, 0.0, 34.0), m_wood, m_foliage)
	_cypress_tree("Tree_AttE", Vector3(18.0, 0.0, 34.0), m_wood, m_foliage)
	_crate("DefSpawn_Cover", Vector3(5.0, 0.85, -44.0), Vector3(3.0, 1.7, 2.0), m_teal)
	_cypress_tree("Tree_DefW", Vector3(-1.0, 0.0, -52.0), m_wood, m_foliage)
	_cypress_tree("Tree_DefE", Vector3(11.0, 0.0, -52.0), m_wood, m_foliage)

	# === PREP-PHASE BARRIERS (6 barriers matching schematic cyan/red lines) ===
	var b_att_b: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_BMain", Vector3(-27.0, 3.0, -4.0), Vector3(16.0, 6.0, 0.35), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_att_ml: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_MidLink", Vector3(-20.0, 3.0, 4.0), Vector3(0.35, 6.0, 8.0), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_att_mt: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_MidTop", Vector3(18.0, 3.0, 18.0), Vector3(0.35, 6.0, 8.0), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_att_a: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_AMain", Vector3(27.0, 3.0, 8.0), Vector3(10.0, 6.0, 0.35), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def_m: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_MidPlaza", Vector3(0.0, 3.0, -18.0), Vector3(12.0, 6.0, 0.35), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	var b_def_t: StaticBody3D = MapBuilderHelper.add_box(self, "Barrier_ATree", Vector3(19.0, 3.0, -8.0), Vector3(6.0, 6.0, 0.35), m_barrier, true, GameEnums.LAYER_BARRIER, 2.0, false)
	spawn_barriers = [b_att_b, b_att_ml, b_att_mt, b_att_a, b_def_m, b_def_t]

	# === SITE ZONES & DECALS (B = West, A = East) ===
	site_zones = [
		{"name": "B", "pos": Vector3(-34.0, 0.0, -27.5), "size": Vector2(16.0, 15.0), "radius": 8.5},
		{"name": "A", "pos": Vector3(39.0, 0.0, -19.0), "size": Vector2(18.0, 16.0), "radius": 9.0},
	]
	MapBuilderHelper.add_site_floor_decal(self, "SITE B", Vector3(-34.0, 0.0, -27.5), Vector2(12.0, 12.0), Color(1.0, 0.36, 0.24))
	MapBuilderHelper.add_site_floor_decal(self, "SITE A", Vector3(39.0, 0.0, -19.0), Vector2(13.0, 13.0), Color(1.0, 0.36, 0.24))

	# === CALLOUT SIGNS ===
	MapBuilderHelper.add_callout_sign(self, "← SITE B", Vector3(-28.0, 4.6, -5.0), 0.0, Color(1.0, 0.78, 0.45))
	MapBuilderHelper.add_callout_sign(self, "SITE A →", Vector3(27.0, 4.6, 7.0), 0.0, Color(1.0, 0.78, 0.45))
	MapBuilderHelper.add_callout_sign(self, "MID COURTYARD", Vector3(-1.0, 4.6, 8.0), 0.0)
	MapBuilderHelper.add_callout_sign(self, "MID PLAZA", Vector3(0.0, 4.6, -19.0), 180.0)
	MapBuilderHelper.add_callout_sign(self, "A RAFTERS", Vector3(40.0, 5.0, -28.5), 0.0, Color(0.65, 0.92, 0.95))
	MapBuilderHelper.add_callout_sign(self, "MARKET", Vector3(-11.0, 4.2, -19.5), 90.0, Color(0.65, 0.92, 0.95))
	MapBuilderHelper.add_callout_sign(self, "CATWALK", Vector3(8.0, 3.8, 4.0), -90.0, Color(1.0, 0.90, 0.70))

	callouts = [
		{"name": "Defender Spawn", "pos": Vector3(5, 0, -47)},
		{"name": "Attacker Spawn", "pos": Vector3(-6, 0, 38)},
		{"name": "B Boat House", "pos": Vector3(-47, 0, -28)},
		{"name": "B Site", "pos": Vector3(-34, 0, -27)},
		{"name": "B Main", "pos": Vector3(-26, 0, -11)},
		{"name": "B Lobby", "pos": Vector3(-28, 0, 5)},
		{"name": "Mid Market", "pos": Vector3(-11, 0, -24)},
		{"name": "Mid Plaza", "pos": Vector3(0, 0, -23)},
		{"name": "Mid Bottom", "pos": Vector3(-2, 0, -13)},
		{"name": "Mid Courtyard", "pos": Vector3(-1, 0, 1)},
		{"name": "Mid Link", "pos": Vector3(-15, 0, 4)},
		{"name": "Mid Catwalk", "pos": Vector3(8, 1.2, 4)},
		{"name": "Mid Cubby", "pos": Vector3(17, 0, -5)},
		{"name": "Mid Top", "pos": Vector3(11, 0, 18)},
		{"name": "A Window", "pos": Vector3(28, 0, -33)},
		{"name": "A Garden", "pos": Vector3(21, 0, -23)},
		{"name": "A Rafters", "pos": Vector3(40, 2.6, -32)},
		{"name": "A Tree", "pos": Vector3(21, 0, -13)},
		{"name": "A Site", "pos": Vector3(39, 0, -19)},
		{"name": "A Main", "pos": Vector3(32, 0, -4)},
		{"name": "A Wine", "pos": Vector3(47, 0, -4)},
		{"name": "A Lobby", "pos": Vector3(25, 0, 16)},
	]

	var att_basis: Basis = Basis(Vector3.UP, 0.0)
	attacker_spawns = [
		Transform3D(att_basis, Vector3(-11.0, 0.1, 41.0)),
		Transform3D(att_basis, Vector3(-5.0, 0.1, 41.0)),
		Transform3D(att_basis, Vector3(1.0, 0.1, 39.0)),
		Transform3D(att_basis, Vector3(-16.0, 0.1, 38.0)),
		Transform3D(att_basis, Vector3(-11.0, 0.1, 47.0)),
	]
	objective_spawn_pos = Vector3(-9.0, 0.4, 37.5)

	var def_basis: Basis = Basis(Vector3.UP, PI)
	defender_spawns = [
		Transform3D(def_basis, Vector3(1.0, 0.1, -48.0)),
		Transform3D(def_basis, Vector3(5.0, 0.1, -48.0)),
		Transform3D(def_basis, Vector3(9.0, 0.1, -48.0)),
		Transform3D(def_basis, Vector3(2.0, 0.1, -43.0)),
		Transform3D(def_basis, Vector3(8.0, 0.1, -43.0)),
	]

	deathmatch_spawns = [
		Transform3D(att_basis, Vector3(-28.0, 0.1, 5.0)),
		Transform3D(att_basis, Vector3(25.0, 0.1, 16.0)),
		Transform3D(def_basis, Vector3(-34.0, 0.1, -27.5)),
		Transform3D(def_basis, Vector3(39.0, 0.1, -19.0)),
		Transform3D(att_basis, Vector3(-1.0, 0.1, 6.0)),
		Transform3D(def_basis, Vector3(0.0, 0.1, -23.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-47.0, 0.1, -28.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(47.0, 0.1, -4.0)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(8.0, 1.3, 4.0)),
		Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-11.0, 0.1, -24.0)),
	]

	nav_waypoints = [
		# Attacker Spawn & Lobbies
		Vector3(-11, 0, 41), Vector3(-25, 0, 34), Vector3(-25, 0, 22),
		Vector3(-28, 0, 5), Vector3(19, 0, 32), Vector3(25, 0, 16),
		# Mid
		Vector3(-15, 0, 4), Vector3(-1, 0, 6), Vector3(-2, 0, -13),
		Vector3(0, 0, -23), Vector3(-11, 0, -24),
		Vector3(11, 0, 18), Vector3(8, 1.2, 4), Vector3(17, 0, -5),
		# Site B (West)
		Vector3(-26, 0, -11), Vector3(-22, 0, -22), Vector3(-34, 0, -27),
		Vector3(-47, 0, -28), Vector3(-20, 0, -34), Vector3(-14, 0, -42),
		# Site A (East)
		Vector3(27, 0, 2), Vector3(32, 0, -4), Vector3(39, 0, -19),
		Vector3(21, 0, -13), Vector3(21, 0, -23), Vector3(28, 0, -33),
		Vector3(40, 2.6, -32), Vector3(22, 0, -42),
		# Defender Spawn
		Vector3(5, 0, -47), Vector3(3, 0, -34),
	]
