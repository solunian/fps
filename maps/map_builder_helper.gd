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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)

static func add_callout_sign(parent: Node3D, text: String, pos: Vector3, rot_y_deg: float = 0.0, col: Color = Color(0.95, 0.94, 0.91)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	lbl.font_size = 76
	lbl.pixel_size = 0.012
	lbl.modulate = col
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.06, 0.08, 0.11, 0.92)
	parent.add_child(lbl)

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
	plate.position = Vector3(pos.x, 0.018, pos.z)
	plate.material_override = mat
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plate)

	var lbl: Label3D = Label3D.new()
	lbl.text = label
	lbl.position = Vector3(pos.x, 2.75, pos.z)
	lbl.font_size = 112
	lbl.pixel_size = 0.015
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(color.r, color.g, color.b, 0.94)
	lbl.outline_size = 12
	lbl.outline_modulate = Color(0.06, 0.08, 0.11, 0.90)
	parent.add_child(lbl)

static func add_lighting(parent: Node3D, sun_rot: Vector3 = Vector3(-48, 36, 0)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.50, 0.84)
	sky_mat.sky_horizon_color = Color(0.76, 0.84, 0.92)
	sky_mat.sky_curve = 0.16
	sky_mat.ground_bottom_color = Color(0.32, 0.35, 0.40)
	sky_mat.ground_horizon_color = Color(0.68, 0.72, 0.77)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.62, 0.80)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.90
	env.fog_enabled = true
	env.fog_light_color = Color(0.70, 0.78, 0.86)
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.18

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "KeySun"
	sun.rotation_degrees = sun_rot
	sun.light_color = Color(1.0, 0.93, 0.80)
	sun.light_energy = 1.00
	sun.light_angular_distance = 0.8
	apply_shadow_quality(sun, SettingsManager.graphics_quality)
	parent.add_child(sun)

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
		sun.directional_shadow_max_distance = 58.0
		sun.directional_shadow_split_1 = 0.28
		sun.directional_shadow_fade_start = 0.82
		sun.shadow_bias = 0.03
		sun.shadow_normal_bias = 1.25
		sun.shadow_blur = 1.35
		sun.shadow_opacity = 0.82
	else:
		sun.directional_shadow_max_distance = 70.0
		sun.directional_shadow_split_1 = 0.26
		sun.directional_shadow_fade_start = 0.86
		sun.shadow_bias = 0.02
		sun.shadow_normal_bias = 1.0
		sun.shadow_blur = 1.0
		sun.shadow_opacity = 0.88
