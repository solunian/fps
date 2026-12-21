class_name MollyZone
extends Area3D

# Phoenix-style Hot Hands molly:
# Fiery pool that burns enemies (55 DPS) and gently heals the thrower (+12 HP/s).
# Does NOT damage teammates.

var radius: float = 4.2
var duration: float = 5.0
var enemy_dps: float = 60.0
var self_hps: float = 12.0
var thrower_id: int = -1
var thrower_team: int = GameEnums.Team.NONE
var _timer: float = 0.0
var _tick_accum: float = 0.0
var _shader_mat: ShaderMaterial = null
var _flame_mat: ShaderMaterial = null
var _ember_mat: ShaderMaterial = null
var _flames: Array[MeshInstance3D] = []
var _flame_base_scales: PackedFloat32Array = PackedFloat32Array()
var _embers: Array[MeshInstance3D] = []
var _ember_seeds: Array[Vector4] = []
var _last_fade_val: float = 1.0
var _players_ref: Dictionary = {}
var _targets_ref: Array = []

signal player_burned(victim_id: int, amount: float, attacker_id: int)
signal player_self_healed(player_id: int, amount: float)
signal target_burned(target_node: Node3D, amount: float, killed: bool)

static var _pool_shader: Shader = null
static var _flame_shader: Shader = null
static var _ember_shader: Shader = null
static var _plane_mesh: PlaneMesh = null
static var _flame_quad: QuadMesh = null
static var _ember_quad: QuadMesh = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_pool_shader()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_pool_shader()
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _pool_shader
	var fm: ShaderMaterial = ShaderMaterial.new()
	fm.shader = _flame_shader
	var em: ShaderMaterial = ShaderMaterial.new()
	em.shader = _ember_shader
	return [sm, fm, em]

static func _ensure_pool_shader() -> void:
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _flame_quad == null:
		_flame_quad = QuadMesh.new()
		_flame_quad.size = Vector2(0.76, 1.05)
	if _ember_quad == null:
		_ember_quad = QuadMesh.new()
		_ember_quad.size = Vector2(0.11, 0.11)
	if _pool_shader == null:
		_pool_shader = Shader.new()
		_pool_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float fade = 1.0;
uniform float bloom = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x);
	float rb = r / max(0.01, bloom);

	vec2 flow = uv * 3.8 + vec2(TIME * 0.42, -TIME * 0.36);
	float n1 = vnoise(flow);
	float n2 = vnoise(uv * 8.2 - vec2(TIME * 0.65, TIME * 0.48) + vec2(n1 * 1.4));
	float swirl = sin(ang * 5.0 - rb * 5.2 + TIME * 2.6 + n1 * 2.5) * 0.5 + 0.5;
	float heat = clamp(n1 * 0.50 + n2 * 0.32 + swirl * 0.18, 0.0, 1.0);

	// Crisp charred soot skirt + glowing readable ember boundary ring at 0.90..0.97
	float wobble = (n2 - 0.5) * 0.045;
	float body = 1.0 - smoothstep(0.84, 0.96, rb + wobble);
	float rim = smoothstep(0.84, 0.915, rb + wobble * 0.5) * (1.0 - smoothstep(0.945, 0.995, rb + wobble * 0.5));
	float outer_scorch = (1.0 - smoothstep(0.92, 1.04, rb)) * 0.24;

	vec3 scorch = vec3(0.14, 0.06, 0.04);
	vec3 ember_dark = vec3(0.56, 0.10, 0.02);
	vec3 molten_mid = vec3(0.96, 0.34, 0.05);
	vec3 core_gold = vec3(1.0, 0.84, 0.34);

	vec3 col = mix(scorch, ember_dark, smoothstep(0.05, 0.45, body));
	float inner_heat = clamp((1.0 - rb * 0.72) * 0.65 + heat * 0.58, 0.0, 1.0);
	col = mix(col, molten_mid, smoothstep(0.32, 0.72, inner_heat));
	col = mix(col, core_gold, smoothstep(0.68, 0.96, inner_heat));

	// Razor-readable molten boundary ring
	float pulse = 0.86 + 0.14 * sin(TIME * 6.5 + ang * 4.0);
	col = mix(col, vec3(1.0, 0.62, 0.18) * pulse, clamp(rim * 1.15, 0.0, 1.0));

	float core_alpha = body * (0.48 + heat * 0.30);
	float alpha = max(max(core_alpha, rim * 0.92), outer_scorch) * fade;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.92);
}
"""
	if _flame_shader == null:
		_flame_shader = Shader.new()
		_flame_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float fade = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

varying float v_seed;

void vertex() {
	// Y-axis billboard facing camera smoothly while staying rooted to the floor
	vec3 world_pos = MODEL_MATRIX[3].xyz;
	v_seed = world_pos.x * 1.73 + world_pos.z * 2.91;
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = cam_pos - world_pos;
	to_cam.y = 0.0;
	if (length(to_cam) > 0.001) {
		vec3 z_dir = normalize(to_cam);
		vec3 x_dir = normalize(cross(vec3(0.0, 1.0, 0.0), z_dir));
		vec3 sx = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(x_dir * sx.x, 0.0),
			vec4(0.0, sx.y, 0.0, 0.0),
			vec4(z_dir * sx.z, 0.0),
			vec4(world_pos, 1.0)
		);
	}
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float y = clamp(1.0 - UV.y, 0.0, 1.0); // 0 = base, 1 = tip
	float sway = sin(TIME * 7.5 + y * 5.0 + v_seed) * 0.22 * y;
	float n = vnoise(vec2(x * 2.4 + sway, y * 3.8 - TIME * 4.8 + v_seed * 0.6));
	float width = mix(0.68, 0.08, pow(y, 0.85)) * (0.78 + n * 0.36);
	float dist = abs(x - sway * 0.45);
	float shape = (1.0 - smoothstep(width * 0.42, width, dist)) * smoothstep(0.0, 0.14, y) * (1.0 - smoothstep(0.68, 1.0, y));
	float inner = (1.0 - smoothstep(0.0, width * 0.55, dist)) * (1.0 - smoothstep(0.0, 0.58, y));
	vec3 tip_col = vec3(0.92, 0.20, 0.04);
	vec3 mid_col = vec3(1.0, 0.48, 0.08);
	vec3 base_col = vec3(1.0, 0.90, 0.52);
	vec3 col = mix(tip_col, mid_col, smoothstep(0.85, 0.25, y));
	col = mix(col, base_col, clamp(inner * 1.15, 0.0, 1.0));
	ALBEDO = col * shape * 1.1;
	ALPHA = clamp(shape * 0.72 * fade, 0.0, 0.85);
}
"""
	if _ember_shader == null:
		_ember_shader = Shader.new()
		_ember_shader.code = """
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
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	ALBEDO = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.92, 0.58), glow) * 1.3;
	ALPHA = clamp(glow * 0.85 * fade, 0.0, 0.95);
}
"""

func set_damage_targets(players_dict: Dictionary, targets_list: Array) -> void:
	_players_ref = players_dict
	_targets_ref = targets_list

func setup(pos: Vector3, zone_radius: float = 4.2, zone_duration: float = 5.0, p_thrower_id: int = -1, p_thrower_team: int = GameEnums.Team.NONE) -> void:
	global_position = Vector3(pos.x, pos.y + 0.05, pos.z)
	radius = zone_radius
	duration = zone_duration
	thrower_id = p_thrower_id
	thrower_team = p_thrower_team
	collision_layer = 0
	collision_mask = GameEnums.LAYER_PLAYER
	monitoring = true
	monitorable = false

	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 2.4
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.0, 0.0)
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		_ensure_pool_shader()
		var disk: MeshInstance3D = MeshInstance3D.new()
		disk.mesh = _plane_mesh
		disk.scale = Vector3(radius * 1.03, 1.0, radius * 1.03)
		disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = _pool_shader
		_shader_mat.set_shader_parameter("bloom", 0.35)
		disk.material_override = _shader_mat
		add_child(disk)

		var tw_b: Tween = create_tween()
		tw_b.tween_method(func(v: float) -> void:
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("bloom", v)
		, 0.35, 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

		# Refined camera-facing flame tongues distributed cleanly around the molten pool
		_flame_mat = ShaderMaterial.new()
		_flame_mat.shader = _flame_shader
		_flame_mat.set_shader_parameter("fade", 1.0)
		var flame_count: int = 8
		for i: int in range(flame_count):
			var fl: MeshInstance3D = MeshInstance3D.new()
			fl.mesh = _flame_quad
			var ang: float = float(i) * TAU / float(flame_count) + sin(float(i) * 1.7) * 0.22
			var dist: float = radius * (0.24 + 0.56 * fmod(float(i) * 0.41 + 0.17, 1.0))
			var base_s: float = 0.82 + 0.36 * fmod(float(i) * 0.53, 1.0)
			fl.position = Vector3(cos(ang) * dist, 0.44 * base_s, sin(ang) * dist)
			fl.scale = Vector3(base_s, base_s, 1.0)
			fl.material_override = _flame_mat
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fl)
			_flames.append(fl)
			_flame_base_scales.append(base_s)

		# Sparse gentle rising ember wisps
		_ember_mat = ShaderMaterial.new()
		_ember_mat.shader = _ember_shader
		_ember_mat.set_shader_parameter("fade", 1.0)
		var ember_count: int = 8
		for i: int in range(ember_count):
			var em: MeshInstance3D = MeshInstance3D.new()
			em.mesh = _ember_quad
			var ang_e: float = float(i) * TAU / float(ember_count) + 0.31
			var dist_e: float = radius * (0.18 + 0.68 * fmod(float(i) * 0.61 + 0.11, 1.0))
			var phase_e: float = fmod(float(i) * 0.29, 1.0)
			var spd_e: float = 0.52 + 0.38 * fmod(float(i) * 0.47, 1.0)
			em.material_override = _ember_mat
			em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(em)
			_embers.append(em)
			_ember_seeds.append(Vector4(ang_e, dist_e, phase_e, spd_e))

func _physics_process(delta: float) -> void:
	_timer += delta
	_tick_accum += delta

	var fade_val: float = 1.0
	if _timer > duration - 1.0:
		fade_val = clampf((duration - _timer) / 1.0, 0.0, 1.0)
	if absf(fade_val - _last_fade_val) > 0.002:
		_last_fade_val = fade_val
		if _shader_mat != null:
			_shader_mat.set_shader_parameter("fade", fade_val)
		if _flame_mat != null:
			_flame_mat.set_shader_parameter("fade", fade_val)
		if _ember_mat != null:
			_ember_mat.set_shader_parameter("fade", fade_val)

	for i: int in range(_flames.size()):
		var fl: MeshInstance3D = _flames[i]
		if is_instance_valid(fl):
			var bs: float = _flame_base_scales[i]
			var flicker: float = 0.80 + 0.28 * sin(_timer * 9.5 + float(i) * 2.1) + 0.12 * cos(_timer * 14.3 + float(i) * 1.3)
			var sy: float = bs * flicker * maxf(0.12, fade_val)
			fl.scale = Vector3(bs * (0.92 + 0.10 * sin(_timer * 7.0 + float(i))), maxf(0.05, sy), 1.0)
			fl.position.y = 0.44 * sy

	for i: int in range(_embers.size()):
		var em: MeshInstance3D = _embers[i]
		if is_instance_valid(em):
			var s: Vector4 = _ember_seeds[i]
			var u: float = fmod(_timer * s.w + s.z, 1.0)
			var drift_ang: float = s.x + sin(_timer * 1.9 + float(i)) * 0.18
			var r_e: float = s.y * (1.0 - 0.12 * u)
			em.position = Vector3(cos(drift_ang) * r_e, 0.14 + u * 2.15, sin(drift_ang) * r_e)
			var es: float = sin(u * PI) * (0.72 + 0.40 * fade_val)
			em.scale = Vector3.ONE * maxf(0.01, es)

	# Apply damage/heal in clean 0.20s ticks (server authoritative!)
	if _tick_accum >= 0.20 and NetworkManager.is_server():
		var tick_dt: float = _tick_accum
		_tick_accum = 0.0
		var hit_players: Dictionary = {}

		# Reliable geometric radius check against all players (never misses on steps/boxes/Jolt edge cases)
		if not _players_ref.is_empty():
			for pid_v: Variant in _players_ref.keys():
				var p: PlayerController = _players_ref[pid_v] as PlayerController
				if p == null or not is_instance_valid(p) or not p.health_comp.is_alive:
					continue
				if _is_point_in_zone(p.global_position):
					hit_players[p.peer_id] = p
		# Fallback to physics overlap bodies when used standalone (e.g. unit tests)
		for body: Node3D in get_overlapping_bodies():
			if body is PlayerController:
				var pb: PlayerController = body as PlayerController
				if pb.health_comp.is_alive:
					hit_players[pb.peer_id] = pb

		for pid_k: Variant in hit_players.keys():
			var p: PlayerController = hit_players[pid_k] as PlayerController
			if p.peer_id == thrower_id:
				var gained: float = p.health_comp.heal(self_hps * tick_dt)
				if gained > 0.001:
					player_self_healed.emit(p.peer_id, gained)
			elif GameEnums.can_damage(thrower_team, p.team, thrower_id, p.peer_id):
				var res: Dictionary = p.health_comp.apply_damage(enemy_dps * tick_dt, thrower_id, "molly", GameEnums.HitZone.BODY)
				if _players_ref.has(thrower_id):
					var caster_p: PlayerController = _players_ref[thrower_id] as PlayerController
					if caster_p != null and is_instance_valid(caster_p):
						caster_p.health_comp.record_damage_dealt(p.peer_id, float(res["applied"]), GameEnums.HitZone.BODY)
				player_burned.emit(p.peer_id, float(res["applied"]), thrower_id)

		# Also burn PracticeTargets in Practice Range!
		for t_v: Variant in _targets_ref:
			if t_v is PracticeTarget:
				var pt: PracticeTarget = t_v as PracticeTarget
				if is_instance_valid(pt) and pt._alive and _is_point_in_zone(pt.global_position):
					var killed: bool = pt.apply_target_hit(enemy_dps * tick_dt, GameEnums.HitZone.BODY)
					target_burned.emit(pt, enemy_dps * tick_dt, killed)

	if _timer >= duration:
		queue_free()

func _is_point_in_zone(pt: Vector3) -> bool:
	var dx: float = pt.x - global_position.x
	var dz: float = pt.z - global_position.z
	if dx * dx + dz * dz > (radius + 0.35) * (radius + 0.35):
		return false
	var dy: float = pt.y - global_position.y
	return dy >= -1.2 and dy <= 2.4
