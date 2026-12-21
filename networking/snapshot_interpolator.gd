class_name SnapshotInterpolator
extends RefCounted

const MAX_BUFFER: int = 32
const MIN_INTERP_DELAY: float = 0.036
const MAX_INTERP_DELAY: float = 0.160
const DEFAULT_INTERP_DELAY: float = 0.050
const MAX_EXTRAP_SECONDS: float = 0.080
const MAX_EXTRAP_DIST: float = 0.65
const TELEPORT_SNAP_DIST: float = 5.0

var interp_delay: float = DEFAULT_INTERP_DELAY
var _target_interp_delay: float = DEFAULT_INTERP_DELAY
var _snapshots: Array[Dictionary] = []

func clear() -> void:
	_snapshots.clear()

func set_target_interp_delay(target: float) -> void:
	_target_interp_delay = clampf(target, MIN_INTERP_DELAY, MAX_INTERP_DELAY)

func update_delay(delta: float) -> void:
	# Slew slowly so adaptive jitter-buffer widening/shrinking never causes visual pops.
	var max_step: float = 0.05 * maxf(delta, 0.0)
	var diff: float = _target_interp_delay - interp_delay
	if absf(diff) <= max_step:
		interp_delay = _target_interp_delay
	else:
		interp_delay += signf(diff) * max_step

func push_snapshot(
	server_time: float,
	pos: Vector3,
	yaw: float,
	pitch: float,
	crouched: bool,
	grounded: bool,
	vel: Vector3 = Vector3.ZERO
) -> void:
	if not is_finite(server_time) or not pos.is_finite() or not is_finite(yaw) or not is_finite(pitch):
		return
	if not _snapshots.is_empty() and server_time <= float(_snapshots.back()["t"]):
		return
	var has_vel: bool = vel.is_finite() and vel.length_squared() > 0.0001
	_snapshots.append({
		"t": server_time,
		"pos": pos,
		"vel": vel if vel.is_finite() else Vector3.ZERO,
		"has_vel": has_vel,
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
		var only: Dictionary = _snapshots[0]
		return {
			"pos": only["pos"] as Vector3,
			"vel": only["vel"] as Vector3,
			"yaw": float(only["yaw"]),
			"pitch": float(only["pitch"]),
			"crouched": bool(only["crouched"]),
			"grounded": bool(only["grounded"]),
		}

	var render_t: float = current_server_time - interp_delay
	# If behind oldest sample, return oldest
	if render_t <= float(_snapshots[0]["t"]):
		var first: Dictionary = _snapshots[0]
		return {
			"pos": first["pos"] as Vector3,
			"vel": Vector3.ZERO,
			"yaw": float(first["yaw"]),
			"pitch": float(first["pitch"]),
			"crouched": bool(first["crouched"]),
			"grounded": bool(first["grounded"]),
		}

	# Find bracketing pair
	for i: int in range(_snapshots.size() - 1):
		var a: Dictionary = _snapshots[i]
		var b: Dictionary = _snapshots[i + 1]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if render_t >= ta and render_t <= tb:
			var dt: float = maxf(0.0001, tb - ta)
			var frac: float = clampf((render_t - ta) / dt, 0.0, 1.0)
			var pa: Vector3 = a["pos"] as Vector3
			var pb: Vector3 = b["pos"] as Vector3
			# Snap cleanly across teleports/respawns instead of streaking across the map
			if pa.distance_to(pb) > TELEPORT_SNAP_DIST:
				var pick: Dictionary = b if frac >= 0.5 else a
				return {
					"pos": pick["pos"] as Vector3,
					"vel": Vector3.ZERO,
					"yaw": float(pick["yaw"]),
					"pitch": float(pick["pitch"]),
					"crouched": bool(pick["crouched"]),
					"grounded": bool(pick["grounded"]),
				}
			var interp_pos: Vector3
			var interp_vel: Vector3
			var va: Vector3 = a["vel"] as Vector3
			var vb: Vector3 = b["vel"] as Vector3
			var use_hermite: bool = (bool(a.get("has_vel", false)) or bool(b.get("has_vel", false))) and dt <= 0.15
			if use_hermite:
				interp_pos = _hermite_pos(pa, va, pb, vb, dt, frac)
				# Guard against overshoot on sudden stops/wall collisions by clamping within
				# a lightly padded AABB of the two endpoint positions.
				var pad: Vector3 = Vector3(0.18, 0.18, 0.18)
				var lo: Vector3 = Vector3(minf(pa.x, pb.x), minf(pa.y, pb.y), minf(pa.z, pb.z)) - pad
				var hi: Vector3 = Vector3(maxf(pa.x, pb.x), maxf(pa.y, pb.y), maxf(pa.z, pb.z)) + pad
				interp_pos = interp_pos.clamp(lo, hi)
				interp_vel = va.lerp(vb, frac)
			else:
				interp_pos = pa.lerp(pb, frac)
				interp_vel = (pb - pa) / dt
			return {
				"pos": interp_pos,
				"vel": interp_vel,
				"yaw": lerp_angle(float(a["yaw"]), float(b["yaw"]), frac),
				"pitch": lerpf(float(a["pitch"]), float(b["pitch"]), frac),
				"crouched": bool(b["crouched"]) if frac > 0.5 else bool(a["crouched"]),
				"grounded": bool(b["grounded"]) if frac > 0.5 else bool(a["grounded"]),
			}

	# Slightly past newest sample: bounded, velocity-damped extrapolation so Wi-Fi stalls
	# smoothly decelerate instead of blasting through walls and snapping back.
	var latest: Dictionary = _snapshots.back()
	var prev: Dictionary = _snapshots[_snapshots.size() - 2]
	var dt_l: float = float(latest["t"]) - float(prev["t"])
	var extra: float = clampf(render_t - float(latest["t"]), 0.0, MAX_EXTRAP_SECONDS)
	var extrap_pos: Vector3 = latest["pos"] as Vector3
	var base_vel: Vector3 = Vector3.ZERO
	if bool(latest.get("has_vel", false)):
		base_vel = latest["vel"] as Vector3
	elif dt_l > 0.001 and (latest["pos"] as Vector3).distance_to(prev["pos"] as Vector3) <= TELEPORT_SNAP_DIST:
		base_vel = ((latest["pos"] as Vector3) - (prev["pos"] as Vector3)) / dt_l
	var damped_vel: Vector3 = Vector3.ZERO
	if extra > 0.0 and base_vel.length_squared() > 0.0001:
		# Integral of v * exp(-k*t) dt from 0..extra with k=8.0
		var k: float = 8.0
		var disp_factor: float = (1.0 - exp(-k * extra)) / k
		var disp: Vector3 = base_vel * disp_factor
		if disp.length() > MAX_EXTRAP_DIST:
			disp = disp.normalized() * MAX_EXTRAP_DIST
		extrap_pos += disp
		damped_vel = base_vel * exp(-k * extra)
	return {
		"pos": extrap_pos,
		"vel": damped_vel,
		"yaw": float(latest["yaw"]),
		"pitch": float(latest["pitch"]),
		"crouched": bool(latest["crouched"]),
		"grounded": bool(latest["grounded"]),
	}

static func _hermite_pos(p0: Vector3, v0: Vector3, p1: Vector3, v1: Vector3, dt: float, t: float) -> Vector3:
	var t2: float = t * t
	var t3: float = t2 * t
	var h00: float = 2.0 * t3 - 3.0 * t2 + 1.0
	var h10: float = t3 - 2.0 * t2 + t
	var h01: float = -2.0 * t3 + 3.0 * t2
	var h11: float = t3 - t2
	return p0 * h00 + (v0 * dt) * h10 + p1 * h01 + (v1 * dt) * h11
