class_name LagCompensation
extends RefCounted

const MAX_HISTORY_FRAMES: int = 64
const MAX_REWIND_SECONDS: float = 0.25

# Array of {"t": float, "players": {peer_id: {"pos": Vector3, "crouched": bool, "yaw": float}}}
var _history: Array[Dictionary] = []
var last_rewind_ms: float = 0.0

func clear() -> void:
	_history.clear()
	last_rewind_ms = 0.0

static func compute_clamped_rewind(
	server_time: float,
	view_time: float,
	peer_ping_ms: int,
	fallback_interp_delay: float = SnapshotInterpolator.DEFAULT_INTERP_DELAY
) -> float:
	var half_rtt: float = clampf(float(peer_ping_ms) * 0.0005, 0.0, MAX_REWIND_SECONDS)
	var peer_max_rewind: float = clampf(
		half_rtt + SnapshotInterpolator.MAX_INTERP_DELAY + 0.04,
		0.08,
		MAX_REWIND_SECONDS
	)
	var raw_rewind: float
	if view_time < 0.0 or is_nan(view_time) or is_inf(view_time):
		raw_rewind = half_rtt + fallback_interp_delay
	else:
		raw_rewind = server_time - view_time
	return clampf(raw_rewind, 0.0, peer_max_rewind)

func record_frame(sim_time: float, players: Dictionary) -> void:
	var snap: Dictionary = {}
	for pid: int in players.keys():
		var p: Node3D = players[pid] as Node3D
		if p == null or not is_instance_valid(p):
			continue
		if p.has_method("get") or p.get("health_comp") != null:
			var hc: HealthComponent = p.health_comp as HealthComponent
			if hc != null and not hc.is_alive:
				continue
		snap[pid] = {
			"pos": p.global_position,
			"crouched": bool(p.is_crouched),
			"yaw": float(p.aim_yaw),
		}
	_history.append({"t": sim_time, "players": snap})
	while _history.size() > MAX_HISTORY_FRAMES:
		_history.pop_front()

func get_rewind_states(target_time: float, current_time: float) -> Dictionary:
	var clamped_t: float = clampf(target_time, current_time - MAX_REWIND_SECONDS, current_time)
	if _history.is_empty():
		return {}
	if _history.size() == 1 or clamped_t <= float(_history[0]["t"]):
		return _history[0]["players"]

	for i: int in range(_history.size() - 1):
		var a: Dictionary = _history[i]
		var b: Dictionary = _history[i + 1]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if clamped_t >= ta and clamped_t <= tb:
			var frac: float = (clamped_t - ta) / maxf(0.0001, tb - ta)
			var out: Dictionary = {}
			var pa: Dictionary = a["players"]
			var pb: Dictionary = b["players"]
			for pid: int in pb.keys():
				if pa.has(pid):
					out[pid] = {
						"pos": (pa[pid]["pos"] as Vector3).lerp(pb[pid]["pos"] as Vector3, frac),
						"crouched": bool(pb[pid]["crouched"]),
						"yaw": lerp_angle(float(pa[pid]["yaw"]), float(pb[pid]["yaw"]), frac),
					}
				else:
					out[pid] = pb[pid]
			return out
	return _history.back()["players"]

static func _sync_player_hitboxes_to_physics(p: PlayerController) -> void:
	if p == null or not is_instance_valid(p):
		return
	p.force_update_transform()
	for hb: Area3D in [p.head_hitbox, p.body_hitbox, p.limbs_hitbox]:
		if hb != null and is_instance_valid(hb):
			hb.force_update_transform()
			if hb.is_inside_tree():
				PhysicsServer3D.area_set_transform(hb.get_rid(), hb.global_transform)

func execute_rewound(
	shooter_id: int,
	rewind_seconds: float,
	current_time: float,
	players: Dictionary,
	callback: Callable
) -> Variant:
	var clamped_rewind: float = clampf(rewind_seconds, 0.0, MAX_REWIND_SECONDS)
	last_rewind_ms = clamped_rewind * 1000.0
	var rewind_states: Dictionary = get_rewind_states(current_time - clamped_rewind, current_time)
	var saved: Dictionary = {}

	# Temporarily move target players' positions & hitboxes and push transforms immediately
	# to the physics server so Jolt Physics raycasts hit the exact rewound bounds.
	if clamped_rewind > 0.008 and not rewind_states.is_empty():
		for pid: int in rewind_states.keys():
			if pid == shooter_id or not players.has(pid):
				continue
			var p: PlayerController = players[pid] as PlayerController
			if p == null or not is_instance_valid(p) or not p.health_comp.is_alive:
				continue
			saved[pid] = {
				"pos": p.global_position,
				"crouched": p.is_crouched,
				"yaw": p.aim_yaw,
			}
			var rs: Dictionary = rewind_states[pid]
			p.global_position = rs["pos"]
			p.is_crouched = bool(rs["crouched"])
			p.aim_yaw = float(rs.get("yaw", p.aim_yaw))
			p.rotation.y = p.aim_yaw
			p._update_capsule_and_hitboxes()
			_sync_player_hitboxes_to_physics(p)

	var result: Variant = callback.call()

	# Restore immediately and sync back to the physics server
	for pid: int in saved.keys():
		if players.has(pid):
			var p: PlayerController = players[pid] as PlayerController
			if p != null and is_instance_valid(p):
				p.global_position = saved[pid]["pos"]
				p.is_crouched = bool(saved[pid]["crouched"])
				p.aim_yaw = float(saved[pid]["yaw"])
				p.rotation.y = p.aim_yaw
				p._update_capsule_and_hitboxes()
				_sync_player_hitboxes_to_physics(p)

	return result
