class_name SmokeCloud
extends Area3D

var radius: float = 4.2
var duration: float = 16.0
var drop_delay: float = 0.50
var _timer: float = 0.0
var _deployed: bool = false
var _fading: bool = false
var _col_shape: CollisionShape3D
var _visual: MeshInstance3D
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _opaque_mat: ShaderMaterial
var _fade_mat: ShaderMaterial

static var _smoke_mesh: SphereMesh = null
static var _ring_plane_mesh: PlaneMesh = null
static var _beam_mesh: CylinderMesh = null
static var _smoke_shader_opaque: Shader = null
static var _smoke_shader_fade: Shader = null
static var _ring_shader: Shader = null
static var _beam_shader: Shader = null
static var _opaque_mat_shared: ShaderMaterial = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_resources()

static func get_opaque_material() -> ShaderMaterial:
	_ensure_resources()
	return _opaque_mat_shared

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_resources()
	var fmat: ShaderMaterial = ShaderMaterial.new()
	fmat.shader = _smoke_shader_fade
	fmat.set_shader_parameter("alpha_val", 0.5)
	var rmat: ShaderMaterial = ShaderMaterial.new()
	rmat.shader = _ring_shader
	var bmat: ShaderMaterial = ShaderMaterial.new()
	bmat.shader = _beam_shader
	return [_opaque_mat_shared, fmat, rmat, bmat]

static func _ensure_resources() -> void:
	if _smoke_mesh == null:
		_smoke_mesh = SphereMesh.new()
		_smoke_mesh.radius = 1.0
		_smoke_mesh.height = 2.0
		_smoke_mesh.radial_segments = 36
		_smoke_mesh.rings = 24
	if _ring_plane_mesh == null:
		_ring_plane_mesh = PlaneMesh.new()
		_ring_plane_mesh.size = Vector2(2.0, 2.0)
	if _beam_mesh == null:
		_beam_mesh = CylinderMesh.new()
		_beam_mesh.top_radius = 0.24
		_beam_mesh.bottom_radius = 0.72
		_beam_mesh.height = 28.0
		_beam_mesh.radial_segments = 18
		_beam_mesh.cap_top = false
		_beam_mesh.cap_bottom = false
	if _smoke_shader_opaque == null:
		_smoke_shader_opaque = Shader.new()
		_smoke_shader_opaque.code = """
shader_type spatial;
render_mode unshaded, depth_draw_opaque, cull_disabled;

varying vec3 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = p * 2.04 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 dir = normalize(local_pos);
	float yaw = atan(dir.z, dir.x);
	float height = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);

	// Layered domain-warped swirling volumetric brushstroke coordinates
	vec2 flow1 = vec2(yaw * 1.40 - dir.y * 2.75 + TIME * 0.13, dir.y * 3.6 + yaw * 0.50 - TIME * 0.045);
	float n1 = fbm(flow1);
	vec2 flow2 = vec2(yaw * 2.25 - dir.y * 4.20 - TIME * 0.085, dir.y * 5.4 + yaw * 0.80 + TIME * 0.04) + vec2(n1 * 1.35, -n1 * 0.70);
	float n2 = fbm(flow2);
	vec2 flow3 = vec2(yaw * 3.6 + dir.y * 1.8 + TIME * 0.06, dir.y * 7.2 - TIME * 0.05) + vec2(n2 * 0.9, n1 * 0.6);
	float n3 = vnoise(flow3);

	float streak = sin((dir.y * 8.4 - yaw * 2.2) + n1 * 4.0 + TIME * 0.22) * 0.5 + 0.5;
	float ridge = 1.0 - abs(n2 * 2.0 - 1.0);
	float puff = clamp(mix(n1, n2, 0.52) * 0.62 + streak * 0.24 + ridge * 0.14 + (n3 - 0.5) * 0.10, 0.0, 1.0);

	// Cohesive warm sandstone-to-ivory volumetric palette with subtly cool grounded troughs
	vec3 deep_shadow = vec3(0.32, 0.24, 0.20);
	vec3 mid_taupe   = vec3(0.58, 0.44, 0.34);
	vec3 warm_sand   = vec3(0.84, 0.69, 0.54);
	vec3 top_light   = vec3(0.96, 0.86, 0.73);

	vec3 col = mix(deep_shadow, mid_taupe, smoothstep(0.16, 0.52, puff));
	col = mix(col, warm_sand, smoothstep(0.46, 0.84, puff));

	// Soft sunlit crown scattering down into a calmer shaded base skirt
	float crown = smoothstep(0.28, 0.96, height);
	col = mix(col, top_light, crown * (0.24 + puff * 0.38));
	col *= mix(0.76, 1.04, smoothstep(0.06, 0.78, height));

	// Subtle layered rim shading for volumetric shell separation
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 2.2);

	if (!FRONT_FACING) {
		// Hollow interior: calm slightly dimmer muted tone so players inside feel enclosed cleanly
		float inner_band = 0.5 + 0.5 * sin(dir.y * 6.5 + n1 * 3.0 - TIME * 0.18);
		vec3 inner_col = mix(vec3(0.30, 0.24, 0.20), vec3(0.48, 0.38, 0.30), inner_band * 0.45 + height * 0.35);
		col = mix(col, inner_col, 0.62);
	} else {
		// Soft cool-taupe outer contour blended with warm backlit rim crest
		vec3 rim_tint = mix(mid_taupe * 0.78, top_light * 0.95, crown * 0.75);
		col = mix(col, rim_tint, fres * 0.46);
	}

	ALBEDO = clamp(col, vec3(0.14), vec3(0.98));
}
"""
	if _opaque_mat_shared == null:
		_opaque_mat_shared = ShaderMaterial.new()
		_opaque_mat_shared.shader = _smoke_shader_opaque
	if _smoke_shader_fade == null:
		_smoke_shader_fade = Shader.new()
		_smoke_shader_fade.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float alpha_val = 1.0;

varying vec3 local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p = p * 2.05 + vec2(13.7, 29.1);
		amp *= 0.5;
	}
	return v;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 dir = normalize(local_pos);
	float yaw = atan(dir.z, dir.x);
	float height = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);
	vec2 flow = vec2(yaw * 1.65 - dir.y * 2.9 + TIME * 0.16, dir.y * 4.0 + TIME * 0.10);
	float n = fbm(flow);
	float streak = sin((dir.y * 8.4 - yaw * 2.2) + n * 3.8 + TIME * 0.24) * 0.5 + 0.5;
	float puff = clamp(n * 0.72 + streak * 0.28, 0.0, 1.0);
	vec3 col = mix(vec3(0.34, 0.25, 0.20), vec3(0.86, 0.72, 0.56), smoothstep(0.18, 0.86, puff * 0.75 + height * 0.35));
	// Noise-eroded soft wispy dissipation from lower skirt upward
	float thresh = 1.0 - alpha_val;
	float dissolve = smoothstep(thresh - 0.28, thresh + 0.22, n * 0.75 + height * 0.35);
	float base_fade = smoothstep(0.0, 0.35, alpha_val);
	ALBEDO = col;
	ALPHA = clamp(mix(alpha_val, dissolve, 0.68) * base_fade, 0.0, 1.0);
}
"""
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float alpha_mult = 1.0;
uniform float deployed = 0.0;
uniform vec4 ring_color : source_color = vec4(0.95, 0.66, 0.36, 0.78);
void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	float ang = atan(p.y, p.x);
	float dash = smoothstep(-0.15, 0.15, sin(ang * 12.0 + TIME * 1.4));
	float outer = smoothstep(0.90, 0.935, d) * (1.0 - smoothstep(0.955, 0.985, d));
	float inner = smoothstep(0.83, 0.85, d) * (1.0 - smoothstep(0.865, 0.885, d)) * mix(0.65, 0.25, deployed);
	float pulse = 0.5 + 0.5 * sin(TIME * 7.0 - d * 12.0);
	float fill = (1.0 - smoothstep(0.0, 0.92, d)) * mix(0.14 + pulse * 0.08, 0.04, deployed);
	float alpha = (outer * mix(0.65 + dash * 0.35, 0.78, deployed) + inner + fill) * ring_color.a * alpha_mult;
	ALBEDO = mix(ring_color.rgb, vec3(1.0, 0.86, 0.64), outer * 0.45);
	ALPHA = clamp(alpha, 0.0, 0.92);
}
"""
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float alpha_mult = 1.0;
uniform vec4 beam_color : source_color = vec4(1.0, 0.58, 0.22, 0.72);
void fragment() {
	float v_fade = pow(clamp(UV.y, 0.0, 1.0), 1.45);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(clamp(ndv, 0.0, 1.0), 1.4);
	float scan = 0.75 + 0.25 * sin(UV.y * 28.0 + TIME * 16.0);
	float a = v_fade * core * scan * beam_color.a * alpha_mult;
	ALBEDO = mix(beam_color.rgb, vec3(1.0, 0.92, 0.74), core * 0.45);
	ALPHA = clamp(a, 0.0, 0.90);
}
"""

func setup(pos: Vector3, cloud_radius: float = 4.2, cloud_duration: float = 16.0, sky_drop: bool = false) -> void:
	global_position = pos
	radius = cloud_radius
	duration = cloud_duration
	drop_delay = 0.50 if sky_drop else 0.0
	_deployed = (drop_delay <= 0.0)
	_fading = false
	collision_layer = GameEnums.LAYER_SMOKE
	collision_mask = 0
	monitoring = false
	monitorable = true

	_col_shape = CollisionShape3D.new()
	var ss: SphereShape3D = SphereShape3D.new()
	ss.radius = radius
	_col_shape.shape = ss
	_col_shape.position = Vector3(0.0, radius * 0.42, 0.0)
	_col_shape.disabled = not _deployed
	add_child(_col_shape)

	if DisplayServer.get_name() != "headless":
		_ensure_resources()
		if sky_drop:
			# Crisp orbital drop beacon beam fading cleanly from ground upward
			_beam = MeshInstance3D.new()
			_beam.mesh = _beam_mesh
			_beam.position = Vector3(0.0, 14.0, 0.0)
			_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_beam_mat = ShaderMaterial.new()
			_beam_mat.shader = _beam_shader
			_beam_mat.set_shader_parameter("alpha_mult", 0.95)
			_beam.material_override = _beam_mat
			add_child(_beam)
			var twb: Tween = create_tween()
			twb.tween_property(_beam, "scale", Vector3(0.28, 1.0, 0.28), drop_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			twb.parallel().tween_method(func(v: float) -> void:
				if _beam_mat != null:
					_beam_mat.set_shader_parameter("alpha_mult", v)
			, 0.95, 0.15, drop_delay)

		_ring = MeshInstance3D.new()
		_ring.mesh = _ring_plane_mesh
		_ring.position = Vector3(0.0, 0.055, 0.0)
		_ring.scale = Vector3(radius * 1.03, 1.0, radius * 1.03)
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_mat = ShaderMaterial.new()
		_ring_mat.shader = _ring_shader
		_ring_mat.set_shader_parameter("deployed", 1.0 if _deployed else 0.0)
		_ring_mat.set_shader_parameter("alpha_mult", 0.85 if _deployed else 1.0)
		_ring.material_override = _ring_mat
		add_child(_ring)

		if _deployed:
			_spawn_dome()

func is_deployed() -> bool:
	return _deployed

func get_center_world() -> Vector3:
	return global_position + Vector3(0.0, radius * 0.42, 0.0)

func get_blind_factor(_eye_pos: Vector3) -> float:
	# Hollow Valorant-style smoke: inside the dome you can clearly see your gun
	# and anything else within the smoke; the opaque inner sphere wall blocks outside.
	return 0.0

func _spawn_dome() -> void:
	if _beam != null and is_instance_valid(_beam):
		_beam.queue_free()
		_beam = null
		_beam_mat = null
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("deployed", 1.0)
		_ring_mat.set_shader_parameter("alpha_mult", 0.65)
	if DisplayServer.get_name() == "headless":
		return
	_ensure_resources()
	_visual = MeshInstance3D.new()
	_visual.mesh = _smoke_mesh
	_visual.position = Vector3(0.0, radius * 0.42, 0.0)
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_opaque_mat = _opaque_mat_shared
	_visual.material_override = _opaque_mat
	_visual.scale = Vector3.ONE * (radius * 0.18)
	add_child(_visual)
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "scale", Vector3.ONE * radius, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AudioManager.play_3d("smoke_pop", global_position, -1.0, 1.0, 48.0)

func _physics_process(delta: float) -> void:
	_timer += delta
	if not _deployed:
		if _timer >= drop_delay:
			_deployed = true
			_timer = 0.0
			if _col_shape != null:
				_col_shape.disabled = false
			_spawn_dome()
		return
	if _visual != null and _timer > duration - 1.65:
		if not _fading:
			_fading = true
			_fade_mat = ShaderMaterial.new()
			_fade_mat.shader = _smoke_shader_fade
			_visual.material_override = _fade_mat
		var fade_a: float = clampf((duration - _timer) / 1.65, 0.0, 1.0)
		if _fade_mat != null:
			_fade_mat.set_shader_parameter("alpha_val", fade_a)
		if _ring_mat != null:
			_ring_mat.set_shader_parameter("alpha_mult", fade_a * 0.65)
	if _timer >= duration:
		queue_free()
