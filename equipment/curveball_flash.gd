class_name CurveballFlash
extends Node3D

signal detonated(pos: Vector3, thrower_id: int)

# Phoenix-style corner-curving flash flare:
# Moves at a fixed, constant speed (2,000 units/s = 20.0 m/s) along a
# predetermined 90-degree curving path (left -1.0 or right +1.0), detonating
# after a 0.6-second windup.

const SPEED: float = 20.0 # 2,000 units/sec at 100 units/m
const STRAIGHT_TIME: float = 0.08
const WINDUP_TIME: float = 0.6
const CURVE_ANGLE: float = PI * 0.5 # Exact 90-degree curve
const CURVE_TIME: float = WINDUP_TIME - STRAIGHT_TIME
const TURN_RATE: float = CURVE_ANGLE / CURVE_TIME
const CURVE_RADIUS: float = SPEED / TURN_RATE

var thrower_id: int = 1
var curve_dir: float = -1.0 # -1.0 = left (LMB), +1.0 = right (RMB)
var _origin: Vector3 = Vector3.ZERO
var _fwd: Vector3 = Vector3.FORWARD
var _right: Vector3 = Vector3.RIGHT
var _elapsed: float = 0.0
var _done: bool = false
var _orb: MeshInstance3D = null
var _halo: MeshInstance3D = null
var _trail_timer: float = 0.0
var _trail_dots: Array[MeshInstance3D] = []
var _trail_ages: Array[float] = []
var _trail_mats: Array[ShaderMaterial] = []
var _trail_cursor: int = 0
const MAX_TRAIL_DOTS: int = 8

static var _orb_mesh: SphereMesh = null
static var _quad_mesh: QuadMesh = null
static var _burst_mesh: SphereMesh = null
static var _orb_mat: StandardMaterial3D = null
static var _halo_shader: Shader = null
static var _ring_burst_shader: Shader = null
static var _halo_mat: ShaderMaterial = null
static var _trail_base_mat: ShaderMaterial = null
static var _burst_base_mat: ShaderMaterial = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	return [_orb_mat, _halo_mat, _trail_base_mat, _burst_base_mat]

static func _ensure_shared() -> void:
	if _orb_mesh != null:
		return
	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.10
	_orb_mesh.height = 0.20
	_orb_mesh.radial_segments = 12
	_orb_mesh.rings = 8
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(1.0, 1.0)
	_burst_mesh = SphereMesh.new()
	_burst_mesh.radius = 0.30
	_burst_mesh.height = 0.60
	_burst_mesh.radial_segments = 16
	_burst_mesh.rings = 10

	_orb_mat = StandardMaterial3D.new()
	_orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_orb_mat.albedo_color = Color(1.0, 0.94, 0.72)

	_halo_shader = Shader.new()
	_halo_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 core_color : source_color = vec4(1.0, 0.94, 0.68, 1.0);
uniform vec4 outer_color : source_color = vec4(1.0, 0.48, 0.10, 0.85);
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
	float core = pow(clamp(1.0 - d * 1.45, 0.0, 1.0), 2.4);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
	float flare = max(exp(-abs(p.x) * 14.0) * exp(-abs(p.y) * 2.8), exp(-abs(p.y) * 14.0) * exp(-abs(p.x) * 2.8)) * 0.42;
	float mask = clamp(glow * 0.88 + flare, 0.0, 1.0);
	vec3 col = mix(outer_color.rgb, core_color.rgb, clamp(core + flare * 0.5, 0.0, 1.0));
	ALBEDO = col * 1.3;
	ALPHA = clamp(mask * outer_color.a * alpha_val, 0.0, 1.0);
}
"""
	_ring_burst_shader = Shader.new()
	_ring_burst_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float alpha_val = 1.0;
uniform vec4 ring_color : source_color = vec4(1.0, 0.90, 0.58, 1.0);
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
	float ring = smoothstep(0.62, 0.78, d) * (1.0 - smoothstep(0.84, 0.98, d));
	float flash = pow(clamp(1.0 - d * 1.3, 0.0, 1.0), 3.0) * 0.65;
	vec3 col = mix(vec3(1.0, 0.62, 0.20), ring_color.rgb, clamp(ring + flash, 0.0, 1.0));
	ALBEDO = col * 1.45;
	ALPHA = clamp((ring * 0.95 + flash) * alpha_val, 0.0, 1.0);
}
"""
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = _halo_shader
	_halo_mat.set_shader_parameter("alpha_val", 0.92)
	_trail_base_mat = ShaderMaterial.new()
	_trail_base_mat.shader = _halo_shader
	_trail_base_mat.set_shader_parameter("outer_color", Color(1.0, 0.44, 0.08, 0.78))
	_trail_base_mat.set_shader_parameter("alpha_val", 0.80)
	_burst_base_mat = ShaderMaterial.new()
	_burst_base_mat.shader = _ring_burst_shader
	_burst_base_mat.set_shader_parameter("alpha_val", 1.0)

func setup(p_thrower_id: int, origin: Vector3, dir: Vector3, p_curve_dir: float, _thrower_velocity: Vector3 = Vector3.ZERO) -> void:
	thrower_id = p_thrower_id
	_origin = origin if origin.is_finite() else Vector3.ZERO
	global_position = _origin
	_fwd = dir.normalized() if (dir.is_finite() and dir.length_squared() > 0.0001) else Vector3.FORWARD
	var flat_right: Vector3 = _fwd.cross(Vector3.UP)
	if flat_right.length_squared() < 0.001:
		flat_right = Vector3.RIGHT
	_right = flat_right.normalized()
	curve_dir = -1.0 if p_curve_dir < 0.0 else 1.0
	_elapsed = 0.0

	if DisplayServer.get_name() != "headless":
		_ensure_shared()
		_orb = MeshInstance3D.new()
		_orb.mesh = _orb_mesh
		_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orb.material_override = _orb_mat
		add_child(_orb)

		_halo = MeshInstance3D.new()
		_halo.mesh = _quad_mesh
		_halo.scale = Vector3.ONE * 0.62
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halo.material_override = _halo_mat
		add_child(_halo)

func sample_position(t: float) -> Vector3:
	var clamped_t: float = clampf(t, 0.0, WINDUP_TIME)
	if clamped_t <= STRAIGHT_TIME:
		return _origin + _fwd * (SPEED * clamped_t)
	var tau: float = clamped_t - STRAIGHT_TIME
	var angle: float = TURN_RATE * tau
	var fwd_dist: float = SPEED * STRAIGHT_TIME + CURVE_RADIUS * sin(angle)
	var side_dist: float = curve_dir * CURVE_RADIUS * (1.0 - cos(angle))
	return _origin + _fwd * fwd_dist + _right * side_dist

func _physics_process(delta: float) -> void:
	if _done:
		return
	_elapsed = minf(_elapsed + delta, WINDUP_TIME)

	var next_pos: Vector3 = sample_position(_elapsed)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, next_pos, GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		var n: Vector3 = hit["normal"] as Vector3
		global_position = hit_pos + n * 0.28
		_trigger()
		return

	global_position = next_pos

	# Lightweight fiery ember streak particles while curving
	if DisplayServer.get_name() != "headless":
		_step_trail_dots(delta)
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.024
			_spawn_trail_dot(global_position)

	if _elapsed >= WINDUP_TIME:
		_trigger()

func _init_trail_pool() -> void:
	if not _trail_dots.is_empty():
		return
	_ensure_shared()
	for _i: int in range(MAX_TRAIL_DOTS):
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.mesh = _quad_mesh
		dot.top_level = true
		dot.visible = false
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = _halo_shader
		mat.set_shader_parameter("core_color", Color(1.0, 0.90, 0.56, 1.0))
		mat.set_shader_parameter("outer_color", Color(1.0, 0.44, 0.08, 0.80))
		mat.set_shader_parameter("alpha_val", 0.0)
		dot.material_override = mat
		add_child(dot)
		_trail_dots.append(dot)
		_trail_mats.append(mat)
		_trail_ages.append(1.0)

func _step_trail_dots(delta: float) -> void:
	for i: int in range(_trail_dots.size()):
		var age: float = _trail_ages[i]
		if age >= 0.24:
			continue
		age += delta
		_trail_ages[i] = age
		var dot: MeshInstance3D = _trail_dots[i]
		if age >= 0.24:
			dot.visible = false
		else:
			var t: float = age / 0.24
			var inv: float = 1.0 - t
			dot.scale = Vector3.ONE * lerpf(0.06, 0.42, inv * inv)
			_trail_mats[i].set_shader_parameter("alpha_val", 0.82 * inv)

func _spawn_trail_dot(pos: Vector3) -> void:
	_init_trail_pool()
	var idx: int = _trail_cursor
	_trail_cursor = (_trail_cursor + 1) % MAX_TRAIL_DOTS
	var dot: MeshInstance3D = _trail_dots[idx]
	dot.visible = true
	dot.global_position = pos
	dot.scale = Vector3.ONE * 0.42
	_trail_ages[idx] = 0.0
	_trail_mats[idx].set_shader_parameter("alpha_val", 0.82)

func _trigger() -> void:
	if _done:
		return
	_done = true
	if DisplayServer.get_name() != "headless":
		_spawn_pop_burst()
	detonated.emit(global_position, thrower_id)
	queue_free()

func _spawn_pop_burst() -> void:
	var p: Node = get_parent()
	if p == null:
		return
	_ensure_shared()
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = _quad_mesh
	ring.scale = Vector3.ONE * 0.55
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat: ShaderMaterial = ShaderMaterial.new()
	rmat.shader = _ring_burst_shader
	rmat.set_shader_parameter("alpha_val", 1.0)
	ring.material_override = rmat
	p.add_child(ring)
	ring.global_position = global_position
	var tw: Tween = ring.create_tween()
	tw.tween_property(ring, "scale", Vector3.ONE * 4.8, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void:
		rmat.set_shader_parameter("alpha_val", v)
	, 1.0, 0.0, 0.26)
	tw.tween_callback(ring.queue_free)

	var core: MeshInstance3D = MeshInstance3D.new()
	core.mesh = _burst_mesh
	core.scale = Vector3.ONE * 0.50
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.albedo_color = Color(1.0, 0.94, 0.72, 0.92)
	core.material_override = cmat
	p.add_child(core)
	core.global_position = global_position
	var tw2: Tween = core.create_tween()
	tw2.tween_property(core, "scale", Vector3.ONE * 3.8, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(cmat, "albedo_color:a", 0.0, 0.19)
	tw2.tween_callback(core.queue_free)
