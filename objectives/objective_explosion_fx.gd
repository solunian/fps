class_name ObjectiveExplosionFX
extends Node3D

# Expanding pitch-black detonation circle/sphere (GL Compatibility + headless safe)
const BLAST_RADIUS: float = 22.0
const EXPAND_DURATION: float = 1.25
const HOLD_DURATION: float = 0.55
const FADE_DURATION: float = 1.10
const TOTAL_DURATION: float = EXPAND_DURATION + HOLD_DURATION + FADE_DURATION

var _timer: float = 0.0
var _sphere: MeshInstance3D
var _sphere_mat: ShaderMaterial
var _ground_circle: MeshInstance3D
var _ground_mat: ShaderMaterial

static var _sphere_shader: Shader = null
static var _ground_shader: Shader = null
static var _sphere_mesh: SphereMesh = null
static var _plane_mesh: PlaneMesh = null

static func get_radius_at(elapsed: float) -> float:
	if elapsed <= 0.0:
		return 0.0
	if elapsed >= EXPAND_DURATION:
		return BLAST_RADIUS
	var t: float = clampf(elapsed / EXPAND_DURATION, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	return lerpf(0.35, BLAST_RADIUS, ease_out)

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_resources()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_resources()
	var s_mat: ShaderMaterial = ShaderMaterial.new()
	s_mat.shader = _sphere_shader
	var g_mat: ShaderMaterial = ShaderMaterial.new()
	g_mat.shader = _ground_shader
	return [s_mat, g_mat]

static func spawn(parent: Node, pos: Vector3) -> ObjectiveExplosionFX:
	if parent == null or DisplayServer.get_name() == "headless":
		return null
	var fx: ObjectiveExplosionFX = ObjectiveExplosionFX.new()
	parent.add_child(fx)
	fx.global_position = Vector3(pos.x, maxf(0.05, pos.y), pos.z)
	return fx

static func _ensure_resources() -> void:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = 1.0
		_sphere_mesh.height = 2.0
		_sphere_mesh.radial_segments = 48
		_sphere_mesh.rings = 24
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _sphere_shader == null:
		_sphere_shader = Shader.new()
		_sphere_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float alpha_mult = 1.0;
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - clamp(ndv, 0.0, 1.0), 6.0);
	ALBEDO = mix(vec3(0.0), vec3(0.18, 0.18, 0.22), rim * 0.55);
	ALPHA = clamp(alpha_mult, 0.0, 1.0);
}
"""
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float alpha_mult = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	float fill = 1.0 - smoothstep(0.96, 1.0, d);
	float edge = smoothstep(0.93, 0.965, d) * (1.0 - smoothstep(0.965, 1.0, d));
	ALBEDO = mix(vec3(0.0), vec3(0.26, 0.26, 0.30), edge * 0.75);
	ALPHA = clamp(fill * alpha_mult, 0.0, 1.0);
}
"""

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	_ensure_resources()

	# 1. Expanding solid black sphere radiating outward from plant point
	_sphere = MeshInstance3D.new()
	_sphere.mesh = _sphere_mesh
	_sphere_mat = ShaderMaterial.new()
	_sphere_mat.shader = _sphere_shader
	_sphere_mat.set_shader_parameter("alpha_mult", 1.0)
	_sphere.material_override = _sphere_mat
	_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere.scale = Vector3.ONE * 0.35
	add_child(_sphere)

	# 2. Matching flat black ground circle for crisp floor readability
	_ground_circle = MeshInstance3D.new()
	_ground_circle.mesh = _plane_mesh
	_ground_circle.position = Vector3(0.0, 0.08, 0.0)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = _ground_shader
	_ground_mat.set_shader_parameter("alpha_mult", 1.0)
	_ground_circle.material_override = _ground_mat
	_ground_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_circle.scale = Vector3(0.35, 1.0, 0.35)
	add_child(_ground_circle)

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= TOTAL_DURATION:
		queue_free()
		return

	var radius: float = get_radius_at(_timer)
	var fade_t: float = 1.0
	var fade_start: float = EXPAND_DURATION + HOLD_DURATION
	if _timer > fade_start:
		fade_t = clampf(1.0 - (_timer - fade_start) / FADE_DURATION, 0.0, 1.0)
		fade_t = fade_t * fade_t

	if _sphere != null:
		_sphere.scale = Vector3.ONE * radius
		_sphere_mat.set_shader_parameter("alpha_mult", fade_t)

	if _ground_circle != null:
		_ground_circle.scale = Vector3(radius, 1.0, radius)
		_ground_mat.set_shader_parameter("alpha_mult", fade_t)
