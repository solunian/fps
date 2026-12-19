class_name PlayerPrediction
extends RefCounted

const MAX_HISTORY: int = 128
const RECONCILE_POS_THRESHOLD: float = 0.04

var _history: Array[Dictionary] = []
var last_reconcile_error: float = 0.0
var reconcile_count: int = 0

func clear() -> void:
	_history.clear()
	last_reconcile_error = 0.0

func record(seq: int, input: Dictionary, pos: Vector3, vel: Vector3, grounded: bool, crouched: bool) -> void:
	_history.append({
		"seq": seq,
		"input": input.duplicate(),
		"pos": pos,
		"vel": vel,
		"grounded": grounded,
		"crouched": crouched,
	})
	while _history.size() > MAX_HISTORY:
		_history.pop_front()

func get_pending_count() -> int:
	return _history.size()

func get_redundant_inputs(max_count: int = 3) -> Array[Dictionary]:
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
	if ack_seq <= 0:
		return false
	var idx: int = -1
	for i: int in range(_history.size()):
		if int(_history[i]["seq"]) == ack_seq:
			idx = i
			break
	if idx < 0:
		# Too old or already processed; only snap if wildly diverged
		if player.global_position.distance_to(server_pos) > 2.5:
			player.apply_authoritative_state(server_pos, server_vel, server_grounded, server_crouched)
			_history.clear()
			return true
		return false

	var predicted_pos: Vector3 = _history[idx]["pos"]
	last_reconcile_error = predicted_pos.distance_to(server_pos)

	# Remove acknowledged and older entries
	var remaining: Array[Dictionary] = []
	for i: int in range(idx + 1, _history.size()):
		remaining.append(_history[i])
	_history = remaining

	if last_reconcile_error <= RECONCILE_POS_THRESHOLD:
		return false

	# Rewind to authoritative state and replay unacknowledged inputs
	reconcile_count += 1
	player.apply_authoritative_state(server_pos, server_vel, server_grounded, server_crouched)
	for entry: Dictionary in _history:
		var inp: Dictionary = entry["input"]
		player.simulate_movement(inp, dt, false)
		entry["pos"] = player.global_position
		entry["vel"] = player.velocity
		entry["grounded"] = player.is_on_floor()
		entry["crouched"] = player.is_crouched
	return true
