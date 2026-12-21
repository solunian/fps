class_name WeaponController
extends Node

signal fired(weapon: WeaponResource, shot_origin: Vector3, shot_dirs: PackedVector3Array, shot_index: int, is_alt: bool)
signal reload_started(duration: float)
signal reload_finished
signal ammo_changed(mag: int, reserve: int, weapon_id: String)
signal ads_changed(is_ads: bool, is_scoped: bool, target_fov: float)
signal spread_updated(spread_deg: float)
signal spread_details_updated(move_err_deg: float, fire_err_deg: float, total_spread_deg: float, is_scoped: bool, zoom_level: int)

var current_weapon: WeaponResource = null
var mag: int = 0
var reserve: int = 0
var infinite_ammo: bool = false

# Timing state
var fire_cooldown: float = 0.0
var reload_timer: float = 0.0
var equip_timer: float = 0.0
var burst_remaining: int = 0
var burst_timer: float = 0.0
var time_since_shot: float = 10.0

# Input edge tracking
var _fire_was_down: bool = false
var _alt_was_down: bool = false

# Recoil & spread (STRICTLY SEPARATED — matching Valorant)
var recoil_offset: Vector2 = Vector2.ZERO # (pitch_deg, yaw_deg)
var fire_spread: float = 0.0 # Firing error (degrees)
var movement_spread_deg: float = 0.0 # Movement error (degrees)
var shot_index: int = 0
var current_spread_deg: float = 0.2

# ADS / Dual-zoom Scope
var is_ads: bool = false
var is_scoped: bool = false
var zoom_level: int = 0 # 0=hip, 1=primary zoom, 2=secondary zoom (Operator 5x)
var _last_emit_move: float = -1.0
var _last_emit_fire: float = -1.0
var _last_emit_spread: float = -1.0
var _last_emit_scoped: bool = false
var _last_emit_zoom: int = -1

func equip(w: WeaponResource, new_mag: int, new_reserve: int, skip_delay: bool = false) -> void:
	current_weapon = w
	reload_timer = 0.0
	burst_remaining = 0
	burst_timer = 0.0
	fire_cooldown = 0.0
	shot_index = 0
	fire_spread = 0.0
	movement_spread_deg = 0.0
	recoil_offset = Vector2.ZERO
	_set_zoom(0)
	if w == null:
		mag = 0
		reserve = 0
		ammo_changed.emit(0, 0, "")
		return
	mag = new_mag
	reserve = new_reserve
	equip_timer = 0.0 if skip_delay else w.equip_time
	ammo_changed.emit(mag, reserve, w.id)

func _set_ads(want_ads: bool) -> void:
	_set_zoom(1 if want_ads else 0)

func _set_zoom(level: int) -> void:
	var valid_level: int = 0
	if current_weapon != null and current_weapon.can_ads and reload_timer <= 0.0 and equip_timer <= 0.0:
		if level == 2 and current_weapon.secondary_zoom_fov > 0.0:
			valid_level = 2
		elif level >= 1:
			valid_level = 1
	var new_ads: bool = valid_level > 0
	var new_scoped: bool = new_ads and current_weapon != null and current_weapon.has_scope
	if valid_level != zoom_level or new_ads != is_ads or new_scoped != is_scoped:
		var scope_ui_changed: bool = (new_scoped != is_scoped) or (valid_level != zoom_level)
		zoom_level = valid_level
		is_ads = new_ads
		is_scoped = new_scoped
		var fov_target: float = SettingsManager.LOCKED_HORIZONTAL_FOV
		# Weapon ads_fov values are authored relative to a 90° base FOV; scale to locked 103° H-FOV.
		var fov_scale: float = SettingsManager.LOCKED_HORIZONTAL_FOV / 90.0
		if valid_level == 1 and current_weapon != null:
			fov_target = current_weapon.ads_fov * fov_scale
		elif valid_level == 2 and current_weapon != null:
			fov_target = current_weapon.secondary_zoom_fov * fov_scale
		ads_changed.emit(is_ads, is_scoped, fov_target)
		if scope_ui_changed:
			_last_emit_scoped = is_scoped
			_last_emit_zoom = zoom_level
			spread_details_updated.emit(movement_spread_deg, fire_spread, current_spread_deg, is_scoped, zoom_level)

func _cycle_zoom() -> void:
	if current_weapon == null or not current_weapon.can_ads or reload_timer > 0.0 or equip_timer > 0.0:
		return
	if zoom_level == 0:
		_set_zoom(1)
	elif zoom_level == 1 and current_weapon.secondary_zoom_fov > 0.0:
		_set_zoom(2)
	else:
		_set_zoom(0)

func compute_movement_error_deg(horiz_speed: float, grounded: bool, crouched: bool) -> float:
	if current_weapon == null or current_weapon.fire_mode == GameEnums.FireMode.MELEE:
		return 0.0
	var err: float = 0.0
	if not grounded:
		err = current_weapon.air_spread
	elif horiz_speed > 0.30:
		# Crisp Valorant stop-and-shoot deadzone around 0.30 m/s
		var run_ref: float = 5.4 * maxf(0.7, current_weapon.move_speed_multiplier)
		var walk_ref: float = run_ref * 0.52
		if horiz_speed <= walk_ref:
			var t: float = clampf((horiz_speed - 0.30) / maxf(0.1, walk_ref - 0.30), 0.0, 1.0)
			err = current_weapon.walk_spread * t
		else:
			var t2: float = clampf((horiz_speed - walk_ref) / maxf(0.1, run_ref - walk_ref), 0.0, 1.0)
			err = lerpf(current_weapon.walk_spread, current_weapon.run_spread, t2)
	if crouched and grounded:
		err *= current_weapon.crouch_spread_multiplier
	return err

func compute_spread_deg(horiz_speed: float, grounded: bool, crouched: bool) -> float:
	if current_weapon == null or current_weapon.fire_mode == GameEnums.FireMode.MELEE:
		return 0.0
	var base: float = current_weapon.first_shot_spread if shot_index == 0 else current_weapon.base_spread
	if is_ads:
		base *= current_weapon.ads_spread_multiplier
	var move_err: float = compute_movement_error_deg(horiz_speed, grounded, crouched)
	var f_err: float = fire_spread * (0.72 if is_ads else 1.0)
	var s: float = base + f_err + move_err
	return clampf(s, 0.01, 16.0)

func step(
	delta: float,
	fire_down: bool,
	alt_down: bool,
	reload_down: bool,
	horiz_speed: float,
	grounded: bool,
	crouched: bool,
	aim_origin: Vector3,
	aim_basis: Basis,
	rng_seed: int
) -> Dictionary:
	var result: Dictionary = {"fired": false, "dirs": PackedVector3Array(), "recoil_kick": Vector2.ZERO, "is_alt": false}
	if current_weapon == null:
		return result

	time_since_shot += delta
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if equip_timer > 0.0:
		equip_timer = maxf(0.0, equip_timer - delta)

	# Reload handling
	var was_reloading: bool = reload_timer > 0.0
	if was_reloading:
		if is_ads or is_scoped or zoom_level > 0:
			_set_zoom(0)
		reload_timer -= delta
		if reload_timer <= 0.0:
			reload_timer = 0.0
			_finish_reload()
	elif reload_down and can_reload():
		start_reload()

	# Alt-fire: Classic 3-round burst, knife heavy stab, OR ADS / dual-zoom scope toggle
	var alt_just_pressed: bool = alt_down and not _alt_was_down
	if alt_just_pressed:
		if current_weapon.alt_burst_count > 1 and equip_timer <= 0.0 and reload_timer <= 0.0 and fire_cooldown <= 0.0:
			if infinite_ammo or mag > 0:
				var shots_to_fire: int = mini(current_weapon.alt_burst_count, mag if not infinite_ammo else current_weapon.alt_burst_count)
				var burst_dirs: PackedVector3Array = PackedVector3Array()
				for bi: int in range(shots_to_fire):
					var br: Dictionary = _perform_shot(aim_origin, aim_basis, horiz_speed, grounded, crouched, rng_seed + bi * 31, true, true)
					burst_dirs.append_array(br["dirs"] as PackedVector3Array)
				result["fired"] = true
				result["dirs"] = burst_dirs
				result["is_alt"] = true
				fire_cooldown = 0.48
		elif current_weapon.fire_mode == GameEnums.FireMode.MELEE and current_weapon.alt_melee_damage > 0.0 and equip_timer <= 0.0 and reload_timer <= 0.0 and fire_cooldown <= 0.0:
			var mr_alt: Dictionary = _perform_shot(aim_origin, aim_basis, horiz_speed, grounded, crouched, rng_seed, false, true)
			result["fired"] = true
			result["dirs"] = mr_alt["dirs"]
			result["is_alt"] = true
			fire_cooldown = current_weapon.alt_melee_cooldown if current_weapon.alt_melee_cooldown > 0.0 else current_weapon.get_fire_interval(false) * 2.0
		elif current_weapon.can_ads and not was_reloading and reload_timer <= 0.0 and equip_timer <= 0.0:
			_cycle_zoom()

	# Recoil & spread recovery
	if time_since_shot >= current_weapon.recoil_reset_delay:
		var rec_t: float = clampf(delta * current_weapon.recoil_recovery_speed, 0.0, 1.0)
		recoil_offset = recoil_offset.lerp(Vector2.ZERO, rec_t)
		if recoil_offset.length() < 0.04:
			recoil_offset = Vector2.ZERO
		fire_spread = maxf(0.0, fire_spread - delta * current_weapon.spread_recovery_speed)
		if fire_spread <= 0.02 and recoil_offset == Vector2.ZERO:
			shot_index = 0

	movement_spread_deg = compute_movement_error_deg(horiz_speed, grounded, crouched)
	current_spread_deg = compute_spread_deg(horiz_speed, grounded, crouched)
	if (absf(current_spread_deg - _last_emit_spread) > 0.005
		or absf(movement_spread_deg - _last_emit_move) > 0.005
		or absf(fire_spread - _last_emit_fire) > 0.005
		or is_scoped != _last_emit_scoped
		or zoom_level != _last_emit_zoom):
		_last_emit_spread = current_spread_deg
		_last_emit_move = movement_spread_deg
		_last_emit_fire = fire_spread
		_last_emit_scoped = is_scoped
		_last_emit_zoom = zoom_level
		spread_updated.emit(current_spread_deg)
		spread_details_updated.emit(movement_spread_deg, fire_spread, current_spread_deg, is_scoped, zoom_level)

	# Process queued burst shots (Bulldog / Stinger ADS burst)
	if burst_remaining > 0 and equip_timer <= 0.0 and reload_timer <= 0.0:
		burst_timer -= delta
		if burst_timer <= 0.0:
			if infinite_ammo or mag > 0:
				var br2: Dictionary = _perform_shot(aim_origin, aim_basis, horiz_speed, grounded, crouched, rng_seed + burst_remaining)
				result["fired"] = true
				result["dirs"] = br2["dirs"]
				result["recoil_kick"] = br2["recoil_kick"]
				burst_remaining -= 1
				burst_timer = current_weapon.ads_burst_interval if is_ads else current_weapon.burst_interval
			else:
				burst_remaining = 0
	else:
		var just_pressed: bool = fire_down and not _fire_was_down
		var active_burst: int = current_weapon.ads_burst_count if (is_ads and current_weapon.ads_burst_count > 1) else (current_weapon.burst_count if current_weapon.fire_mode == GameEnums.FireMode.BURST else 1)
		var wants_fire: bool = false
		if active_burst > 1:
			wants_fire = just_pressed
		elif current_weapon.fire_mode == GameEnums.FireMode.AUTO:
			wants_fire = fire_down
		else:
			wants_fire = just_pressed

		if wants_fire and equip_timer <= 0.0 and reload_timer <= 0.0 and fire_cooldown <= 0.0:
			if current_weapon.fire_mode == GameEnums.FireMode.MELEE:
				var mr: Dictionary = _perform_shot(aim_origin, aim_basis, horiz_speed, grounded, crouched, rng_seed)
				result["fired"] = true
				result["dirs"] = mr["dirs"]
				fire_cooldown = current_weapon.get_fire_interval(false)
			elif infinite_ammo or mag > 0:
				var sr: Dictionary = _perform_shot(aim_origin, aim_basis, horiz_speed, grounded, crouched, rng_seed)
				result["fired"] = true
				result["dirs"] = sr["dirs"]
				result["recoil_kick"] = sr["recoil_kick"]
				fire_cooldown = current_weapon.get_fire_interval(is_ads)
				if active_burst > 1:
					burst_remaining = active_burst - 1
					burst_timer = current_weapon.ads_burst_interval if is_ads else current_weapon.burst_interval
			elif can_reload():
				start_reload()

	_fire_was_down = fire_down
	_alt_was_down = alt_down
	return result

func _perform_shot(aim_origin: Vector3, aim_basis: Basis, horiz_speed: float, grounded: bool, crouched: bool, rng_seed: int, extra_alt_spread: bool = false, is_alt_attack: bool = false) -> Dictionary:
	var spread_deg: float = compute_spread_deg(horiz_speed, grounded, crouched)
	if extra_alt_spread:
		spread_deg += 2.8 # Classic right-click burst fan
	var dirs: PackedVector3Array = PackedVector3Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = rng_seed if rng_seed != 0 else Time.get_ticks_usec()

	var base_forward: Vector3 = -aim_basis.z.normalized()
	var right_axis: Vector3 = aim_basis.x.normalized()
	var up_axis: Vector3 = aim_basis.y.normalized()

	var recoil_basis: Basis = aim_basis
	if recoil_offset.length_squared() > 0.0001:
		recoil_basis = recoil_basis.rotated(right_axis, deg_to_rad(recoil_offset.x))
		recoil_basis = recoil_basis.rotated(Vector3.UP, deg_to_rad(recoil_offset.y))
		base_forward = -recoil_basis.z.normalized()
		right_axis = recoil_basis.x.normalized()
		up_axis = recoil_basis.y.normalized()

	var count: int = maxi(1, current_weapon.pellets)
	for _i: int in range(count):
		var angle_rad: float = deg_to_rad(spread_deg) * sqrt(rng.randf())
		var theta: float = rng.randf() * TAU
		var offset_dir: Vector3 = (base_forward
			+ right_axis * (cos(theta) * tan(angle_rad))
			+ up_axis * (sin(theta) * tan(angle_rad))).normalized()
		dirs.append(offset_dir)

	var kick: Vector2 = current_weapon.get_recoil_kick(shot_index)
	recoil_offset += kick
	recoil_offset.x = clampf(recoil_offset.x, -12.0, 14.0)
	recoil_offset.y = clampf(recoil_offset.y, -9.0, 9.0)
	fire_spread = minf(current_weapon.max_fire_spread, fire_spread + current_weapon.spread_per_shot)
	shot_index += 1
	time_since_shot = 0.0

	if current_weapon.fire_mode != GameEnums.FireMode.MELEE:
		if not infinite_ammo:
			mag = maxi(0, mag - 1)
		ammo_changed.emit(mag, reserve, current_weapon.id)
		# Bolt-action snipers unscope briefly after firing
		if current_weapon.has_scope and current_weapon.fire_rate_rpm < 120.0:
			_set_zoom(0)

	fired.emit(current_weapon, aim_origin, dirs, shot_index - 1, is_alt_attack)
	return {"dirs": dirs, "recoil_kick": kick}

func can_reload() -> bool:
	if current_weapon == null or current_weapon.fire_mode == GameEnums.FireMode.MELEE:
		return false
	if reload_timer > 0.0:
		return false
	if mag >= current_weapon.magazine_size:
		return false
	return infinite_ammo or reserve > 0

func start_reload() -> void:
	if not can_reload():
		return
	_set_zoom(0)
	burst_remaining = 0
	reload_timer = current_weapon.reload_time
	reload_started.emit(reload_timer)

func _finish_reload() -> void:
	if current_weapon == null:
		return
	if infinite_ammo:
		mag = current_weapon.magazine_size
	else:
		var needed: int = current_weapon.magazine_size - mag
		var take: int = mini(needed, reserve)
		mag += take
		reserve -= take
	ammo_changed.emit(mag, reserve, current_weapon.id)
	reload_finished.emit()
