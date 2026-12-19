class_name MapBuilderHelper
extends RefCounted

static func make_mat(color: Color, roughness: float = 0.85, metallic: float = 0.05) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

static func add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	collide: bool = true,
	layer: int = GameEnums.LAYER_WORLD
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.collision_layer = layer if collide else 0
	body.collision_mask = 0

	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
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
	mat: Material
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.collision_layer = GameEnums.LAYER_WORLD
	body.collision_mask = 0

	# Wedge rising along -Z from 0 to size.y
	var hw: float = size.x * 0.5
	var hh: float = size.y
	var hd: float = size.z * 0.5

	var verts: PackedVector3Array = PackedVector3Array([
		# Bottom
		Vector3(-hw, 0, hd), Vector3(hw, 0, hd), Vector3(hw, 0, -hd),
		Vector3(-hw, 0, hd), Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd),
		# Slope
		Vector3(-hw, 0, hd), Vector3(hw, hh, -hd), Vector3(hw, 0, hd),
		Vector3(-hw, 0, hd), Vector3(-hw, hh, -hd), Vector3(hw, hh, -hd),
		# Back vertical wall (-Z)
		Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd), Vector3(hw, hh, -hd),
		Vector3(-hw, 0, -hd), Vector3(hw, hh, -hd), Vector3(-hw, hh, -hd),
		# Left side (-X)
		Vector3(-hw, 0, -hd), Vector3(-hw, hh, -hd), Vector3(-hw, 0, hd),
		# Right side (+X)
		Vector3(hw, 0, hd), Vector3(hw, hh, -hd), Vector3(hw, 0, -hd),
	])

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: Vector3 in verts:
		st.add_vertex(v)
	st.generate_normals()
	var arr_mesh: ArrayMesh = st.commit()

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = arr_mesh
	mi.material_override = mat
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

static func add_callout_sign(parent: Node3D, text: String, pos: Vector3, rot_y_deg: float = 0.0, col: Color = Color(0.95, 0.95, 0.98)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var lbl: Label3D = Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	lbl.font_size = 72
	lbl.pixel_size = 0.012
	lbl.modulate = col
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.08, 0.09, 0.11, 0.9)
	parent.add_child(lbl)

static func add_site_floor_decal(parent: Node3D, label: String, pos: Vector3, size: Vector2, color: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var border_mat: StandardMaterial3D = StandardMaterial3D.new()
	border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	border_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	border_mat.albedo_color = Color(color.r, color.g, color.b, 0.28)
	var plate: MeshInstance3D = MeshInstance3D.new()
	var q: BoxMesh = BoxMesh.new()
	q.size = Vector3(size.x, 0.03, size.y)
	plate.mesh = q
	plate.position = Vector3(pos.x, 0.02, pos.z)
	plate.material_override = border_mat
	parent.add_child(plate)

	var lbl: Label3D = Label3D.new()
	lbl.text = label
	lbl.position = Vector3(pos.x, 2.6, pos.z)
	lbl.font_size = 110
	lbl.pixel_size = 0.016
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(color.r, color.g, color.b, 0.92)
	lbl.outline_size = 12
	parent.add_child(lbl)

static func add_lighting(parent: Node3D, sun_rot: Vector3 = Vector3(-52, 38, 0)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.66, 0.72, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.80, 0.86)
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.73, 0.79)
	env.fog_density = 0.0045

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = sun_rot
	sun.light_color = Color(1.0, 0.97, 0.91)
	sun.light_energy = 1.05
	sun.shadow_enabled = (SettingsManager.graphics_quality >= 1)
	parent.add_child(sun)
