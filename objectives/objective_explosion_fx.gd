class_name ObjectiveExplosionFX
extends Node3D

# Spike-inspired multi-layered circular detonation effect (GL Compatibility + headless safe)
var _timer: float = 0.0
var _duration: float = 3.2
var _core: MeshInstance3D
var _core_mat: StandardMaterial3D
var _dome: MeshInstance3D
var _dome_mat: ShaderMaterial
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _rings: Array[Dictionary] = [] # {"mesh": MeshInstance3D, "mat": ShaderMaterial, "delay": float, "dur": float, "max_scale": float, "base_alpha": float}
var _flash_light: OmniLight3D

static var _dome_shader: Shader = null
static var _ring_shader: Shader = null
static var _sphere_mesh: SphereMesh = null
static var _plane_mesh: PlaneMesh = null
static var _torus_mesh: TorusMesh = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_resources()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_resources()
	var d_mat: ShaderMaterial = ShaderMaterial.new()
	d_mat.shader = _dome_shader
	var r_mat: ShaderMaterial = ShaderMaterial.new()
	r_mat.shader = _ring_shader
	return [d_mat, r_mat]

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
		_sphere_mesh.radial_segments = 28
		_sphere_mesh.rings = 16
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _torus_mesh == null:
		_torus_mesh = TorusMesh.new()
		_torus_mesh.inner_radius = 0.88
		_torus_mesh.outer_radius = 1.0
		_torus_mesh.rings = 40
		_torus_mesh.ring_segments = 8
	if _dome_shader == null:
		_dome_shader = Shader.new()
		_dome_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform vec4 inner_color : source_color = vec4(0.16, 0.03, 0.05, 0.55);
uniform vec4 rim_color : source_color = vec4(1.0, 0.34, 0.16, 1.0);
uniform float alpha_mult = 1.0;
uniform float pulse_phase = 0.0;
void fragment() {
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fres = pow(1.0 - clamp(ndv, 0.0, 1.0), 2.4);
	float band = 0.5 + 0.5 * sin(VERTEX.y * 14.0 - pulse_phase * 9.0);
	float rim = clamp(fres * 1.18 + band * fres * 0.35, 0.0, 1.0);
	vec3 col = mix(inner_color.rgb, rim_color.rgb, rim);
	float a = mix(inner_color.a * 0.55, 0.96, rim) * alpha_mult;
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.96);
}
"""
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 ring_color : source_color = vec4(1.0, 0.48, 0.18, 1.0);
uniform float radius_uv = 0.82;
uniform float thickness = 0.12;
uniform float alpha_mult = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	float edge = smoothstep(radius_uv - thickness, radius_uv, d) * (1.0 - smoothstep(radius_uv, radius_uv + thickness * 0.55, d));
	float inner_glow = (1.0 - smoothstep(0.0, radius_uv, d)) * 0.18;
	float mask = clamp(edge + inner_glow, 0.0, 1.0);
	ALBEDO = ring_color.rgb * (edge * 1.45 + inner_glow);
	ALPHA = mask * ring_color.a * alpha_mult;
}
"""

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		queue_free()
		return
	_ensure_resources()

	# 1. Blinding flash core
	_core = MeshInstance3D.new()
	_core.mesh = _sphere_mesh
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_core_mat.albedo_color = Color(1.0, 0.90, 0.62, 1.0)
	_core.material_override = _core_mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.scale = Vector3.ONE * 0.35
	add_child(_core)

	# 2. Primary circular expanding energy dome (Valorant Spike detonation sphere)
	_dome = MeshInstance3D.new()
	_dome.mesh = _sphere_mesh
	_dome_mat = ShaderMaterial.new()
	_dome_mat.shader = _dome_shader
	_dome.material_override = _dome_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.scale = Vector3.ONE * 0.45
	add_child(_dome)

	# 3. 3D angled circular halo torus expanding outward
	_halo = MeshInstance3D.new()
	_halo.mesh = _torus_mesh
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.albedo_color = Color(1.0, 0.56, 0.22, 0.92)
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.rotation_degrees = Vector3(24.0, 0.0, 18.0)
	_halo.scale = Vector3.ONE * 0.5
	add_child(_halo)

	# 4. Three staggered expanding horizontal ground shockwave rings
	var ring_configs: Array[Dictionary] = [
		{"delay": 0.0, "dur": 1.15, "max_scale": 30.0, "col": Color(1.0, 0.86, 0.52, 0.95), "thick": 0.10, "y": 0.06},
		{"delay": 0.08, "dur": 1.65, "max_scale": 25.0, "col": Color(1.0, 0.28, 0.18, 0.90), "thick": 0.16, "y": 0.09},
		{"delay": 0.22, "dur": 2.15, "max_scale": 20.0, "col": Color(0.95, 0.52, 0.18, 0.72), "thick": 0.20, "y": 0.12},
	]
	for cfg: Dictionary in ring_configs:
		var rm: MeshInstance3D = MeshInstance3D.new()
		rm.mesh = _plane_mesh
		rm.position = Vector3(0.0, float(cfg["y"]), 0.0)
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat: ShaderMaterial = ShaderMaterial.new()
		rmat.shader = _ring_shader
		rmat.set_shader_parameter("ring_color", cfg["col"])
		rmat.set_shader_parameter("thickness", float(cfg["thick"]))
		rmat.set_shader_parameter("alpha_mult", 0.0)
		rm.material_override = rmat
		rm.scale = Vector3.ONE * 0.4
		add_child(rm)
		_rings.append({
			"mesh": rm,
			"mat": rmat,
			"delay": float(cfg["delay"]),
			"dur": float(cfg["dur"]),
			"max_scale": float(cfg["max_scale"]),
		})

	# 5. Dynamic blast light flash
	_flash_light = OmniLight3D.new()
	_flash_light.position = Vector3(0.0, 2.2, 0.0)
	_flash_light.light_color = Color(1.0, 0.62, 0.28)
	_flash_light.light_energy = 10.0
	_flash_light.omni_range = 32.0
	_flash_light.shadow_enabled = false
	add_child(_flash_light)

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= _duration:
		queue_free()
		return

	# Core flash: explodes to 9m and vanishes by 0.65s
	if _core != null:
		var ct: float = clampf(_timer / 0.65, 0.0, 1.0)
		var ce: float = 1.0 - pow(1.0 - ct, 3.0)
		_core.scale = Vector3.ONE * lerpf(0.35, 9.5, ce)
		_core_mat.albedo_color.a = pow(1.0 - ct, 1.8)
		_core.visible = ct < 1.0

	# Main circular energy dome: fast expansion, lingers dramatically, then dissolves
	if _dome != null:
		var expand_t: float = clampf(_timer / 1.45, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - expand_t, 3.5)
		var dome_r: float = lerpf(0.45, 22.0, ease_out)
		_dome.scale = Vector3.ONE * dome_r
		var fade_t: float = 1.0
		if _timer > 1.35:
			fade_t = clampf(1.0 - (_timer - 1.35) / (_duration - 1.35), 0.0, 1.0)
		_dome_mat.set_shader_parameter("alpha_mult", fade_t)
		_dome_mat.set_shader_parameter("pulse_phase", _timer)

	# Expanding 3D tilted torus halo
	if _halo != null:
		var ht: float = clampf(_timer / 1.9, 0.0, 1.0)
		var he: float = 1.0 - pow(1.0 - ht, 2.8)
		_halo.scale = Vector3.ONE * lerpf(0.5, 21.0, he)
		_halo.rotation.y += delta * 2.2
		_halo.rotation.x += delta * 0.7
		_halo_mat.albedo_color.a = pow(1.0 - ht, 1.4) * 0.90
		_halo.visible = ht < 1.0

	# Ground shockwave rings
	for entry: Dictionary in _rings:
		var delay: float = float(entry["delay"])
		var dur: float = float(entry["dur"])
		var local_t: float = _timer - delay
		var rm: MeshInstance3D = entry["mesh"] as MeshInstance3D
		var rmat: ShaderMaterial = entry["mat"] as ShaderMaterial
		if local_t < 0.0 or local_t >= dur:
			rm.visible = false
			continue
		rm.visible = true
		var u: float = local_t / dur
		var eu: float = 1.0 - pow(1.0 - u, 2.6)
		var sc: float = lerpf(0.4, float(entry["max_scale"]), eu)
		rm.scale = Vector3(sc, 1.0, sc)
		rmat.set_shader_parameter("alpha_mult", pow(1.0 - u, 1.35))

	# OmniLight flash falloff
	if _flash_light != null:
		var lt: float = clampf(_timer / 1.4, 0.0, 1.0)
		_flash_light.light_energy = 10.0 * pow(1.0 - lt, 2.2)
		_flash_light.visible = lt < 1.0
