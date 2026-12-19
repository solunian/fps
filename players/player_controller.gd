class_name PlayerController
extends CharacterBody3D

signal player_fired(player: PlayerController, weapon: WeaponResource, origin: Vector3, dirs: PackedVector3Array)
signal player_dropped_weapon(player: PlayerController, entry: Dictionary, pos: Vector3, impulse: Vector3)
signal player_threw_utility(player: PlayerController, kind: int, origin: Vector3, dir: Vector3)
signal player_interact_pulse(player: PlayerController, holding: bool)
signal player_landed(player: PlayerController, impact_speed: float)

# Movement tuning (authentic Valorant tactical FPS feel)
@export var max_run_speed: float = 5.73
@export var walk_speed_ratio: float = 0.52
@export var crouch_speed_ratio: float = 0.45
@export var ground_accel: float = 62.0
@export var counter_strafe_accel: float = 104.0
@export var ground_friction: float = 11.2
@export var air_accel: float = 6.0 # Multiplier on max_spd * delta (Source-style curved air-strafing)
@export var max_air_speed: float = 3.8
@export var max_air_speed_boost: float = 1.12
@export var jump_velocity: float = 6.65
@export var gravity: float = 15.8
@export var fall_gravity: float = 21.5 # Snappier descent, zero floatiness
@export var coyote_time_max: float = 0.085
@export var jump_buffer_max: float = 0.10
@export var max_step_height: float = 0.36
@export var air_ledge_snap_height: float = 0.14
@export var player_radius: float = 0.40
@export var standing_height: float = 1.80
@export var crouching_height: float = 1.24
@export var standing_eye_y: float = 1.60
@export var crouching_eye_y: float = 1.06

# Identity & state
var peer_id: int = 1
var player_name: String = "Player"
var team: int = GameEnums.Team.ATTACKERS
var is_bot: bool = false
var is_local_player: bool = false
var is_server_sim: bool = true

# Runtime state
var aim_yaw: float = 0.0
var aim_pitch: float = 0.0
var is_crouched: bool = false
var is_walking: bool = false
var input_blocked: bool = false
var slow_multiplier: float = 1.0
var slow_timer: float = 0.0
var flash_amount: float = 0.0
var frozen_for_prep: bool = false
var last_processed_seq: int = 0
var _step_distance: float = 0.0
var _footstep_toggle: int = 0
var _was_grounded: bool = true
var _prev_vel_y: float = 0.0
var _drop_cooldown: float = 0.0
var _util_cooldown: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _jump_was_down: bool = false
var _land_slow_timer: float = 0.0
var _land_dip_offset: float = 0.0

# Camera bob / kick
var _cam_recoil_punch: Vector2 = Vector2.ZERO
var _queued_buttons: int = 0

# Nodes
var camera_pivot: Node3D
var camera: Camera3D
var viewmodel: FirstPersonViewmodel
var visual: PlayerVisual
var collision_shape: CollisionShape3D
var capsule_shape: CapsuleShape3D
var head_hitbox: Area3D
var body_hitbox: Area3D
var limbs_hitbox: Area3D

var health_comp: HealthComponent
var inventory: PlayerInventory
var weapon_ctrl: WeaponController
var prediction: PlayerPrediction
var interpolator: SnapshotInterpolator

var _is_initialized: bool = false
var _last_interp_pos: Vector3 = Vector3.ZERO
var _current_move_speed_mult: float = 1.0

func _ready() -> void:
	collision_layer = GameEnums.LAYER_PLAYER
	collision_mask = GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER | GameEnums.LAYER_PLAYER
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.28
	safe_margin = 0.004
	_build_hierarchy()
	_is_initialized = true

func _build_hierarchy() -> void:
	# Capsule collision
	collision_shape = CollisionShape3D.new()
	capsule_shape = CapsuleShape3D.new()
	capsule_shape.radius = player_radius
	capsule_shape.height = standing_height
	collision_shape.shape = capsule_shape
	collision_shape.position = Vector3(0.0, standing_height * 0.5, 0.0)
	add_child(collision_shape)

	# Camera pivot (eye level)
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0.0, standing_eye_y, 0.0)
	add_child(camera_pivot)

	camera = Camera3D.new()
	camera.fov = SettingsManager.fov
	camera.near = 0.05
	camera.far = 250.0
	camera.current = false
	camera_pivot.add_child(camera)

	viewmodel = FirstPersonViewmodel.new()
	viewmodel.visible = false
	camera.add_child(viewmodel)

	# 3rd-person visual model
	visual = PlayerVisual.new()
	visual.set_team(team)
	add_child(visual)

	# Hitboxes (Layer 3 — server-authoritative hitscan & lag compensation)
	head_hitbox = _make_hitbox("HeadHitbox", GameEnums.HitZone.HEAD, 0.22, 0.30, Vector3(0.0, 1.60, 0.0))
	body_hitbox = _make_hitbox("BodyHitbox", GameEnums.HitZone.BODY, 0.28, 0.66, Vector3(0.0, 1.12, 0.0))
	limbs_hitbox = _make_hitbox("LimbsHitbox", GameEnums.HitZone.LIMBS, 0.29, 0.80, Vector3(0.0, 0.42, 0.0))

	# Components
	health_comp = HealthComponent.new()
	health_comp.name = "HealthComponent"
	add_child(health_comp)
	health_comp.died.connect(_on_died)

	inventory = PlayerInventory.new()
	inventory.name = "PlayerInventory"
	add_child(inventory)
	inventory.inventory_changed.connect(_on_inventory_changed)

	weapon_ctrl = WeaponController.new()
	weapon_ctrl.name = "WeaponController"
	add_child(weapon_ctrl)
	weapon_ctrl.fired.connect(_on_weapon_fired)
	weapon_ctrl.reload_started.connect(_on_reload_started)
	weapon_ctrl.ads_changed.connect(_on_ads_changed)
	weapon_ctrl.ammo_changed.connect(_on_ammo_changed)

	prediction = PlayerPrediction.new()
	interpolator = SnapshotInterpolator.new()

	inventory.reset_default()
	_sync_active_weapon_to_ctrl(true)

func _make_hitbox(node_name: String, zone: int, radius: float, height: float, pos: Vector3) -> Area3D:
	var area: Area3D = Area3D.new()
	area.name = node_name
	area.collision_layer = GameEnums.LAYER_HITBOX
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("player_id", peer_id)
	area.set_meta("hit_zone", zone)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = radius
	cap.height = height
	cs.shape = cap
	area.add_child(cs)
	area.position = pos
	add_child(area)
	return area

func configure(id: int, p_name: String, p_team: int, local: bool, server_sim: bool, bot: bool = false) -> void:
	peer_id = id
	player_name = p_name
	team = p_team
	is_local_player = local
	is_server_sim = server_sim
	is_bot = bot
	name = "Player_%d" % id

	for hb: Area3D in [head_hitbox, body_hitbox, limbs_hitbox]:
		if hb != null:
			hb.set_meta("player_id", peer_id)
	if visual != null:
		visual.set_team(team)
	_apply_local_visibility()

func _apply_local_visibility() -> void:
	if camera != null:
		camera.current = is_local_player and not GameState.is_dedicated_server
	if viewmodel != null:
		viewmodel.visible = is_local_player and health_comp.is_alive and not GameState.is_dedicated_server
	if visual != null:
		visual.visible = not is_local_player

func set_team(p_team: int) -> void:
	team = p_team
	if visual != null:
		visual.set_team(team)

func respawn_at(pos: Vector3, yaw: float, keep_armor: bool = false, retain_weapons: bool = false) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	aim_yaw = yaw
	aim_pitch = 0.0
	rotation.y = yaw
	camera_pivot.rotation.x = 0.0
	is_crouched = false
	slow_multiplier = 1.0
	slow_timer = 0.0
	flash_amount = 0.0
	_cam_recoil_punch = Vector2.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_was_down = false
	_land_slow_timer = 0.0
	_land_dip_offset = 0.0
	_was_grounded = true
	_prev_vel_y = 0.0
	_update_capsule_and_hitboxes()
	health_comp.reset(keep_armor)
	inventory.refill_for_new_round(retain_weapons)
	_sync_active_weapon_to_ctrl(true)
	if visual != null:
		visual.set_dead(false)
		visual.visible = not is_local_player
	if viewmodel != null:
		viewmodel.visible = is_local_player and not GameState.is_dedicated_server
	if collision_shape != null:
		collision_shape.disabled = false
	for hb: Area3D in [head_hitbox, body_hitbox, limbs_hitbox]:
		if hb != null:
			hb.monitorable = true
	if prediction != null:
		prediction.clear()
	if interpolator != null:
		interpolator.clear()
	_last_interp_pos = pos

func _on_died(_attacker_id: int, _weapon_id: String, _hit_zone: int) -> void:
	if collision_shape != null:
		collision_shape.disabled = true
	for hb: Area3D in [head_hitbox, body_hitbox, limbs_hitbox]:
		if hb != null:
			hb.monitorable = false
	if visual != null:
		visual.visible = true if not is_local_player else false
		visual.set_dead(true)
	if viewmodel != null:
		viewmodel.visible = false
	if weapon_ctrl != null:
		weapon_ctrl._set_ads(false)

func _on_inventory_changed() -> void:
	_sync_active_weapon_to_ctrl(false)

func _sync_active_weapon_to_ctrl(skip_delay: bool) -> void:
	if weapon_ctrl == null or inventory == null:
		return
	var entry: Dictionary = inventory.get_active_entry()
	var w: WeaponResource = inventory.get_active_weapon()
	var wid: String = w.id if w != null else ""
	if weapon_ctrl.current_weapon != null and weapon_ctrl.current_weapon.id == wid and not skip_delay:
		# Keep live ammo synced
		weapon_ctrl.mag = int(entry.get("mag", weapon_ctrl.mag))
		weapon_ctrl.reserve = int(entry.get("reserve", weapon_ctrl.reserve))
		return
	weapon_ctrl.equip(w, int(entry.get("mag", 0)), int(entry.get("reserve", 0)), skip_delay)
	_current_move_speed_mult = w.move_speed_multiplier if w != null else 1.0
	if viewmodel != null:
		viewmodel.set_weapon(w)
	if visual != null:
		visual.set_weapon(wid)
	if not skip_delay and is_local_player and w != null:
		AudioManager.play_2d("switch", -4.0)

func _on_ammo_changed(new_mag: int, new_reserve: int, _wid: String) -> void:
	var entry: Dictionary = inventory.get_active_entry()
	if not entry.is_empty():
		entry["mag"] = new_mag
		entry["reserve"] = new_reserve

func _on_weapon_fired(w: WeaponResource, origin: Vector3, dirs: PackedVector3Array, _shot_idx: int) -> void:
	if is_local_player:
		if viewmodel != null:
			viewmodel.trigger_fire(w.fire_mode == GameEnums.FireMode.MELEE)
		if AudioManager != null:
			AudioManager.play_2d(w.sound_key, -2.0, randf_range(0.96, 1.04))
		# Camera recoil kick
		var kick: Vector2 = w.get_recoil_kick(maxi(0, weapon_ctrl.shot_index - 1)) * w.recoil_camera_ratio
		_cam_recoil_punch += kick
	elif visual != null:
		visual.trigger_fire_anim()
	player_fired.emit(self, w, origin, dirs)

func _on_reload_started(_duration: float) -> void:
	if is_local_player:
		if viewmodel != null:
			viewmodel.trigger_reload()
		if AudioManager != null:
			AudioManager.play_2d("reload", -3.0)

func _on_ads_changed(ads_active: bool, scoped_active: bool, target_fov: float) -> void:
	if viewmodel != null and is_local_player:
		viewmodel.set_scoped_hidden(scoped_active)
	if camera != null and is_local_player:
		var tw: Tween = create_tween()
		tw.tween_property(camera, "fov", target_fov if ads_active else SettingsManager.fov, 0.11)

func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player or is_bot or not health_comp.is_alive or input_blocked:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var sens: float = SettingsManager.mouse_sensitivity
		if weapon_ctrl != null and weapon_ctrl.is_ads:
			sens *= SettingsManager.ads_sensitivity_multiplier
		aim_yaw = wrapf(aim_yaw - mm.relative.x * sens, -PI, PI)
		aim_pitch = clampf(aim_pitch - mm.relative.y * sens, deg_to_rad(-89.0), deg_to_rad(89.0))
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if event.is_action_pressed("slot_primary"):
				_queued_buttons |= PlayerInput.BTN_SLOT_1
			elif event.is_action_pressed("slot_secondary"):
				_queued_buttons |= PlayerInput.BTN_SLOT_2
			elif event.is_action_pressed("slot_melee"):
				_queued_buttons |= PlayerInput.BTN_SLOT_3
			elif event.is_action_pressed("slot_objective"):
				_queued_buttons |= PlayerInput.BTN_SLOT_5
			elif event.is_action_pressed("drop_weapon"):
				_queued_buttons |= PlayerInput.BTN_DROP

func capture_and_clear_local_input(seq: int) -> Dictionary:
	var inp: Dictionary = PlayerInput.capture_local(seq, aim_yaw, aim_pitch, input_blocked, _queued_buttons)
	_queued_buttons = 0
	return inp

func apply_disruption(factor: float, duration: float) -> void:
	slow_multiplier = minf(slow_multiplier, factor)
	slow_timer = maxf(slow_timer, duration)

func apply_flash(intensity: float) -> void:
	flash_amount = maxf(flash_amount, clampf(intensity, 0.0, 1.0))

func apply_authoritative_state(pos: Vector3, vel: Vector3, _grounded: bool, crouched: bool) -> void:
	global_position = pos
	velocity = vel
	is_crouched = crouched
	_update_capsule_and_hitboxes()

func _update_capsule_and_hitboxes() -> void:
	var h: float = crouching_height if is_crouched else standing_height
	if capsule_shape != null:
		capsule_shape.height = h
	if collision_shape != null:
		collision_shape.position.y = h * 0.5
	var eye_y: float = crouching_eye_y if is_crouched else standing_eye_y
	if camera_pivot != null:
		camera_pivot.position.y = eye_y
	if head_hitbox != null:
		head_hitbox.position.y = eye_y
	if body_hitbox != null:
		body_hitbox.position.y = 0.78 if is_crouched else 1.12
	if limbs_hitbox != null:
		limbs_hitbox.position.y = 0.30 if is_crouched else 0.42

func simulate_movement(inp: Dictionary, delta: float, with_audio: bool = true) -> void:
	if not health_comp.is_alive:
		return

	if slow_timer > 0.0:
		slow_timer -= delta
		if slow_timer <= 0.0:
			slow_multiplier = 1.0

	var mx: float = float(inp.get("mx", 0.0))
	var my: float = float(inp.get("my", 0.0))
	var want_jump: bool = PlayerInput.has_btn(inp, PlayerInput.BTN_JUMP)
	var want_crouch: bool = PlayerInput.has_btn(inp, PlayerInput.BTN_CROUCH)
	var want_walk: bool = PlayerInput.has_btn(inp, PlayerInput.BTN_WALK)

	aim_yaw = float(inp.get("yaw", aim_yaw))
	aim_pitch = clampf(float(inp.get("pitch", aim_pitch)), deg_to_rad(-89.0), deg_to_rad(89.0))
	rotation.y = aim_yaw

	if is_crouched != want_crouch:
		if want_crouch or _can_stand_up():
			is_crouched = want_crouch
			_update_capsule_and_hitboxes()
	is_walking = want_walk and not is_crouched

	var basis_yaw: Basis = Basis(Vector3.UP, aim_yaw)
	var wish_dir: Vector3 = (basis_yaw * Vector3(mx, 0.0, my))
	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()

	if _land_slow_timer > 0.0:
		_land_slow_timer = maxf(0.0, _land_slow_timer - delta)
	var land_mult: float = 0.72 if _land_slow_timer > 0.0 else 1.0

	var weapon_mult: float = _current_move_speed_mult
	if weapon_ctrl != null and weapon_ctrl.is_ads:
		weapon_mult *= 0.76
	var max_spd: float = max_run_speed * weapon_mult * slow_multiplier * land_mult
	if is_crouched:
		max_spd *= crouch_speed_ratio
	elif is_walking:
		max_spd *= walk_speed_ratio

	var grounded: bool = is_on_floor()
	if grounded:
		_coyote_timer = coyote_time_max
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	var jump_pressed: bool = want_jump and not _jump_was_down
	_jump_was_down = want_jump
	if jump_pressed:
		_jump_buffer_timer = jump_buffer_max
	elif _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	var horiz: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	var will_jump: bool = _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not frozen_for_prep

	if grounded:
		# Friction first (crisp stopping for Valorant stop-and-shoot!)
		# Skip friction on takeoff tick so jumping preserves full launch momentum.
		if not will_jump:
			var speed: float = horiz.length()
			if speed > 0.01:
				var control: float = maxf(speed, 1.9)
				var drop: float = control * ground_friction * delta
				var new_spd: float = maxf(0.0, speed - drop)
				horiz *= (new_spd / speed)

		if wish_dir.length_squared() > 0.001:
			# Counter-strafing boost when reversing direction against current velocity
			var reversing: bool = horiz.length() > 0.6 and wish_dir.dot(horiz.normalized()) < -0.25
			var accel: float = counter_strafe_accel if reversing else ground_accel
			var cur_spd: float = horiz.dot(wish_dir)
			var add_spd: float = max_spd - cur_spd
			if add_spd > 0.0:
				var accel_spd: float = minf(add_spd, accel * delta)
				horiz += wish_dir * accel_spd
		elif horiz.length() < 0.16 and not will_jump:
			horiz = Vector3.ZERO
	else:
		# Responsive Source/tactical-style air strafing: curves velocity cleanly
		# around corners and onto boxes while capping runaway bhop speed.
		if wish_dir.length_squared() > 0.001:
			var pre_air_spd: float = horiz.length()
			var wish_spd: float = minf(max_air_speed, max_spd)
			var cur_air_spd: float = horiz.dot(wish_dir)
			var add_air: float = wish_spd - cur_air_spd
			if add_air > 0.0:
				var accel_spd: float = minf(add_air, air_accel * max_spd * delta)
				horiz += wish_dir * accel_spd
				if pre_air_spd > wish_spd:
					var air_spd_cap: float = minf(maxf(pre_air_spd * 1.008, max_spd), max_spd * max_air_speed_boost)
					var new_len: float = horiz.length()
					if new_len > air_spd_cap:
						horiz = horiz * (air_spd_cap / new_len)
		var g: float = fall_gravity if velocity.y < 0.0 else gravity
		velocity.y -= g * delta

	# Execute buffered / coyote jump cleanly
	if will_jump:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		grounded = false

	velocity.x = horiz.x
	velocity.z = horiz.z

	if grounded and velocity.y <= 0.0:
		velocity.y = -0.1

	_prev_vel_y = velocity.y
	var pre_pos: Vector3 = global_position
	# Separate any pre-existing overlap deterministically before move_and_slide
	# so physics recovery never flings stacked/spawned players.
	resolve_player_overlap()
	move_and_slide()

	# Prevent player-into-player clipping (handles head-on jitter, exact overlap,
	# and remote interpolation proximity without pushing through walls).
	resolve_player_overlap()

	# Step-up / ledge-clearance helpers (LAYER_WORLD static geometry only)
	var world_wall_normal: Vector3 = _get_world_wall_normal()
	if world_wall_normal != Vector3.ZERO and wish_dir.length_squared() > 0.01:
		var flat_moved: float = Vector2(global_position.x - pre_pos.x, global_position.z - pre_pos.z).length()
		if _was_grounded and flat_moved < maxf(0.03, max_spd * delta * 0.45):
			_try_step_up(wish_dir, max_step_height, false)
		elif not _was_grounded and velocity.y > -2.5:
			_try_step_up(wish_dir, air_ledge_snap_height, true)

	var now_grounded: bool = is_on_floor()
	if not _was_grounded and now_grounded and _prev_vel_y < -3.2:
		_land_slow_timer = 0.19
		_land_dip_offset = clampf(absf(_prev_vel_y) * 0.015, 0.04, 0.14)
		player_landed.emit(self, absf(_prev_vel_y))
		if with_audio and is_local_player:
			AudioManager.play_2d("land", clampf(-12.0 + absf(_prev_vel_y) * 0.8, -12.0, -2.0))
	_was_grounded = now_grounded

	if with_audio and now_grounded:
		var hspd: float = Vector2(velocity.x, velocity.z).length()
		if hspd > 1.2:
			_step_distance += hspd * delta
			var stride: float = 2.05 if not is_crouched else 1.45
			if _step_distance >= stride:
				_step_distance = 0.0
				_footstep_toggle = (_footstep_toggle + 1) % 2
				var key: String = "footstep_%d" % _footstep_toggle
				var vol: float = -24.0 if (is_walking or is_crouched) else -10.5
				if is_local_player:
					AudioManager.play_2d(key, vol, randf_range(0.92, 1.08))
				elif not GameState.is_dedicated_server:
					AudioManager.play_3d(key, global_position, vol + 2.0, randf_range(0.92, 1.08), 26.0)
		else:
			_step_distance = 0.0

func process_actions_and_weapon(inp: Dictionary, delta: float, allow_fire: bool = true) -> void:
	if not health_comp.is_alive:
		return
	if _drop_cooldown > 0.0:
		_drop_cooldown = maxf(0.0, _drop_cooldown - delta)
	if _util_cooldown > 0.0:
		_util_cooldown = maxf(0.0, _util_cooldown - delta)

	# Slot switching
	if PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_1):
		inventory.switch_slot(GameEnums.WeaponSlot.PRIMARY)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_2):
		inventory.switch_slot(GameEnums.WeaponSlot.SECONDARY)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_3):
		inventory.switch_slot(GameEnums.WeaponSlot.MELEE)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_5):
		inventory.switch_slot(GameEnums.WeaponSlot.OBJECTIVE)

	# Drop weapon (server or offline)
	if is_server_sim and _drop_cooldown <= 0.0 and PlayerInput.has_btn(inp, PlayerInput.BTN_DROP):
		var dropped: Dictionary = inventory.drop_active_weapon()
		if not dropped.is_empty():
			_drop_cooldown = 0.35
			var fwd: Vector3 = -get_aim_basis().z.normalized()
			player_dropped_weapon.emit(self, dropped, get_eye_position() + fwd * 0.65, fwd * 4.5 + Vector3.UP * 1.8)

	# Abilities/utility disabled for now

	# Interaction signal (objective plant/defuse or pickup)
	player_interact_pulse.emit(self, PlayerInput.has_btn(inp, PlayerInput.BTN_INTERACT))

	# Weapon simulation
	var hspd: float = Vector2(velocity.x, velocity.z).length()
	var fire_down: bool = allow_fire and PlayerInput.has_btn(inp, PlayerInput.BTN_FIRE)
	var alt_down: bool = PlayerInput.has_btn(inp, PlayerInput.BTN_ALT_FIRE)
	var reload_down: bool = PlayerInput.has_btn(inp, PlayerInput.BTN_RELOAD)
	var seq: int = int(inp.get("seq", 0))
	weapon_ctrl.step(
		delta,
		fire_down,
		alt_down,
		reload_down,
		hspd,
		is_on_floor(),
		is_crouched,
		get_eye_position(),
		get_aim_basis(),
		seq * 7919 + peer_id * 101
	)

func _can_stand_up() -> bool:
	var extra_h: float = standing_height - crouching_height
	if extra_h <= 0.001:
		return true
	return not test_move(global_transform, Vector3(0.0, extra_h, 0.0))

func _get_world_wall_normal() -> Vector3:
	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		if col == null:
			continue
		var collider: Object = col.get_collider()
		if collider is CollisionObject3D:
			var cobj: CollisionObject3D = collider as CollisionObject3D
			if (cobj.collision_layer & GameEnums.LAYER_WORLD) == 0:
				continue
			var n: Vector3 = col.get_normal()
			if absf(n.y) < 0.4:
				return n
	return Vector3.ZERO

func _try_step_up(wish_dir: Vector3, max_h: float, is_air_ledge: bool) -> bool:
	var up_motion: Vector3 = Vector3(0.0, max_h, 0.0)
	if test_move(global_transform, up_motion):
		return false
	var raised_xform: Transform3D = global_transform
	raised_xform.origin += up_motion
	var step_fwd: Vector3 = wish_dir * (0.22 if is_air_ledge else 0.24)
	if test_move(raised_xform, step_fwd):
		return false
	var dest_xform: Transform3D = raised_xform
	dest_xform.origin += step_fwd
	var down_col: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(dest_xform, Vector3(0.0, -max_h - 0.05, 0.0), down_col):
		return false
	var hit_normal: Vector3 = down_col.get_normal()
	if hit_normal.y < 0.7:
		return false
	var land_pos: Vector3 = dest_xform.origin + down_col.get_travel()
	var rise: float = land_pos.y - global_position.y
	if rise <= 0.005 or rise > max_h + 0.01:
		return false
	if is_air_ledge:
		var hit_obj: Object = down_col.get_collider()
		if hit_obj is CollisionObject3D:
			if ((hit_obj as CollisionObject3D).collision_layer & GameEnums.LAYER_WORLD) == 0:
				return false
	global_position = land_pos + Vector3(0.0, 0.002, 0.0)
	if is_air_ledge and velocity.y < 0.0:
		velocity.y = 0.0
	return true

func resolve_player_overlap() -> void:
	if not health_comp.is_alive or collision_shape == null or collision_shape.disabled:
		return
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var self_bot: float = global_position.y
	var self_h: float = crouching_height if is_crouched else standing_height
	var self_top: float = self_bot + self_h
	var saved_mask: int = collision_mask
	var world_mask: int = GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER

	for child: Node in parent_node.get_children():
		if child == self or not (child is PlayerController):
			continue
		var other: PlayerController = child as PlayerController
		if not other.health_comp.is_alive or other.collision_shape == null or other.collision_shape.disabled:
			continue
		var other_bot: float = other.global_position.y
		var other_h: float = other.crouching_height if other.is_crouched else other.standing_height
		var other_top: float = other_bot + other_h
		# Allow clean head-stacking / boosting when vertically separated
		if self_top <= other_bot + 0.05 or self_bot >= other_top - 0.05:
			continue
		var dx: float = global_position.x - other.global_position.x
		var dz: float = global_position.z - other.global_position.z
		var min_dist: float = player_radius + other.player_radius + 0.004
		var dist_sq: float = dx * dx + dz * dz
		if dist_sq >= min_dist * min_dist:
			continue
		var n: Vector3
		var dist: float
		if dist_sq > 0.00001:
			dist = sqrt(dist_sq)
			n = Vector3(dx / dist, 0.0, dz / dist)
		else:
			dist = 0.0
			var angle: float = deg_to_rad(float(((peer_id * 137) + (other.peer_id * 31)) % 360))
			n = Vector3(cos(angle), 0.0, sin(angle))
			if peer_id < other.peer_id:
				n = -n
		var push: float = min_dist - dist
		# Test only against world/barriers so separation never pushes a player through a wall
		collision_mask = world_mask
		var col: KinematicCollision3D = KinematicCollision3D.new()
		var hit_wall: bool = test_move(global_transform, n * push, col)
		collision_mask = saved_mask
		if hit_wall:
			global_position += col.get_travel()
		else:
			global_position += n * push
		var vn: float = velocity.x * n.x + velocity.z * n.z
		if vn < 0.0:
			velocity.x -= n.x * vn
			velocity.z -= n.z * vn

func get_aim_basis() -> Basis:
	var b: Basis = Basis(Vector3.UP, aim_yaw)
	b = b * Basis(Vector3.RIGHT, aim_pitch)
	return b

func get_eye_position() -> Vector3:
	return global_position + Vector3(0.0, crouching_eye_y if is_crouched else standing_eye_y, 0.0)

func get_horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func _process(delta: float) -> void:
	if flash_amount > 0.0:
		flash_amount = maxf(0.0, flash_amount - delta * 0.45)

	# Smooth landing camera dip recovery
	if is_local_player and camera_pivot != null:
		_land_dip_offset = lerpf(_land_dip_offset, 0.0, clampf(delta * 11.0, 0.0, 1.0))
		var base_eye: float = crouching_eye_y if is_crouched else standing_eye_y
		camera_pivot.position.y = base_eye - _land_dip_offset
		# Smooth subtle camera recoil punch display
		_cam_recoil_punch = _cam_recoil_punch.lerp(Vector2.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		camera_pivot.rotation.x = clampf(aim_pitch + deg_to_rad(_cam_recoil_punch.x * 0.45), deg_to_rad(-89.0), deg_to_rad(89.0))
		camera_pivot.rotation.y = deg_to_rad(_cam_recoil_punch.y * 0.35)
		if viewmodel != null:
			viewmodel.update_viewmodel(
				delta,
				get_horizontal_speed(),
				is_on_floor(),
				weapon_ctrl.is_ads,
				weapon_ctrl.reload_timer > 0.0,
				weapon_ctrl.equip_timer > 0.0
			)
	elif not is_local_player and visual != null:
		var spd: float = global_position.distance_to(_last_interp_pos) / maxf(delta, 0.001)
		_last_interp_pos = global_position
		visual.update_anim(delta, spd, is_on_floor(), is_crouched, aim_pitch)
