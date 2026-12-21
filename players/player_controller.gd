class_name PlayerController
extends CharacterBody3D

signal player_fired(player: PlayerController, weapon: WeaponResource, origin: Vector3, dirs: PackedVector3Array, is_alt: bool)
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
var is_spectated: bool = false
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
var flash_world_pos: Vector3 = Vector3.ZERO
var flash_screen_uv: Vector2 = Vector2(0.5, 0.5)
var flash_hold_timer: float = 0.0
var flash_seed: float = 0.0
var heal_remaining: float = 0.0
var heal_rate: float = 25.0
var heal_glow: float = 0.0
var equipped_ability: int = GameEnums.UtilityType.NONE
var frozen_for_prep: bool = false
var locked_for_objective: bool = false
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
var _land_dip_vel: float = 0.0
var _land_pitch_kick: float = 0.0
var _land_pitch_vel: float = 0.0

# Camera bob / kick / feel springs (visual-only — never mutates authoritative aim_yaw/aim_pitch!)
var _cam_recoil_punch: Vector2 = Vector2.ZERO
var _hit_flinch_offset: Vector3 = Vector3.ZERO # (pitch_deg, yaw_deg, roll_deg)
var _hit_flinch_target: Vector3 = Vector3.ZERO
var _blast_shake_intensity: float = 0.0
var _blast_shake_timer: float = 0.0
var _blast_shake_duration: float = 0.68
var _blast_shake_phase: float = 0.0
var _ads_fov_target: float = SettingsManager.LOCKED_HORIZONTAL_FOV
var _ads_fov_current: float = SettingsManager.LOCKED_HORIZONTAL_FOV
var _ads_fov_rate: float = 20.0
var _speed_fov_offset: float = 0.0
var _queued_buttons: int = 0
var _ignore_mouse_warp_until_msec: int = 0
var _next_weapon_scroll_msec: int = 0
var _weapon_scroll_accum: float = 0.0
var _weapon_scroll_dir: int = 0
const WEAPON_SCROLL_COOLDOWN_MSEC: int = 220
const WEAPON_SCROLL_ACCUM_THRESHOLD: float = 1.0
var _require_fire_release: bool = false
var _require_alt_release: bool = false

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
var _head_shape: SphereShape3D
var _body_shape: BoxShape3D
var _limbs_shape: CylinderShape3D
var _hitbox_crouch_state: int = -1

var health_comp: HealthComponent
var inventory: PlayerInventory
var weapon_ctrl: WeaponController
var prediction: PlayerPrediction
var interpolator: SnapshotInterpolator

var _is_initialized: bool = false
var _last_interp_pos: Vector3 = Vector3.ZERO
var _prev_phys_pos: Vector3 = Vector3.ZERO
var _has_phys_interp: bool = false
var _remote_interp_vel: Vector3 = Vector3.ZERO
var _has_remote_interp_vel: bool = false
var _remote_grounded: bool = true
var _remote_was_grounded: bool = true
var _remote_noise_cd: float = 0.0
var _step_col: KinematicCollision3D = KinematicCollision3D.new()
var _overlap_col: KinematicCollision3D = KinematicCollision3D.new()
var _current_move_speed_mult: float = 1.0
var _visual_eye_y: float = 1.60
var _fov_tween: Tween = null
var is_replaying_prediction: bool = false
var _prediction_visual_offset: Vector3 = Vector3.ZERO
const PREDICTION_SMOOTH_RATE: float = 18.0
const PREDICTION_MAX_VISUAL_OFFSET: float = 1.5

# Death momentum (for directional carry & lying-down kill animation)
var _last_hit_dir: Vector3 = Vector3.ZERO
var _last_hit_impulse: float = 0.0
var _last_hit_zone: int = GameEnums.HitZone.BODY
var _death_anim_triggered: bool = false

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
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = SettingsManager.LOCKED_HORIZONTAL_FOV
	camera.near = 0.05
	camera.far = 250.0
	camera.cull_mask &= ~FirstPersonViewmodel.VIEWMODEL_LAYER_BIT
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
	# Flat-ended body/limbs shapes avoid capsule-cap pinch gaps at shoulders, waist, and boots.
	_head_shape = SphereShape3D.new()
	_body_shape = BoxShape3D.new()
	_limbs_shape = CylinderShape3D.new()
	head_hitbox = _make_hitbox("HeadHitbox", GameEnums.HitZone.HEAD, _head_shape)
	body_hitbox = _make_hitbox("BodyHitbox", GameEnums.HitZone.BODY, _body_shape)
	limbs_hitbox = _make_hitbox("LimbsHitbox", GameEnums.HitZone.LIMBS, _limbs_shape)
	_hitbox_crouch_state = -1
	_update_capsule_and_hitboxes()

	# Components
	health_comp = HealthComponent.new()
	health_comp.name = "HealthComponent"
	add_child(health_comp)
	health_comp.damaged.connect(_on_damaged)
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

func _make_hitbox(node_name: String, zone: int, shape: Shape3D) -> Area3D:
	var area: Area3D = Area3D.new()
	area.name = node_name
	area.collision_layer = GameEnums.LAYER_HITBOX
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("player_id", peer_id)
	area.set_meta("hit_zone", zone)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	area.add_child(cs)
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
	if viewmodel != null:
		viewmodel.set_team_color(GameEnums.team_color(team))
	_apply_local_visibility()

func _is_first_person_view() -> bool:
	return (is_local_player or is_spectated) and not GameState.is_dedicated_server

func set_spectated(active: bool) -> void:
	if active and not health_comp.is_alive:
		return
	if is_spectated == active:
		return
	is_spectated = active
	if not is_spectated and camera != null and not is_local_player:
		camera.current = false
	if is_spectated and camera != null and not GameState.is_dedicated_server:
		_visual_eye_y = crouching_eye_y if is_crouched else standing_eye_y
		_reset_camera_feel_state(true)
		if camera_pivot != null:
			camera_pivot.position = Vector3(0.0, _visual_eye_y, 0.0)
			camera_pivot.rotation = Vector3(aim_pitch, 0.0, 0.0)
		if viewmodel != null:
			viewmodel.set_ability_preview(equipped_ability)
			viewmodel.set_scoped_hidden(weapon_ctrl != null and weapon_ctrl.is_scoped)
		var base_fov: float = SettingsManager.LOCKED_HORIZONTAL_FOV
		if weapon_ctrl != null and weapon_ctrl.is_ads and weapon_ctrl.current_weapon != null:
			var fov_scale: float = SettingsManager.LOCKED_HORIZONTAL_FOV / 90.0
			var zfov: float = weapon_ctrl.current_weapon.ads_fov * fov_scale
			if weapon_ctrl.zoom_level >= 2 and weapon_ctrl.current_weapon.secondary_zoom_fov > 0.0:
				zfov = weapon_ctrl.current_weapon.secondary_zoom_fov * fov_scale
			base_fov = zfov
		_ads_fov_target = base_fov
		_ads_fov_current = base_fov
		camera.fov = base_fov
		_last_interp_pos = global_position
		camera.current = true
	_apply_local_visibility()

func _apply_local_visibility() -> void:
	var fp: bool = _is_first_person_view()
	if camera != null:
		camera.current = fp
	if viewmodel != null:
		var scoped: bool = (weapon_ctrl != null and weapon_ctrl.is_scoped)
		viewmodel.visible = fp and health_comp.is_alive and not scoped
	if visual != null:
		visual.visible = (not fp) or (not health_comp.is_alive)

func set_team(p_team: int) -> void:
	team = p_team
	if visual != null:
		visual.set_team(team)
	if viewmodel != null:
		viewmodel.set_team_color(GameEnums.team_color(team))

func respawn_at(pos: Vector3, yaw: float, keep_armor: bool = false, retain_weapons: bool = false) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	aim_yaw = yaw
	aim_pitch = 0.0
	rotation.y = yaw
	camera_pivot.rotation = Vector3.ZERO
	is_crouched = false
	locked_for_objective = false
	slow_multiplier = 1.0
	slow_timer = 0.0
	flash_amount = 0.0
	flash_screen_uv = Vector2(0.5, 0.5)
	flash_hold_timer = 0.0
	heal_remaining = 0.0
	heal_glow = 0.0
	equipped_ability = GameEnums.UtilityType.NONE
	if viewmodel != null:
		viewmodel.set_ability_preview(GameEnums.UtilityType.NONE)
	_reset_camera_feel_state(true)
	if camera != null:
		camera.fov = SettingsManager.LOCKED_HORIZONTAL_FOV
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_jump_was_down = false
	_land_slow_timer = 0.0
	_visual_eye_y = standing_eye_y
	_prediction_visual_offset = Vector3.ZERO
	is_replaying_prediction = false
	_was_grounded = true
	_prev_vel_y = 0.0
	_update_capsule_and_hitboxes()
	health_comp.reset(keep_armor)
	inventory.refill_for_new_round(retain_weapons)
	_sync_active_weapon_to_ctrl(true)
	_last_hit_dir = Vector3.ZERO
	_last_hit_impulse = 0.0
	_last_hit_zone = GameEnums.HitZone.BODY
	_death_anim_triggered = false
	var fp: bool = _is_first_person_view()
	if visual != null:
		visual.set_dead(false)
		visual.visible = not fp
	if viewmodel != null:
		viewmodel.visible = fp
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
	_prev_phys_pos = pos
	_has_phys_interp = true
	_remote_interp_vel = Vector3.ZERO
	_has_remote_interp_vel = false
	_remote_grounded = true

func record_hit_momentum(dir: Vector3, impulse: float, hit_zone: int) -> void:
	_last_hit_dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO
	_last_hit_impulse = maxf(0.0, impulse)
	_last_hit_zone = hit_zone

func trigger_death_animation(impulse_dir: Vector3, move_vel: Vector3, impulse_strength: float, is_headshot: bool) -> void:
	if visual == null:
		return
	_death_anim_triggered = true
	visual.visible = true
	visual.set_dead(true, impulse_dir, move_vel, impulse_strength, is_headshot)

func _reset_camera_feel_state(reset_fov: bool = false) -> void:
	_land_dip_offset = 0.0
	_land_dip_vel = 0.0
	_land_pitch_kick = 0.0
	_land_pitch_vel = 0.0
	_cam_recoil_punch = Vector2.ZERO
	_hit_flinch_offset = Vector3.ZERO
	_hit_flinch_target = Vector3.ZERO
	_blast_shake_intensity = 0.0
	_blast_shake_timer = 0.0
	_blast_shake_phase = 0.0
	_speed_fov_offset = 0.0
	if _fov_tween != null and _fov_tween.is_valid():
		_fov_tween.kill()
		_fov_tween = null
	if reset_fov:
		_ads_fov_target = SettingsManager.LOCKED_HORIZONTAL_FOV
		_ads_fov_current = SettingsManager.LOCKED_HORIZONTAL_FOV

func trigger_hit_kick(damage_amount: float, hit_zone: int = GameEnums.HitZone.BODY) -> void:
	if not _is_first_person_view() or not health_comp.is_alive:
		return
	var norm_dmg: float = clampf(damage_amount / 45.0, 0.22, 1.0)
	var hs_boost: float = 1.28 if hit_zone == GameEnums.HitZone.HEAD else 1.0
	var mag: float = norm_dmg * hs_boost
	# Restrained tactical flinch: brief directional jolt, never whips aim off-target
	var side_sign: float = -1.0 if randf() < 0.5 else 1.0
	_hit_flinch_target.x = clampf(_hit_flinch_target.x - 0.55 * mag, -1.55, 1.55)
	_hit_flinch_target.y = clampf(_hit_flinch_target.y + side_sign * randf_range(0.22, 0.45) * mag, -0.95, 0.95)
	_hit_flinch_target.z = clampf(_hit_flinch_target.z + side_sign * 0.65 * mag, -1.35, 1.35)

func trigger_blast_shake(intensity: float) -> void:
	if not _is_first_person_view() or not health_comp.is_alive:
		return
	var cl: float = clampf(intensity, 0.12, 1.0)
	if cl >= _blast_shake_intensity * 0.7 or _blast_shake_timer <= 0.0:
		_blast_shake_intensity = maxf(_blast_shake_intensity, cl)
		_blast_shake_duration = 0.68
		_blast_shake_timer = _blast_shake_duration
		_blast_shake_phase = randf() * TAU

func _on_damaged(amount: float, _attacker_id: int, _weapon_id: String, hit_zone: int, fatal: bool) -> void:
	if fatal or amount <= 0.5:
		return
	if _is_first_person_view():
		trigger_hit_kick(amount, hit_zone)

func _on_died(_attacker_id: int, _weapon_id: String, hit_zone: int) -> void:
	is_spectated = false
	heal_remaining = 0.0
	heal_glow = 0.0
	equipped_ability = GameEnums.UtilityType.NONE
	_reset_camera_feel_state(false)
	if viewmodel != null:
		viewmodel.set_ability_preview(GameEnums.UtilityType.NONE)
	if collision_shape != null:
		collision_shape.disabled = true
	for hb: Area3D in [head_hitbox, body_hitbox, limbs_hitbox]:
		if hb != null:
			hb.monitorable = false
	if visual != null:
		visual.visible = true
		if not _death_anim_triggered:
			var is_hs: bool = (hit_zone == GameEnums.HitZone.HEAD) or (_last_hit_zone == GameEnums.HitZone.HEAD)
			trigger_death_animation(_last_hit_dir, velocity, _last_hit_impulse, is_hs)
	if weapon_ctrl != null:
		weapon_ctrl._set_ads(false)
	if viewmodel != null:
		viewmodel.visible = false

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
	if not skip_delay and w != null and AudioManager != null:
		if is_local_player:
			AudioManager.play_2d("switch", -4.0)
		elif not GameState.is_dedicated_server:
			AudioManager.play_3d("switch", global_position, -8.0, randf_range(0.95, 1.05), 11.0)

func _on_ammo_changed(new_mag: int, new_reserve: int, _wid: String) -> void:
	var entry: Dictionary = inventory.get_active_entry()
	if not entry.is_empty():
		entry["mag"] = new_mag
		entry["reserve"] = new_reserve

func _on_weapon_fired(w: WeaponResource, origin: Vector3, dirs: PackedVector3Array, _shot_idx: int, is_alt: bool = false) -> void:
	var is_heavy_melee: bool = is_alt and w.fire_mode == GameEnums.FireMode.MELEE
	if _is_first_person_view():
		if viewmodel != null:
			viewmodel.trigger_fire(w.fire_mode == GameEnums.FireMode.MELEE, is_heavy_melee)
		if AudioManager != null:
			if w.fire_mode == GameEnums.FireMode.MELEE:
				var skey: String = "melee_heavy" if is_heavy_melee else w.sound_key
				AudioManager.play_2d(skey, -2.0, randf_range(0.95, 1.05))
			else:
				AudioManager.play_shot_2d(w.sound_key)
	elif visual != null:
		visual.trigger_fire_anim(is_heavy_melee)
	if AudioManager != null and health_comp.is_alive and w != null:
		var noise_r: float = 10.0 if w.fire_mode == GameEnums.FireMode.MELEE else 62.0
		if w.sound_key == "shot_ghost" or w.sound_key == "shot_spectre" or w.sound_key == "shot_phantom":
			noise_r = 26.0
		elif w.sound_key == "shot_operator" or w.sound_key == "shot_outlaw" or w.sound_key == "shot_marshal":
			noise_r = 82.0
		AudioManager.emit_noise(origin, noise_r, peer_id, team, "shot")
	player_fired.emit(self, w, origin, dirs, is_alt)

func _on_reload_started(_duration: float) -> void:
	if _is_first_person_view():
		if viewmodel != null:
			viewmodel.trigger_reload()
		if AudioManager != null:
			AudioManager.play_2d("reload", -3.0)
	elif not GameState.is_dedicated_server and AudioManager != null:
		AudioManager.play_3d("reload", global_position, -3.5, randf_range(0.96, 1.04), 16.0)
	if AudioManager != null and health_comp.is_alive:
		AudioManager.emit_noise(global_position, 14.0, peer_id, team, "reload")

func _on_ads_changed(ads_active: bool, scoped_active: bool, target_fov: float) -> void:
	if not health_comp.is_alive:
		if viewmodel != null:
			viewmodel.visible = false
		return
	if viewmodel != null and _is_first_person_view():
		viewmodel.set_scoped_hidden(scoped_active)
	if camera != null and _is_first_person_view():
		if _fov_tween != null and _fov_tween.is_valid():
			_fov_tween.kill()
			_fov_tween = null
		_ads_fov_target = target_fov if ads_active else SettingsManager.LOCKED_HORIZONTAL_FOV
		# Crisp fast ease for sniper scopes; silky-snappy curve for rifle/SMG ADS
		_ads_fov_rate = 30.0 if scoped_active else (21.0 if ads_active else 18.0)

func arm_mouse_warp_guard(duration_msec: int = 75) -> void:
	_ignore_mouse_warp_until_msec = Time.get_ticks_msec() + duration_msec

func arm_mouse_button_release_guard() -> void:
	if Input.is_action_pressed("fire"):
		_require_fire_release = true
	if Input.is_action_pressed("alt_fire"):
		_require_alt_release = true

func clear_queued_buttons() -> void:
	_queued_buttons = 0

func _input(event: InputEvent) -> void:
	if not is_local_player or is_bot or not health_comp.is_alive or input_blocked:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if Time.get_ticks_msec() < _ignore_mouse_warp_until_msec:
			return
		var rel: Vector2 = mm.screen_relative
		if not is_finite(rel.x) or not is_finite(rel.y):
			return
		# Guard against unguarded OS cursor-recapture synthetic jumps
		if rel.length() > 2500.0:
			return
		var sens: float = SettingsManager.get_mouse_look_radians_per_count()
		if weapon_ctrl != null and weapon_ctrl.is_ads:
			sens *= SettingsManager.ads_sensitivity_multiplier
		aim_yaw = wrapf(aim_yaw - rel.x * sens, -PI, PI)
		aim_pitch = clampf(aim_pitch - rel.y * sens, deg_to_rad(-89.0), deg_to_rad(89.0))

func _unhandled_input(event: InputEvent) -> void:
	if not is_local_player or is_bot or not health_comp.is_alive or input_blocked:
		return
	var is_press: bool = false
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		is_press = kev.pressed and not kev.echo
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		is_press = mb.pressed
	if not is_press:
		return
	if event.is_action_pressed("slot_primary"):
		_queued_buttons |= PlayerInput.BTN_SLOT_1
	elif event.is_action_pressed("slot_secondary"):
		_queued_buttons |= PlayerInput.BTN_SLOT_2
	elif event.is_action_pressed("slot_melee"):
		_queued_buttons |= PlayerInput.BTN_SLOT_3
	elif event.is_action_pressed("slot_objective"):
		_queued_buttons |= PlayerInput.BTN_SLOT_5
	elif event.is_action_pressed("next_weapon"):
		if _consume_weapon_scroll(event, 1):
			_queued_buttons |= PlayerInput.BTN_NEXT_WEAPON
	elif event.is_action_pressed("prev_weapon"):
		if _consume_weapon_scroll(event, -1):
			_queued_buttons |= PlayerInput.BTN_PREV_WEAPON
	elif event.is_action_pressed("drop_weapon"):
		_queued_buttons |= PlayerInput.BTN_DROP

func _consume_weapon_scroll(event: InputEvent, dir: int) -> bool:
	var now_msec: int = Time.get_ticks_msec()
	if now_msec < _next_weapon_scroll_msec:
		return false
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		var is_wheel: bool = mb.button_index in [
			MOUSE_BUTTON_WHEEL_UP,
			MOUSE_BUTTON_WHEEL_DOWN,
			MOUSE_BUTTON_WHEEL_LEFT,
			MOUSE_BUTTON_WHEEL_RIGHT,
		]
		if is_wheel:
			if dir != _weapon_scroll_dir:
				_weapon_scroll_dir = dir
				_weapon_scroll_accum = 0.0
			var step: float = maxf(0.0, mb.factor) if mb.factor > 0.0 else 1.0
			_weapon_scroll_accum += step
			if _weapon_scroll_accum < WEAPON_SCROLL_ACCUM_THRESHOLD:
				return false
	_weapon_scroll_accum = 0.0
	_weapon_scroll_dir = dir
	_next_weapon_scroll_msec = now_msec + WEAPON_SCROLL_COOLDOWN_MSEC
	return true

func capture_and_clear_local_input(seq: int) -> Dictionary:
	var inp: Dictionary = PlayerInput.capture_local(seq, aim_yaw, aim_pitch, input_blocked, _queued_buttons)
	_queued_buttons = 0
	if _require_fire_release:
		if Input.is_action_pressed("fire"):
			inp["btn"] = int(inp["btn"]) & ~PlayerInput.BTN_FIRE
		else:
			_require_fire_release = false
	if _require_alt_release:
		if Input.is_action_pressed("alt_fire"):
			inp["btn"] = int(inp["btn"]) & ~PlayerInput.BTN_ALT_FIRE
		else:
			_require_alt_release = false
	return inp

func apply_disruption(factor: float, duration: float) -> void:
	slow_multiplier = minf(slow_multiplier, factor)
	slow_timer = maxf(slow_timer, duration)

func apply_flash(intensity: float, world_pos: Vector3 = Vector3.ZERO) -> void:
	var cl: float = clampf(intensity, 0.0, 1.0)
	if cl >= flash_amount * 0.75:
		flash_world_pos = world_pos
		flash_seed = randf() * TAU
		flash_screen_uv = _project_flash_uv(world_pos)
	flash_amount = maxf(flash_amount, cl)
	flash_hold_timer = maxf(flash_hold_timer, 0.25 + cl * 0.35)

func _project_flash_uv(world_pos: Vector3) -> Vector2:
	if camera == null or not is_inside_tree():
		return Vector2(0.5, 0.5)
	var vp: Viewport = get_viewport()
	if vp == null:
		return Vector2(0.5, 0.5)
	var vp_sz: Vector2 = vp.get_visible_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return Vector2(0.5, 0.5)
	var sp: Vector2 = camera.unproject_position(world_pos)
	var uv: Vector2 = sp / vp_sz
	if camera.is_position_behind(world_pos):
		var d_uv: Vector2 = -(uv - Vector2(0.5, 0.5))
		if d_uv.length_squared() < 0.0001:
			d_uv = Vector2(0.0, 1.0)
		uv = Vector2(0.5, 0.5) + d_uv.normalized() * 0.65
	return Vector2(clampf(uv.x, -0.15, 1.15), clampf(uv.y, -0.15, 1.15))

func apply_heal_over_time(total_hp: float = 100.0, duration: float = 4.0) -> void:
	if not health_comp.is_alive:
		return
	heal_remaining = maxf(heal_remaining, total_hp)
	heal_rate = total_hp / maxf(0.25, duration)
	heal_glow = 0.18

func set_equipped_ability(utype: int) -> void:
	equipped_ability = utype
	if viewmodel != null and _is_first_person_view():
		viewmodel.set_ability_preview(utype)
	if weapon_ctrl != null and utype != GameEnums.UtilityType.NONE:
		weapon_ctrl._set_ads(false)

func apply_authoritative_state(pos: Vector3, vel: Vector3, grounded: bool, crouched: bool) -> void:
	global_position = pos
	velocity = vel
	is_crouched = crouched
	_was_grounded = grounded
	_prev_vel_y = vel.y
	_update_capsule_and_hitboxes()

func get_prediction_extra_state() -> Dictionary:
	return {
		"coyote": _coyote_timer,
		"jump_buf": _jump_buffer_timer,
		"jump_down": _jump_was_down,
		"land_slow": _land_slow_timer,
		"was_grounded": _was_grounded,
		"prev_vel_y": _prev_vel_y,
		"slow_mult": slow_multiplier,
		"slow_timer": slow_timer,
		"frozen_prep": frozen_for_prep,
		"locked_obj": locked_for_objective,
	}

func apply_prediction_extra_state(st: Dictionary) -> void:
	_coyote_timer = float(st.get("coyote", _coyote_timer))
	_jump_buffer_timer = float(st.get("jump_buf", _jump_buffer_timer))
	_jump_was_down = bool(st.get("jump_down", _jump_was_down))
	_land_slow_timer = float(st.get("land_slow", _land_slow_timer))
	_was_grounded = bool(st.get("was_grounded", _was_grounded))
	_prev_vel_y = float(st.get("prev_vel_y", _prev_vel_y))
	slow_multiplier = float(st.get("slow_mult", slow_multiplier))
	slow_timer = float(st.get("slow_timer", slow_timer))
	frozen_for_prep = bool(st.get("frozen_prep", frozen_for_prep))
	locked_for_objective = bool(st.get("locked_obj", locked_for_objective))

func shift_phys_interp_prev(world_delta: Vector3) -> void:
	if _has_phys_interp:
		_prev_phys_pos += world_delta

func reset_phys_interp_prev() -> void:
	_prev_phys_pos = global_position
	_has_phys_interp = true

func apply_remote_sample(sample: Dictionary) -> void:
	if sample.is_empty():
		return
	global_position = sample["pos"] as Vector3
	aim_yaw = float(sample["yaw"])
	aim_pitch = float(sample["pitch"])
	rotation.y = aim_yaw
	var crouched: bool = bool(sample["crouched"])
	if is_crouched != crouched:
		is_crouched = crouched
		_update_capsule_and_hitboxes()
	if sample.has("vel"):
		_remote_interp_vel = sample["vel"] as Vector3
		_has_remote_interp_vel = true
		velocity = _remote_interp_vel
	if sample.has("grounded"):
		_remote_grounded = bool(sample["grounded"])

func add_prediction_visual_offset(world_delta: Vector3) -> void:
	_prediction_visual_offset += world_delta
	var len_v: float = _prediction_visual_offset.length()
	if len_v > PREDICTION_MAX_VISUAL_OFFSET:
		_prediction_visual_offset = _prediction_visual_offset * (PREDICTION_MAX_VISUAL_OFFSET / len_v)

func reset_prediction_visual_offset() -> void:
	_prediction_visual_offset = Vector3.ZERO

func _update_capsule_and_hitboxes() -> void:
	var h: float = crouching_height if is_crouched else standing_height
	if capsule_shape != null:
		capsule_shape.height = h
	if collision_shape != null:
		collision_shape.position.y = h * 0.5
	var eye_y: float = crouching_eye_y if is_crouched else standing_eye_y
	if camera_pivot != null and not _is_first_person_view():
		camera_pivot.position.y = eye_y

	var want_state: int = 1 if is_crouched else 0
	if _hitbox_crouch_state == want_state:
		return
	_hitbox_crouch_state = want_state

	if is_crouched:
		# Matched to PlayerVisual crouched pose: head center (~1.25, -0.09),
		# chin (~1.11), helmet top (~1.41), waist (~0.58), knees (~-0.29 forward).
		if _head_shape != null:
			_head_shape.radius = 0.23
		if head_hitbox != null:
			head_hitbox.position = Vector3(0.0, 1.25, -0.09)
		if _body_shape != null:
			_body_shape.size = Vector3(0.70, 0.55, 0.46)
		if body_hitbox != null:
			body_hitbox.position = Vector3(0.0, 0.815, -0.03)
		if _limbs_shape != null:
			_limbs_shape.radius = 0.31
			_limbs_shape.height = 0.54
		if limbs_hitbox != null:
			limbs_hitbox.position = Vector3(0.0, 0.27, -0.08)
	else:
		# Matched to PlayerVisual standing pose with slight generosity:
		# HEAD: y = 1.44..1.83 (bottom shielded below 1.44 by BodyHitbox)
		# BODY: y = 0.84..1.44 (shoulders/arms +/-0.35, front/back +/-0.23)
		# LIMBS: y = 0.00..0.84 (full radius down to boots)
		if _head_shape != null:
			_head_shape.radius = 0.23
		if head_hitbox != null:
			head_hitbox.position = Vector3(0.0, 1.60, 0.0)
		if _body_shape != null:
			_body_shape.size = Vector3(0.70, 0.60, 0.46)
		if body_hitbox != null:
			body_hitbox.position = Vector3(0.0, 1.14, 0.0)
		if _limbs_shape != null:
			_limbs_shape.radius = 0.26
			_limbs_shape.height = 0.84
		if limbs_hitbox != null:
			limbs_hitbox.position = Vector3(0.0, 0.42, 0.0)

func simulate_movement(inp: Dictionary, delta: float, with_audio: bool = true) -> void:
	if not health_comp.is_alive:
		return
	if not is_replaying_prediction:
		_prev_phys_pos = global_position
		_has_phys_interp = true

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
	var will_jump: bool = _jump_buffer_timer > 0.0 and _coyote_timer > 0.0 and not locked_for_objective

	if grounded:
		if locked_for_objective:
			horiz = Vector3.ZERO
		else:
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
		if not is_replaying_prediction:
			var impact_spd: float = absf(_prev_vel_y)
			# Crisp downward velocity impulse into the camera landing spring (capped & proportional)
			_land_dip_vel = maxf(_land_dip_vel, clampf((impact_spd - 1.5) * 0.25, 0.75, 2.75))
			_land_pitch_vel = maxf(_land_pitch_vel, clampf((impact_spd - 1.8) * 2.8, 7.5, 24.0))
			player_landed.emit(self, impact_spd)
			if with_audio and AudioManager != null:
				var land_vol: float = clampf(-11.0 + impact_spd * 0.85, -11.0, -1.5)
				if is_local_player:
					AudioManager.play_2d("land", land_vol)
				elif not GameState.is_dedicated_server:
					AudioManager.play_3d("land", global_position, land_vol + 2.0, randf_range(0.94, 1.06), 24.0)
			if AudioManager != null and impact_spd > 4.2:
				AudioManager.emit_noise(global_position, clampf(10.0 + impact_spd * 1.4, 10.0, 26.0), peer_id, team, "land")
	_was_grounded = now_grounded

	if with_audio and now_grounded:
		var hspd: float = Vector2(velocity.x, velocity.z).length()
		if hspd > 1.2:
			_step_distance += hspd * delta
			var stride: float = 2.05 if not is_crouched else 1.45
			if _step_distance >= stride:
				_step_distance = 0.0
				_footstep_toggle = (_footstep_toggle + 1) % 4
				var key: String = "footstep_%d" % _footstep_toggle
				var quiet: bool = is_walking or is_crouched
				var vol: float = -24.0 if quiet else -10.0
				if is_local_player:
					AudioManager.play_2d(key, vol, randf_range(0.92, 1.08))
				elif not GameState.is_dedicated_server and not quiet:
					AudioManager.play_3d(key, global_position, vol + 3.0, randf_range(0.92, 1.08), 22.0)
				if not quiet and AudioManager != null:
					AudioManager.emit_noise(global_position, 20.0, peer_id, team, "footstep")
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
		set_equipped_ability(GameEnums.UtilityType.NONE)
		inventory.switch_slot(GameEnums.WeaponSlot.PRIMARY)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_2):
		set_equipped_ability(GameEnums.UtilityType.NONE)
		inventory.switch_slot(GameEnums.WeaponSlot.SECONDARY)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_3):
		set_equipped_ability(GameEnums.UtilityType.NONE)
		inventory.switch_slot(GameEnums.WeaponSlot.MELEE)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_SLOT_5):
		set_equipped_ability(GameEnums.UtilityType.NONE)
		inventory.switch_slot(GameEnums.WeaponSlot.OBJECTIVE)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_NEXT_WEAPON):
		set_equipped_ability(GameEnums.UtilityType.NONE)
		inventory.cycle_slot(1)
	elif PlayerInput.has_btn(inp, PlayerInput.BTN_PREV_WEAPON):
		set_equipped_ability(GameEnums.UtilityType.NONE)
		inventory.cycle_slot(-1)

	# Drop weapon (server or offline)
	if is_server_sim and _drop_cooldown <= 0.0 and PlayerInput.has_btn(inp, PlayerInput.BTN_DROP):
		var dropped: Dictionary = inventory.drop_active_weapon()
		if not dropped.is_empty():
			_drop_cooldown = 0.35
			var fwd: Vector3 = -get_aim_basis().z.normalized()
			player_dropped_weapon.emit(self, dropped, get_eye_position() + fwd * 0.65, fwd * 4.5 + Vector3.UP * 1.8)

	# Direct utility activation via PlayerInput flags (bots, tests, or input-stream fallback)
	if is_server_sim and _util_cooldown <= 0.0:
		var fwd_u: Vector3 = -get_aim_basis().z.normalized()
		var origin_u: Vector3 = get_eye_position() + fwd_u * 0.55
		if PlayerInput.has_btn(inp, PlayerInput.BTN_UTIL_SMOKE) and inventory.consume_utility(GameEnums.UtilityType.SMOKE):
			_util_cooldown = 0.45
			player_threw_utility.emit(self, GameEnums.UtilityType.SMOKE, origin_u, fwd_u)
		elif PlayerInput.has_btn(inp, PlayerInput.BTN_UTIL_FLASH) and inventory.consume_utility(GameEnums.UtilityType.FLASH):
			_util_cooldown = 0.45
			player_threw_utility.emit(self, GameEnums.UtilityType.FLASH, origin_u, fwd_u)
		elif PlayerInput.has_btn(inp, PlayerInput.BTN_UTIL_DISRUPT) and inventory.consume_utility(GameEnums.UtilityType.DISRUPT):
			_util_cooldown = 0.45
			player_threw_utility.emit(self, GameEnums.UtilityType.DISRUPT, origin_u, fwd_u)
		elif PlayerInput.has_btn(inp, PlayerInput.BTN_UTIL_MOLLY) and inventory.consume_utility(GameEnums.UtilityType.MOLLY):
			_util_cooldown = 0.45
			player_threw_utility.emit(self, GameEnums.UtilityType.MOLLY, origin_u, fwd_u)
		elif PlayerInput.has_btn(inp, PlayerInput.BTN_UTIL_HEAL) and inventory.consume_utility(GameEnums.UtilityType.HEAL):
			_util_cooldown = 0.45
			apply_heal_over_time(100.0, 4.0)
			player_threw_utility.emit(self, GameEnums.UtilityType.HEAL, global_position, fwd_u)

	# Sage-style Heal-Over-Time tick (server authoritative)
	if is_server_sim and heal_remaining > 0.0:
		if health_comp.health >= health_comp.max_health:
			heal_remaining = 0.0
		else:
			var step_heal: float = minf(heal_remaining, heal_rate * delta)
			var gained: float = health_comp.heal(step_heal)
			heal_remaining = maxf(0.0, heal_remaining - step_heal)
			if gained > 0.001:
				heal_glow = 0.16

	# Interaction signal (objective plant/defuse or pickup; also allow LMB when holding bomb slot)
	var holding_interact: bool = PlayerInput.has_btn(inp, PlayerInput.BTN_INTERACT)
	if not holding_interact and equipped_ability == GameEnums.UtilityType.NONE and inventory != null and inventory.active_slot == GameEnums.WeaponSlot.OBJECTIVE and inventory.has_objective:
		holding_interact = PlayerInput.has_btn(inp, PlayerInput.BTN_FIRE)
	player_interact_pulse.emit(self, holding_interact)

	# Weapon simulation (paused while an ability is equipped so LMB/RMB cast cleanly)
	var hspd: float = Vector2(velocity.x, velocity.z).length()
	var can_use_gun: bool = (equipped_ability == GameEnums.UtilityType.NONE) and not locked_for_objective
	var fire_down: bool = allow_fire and can_use_gun and PlayerInput.has_btn(inp, PlayerInput.BTN_FIRE)
	var alt_down: bool = can_use_gun and PlayerInput.has_btn(inp, PlayerInput.BTN_ALT_FIRE)
	var reload_down: bool = can_use_gun and PlayerInput.has_btn(inp, PlayerInput.BTN_RELOAD)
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
	if not test_move(dest_xform, Vector3(0.0, -max_h - 0.05, 0.0), _step_col):
		return false
	var hit_normal: Vector3 = _step_col.get_normal()
	if hit_normal.y < 0.7:
		return false
	var land_pos: Vector3 = dest_xform.origin + _step_col.get_travel()
	var rise: float = land_pos.y - global_position.y
	if rise <= 0.005 or rise > max_h + 0.01:
		return false
	if is_air_ledge:
		var hit_obj: Object = _step_col.get_collider()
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

	var candidates: Array = parent_node.get_meta("_players_cache") if parent_node.has_meta("_players_cache") else parent_node.get_children()
	for child: Variant in candidates:
		if child == self or not (child is PlayerController):
			continue
		var other: PlayerController = child as PlayerController
		if not is_instance_valid(other) or not other.health_comp.is_alive or other.collision_shape == null or other.collision_shape.disabled:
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
		var hit_wall: bool = test_move(global_transform, n * push, _overlap_col)
		collision_mask = saved_mask
		if hit_wall:
			global_position += _overlap_col.get_travel()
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
	if flash_hold_timer > 0.0:
		flash_hold_timer = maxf(0.0, flash_hold_timer - delta)
	elif flash_amount > 0.0:
		flash_amount = maxf(0.0, flash_amount - delta * 0.62)
	if heal_glow > 0.0:
		heal_glow = maxf(0.0, heal_glow - delta * 0.25)

	# Smooth landing dip spring, visual crouch eye height, recoil/flinch feel & FOV breath
	if _is_first_person_view() and camera_pivot != null:
		var dt_feel: float = clampf(delta, 0.001, 0.033)
		var smooth_pred: float = 1.0 - exp(-PREDICTION_SMOOTH_RATE * delta)
		# Crisp damped spring for weighted landing dip & subtle micro nose-nod
		var dip_acc: float = -195.0 * _land_dip_offset - 25.0 * _land_dip_vel
		_land_dip_vel += dip_acc * dt_feel
		_land_dip_offset = clampf(_land_dip_offset + _land_dip_vel * dt_feel, -0.014, 0.145)
		if absf(_land_dip_offset) < 0.0004 and absf(_land_dip_vel) < 0.005:
			_land_dip_offset = 0.0
			_land_dip_vel = 0.0
		var lpitch_acc: float = -210.0 * _land_pitch_kick - 26.0 * _land_pitch_vel
		_land_pitch_vel += lpitch_acc * dt_feel
		_land_pitch_kick = clampf(_land_pitch_kick + _land_pitch_vel * dt_feel, -0.25, 1.45)
		if absf(_land_pitch_kick) < 0.004 and absf(_land_pitch_vel) < 0.03:
			_land_pitch_kick = 0.0
			_land_pitch_vel = 0.0
		# Asymmetric crouch eye blend (snappy tuck down, composed rise up; sim eye stays exact)
		var target_eye: float = crouching_eye_y if is_crouched else standing_eye_y
		var eye_rate: float = 18.5 if target_eye < _visual_eye_y else 14.0
		_visual_eye_y = lerpf(_visual_eye_y, target_eye, 1.0 - exp(-eye_rate * delta))
		if is_local_player:
			if _prediction_visual_offset.length_squared() > 0.000001:
				_prediction_visual_offset = _prediction_visual_offset.lerp(Vector3.ZERO, smooth_pred)
			else:
				_prediction_visual_offset = Vector3.ZERO
			var sub_tick_off: Vector3 = Vector3.ZERO
			if _has_phys_interp:
				var frac: float = Engine.get_physics_interpolation_fraction()
				var d_phys: Vector3 = global_position - _prev_phys_pos
				# Skip interpolation across teleports/respawns
				if d_phys.length_squared() < 4.0:
					sub_tick_off = _prev_phys_pos.lerp(global_position, frac) - global_position
			var local_pred_off: Vector3 = Basis(Vector3.UP, -rotation.y) * (_prediction_visual_offset + sub_tick_off)
			camera_pivot.position = Vector3(local_pred_off.x, _visual_eye_y - _land_dip_offset + local_pred_off.y, local_pred_off.z)
		else:
			camera_pivot.position = Vector3(0.0, _visual_eye_y - _land_dip_offset, 0.0)
		# Track actual bullet recoil_offset 1:1 so screen and barrel point where shots fire,
		# climbing during sprays and drifting back down smoothly once firing stops.
		var target_recoil: Vector2 = weapon_ctrl.recoil_offset if weapon_ctrl != null else Vector2.ZERO
		var rec_track: float = 1.0 - exp(-36.0 * delta)
		_cam_recoil_punch = _cam_recoil_punch.lerp(target_recoil, rec_track)
		if target_recoil == Vector2.ZERO and _cam_recoil_punch.length_squared() < 0.0001:
			_cam_recoil_punch = Vector2.ZERO
		# Restrained hit-damage micro flinch
		var flinch_decay: float = 1.0 - exp(-13.5 * delta)
		var flinch_track: float = 1.0 - exp(-26.0 * delta)
		_hit_flinch_target = _hit_flinch_target.lerp(Vector3.ZERO, flinch_decay)
		_hit_flinch_offset = _hit_flinch_offset.lerp(_hit_flinch_target, flinch_track)
		if _hit_flinch_target.length_squared() < 0.0001 and _hit_flinch_offset.length_squared() < 0.0001:
			_hit_flinch_target = Vector3.ZERO
			_hit_flinch_offset = Vector3.ZERO
		# Decaying bomb-detonation tremor (tame, crisp rumble)
		var blast_p: float = 0.0
		var blast_y: float = 0.0
		var blast_r: float = 0.0
		if _blast_shake_timer > 0.0:
			_blast_shake_timer = maxf(0.0, _blast_shake_timer - delta)
			_blast_shake_phase += delta * 46.0
			var env: float = pow(_blast_shake_timer / maxf(0.05, _blast_shake_duration), 1.85) * _blast_shake_intensity
			blast_p = sin(_blast_shake_phase * 1.07) * 1.55 * env
			blast_y = cos(_blast_shake_phase * 0.89 + 1.1) * 1.15 * env
			blast_r = sin(_blast_shake_phase * 0.73 + 2.3) * 0.95 * env
			if _blast_shake_timer <= 0.0:
				_blast_shake_intensity = 0.0
		var pitch_extra: float = _cam_recoil_punch.x - _land_pitch_kick + _hit_flinch_offset.x + blast_p
		var yaw_extra: float = _cam_recoil_punch.y + _hit_flinch_offset.y + blast_y
		var roll_extra: float = clampf(_cam_recoil_punch.y * 0.14 + _hit_flinch_offset.z + blast_r, -2.2, 2.2)
		camera_pivot.rotation.x = clampf(aim_pitch + deg_to_rad(pitch_extra), deg_to_rad(-89.0), deg_to_rad(89.0))
		camera_pivot.rotation.y = deg_to_rad(yaw_extra)
		camera_pivot.rotation.z = deg_to_rad(roll_extra)
		# Crisp ADS FOV curve + very tame run speed breath (~1.25° max above locked 103° base!)
		if camera != null:
			var is_ads_now: bool = (weapon_ctrl != null and weapon_ctrl.is_ads)
			var hspd_fov: float = Vector2(velocity.x, velocity.z).length()
			var target_breath: float = 0.0
			if not is_ads_now and health_comp.is_alive and hspd_fov > 3.1:
				var run_frac: float = clampf((hspd_fov - 3.1) / maxf(0.5, max_run_speed - 3.1), 0.0, 1.0)
				target_breath = run_frac * 1.25
			_speed_fov_offset = lerpf(_speed_fov_offset, target_breath, 1.0 - exp(-6.5 * delta))
			if absf(_speed_fov_offset) < 0.004 and target_breath == 0.0:
				_speed_fov_offset = 0.0
			_ads_fov_current = lerpf(_ads_fov_current, _ads_fov_target, 1.0 - exp(-_ads_fov_rate * delta))
			if absf(_ads_fov_current - _ads_fov_target) < 0.02:
				_ads_fov_current = _ads_fov_target
			camera.fov = _ads_fov_current + _speed_fov_offset
		if viewmodel != null:
			var vel_for_vm: Vector3 = velocity
			if not is_local_player and not is_server_sim:
				var dt_safe: float = maxf(delta, 0.001)
				vel_for_vm = (global_position - _last_interp_pos) / dt_safe
				_last_interp_pos = global_position
			var local_v: Vector3 = Basis(Vector3.UP, -aim_yaw) * Vector3(vel_for_vm.x, 0.0, vel_for_vm.z)
			var hspd_vm: float = Vector2(vel_for_vm.x, vel_for_vm.z).length()
			var strafe_ratio: float = clampf(local_v.x / maxf(1.0, max_run_speed), -1.0, 1.0)
			viewmodel.update_viewmodel(
				delta,
				hspd_vm,
				is_on_floor(),
				weapon_ctrl != null and weapon_ctrl.is_ads,
				weapon_ctrl != null and weapon_ctrl.reload_timer > 0.0,
				weapon_ctrl != null and weapon_ctrl.equip_timer > 0.0,
				aim_yaw,
				aim_pitch,
				strafe_ratio,
				vel_for_vm.y
			)
	elif not is_local_player and visual != null:
		var spd: float
		var grounded_anim: bool = is_on_floor()
		if _has_remote_interp_vel:
			spd = Vector2(_remote_interp_vel.x, _remote_interp_vel.z).length()
			grounded_anim = _remote_grounded
		else:
			spd = global_position.distance_to(_last_interp_pos) / maxf(delta, 0.001)
		_last_interp_pos = global_position
		visual.update_anim(delta, spd, grounded_anim, is_crouched, aim_pitch)
		# Drive proximity 3D footsteps and landings for remote players & bots (skip quiet walk/crouch)
		if health_comp.is_alive and not GameState.is_dedicated_server and AudioManager != null:
			if not _remote_was_grounded and grounded_anim:
				var fall_spd: float = absf(_remote_interp_vel.y) if _has_remote_interp_vel else 5.0
				if fall_spd > 3.5:
					AudioManager.play_3d("land", global_position, clampf(-10.0 + fall_spd * 0.85, -10.0, 0.0), randf_range(0.94, 1.06), 24.0)
			_remote_was_grounded = grounded_anim
			var is_running_loud: bool = grounded_anim and not is_crouched and spd > 3.6
			if is_running_loud:
				_step_distance += spd * delta
				if _step_distance >= 2.05:
					_step_distance = 0.0
					_footstep_toggle = (_footstep_toggle + 1) % 4
					AudioManager.play_3d("footstep_%d" % _footstep_toggle, global_position, -7.0, randf_range(0.92, 1.08), 22.0)
			elif not grounded_anim or spd <= 1.2:
				_step_distance = 0.0
			# Emit tactical noise on server/offline for bots moving loudly
			if is_running_loud and NetworkManager.is_server():
				_remote_noise_cd -= delta
				if _remote_noise_cd <= 0.0:
					_remote_noise_cd = 0.38
					AudioManager.emit_noise(global_position, 20.0, peer_id, team, "footstep")
			else:
				_remote_noise_cd = 0.0
