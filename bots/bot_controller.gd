class_name BotController
extends RefCounted

var player: PlayerController
var difficulty: int = GameEnums.BotDifficulty.MEDIUM
var _decision_timer: float = 0.0
var _reaction_timer: float = 0.0
var _strafe_dir: float = 1.0
var _strafe_timer: float = 1.0
var _target_waypoint: Vector3 = Vector3.ZERO
var _has_waypoint: bool = false
var _spotted_enemy_id: int = -1
var _seq: int = 1
var _desired_yaw: float = 0.0
var _desired_pitch: float = 0.0
var _params: Dictionary = {}
var _cached_diff: int = -1
var _cached_enemy: PlayerController = null
var _los_query: PhysicsRayQueryParameters3D = null
var _heard_noise_pos: Vector3 = Vector3.ZERO
var _heard_noise_timer: float = 0.0
var _heard_noise_priority: float = 0.0

func on_noise_heard(source_pos: Vector3, radius: float, source_peer_id: int, source_team: int, kind: String) -> void:
	if player == null or not is_instance_valid(player) or not player.health_comp.is_alive:
		return
	if source_peer_id == player.peer_id:
		return
	if not GameEnums.can_damage(player.team, source_team, player.peer_id, source_peer_id):
		return
	var dist: float = player.global_position.distance_to(source_pos)
	if dist > radius:
		return
	# Higher priority for closer sounds and gunshots over footsteps
	var kind_w: float = 1.6 if kind == "shot" else (1.2 if kind == "reload" or kind == "land" else 1.0)
	var prio: float = kind_w * (1.0 - dist / maxf(1.0, radius))
	if prio >= _heard_noise_priority or _heard_noise_timer <= 0.0:
		_heard_noise_pos = source_pos
		_heard_noise_priority = prio
		_heard_noise_timer = 4.5 if kind == "shot" else 2.8
		# Immediately bias look direction toward the sound if no enemy is currently spotted
		if _spotted_enemy_id < 0:
			var to_n: Vector3 = source_pos - player.global_position
			to_n.y = 0.0
			if to_n.length_squared() > 0.25:
				var d: Vector3 = to_n.normalized()
				_desired_yaw = atan2(-d.x, -d.z)
				_target_waypoint = source_pos
				_has_waypoint = true

func _init(p: PlayerController, diff: int = GameEnums.BotDifficulty.MEDIUM) -> void:
	player = p
	difficulty = diff
	_refresh_params()

func _refresh_params() -> void:
	_cached_diff = difficulty
	match difficulty:
		GameEnums.BotDifficulty.EASY:
			_params = {"reaction": 0.55, "aim_err": 0.11, "turn_spd": 4.2, "fire_range": 28.0, "decision_hz": 0.65}
		GameEnums.BotDifficulty.HARD:
			_params = {"reaction": 0.16, "aim_err": 0.024, "turn_spd": 10.5, "fire_range": 48.0, "decision_hz": 0.25}
		_:
			_params = {"reaction": 0.32, "aim_err": 0.055, "turn_spd": 6.8, "fire_range": 38.0, "decision_hz": 0.42}

func _get_params() -> Dictionary:
	if _cached_diff != difficulty or _params.is_empty():
		_refresh_params()
	return _params

func generate_input(
	delta: float,
	map: MapBase,
	all_players: Dictionary,
	obj_mgr: ObjectiveManager,
	round_phase: int,
	space_state: PhysicsDirectSpaceState3D
) -> Dictionary:
	_seq += 1
	var inp: Dictionary = PlayerInput.make_empty(_seq)
	if player == null or not is_instance_valid(player) or not player.health_comp.is_alive:
		return inp
	if round_phase == GameEnums.RoundPhase.PREPARATION:
		return inp

	var params: Dictionary = _get_params()
	_decision_timer -= delta
	if _heard_noise_timer > 0.0:
		_heard_noise_timer = maxf(0.0, _heard_noise_timer - delta)
		if _heard_noise_timer <= 0.0:
			_heard_noise_priority = 0.0
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(0.7, 1.9)
		_strafe_dir = -_strafe_dir if randf() < 0.65 else 0.0

	# Reload if magazine is empty
	var w: WeaponResource = player.weapon_ctrl.current_weapon
	if w != null and w.fire_mode != GameEnums.FireMode.MELEE and player.weapon_ctrl.mag <= 0:
		inp["btn"] = int(inp["btn"]) | PlayerInput.BTN_RELOAD

	# Switch off melee if holding a primary/secondary
	if w != null and w.fire_mode == GameEnums.FireMode.MELEE:
		if not player.inventory.primary.is_empty():
			inp["btn"] = int(inp["btn"]) | PlayerInput.BTN_SLOT_1
		elif not player.inventory.secondary.is_empty():
			inp["btn"] = int(inp["btn"]) | PlayerInput.BTN_SLOT_2

	# Find closest visible enemy (strict LOS check — no wallhacks!).
	# Stagger raycast sweeps (15 Hz searching, 30 Hz tracking) to cut bot physics load ~70%.
	var max_fire_range: float = float(params["fire_range"])
	var los_stride: int = 2 if _spotted_enemy_id >= 0 else 4
	var enemy: PlayerController = null
	if ((_seq + player.peer_id) % los_stride) == 0:
		enemy = _find_visible_enemy(all_players, space_state, max_fire_range)
		_cached_enemy = enemy
	elif _cached_enemy != null and is_instance_valid(_cached_enemy) and _cached_enemy.health_comp.is_alive:
		if player.get_eye_position().distance_squared_to(_cached_enemy.get_eye_position()) < max_fire_range * max_fire_range:
			enemy = _cached_enemy
		else:
			_cached_enemy = null
	else:
		_cached_enemy = null
	var mx: float = 0.0
	var my: float = 0.0
	var btn: int = int(inp["btn"])

	if enemy != null:
		if _spotted_enemy_id != enemy.peer_id:
			_spotted_enemy_id = enemy.peer_id
			_reaction_timer = float(params["reaction"])
		_reaction_timer -= delta

		var aim_target: Vector3 = enemy.get_eye_position() - Vector3(0.0, 0.18 if difficulty != GameEnums.BotDifficulty.HARD else 0.02, 0.0)
		var to_enemy: Vector3 = aim_target - player.get_eye_position()
		var dist: float = to_enemy.length()
		var dir: Vector3 = to_enemy.normalized()
		_desired_yaw = atan2(-dir.x, -dir.z)
		_desired_pitch = clampf(asin(clampf(dir.y, -1.0, 1.0)), deg_to_rad(-80.0), deg_to_rad(80.0))

		# Slight aim error scaled by difficulty
		var err: float = float(params["aim_err"])
		_desired_yaw += sin(float(_seq) * 0.17) * err
		_desired_pitch += cos(float(_seq) * 0.13) * err * 0.65

		# Stop to shoot for medium/hard bots; mild strafe for easy
		if _reaction_timer <= 0.0:
			var angle_diff: float = absf(angle_difference(player.aim_yaw, _desired_yaw))
			if angle_diff < 0.22:
				btn |= PlayerInput.BTN_FIRE
				if dist < 14.0 and difficulty != GameEnums.BotDifficulty.EASY:
					btn |= PlayerInput.BTN_CROUCH
			if difficulty == GameEnums.BotDifficulty.HARD and dist > 10.0:
				mx = 0.0
				my = 0.0
			else:
				mx = _strafe_dir * 0.65
				my = -0.35 if dist > 18.0 else 0.0
	else:
		_spotted_enemy_id = -1
		if _decision_timer <= 0.0 or not _has_waypoint or player.global_position.distance_to(_target_waypoint) < 2.2:
			_decision_timer = float(params["decision_hz"]) * 2.4
			_choose_waypoint(map, obj_mgr, round_phase)

		# Objective interactions when near site/device
		if obj_mgr != null and map != null:
			if player.team == GameEnums.Team.ATTACKERS and obj_mgr.carrier_id == player.peer_id:
				if not map.is_in_site(player.global_position).is_empty():
					btn |= PlayerInput.BTN_INTERACT
					mx = 0.0
					my = 0.0
					inp["mx"] = mx
					inp["my"] = my
					inp["yaw"] = player.aim_yaw
					inp["pitch"] = player.aim_pitch
					inp["btn"] = btn
					return inp
			elif player.team == GameEnums.Team.DEFENDERS and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING):
				if player.global_position.distance_to(obj_mgr.deployed_pos) <= 2.4:
					btn |= PlayerInput.BTN_INTERACT
					inp["mx"] = 0.0
					inp["my"] = 0.0
					inp["yaw"] = player.aim_yaw
					inp["pitch"] = deg_to_rad(-25.0)
					inp["btn"] = btn
					return inp

		var to_wp: Vector3 = _target_waypoint - player.global_position
		to_wp.y = 0.0
		if to_wp.length() > 0.6:
			var wdir: Vector3 = to_wp.normalized()
			_desired_yaw = atan2(-wdir.x, -wdir.z)
			_desired_pitch = 0.0
			my = -1.0 # Move forward in local space toward waypoint

	# Smooth turning
	var turn: float = clampf(delta * float(params["turn_spd"]), 0.0, 1.0)
	player.aim_yaw = lerp_angle(player.aim_yaw, _desired_yaw, turn)
	player.aim_pitch = lerpf(player.aim_pitch, _desired_pitch, turn)

	inp["mx"] = mx
	inp["my"] = my
	inp["yaw"] = player.aim_yaw
	inp["pitch"] = player.aim_pitch
	inp["btn"] = btn
	return inp

func _choose_waypoint(map: MapBase, obj_mgr: ObjectiveManager, _round_phase: int) -> void:
	if map == null:
		return
	# Priority objective goals
	if obj_mgr != null and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING):
		if player.team == GameEnums.Team.DEFENDERS or player.team == GameEnums.Team.ATTACKERS:
			_target_waypoint = obj_mgr.deployed_pos
			_has_waypoint = true
			return
	if obj_mgr != null and player.team == GameEnums.Team.ATTACKERS and obj_mgr.carrier_id == player.peer_id and not map.site_zones.is_empty():
		var site: Dictionary = map.site_zones[randi() % map.site_zones.size()]
		_target_waypoint = site["pos"] as Vector3
		_has_waypoint = true
		return
	if _heard_noise_timer > 0.0:
		_target_waypoint = _heard_noise_pos
		_has_waypoint = true
		return
	if not map.nav_waypoints.is_empty():
		_target_waypoint = map.nav_waypoints[randi() % map.nav_waypoints.size()]
		_has_waypoint = true

func _find_visible_enemy(all_players: Dictionary, space_state: PhysicsDirectSpaceState3D, max_dist: float) -> PlayerController:
	var best: PlayerController = null
	var best_d_sq: float = max_dist * max_dist
	var eye: Vector3 = player.get_eye_position()
	if space_state != null and _los_query == null:
		_los_query = PhysicsRayQueryParameters3D.new()
		_los_query.collision_mask = GameEnums.LAYER_WORLD | GameEnums.LAYER_SMOKE
		_los_query.collide_with_areas = true
		_los_query.collide_with_bodies = true
	for pid_var: Variant in all_players.keys():
		var other_v: Variant = all_players[pid_var]
		if not is_instance_valid(other_v):
			continue
		var other: PlayerController = other_v as PlayerController
		if other == null or other == player or other.health_comp == null or not other.health_comp.is_alive:
			continue
		if not GameEnums.can_damage(player.team, other.team, player.peer_id, other.peer_id):
			continue
		var target_pos: Vector3 = other.get_eye_position()
		var d_sq: float = eye.distance_squared_to(target_pos)
		if d_sq >= best_d_sq:
			continue
		if space_state != null:
			_los_query.from = eye
			_los_query.to = target_pos
			var hit: Dictionary = space_state.intersect_ray(_los_query)
			if not hit.is_empty():
				continue # Blocked by wall or smoke — no wallhacks!
		best_d_sq = d_sq
		best = other
	return best
