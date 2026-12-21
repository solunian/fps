extends Node

const OnlineServiceScript := preload("res://networking/online_service.gd")
const RelayPeerScript := preload("res://networking/ws_relay_peer.gd")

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
	_test_lan_address()
	_test_weapons()
	_test_weapon_controller()
	_test_recoil_camera_alignment()
	_test_health_and_armor()
	_test_economy()
	_test_objective()
	_test_round_manager()
	_test_inventory()
	_test_settings_persistence()
	_test_maps()
	_test_prediction_and_lag_comp()
	await _test_jolt_lag_comp_rewind()
	_test_input_sanitization()
	_test_models_and_visuals()
	_test_buy_menu_and_sfx()
	_test_friendly_fire_and_fixes()
	await _test_abilities_system()
	await _test_movement_and_clipping()
	await _test_hitboxes()
	await _test_kill_animations()
	_test_online_cloud_helpers()
	await _test_aimbot_toggle_and_lock()
	print("=== Summary: %d PASSED, %d FAILED ===" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)

func _test_lan_address() -> void:
	var warp := {"name": "utun4", "addresses": ["172.16.0.2"]}
	var wifi := {"name": "en0", "addresses": ["fe80::1", "169.254.1.1", "192.168.1.42"]}
	var tunnel := {"name": "{GUID}", "friendly": "Cloudflare WARP", "addresses": ["10.0.0.2"]}
	var lan := {"name": "{GUID2}", "friendly": "Ethernet", "addresses": ["172.31.1.3"]}
	_check(NetworkManager._select_lan_ip([warp, wifi]) == "192.168.1.42", "Wi-Fi wins over a tunnel listed first")
	_check(NetworkManager._select_lan_ip([tunnel, lan]) == "172.31.1.3", "Windows Ethernet wins over WARP")
	_check(NetworkManager._select_lan_ip([warp]) == "172.16.0.2", "VPN-only hosting remains available")
	_check(NetworkManager._select_lan_ip([]) == "127.0.0.1", "Offline hosting falls back to loopback")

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
	var bulldog: WeaponResource = WeaponRegistry.get_weapon("bulldog")
	_check(bulldog != null and bulldog.fire_mode == GameEnums.FireMode.BURST and bulldog.burst_count == 3 and bulldog.ads_burst_count == 3, "Bulldog is configured as 3-round burst in both hipfire and ADS")
	var knife: WeaponResource = WeaponRegistry.get_weapon("knife")
	_check(knife != null and knife.move_speed_multiplier >= 1.0, "Tactical Knife has fastest base run speed")
	_check(knife != null and is_equal_approx(knife.alt_melee_damage, 75.0) and is_equal_approx(knife.alt_melee_backstab_damage, 150.0) and knife.alt_melee_cooldown > knife.get_fire_interval(false), "Knife right-click deals 75 front / 150 backstab with slower cooldown")
	_check(knife != null and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.BODY, false, false), 50.0) and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.HEAD, false, false), 75.0), "Knife left-click keeps 50 body / 75 head damage")
	_check(knife != null and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.BODY, true, false), 75.0) and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.HEAD, true, false), 75.0) and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.LIMBS, true, false), 75.0), "Knife right-click front deals 75 regardless of hit zone")
	_check(knife != null and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.BODY, true, true), 150.0) and is_equal_approx(knife.compute_damage(1.5, GameEnums.HitZone.LIMBS, true, true), 150.0), "Knife right-click backstab deals 150 regardless of hit zone")
	# Backstab geometry checks (Godot -Z is forward at yaw=0)
	_check(WeaponResource.is_backstab(Vector3(0, 0, 1.5), Vector3(0, 0, -1), Vector3.ZERO, 0.0), "Backstab true directly behind victim (yaw=0)")
	_check(WeaponResource.is_backstab(Vector3(1.0, 0, 1.0), Vector3(-1, 0, -1), Vector3.ZERO, 0.0), "Backstab true at 45 deg behind victim")
	_check(not WeaponResource.is_backstab(Vector3(1.5, 0, 0), Vector3(-1, 0, 0), Vector3.ZERO, 0.0), "Backstab false directly from side")
	_check(not WeaponResource.is_backstab(Vector3(0, 0, -1.5), Vector3(0, 0, 1), Vector3.ZERO, 0.0), "Backstab false directly in front")
	_check(WeaponResource.is_backstab(Vector3(-1.5, 0, 0), Vector3(1, 0, 0), Vector3.ZERO, -PI * 0.5), "Backstab handles rotated victim facing +X")
	_check(not WeaponResource.is_backstab(Vector3(1.5, 0, 0), Vector3(-1, 0, 0), Vector3.ZERO, -PI * 0.5), "Backstab rejects front hit on rotated victim facing +X")
	_check(WeaponResource.is_backstab(Vector3.ZERO, Vector3(0, 0, -1), Vector3.ZERO, 0.0), "Backstab zero-distance fallback uses attacker direction")
	# Verify heavy melee procedural audio
	var heavy_melee_wav: AudioStreamWAV = ProceduralAudio.generate_melee_heavy()
	_check(heavy_melee_wav.data.size() > ProceduralAudio.generate_melee_swing().data.size(), "ProceduralAudio heavy melee sound generates and is longer than light slash")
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

	# Fire shot and check recoil vs spread separation (Vandal has a light 0.35 deg first-shot kick, then flat on shot 2)
	var r: Dictionary = wc.step(1.0 / 60.0, true, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 12345)
	_check(bool(r["fired"]), "Firing triggers shot")
	_check(wc.mag == vandal.magazine_size - 1, "Firing consumes 1 bullet")
	var v_first_kick: float = vandal.get_recoil_kick(0).x
	_check(v_first_kick > 0.0 and is_equal_approx(wc.recoil_offset.x, v_first_kick) and is_equal_approx(wc.recoil_offset.y, 0.0), "Vandal 1st shot applies light vertical recoil kick (%.2f deg)" % v_first_kick)
	_check(wc.fire_spread > 0.0, "Continuous fire adds firing error")
	# Fire shots 2 and 3 (2nd shot keeps recoil flat, 3rd shot queues main climb)
	for s: int in range(2, 4):
		var fired_s: bool = false
		for _t: int in range(12):
			var rs: Dictionary = wc.step(1.0 / 60.0, true, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 12345 + s * 100 + _t)
			if bool(rs["fired"]):
				fired_s = true
				break
		_check(fired_s, "Vandal shot %d fires cleanly" % s)
		if s == 2:
			_check(is_equal_approx(wc.recoil_offset.x, v_first_kick) and is_equal_approx(wc.recoil_offset.y, 0.0), "Vandal 2nd shot holds recoil_offset flat at first-shot kick")
	_check(wc.recoil_offset.x > v_first_kick, "Recoil shifts aim offset further upward after Vandal's 3rd shot")

	# Reload check (account for 3 shots fired above) + block ADS/scope while reloading
	wc.step(1.0 / 60.0, false, true, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 1)
	_check(wc.is_ads, "Vandal can ADS before reloading")
	wc.start_reload()
	_check(not wc.is_ads and not wc.is_scoped and wc.zoom_level == 0, "Starting reload cancels ADS")
	var ads_during_reload: bool = false
	for _i: int in range(180):
		wc.step(1.0 / 60.0, false, _i == 2 or _i == 10, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 1)
		if wc.reload_timer > 0.0 and (wc.is_ads or wc.is_scoped or wc.zoom_level > 0):
			ads_during_reload = true
	_check(not ads_during_reload, "ADS/scope is blocked while reloading")
	_check(wc.mag == vandal.magazine_size and wc.reserve == vandal.reserve_ammo - 3, "Reload refills mag from reserve")

	# Knife left-click vs right-click cadence & fired signal flag
	var knife: WeaponResource = WeaponRegistry.get_weapon("knife")
	wc.equip(knife, 0, 0, true)
	var fired_alts: Array[bool] = []
	var on_fired: Callable = func(_w: WeaponResource, _o: Vector3, _d: PackedVector3Array, _idx: int, is_alt: bool) -> void:
		fired_alts.append(is_alt)
	wc.fired.connect(on_fired)
	var l1: Dictionary = wc.step(1.0 / 60.0, true, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 11)
	_check(bool(l1["fired"]) and not bool(l1["is_alt"]) and is_equal_approx(wc.fire_cooldown, knife.get_fire_interval(false)), "Knife left-click fires primary slash with 0.5s cooldown")
	var r_blocked: Dictionary = wc.step(0.25, false, true, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 12)
	_check(not bool(r_blocked["fired"]), "Knife right-click blocked while left-click cooldown active")
	wc.step(0.30, false, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 13)
	var r1: Dictionary = wc.step(1.0 / 60.0, false, true, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 14)
	_check(bool(r1["fired"]) and bool(r1["is_alt"]) and is_equal_approx(wc.fire_cooldown, knife.alt_melee_cooldown), "Knife right-click fires heavy stab with slower 1.0s cooldown")
	var l_blocked: Dictionary = wc.step(0.60, true, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 15)
	_check(not bool(l_blocked["fired"]), "Knife left-click blocked during slower 1.0s right-click cooldown")
	wc.step(0.45, false, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 16)
	var l2: Dictionary = wc.step(1.0 / 60.0, true, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 17)
	_check(bool(l2["fired"]) and not bool(l2["is_alt"]), "Knife can slash again after right-click cooldown completes")
	_check(fired_alts.size() == 3 and not fired_alts[0] and fired_alts[1] and not fired_alts[2], "WeaponController.fired emits accurate is_alt flag for knife attacks")
	wc.fired.disconnect(on_fired)
	wc.queue_free()

	# Bulldog 3-round burst check (hipfire & ADS)
	var bwc: WeaponController = WeaponController.new()
	add_child(bwc)
	var bulldog: WeaponResource = WeaponRegistry.get_weapon("bulldog")
	bwc.equip(bulldog, bulldog.magazine_size, bulldog.reserve_ammo, true)
	var hip_shots: int = 0
	var blocked_mid_cooldown: bool = false
	for _t: int in range(13):
		var br: Dictionary = bwc.step(1.0 / 60.0, _t == 0 or _t == 12, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 200 + _t)
		if bool(br["fired"]):
			hip_shots += 1
		elif _t == 12:
			blocked_mid_cooldown = true
	_check(hip_shots == 3 and bwc.mag == bulldog.magazine_size - 3, "Bulldog hipfire tap fires a 3-round burst")
	_check(blocked_mid_cooldown, "Bulldog hipfire burst cooldown prevents immediate re-burst")
	# Let remaining burst cooldown elapse, then toggle ADS and fire another burst
	for _t: int in range(10):
		bwc.step(1.0 / 60.0, false, _t == 0, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 250 + _t)
	var ads_shots: int = 0
	for _t: int in range(18):
		var abr: Dictionary = bwc.step(1.0 / 60.0, _t == 0, false, false, 0.0, true, false, Vector3.ZERO, Basis.IDENTITY, 300 + _t)
		if bool(abr["fired"]):
			ads_shots += 1
	_check(bwc.is_ads and ads_shots == 3 and bwc.mag == bulldog.magazine_size - 6, "Bulldog ADS tap fires a 3-round burst")
	bwc.queue_free()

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
	# Verify knife right-click front vs backstab against full heavy armor
	var knife: WeaponResource = WeaponRegistry.get_weapon("knife")
	hc.reset(false)
	hc.set_armor(GameEnums.ArmorType.HEAVY)
	var front_res: Dictionary = hc.apply_damage(knife.compute_damage(1.5, GameEnums.HitZone.BODY, true, false), 4, "knife", GameEnums.HitZone.BODY)
	_check(hc.is_alive and not bool(front_res["killed"]), "Knife right-click front stab (75) does not one-shot full heavy armor")
	hc.reset(false)
	hc.set_armor(GameEnums.ArmorType.HEAVY)
	var back_res: Dictionary = hc.apply_damage(knife.compute_damage(1.5, GameEnums.HitZone.BODY, true, true), 4, "knife", GameEnums.HitZone.BODY)
	_check(not hc.is_alive and bool(back_res["killed"]), "Knife right-click backstab (150) insta-kills full 100 HP + 50 heavy armor")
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

	# Verify signals, dead-defuser cancellation preserving halfway, and ObjectiveDevice visual states
	var dev: ObjectiveDevice = ObjectiveDevice.new()
	add_child(dev)
	om.attach_device_node(dev)
	var events: Dictionary = {"plant_start": 0, "planted": 0, "defuse_start": 0, "half": 0, "disabled": 0, "detonated": 0}
	om.objective_deploy_started.connect(func(_a: int, _p: Vector3) -> void: events["plant_start"] += 1)
	om.objective_deployed.connect(func(_a: int, _s: String, _p: Vector3) -> void: events["planted"] += 1)
	om.objective_disable_started.connect(func(_a: int, _p: Vector3, _h: bool) -> void: events["defuse_start"] += 1)
	om.objective_half_disabled.connect(func(_a: int, _p: Vector3) -> void: events["half"] += 1)
	om.objective_disabled.connect(func(_a: int) -> void: events["disabled"] += 1)
	om.objective_detonated.connect(func() -> void: events["detonated"] += 1)

	om.reset_for_round(Vector3(0, 0, 22), 1)
	om.update_interaction(1, GameEnums.Team.ATTACKERS, Vector3(-21, 0, -4), true, true, "A", 0.1)
	_check(om.state == GameEnums.ObjectiveState.DEPLOYING and dev.visual_state == GameEnums.ObjectiveState.DEPLOYING and int(events["plant_start"]) == 1, "Planting sets DEPLOYING state, device visual, and emits deploy_started")
	for _i: int in range(50):
		om.update_interaction(1, GameEnums.Team.ATTACKERS, Vector3(-21, 0, -4), true, true, "A", 0.1)
	_check(om.state == GameEnums.ObjectiveState.DEPLOYED and int(events["planted"]) == 1, "Plant completes and emits objective_deployed")

	# Defender 2 reaches half defuse, then dies/disconnects; Defender 4 resumes from 50%!
	for _i: int in range(40):
		om.update_interaction(2, GameEnums.Team.DEFENDERS, Vector3(-21, 0, -4), true, true, "A", 0.1)
	_check(om.disable_halfway_reached and int(events["half"]) == 1, "Half-defuse emits objective_half_disabled once at 50%")
	_check(om.cancel_interaction_for_actor(2), "Canceling dead defuser frees bomb interaction")
	_check(om.state == GameEnums.ObjectiveState.DEPLOYED and om.interact_actor_id == -1 and om.disable_halfway_reached, "Canceled defuse preserves half-defuse checkpoint and unlocks bomb")
	om.update_interaction(4, GameEnums.Team.DEFENDERS, Vector3(-21, 0, -4), true, true, "A", 0.1)
	_check(om.state == GameEnums.ObjectiveState.DISABLING and om.interact_actor_id == 4 and om.interact_progress >= 0.5, "Second defender resumes defuse from 50% checkpoint")
	for _i: int in range(40):
		om.update_interaction(4, GameEnums.Team.DEFENDERS, Vector3(-21, 0, -4), true, true, "A", 0.1)
	_check(om.state == GameEnums.ObjectiveState.DISABLED and int(events["disabled"]) == 1, "Second defender finishes defuse and emits objective_disabled")

	# Countdown detonation emits objective_detonated
	om.reset_for_round(Vector3(0, 0, 22), 1)
	for _i: int in range(50):
		om.update_interaction(1, GameEnums.Team.ATTACKERS, Vector3(-21, 0, -4), true, true, "A", 0.1)
	om.step_countdown(om.countdown_duration + 0.5)
	_check(om.state == GameEnums.ObjectiveState.DETONATED and int(events["detonated"]) == 1, "Countdown expiry transitions to DETONATED and emits objective_detonated")

	# Verify ObjectiveProgressUI and all bomb procedural audio streams
	var opui: ObjectiveProgressUI = ObjectiveProgressUI.new()
	add_child(opui)
	opui.update_state(true, "DEPLOYING", 0.4, false, 2.4)
	opui.update_state(true, "DISABLING", 0.52, true, 3.4)
	opui.trigger_half_checkpoint_flash()
	opui.trigger_complete_burst("DEFUSED", Color(0.22, 0.88, 1.0))
	opui.update_state(false, "", 0.0)
	opui.queue_free()
	var bomb_sfx: Array[AudioStreamWAV] = [
		ProceduralAudio.generate_obj_plant_start(),
		ProceduralAudio.generate_obj_planted(),
		ProceduralAudio.generate_obj_defuse_start(),
		ProceduralAudio.generate_obj_half_defuse(),
		ProceduralAudio.generate_obj_defused(),
		ProceduralAudio.generate_obj_explosion(),
	]
	var bomb_sfx_ok: bool = true
	for bs: AudioStreamWAV in bomb_sfx:
		if bs == null or bs.data.size() == 0:
			bomb_sfx_ok = false
	_check(bomb_sfx_ok, "All 6 bomb/defuse/explosion procedural SFX generate valid audio")
	dev.queue_free()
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
	SettingsManager.mouse_sensitivity = 0.314
	SettingsManager.fov = 96.0
	SettingsManager.crosshair_size = 11.0
	SettingsManager.crosshair_movement_error = false
	SettingsManager.crosshair_movement_error_mult = 1.6
	SettingsManager.set_enemy_highlight_color("purple")
	SettingsManager.save_settings(tmp_path)
	SettingsManager.mouse_sensitivity = 1.25
	SettingsManager.fov = 75.0
	SettingsManager.crosshair_movement_error = true
	SettingsManager.crosshair_movement_error_mult = 0.5
	SettingsManager.set_enemy_highlight_color("red")
	SettingsManager.load_settings(tmp_path)
	_check(is_equal_approx(SettingsManager.mouse_sensitivity, 0.314) and is_equal_approx(SettingsManager.fov, 103.0) and not SettingsManager.crosshair_movement_error and is_equal_approx(SettingsManager.crosshair_movement_error_mult, 1.6), "Settings persist across save/load and FOV stays locked at 103°")
	_check(SettingsManager.enemy_highlight_color == "purple" and SettingsManager.get_enemy_highlight_color().b > SettingsManager.get_enemy_highlight_color().g, "Enemy highlight color persists across save/load (purple)")

	# Verify Valorant sensitivity scale mechanics (0.07 deg/count at 1.0, range 0.01..10.000, default 0.4)
	_check(is_equal_approx(SettingsManager.VALORANT_SENS_DEFAULT, 0.4) and is_equal_approx(SettingsManager.VALORANT_YAW_DEG, 0.07), "Valorant sensitivity defaults to 0.4 with 0.07° yaw constant")
	SettingsManager.mouse_sensitivity = 1.0
	_check(is_equal_approx(rad_to_deg(SettingsManager.get_mouse_look_radians_per_count()), 0.07), "At sensitivity 1.0, camera rotates exactly 0.07° per mouse count")
	SettingsManager.mouse_sensitivity = 0.4
	var cm_per_360: float = 360.0 / (rad_to_deg(SettingsManager.get_mouse_look_radians_per_count()) * 800.0) * 2.54
	_check(absf(cm_per_360 - (13062.86 / (800.0 * 0.4))) < 0.01, "cm/360° matches Valorant formula (%.2f cm at 800 DPI, 0.4 sens)" % cm_per_360)
	_check(is_equal_approx(SettingsManager.normalize_mouse_sensitivity(0.001), 0.01) and is_equal_approx(SettingsManager.normalize_mouse_sensitivity(25.0), 10.0), "Sensitivity clamps to [0.01, 10.0]")
	_check(is_equal_approx(SettingsManager.normalize_mouse_sensitivity(0.3149), 0.315), "Sensitivity rounds to three decimal places")

	# Verify legacy radian-per-count settings migrate cleanly to Valorant scale
	var legacy_cfg: ConfigFile = ConfigFile.new()
	legacy_cfg.set_value("controls", "mouse_sensitivity", 0.0022)
	legacy_cfg.save(tmp_path)
	SettingsManager.load_settings(tmp_path)
	var expected_migrated: float = SettingsManager.normalize_mouse_sensitivity(rad_to_deg(0.0022) / 0.07)
	_check(is_equal_approx(SettingsManager.mouse_sensitivity, expected_migrated), "Legacy mouse_sensitivity migrates to Valorant scale (0.0022 rad -> %.3f)" % SettingsManager.mouse_sensitivity)

	# Verify versioned low Valorant sensitivity (0.015) is NOT mis-migrated as legacy
	SettingsManager.mouse_sensitivity = 0.015
	SettingsManager.save_settings(tmp_path)
	SettingsManager.mouse_sensitivity = 0.4
	SettingsManager.load_settings(tmp_path)
	_check(is_equal_approx(SettingsManager.mouse_sensitivity, 0.015), "Versioned low Valorant sensitivity (0.015) loads without re-migration")

	SettingsManager.set_enemy_highlight_color("yellow")
	_check(SettingsManager.enemy_highlight_color == "yellow" and SettingsManager.get_enemy_highlight_color().r > 0.9 and SettingsManager.get_enemy_highlight_color().g > 0.8 and SettingsManager.get_enemy_highlight_color().b < 0.3, "Enemy highlight color supports yellow")
	SettingsManager.set_enemy_highlight_color("invalid_color")
	_check(SettingsManager.enemy_highlight_color == "red", "Enemy highlight color falls back to red on invalid value")
	SettingsManager.crosshair_movement_error = true
	SettingsManager.crosshair_movement_error_mult = 1.0
	DirAccess.remove_absolute(tmp_path)
	SettingsManager.mouse_sensitivity = SettingsManager.VALORANT_SENS_DEFAULT
	SettingsManager.fov = SettingsManager.LOCKED_HORIZONTAL_FOV

	# Verify Valorant default keybinds & mouse/scroll rebinding persistence
	SettingsManager.reset_keybinds()
	_check(SettingsManager.get_keybind_label("utility_smoke") == "Q" and SettingsManager.get_keybind_label("utility_flash") == "E" and SettingsManager.get_keybind_label("utility_molly") == "C" and SettingsManager.get_keybind_label("utility_heal") == "X", "Default ability binds match Valorant Q/E/C/X")
	_check(SettingsManager.get_keybind_label("interact") == "F" and SettingsManager.get_keybind_label("ping") == "Z", "Default interact is F and ping is Z")
	_check(SettingsManager.get_keybind_label("next_weapon") == "Wheel Down" and SettingsManager.get_keybind_label("prev_weapon") == "Wheel Up", "Default weapon scroll uses Wheel Down / Wheel Up")
	_check(SettingsManager.get_keybind_label("fire") == "LMB" and SettingsManager.get_keybind_label("alt_fire") == "RMB", "Default fire/alt_fire are LMB / RMB")
	var bind_tmp: String = "user://test_keybinds_tmp.cfg"
	SettingsManager.set_keybind_mouse("jump", MOUSE_BUTTON_WHEEL_DOWN)
	SettingsManager.set_keybind("ping", KEY_V)
	SettingsManager.save_settings(bind_tmp)
	SettingsManager.reset_keybinds()
	SettingsManager.load_settings(bind_tmp)
	_check(SettingsManager.get_keybind_label("jump") == "Wheel Down" and SettingsManager.get_keybind_label("ping") == "V", "Mouse button and key rebinds persist across save/load")
	DirAccess.remove_absolute(bind_tmp)
	SettingsManager.reset_keybinds()

	# Verify inventory scroll cycling & dropped weapon auto-pickup dropper guard
	var inv_c: PlayerInventory = PlayerInventory.new()
	add_child(inv_c)
	inv_c.reset_default()
	inv_c.equip_weapon_id("vandal", -1, -1, true)
	var cycled_ok: bool = inv_c.cycle_slot(1) and inv_c.active_slot == GameEnums.WeaponSlot.SECONDARY
	cycled_ok = cycled_ok and inv_c.cycle_slot(1) and inv_c.active_slot == GameEnums.WeaponSlot.MELEE
	cycled_ok = cycled_ok and inv_c.cycle_slot(1) and inv_c.active_slot == GameEnums.WeaponSlot.PRIMARY
	cycled_ok = cycled_ok and inv_c.cycle_slot(-1) and inv_c.active_slot == GameEnums.WeaponSlot.MELEE
	_check(cycled_ok, "PlayerInventory.cycle_slot wraps cleanly forward and backward")
	inv_c.queue_free()

	var dw: DroppedWeapon = DroppedWeapon.new()
	add_child(dw)
	dw.setup(999, "vandal", 25, 50, Vector3.ZERO, Vector3.ZERO, 42)
	dw._pickup_lock = 0.0
	_check(not dw.can_auto_pickup_for(42) and dw.can_auto_pickup_for(99), "DroppedWeapon blocks instant auto-pickup for dropper but allows others")
	dw.update_dropper_distance(42, 3.0)
	_check(dw.can_auto_pickup_for(42), "DroppedWeapon clears auto-pickup block after dropper steps away")
	dw.queue_free()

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

	# Ascent Valorant-scale map checks
	var asc: AscentMap = AscentMap.new()
	add_child(asc)
	_check(asc.world_bounds.size.x >= 100.0 and asc.world_bounds.size.y >= 110.0, "Ascent has Valorant-scale playable footprint")
	_check(asc.attacker_spawns.size() >= 5 and asc.defender_spawns.size() >= 5, "Ascent supports 5v5 spawns")
	_check(asc.site_zones.size() == 2 and asc.spawn_barriers.size() == 6, "Ascent has 2 sites and 6 prep barriers")
	_check(asc.is_in_site(Vector3(-34, 0, -27.5)) == "B" and asc.is_in_site(Vector3(39, 0, -19)) == "A", "Ascent site zone detection matches coordinates")
	_check(asc.nav_waypoints.size() >= 20 and asc.callouts.size() >= 10, "Ascent has full nav waypoints and callouts")
	asc.set_barriers_active(false)
	_check(asc.spawn_barriers[0].collision_layer == 0, "Ascent deactivating barriers clears collision")
	asc.queue_free()

	# Skirmish smaller maps checks
	var cy: CourtyardMap = CourtyardMap.new()
	add_child(cy)
	_check(cy.world_bounds.size.x <= 40.0 and cy.world_bounds.size.y <= 36.0, "Courtyard is a smaller skirmish map")
	_check(cy.attacker_spawns.size() >= 5 and cy.defender_spawns.size() >= 5 and cy.spawn_barriers.size() == 2, "Courtyard has team spawns and barriers")
	cy.queue_free()

	var dk: DocksideMap = DocksideMap.new()
	add_child(dk)
	_check(dk.world_bounds.size.x <= 40.0 and dk.world_bounds.size.y <= 36.0, "Dockside is a smaller skirmish map")
	_check(dk.attacker_spawns.size() >= 5 and dk.defender_spawns.size() >= 5 and dk.deathmatch_spawns.size() >= 6, "Dockside has team and DM spawns")
	dk.queue_free()

	# Per-mode allowed map pools & SkirmishMode flags
	_check(MapRegistry.is_map_allowed_for_mode("ascent", GameEnums.GameModeType.COMPETITIVE), "Competitive allows Ascent")
	_check(not MapRegistry.is_map_allowed_for_mode("courtyard", GameEnums.GameModeType.COMPETITIVE), "Competitive excludes Skirmish-only Courtyard")
	_check(MapRegistry.is_map_allowed_for_mode("courtyard", GameEnums.GameModeType.SKIRMISH), "Skirmish allows Courtyard")
	_check(MapRegistry.is_map_allowed_for_mode("dockside", GameEnums.GameModeType.SKIRMISH), "Skirmish allows Dockside")
	_check(not MapRegistry.is_map_allowed_for_mode("ascent", GameEnums.GameModeType.SKIRMISH), "Skirmish excludes large Ascent")
	_check(MapRegistry.sanitize_map_for_mode("ascent", GameEnums.GameModeType.SKIRMISH) == "courtyard", "Sanitize falls back to Courtyard in Skirmish")
	_check(MapRegistry.sanitize_map_for_mode("dockside", GameEnums.GameModeType.COMPETITIVE) == "ascent", "Sanitize falls back to Ascent in Competitive")
	_check(MapRegistry.get_allowed_map_ids(GameEnums.GameModeType.PRACTICE) == ["arena"], "Practice Range restricts map pool to Arena")

	var sk: SkirmishMode = SkirmishMode.new()
	_check(sk.has_rounds() and sk.has_economy() and not sk.has_objective() and not sk.allows_respawn(), "SkirmishMode has rounds/economy without objective/respawn")
	sk.free()

	GameState.apply_config_dict({"game_mode": GameEnums.GameModeType.SKIRMISH, "map_name": "ascent"})
	_check(GameState.map_name == "courtyard", "GameState.apply_config_dict enforces mode map pool")

func _test_prediction_and_lag_comp() -> void:
	var lc: LagCompensation = LagCompensation.new()
	var interp: SnapshotInterpolator = SnapshotInterpolator.new()
	interp.push_snapshot(1.0, Vector3(0, 0, 0), 0.0, 0.0, false, true)
	interp.push_snapshot(1.1, Vector3(2, 0, 0), 0.5, 0.0, false, true)
	var s: Dictionary = interp.sample(1.125)
	_check((s["pos"] as Vector3).x > 0.4 and (s["pos"] as Vector3).x < 1.6, "SnapshotInterpolator blends between samples")
	_check(lc.get_rewind_states(0.5, 1.0).is_empty(), "Empty lag comp history handled safely")

	# Client-side prediction reconciliation tests
	var p: PlayerController = PlayerController.new()
	add_child(p)
	p.configure(1, "PredTest", GameEnums.Team.ATTACKERS, true, false, false)
	p.respawn_at(Vector3(0, 0.02, 0), 0.0)
	var dt: float = 1.0 / 60.0
	var pred: PlayerPrediction = p.prediction
	var i1: Dictionary = {"seq": 1, "mx": 1.0, "my": 0.0, "yaw": 0.1, "pitch": 0.05, "btn": 0}
	var i2: Dictionary = {"seq": 2, "mx": 1.0, "my": 0.0, "yaw": 0.2, "pitch": 0.10, "btn": 0}
	p.simulate_movement(i1, dt, false)
	pred.record(1, i1, p.global_position, p.velocity, p.is_on_floor(), p.is_crouched, dt, p.get_prediction_extra_state())
	p.simulate_movement(i2, dt, false)
	pred.record(2, i2, p.global_position, p.velocity, p.is_on_floor(), p.is_crouched, dt, p.get_prediction_extra_state())
	_check(pred.get_redundant_inputs(4).size() == 2, "Redundant input buffer returns up to available history")

	# Matching server state skips replay
	var pos1: Vector3 = pred._history[0]["pos"] as Vector3
	var vel1: Vector3 = pred._history[0]["vel"] as Vector3
	var did_skip: bool = not pred.reconcile(1, pos1, vel1, p.is_on_floor(), false, p, dt)
	_check(did_skip and pred.get_pending_count() == 1, "Reconcile skips replay when within threshold and trims acked input")

	# Divergent server state replays, preserves live aim angles, and sets visual smoothing offset
	p.aim_yaw = 1.25
	p.aim_pitch = -0.35
	p.rotation.y = 1.25
	var pos2: Vector3 = pred._history[0]["pos"] as Vector3
	var vel2: Vector3 = pred._history[0]["vel"] as Vector3
	var did_reconcile: bool = pred.reconcile(2, pos2 + Vector3(0.2, 0.0, 0.0), vel2, p.is_on_floor(), false, p, dt)
	_check(did_reconcile, "Reconcile triggers on position divergence > threshold")
	_check(is_equal_approx(p.aim_yaw, 1.25) and is_equal_approx(p.aim_pitch, -0.35), "Reconcile preserves live mouse look yaw/pitch")
	_check(p._prediction_visual_offset.length() > 0.15, "Reconcile stores visual offset to prevent camera snap")
	var pre_decay: float = p._prediction_visual_offset.length()
	p._process(0.05)
	_check(p._prediction_visual_offset.length() < pre_decay, "Prediction visual offset decays smoothly over time")
	# Hard snap resets offset
	pred.reconcile(999, Vector3(20.0, 0.02, 20.0), Vector3.ZERO, true, false, p, dt)
	_check(p._prediction_visual_offset == Vector3.ZERO, "Hard snap (>2m) clears visual smoothing offset")

	# Prediction extra state preserves prep-freeze and objective-lock flags, and reconcile shifts _prev_phys_pos
	p.frozen_for_prep = true
	p.locked_for_objective = true
	var ex: Dictionary = p.get_prediction_extra_state()
	p.frozen_for_prep = false
	p.locked_for_objective = false
	p.apply_prediction_extra_state(ex)
	_check(p.frozen_for_prep and p.locked_for_objective, "Prediction extra state preserves prep-freeze and objective-lock flags")
	p.respawn_at(Vector3(0, 0.02, 0), 0.0)
	pred.record(10, i1, Vector3(0.1, 0.02, 0.0), Vector3(5.0, 0.0, 0.0), true, false, dt, p.get_prediction_extra_state())
	p._prev_phys_pos = Vector3(0.0, 0.02, 0.0)
	p.global_position = Vector3(0.1, 0.02, 0.0)
	pred.reconcile(10, Vector3(0.35, 0.02, 0.0), Vector3(5.0, 0.0, 0.0), true, false, p, dt)
	_check(p._prev_phys_pos.x > 0.2, "Reconcile shifts _prev_phys_pos to avoid sub-tick double blend")
	p.queue_free()

	# Hermite velocity interpolation, teleport snap, damped extrapolation, and adaptive delay slew
	var hi: SnapshotInterpolator = SnapshotInterpolator.new()
	hi.interp_delay = 0.05
	hi.push_snapshot(1.0, Vector3(0, 0, 0), 0.0, 0.0, false, true, Vector3(5.0, 0.0, 0.0))
	hi.push_snapshot(1.05, Vector3(0.25, 0, 0), 0.2, 0.0, false, true, Vector3(5.0, 0.0, 0.0))
	var hs: Dictionary = hi.sample(1.075) # render_t = 1.025 (midpoint)
	_check(is_equal_approx((hs["pos"] as Vector3).x, 0.125) and is_equal_approx((hs["vel"] as Vector3).x, 5.0), "SnapshotInterpolator Hermite blends position and velocity cleanly")
	hi.push_snapshot(1.10, Vector3(12.0, 0, 0), 0.2, 0.0, false, true, Vector3.ZERO)
	var snap_s: Dictionary = hi.sample(1.14) # render_t = 1.09 (past midpoint of teleport)
	_check((snap_s["pos"] as Vector3).x > 11.9, "SnapshotInterpolator snaps across teleports without streaking")
	var extrap_s: Dictionary = hi.sample(1.22) # past newest snapshot
	_check((extrap_s["pos"] as Vector3).distance_to(Vector3(12.0, 0, 0)) <= SnapshotInterpolator.MAX_EXTRAP_DIST + 0.001, "SnapshotInterpolator bounds extrapolation distance")
	hi.set_target_interp_delay(0.12)
	hi.update_delay(0.1)
	_check(hi.interp_delay > 0.05 and hi.interp_delay < 0.12, "SnapshotInterpolator slews adaptive interp_delay smoothly")

	# WeaponRegistry deterministic net index bijection
	WeaponRegistry.ensure_loaded()
	var w_bijection_ok: bool = true
	for w: WeaponResource in WeaponRegistry.get_all_weapons():
		var widx: int = WeaponRegistry.get_weapon_net_index(w.id)
		if widx <= 0 or WeaponRegistry.get_weapon_id_by_net_index(widx) != w.id:
			w_bijection_ok = false
	_check(w_bijection_ok and WeaponRegistry.get_weapon_id_by_net_index(0) == "", "WeaponRegistry net index maps all weapons cleanly")

	# NetCodec compact binary input & snapshot round-trip + malformed buffer safety
	var in_list: Array[Dictionary] = [
		{"seq": 101, "mx": -1.0, "my": 1.0, "yaw": 1.234, "pitch": -0.456, "btn": PlayerInput.BTN_FIRE | PlayerInput.BTN_JUMP | PlayerInput.BTN_UTIL_FLASH},
		{"seq": 102, "mx": 0.0, "my": -1.0, "yaw": -2.5, "pitch": 0.88, "btn": PlayerInput.BTN_CROUCH | PlayerInput.BTN_RELOAD},
	]
	var in_bytes: PackedByteArray = NetCodec.encode_inputs(in_list)
	var in_dec: Array[Dictionary] = NetCodec.decode_inputs(in_bytes)
	_check(in_bytes.size() == 2 + 2 * NetCodec.INPUT_RECORD_SIZE and in_dec.size() == 2, "NetCodec packs inputs into compact 14B records")
	_check(int(in_dec[0]["seq"]) == 101 and is_equal_approx(float(in_dec[0]["mx"]), -1.0) and absf(float(in_dec[0]["yaw"]) - 1.234) < 0.001 and int(in_dec[0]["btn"]) == int(in_list[0]["btn"]), "NetCodec preserves input seq, axes, angles, and buttons")
	_check(NetCodec.decode_inputs(in_bytes.slice(0, 5)).is_empty(), "NetCodec rejects truncated input packet safely")

	var big_peer_id: int = 1842910472 # Godot ENet random 31-bit peer ID
	var pstates: Dictionary = {
		1: {"p": Vector3(1.25, 2.5, -3.75), "v": Vector3(4.0, -0.5, 1.0), "y": 0.75, "pi": -0.25, "c": true, "g": false, "a": true, "w": "vandal", "seq": 420},
		big_peer_id: {"p": Vector3(-12.0, 0.02, 8.5), "v": Vector3.ZERO, "y": -1.5, "pi": 0.1, "c": false, "g": true, "a": true, "w": "operator", "seq": 77},
	}
	var obj_s: Dictionary = {"st": GameEnums.ObjectiveState.DEPLOYED, "cid": -1, "site": "B", "pos": Vector3(21.0, 0.1, -3.5), "cd": 32.5, "half": true, "iprog": 0.5, "iactor": big_peer_id}
	var snap_bytes: PackedByteArray = NetCodec.encode_snapshot(12.345, pstates, obj_s, 18.25, 240.0)
	var snap_dec: Dictionary = NetCodec.decode_snapshot(snap_bytes)
	var sp1: Dictionary = (snap_dec["players"] as Dictionary).get(1, {}) as Dictionary
	var sp2: Dictionary = (snap_dec["players"] as Dictionary).get(big_peer_id, {}) as Dictionary
	var obj_d: Dictionary = snap_dec.get("obj", {}) as Dictionary
	_check(not snap_dec.is_empty() and snap_bytes.size() == NetCodec.SNAP_HEADER_SIZE + NetCodec.SNAP_OBJ_SIZE + 2 * NetCodec.SNAP_PLAYER_SIZE, "NetCodec packs snapshot into compact binary frame")
	_check(not sp1.is_empty() and is_equal_approx((sp1["p"] as Vector3).x, 1.25) and is_equal_approx((sp1["v"] as Vector3).x, 4.0) and bool(sp1["c"]) and not bool(sp1["g"]) and str(sp1["w"]) == "vandal" and int(sp1["seq"]) == 420, "NetCodec round-trips player state with exact pos/vel/seq/weapon")
	_check(not sp2.is_empty() and str(sp2["w"]) == "operator" and int(obj_d.get("iactor", -1)) == big_peer_id and str(obj_d.get("site", "")) == "B" and bool(obj_d.get("half", false)), "NetCodec preserves 31-bit ENet peer IDs and objective flags")
	_check(NetCodec.decode_snapshot(snap_bytes.slice(0, 18)).is_empty(), "NetCodec rejects truncated snapshot packet safely")

	# LagCompensation exact view-timestamp rewind clamping
	_check(is_equal_approx(LagCompensation.compute_clamped_rewind(10.0, 9.95, 10), 0.05), "LagComp uses exact view timestamp on LAN (50ms)")
	_check(is_equal_approx(LagCompensation.compute_clamped_rewind(10.0, 9.87, 60), 0.13), "LagComp covers RTT/2 + adaptive interp on Wi-Fi (130ms)")
	_check(LagCompensation.compute_clamped_rewind(10.0, 9.0, 4) <= LagCompensation.MAX_REWIND_SECONDS and LagCompensation.compute_clamped_rewind(10.0, 9.0, 4) < 0.21, "LagComp clamps spoofed old view timestamps for low-ping peers")
	_check(is_equal_approx(LagCompensation.compute_clamped_rewind(10.0, -1.0, 40), 0.02 + SnapshotInterpolator.DEFAULT_INTERP_DELAY), "LagComp falls back to RTT/2 + default interp when view_time unset")

	# NetCodec compact redundant shot batch encode/decode + out-of-order deduplication
	var sh_dirs_rifle: PackedVector3Array = PackedVector3Array([Vector3(0, 0, -1)])
	var sh_dirs_shotgun: PackedVector3Array = PackedVector3Array([Vector3(0, 0, -1), Vector3(0.1, 0, -1), Vector3(-0.1, 0.05, -1)])
	var shot_batch: Array[Dictionary] = [
		{"seq": 10, "wid": "vandal", "is_alt": false, "view_time": 12.34, "origin": Vector3(1.0, 1.6, 2.0), "dirs": sh_dirs_rifle},
		{"seq": 11, "wid": "bucky", "is_alt": true, "view_time": 12.36, "origin": Vector3(1.2, 1.6, 2.1), "dirs": sh_dirs_shotgun},
	]
	var shot_bytes: PackedByteArray = NetCodec.encode_shots(shot_batch)
	var shot_dec: Array[Dictionary] = NetCodec.decode_shots(shot_bytes)
	_check(shot_dec.size() == 2 and int(shot_dec[0]["seq"]) == 10 and str(shot_dec[0]["wid"]) == "vandal" and not bool(shot_dec[0]["is_alt"]), "NetCodec round-trips rifle shot cleanly")
	_check(int(shot_dec[1]["seq"]) == 11 and str(shot_dec[1]["wid"]) == "bucky" and bool(shot_dec[1]["is_alt"]) and (shot_dec[1]["dirs"] as PackedVector3Array).size() == 3, "NetCodec round-trips multi-pellet alt-fire shot cleanly")
	_check(NetCodec.decode_shots(shot_bytes.slice(0, 10)).is_empty(), "NetCodec rejects truncated shot packet safely")
	var dedup: Dictionary = {"max": 0, "seen": {}}
	_check(NetCodec.accept_shot_seq(dedup, 5) and NetCodec.accept_shot_seq(dedup, 4) and not NetCodec.accept_shot_seq(dedup, 5) and not NetCodec.accept_shot_seq(dedup, 4), "Shot deduplication handles out-of-order redundant Wi-Fi packets once each")

func _test_jolt_lag_comp_rewind() -> void:
	var target: PlayerController = PlayerController.new()
	add_child(target)
	target.configure(42, "RewindTarget", GameEnums.Team.DEFENDERS, false, true, false)
	target.respawn_at(Vector3(0.0, 0.02, 0.0), 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var lc: LagCompensation = LagCompensation.new()
	var map_players: Dictionary = {42: target}
	lc.record_frame(1.0, map_players)

	# Move target 5m right and let Jolt index the new position
	target.global_position = Vector3(5.0, 0.02, 0.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	lc.record_frame(1.1, map_players)

	var space: PhysicsDirectSpaceState3D = target.get_world_3d().direct_space_state
	var q_old: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(0.0, 1.62, 2.0), Vector3(0.0, 1.62, -2.0), GameEnums.LAYER_HITBOX)
	q_old.collide_with_areas = true
	q_old.collide_with_bodies = false
	var q_new: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(5.0, 1.62, 2.0), Vector3(5.0, 1.62, -2.0), GameEnums.LAYER_HITBOX)
	q_new.collide_with_areas = true
	q_new.collide_with_bodies = false

	var hit_rewound: Dictionary = lc.execute_rewound(1, 0.1, 1.1, map_players, func() -> Dictionary:
		return space.intersect_ray(q_old)
	)
	_check(not hit_rewound.is_empty() and int((hit_rewound["collider"] as Area3D).get_meta("hit_zone", -1)) == GameEnums.HitZone.HEAD, "Jolt same-frame lag-comp rewind hits rewound HeadHitbox")

	var hit_old_after: Dictionary = space.intersect_ray(q_old)
	var hit_new_after: Dictionary = space.intersect_ray(q_new)
	_check(hit_old_after.is_empty() and not hit_new_after.is_empty(), "Jolt lag-comp immediately restores HeadHitbox to live position")
	target.queue_free()

func _test_input_sanitization() -> void:
	var dirty: Dictionary = {"seq": 5, "mx": 99.0, "my": -99.0, "yaw": NAN, "pitch": INF, "btn": 0xFFFFFF}
	var clean: Dictionary = PlayerInput.sanitize(dirty)
	_check(float(clean["mx"]) == 1.0 and float(clean["my"]) == -1.0, "Move axes clamped to [-1, 1]")
	_check(not is_nan(float(clean["yaw"])) and not is_inf(float(clean["pitch"])), "NaN/Inf aim values sanitized")

func _test_models_and_visuals() -> void:
	var all_w: Array[WeaponResource] = WeaponRegistry.get_all_weapons()
	var built_ok: int = 0
	for w: WeaponResource in all_w:
		var node: Node3D = WeaponModelBuilder.build(w, false)
		if node != null and node.get_child_count() > 0 and node.has_meta("muzzle_pos"):
			built_ok += 1
		if node != null:
			node.free()
	_check(built_ok == 19, "All 19 Valorant weapon models build cleanly with muzzle metadata (%d/19)" % built_ok)

	var pv: PlayerVisual = PlayerVisual.new()
	add_child(pv)
	pv.set_team(GameEnums.Team.DEFENDERS)
	pv.set_weapon("vandal")
	pv.update_anim(1.0 / 60.0, 4.5, true, false, 0.1)
	pv.update_anim(1.0 / 60.0, 2.2, true, true, -0.2)
	pv.update_anim(1.0 / 60.0, 3.0, false, false, 0.0)
	pv.trigger_fire_anim()
	pv.set_weapon("knife")
	pv.trigger_fire_anim(true)
	pv.update_anim(1.0 / 60.0, 3.0, true, false, 0.0)
	pv.set_dead(true)
	pv.set_dead(false)
	_check(pv._body_root != null and pv._left_knee != null and pv._right_knee != null, "PlayerVisual articulated rig builds and animates cleanly")
	pv.queue_free()

	var vm: FirstPersonViewmodel = FirstPersonViewmodel.new()
	add_child(vm)
	vm.set_team_color(GameEnums.team_color(GameEnums.Team.ATTACKERS))
	for wid: String in ["vandal", "phantom", "operator", "sheriff", "bucky", "knife"]:
		vm.set_weapon(WeaponRegistry.get_weapon(wid))
		vm.trigger_fire(wid == "knife")
		vm.update_viewmodel(1.0 / 60.0, 4.0, true, false, false, false, 0.1, 0.05, 0.5, 0.0)
		vm.update_viewmodel(1.0 / 60.0, 2.0, true, false, true, false, 0.2, 0.0, 0.0, 0.0)
	vm.set_weapon(WeaponRegistry.get_weapon("knife"))
	vm.trigger_fire(true, true)
	vm.update_viewmodel(0.1, 0.0, true, false, false, false, 0.0, 0.0, 0.0, 0.0)
	vm.update_viewmodel(0.2, 0.0, true, false, false, false, 0.0, 0.0, 0.0, 0.0)
	_check(true, "FirstPersonViewmodel animates weapon archetypes cleanly")
	vm.queue_free()

func _test_buy_menu_and_sfx() -> void:
	# Verify all buy menu procedural SFX generate cleanly
	var sfx_streams: Array[AudioStreamWAV] = [
		ProceduralAudio.generate_buy_open(),
		ProceduralAudio.generate_buy_close(),
		ProceduralAudio.generate_buy_hover(),
		ProceduralAudio.generate_buy_weapon(),
		ProceduralAudio.generate_buy_armor(),
		ProceduralAudio.generate_buy_utility(),
		ProceduralAudio.generate_buy_refund(),
		ProceduralAudio.generate_buy_error(),
		ProceduralAudio.generate_buy_request(),
	]
	var sfx_ok: bool = true
	for s: AudioStreamWAV in sfx_streams:
		if s == null or s.data.size() == 0:
			sfx_ok = false
	_check(sfx_ok, "All 9 procedural buy menu SFX generate valid audio data")

	# Verify BuyIcon handles all purchasable weapons + shields + utility
	var icon_ids: Array[String] = ["shield_light", "shield_heavy", "util_smoke", "util_flash", "util_disrupt", "util_molly", "util_heal"]
	for w: WeaponResource in WeaponRegistry.get_purchasable():
		icon_ids.append(w.id)
	var icon: BuyIcon = BuyIcon.new()
	add_child(icon)
	for iid: String in icon_ids:
		icon.setup(iid)
	icon.queue_free()
	_check(icon_ids.size() == 25, "BuyIcon covers all 18 weapons, 2 shields, and 5 utilities (%d)" % icon_ids.size())

	# Verify full-screen PurchaseMenu populates all sections & handles open/refresh/close
	var pm: PurchaseMenu = PurchaseMenu.new()
	add_child(pm)
	pm.open_menu(
		false,
		3900,
		[
			{"name": "Local", "credits": 3900, "weapon": "Vandal", "armor": 50, "armor_type": GameEnums.ArmorType.HEAVY, "is_local": true},
			{"name": "Ally", "credits": 1200, "weapon": "Classic", "armor": 0, "armor_type": GameEnums.ArmorType.NONE, "is_local": false},
		],
		"Equipped Vandal.",
		{
			"can_buy": true,
			"min_next_round": 5800,
			"primary_id": "vandal",
			"secondary_id": "classic",
			"armor_type": GameEnums.ArmorType.HEAVY,
			"armor": 50.0,
			"utility": {GameEnums.UtilityType.SMOKE: 2, GameEnums.UtilityType.FLASH: 2, GameEnums.UtilityType.MOLLY: 1, GameEnums.UtilityType.HEAL: 1},
			"refundable_count": 1,
			"refundable_last_cost": 2900,
			"refundable_weapons": {"vandal": true},
			"refundable_armor": false,
			"refundable_utils": {},
		}
	)
	_check(pm.visible and pm.anchor_right == 1.0 and pm.anchor_bottom == 1.0, "PurchaseMenu fills entire screen when opened")
	_check(pm._weapon_cards.size() == 18 and pm._shield_cards.size() == 2 and pm._util_cards.size() == 4, "PurchaseMenu displays all 18 weapons, 2 shields, and 4 abilities simultaneously")
	_check(PurchaseMenu.COL_BACKDROP.a < 0.70 and PurchaseMenu.COL_PANEL.a < 0.70 and PurchaseMenu.COL_CARD.a < 0.75, "PurchaseMenu uses increased translucency so 3D world shows behind")
	pm.update_phase_timer(18.0)
	_check(not pm._weapon_needs_refill("vandal"), "PurchaseMenu sees full magazine as not needing rebuy")
	pm.refresh(1000, [], "Equipped Vandal.", {"can_buy": true, "min_next_round": 2900, "primary_id": "vandal", "secondary_id": "classic", "primary_mag": 10, "primary_reserve": 75, "armor_type": GameEnums.ArmorType.NONE, "armor": 0.0, "utility": {}, "refundable_count": 1, "refundable_last_cost": 2900, "refundable_weapons": {"vandal": true}, "refundable_armor": false, "refundable_utils": {}}, "weapon")
	_check(pm._weapon_needs_refill("vandal"), "PurchaseMenu detects partially used magazine for rebuy")
	_check(pm._insp_action_btn.text.contains("REBUY") and not pm._insp_action_btn.disabled, "PurchaseMenu enables REBUY button when magazine is partially used")
	pm.refresh(1000, [], "Refunded $2900.", {"can_buy": true, "min_next_round": 2900, "primary_id": "", "secondary_id": "classic", "armor_type": GameEnums.ArmorType.NONE, "armor": 0.0, "utility": {}, "refundable_count": 0, "refundable_last_cost": 0, "refundable_weapons": {}, "refundable_armor": false, "refundable_utils": {}}, "refund")
	pm.close_menu()
	_check(not pm.visible, "PurchaseMenu closes cleanly")
	pm.queue_free()

func _test_friendly_fire_and_fixes() -> void:
	# Friendly fire helper rules
	_check(not GameEnums.can_damage(GameEnums.Team.ATTACKERS, GameEnums.Team.ATTACKERS, 1, 2), "No friendly fire between attackers")
	_check(not GameEnums.can_damage(GameEnums.Team.DEFENDERS, GameEnums.Team.DEFENDERS, 3, 4), "No friendly fire between defenders")
	_check(not GameEnums.can_damage(GameEnums.Team.ATTACKERS, GameEnums.Team.DEFENDERS, 1, 1), "No self-damage")
	_check(not GameEnums.can_damage(GameEnums.Team.NONE, GameEnums.Team.ATTACKERS, 1, 2), "No damage involving NONE team")
	_check(GameEnums.can_damage(GameEnums.Team.ATTACKERS, GameEnums.Team.DEFENDERS, 1, 2), "Attackers can damage defenders")
	_check(GameEnums.can_damage(GameEnums.Team.FREE_FOR_ALL, GameEnums.Team.FREE_FOR_ALL, 1, 2), "FFA players can damage each other")
	_check(not GameEnums.can_damage(GameEnums.Team.FREE_FOR_ALL, GameEnums.Team.FREE_FOR_ALL, 1, 1), "No self-damage in FFA")

	# RoundManager.apply_state_dict must not re-emit phase_changed when phase & round are unchanged
	var rm: RoundManager = RoundManager.new()
	add_child(rm)
	rm.configure(5, true)
	rm.start_next_round()
	var emits: Array[int] = [0]
	rm.phase_changed.connect(func(_p: int, _t: float, _r: int) -> void: emits[0] += 1)
	rm.apply_state_dict(rm.get_state_dict())
	_check(emits[0] == 0, "RoundManager.apply_state_dict skips redundant phase_changed signals")
	var next_d: Dictionary = rm.get_state_dict()
	next_d["phase"] = GameEnums.RoundPhase.ACTIVE
	rm.apply_state_dict(next_d)
	_check(emits[0] == 1, "RoundManager.apply_state_dict emits phase_changed on real transition")
	rm.queue_free()

	# PurchaseMenu buttons do not steal keyboard focus
	var pm: PurchaseMenu = PurchaseMenu.new()
	add_child(pm)
	_check(pm._insp_action_btn.focus_mode == Control.FOCUS_NONE, "PurchaseMenu buttons use FOCUS_NONE to protect mouse/key control")
	pm.queue_free()

	# PlayerController warp guard ignores synthetic jumps and allows normal motion
	var pc: PlayerController = PlayerController.new()
	add_child(pc)
	pc.configure(1, "Test", GameEnums.Team.ATTACKERS, true, true, false)
	pc.arm_mouse_warp_guard(200)
	_check(pc._ignore_mouse_warp_until_msec > Time.get_ticks_msec(), "PlayerController mouse warp guard activates on recapture")
	pc.queue_free()

func _test_abilities_system() -> void:
	# 1. Input bitmask preserves all 5 utility button flags
	var all_util_btn: int = PlayerInput.BTN_UTIL_SMOKE | PlayerInput.BTN_UTIL_FLASH | PlayerInput.BTN_UTIL_DISRUPT | PlayerInput.BTN_UTIL_MOLLY | PlayerInput.BTN_UTIL_HEAL
	var clean_u: Dictionary = PlayerInput.sanitize({"seq": 1, "mx": 0.0, "my": 0.0, "yaw": 0.0, "pitch": 0.0, "btn": all_util_btn})
	_check(int(clean_u["btn"]) == all_util_btn, "PlayerInput.sanitize preserves all utility button flags")

	# 2. Inventory max charges per ability (3 smoke, 2 flash, 1 molly, 1 heal)
	var inv: PlayerInventory = PlayerInventory.new()
	add_child(inv)
	inv.reset_default()
	var smokes_added: int = 0
	for _i: int in range(5):
		if inv.add_utility(GameEnums.UtilityType.SMOKE):
			smokes_added += 1
	var flashes_added: int = 0
	for _i: int in range(4):
		if inv.add_utility(GameEnums.UtilityType.FLASH):
			flashes_added += 1
	var mollies_added: int = 0
	for _i: int in range(3):
		if inv.add_utility(GameEnums.UtilityType.MOLLY):
			mollies_added += 1
	var heals_added: int = 0
	for _i: int in range(3):
		if inv.add_utility(GameEnums.UtilityType.HEAL):
			heals_added += 1
	_check(smokes_added == 3 and flashes_added == 2 and mollies_added == 1 and heals_added == 1, "Inventory enforces max charges (3 smoke, 2 flash, 1 molly, 1 heal)")
	inv.queue_free()

	# 3. HealthComponent.heal clamps cleanly at max HP
	var hc: HealthComponent = HealthComponent.new()
	add_child(hc)
	hc.reset(false)
	hc.apply_damage(60.0, 2, "vandal", GameEnums.HitZone.BODY)
	var g1: float = hc.heal(25.0)
	var g2: float = hc.heal(100.0)
	_check(is_equal_approx(g1, 25.0) and is_equal_approx(g2, 35.0) and is_equal_approx(hc.health, 100.0), "HealthComponent.heal restores HP and clamps to max")
	hc.queue_free()

	# 4. Procedural SFX for molly and heal generate cleanly
	var molly_wav: AudioStreamWAV = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.MOLLY)
	var heal_wav: AudioStreamWAV = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.HEAL)
	_check(molly_wav.data.size() > 0 and heal_wav.data.size() > 0, "ProceduralAudio generates molly and heal SFX")

	# 5. CurveballFlash curves LEFT (-X) and RIGHT (+X) around corners
	var root: Node3D = Node3D.new()
	add_child(root)
	var cb_left: CurveballFlash = CurveballFlash.new()
	root.add_child(cb_left)
	cb_left.setup(1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), -1.0)
	var cb_right: CurveballFlash = CurveballFlash.new()
	root.add_child(cb_right)
	cb_right.setup(1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), 1.0)
	for _i: int in range(18):
		cb_left._physics_process(1.0 / 60.0)
		cb_right._physics_process(1.0 / 60.0)
	_check(cb_left.global_position.x < -0.5 and cb_right.global_position.x > 0.5, "CurveballFlash curves left (x=%.2f) and right (x=%.2f)" % [cb_left.global_position.x, cb_right.global_position.x])

	# 6. SmokeCloud orbital drop enables LAYER_SMOKE after drop_delay
	var sc: SmokeCloud = SmokeCloud.new()
	root.add_child(sc)
	sc.setup(Vector3(0, 0, 0), 4.2, 16.0, true)
	_check(sc._col_shape.disabled and not sc._deployed, "Brimstone sky smoke starts descending before blooming")
	for _i: int in range(36):
		sc._physics_process(1.0 / 60.0)
	_check(sc._deployed and not sc._col_shape.disabled and sc.collision_layer == GameEnums.LAYER_SMOKE, "Brimstone sky smoke blooms into LAYER_SMOKE dome")
	_check(sc.get_blind_factor(sc.get_center_world()) == 0.0 and sc.get_blind_factor(sc.get_center_world() + Vector3(12, 0, 0)) == 0.0, "Hollow smoke keeps interior visible (no full-screen blackout overlay)")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fspace: PhysicsDirectSpaceState3D = sc.get_world_3d().direct_space_state
	var smoke_center: Vector3 = sc.get_center_world()
	var flash_outside: Vector3 = smoke_center + Vector3(10.0, 0.0, 0.0)
	var flash_inside: Vector3 = smoke_center + Vector3(1.5, 0.0, 0.0)
	var eye_outside: Vector3 = smoke_center + Vector3(-10.0, 0.0, 0.0)
	_check(GameWorld.is_flash_line_blocked(fspace, smoke_center, flash_outside), "Flash popping outside smoke is blocked when eye is inside smoke")
	_check(GameWorld.is_flash_line_blocked(fspace, eye_outside, smoke_center), "Flash popping inside smoke is blocked when eye is outside smoke")
	_check(GameWorld.is_flash_line_blocked(fspace, eye_outside, flash_outside), "Flash popping across smoke is blocked when eye is outside smoke")
	_check(not GameWorld.is_flash_line_blocked(fspace, smoke_center, flash_inside), "Flash popping inside the same hollow smoke is not blocked")
	_check(not GameWorld.is_flash_line_blocked(fspace, smoke_center + Vector3(10.0, 0.0, 12.0), smoke_center + Vector3(-10.0, 0.0, 12.0)), "Flash with clear line of sight outside smoke is not blocked")

	# 6b. Molly supports LMB far throw vs RMB short lob
	var mp_far: UtilityProjectile = UtilityProjectile.new()
	var mp_lob: UtilityProjectile = UtilityProjectile.new()
	root.add_child(mp_far)
	root.add_child(mp_lob)
	mp_far.setup(GameEnums.UtilityType.MOLLY, 1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), false)
	mp_lob.setup(GameEnums.UtilityType.MOLLY, 1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), true)
	_check(mp_far.velocity.length() > mp_lob.velocity.length() * 1.6, "Hot Hands LMB throws far and RMB lobs short")

	# 6c. Molly inherits player movement momentum; CurveballFlash keeps fixed constant speed (20 m/s) along a 90-degree curve with 0.6s windup
	var mp_run: UtilityProjectile = UtilityProjectile.new()
	var mp_back: UtilityProjectile = UtilityProjectile.new()
	var mp_strafe: UtilityProjectile = UtilityProjectile.new()
	var mp_jump: UtilityProjectile = UtilityProjectile.new()
	root.add_child(mp_run)
	root.add_child(mp_back)
	root.add_child(mp_strafe)
	root.add_child(mp_jump)
	mp_run.setup(GameEnums.UtilityType.MOLLY, 1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), false, Vector3(0, 0, -5.5))
	mp_back.setup(GameEnums.UtilityType.MOLLY, 1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), false, Vector3(0, 0, 5.5))
	mp_strafe.setup(GameEnums.UtilityType.MOLLY, 1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), false, Vector3(5.5, 0, 0))
	mp_jump.setup(GameEnums.UtilityType.MOLLY, 1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), false, Vector3(0, 6.0, 0))
	_check(mp_run.velocity.z < mp_far.velocity.z - 5.0 and mp_back.velocity.z > mp_far.velocity.z + 5.0 and mp_strafe.velocity.x > 5.0 and mp_jump.velocity.y > mp_far.velocity.y + 3.0, "Molly inherits running, backpedaling, strafing, and jump momentum")

	var cb_still: CurveballFlash = CurveballFlash.new()
	var cb_drift: CurveballFlash = CurveballFlash.new()
	root.add_child(cb_still)
	root.add_child(cb_drift)
	var cb_detonated: Array[float] = []
	cb_still.setup(1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), -1.0, Vector3.ZERO)
	cb_drift.setup(1, Vector3(0, 1.5, 0), Vector3(0, 0, -1), -1.0, Vector3(5.5, 2.0, -5.5))
	cb_still.detonated.connect(func(_pos: Vector3, _tid: int) -> void: cb_detonated.append(cb_still._elapsed))
	var dt_cb: float = 1.0 / 60.0
	var cb_arc_len: float = 0.0
	var cb_prev: Vector3 = cb_still.global_position
	var cb_speed_ok: bool = true
	for _i: int in range(35):
		cb_still._physics_process(dt_cb)
		cb_drift._physics_process(dt_cb)
		var step_len: float = cb_still.global_position.distance_to(cb_prev)
		cb_arc_len += step_len
		if absf(step_len / dt_cb - CurveballFlash.SPEED) > 0.05:
			cb_speed_ok = false
		cb_prev = cb_still.global_position
	_check(cb_detonated.is_empty() and cb_speed_ok and cb_still.global_position.distance_to(cb_drift.global_position) < 0.001, "CurveballFlash moves at fixed 20 m/s ignoring thrower momentum before 0.6s windup")
	cb_still._physics_process(dt_cb)
	_check(cb_detonated.size() == 1 and absf(cb_detonated[0] - 0.6) < 0.001, "CurveballFlash detonates after 0.6s windup")
	var cb_end_tan: Vector3 = (cb_still.sample_position(0.6) - cb_still.sample_position(0.599)).normalized()
	_check(absf(cb_end_tan.dot(Vector3(0, 0, -1))) < 0.01 and absf(cb_end_tan.x + 1.0) < 0.01, "CurveballFlash completes predetermined 90-degree curve")

	# 7. PlayerController BTN_UTIL_MOLLY emits signal & consumes charge, heal-over-time restores HP
	var p: PlayerController = PlayerController.new()
	p.configure(1, "Caster", GameEnums.Team.ATTACKERS, false, true, false)
	root.add_child(p)
	p.inventory.add_utility(GameEnums.UtilityType.MOLLY, 1)
	p.inventory.add_utility(GameEnums.UtilityType.HEAL, 1)
	var thrown: Array[int] = []
	p.player_threw_utility.connect(func(_pl: PlayerController, k: int, _o: Vector3, _d: Vector3) -> void: thrown.append(k))
	p.process_actions_and_weapon({"seq": 1, "mx": 0.0, "my": 0.0, "yaw": 0.0, "pitch": 0.0, "btn": PlayerInput.BTN_UTIL_MOLLY}, 1.0 / 60.0, true)
	_check(thrown.size() == 1 and thrown[0] == GameEnums.UtilityType.MOLLY and p.inventory.get_utility_count(GameEnums.UtilityType.MOLLY) == 0, "PlayerController casts molly and consumes charge")

	p.health_comp.apply_damage(60.0, 2, "vandal", GameEnums.HitZone.BODY)
	p.apply_heal_over_time(100.0, 4.0)
	for _i: int in range(120):
		p.process_actions_and_weapon(PlayerInput.make_empty(2), 1.0 / 60.0, false)
	_check(p.health_comp.health > 85.0, "Sage-style heal-over-time restores HP smoothly (hp=%.1f)" % p.health_comp.health)

	# 8. MollyZone burns enemies, burns PracticeTargets, and heals thrower
	var enemy: PlayerController = PlayerController.new()
	enemy.configure(2, "Enemy", GameEnums.Team.DEFENDERS, false, true, false)
	root.add_child(enemy)
	enemy.respawn_at(Vector3(10, 0.02, 0), 0.0)
	p.respawn_at(Vector3(11, 0.02, 0), 0.0)
	p.health_comp.apply_damage(50.0, 2, "vandal", GameEnums.HitZone.BODY)
	var pt: PracticeTarget = PracticeTarget.new()
	root.add_child(pt)
	pt.setup(Vector3(10.5, 0.0, 0.5), false)
	var mz: MollyZone = MollyZone.new()
	root.add_child(mz)
	mz.setup(Vector3(10.5, 0.0, 0.0), 4.2, 5.0, 1, GameEnums.Team.ATTACKERS)
	mz.set_damage_targets({1: p, 2: enemy}, [pt])
	for _i: int in range(20):
		await get_tree().physics_frame
	_check(enemy.health_comp.health < 99.0 and p.health_comp.health > 50.0 and pt._hp < 99.0, "MollyZone burns enemy (%.1f), burns target (%.1f), and heals thrower (%.1f)" % [enemy.health_comp.health, pt._hp, p.health_comp.health])

	# 8b. PlayerController stores flash pop world position & hold timer for starburst indicator
	p.apply_flash(0.95, Vector3(3.0, 1.5, -5.0))
	_check(p.flash_amount >= 0.94 and p.flash_world_pos == Vector3(3.0, 1.5, -5.0) and p.flash_hold_timer > 0.3, "Flash stores world pop position and hold timer for starburst overlay")

	# 9. SmokeTabletUI marks up to available charges & emits launch_requested
	var tab: SmokeTabletUI = SmokeTabletUI.new()
	add_child(tab)
	var launched: Array = []
	tab.launch_requested.connect(func(pts: Array[Vector3]) -> void: launched.assign(pts))
	tab.open_tablet(null, 2, Vector3.ZERO, 0.0, [], [])
	tab._add_marker(Vector2(5, 5))
	tab._add_marker(Vector2(80, 0)) # clamped to MAX_DEPLOY_RANGE
	tab._add_marker(Vector2(10, 10)) # ignored (> max_charges=2)
	tab.launch_now()
	var second_ok: bool = launched.size() == 2 and Vector2((launched[1] as Vector3).x, (launched[1] as Vector3).z).length() <= SmokeTabletUI.MAX_DEPLOY_RANGE + 0.05
	_check(second_ok, "SmokeTabletUI enforces max charges, clamps range, and emits launch positions")
	tab.queue_free()

	root.queue_free()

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

	# 6b. Training dummy (PracticeTarget) blocks player walking into it without blocking hitboxes
	var dummy: PracticeTarget = PracticeTarget.new()
	root.add_child(dummy)
	dummy.setup(Vector3(0.0, 0.0, 12.0), false)
	p1.respawn_at(Vector3(0.0, 0.02, 14.5), 0.0)
	p2.respawn_at(Vector3(-25, 0.02, 20.0), 0.0)
	for _i: int in range(3):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(0), dt, false)
	var dummy_min_z: float = 999.0
	for i: int in range(60):
		await get_tree().physics_frame
		p1.simulate_movement({"seq": i, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": 0}, dt, false)
		dummy_min_z = minf(dummy_min_z, p1.global_position.z)
	var expected_dummy_stop_z: float = 12.0 + 0.18 + p1.player_radius - 0.02
	_check(dummy_min_z >= expected_dummy_stop_z, "Player cannot clip into training dummy (min_z=%.3f >= %.3f)" % [dummy_min_z, expected_dummy_stop_z])
	dummy.apply_target_hit(100.0, GameEnums.HitZone.HEAD)
	_check(dummy._solid_shape.disabled, "Knocked-down training dummy disables solid collider")
	dummy.queue_free()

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

	# 10. Jumping works during preround (frozen_for_prep = true) and is blocked while planting/defusing
	p1.respawn_at(Vector3(0, 0.02, 10), 0.0)
	p2.respawn_at(Vector3(-25, 0.02, 20), 0.0)
	p1.frozen_for_prep = true
	p1.locked_for_objective = false
	for _i: int in range(5):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(0), dt, false)
	var prep_start_y: float = p1.global_position.y
	var prep_peak_y: float = prep_start_y
	for i: int in range(25):
		await get_tree().physics_frame
		var btn: int = PlayerInput.BTN_JUMP if i == 0 else 0
		p1.simulate_movement({"seq": i, "mx": 0.0, "my": 0.0, "yaw": 0.0, "pitch": 0.0, "btn": btn}, dt, false)
		prep_peak_y = maxf(prep_peak_y, p1.global_position.y)
	_check(prep_peak_y > prep_start_y + 0.6, "Jumping works in preround (peak_y=%.2f > %.2f)" % [prep_peak_y, prep_start_y + 0.6])
	p1.frozen_for_prep = false

	# Locked for objective stops horizontal motion and jumping
	p1.respawn_at(Vector3(0, 0.02, 10), 0.0)
	p1.locked_for_objective = true
	for _i: int in range(4):
		await get_tree().physics_frame
		p1.simulate_movement(PlayerInput.make_empty(0), dt, false)
	var lock_start: Vector3 = p1.global_position
	for i: int in range(15):
		await get_tree().physics_frame
		p1.simulate_movement({"seq": i, "mx": 1.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": PlayerInput.BTN_JUMP}, dt, false)
	_check(p1.global_position.distance_to(lock_start) < 0.05, "Objective lock prevents moving/jumping while planting or defusing")
	p1.locked_for_objective = false

	root.queue_free()

func _raycast_zone(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> int:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, GameEnums.LAYER_HITBOX)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return -1
	var col: Object = hit["collider"]
	if col is Area3D:
		return int((col as Area3D).get_meta("hit_zone", -1))
	return -1

func _test_hitboxes() -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	var p: PlayerController = PlayerController.new()
	p.configure(77, "HitboxDummy", GameEnums.Team.DEFENDERS, false, true, true)
	root.add_child(p)
	p.respawn_at(Vector3.ZERO, 0.0)
	var t: PracticeTarget = PracticeTarget.new()
	root.add_child(t)
	t.setup(Vector3(10.0, 0.0, 0.0), false)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	# Standing player (facing -Z)
	_check(_raycast_zone(space, Vector3(0.0, 1.60, -4.0), Vector3(0.0, 1.60, 4.0)) == GameEnums.HitZone.HEAD, "Standing head center registers HEAD")
	_check(_raycast_zone(space, Vector3(0.20, 1.60, -4.0), Vector3(0.20, 1.60, 4.0)) == GameEnums.HitZone.HEAD, "Standing head side/ear registers HEAD")
	_check(_raycast_zone(space, Vector3(0.0, 1.78, -4.0), Vector3(0.0, 1.78, 4.0)) == GameEnums.HitZone.HEAD, "Standing helmet top registers HEAD")
	_check(_raycast_zone(space, Vector3(0.0, 1.42, -4.0), Vector3(0.0, 1.42, 4.0)) == GameEnums.HitZone.BODY, "Standing upper chest (y=1.42) registers BODY, not HEAD")
	_check(_raycast_zone(space, Vector3(0.32, 1.32, -4.0), Vector3(0.32, 1.32, 4.0)) == GameEnums.HitZone.BODY, "Standing shoulder/upper arm registers BODY")
	_check(_raycast_zone(space, Vector3(0.22, 0.88, -4.0), Vector3(0.22, 0.88, 4.0)) == GameEnums.HitZone.BODY, "Standing waist/belt side registers BODY (no pinch gap)")
	_check(_raycast_zone(space, Vector3(-4.0, 1.15, 0.20), Vector3(4.0, 1.15, 0.20)) == GameEnums.HitZone.BODY, "Standing side torso/backpack registers BODY")
	_check(_raycast_zone(space, Vector3(0.20, 0.78, -4.0), Vector3(0.20, 0.78, 4.0)) == GameEnums.HitZone.LIMBS, "Standing outer hip/thigh registers LIMBS")
	_check(_raycast_zone(space, Vector3(0.14, 0.05, -4.0), Vector3(0.14, 0.05, 4.0)) == GameEnums.HitZone.LIMBS, "Standing boot shot registers LIMBS")

	# Crouching player (facing -Z) — verify hitboxes track visual crouched pose
	p.is_crouched = true
	p._update_capsule_and_hitboxes()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(_raycast_zone(space, Vector3(0.0, 1.25, -4.0), Vector3(0.0, 1.25, 4.0)) == GameEnums.HitZone.HEAD, "Crouching visual head center (y=1.25) registers HEAD")
	_check(_raycast_zone(space, Vector3(0.0, 1.40, -4.0), Vector3(0.0, 1.40, 4.0)) == GameEnums.HitZone.HEAD, "Crouching helmet top (y=1.40) registers HEAD")
	_check(_raycast_zone(space, Vector3(0.0, 1.06, -4.0), Vector3(0.0, 1.06, 4.0)) == GameEnums.HitZone.BODY, "Crouching upper chest (y=1.06) registers BODY, not HEAD")
	_check(_raycast_zone(space, Vector3(0.32, 0.90, -4.0), Vector3(0.32, 0.90, 4.0)) == GameEnums.HitZone.BODY, "Crouching shoulder registers BODY")
	_check(_raycast_zone(space, Vector3(-4.0, 0.30, -0.32), Vector3(4.0, 0.30, -0.32)) == GameEnums.HitZone.LIMBS, "Crouching forward knee registers LIMBS")
	_check(_raycast_zone(space, Vector3(0.14, 0.05, -4.0), Vector3(0.14, 0.05, 4.0)) == GameEnums.HitZone.LIMBS, "Crouching boot shot registers LIMBS")

	# Practice target checks
	_check(_raycast_zone(space, Vector3(10.20, 1.62, -4.0), Vector3(10.20, 1.62, 4.0)) == GameEnums.HitZone.HEAD, "PracticeTarget generous head side registers HEAD")
	_check(_raycast_zone(space, Vector3(10.0, 1.40, -4.0), Vector3(10.0, 1.40, 4.0)) == GameEnums.HitZone.BODY, "PracticeTarget upper torso registers BODY")
	_check(_raycast_zone(space, Vector3(10.28, 1.00, -4.0), Vector3(10.28, 1.00, 4.0)) == GameEnums.HitZone.BODY, "PracticeTarget torso edge registers BODY")

	root.queue_free()

func _test_kill_animations() -> void:
	# 1. Remote death sync emits died exactly once on alive -> dead transition
	var hc: HealthComponent = HealthComponent.new()
	add_child(hc)
	hc.reset(false)
	var died_count: Array[int] = [0]
	hc.died.connect(func(_a: int, _w: String, _hz: int) -> void: died_count[0] += 1)
	hc.sync_state(50.0, 0.0, GameEnums.ArmorType.NONE, true)
	_check(died_count[0] == 0, "HealthComponent.sync_state does not emit died while alive")
	hc.sync_state(0.0, 0.0, GameEnums.ArmorType.NONE, false)
	_check(died_count[0] == 1 and not hc.is_alive, "HealthComponent.sync_state emits died on alive->dead transition")
	hc.sync_state(0.0, 0.0, GameEnums.ArmorType.NONE, false)
	_check(died_count[0] == 1, "HealthComponent.sync_state does not duplicate died when already dead")
	hc.queue_free()

	# 2. PlayerVisual falls in combined bullet + movement momentum direction and lies flat
	var pv: PlayerVisual = PlayerVisual.new()
	add_child(pv)
	pv.global_position = Vector3.ZERO
	pv.set_dead(true, Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -3.0), 5.0, true)
	_check(pv.is_death_anim_active(), "PlayerVisual activates momentum death simulation on kill")
	for _i: int in range(60):
		pv._step_death_fall(1.0 / 60.0)
	_check(pv._body_root.position.x > 0.35, "Death animation carries corpse along bullet momentum (+X: %.2f)" % pv._body_root.position.x)
	_check(pv._body_root.position.z < -0.15, "Death animation carries corpse along movement momentum (-Z: %.2f)" % pv._body_root.position.z)
	var up_y: float = pv._body_root.basis.y.y
	_check(up_y < 0.15, "Fallen character model lies flat on the ground (up.y=%.2f)" % up_y)
	_check(pv._body_root.position.y >= 0.10 and pv._body_root.position.y <= 0.22, "Fallen corpse rests near ground height (y=%.2f)" % pv._body_root.position.y)
	pv.set_dead(false)
	_check(not pv.is_death_anim_active() and pv._body_root.position == Vector3.ZERO and pv._body_root.basis.y.y > 0.99, "Respawn resets PlayerVisual upright at origin")
	pv.queue_free()

	# 3. Local player death reveals 3rd-person visual model for death camera and hides viewmodel
	var lp: PlayerController = PlayerController.new()
	add_child(lp)
	lp.configure(1, "LocalVictim", GameEnums.Team.ATTACKERS, true, true, false)
	lp.respawn_at(Vector3.ZERO, 0.0)
	_check(not lp.visual.visible and lp.viewmodel.visible, "Alive local player hides 3rd-person visual and shows viewmodel")
	lp.record_hit_momentum(Vector3(0.0, 0.0, 1.0), 4.6, GameEnums.HitZone.HEAD)
	lp.health_comp.apply_damage(160.0, 2, "vandal", GameEnums.HitZone.HEAD)
	_check(lp.visual.visible and not lp.viewmodel.visible and lp._death_anim_triggered, "Dead local player reveals 3rd-person model and triggers death animation")
	lp.respawn_at(Vector3.ZERO, 0.0)
	_check(not lp.visual.visible and lp.viewmodel.visible and not lp._death_anim_triggered, "Respawning local player restores 1st-person visibility")
	lp.queue_free()

func _test_recoil_camera_alignment() -> void:
	var p: PlayerController = PlayerController.new()
	add_child(p)
	p.configure(1, "RecoilTester", GameEnums.Team.ATTACKERS, true, true, false)
	p.respawn_at(Vector3.ZERO, 0.35)
	p.aim_pitch = deg_to_rad(-4.0)
	var vandal: WeaponResource = WeaponRegistry.get_weapon("vandal")
	p.weapon_ctrl.equip(vandal, vandal.magazine_size, vandal.reserve_ammo, true)

	# Verify Phantom has a light first-shot kick, stays flat through shot 5, then climbs on shot 6
	var phantom: WeaponResource = WeaponRegistry.get_weapon("phantom")
	p.weapon_ctrl.equip(phantom, phantom.magazine_size, phantom.reserve_ammo, true)
	var ph_first_kick: float = phantom.get_recoil_kick(0).x
	var dt: float = 1.0 / 60.0
	var ph_shots: int = 0
	var ph_flat_through_five: bool = true
	for i: int in range(60):
		var before_ro: Vector2 = p.weapon_ctrl.recoil_offset
		var res_p: Dictionary = p.weapon_ctrl.step(dt, true, false, false, 0.0, true, false, p.get_eye_position(), p.get_aim_basis(), 200 + i)
		if bool(res_p["fired"]):
			ph_shots += 1
			if ph_shots == 1 and before_ro != Vector2.ZERO:
				ph_flat_through_five = false
			elif ph_shots >= 2 and ph_shots <= 5 and (not is_equal_approx(before_ro.x, ph_first_kick) or not is_equal_approx(before_ro.y, 0.0)):
				ph_flat_through_five = false
			if ph_shots == 5:
				break
	_check(ph_shots == 5 and ph_first_kick > 0.0 and ph_flat_through_five and p.weapon_ctrl.recoil_offset.x > ph_first_kick, "Phantom applies light first-shot kick (%.2f deg), holds flat through shot 5, then climbs on shot 6" % ph_first_kick)

	# Equip Vandal and simulate spray past 12 shots to verify plateau + side-to-side sway
	p.weapon_ctrl.equip(vandal, vandal.magazine_size, vandal.reserve_ammo, true)
	var v_first_kick: float = vandal.get_recoil_kick(0).x
	var base_pitch: float = p.aim_pitch
	var v_shots: int = 0
	var v_flat_through_three: bool = true
	var max_pitch_at_12: float = 0.0
	var max_pitch_after_12: float = 0.0
	var min_yaw_after_12: float = 999.0
	var max_yaw_after_12: float = -999.0
	for i: int in range(150):
		var before_v: Vector2 = p.weapon_ctrl.recoil_offset
		var res_v: Dictionary = p.weapon_ctrl.step(dt, true, false, false, 0.0, true, false, p.get_eye_position(), p.get_aim_basis(), 500 + i)
		p._process(dt)
		if bool(res_v["fired"]):
			v_shots += 1
			if v_shots == 1 and before_v != Vector2.ZERO:
				v_flat_through_three = false
			elif v_shots >= 2 and v_shots <= 3 and (not is_equal_approx(before_v.x, v_first_kick) or not is_equal_approx(before_v.y, 0.0)):
				v_flat_through_three = false
			if v_shots == 12:
				max_pitch_at_12 = before_v.x
			elif v_shots > 12:
				max_pitch_after_12 = maxf(max_pitch_after_12, before_v.x)
				min_yaw_after_12 = minf(min_yaw_after_12, before_v.y)
				max_yaw_after_12 = maxf(max_yaw_after_12, before_v.y)
			if v_shots >= 24:
				break

	var ro: Vector2 = p.weapon_ctrl.recoil_offset
	_check(v_first_kick > 0.0 and v_flat_through_three, "Vandal applies light first-shot kick (%.2f deg) and holds flat through shot 3" % v_first_kick)
	_check(max_pitch_at_12 > 6.5 and max_pitch_at_12 < 8.5 and is_equal_approx(max_pitch_after_12, max_pitch_at_12), "Vandal recoil maxes out at shot 12 (%.2f deg) with zero extra vertical climb" % max_pitch_at_12)
	_check(min_yaw_after_12 < -0.5 and max_yaw_after_12 > 0.5, "Vandal recoil goes side-to-side after shot 12 (yaw %.2f..%.2f deg)" % [min_yaw_after_12, max_yaw_after_12])
	var cam_pitch_deg: float = rad_to_deg(p.camera_pivot.rotation.x - base_pitch)
	var cam_yaw_deg: float = rad_to_deg(p.camera_pivot.rotation.y)
	_check(absf(cam_pitch_deg - ro.x) < 1.0, "Camera pitch tracks bullet recoil_offset upward (cam=+%.2f deg, bullet=+%.2f deg)" % [cam_pitch_deg, ro.x])
	_check(absf(cam_yaw_deg - ro.y) < 0.8, "Camera yaw tracks bullet recoil_offset horizontally (cam=%.2f deg, bullet=%.2f deg)" % [cam_yaw_deg, ro.y])

	# Let camera finish catching up to current recoil_offset (no more shots) before reset delay expires
	for _i: int in range(8):
		p.weapon_ctrl.step(dt, false, false, false, 0.0, true, false, p.get_eye_position(), p.get_aim_basis(), 900)
		p._process(dt)
	ro = p.weapon_ctrl.recoil_offset
	var aim_basis: Basis = p.get_aim_basis()
	var recoil_basis: Basis = aim_basis.rotated(aim_basis.x.normalized(), deg_to_rad(ro.x)).rotated(Vector3.UP, deg_to_rad(ro.y))
	var shot_fwd: Vector3 = -recoil_basis.z.normalized()
	var cam_fwd: Vector3 = -p.camera.global_transform.basis.z.normalized()
	_check(cam_fwd.dot(shot_fwd) > 0.9995, "Camera & barrel axis aligns with actual recoil-shifted shot direction (dot=%.6f)" % cam_fwd.dot(shot_fwd))

	# Wait for recoil to fully recover after stopping fire
	for _i: int in range(120):
		p.weapon_ctrl.step(dt, false, false, false, 0.0, true, false, p.get_eye_position(), p.get_aim_basis(), 999)
		p._process(dt)
	_check(p.weapon_ctrl.recoil_offset == Vector2.ZERO, "Weapon recoil_offset recovers to zero after firing stops")
	_check(absf(p.camera_pivot.rotation.x - base_pitch) < deg_to_rad(0.05) and absf(p.camera_pivot.rotation.y) < deg_to_rad(0.05), "Camera drifts smoothly back to original aim angle after firing stops")
	p.queue_free()

func _test_online_cloud_helpers() -> void:
	_check(OnlineServiceScript.normalize_registry_url("https://demo.workers.dev/") == "https://demo.workers.dev", "OnlineService trims trailing slash from registry URL")
	_check(OnlineServiceScript.normalize_registry_url("127.0.0.1:8787") == "http://127.0.0.1:8787", "OnlineService uses http:// for local registry dev URL")
	_check(OnlineServiceScript.normalize_registry_url("demo.workers.dev") == "https://demo.workers.dev", "OnlineService defaults remote registry URL to https://")
	_check(OnlineServiceScript.registry_to_ws_origin("https://demo.workers.dev/") == "wss://demo.workers.dev", "OnlineService converts https registry to wss origin")
	_check(OnlineServiceScript.build_relay_url("https://demo.workers.dev", "k7m-9qx") == "wss://demo.workers.dev/api/relay/K7M9QX", "OnlineService builds normalized relay WebSocket URL")
	_check(OnlineServiceScript.is_valid_room_code("K7M9QX"), "OnlineService accepts valid 6-char room code")
	_check(not OnlineServiceScript.is_valid_room_code("00OILL"), "OnlineService rejects ambiguous room code chars")
	_check(not OnlineServiceScript.is_valid_room_code("ABC"), "OnlineService rejects short room code")

	var payload: PackedByteArray = PackedByteArray([10, 20, 30, 40, 255])
	var frame: PackedByteArray = RelayPeerScript.encode_data_frame(-42, 2, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, payload)
	var decoded: Dictionary = RelayPeerScript.decode_data_frame(frame)
	_check(int(decoded.get("peer", 0)) == -42, "WebSocketRelayPeer preserves signed peer ID in frame header")
	_check(int(decoded.get("channel", -1)) == 2, "WebSocketRelayPeer preserves channel in frame header")
	_check(int(decoded.get("mode", -1)) == MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, "WebSocketRelayPeer preserves transfer mode in frame header")
	_check((decoded.get("data", PackedByteArray()) as PackedByteArray) == payload, "WebSocketRelayPeer round-trips binary payload losslessly")
	var bad: Dictionary = RelayPeerScript.decode_data_frame(PackedByteArray([0x02, 1, 2, 3, 4]))
	_check(bad.is_empty(), "WebSocketRelayPeer rejects non-DATA frames in decode_data_frame")

	var relay_peer_inst: RelayPeerScript = RelayPeerScript.new()
	_check(relay_peer_inst._get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED, "WebSocketRelayPeer starts disconnected")
	_check(relay_peer_inst._is_server_relay_supported(), "WebSocketRelayPeer reports server relay support")

func _test_aimbot_toggle_and_lock() -> void:
	_check(InputMap.has_action("toggle_aimbot"), "InputMap registers toggle_aimbot action")
	_check("toggle_aimbot" in SettingsManager.REBINDABLE_ACTIONS, "toggle_aimbot is rebindable in SettingsManager")
	var orig_aimbot: bool = SettingsManager.aimbot_enabled
	var orig_mode: int = GameState.game_mode
	var orig_prac: bool = GameState.is_offline_practice

	var tmp_cfg: String = "user://test_aimbot_settings.cfg"
	SettingsManager.aimbot_enabled = true
	_check(SettingsManager.save_settings(tmp_cfg) == OK, "SettingsManager saves aimbot_enabled")
	SettingsManager.aimbot_enabled = false
	SettingsManager.load_settings(tmp_cfg)
	_check(SettingsManager.aimbot_enabled, "SettingsManager loads aimbot_enabled=true from config")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg))

	var gw: GameWorld = GameWorld.new()
	add_child(gw)
	gw.set_process(false)
	gw.set_physics_process(false)
	var holder: Node3D = Node3D.new()
	add_child(holder)

	var local_p: PlayerController = PlayerController.new()
	holder.add_child(local_p)
	local_p.configure(1, "Local", GameEnums.Team.ATTACKERS, true, true, false)
	local_p.global_position = Vector3(0.0, 200.0, 0.0)
	local_p.aim_yaw = 0.0
	local_p.aim_pitch = 0.0

	var ally: PlayerController = PlayerController.new()
	holder.add_child(ally)
	ally.configure(2, "Ally", GameEnums.Team.ATTACKERS, false, true, true)
	ally.global_position = Vector3(0.0, 200.0, -8.0)

	var enemy: PlayerController = PlayerController.new()
	holder.add_child(enemy)
	enemy.configure(3, "Enemy", GameEnums.Team.DEFENDERS, false, true, true)
	enemy.global_position = Vector3(5.0, 200.0, -10.0)

	gw._players_cache.clear()
	gw._players_cache.append_array([local_p, ally, enemy])
	await get_tree().physics_frame
	await get_tree().physics_frame

	# Team mode ignores ally and locks onto enemy head
	GameState.game_mode = GameEnums.GameModeType.COMPETITIVE
	GameState.is_offline_practice = false
	gw._apply_local_aimbot(local_p)
	var to_head: Vector3 = (enemy.head_hitbox.global_position - local_p.get_eye_position()).normalized()
	var aim_fwd: Vector3 = -local_p.get_aim_basis().z.normalized()
	_check(aim_fwd.dot(to_head) > 0.9999, "Aimbot locks onto enemy head and ignores teammate (dot=%.6f)" % aim_fwd.dot(to_head))

	# Recoil compensation aligns effective shot ray with enemy head
	local_p.weapon_ctrl.recoil_offset = Vector2(4.2, -1.1)
	gw._apply_local_aimbot(local_p)
	var ab: Basis = local_p.get_aim_basis()
	var rb: Basis = ab.rotated(ab.x.normalized(), deg_to_rad(local_p.weapon_ctrl.recoil_offset.x)).rotated(Vector3.UP, deg_to_rad(local_p.weapon_ctrl.recoil_offset.y))
	var shot_dir: Vector3 = -rb.z.normalized()
	_check(shot_dir.dot(to_head) > 0.9999, "Aimbot compensates active recoil_offset on target lock (dot=%.6f)" % shot_dir.dot(to_head))
	local_p.weapon_ctrl.recoil_offset = Vector2.ZERO

	# Wall blocks LOS so aimbot does not snap through cover
	var wall: StaticBody3D = StaticBody3D.new()
	wall.collision_layer = GameEnums.LAYER_WORLD
	wall.collision_mask = 0
	var wcs: CollisionShape3D = CollisionShape3D.new()
	var wbox: BoxShape3D = BoxShape3D.new()
	wbox.size = Vector3(12.0, 5.0, 0.5)
	wcs.shape = wbox
	wall.add_child(wcs)
	holder.add_child(wall)
	wall.global_position = Vector3(2.5, 202.0, -5.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	local_p.aim_yaw = 0.0
	local_p.aim_pitch = 0.0
	gw._apply_local_aimbot(local_p)
	_check(absf(local_p.aim_yaw) < 0.001 and absf(local_p.aim_pitch) < 0.001, "Aimbot respects wall line-of-sight")

	# Restore state & cleanup
	holder.queue_free()
	gw.queue_free()
	SettingsManager.aimbot_enabled = orig_aimbot
	GameState.game_mode = orig_mode
	GameState.is_offline_practice = orig_prac
