class_name ObjectiveManager
extends Node

signal state_changed(state: int, carrier_id: int, site: String, pos: Vector3, countdown: float)
signal interaction_progress_changed(actor_id: int, kind: String, progress: float)
signal objective_deploy_started(actor_id: int, pos: Vector3)
signal objective_deployed(deployer_id: int, site: String, pos: Vector3)
signal objective_disable_started(actor_id: int, pos: Vector3, from_half: bool)
signal objective_half_disabled(actor_id: int, pos: Vector3)
signal objective_disabled(disabler_id: int)
signal objective_detonated
signal objective_beep(pos: Vector3, urgency: float)

var state: int = GameEnums.ObjectiveState.UNASSIGNED
var carrier_id: int = -1
var dropped_pos: Vector3 = Vector3.ZERO
var deploy_active_pos: Vector3 = Vector3.ZERO
var deployed_pos: Vector3 = Vector3.ZERO
var deployed_site: String = ""

var deploy_duration: float = 4.0
var countdown_duration: float = 45.0
var disable_duration: float = 7.0

var countdown_remaining: float = 0.0
var interact_actor_id: int = -1
var interact_progress: float = 0.0 # 0..1
var disable_halfway_reached: bool = false # Halfway checkpoint!
var _beep_accum: float = 0.0
var _device_node: ObjectiveDevice = null

func attach_device_node(node: ObjectiveDevice) -> void:
	_device_node = node
	_update_visual()

func reset_for_round(spawn_pos: Vector3, initial_carrier_id: int) -> void:
	deploy_duration = GameState.deploy_time
	countdown_duration = GameState.objective_countdown
	disable_duration = GameState.disable_time
	countdown_remaining = countdown_duration
	interact_actor_id = -1
	interact_progress = 0.0
	disable_halfway_reached = false
	deployed_site = ""
	dropped_pos = spawn_pos
	deploy_active_pos = spawn_pos
	deployed_pos = spawn_pos
	_beep_accum = 0.0
	if initial_carrier_id >= 0:
		state = GameEnums.ObjectiveState.CARRIED
		carrier_id = initial_carrier_id
	else:
		state = GameEnums.ObjectiveState.DROPPED
		carrier_id = -1
	_update_visual()
	_emit_state()

func get_known_position() -> Vector3:
	match state:
		GameEnums.ObjectiveState.DEPLOYED, GameEnums.ObjectiveState.DISABLING, GameEnums.ObjectiveState.DETONATED, GameEnums.ObjectiveState.DISABLED:
			return deployed_pos
		GameEnums.ObjectiveState.DEPLOYING:
			return deploy_active_pos
		GameEnums.ObjectiveState.DROPPED:
			return dropped_pos
		_:
			return dropped_pos

func get_remaining_interaction_time() -> float:
	if state == GameEnums.ObjectiveState.DEPLOYING:
		return maxf(0.0, (1.0 - interact_progress) * deploy_duration)
	if state == GameEnums.ObjectiveState.DISABLING:
		return maxf(0.0, (1.0 - interact_progress) * disable_duration)
	return -1.0

func cancel_interaction_for_actor(actor_id: int) -> bool:
	if interact_actor_id != actor_id:
		return false
	if state == GameEnums.ObjectiveState.DEPLOYING:
		state = GameEnums.ObjectiveState.CARRIED
		interact_actor_id = -1
		interact_progress = 0.0
		interaction_progress_changed.emit(actor_id, "", 0.0)
		_update_visual()
		_emit_state()
		return true
	if state == GameEnums.ObjectiveState.DISABLING:
		state = GameEnums.ObjectiveState.DEPLOYED
		interact_actor_id = -1
		interact_progress = 0.5 if disable_halfway_reached else 0.0
		interaction_progress_changed.emit(actor_id, "", 0.0)
		_update_visual()
		_emit_state()
		return true
	return false

func cancel_any_interaction() -> void:
	if interact_actor_id >= 0:
		cancel_interaction_for_actor(interact_actor_id)

func drop_from_player(player_id: int, pos: Vector3) -> bool:
	if state != GameEnums.ObjectiveState.CARRIED and state != GameEnums.ObjectiveState.DEPLOYING:
		return false
	if carrier_id != player_id:
		return false
	state = GameEnums.ObjectiveState.DROPPED
	carrier_id = -1
	dropped_pos = Vector3(pos.x, maxf(0.05, pos.y), pos.z)
	interact_actor_id = -1
	interact_progress = 0.0
	interaction_progress_changed.emit(player_id, "", 0.0)
	_update_visual()
	_emit_state()
	return true

func try_pickup(player_id: int, player_team: int, player_pos: Vector3) -> bool:
	if state != GameEnums.ObjectiveState.DROPPED:
		return false
	if player_team != GameEnums.Team.ATTACKERS:
		return false
	if player_pos.distance_to(dropped_pos) > 2.2:
		return false
	state = GameEnums.ObjectiveState.CARRIED
	carrier_id = player_id
	_update_visual()
	_emit_state()
	return true

func update_interaction(actor_id: int, actor_team: int, actor_pos: Vector3, holding: bool, alive: bool, site_name: String, delta: float) -> void:
	# Attacker deploying inside site
	if actor_team == GameEnums.Team.ATTACKERS and (state == GameEnums.ObjectiveState.CARRIED or state == GameEnums.ObjectiveState.DEPLOYING):
		if carrier_id != actor_id:
			return
		var can_deploy: bool = holding and alive and not site_name.is_empty()
		if can_deploy:
			if state != GameEnums.ObjectiveState.DEPLOYING:
				state = GameEnums.ObjectiveState.DEPLOYING
				interact_actor_id = actor_id
				interact_progress = 0.0
				deploy_active_pos = Vector3(actor_pos.x, maxf(0.05, actor_pos.y), actor_pos.z)
				objective_deploy_started.emit(actor_id, deploy_active_pos)
			elif interact_actor_id != actor_id:
				return
			interact_progress += delta / maxf(0.2, deploy_duration)
			interaction_progress_changed.emit(actor_id, "DEPLOYING", clampf(interact_progress, 0.0, 1.0))
			if interact_progress >= 1.0:
				state = GameEnums.ObjectiveState.DEPLOYED
				carrier_id = -1
				deployed_pos = deploy_active_pos
				deployed_site = site_name
				countdown_remaining = countdown_duration
				interact_actor_id = -1
				interact_progress = 0.0
				disable_halfway_reached = false
				_beep_accum = 0.0
				interaction_progress_changed.emit(actor_id, "", 0.0)
				_update_visual()
				if _device_node != null:
					_device_node.trigger_plant_complete_burst()
				_emit_state()
				objective_deployed.emit(actor_id, site_name, deployed_pos)
			else:
				_update_visual()
		elif state == GameEnums.ObjectiveState.DEPLOYING and interact_actor_id == actor_id:
			state = GameEnums.ObjectiveState.CARRIED
			interact_actor_id = -1
			interact_progress = 0.0
			interaction_progress_changed.emit(actor_id, "", 0.0)
			_update_visual()
			_emit_state()

	# Defender disabling deployed device (with halfway checkpoint!)
	elif actor_team == GameEnums.Team.DEFENDERS and (state == GameEnums.ObjectiveState.DEPLOYED or state == GameEnums.ObjectiveState.DISABLING):
		var in_range: bool = actor_pos.distance_to(deployed_pos) <= 2.8
		var can_disable: bool = holding and alive and in_range
		if can_disable:
			if state != GameEnums.ObjectiveState.DISABLING:
				state = GameEnums.ObjectiveState.DISABLING
				interact_actor_id = actor_id
				interact_progress = 0.5 if disable_halfway_reached else 0.0
				objective_disable_started.emit(actor_id, deployed_pos, disable_halfway_reached)
			elif interact_actor_id != actor_id:
				return
			interact_progress += delta / maxf(0.2, disable_duration)
			if interact_progress >= 0.5 and not disable_halfway_reached:
				disable_halfway_reached = true
				if _device_node != null:
					_device_node.trigger_half_defuse_burst()
				objective_half_disabled.emit(actor_id, deployed_pos)
			interaction_progress_changed.emit(actor_id, "DISABLING", clampf(interact_progress, 0.0, 1.0))
			if interact_progress >= 1.0:
				state = GameEnums.ObjectiveState.DISABLED
				interact_actor_id = -1
				interact_progress = 1.0
				interaction_progress_changed.emit(actor_id, "", 0.0)
				_update_visual()
				if _device_node != null:
					_device_node.trigger_defused_burst()
				_emit_state()
				objective_disabled.emit(actor_id)
			else:
				_update_visual()
		elif state == GameEnums.ObjectiveState.DISABLING and interact_actor_id == actor_id:
			state = GameEnums.ObjectiveState.DEPLOYED
			interact_actor_id = -1
			interact_progress = 0.5 if disable_halfway_reached else 0.0
			interaction_progress_changed.emit(actor_id, "", 0.0)
			_update_visual()
			_emit_state()

func step_countdown(delta: float) -> void:
	if state != GameEnums.ObjectiveState.DEPLOYED and state != GameEnums.ObjectiveState.DISABLING:
		return
	countdown_remaining = maxf(0.0, countdown_remaining - delta)
	var urgency: float = clampf(1.0 - (countdown_remaining / maxf(1.0, countdown_duration)), 0.0, 1.0)
	var beep_interval: float = lerpf(1.0, 0.14, urgency * urgency)
	_beep_accum += delta
	if _beep_accum >= beep_interval:
		_beep_accum = 0.0
		if _device_node != null:
			_device_node.trigger_beep_flash(urgency)
		objective_beep.emit(deployed_pos, urgency)
	if countdown_remaining <= 0.0:
		state = GameEnums.ObjectiveState.DETONATED
		interact_actor_id = -1
		interact_progress = 0.0
		_update_visual()
		_emit_state()
		objective_detonated.emit()

func apply_remote_state(new_state: int, new_carrier: int, site: String, pos: Vector3, countdown: float, half: bool = false, iprog: float = 0.0, iactor: int = -1) -> void:
	state = new_state
	carrier_id = new_carrier
	deployed_site = site
	disable_halfway_reached = half
	interact_progress = clampf(iprog, 0.0, 1.0)
	interact_actor_id = iactor
	if state == GameEnums.ObjectiveState.DEPLOYED or state == GameEnums.ObjectiveState.DISABLING or state == GameEnums.ObjectiveState.DETONATED or state == GameEnums.ObjectiveState.DISABLED:
		deployed_pos = pos
	elif state == GameEnums.ObjectiveState.DEPLOYING:
		deploy_active_pos = pos
	else:
		dropped_pos = pos
	countdown_remaining = countdown
	_update_visual()
	_emit_state()

func _update_visual() -> void:
	if _device_node == null:
		return
	match state:
		GameEnums.ObjectiveState.DROPPED:
			_device_node.visible = true
			_device_node.global_position = dropped_pos
			_device_node.set_visual_state(state, 0.0, false)
		GameEnums.ObjectiveState.DEPLOYING:
			_device_node.visible = true
			_device_node.global_position = deploy_active_pos
			_device_node.set_visual_state(state, interact_progress, false)
		GameEnums.ObjectiveState.DEPLOYED:
			_device_node.visible = true
			_device_node.global_position = deployed_pos
			_device_node.set_visual_state(state, 0.0, disable_halfway_reached)
		GameEnums.ObjectiveState.DISABLING:
			_device_node.visible = true
			_device_node.global_position = deployed_pos
			_device_node.set_visual_state(state, interact_progress, disable_halfway_reached)
		GameEnums.ObjectiveState.DISABLED:
			_device_node.visible = true
			_device_node.global_position = deployed_pos
			_device_node.set_visual_state(state, 1.0, true)
		_:
			_device_node.visible = false

func _emit_state() -> void:
	state_changed.emit(state, carrier_id, deployed_site, get_known_position(), countdown_remaining)
