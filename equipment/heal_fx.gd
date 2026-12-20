class_name HealFX
extends Node3D

# Sage-style Healing Orb aura: serene, calming jade-mint wisps following the healed player.

var target: Node3D = null
var duration: float = 4.0
var _timer: float = 0.0
var _ribbon1: MeshInstance3D = null
var _ribbon2: MeshInstance3D = null
var _ground_ring: MeshInstance3D = null
var _orb: MeshInstance3D = null
var _motes: Array[MeshInstance3D] = []
var _ribbon_mat: ShaderMaterial = null
var _ground_mat: ShaderMaterial = null
var _mote_mat: ShaderMaterial = null

static var _ribbon_shader: Shader = null
static var _ground_shader: Shader = null
static var _mote_shader: Shader = null
static var _ribbon_mesh: CylinderMesh = null
static var _plane_mesh: PlaneMesh = null
static var _mote_quad: QuadMesh = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	var rm: ShaderMaterial = ShaderMaterial.new()
	rm.shader = _ribbon_shader
	var gm: ShaderMaterial = ShaderMaterial.new()
	gm.shader = _ground_shader
	var mm: ShaderMaterial = ShaderMaterial.new()
	mm.shader = _mote_shader
	return [rm, gm, mm]

static func _ensure_shared() -> void:
	if _ribbon_mesh != null:
		return
	_ribbon_mesh = CylinderMesh.new()
	_ribbon_mesh.top_radius = 0.56
	_ribbon_mesh.bottom_radius = 0.54
	_ribbon_mesh.height = 0.42
	_ribbon_mesh.radial_segments = 28
	_ribbon_mesh.cap_top = false
	_ribbon_mesh.cap_bottom = false

	_plane_mesh = PlaneMesh.new()
	_plane_mesh.size = Vector2(2.0, 2.0)

	_mote_quad = QuadMesh.new()
	_mote_quad.size = Vector2(0.18, 0.18)

	_ribbon_shader = Shader.new()
	_ribbon_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float fade = 1.0;
void fragment() {
	float v_soft = sin(clamp(UV.y, 0.0, 1.0) * 3.14159265);
	float streak = 0.45 + 0.55 * sin(UV.x * 12.56637 + UV.y * 5.0 - TIME * 2.8);
	float streak2 = 0.65 + 0.35 * cos(UV.x * 25.13274 - TIME * 1.9);
	float alpha = v_soft * v_soft * streak * streak2 * 0.24 * fade;
	vec3 col = mix(vec3(0.24, 0.80, 0.62), vec3(0.76, 0.98, 0.88), v_soft);
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.42);
}
"""
	_ground_shader = Shader.new()
	_ground_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float fade = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float pulse = 0.82 + 0.18 * sin(TIME * 3.2);
	float ring = smoothstep(0.68, 0.78, r) * (1.0 - smoothstep(0.82, 0.92, r));
	float inner = (1.0 - smoothstep(0.0, 0.78, r)) * 0.10;
	vec3 col = mix(vec3(0.20, 0.78, 0.60), vec3(0.78, 0.98, 0.88), ring);
	ALBEDO = col * pulse;
	ALPHA = clamp((ring * 0.38 + inner) * fade, 0.0, 0.46);
}
"""
	_mote_shader = Shader.new()
	_mote_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float fade = 1.0;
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
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.4);
	vec3 col = mix(vec3(0.28, 0.88, 0.66), vec3(0.86, 1.0, 0.94), glow);
	ALBEDO = col;
	ALPHA = clamp(glow * 0.62 * fade, 0.0, 0.72);
}
"""

func setup(p_target: Node3D, p_duration: float = 4.0) -> void:
	target = p_target
	duration = p_duration
	if target != null and is_instance_valid(target):
		global_position = target.global_position
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

	_ribbon_mat = ShaderMaterial.new()
	_ribbon_mat.shader = _ribbon_shader
	_ribbon_mat.set_shader_parameter("fade", 0.0)

	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = _ground_shader
	_ground_mat.set_shader_parameter("fade", 0.0)

	_mote_mat = ShaderMaterial.new()
	_mote_mat.shader = _mote_shader
	_mote_mat.set_shader_parameter("fade", 0.0)

	_ground_ring = MeshInstance3D.new()
	_ground_ring.mesh = _plane_mesh
	_ground_ring.position = Vector3(0.0, 0.045, 0.0)
	_ground_ring.scale = Vector3(0.76, 1.0, 0.76)
	_ground_ring.material_override = _ground_mat
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground_ring)

	_ribbon1 = MeshInstance3D.new()
	_ribbon1.mesh = _ribbon_mesh
	_ribbon1.position = Vector3(0.0, 0.65, 0.0)
	_ribbon1.material_override = _ribbon_mat
	_ribbon1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon1)

	_ribbon2 = MeshInstance3D.new()
	_ribbon2.mesh = _ribbon_mesh
	_ribbon2.scale = Vector3(0.84, 0.78, 0.84)
	_ribbon2.position = Vector3(0.0, 1.15, 0.0)
	_ribbon2.material_override = _ribbon_mat
	_ribbon2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon2)

	_orb = MeshInstance3D.new()
	_orb.mesh = _mote_quad
	_orb.scale = Vector3.ONE * 1.45
	_orb.material_override = _mote_mat
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_orb)

	for _i: int in range(5):
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = _mote_quad
		m.scale = Vector3.ONE * 0.72
		m.material_override = _mote_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_motes.append(m)

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= duration or target == null or not is_instance_valid(target):
		queue_free()
		return
	global_position = target.global_position
	var fade_in: float = clampf(_timer / 0.30, 0.0, 1.0)
	var fade_out: float = clampf((duration - _timer) / 0.65, 0.0, 1.0)
	var env: float = minf(fade_in, fade_out)
	if _ribbon_mat != null:
		_ribbon_mat.set_shader_parameter("fade", env)
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("fade", env)
	if _mote_mat != null:
		_mote_mat.set_shader_parameter("fade", env)
	if _ribbon1 != null:
		_ribbon1.position.y = 0.38 + fmod(_timer * 0.72, 1.25)
		_ribbon1.rotation.y += delta * 1.8
	if _ribbon2 != null:
		_ribbon2.position.y = 0.25 + fmod(_timer * 0.72 + 0.62, 1.25)
		_ribbon2.rotation.y -= delta * 2.1
	if _orb != null:
		_orb.position = Vector3(cos(_timer * 3.1) * 0.56, 1.02 + sin(_timer * 4.2) * 0.14, sin(_timer * 3.1) * 0.56)
	for i: int in range(_motes.size()):
		var m: MeshInstance3D = _motes[i]
		var u: float = fmod(_timer * 0.45 + float(i) * 0.2, 1.0)
		var ang: float = _timer * 1.6 + float(i) * (TAU / 5.0)
		var r: float = 0.42 + sin(u * PI) * 0.18
		m.position = Vector3(cos(ang) * r, 0.22 + u * 1.65, sin(ang) * r)
		var ms: float = sin(u * PI) * 0.78
		m.scale = Vector3.ONE * maxf(0.01, ms)
