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
var _flames: Array[MeshInstance3D] = []
var _players_ref: Dictionary = {}
var _targets_ref: Array = []

signal player_burned(victim_id: int, amount: float, attacker_id: int)
signal player_self_healed(player_id: int, amount: float)
signal target_burned(target_node: Node3D, amount: float, killed: bool)

static var _pool_shader: Shader = null
static var _flame_mat: StandardMaterial3D = null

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
	return [sm, _flame_mat]

static func _ensure_pool_shader() -> void:
	if _flame_mat == null:
		_flame_mat = StandardMaterial3D.new()
		_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flame_mat.albedo_color = Color(1.0, 0.52, 0.10, 0.72)
	if _pool_shader != null:
		return
	_pool_shader = Shader.new()
	_pool_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_opaque, cull_disabled;
uniform float fade = 1.0;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float flicker = sin(uv.x * 9.0 + TIME * 7.0) * cos(uv.y * 8.0 - TIME * 6.0) * 0.14;
	float edge = smoothstep(1.0, 0.62, r + flicker * 0.35);
	vec3 hot = vec3(1.0, 0.88, 0.32);
	vec3 mid = vec3(1.0, 0.36, 0.06);
	vec3 outer = vec3(0.65, 0.10, 0.02);
	vec3 col = mix(hot, mid, clamp(r * 1.15, 0.0, 1.0));
	col = mix(col, outer, smoothstep(0.6, 0.95, r));
	ALBEDO = col;
	ALPHA = edge * 0.82 * fade;
}
"""

func set_damage_targets(players_dict: Dictionary, targets_list: Array) -> void:
	_players_ref = players_dict
	_targets_ref = targets_list

func setup(pos: Vector3, zone_radius: float = 4.2, zone_duration: float = 5.0, p_thrower_id: int = -1, p_thrower_team: int = GameEnums.Team.NONE) -> void:
	global_position = Vector3(pos.x, pos.y + 0.06, pos.z)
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
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.06
		cm.radial_segments = 24
		disk.mesh = cm
		disk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = _pool_shader
		disk.material_override = _shader_mat
		add_child(disk)

		# Simple flickering flame tongues rising around the fiery pool
		var fmat: StandardMaterial3D = _flame_mat
		for i: int in range(10):
			var fl: MeshInstance3D = MeshInstance3D.new()
			var cone: CylinderMesh = CylinderMesh.new()
			cone.top_radius = 0.02
			cone.bottom_radius = 0.34
			cone.height = 0.95
			cone.radial_segments = 6
			fl.mesh = cone
			var ang: float = float(i) * TAU / 10.0
			var dist: float = radius * (0.28 + 0.50 * fmod(float(i) * 0.37, 1.0))
			fl.position = Vector3(cos(ang) * dist, 0.42, sin(ang) * dist)
			fl.material_override = fmat
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(fl)
			_flames.append(fl)

func _physics_process(delta: float) -> void:
	_timer += delta
	_tick_accum += delta

	if _shader_mat != null and _timer > duration - 1.0:
		_shader_mat.set_shader_parameter("fade", clampf((duration - _timer) / 1.0, 0.0, 1.0))
	for i: int in range(_flames.size()):
		var fl: MeshInstance3D = _flames[i]
		if is_instance_valid(fl):
			var sy: float = 0.65 + 0.55 * absf(sin(_timer * 10.5 + float(i) * 1.9))
			if _timer > duration - 1.0:
				sy *= clampf((duration - _timer) / 1.0, 0.0, 1.0)
			fl.scale = Vector3(1.0, maxf(0.05, sy), 1.0)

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
