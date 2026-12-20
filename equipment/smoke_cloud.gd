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
var _beam: MeshInstance3D
var _opaque_mat: ShaderMaterial
var _fade_mat: ShaderMaterial

static var _smoke_mesh: SphereMesh = null
static var _smoke_shader_opaque: Shader = null
static var _smoke_shader_fade: Shader = null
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
	return [_opaque_mat_shared, fmat]

static func _ensure_resources() -> void:
	if _smoke_mesh == null:
		_smoke_mesh = SphereMesh.new()
		_smoke_mesh.radius = 1.0
		_smoke_mesh.height = 2.0
		_smoke_mesh.radial_segments = 32
		_smoke_mesh.rings = 20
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
		p = p * 2.03 + vec2(17.1, 31.7);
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

	// Sweeping diagonal brushstroke coordinates around the dome
	vec2 flow1 = vec2(yaw * 1.45 - dir.y * 2.9 + TIME * 0.14, dir.y * 3.8 + yaw * 0.55 - TIME * 0.05);
	vec2 flow2 = vec2(yaw * 2.30 - dir.y * 4.4 - TIME * 0.09, dir.y * 5.6 + yaw * 0.85 + TIME * 0.04);

	float n1 = fbm(flow1);
	float n2 = fbm(flow2 + vec2(n1 * 1.35, -n1 * 0.65));

	// Stylized diagonal layered smoke streaks matching Brimstone reference
	float streak = sin((dir.y * 9.0 - yaw * 2.4) + n1 * 4.2 + TIME * 0.25) * 0.5 + 0.5;
	float puff = clamp(mix(n1, n2, 0.55) * 0.72 + streak * 0.36, 0.0, 1.0);

	// Warm Brimstone sandy-cream to toasted-brown palette
	vec3 deep_shadow = vec3(0.42, 0.29, 0.21);
	vec3 mid_tan     = vec3(0.69, 0.51, 0.37);
	vec3 warm_cream  = vec3(0.92, 0.76, 0.59);
	vec3 top_light   = vec3(0.98, 0.87, 0.73);

	vec3 col = mix(deep_shadow, mid_tan, smoothstep(0.18, 0.58, puff));
	col = mix(col, warm_cream, smoothstep(0.50, 0.86, puff));

	// Sunlit top highlight fading into softer shaded lower skirt
	float top_glow = smoothstep(0.32, 0.96, height);
	col = mix(col, top_light, top_glow * (0.28 + puff * 0.34));
	col *= mix(0.76, 1.06, smoothstep(0.05, 0.75, height));

	// Slightly darker moody interior tint when viewed from inside the smoke
	if (!FRONT_FACING) {
		col = mix(col, vec3(0.38, 0.28, 0.22), 0.38);
	}

	// Crisp soft-edged rim vignette
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float rim = (1.0 - ndv) * (1.0 - ndv);
	col = mix(col, mid_tan * 0.92, rim * 0.32);

	ALBEDO = clamp(col, vec3(0.14), vec3(1.0));
}
"""
	if _opaque_mat_shared == null:
		_opaque_mat_shared = ShaderMaterial.new()
		_opaque_mat_shared.shader = _smoke_shader_opaque
	if _smoke_shader_fade == null:
		_smoke_shader_fade = Shader.new()
		_smoke_shader_fade.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;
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

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 dir = normalize(local_pos);
	float yaw = atan(dir.z, dir.x);
	float height = clamp(dir.y * 0.5 + 0.5, 0.0, 1.0);
	float n = vnoise(vec2(yaw * 1.8 - dir.y * 3.0 + TIME * 0.14, dir.y * 4.2));
	vec3 col = mix(vec3(0.42, 0.29, 0.21), vec3(0.92, 0.76, 0.59), clamp(n * 0.7 + height * 0.4, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = alpha_val;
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
		if sky_drop:
			# Brimstone-style orbital drop beacon & descending beam
			_beam = MeshInstance3D.new()
			var bm: CylinderMesh = CylinderMesh.new()
			bm.top_radius = 0.22
			bm.bottom_radius = 0.65
			bm.height = 28.0
			bm.radial_segments = 12
			_beam.mesh = bm
			_beam.position = Vector3(0.0, 14.0, 0.0)
			_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var bmat: StandardMaterial3D = StandardMaterial3D.new()
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bmat.albedo_color = Color(1.0, 0.52, 0.14, 0.62)
			_beam.material_override = bmat
			add_child(_beam)
			var twb: Tween = create_tween()
			twb.tween_property(bm, "bottom_radius", 0.12, drop_delay)

		_ring = MeshInstance3D.new()
		var rm: TorusMesh = TorusMesh.new()
		rm.inner_radius = radius * 0.90
		rm.outer_radius = radius * 0.98
		rm.rings = 24
		rm.ring_segments = 8
		_ring.mesh = rm
		_ring.position = Vector3(0.0, 0.08, 0.0)
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rmat: StandardMaterial3D = StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.albedo_color = Color(0.88, 0.56, 0.30, 0.38)
		_ring.material_override = rmat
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
	if DisplayServer.get_name() == "headless":
		return
	_ensure_resources()
	_visual = MeshInstance3D.new()
	_visual.mesh = _smoke_mesh
	_visual.position = Vector3(0.0, radius * 0.42, 0.0)
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_opaque_mat = _opaque_mat_shared
	_visual.material_override = _opaque_mat
	_visual.scale = Vector3.ONE * (radius * 0.20)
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
	if _visual != null and _timer > duration - 1.5:
		if not _fading:
			_fading = true
			_fade_mat = ShaderMaterial.new()
			_fade_mat.shader = _smoke_shader_fade
			_visual.material_override = _fade_mat
		if _fade_mat != null:
			_fade_mat.set_shader_parameter("alpha_val", clampf((duration - _timer) / 1.5, 0.0, 1.0))
	if _timer >= duration:
		queue_free()
