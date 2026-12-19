extends Node

var passed: int = 0
var failed: int = 0

func _check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("[PASS] %s" % label)
	else:
		failed += 1
		push_error("[FAIL] %s" % label)

func _ready() -> void:
	call_deferred("_run_all")

func _run_all() -> void:
	print("=== FPS Automated Test Suite ===")
	_test_weapons()
	_test_weapon_controller()
	_test_health_and_armor()
	_test_economy()
	_test_objective()
	_test_round_manager()
	_test_inventory()
	_test_settings_persistence()
	_test_maps()
	_test_prediction_and_lag_comp()
	_test_input_sanitization()
	await _test_movement_and_clipping()
	print("=== Summary: %d PASSED, %d FAILED ===" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _test_weapons() -> void:
	WeaponRegistry.reload_all()
	var all_w: Array[WeaponResource] = WeaponRegistry.get_all_weapons()
	_check(all_w.size() == 19, "All 19 Valorant weapon resources load cleanly")
	var vandal: WeaponResource = WeaponRegistry.get_weapon("vandal")
	_check(vandal != null and is_equal_approx(vandal.compute_damage(60.0, GameEnums.HitZone.HEAD), 160.0) and is_equal_approx(vandal.compute_damage(10.0, GameEnums.HitZone.BODY), 40.0), "Vandal deals 160 HS / 40 Body at any range")
	var phantom: WeaponResource = WeaponRegistry.get_weapon("phantom")
	_check(phantom != null and phantom.is_silenced and is_equal_approx(phantom.compute_damage(10.0, GameEnums.HitZone.HEAD), 156.0) and is_equal_approx(phantom.compute_damage(20.0, GameEnums.HitZone.HEAD), 140.0) and is_equal_approx(phantom.compute_damage(40.0, GameEnums.HitZone.HEAD), 124.0), "Phantom is silenced with 156/140/124 HS falloff")
	var op: WeaponResource = WeaponRegistry.get_weapon("operator")
	_check(op != null and op.has_scope and op.secondary_zoom_fov > 0.0 and is_equal_approx(op.compute_damage(40.0, GameEnums.HitZone.BODY), 150.0), "Operator has dual zoom and 150 body dmg")
	var outlaw: WeaponResource = WeaponRegistry.get_weapon("outlaw")
	_check(outlaw != null and outlaw.magazine_size == 2 and is_equal_approx(outlaw.compute_damage(40.0, GameEnums.HitZone.BODY), 140.0), "Outlaw is 2-round sniper with 140 body dmg")
	var classic: WeaponResource = WeaponRegistry.get_weapon("classic")
	_check(classic != null and classic.alt_burst_count == 3 and classic.cost == 0, "Classic is free with 3-round right-click burst")
	var knife: WeaponResource = WeaponRegistry.get_weapon("knife")
	_check(knife != null and knife.move_speed_multiplier >= 1.0, "Tactical Knife has fastest base run speed")
	# Verify procedural round banner executes with zero array-type errors
	var win_wav: AudioStreamWAV = ProceduralAudio.generate_round_banner(true)
	var loss_wav: AudioStreamWAV = ProceduralAudio.generate_round_banner(false)
	var kill_wav: AudioStreamWAV = ProceduralAudio.generate_kill_chime(5)
	_check(win_wav.data.size() > 0 and loss_wav.data.size() > 0 and kill_wav.data.size() > 0, "ProceduralAudio round banner & ACE kill chime generate cleanly")

func _test_weapon_controller() -> void:
	var wc: WeaponController = WeaponController.new()
	add_child(wc)
	var vandal: WeaponResource = WeaponRegistry.get_weapon("vandal")
	wc.equip(vandal, vandal.magazine_size, vandal.reserve_ammo, true)

	var m_still: float = wc.compute_movement_error_deg(0.0, true, false)
	var m_walk: float = wc.compute_movement_error_deg(2.2, true, false)
	var m_run: float = wc.compute_movement_error_deg(4.5, true, false)
	var m_air: float = wc.compute_movement_error_deg(1.0, false, false)
	_check(m_still == 0.0 and m_walk > m_still and m_run > m_walk and m_air > m_run, "Movement error order: 0 (still) < walk < run < air")

	var s_still: float = wc.compute_spread_deg(0.0, true, false)
	var s_crouch: float = wc.compute_spread_deg(2.0, true, true)
	var s_walk: float = wc.compute_spread_deg(2.0, true, false)
	var s_run: float = wc.compute_spread_deg(5.3, true, false)
	var s_air: float = wc.compute_spread_deg(2.0, false, false)
	_check(s_crouch < s_walk, "Crouching reduces movement error")
	_check(s_still < s_walk and s_walk < s_run and s_run < s_air, "Movement spread order: still < walk < run < air")

	# Fire shot and check recoil vs spread separation
	var r: Dictionary = wc.step(1.0 / 60.0, true, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 12345)
	_check(bool(r["fired"]), "Firing triggers shot")
	_check(wc.mag == vandal.magazine_size - 1, "Firing consumes 1 bullet")
	_check(wc.recoil_offset.length() > 0.0, "Recoil shifts aim offset independently")
	_check(wc.fire_spread > 0.0, "Continuous fire adds firing error")

	# Reload check
	wc.start_reload()
	for _i: int in range(180):
		wc.step(1.0 / 60.0, false, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 1)
	_check(wc.mag == vandal.magazine_size and wc.reserve == vandal.reserve_ammo - 1, "Reload refills mag from reserve")
	wc.queue_free()

func _test_health_and_armor() -> void:
	var hc: HealthComponent = HealthComponent.new()
	add_child(hc)
	hc.reset(false)
	hc.set_armor(GameEnums.ArmorType.LIGHT)
	hc.apply_damage(50.0, 2, "horizon_m4", GameEnums.HitZone.BODY)
	_check(hc.is_alive and hc.armor < 25.0 and hc.health < 100.0, "Light armor absorbs partial damage")
	hc.apply_damage(100.0, 2, "horizon_m4", GameEnums.HitZone.BODY)
	_check(not hc.is_alive and hc.health == 0.0, "Player dies at 0 HP")

	# Verify exact EHP math: 100 HP + 50 heavy armor survives 140 raw dmg, dies at 150 raw dmg
	hc.reset(false)
	hc.set_armor(GameEnums.ArmorType.HEAVY)
	hc.apply_damage(140.0, 3, "valkyrie_76", GameEnums.HitZone.BODY)
	_check(hc.is_alive and is_equal_approx(hc.health, 10.0) and is_equal_approx(hc.armor, 0.0), "Heavy armor gives exactly 150 EHP (10 HP left after 140 dmg)")
	hc.apply_damage(10.0, 3, "valkyrie_76", GameEnums.HitZone.BODY)
	_check(not hc.is_alive, "Heavy armor player dies after 150 total raw dmg")
	_check(hc.received_from.has(3), "Damage report tracks attacker ledger")
	hc.queue_free()

func _test_economy() -> void:
	var em: EconomyManager = EconomyManager.new()
	add_child(em)
	em.reset_all([1, 2])
	_check(em.get_credits(1) == 800, "Starting credits default to 800")
	em.reward_kill(1)
	_check(em.get_credits(1) == 1000, "Kill reward adds 200")
	em.reward_plant(1)
	_check(em.get_credits(1) == 1300, "Plant reward adds 300")
	em.award_round_end(GameEnums.Team.ATTACKERS, {1: GameEnums.Team.ATTACKERS, 2: GameEnums.Team.DEFENDERS})
	_check(em.get_credits(1) == 4300, "Win reward adds 3000")
	_check(em.get_credits(2) == 2700, "First loss reward adds 1900")
	em.award_round_end(GameEnums.Team.ATTACKERS, {1: GameEnums.Team.ATTACKERS, 2: GameEnums.Team.DEFENDERS})
	_check(em.get_credits(2) == 5100, "Second consecutive loss reward adds 2400")
	em.award_round_end(GameEnums.Team.ATTACKERS, {1: GameEnums.Team.ATTACKERS, 2: GameEnums.Team.DEFENDERS})
	_check(em.get_credits(2) == 8000, "Third consecutive loss reward adds 2900")
	em.award_round_end(GameEnums.Team.ATTACKERS, {1: GameEnums.Team.ATTACKERS, 2: GameEnums.Team.DEFENDERS})
	_check(em.get_credits(1) == 9000, "Credits cap at 9000")
	_check(not em.try_spend(1, 9500), "Overspend is rejected")
	em.queue_free()

func _test_objective() -> void:
	var om: ObjectiveManager = ObjectiveManager.new()
	add_child(om)
	om.reset_for_round(Vector3(0, 0, 22), 1)
	_check(om.state == GameEnums.ObjectiveState.CARRIED and om.carrier_id == 1, "Objective starts carried by attacker")
	om.drop_from_player(1, Vector3(0, 0, 10))
	_check(om.state == GameEnums.ObjectiveState.DROPPED, "Objective drops properly")
	_check(not om.try_pickup(2, GameEnums.Team.DEFENDERS, Vector3(0, 0, 10)), "Defenders cannot pick up device")
	_check(om.try_pickup(3, GameEnums.Team.ATTACKERS, Vector3(0, 0, 10)), "Attackers can pick up dropped device")

	# Deploy inside site
	for _i: int in range(50):
		om.update_interaction(3, GameEnums.Team.ATTACKERS, Vector3(0, 0, 10), true, true, "A", 0.1)
	_check(om.state == GameEnums.ObjectiveState.DEPLOYED and om.deployed_site == "A", "Objective deploys inside site")

	# Disable halfway checkpoint!
	for _i: int in range(40):
		om.update_interaction(2, GameEnums.Team.DEFENDERS, Vector3(0, 0, 10), true, true, "A", 0.1)
	om.update_interaction(2, GameEnums.Team.DEFENDERS, Vector3(0, 0, 10), false, true, "A", 0.1)
	_check(om.disable_halfway_reached and om.state == GameEnums.ObjectiveState.DEPLOYED, "Halfway checkpoint preserved on release")
	# Resume from halfway completes quickly
	for _i: int in range(40):
		om.update_interaction(2, GameEnums.Team.DEFENDERS, Vector3(0, 0, 10), true, true, "A", 0.1)
	_check(om.state == GameEnums.ObjectiveState.DISABLED, "Defender completes disable from halfway checkpoint")
	om.queue_free()

func _test_round_manager() -> void:
	var rm: RoundManager = RoundManager.new()
	add_child(rm)
	rm.configure(5, true)
	rm.start_next_round()
	_check(rm.phase == GameEnums.RoundPhase.PREPARATION, "Round begins in preparation phase")
	rm.step(GameState.prep_time + 0.1)
	_check(rm.phase == GameEnums.RoundPhase.ACTIVE, "Preparation transitions to active phase")

	# Planted: eliminating all attackers does NOT end round!
	rm.notify_objective_deployed()
	rm.resolve_round_outcome(0, 2, GameEnums.ObjectiveState.DEPLOYED)
	_check(rm.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED, "After plant, eliminating attackers does not end round")
	rm.resolve_round_outcome(0, 0, GameEnums.ObjectiveState.DEPLOYED)
	_check(rm.phase == GameEnums.RoundPhase.ROUND_END and rm.att_score == 1, "After plant, eliminating defenders wins round for attackers")
	rm.queue_free()

func _test_inventory() -> void:
	var inv: PlayerInventory = PlayerInventory.new()
	add_child(inv)
	inv.reset_default()
	_check(inv.get_active_weapon_id() == "classic", "Default spawn equips Classic")
	inv.equip_weapon_id("phantom")
	_check(inv.get_active_weapon_id() == "phantom", "Equipping primary switches to Phantom")
	var dropped: Dictionary = inv.drop_active_weapon()
	_check(str(dropped.get("id", "")) == "phantom" and inv.primary.is_empty(), "Dropping active primary clears slot")
	inv.queue_free()

func _test_settings_persistence() -> void:
	var tmp_path: String = "user://test_settings_tmp.cfg"
	SettingsManager.mouse_sensitivity = 0.0033
	SettingsManager.fov = 96.0
	SettingsManager.crosshair_size = 11.0
	SettingsManager.crosshair_movement_error = false
	SettingsManager.crosshair_movement_error_mult = 1.6
	SettingsManager.save_settings(tmp_path)
	SettingsManager.mouse_sensitivity = 0.0011
	SettingsManager.fov = 75.0
	SettingsManager.crosshair_movement_error = true
	SettingsManager.crosshair_movement_error_mult = 0.5
	SettingsManager.load_settings(tmp_path)
	_check(is_equal_approx(SettingsManager.mouse_sensitivity, 0.0033) and is_equal_approx(SettingsManager.fov, 96.0) and not SettingsManager.crosshair_movement_error and is_equal_approx(SettingsManager.crosshair_movement_error_mult, 1.6), "Settings including movement error persist across save/load")
	SettingsManager.crosshair_movement_error = true
	SettingsManager.crosshair_movement_error_mult = 1.0
	DirAccess.remove_absolute(tmp_path)
	SettingsManager.mouse_sensitivity = 0.0022
	SettingsManager.fov = 90.0

func _test_maps() -> void:
	var wh: WarehouseMap = WarehouseMap.new()
	add_child(wh)
	_check(wh.attacker_spawns.size() >= 5 and wh.defender_spawns.size() >= 5, "Warehouse supports 5v5 spawns")
	_check(wh.site_zones.size() == 2 and wh.spawn_barriers.size() == 6, "Warehouse has 2 sites and spawn barriers")
	_check(wh.is_in_site(Vector3(-21, 0, -4)) == "A" and wh.is_in_site(Vector3(21, 0, -3.5)) == "B", "Site zone detection matches coordinates")
	wh.set_barriers_active(false)
	_check(wh.spawn_barriers[0].collision_layer == 0, "Deactivating spawn barriers clears collision")
	wh.queue_free()

	var ar: ArenaMap = ArenaMap.new()
	GameState.game_mode = GameEnums.GameModeType.PRACTICE
	add_child(ar)
	_check(ar.deathmatch_spawns.size() >= 8, "Arena has distributed DM spawns")
	_check(ar.practice_targets.size() >= 5, "Practice Arena spawns stationary & moving targets")
	var safe_sp: Transform3D = ar.get_safe_deathmatch_spawn([Vector3(0, 0, 14)])
	_check(safe_sp.origin.distance_to(Vector3(0, 0, 14)) > 10.0, "DM safe spawn chooses distant point")
	ar.queue_free()

func _test_prediction_and_lag_comp() -> void:
	var lc: LagCompensation = LagCompensation.new()
	var interp: SnapshotInterpolator = SnapshotInterpolator.new()
	interp.push_snapshot(1.0, Vector3(0, 0, 0), 0.0, 0.0, false, true)
	interp.push_snapshot(1.1, Vector3(10, 0, 0), 0.5, 0.0, false, true)
	var s: Dictionary = interp.sample(1.125)
	_check((s["pos"] as Vector3).x > 2.0 and (s["pos"] as Vector3).x < 8.0, "SnapshotInterpolator blends between samples")
	_check(lc.get_rewind_states(0.5, 1.0).is_empty(), "Empty lag comp history handled safely")

func _test_input_sanitization() -> void:
	var dirty: Dictionary = {"seq": 5, "mx": 99.0, "my": -99.0, "yaw": NAN, "pitch": INF, "btn": 0xFFFFFF}
	var clean: Dictionary = PlayerInput.sanitize(dirty)
	_check(float(clean["mx"]) == 1.0 and float(clean["my"]) == -1.0, "Move axes clamped to [-1, 1]")
	_check(not is_nan(float(clean["yaw"])) and not is_inf(float(clean["pitch"])), "NaN/Inf aim values sanitized")

func _test_movement_and_clipping() -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	var m: StandardMaterial3D = MapBuilderHelper.make_mat(Color.WHITE)
	MapBuilderHelper.add_box(root, "Floor", Vector3(0, -0.5, 0), Vector3(60, 1.0, 60), m)
	MapBuilderHelper.add_box(root, "Box_1_0", Vector3(0, 0.5, -4), Vector3(2, 1.0, 2), m)
	MapBuilderHelper.add_box(root, "Box_1_2", Vector3(4, 0.6, -4), Vector3(2, 1.2, 2), m)
	MapBuilderHelper.add_box(root, "Box_1_3", Vector3(8, 0.65, -4), Vector3(2, 1.3, 2), m)
	MapBuilderHelper.add_box(root, "Box_1_4", Vector3(12, 0.7, -4), Vector3(2, 1.4, 2), m)
	MapBuilderHelper.add_box(root, "Box_1_8", Vector3(16, 0.9, -4), Vector3(2, 1.8, 2), m)
	MapBuilderHelper.add_box(root, "LowCeiling", Vector3(-20, 1.75, 0), Vector3(3.0, 0.4, 3.0), m)
	MapBuilderHelper.add_box(root, "PinWall", Vector3(-12, 2.0, -5), Vector3(6.0, 4.0, 1.0), m)

	var p1: PlayerController = PlayerController.new()
	p1.configure(1, "P1", GameEnums.Team.ATTACKERS, false, true, false)
	root.add_child(p1)
	var p2: PlayerController = PlayerController.new()
	p2.configure(2, "P2", GameEnums.Team.DEFENDERS, false, true, false)
	root.add_child(p2)
	var dt: float = 1.0 / 60.0
	var min_sep: float = p1.player_radius + p2.player_radius - 0.01

	# 1. Jumping on top of boxes (1.0m, 1.2m, 1.3m, 1.4m climbable; 1.8m unjumpable)
	for entry: Array in [["Box_1_0", 0.0, 1.0, true], ["Box_1_2", 4.0, 1.2, true], ["Box_1_3", 8.0, 1.3, true], ["Box_1_4", 12.0, 1.4, true], ["Box_1_8", 16.0, 1.8, false]]:
		var bx: float = float(entry[1])
		var bh: float = float(entry[2])
		var expect_on_top: bool = bool(entry[3])
		p1.respawn_at(Vector3(bx, 0.02, -0.5), 0.0)
		p2.respawn_at(Vector3(-25, 0.02, 20), 0.0)
		for _i: int in range(5):
			await get_tree().physics_frame
			p1.simulate_movement(PlayerInput.make_empty(0), dt, false)
		var reached_top: bool = false
		for i: int in range(90):
			await get_tree().physics_frame
			var btn: int = PlayerInput.BTN_JUMP if i == 12 else 0
			p1.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": btn}, dt, false)
			if i > 18 and p1.is_on_floor() and p1.global_position.y >= bh - 0.05 and absf(p1.global_position.z - (-4.0)) < 1.3:
				reached_top = true
		_check(reached_top == expect_on_top, "Jump box %s (h=%.1fm) expected on_top=%s" % [str(entry[0]), bh, str(expect_on_top)])

	# 2. Head-on player-vs-player anti-clipping
	p1.respawn_at(Vector3(-12, 0.02, 4.0), 0.0)
	p2.respawn_at(Vector3(-12, 0.02, 2.0), PI)
	for _i: int in range(4):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(0), dt, false)
		p2.simulate_movement(PlayerInput.make_empty(0), dt, false)
	var head_on_min: float = 999.0
	for i: int in range(80):
		await get_tree().physics_frame
		p1.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": 0}, dt, false)
		p2.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": PI, "pitch": 0.0, "btn": 0}, dt, false)
		head_on_min = minf(head_on_min, Vector2(p1.global_position.x - p2.global_position.x, p1.global_position.z - p2.global_position.z).length())
	_check(head_on_min >= min_sep, "Head-on players do not clip (min=%.3f >= %.3f)" % [head_on_min, min_sep])

	# 3. Exact-overlap spawn separation (deterministic, no Jolt fling)
	p1.respawn_at(Vector3(20, 0.02, 10), 0.0)
	p2.respawn_at(Vector3(20, 0.02, 10), 0.0)
	for i: int in range(10):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(i), dt, false)
		p2.simulate_movement(PlayerInput.make_empty(i), dt, false)
	var overlap_d: float = Vector2(p1.global_position.x - p2.global_position.x, p1.global_position.z - p2.global_position.z).length()
	var max_drift: float = maxf(p1.global_position.distance_to(Vector3(20, 0, 10)), p2.global_position.distance_to(Vector3(20, 0, 10)))
	_check(overlap_d >= min_sep and max_drift < 1.2, "Exact-overlap players separate cleanly without flinging (d=%.3f drift=%.3f)" % [overlap_d, max_drift])

	# 4. Pushing a player against a wall never clips through either
	p1.respawn_at(Vector3(-12, 0.02, -2.5), 0.0)
	p2.respawn_at(Vector3(-12, 0.02, -4.0), PI)
	var pin_min: float = 999.0
	for i: int in range(60):
		await get_tree().physics_frame
		p1.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": 0}, dt, false)
		p2.simulate_movement(PlayerInput.make_empty(i), dt, false)
		pin_min = minf(pin_min, Vector2(p1.global_position.x - p2.global_position.x, p1.global_position.z - p2.global_position.z).length())
	_check(pin_min >= min_sep and p2.global_position.z > -4.6, "Pushing player into wall prevents clipping (min=%.3f)" % pin_min)

	# 5. Uncrouch blocked under low ceiling
	p1.respawn_at(Vector3(-20, 0.02, 0.0), 0.0)
	p2.respawn_at(Vector3(-25, 0.02, 20.0), 0.0)
	p1.is_crouched = true
	p1._update_capsule_and_hitboxes()
	for _i: int in range(5):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(0), dt, false)
	_check(p1.is_crouched, "Player stays crouched when low ceiling blocks standing")

	# 6. Head-stacking allowed vertically (no sideways ejection)
	p1.respawn_at(Vector3(24, 0.02, 0.0), 0.0)
	p2.respawn_at(Vector3(24, p1.standing_height + 0.02, 0.0), 0.0)
	for i: int in range(15):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(i), dt, false)
		p2.simulate_movement(PlayerInput.make_empty(i), dt, false)
	var stack_hdist: float = Vector2(p1.global_position.x - p2.global_position.x, p1.global_position.z - p2.global_position.z).length()
	_check(stack_hdist < 0.05 and p2.global_position.y >= p1.standing_height - 0.08, "Vertical player boosting/stacking stays stable")

	# 7. Air strafing curves velocity sharply while preserving takeoff momentum & capping speed
	p1.respawn_at(Vector3(-22, 0.02, 10.0), 0.0)
	p2.respawn_at(Vector3(-25, 0.02, 20.0), 0.0)
	for i: int in range(25):
		await get_tree().physics_frame
		p1.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": 0}, dt, false)
	var pre_v: Vector3 = Vector3(p1.velocity.x, 0.0, p1.velocity.z)
	var yaw: float = 0.0
	var air_spd_peak: float = 0.0
	for i: int in range(30):
		await get_tree().physics_frame
		yaw += 0.06
		var btn: int = PlayerInput.BTN_JUMP if i == 0 else 0
		p1.simulate_movement({"seq": 50 + i, "mx": -1.0, "my": 0.0, "yaw": yaw, "pitch": 0.0, "btn": btn}, dt, false)
		air_spd_peak = maxf(air_spd_peak, Vector2(p1.velocity.x, p1.velocity.z).length())
	var post_v: Vector3 = Vector3(p1.velocity.x, 0.0, p1.velocity.z)
	var turn_deg: float = rad_to_deg(pre_v.angle_to(post_v)) if post_v.length() > 0.1 else 0.0
	var max_allowed_spd: float = p1.max_run_speed * p1._current_move_speed_mult * p1.max_air_speed_boost + 0.05
	_check(turn_deg > 75.0 and post_v.length() >= pre_v.length() * 0.95 and air_spd_peak <= max_allowed_spd, "Air strafe turns smoothly and preserves/caps speed (turn=%.1f deg pre=%.2f post=%.2f peak=%.2f)" % [turn_deg, pre_v.length(), post_v.length(), air_spd_peak])

	# 8. Air strafing with A only (no mouse turn) preserves forward momentum (no takeoff friction drop)
	p1.respawn_at(Vector3(-22, 0.02, 16.0), 0.0)
	for i: int in range(25):
		await get_tree().physics_frame
		p1.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": 0}, dt, false)
	var pre_spd_a: float = Vector2(p1.velocity.x, p1.velocity.z).length()
	for i: int in range(20):
		await get_tree().physics_frame
		var btn: int = PlayerInput.BTN_JUMP if i == 0 else 0
		p1.simulate_movement({"seq": 50 + i, "mx": -1.0, "my": 0.0, "yaw": 0.0, "pitch": 0.0, "btn": btn}, dt, false)
	var post_v_a: Vector3 = Vector3(p1.velocity.x, 0.0, p1.velocity.z)
	_check(post_v_a.x < -1.5 and post_v_a.length() >= pre_spd_a * 0.95, "Takeoff preserves momentum and A-strafe accelerates sideways (pre=%.2f post=%s)" % [pre_spd_a, str(post_v_a)])

	# 9. Arena map now has 5v5 attacker & defender spawns
	var ar: ArenaMap = ArenaMap.new()
	root.add_child(ar)
	_check(ar.attacker_spawns.size() >= 5 and ar.defender_spawns.size() >= 5, "Arena supports 5v5 spawns without wrapping overlap")

	root.queue_free()
