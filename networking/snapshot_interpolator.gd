class_name SnapshotInterpolator
extends RefCounted

const MAX_BUFFER: int = 20
var interp_delay: float = 0.075 # ~75ms for smooth 30Hz snapshots

var _snapshots: Array[Dictionary] = []

func clear() -> void:
	_snapshots.clear()

func push_snapshot(server_time: float, pos: Vector3, yaw: float, pitch: float, crouched: bool, grounded: bool) -> void:
	if not _snapshots.is_empty() and server_time <= float(_snapshots.back()["t"]):
		return
	_snapshots.append({
		"t": server_time,
		"pos": pos,
		"yaw": yaw,
		"pitch": pitch,
		"crouched": crouched,
		"grounded": grounded,
	})
	while _snapshots.size() > MAX_BUFFER:
		_snapshots.pop_front()

func sample(current_server_time: float) -> Dictionary:
	if _snapshots.is_empty():
		return {}
	if _snapshots.size() == 1:
		return _snapshots[0]

	var render_t: float = current_server_time - interp_delay
	# If behind oldest sample, return oldest
	if render_t <= float(_snapshots[0]["t"]):
		return _snapshots[0]

	# Find bracketing pair
	for i: int in range(_snapshots.size() - 1):
		var a: Dictionary = _snapshots[i]
		var b: Dictionary = _snapshots[i + 1]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if render_t >= ta and render_t <= tb:
			var frac: float = (render_t - ta) / maxf(0.0001, tb - ta)
			return {
				"pos": (a["pos"] as Vector3).lerp(b["pos"] as Vector3, frac),
				"yaw": lerp_angle(float(a["yaw"]), float(b["yaw"]), frac),
				"pitch": lerpf(float(a["pitch"]), float(b["pitch"]), frac),
				"crouched": bool(b["crouched"]) if frac > 0.5 else bool(a["crouched"]),
				"grounded": bool(b["grounded"]) if frac > 0.5 else bool(a["grounded"]),
			}

	# Slightly past newest sample: mild bounded extrapolation (max 60ms)
	var latest: Dictionary = _snapshots.back()
	var prev: Dictionary = _snapshots[_snapshots.size() - 2]
	var dt: float = float(latest["t"]) - float(prev["t"])
	var extra: float = clampf(render_t - float(latest["t"]), 0.0, 0.06)
	var extrap_pos: Vector3 = latest["pos"] as Vector3
	if dt > 0.001 and extra > 0.0:
		var vel: Vector3 = ((latest["pos"] as Vector3) - (prev["pos"] as Vector3)) / dt
		extrap_pos += vel * extra
	return {
		"pos": extrap_pos,
		"yaw": float(latest["yaw"]),
		"pitch": float(latest["pitch"]),
		"crouched": bool(latest["crouched"]),
		"grounded": bool(latest["grounded"]),
	}
