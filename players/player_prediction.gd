class_name PlayerPrediction
extends RefCounted

const MAX_HISTORY: int = 128
const RECONCILE_POS_THRESHOLD: float = 0.025
const RECONCILE_VEL_THRESHOLD: float = 0.15
const HARD_SNAP_THRESHOLD: float = 2.0

var _history: Array[Dictionary] = []
var last_reconcile_error: float = 0.0
var last_reconcile_offset: Vector3 = Vector3.ZERO
var reconcile_count: int = 0

func clear() -> void:
	_history.clear()
	last_reconcile_error = 0.0
	last_reconcile_offset = Vector3.ZERO

func record(
	seq: int,
	input: Dictionary,
	pos: Vector3,
	vel: Vector3,
	grounded: bool,
	crouched: bool,
	dt: float = 1.0 / 60.0,
	extra_state: Dictionary = {}
) -> void:
	_history.append({
		"seq": seq,
		"input": input,
		"dt": dt,
		"pos": pos,
		"vel": vel,
		"grounded": grounded,
		"crouched": crouched,
		"extra": extra_state,
	})
	while _history.size() > MAX_HISTORY:
		_history.pop_front()

func get_pending_count() -> int:
	return _history.size()

func get_redundant_inputs(max_count: int = 4) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var start: int = maxi(0, _history.size() - max_count)
	for i: int in range(start, _history.size()):
		out.append(_history[i]["input"])
	return out

func reconcile(
	ack_seq: int,
	server_pos: Vector3,
	server_vel: Vector3,
	server_grounded: bool,
	server_crouched: bool,
	player: Node,
	dt: float
) -> bool:
	last_reconcile_offset = Vector3.ZERO
	if ack_seq <= 0:
		return false
	var idx: int = -1
	for i: int in range(_history.size()):
		if int(_history[i]["seq"]) == ack_seq:
			idx = i
			break
	if idx < 0:
		# Too old or already processed; only snap if wildly diverged
		var stale_err: float = player.global_position.distance_to(server_pos)
		if stale_err > HARD_SNAP_THRESHOLD:
			player.apply_authoritative_state(server_pos, server_vel, server_grounded, server_crouched)
			player.reset_prediction_visual_offset()
			player.reset_phys_interp_prev()
			_history.clear()
			return true
		return false

	var ack_entry: Dictionary = _history[idx]
	var predicted_pos: Vector3 = ack_entry["pos"] as Vector3
	var predicted_vel: Vector3 = ack_entry["vel"] as Vector3
	var pos_err: float = predicted_pos.distance_to(server_pos)
	var vel_err: float = predicted_vel.distance_to(server_vel)
	last_reconcile_error = pos_err

	# Remove acknowledged and older entries
	_history = _history.slice(idx + 1)

	var crouch_mismatch: bool = bool(ack_entry["crouched"]) != server_crouched
	if pos_err <= RECONCILE_POS_THRESHOLD and vel_err <= RECONCILE_VEL_THRESHOLD and not crouch_mismatch:
		return false

	# Rewind to authoritative state and replay unacknowledged inputs
	# without clobbering the player's live mouse look angles or emitting audio/landing signals.
	reconcile_count += 1
	var pre_replay_pos: Vector3 = player.global_position
	var saved_yaw: float = player.aim_yaw
	var saved_pitch: float = player.aim_pitch
	var saved_rot_y: float = player.rotation.y
	var saved_replaying: bool = player.is_replaying_prediction
	player.is_replaying_prediction = true

	var extra_raw: Variant = ack_entry.get("extra", {})
	var ack_extra: Dictionary = extra_raw if extra_raw is Dictionary else {}
	player.apply_authoritative_state(server_pos, server_vel, server_grounded, server_crouched)
	if not ack_extra.is_empty():
		player.apply_prediction_extra_state(ack_extra)

	for entry: Dictionary in _history:
		var inp: Dictionary = entry["input"] as Dictionary
		var step_dt: float = float(entry.get("dt", dt))
		player.simulate_movement(inp, step_dt, false)
		entry["pos"] = player.global_position
		entry["vel"] = player.velocity
		entry["grounded"] = player.is_on_floor()
		entry["crouched"] = player.is_crouched
		entry["extra"] = player.get_prediction_extra_state()

	player.aim_yaw = saved_yaw
	player.aim_pitch = saved_pitch
	player.rotation.y = saved_rot_y
	player.is_replaying_prediction = saved_replaying

	var correction: Vector3 = player.global_position - pre_replay_pos
	last_reconcile_offset = correction
	if correction.length() <= HARD_SNAP_THRESHOLD and correction.length_squared() > 0.000001:
		player.add_prediction_visual_offset(-correction)
		player.shift_phys_interp_prev(correction)
	elif correction.length() > HARD_SNAP_THRESHOLD:
		player.reset_prediction_visual_offset()
		player.reset_phys_interp_prev()
	return true
