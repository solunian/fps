class_name MapBuilderHelper
extends RefCounted

static var _box_mesh_cache: Dictionary = {}
static var _active_suns: Array[WeakRef] = []
static var _quality_signal_connected: bool = false

static func make_mat(color: Color, roughness: float = 0.85, metallic: float = 0.05) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

# Creates a cached Box ArrayMesh with true world-meter face UVs (1 texture fetch/pixel — 3x faster than triplanar!)
static func get_scaled_box_mesh(size: Vector3, tile_m: float = 2.0) -> ArrayMesh:
	var t: float = maxf(0.25, tile_m)
	var key: String = "%.2f_%.2f_%.2f_%.2f" % [size.x, size.y, size.z, t]
	if _box_mesh_cache.has(key):
		return _box_mesh_cache[key] as ArrayMesh

	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var u_x: float = size.x / t
	var u_y: float = size.y / t
	var u_z: float = size.z / t

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_emit_quad(st, Vector3(0, 0, 1),
		Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
		Vector2(0, u_y), Vector2(u_x, u_y), Vector2(u_x, 0), Vector2(0, 0))
	_emit_quad(st, Vector3(0, 0, -1),
		Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz),
		Vector2(0, u_y), Vector2(u_x, u_y), Vector2(u_x, 0), Vector2(0, 0))
	_emit_quad(st, Vector3(1, 0, 0),
		Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz),
		Vector2(0, u_y), Vector2(u_z, u_y), Vector2(u_z, 0), Vector2(0, 0))
	_emit_quad(st, Vector3(-1, 0, 0),
		Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz),
		Vector2(0, u_y), Vector2(u_z, u_y), Vector2(u_z, 0), Vector2(0, 0))
	_emit_quad(st, Vector3(0, 1, 0),
		Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz),
		Vector2(0, u_z), Vector2(u_x, u_z), Vector2(u_x, 0), Vector2(0, 0))
	_emit_quad(st, Vector3(0, -1, 0),
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz),
		Vector2(0, u_z), Vector2(u_x, u_z), Vector2(u_x, 0), Vector2(0, 0))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	_box_mesh_cache[key] = mesh
	return mesh

static func _emit_quad(
	st: SurfaceTool,
	norm: Vector3,
	v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2
) -> void:
	st.set_normal(norm)
	st.set_uv(uv0)
	st.add_vertex(v0)
	st.set_normal(norm)
	st.set_uv(uv2)
	st.add_vertex(v2)
	st.set_normal(norm)
	st.set_uv(uv1)
	st.add_vertex(v1)

	st.set_normal(norm)
	st.set_uv(uv0)
	st.add_vertex(v0)
	st.set_normal(norm)
	st.set_uv(uv3)
	st.add_vertex(v3)
	st.set_normal(norm)
	st.set_uv(uv2)
	st.add_vertex(v2)

static func add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	collide: bool = true,
	layer: int = GameEnums.LAYER_WORLD,
	tile_m: float = 2.0,
	cast_shadow: bool = true
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = layer if collide else 0
	body.collision_mask = 0

	var mi: MeshInstance3D = MeshInstance3D.new()
	if DisplayServer.get_name() != "headless":
		mi.mesh = get_scaled_box_mesh(size, tile_m)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mi)

	if collide:
		var cs: CollisionShape3D = CollisionShape3D.new()
		var bs: BoxShape3D = BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)

	parent.add_child(body)
	return body

static func add_ramp(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	rot_y_deg: float,
	mat: Material,
	tile_m: float = 2.0
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = GameEnums.LAYER_WORLD
	body.collision_mask = 0

	var hw: float = size.x * 0.5
	var hh: float = size.y
	var hd: float = size.z * 0.5
	var t: float = maxf(0.25, tile_m)

	if DisplayServer.get_name() != "headless":
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var slope_len: float = sqrt(hh * hh + size.z * size.z)
		var u_x: float = size.x / t
		var u_z: float = size.z / t
		var u_y: float = hh / t
		var u_s: float = slope_len / t

		_add_tri(st, Vector3(-hw, 0, hd), Vector3(hw, 0, hd), Vector3(hw, 0, -hd), Vector2(0, 0), Vector2(u_x, 0), Vector2(u_x, u_z))
		_add_tri(st, Vector3(-hw, 0, hd), Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd), Vector2(0, 0), Vector2(u_x, u_z), Vector2(0, u_z))
		_add_tri(st, Vector3(-hw, 0, hd), Vector3(hw, hh, -hd), Vector3(hw, 0, hd), Vector2(0, u_s), Vector2(u_x, 0), Vector2(u_x, u_s))
		_add_tri(st, Vector3(-hw, 0, hd), Vector3(-hw, hh, -hd), Vector3(hw, hh, -hd), Vector2(0, u_s), Vector2(0, 0), Vector2(u_x, 0))
		_add_tri(st, Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, hh, -hd), Vector2(0, u_y), Vector2(u_x, u_y), Vector2(u_x, 0))
		_add_tri(st, Vector3(-hw, 0, -hd), Vector3(hw, hh, -hd), Vector3(-hw, hh, -hd), Vector2(0, u_y), Vector2(u_x, 0), Vector2(0, 0))
		_add_tri(st, Vector3(-hw, 0, -hd), Vector3(-hw, hh, -hd), Vector3(-hw, 0, hd), Vector2(0, u_y), Vector2(0, 0), Vector2(u_z, u_y))
		_add_tri(st, Vector3(hw, 0, hd), Vector3(hw, hh, -hd), Vector3(hw, 0, -hd), Vector2(0, u_y), Vector2(u_z, 0), Vector2(u_z, u_y))

		st.generate_normals()
		st.generate_tangents()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		body.add_child(mi)

	var shape: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([
		Vector3(-hw, 0, hd), Vector3(hw, 0, hd),
		Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd),
		Vector3(-hw, hh, -hd), Vector3(hw, hh, -hd),
	])
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)

	parent.add_child(body)
	return body

static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_uv(uvc)
	st.add_vertex(c)

static func add_wall_cap(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.mesh = get_scaled_box_mesh(size, 3.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# Visual-only architectural trim (no collision, lightweight scaled box mesh).
static func add_trim_strip(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material, cast_shadow: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.mesh = get_scaled_box_mesh(size, 2.5)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# Visual-only painted floor line / lane stripe (no z-fighting, no shadow).
static func add_floor_stripe(parent: Node3D, node_name: String, pos: Vector3, size: Vector2, col: Color, alpha: float = 0.62) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.position = Vector3(pos.x, pos.y + 0.014, pos.z)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# Visual-only industrial/architectural light fixture (zero OmniLight cost for high FPS).
static func add_light_fixture(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	rot_y_deg: float = 0.0,
	tint: Color = Color(1.0, 0.94, 0.80)
) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root: Node3D = Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)

	var housing: MeshInstance3D = MeshInstance3D.new()
	housing.mesh = get_scaled_box_mesh(size, 1.5)
	housing.material_override = ProceduralTextures.get_material("wall_trim")
	housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(housing)

	var lens_mat: StandardMaterial3D = StandardMaterial3D.new()
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.albedo_color = tint
	var lens: MeshInstance3D = MeshInstance3D.new()
	lens.mesh = get_scaled_box_mesh(Vector3(size.x * 0.84, size.y * 0.40, size.z * 0.72), 1.0)
	lens.position = Vector3(0.0, -size.y * 0.36, 0.0)
	lens.material_override = lens_mat
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(lens)

	parent.add_child(root)

static func add_callout_sign(
	parent: Node3D,
	text: String,
	pos: Vector3,
	rot_y_deg: float = 0.0,
	col: Color = Color(0.95, 0.93, 0.89),
	with_plaque: bool = true
) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var holder: Node3D = Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)

	if with_plaque:
		var est_w: float = clampf(float(text.length()) * 0.34 + 0.90, 1.55, 13.5)
		var plaque_h: float = 1.12
		# Opaque unshaded slate backing renders reliably in gl_compatibility at all distances & angles
		var plaque: MeshInstance3D = MeshInstance3D.new()
		var pq: BoxMesh = BoxMesh.new()
		pq.size = Vector3(est_w, plaque_h, 0.08)
		plaque.mesh = pq
		plaque.position = Vector3(0.0, 0.0, -0.06)
		var p_mat: StandardMaterial3D = StandardMaterial3D.new()
		p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p_mat.albedo_color = Color(0.075, 0.105, 0.15)
		p_mat.cull_mode = BaseMaterial3D.CULL_BACK
		plaque.material_override = p_mat
		plaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(plaque)

		var top_rim: MeshInstance3D = MeshInstance3D.new()
		var tq: BoxMesh = BoxMesh.new()
		tq.size = Vector3(est_w, 0.035, 0.095)
		top_rim.mesh = tq
		top_rim.position = Vector3(0.0, plaque_h * 0.5 - 0.017, -0.055)
		var t_mat: StandardMaterial3D = StandardMaterial3D.new()
		t_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		t_mat.albedo_color = Color(0.24, 0.31, 0.40)
		top_rim.material_override = t_mat
		top_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(top_rim)

		var bar: MeshInstance3D = MeshInstance3D.new()
		var bq: BoxMesh = BoxMesh.new()
		bq.size = Vector3(est_w, 0.065, 0.098)
		bar.mesh = bq
		bar.position = Vector3(0.0, -plaque_h * 0.5 + 0.032, -0.052)
		var b_mat: StandardMaterial3D = StandardMaterial3D.new()
		b_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b_mat.albedo_color = Color(col.r, col.g, col.b)
		bar.material_override = b_mat
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(bar)

	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.position = Vector3(0.0, 0.04, 0.015)
	lbl.font_size = 64
	lbl.pixel_size = 0.0105
	lbl.modulate = col
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.04, 0.06, 0.09, 0.96)
	lbl.double_sided = false
	lbl.render_priority = 1
	holder.add_child(lbl)

	parent.add_child(holder)

static func add_site_floor_decal(parent: Node3D, label: String, pos: Vector3, size: Vector2, color: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ProceduralTextures.get_site_decal_texture(color)
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	var plate: MeshInstance3D = MeshInstance3D.new()
	var q: PlaneMesh = PlaneMesh.new()
	q.size = size
	plate.mesh = q
	plate.position = Vector3(pos.x, 0.016, pos.z)
	plate.material_override = mat
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plate)

	var lbl: Label3D = Label3D.new()
	lbl.text = label
	lbl.position = Vector3(pos.x, 2.75, pos.z)
	lbl.font_size = 96
	lbl.pixel_size = 0.014
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(color.r, color.g, color.b, 0.88)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.05, 0.07, 0.10, 0.88)
	parent.add_child(lbl)

static func add_lighting(parent: Node3D, sun_rot: Vector3 = Vector3(-48, 36, 0), mood: String = "industrial") -> void:
	if DisplayServer.get_name() == "headless":
		return

	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	var env: Environment = Environment.new()
	var sun_col: Color = Color(1.0, 0.94, 0.83)
	var sun_energy: float = 1.10
	var fill_col: Color = Color(0.62, 0.78, 0.98)
	var fill_energy: float = 0.28

	match mood:
		"mediterranean":
			# Warm golden late-afternoon Mediterranean sky with crisp blue zenith
			sky_mat.sky_top_color = Color(0.18, 0.44, 0.82)
			sky_mat.sky_horizon_color = Color(0.86, 0.81, 0.73)
			sky_mat.sky_curve = 0.15
			sky_mat.ground_bottom_color = Color(0.32, 0.29, 0.26)
			sky_mat.ground_horizon_color = Color(0.75, 0.70, 0.63)
			sky_mat.sun_angle_max = 16.0
			sky_mat.sun_curve = 0.10
			env.ambient_light_color = Color(0.56, 0.65, 0.82)
			env.ambient_light_energy = 0.27
			env.fog_light_color = Color(0.78, 0.77, 0.74)
			env.fog_density = 0.0021
			env.fog_sky_affect = 0.14
			env.tonemap_exposure = 0.93
			sun_col = Color(1.0, 0.90, 0.74)
			sun_energy = 1.16
			fill_col = Color(0.58, 0.76, 1.0)
			fill_energy = 0.30
		"coastal":
			# Bright crisp coastal harbor daylight with cool sea-mist horizon
			sky_mat.sky_top_color = Color(0.20, 0.49, 0.78)
			sky_mat.sky_horizon_color = Color(0.74, 0.85, 0.90)
			sky_mat.sky_curve = 0.16
			sky_mat.ground_bottom_color = Color(0.24, 0.30, 0.36)
			sky_mat.ground_horizon_color = Color(0.62, 0.72, 0.78)
			sky_mat.sun_angle_max = 14.0
			sky_mat.sun_curve = 0.11
			env.ambient_light_color = Color(0.50, 0.66, 0.82)
			env.ambient_light_energy = 0.28
			env.fog_light_color = Color(0.68, 0.79, 0.86)
			env.fog_density = 0.0025
			env.fog_sky_affect = 0.16
			env.tonemap_exposure = 0.94
			sun_col = Color(1.0, 0.95, 0.86)
			sun_energy = 1.12
			fill_col = Color(0.60, 0.80, 0.96)
			fill_energy = 0.29
		_:
			# Crisp clean industrial daylight ("industrial")
			sky_mat.sky_top_color = Color(0.21, 0.46, 0.80)
			sky_mat.sky_horizon_color = Color(0.75, 0.82, 0.90)
			sky_mat.sky_curve = 0.15
			sky_mat.ground_bottom_color = Color(0.29, 0.32, 0.37)
			sky_mat.ground_horizon_color = Color(0.66, 0.70, 0.76)
			sky_mat.sun_angle_max = 14.0
			sky_mat.sun_curve = 0.10
			env.ambient_light_color = Color(0.52, 0.63, 0.80)
			env.ambient_light_energy = 0.26
			env.fog_light_color = Color(0.69, 0.76, 0.84)
			env.fog_density = 0.0024
			env.fog_sky_affect = 0.15
			env.tonemap_exposure = 0.94
			sun_col = Color(1.0, 0.94, 0.83)
			sun_energy = 1.12
			fill_col = Color(0.62, 0.78, 0.98)
			fill_energy = 0.28

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.18
	env.fog_enabled = true

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "KeySun"
	sun.rotation_degrees = sun_rot
	sun.light_color = sun_col
	sun.light_energy = sun_energy
	sun.light_angular_distance = 0.75
	apply_shadow_quality(sun, SettingsManager.graphics_quality)
	parent.add_child(sun)

	# Shadowless opposite-angle cool sky fill light (cheap in gl_compatibility, gives shaded faces rich form!)
	var bounce: DirectionalLight3D = DirectionalLight3D.new()
	bounce.name = "BounceFill"
	bounce.rotation_degrees = Vector3(clampf(sun_rot.x * 0.48, -32.0, -16.0), sun_rot.y + 165.0, 0.0)
	bounce.light_color = fill_col
	bounce.light_energy = fill_energy
	bounce.shadow_enabled = false
	bounce.light_specular = 0.18
	bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(bounce)

	_active_suns.append(weakref(sun))
	if not _quality_signal_connected:
		_quality_signal_connected = true
		SettingsManager.graphics_quality_changed.connect(_on_quality_changed)

static func _on_quality_changed(quality: int) -> void:
	for i: int in range(_active_suns.size() - 1, -1, -1):
		var sun: DirectionalLight3D = _active_suns[i].get_ref() as DirectionalLight3D
		if sun == null or not is_instance_valid(sun):
			_active_suns.remove_at(i)
		else:
			apply_shadow_quality(sun, quality)

static func apply_shadow_quality(sun: DirectionalLight3D, quality: int) -> void:
	if sun == null:
		return
	var q: int = clampi(quality, 0, 2)
	if q == 0:
		sun.shadow_enabled = false
		return
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_pancake_size = 20.0
	if q == 1:
		sun.directional_shadow_max_distance = 62.0
		sun.directional_shadow_split_1 = 0.28
		sun.directional_shadow_fade_start = 0.84
		sun.shadow_bias = 0.025
		sun.shadow_normal_bias = 1.15
		sun.shadow_blur = 1.25
		sun.shadow_opacity = 0.76
	else:
		sun.directional_shadow_max_distance = 76.0
		sun.directional_shadow_split_1 = 0.25
		sun.directional_shadow_fade_start = 0.86
		sun.shadow_bias = 0.018
		sun.shadow_normal_bias = 0.90
		sun.shadow_blur = 0.95
		sun.shadow_opacity = 0.80
