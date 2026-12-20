class_name ObjectiveDevice
extends Node3D

# Sleek Spike-inspired tactical objective device with spinning rings, radial floor progress,
# half-defuse checkpoint arc, and expanding circular beep/defuse shockwave rings.
var _core: MeshInstance3D
var _ring: Node3D
var _halo_ring: Node3D
var _halo_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _ground_ring: MeshInstance3D
var _ground_ring_mat: ShaderMaterial
var _pulse_timer: float = 0.0
var _active_pulses: Array[Dictionary] = [] # {"mesh": MeshInstance3D, "mat": ShaderMaterial, "t": float, "dur": float, "max_r": float}

var is_deployed: bool = false
var visual_state: int = GameEnums.ObjectiveState.UNASSIGNED
var interact_progress: float = 0.0
var half_reached: bool = false

static var _radial_shader: Shader = null
static var _wave_shader: Shader = null
static var _plane_mesh: PlaneMesh = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shaders()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shaders()
	var rad_m: ShaderMaterial = ShaderMaterial.new()
	rad_m.shader = _radial_shader
	var wav_m: ShaderMaterial = ShaderMaterial.new()
	wav_m.shader = _wave_shader
	return [rad_m, wav_m]

static func _ensure_shaders() -> void:
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _radial_shader == null:
		_radial_shader = Shader.new()
		_radial_shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
uniform float progress = 0.0;
uniform float show_half_tick = 0.0;
uniform float half_locked = 0.0;
uniform float pulse_glow = 0.0;
uniform vec4 track_color : source_color = vec4(0.10, 0.14, 0.18, 0.55);
uniform vec4 fill_color : source_color = vec4(1.0, 0.72, 0.22, 0.95);
uniform vec4 half_color : source_color = vec4(0.18, 0.96, 0.72, 0.95);
void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	// Clockwise angle starting from -Z (top / 12 o'clock)
	float ang = atan(p.x, -p.y);
	if (ang < 0.0) {
		ang += 6.2831853;
	}
	float frac = ang / 6.2831853;

	float outer_ring = smoothstep(0.68, 0.71, d) * (1.0 - smoothstep(0.84, 0.87, d));
	float inner_ring = smoothstep(0.46, 0.48, d) * (1.0 - smoothstep(0.51, 0.53, d)) * (0.35 + pulse_glow * 0.45);
	float active_fill = step(frac, progress) * outer_ring;
	float locked_half = step(frac, 0.5) * outer_ring * half_locked;

	// Prominent 50% halfway checkpoint notch at 6 o'clock (ang = PI -> p.x=0, p.y>0)
	float notch_dist = length(vec2(p.x, p.y - 0.775));
	float notch = (1.0 - smoothstep(0.06, 0.09, notch_dist)) * show_half_tick;

	vec3 col = track_color.rgb;
	float alpha = (outer_ring * track_color.a + inner_ring * 0.55);

	if (locked_half > 0.01) {
		col = mix(col, half_color.rgb, 0.85);
		alpha = max(alpha, locked_half * half_color.a);
	}
	if (active_fill > 0.01) {
		vec3 fcol = (half_locked > 0.5 && frac >= 0.5) ? half_color.rgb : fill_color.rgb;
		col = mix(col, fcol, 0.96);
		alpha = max(alpha, active_fill * fill_color.a);
	}
	if (inner_ring > 0.01) {
		vec3 icol = (progress > 0.0 || half_locked > 0.5) ? mix(fill_color.rgb, half_color.rgb, half_locked * 0.65) : fill_color.rgb;
		col = mix(col, icol, inner_ring * 0.85);
		alpha = max(alpha, inner_ring * 0.85);
	}
	if (notch > 0.01) {
		vec3 ncol = half_locked > 0.5 ? vec3(0.75, 1.0, 0.90) : vec3(1.0, 0.92, 0.62);
		col = mix(col, ncol, notch);
		alpha = max(alpha, notch * 0.98);
	}
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.98);
}
"""
	if _wave_shader == null:
		_wave_shader = Shader.new()
		_wave_shader.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec4 wave_color : source_color = vec4(1.0, 0.25, 0.18, 0.90);
uniform float alpha_mult = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	float ring = smoothstep(0.76, 0.84, d) * (1.0 - smoothstep(0.88, 0.96, d));
	ALBEDO = wave_color.rgb * 1.35;
	ALPHA = clamp(ring * wave_color.a * alpha_mult, 0.0, 1.0);
}
"""

func _ready() -> void:
	_build()

func _build() -> void:
	var dark_mat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.11, 0.13, 0.16), 0.36, 0.65)
	var trim_mat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.32, 0.36, 0.42), 0.32, 0.75)
	var accent_mat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.96, 0.70, 0.20), 0.30, 0.55)

	var base: MeshInstance3D = MeshInstance3D.new()
	var bm: CylinderMesh = CylinderMesh.new()
	bm.top_radius = 0.18
	bm.bottom_radius = 0.22
	bm.height = 0.08
	bm.radial_segments = 6
	base.mesh = bm
	base.position = Vector3(0.0, 0.04, 0.0)
	base.material_override = dark_mat
	add_child(base)

	_core = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.065
	cm.bottom_radius = 0.065
	cm.height = 0.28
	cm.radial_segments = 10
	_core.mesh = cm
	_core.position = Vector3(0.0, 0.20, 0.0)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.albedo_color = Color(0.98, 0.78, 0.22)
	_core.material_override = _beacon_mat
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_core)

	for i: int in range(3):
		var ang: float = float(i) * TAU / 3.0
		var fin: MeshInstance3D = MeshInstance3D.new()
		var fm: BoxMesh = BoxMesh.new()
		fm.size = Vector3(0.045, 0.30, 0.12)
		fin.mesh = fm
		fin.position = Vector3(cos(ang) * 0.12, 0.20, sin(ang) * 0.12)
		fin.rotation.y = -ang + PI * 0.5
		fin.rotation.x = 0.14
		fin.material_override = trim_mat
		add_child(fin)

	var cap: MeshInstance3D = MeshInstance3D.new()
	var cap_m: CylinderMesh = CylinderMesh.new()
	cap_m.top_radius = 0.12
	cap_m.bottom_radius = 0.15
	cap_m.height = 0.06
	cap_m.radial_segments = 6
	cap.mesh = cap_m
	cap.position = Vector3(0.0, 0.36, 0.0)
	cap.material_override = accent_mat
	add_child(cap)

	_ring = Node3D.new()
	_ring.position = Vector3(0.0, 0.28, 0.0)
	var torus: MeshInstance3D = MeshInstance3D.new()
	var tm: TorusMesh = TorusMesh.new()
	tm.inner_radius = 0.14
	tm.outer_radius = 0.165
	tm.rings = 16
	tm.ring_segments = 6
	torus.mesh = tm
	torus.material_override = dark_mat
	torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.add_child(torus)
	add_child(_ring)

	# Glowing energy halo torus that spins around the bomb during planting/defusing/active states
	_halo_ring = Node3D.new()
	_halo_ring.position = Vector3(0.0, 0.28, 0.0)
	var htorus: MeshInstance3D = MeshInstance3D.new()
	var htm: TorusMesh = TorusMesh.new()
	htm.inner_radius = 0.24
	htm.outer_radius = 0.265
	htm.rings = 24
	htm.ring_segments = 6
	htorus.mesh = htm
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.albedo_color = Color(1.0, 0.72, 0.22, 0.0)
	htorus.material_override = _halo_mat
	htorus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo_ring.add_child(htorus)
	_halo_ring.visible = false
	add_child(_halo_ring)

	# Circular radial floor ring shader (plant progress, defuse progress, half-defuse checkpoint)
	if DisplayServer.get_name() != "headless":
		_ensure_shaders()
		_ground_ring = MeshInstance3D.new()
		_ground_ring.mesh = _plane_mesh
		_ground_ring.position = Vector3(0.0, 0.032, 0.0)
		_ground_ring.scale = Vector3(1.15, 1.0, 1.15)
		_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground_ring_mat = ShaderMaterial.new()
		_ground_ring_mat.shader = _radial_shader
		_ground_ring.material_override = _ground_ring_mat
		_ground_ring.visible = false
		add_child(_ground_ring)

func set_deployed(deployed: bool, pulse_active: bool = false) -> void:
	is_deployed = deployed
	if _beacon_mat != null:
		if deployed:
			_beacon_mat.albedo_color = Color(1.0, 0.20, 0.22) if pulse_active else Color(0.55, 0.10, 0.12)
		else:
			_beacon_mat.albedo_color = Color(0.98, 0.78, 0.22)

func set_visual_state(obj_state: int, progress: float = 0.0, half: bool = false) -> void:
	visual_state = obj_state
	interact_progress = clampf(progress, 0.0, 1.0)
	half_reached = half
	is_deployed = (obj_state == GameEnums.ObjectiveState.DEPLOYED or obj_state == GameEnums.ObjectiveState.DISABLING)

	if _beacon_mat != null:
		match obj_state:
			GameEnums.ObjectiveState.DEPLOYING:
				_beacon_mat.albedo_color = Color(1.0, 0.76, 0.22).lerp(Color(1.0, 0.34, 0.18), interact_progress)
			GameEnums.ObjectiveState.DEPLOYED:
				_beacon_mat.albedo_color = Color(0.18, 0.90, 0.76) if half else Color(0.68, 0.12, 0.14)
			GameEnums.ObjectiveState.DISABLING:
				_beacon_mat.albedo_color = Color(0.22, 0.96, 0.74) if half else Color(0.24, 0.80, 1.0)
			GameEnums.ObjectiveState.DISABLED:
				_beacon_mat.albedo_color = Color(0.24, 0.86, 1.0)
			_:
				_beacon_mat.albedo_color = Color(0.98, 0.78, 0.22)

	if _halo_ring != null and _halo_mat != null:
		match obj_state:
			GameEnums.ObjectiveState.DEPLOYING:
				_halo_ring.visible = true
				_halo_mat.albedo_color = Color(1.0, 0.72, 0.20, 0.85)
				_halo_ring.scale = Vector3.ONE * lerpf(0.75, 1.18, interact_progress)
			GameEnums.ObjectiveState.DISABLING:
				_halo_ring.visible = true
				_halo_mat.albedo_color = Color(0.18, 0.96, 0.72, 0.90) if half else Color(0.24, 0.82, 1.0, 0.88)
				_halo_ring.scale = Vector3.ONE * lerpf(1.22, 0.80, interact_progress)
			GameEnums.ObjectiveState.DEPLOYED:
				_halo_ring.visible = true
				_halo_mat.albedo_color = Color(0.18, 0.92, 0.72, 0.58) if half else Color(1.0, 0.24, 0.20, 0.35)
				_halo_ring.scale = Vector3.ONE * 1.0
			_:
				_halo_ring.visible = false

	if _ground_ring != null and _ground_ring_mat != null:
		match obj_state:
			GameEnums.ObjectiveState.DROPPED:
				_ground_ring.visible = true
				_ground_ring.scale = Vector3(0.78, 1.0, 0.78)
				_ground_ring_mat.set_shader_parameter("progress", 0.0)
				_ground_ring_mat.set_shader_parameter("show_half_tick", 0.0)
				_ground_ring_mat.set_shader_parameter("half_locked", 0.0)
				_ground_ring_mat.set_shader_parameter("track_color", Color(0.98, 0.78, 0.22, 0.42))
				_ground_ring_mat.set_shader_parameter("fill_color", Color(1.0, 0.82, 0.28, 0.85))
			GameEnums.ObjectiveState.DEPLOYING:
				_ground_ring.visible = true
				var ps: float = lerpf(0.95, 1.38, interact_progress)
				_ground_ring.scale = Vector3(ps, 1.0, ps)
				_ground_ring_mat.set_shader_parameter("progress", interact_progress)
				_ground_ring_mat.set_shader_parameter("show_half_tick", 0.0)
				_ground_ring_mat.set_shader_parameter("half_locked", 0.0)
				_ground_ring_mat.set_shader_parameter("track_color", Color(0.16, 0.12, 0.08, 0.55))
				_ground_ring_mat.set_shader_parameter("fill_color", Color(1.0, 0.68, 0.20, 0.96).lerp(Color(1.0, 0.30, 0.18, 0.98), interact_progress))
			GameEnums.ObjectiveState.DEPLOYED:
				_ground_ring.visible = true
				_ground_ring.scale = Vector3(1.18, 1.0, 1.18)
				_ground_ring_mat.set_shader_parameter("progress", 0.0)
				_ground_ring_mat.set_shader_parameter("show_half_tick", 1.0 if half else 0.0)
				_ground_ring_mat.set_shader_parameter("half_locked", 1.0 if half else 0.0)
				_ground_ring_mat.set_shader_parameter("track_color", Color(0.95, 0.22, 0.18, 0.48))
				_ground_ring_mat.set_shader_parameter("fill_color", Color(1.0, 0.28, 0.20, 0.90))
			GameEnums.ObjectiveState.DISABLING:
				_ground_ring.visible = true
				_ground_ring.scale = Vector3(1.36, 1.0, 1.36)
				_ground_ring_mat.set_shader_parameter("progress", interact_progress)
				_ground_ring_mat.set_shader_parameter("show_half_tick", 1.0)
				_ground_ring_mat.set_shader_parameter("half_locked", 1.0 if half else 0.0)
				_ground_ring_mat.set_shader_parameter("track_color", Color(0.08, 0.16, 0.22, 0.65))
				_ground_ring_mat.set_shader_parameter("fill_color", Color(0.24, 0.84, 1.0, 0.96))
			GameEnums.ObjectiveState.DISABLED:
				_ground_ring.visible = true
				_ground_ring.scale = Vector3(1.05, 1.0, 1.05)
				_ground_ring_mat.set_shader_parameter("progress", 1.0)
				_ground_ring_mat.set_shader_parameter("show_half_tick", 0.0)
				_ground_ring_mat.set_shader_parameter("half_locked", 1.0)
				_ground_ring_mat.set_shader_parameter("track_color", Color(0.10, 0.22, 0.28, 0.45))
				_ground_ring_mat.set_shader_parameter("fill_color", Color(0.24, 0.88, 1.0, 0.72))
			_:
				_ground_ring.visible = false

func trigger_beep_flash(urgency: float = 0.0) -> void:
	_pulse_timer = 0.16
	if _beacon_mat != null:
		_beacon_mat.albedo_color = Color(1.0, 0.25, 0.18)
	var max_r: float = lerpf(2.8, 5.2, clampf(urgency, 0.0, 1.0))
	var dur: float = lerpf(0.65, 0.38, clampf(urgency, 0.0, 1.0))
	_spawn_shockwave_ring(Color(1.0, 0.26, 0.18, 0.85), max_r, dur, 0.045)

func trigger_plant_complete_burst() -> void:
	_spawn_shockwave_ring(Color(1.0, 0.62, 0.20, 0.95), 6.2, 0.78, 0.055)
	_spawn_shockwave_ring(Color(1.0, 0.28, 0.18, 0.85), 4.4, 0.62, 0.075)

func trigger_half_defuse_burst() -> void:
	_spawn_shockwave_ring(Color(0.18, 0.96, 0.74, 0.98), 4.8, 0.72, 0.055)
	_spawn_shockwave_ring(Color(0.75, 1.0, 0.92, 0.80), 3.0, 0.48, 0.07)

func trigger_defused_burst() -> void:
	_spawn_shockwave_ring(Color(0.22, 0.86, 1.0, 0.95), 7.5, 1.05, 0.055)
	_spawn_shockwave_ring(Color(0.18, 0.96, 0.74, 0.82), 5.0, 0.82, 0.075)

func _spawn_shockwave_ring(color: Color, max_radius: float, duration: float, y_offset: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shaders()
	var rm: MeshInstance3D = MeshInstance3D.new()
	rm.mesh = _plane_mesh
	rm.position = Vector3(0.0, y_offset, 0.0)
	rm.scale = Vector3(0.32, 1.0, 0.32)
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat: ShaderMaterial = ShaderMaterial.new()
	rmat.shader = _wave_shader
	rmat.set_shader_parameter("wave_color", color)
	rmat.set_shader_parameter("alpha_mult", 1.0)
	rm.material_override = rmat
	add_child(rm)
	_active_pulses.append({"mesh": rm, "mat": rmat, "t": 0.0, "dur": duration, "max_r": max_radius})

func _process(delta: float) -> void:
	var t_ms: float = float(Time.get_ticks_msec()) * 0.001
	if _ring != null:
		var spin: float = 0.9
		var bob: float = 0.0
		match visual_state:
			GameEnums.ObjectiveState.DEPLOYING:
				spin = lerpf(2.2, 6.5, interact_progress)
				bob = sin(t_ms * 10.0) * 0.02 + interact_progress * 0.06
			GameEnums.ObjectiveState.DISABLING:
				spin = lerpf(3.5, 7.5, interact_progress)
				bob = sin(t_ms * 12.0) * 0.03
			GameEnums.ObjectiveState.DEPLOYED:
				spin = 3.6
				bob = sin(t_ms * 8.0) * 0.03
			GameEnums.ObjectiveState.DISABLED:
				spin = 0.3
			_:
				spin = 0.9
		_ring.rotation.y += delta * spin
		_ring.position.y = 0.28 + bob

	if _halo_ring != null and _halo_ring.visible:
		_halo_ring.rotation.y -= delta * (4.8 if visual_state == GameEnums.ObjectiveState.DISABLING else 3.2)
		_halo_ring.rotation.x = sin(t_ms * 2.4) * 0.32
		_halo_ring.rotation.z = cos(t_ms * 2.0) * 0.26

	if _ground_ring_mat != null and _ground_ring != null and _ground_ring.visible:
		var glow: float = 0.5 + 0.5 * sin(t_ms * (9.0 if is_deployed else 4.2))
		_ground_ring_mat.set_shader_parameter("pulse_glow", glow)

	if _pulse_timer > 0.0:
		_pulse_timer -= delta
		if _pulse_timer <= 0.0 and is_deployed and _beacon_mat != null:
			_beacon_mat.albedo_color = Color(0.16, 0.72, 0.58) if half_reached else Color(0.45, 0.08, 0.10)

	# Update expanding circular shockwave rings
	for i: int in range(_active_pulses.size() - 1, -1, -1):
		var p: Dictionary = _active_pulses[i]
		var nt: float = float(p["t"]) + delta
		var dur: float = float(p["dur"])
		var rm: MeshInstance3D = p["mesh"] as MeshInstance3D
		if not is_instance_valid(rm) or nt >= dur:
			if is_instance_valid(rm):
				rm.queue_free()
			_active_pulses.remove_at(i)
			continue
		p["t"] = nt
		var u: float = nt / dur
		var eu: float = 1.0 - pow(1.0 - u, 2.5)
		var r: float = lerpf(0.32, float(p["max_r"]), eu)
		rm.scale = Vector3(r, 1.0, r)
		(p["mat"] as ShaderMaterial).set_shader_parameter("alpha_mult", pow(1.0 - u, 1.3))
