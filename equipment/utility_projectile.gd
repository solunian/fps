class_name UtilityProjectile
extends CharacterBody3D

signal detonated(kind: int, pos: Vector3, thrower_id: int)

var kind: int = GameEnums.UtilityType.SMOKE
var thrower_id: int = 1
var fuse_timer: float = 1.25
var _bounced: bool = false
var _done: bool = false
var _visual_root: Node3D = null
var _trail_timer: float = 0.0
var _trail_wisps: Array[MeshInstance3D] = []
var _trail_mats: Array[ShaderMaterial] = []
var _trail_ages: Array[float] = []
var _trail_cursor: int = 0
const MAX_TRAIL_WISPS: int = 8
const MOMENTUM_TRANSFER_XZ: float = 1.0
const MOMENTUM_TRANSFER_Y: float = 0.65
const MAX_INHERITED_SPEED: float = 15.0

static func compute_inherited_velocity(thrower_velocity: Vector3) -> Vector3:
	if not thrower_velocity.is_finite():
		return Vector3.ZERO
	var clamped: Vector3 = thrower_velocity
	if clamped.length_squared() > MAX_INHERITED_SPEED * MAX_INHERITED_SPEED:
		clamped = clamped.normalized() * MAX_INHERITED_SPEED
	return Vector3(
		clamped.x * MOMENTUM_TRANSFER_XZ,
		clamped.y * MOMENTUM_TRANSFER_Y,
		clamped.z * MOMENTUM_TRANSFER_XZ
	)

static var _can_mesh: CylinderMesh = null
static var _collar_mesh: CylinderMesh = null
static var _band_mesh: CylinderMesh = null
static var _cap_mesh: CylinderMesh = null
static var _trail_quad: QuadMesh = null
static var _body_mat: StandardMaterial3D = null
static var _collar_mat: StandardMaterial3D = null
static var _band_by_kind: Dictionary = {}
static var _trail_shader: Shader = null
static var _trail_color_by_kind: Dictionary = {}

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	var out: Array[Material] = [_body_mat, _collar_mat]
	for v: Variant in _band_by_kind.values():
		out.append(v as Material)
	var tm: ShaderMaterial = ShaderMaterial.new()
	tm.shader = _trail_shader
	out.append(tm)
	return out

static func _ensure_shared() -> void:
	if _can_mesh != null:
		return
	_can_mesh = CylinderMesh.new()
	_can_mesh.top_radius = 0.058
	_can_mesh.bottom_radius = 0.058
	_can_mesh.height = 0.17
	_can_mesh.radial_segments = 14

	_collar_mesh = CylinderMesh.new()
	_collar_mesh.top_radius = 0.066
	_collar_mesh.bottom_radius = 0.066
	_collar_mesh.height = 0.026
	_collar_mesh.radial_segments = 14

	_band_mesh = CylinderMesh.new()
	_band_mesh.top_radius = 0.063
	_band_mesh.bottom_radius = 0.063
	_band_mesh.height = 0.042
	_band_mesh.radial_segments = 14

	_cap_mesh = CylinderMesh.new()
	_cap_mesh.top_radius = 0.036
	_cap_mesh.bottom_radius = 0.046
	_cap_mesh.height = 0.032
	_cap_mesh.radial_segments = 12

	_trail_quad = QuadMesh.new()
	_trail_quad.size = Vector2(0.18, 0.18)

	_body_mat = MapBuilderHelper.make_mat(Color(0.14, 0.16, 0.19), 0.34, 0.62)
	_collar_mat = MapBuilderHelper.make_mat(Color(0.46, 0.50, 0.55), 0.28, 0.80)

	var smoke_band: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.84, 0.72, 0.58), 0.32, 0.2)
	smoke_band.emission_enabled = true
	smoke_band.emission = Color(0.92, 0.74, 0.52)
	smoke_band.emission_energy_multiplier = 0.85
	_band_by_kind[GameEnums.UtilityType.SMOKE] = smoke_band

	var flash_band: StandardMaterial3D = MapBuilderHelper.make_mat(Color(1.0, 0.86, 0.32), 0.24, 0.2)
	flash_band.emission_enabled = true
	flash_band.emission = Color(1.0, 0.80, 0.28)
	flash_band.emission_energy_multiplier = 1.6
	_band_by_kind[GameEnums.UtilityType.FLASH] = flash_band

	var disrupt_band: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.32, 0.76, 1.0), 0.26, 0.3)
	disrupt_band.emission_enabled = true
	disrupt_band.emission = Color(0.36, 0.82, 1.0)
	disrupt_band.emission_energy_multiplier = 1.45
	_band_by_kind[GameEnums.UtilityType.DISRUPT] = disrupt_band

	var molly_band: StandardMaterial3D = MapBuilderHelper.make_mat(Color(1.0, 0.42, 0.08), 0.22, 0.25)
	molly_band.emission_enabled = true
	molly_band.emission = Color(1.0, 0.46, 0.10)
	molly_band.emission_energy_multiplier = 2.0
	_band_by_kind[GameEnums.UtilityType.MOLLY] = molly_band

	_trail_color_by_kind[GameEnums.UtilityType.SMOKE] = Color(0.88, 0.78, 0.66, 0.45)
	_trail_color_by_kind[GameEnums.UtilityType.FLASH] = Color(1.0, 0.86, 0.38, 0.62)
	_trail_color_by_kind[GameEnums.UtilityType.DISRUPT] = Color(0.42, 0.82, 1.0, 0.56)
	_trail_color_by_kind[GameEnums.UtilityType.MOLLY] = Color(1.0, 0.48, 0.12, 0.72)

	_trail_shader = Shader.new()
	_trail_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.82, 0.45, 0.6);
uniform float alpha_val = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0)
	);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.1);
	ALBEDO = tint.rgb * 1.15;
	ALPHA = clamp(glow * tint.a * alpha_val, 0.0, 0.90);
}
"""

func setup(u_kind: int, p_thrower: int, origin: Vector3, dir: Vector3, is_lob: bool = false, thrower_velocity: Vector3 = Vector3.ZERO) -> void:
	kind = u_kind
	thrower_id = p_thrower
	global_position = origin if origin.is_finite() else Vector3.ZERO
	collision_layer = GameEnums.LAYER_PROJECTILE
	collision_mask = GameEnums.LAYER_WORLD
	var speed: float = 16.0 if (u_kind == GameEnums.UtilityType.FLASH or u_kind == GameEnums.UtilityType.MOLLY) else 14.0
	var up_boost: float = 3.2 if u_kind == GameEnums.UtilityType.MOLLY else 3.0
	if is_lob and u_kind == GameEnums.UtilityType.MOLLY:
		speed = 7.5
		up_boost = 2.0
	var safe_dir: Vector3 = dir.normalized() if (dir.is_finite() and dir.length_squared() > 0.0001) else Vector3.FORWARD
	velocity = safe_dir * speed + Vector3.UP * up_boost + compute_inherited_velocity(thrower_velocity)
	fuse_timer = 0.95 if u_kind == GameEnums.UtilityType.FLASH else (2.4 if u_kind == GameEnums.UtilityType.MOLLY else 1.5)

	var cs: CollisionShape3D = CollisionShape3D.new()
	var ss: SphereShape3D = SphereShape3D.new()
	ss.radius = 0.10
	cs.shape = ss
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		_ensure_shared()
		_visual_root = Node3D.new()
		add_child(_visual_root)

		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = _can_mesh
		body.material_override = _body_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(body)

		var band: MeshInstance3D = MeshInstance3D.new()
		band.mesh = _band_mesh
		band.material_override = _band_by_kind.get(kind, _band_by_kind[GameEnums.UtilityType.SMOKE]) as Material
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(band)

		for y_off: float in [-0.068, 0.068]:
			var collar: MeshInstance3D = MeshInstance3D.new()
			collar.mesh = _collar_mesh
			collar.position = Vector3(0.0, y_off, 0.0)
			collar.material_override = _collar_mat
			collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_visual_root.add_child(collar)

		var cap: MeshInstance3D = MeshInstance3D.new()
		cap.mesh = _cap_mesh
		cap.position = Vector3(0.0, 0.095, 0.0)
		cap.material_override = _collar_mat
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(cap)

func _physics_process(delta: float) -> void:
	if _done:
		return
	velocity.y -= 15.0 * delta
	var col: KinematicCollision3D = move_and_collide(velocity * delta)
	if col != null:
		if kind == GameEnums.UtilityType.MOLLY:
			if col.get_normal().y > 0.58:
				_trigger()
				return
			# Bounce slightly off walls and drop toward the floor
			velocity = velocity.bounce(col.get_normal()) * 0.25
			velocity.y = minf(velocity.y, -4.0)
			_bounced = true
		else:
			velocity = velocity.bounce(col.get_normal()) * 0.45
			_bounced = true
			if kind == GameEnums.UtilityType.DISRUPT and col.get_normal().y > 0.65:
				_trigger()
				return
	if _visual_root != null:
		_visual_root.rotation.x += delta * 9.5
		_visual_root.rotation.z += delta * 4.2
	if DisplayServer.get_name() != "headless":
		_step_trail_wisps(delta)
		if velocity.length_squared() > 2.0:
			_trail_timer -= delta
			if _trail_timer <= 0.0:
				_trail_timer = 0.032 if kind == GameEnums.UtilityType.MOLLY else 0.040
				_spawn_trail_wisp()
	fuse_timer -= delta
	if fuse_timer <= 0.0:
		_trigger()

func _init_trail_pool() -> void:
	if not _trail_wisps.is_empty():
		return
	_ensure_shared()
	var base_c: Color = _trail_color_by_kind.get(kind, Color(0.88, 0.78, 0.66, 0.45)) as Color
	for _i: int in range(MAX_TRAIL_WISPS):
		var wisp: MeshInstance3D = MeshInstance3D.new()
		wisp.mesh = _trail_quad
		wisp.top_level = true
		wisp.visible = false
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = _trail_shader
		mat.set_shader_parameter("tint", base_c)
		mat.set_shader_parameter("alpha_val", 0.0)
		wisp.material_override = mat
		add_child(wisp)
		_trail_wisps.append(wisp)
		_trail_mats.append(mat)
		_trail_ages.append(1.0)

func _step_trail_wisps(delta: float) -> void:
	var start_sc: float = 1.25 if kind == GameEnums.UtilityType.MOLLY else 0.92
	for i: int in range(_trail_wisps.size()):
		var age: float = _trail_ages[i]
		if age >= 0.22:
			continue
		age += delta
		_trail_ages[i] = age
		var wisp: MeshInstance3D = _trail_wisps[i]
		if age >= 0.22:
			wisp.visible = false
		else:
			var t: float = age / 0.22
			var inv: float = 1.0 - t
			wisp.scale = Vector3.ONE * lerpf(0.14, start_sc, inv * inv)
			_trail_mats[i].set_shader_parameter("alpha_val", 0.85 * inv)

func _spawn_trail_wisp() -> void:
	_init_trail_pool()
	var idx: int = _trail_cursor
	_trail_cursor = (_trail_cursor + 1) % MAX_TRAIL_WISPS
	var wisp: MeshInstance3D = _trail_wisps[idx]
	wisp.visible = true
	wisp.global_position = global_position
	wisp.scale = Vector3.ONE * (1.25 if kind == GameEnums.UtilityType.MOLLY else 0.92)
	_trail_ages[idx] = 0.0
	_trail_mats[idx].set_shader_parameter("alpha_val", 0.85)

func _trigger() -> void:
	if _done:
		return
	_done = true
	detonated.emit(kind, global_position, thrower_id)
	queue_free()
