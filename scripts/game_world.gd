class_name GameWorld
extends Node3D

# Sub-systems
var map: MapBase = null
var mode: GameMode = null
var round_mgr: RoundManager = null
var economy_mgr: EconomyManager = null
var obj_mgr: ObjectiveManager = null
var obj_device: ObjectiveDevice = null
var lag_comp: LagCompensation = LagCompensation.new()
var hud: GameHUD = null

# Entities
var players: Dictionary = {} # peer_id -> PlayerController
var bots: Dictionary = {} # bot_id -> BotController
var dropped_weapons: Dictionary = {} # drop_id -> DroppedWeapon
var _active_pings: Dictionary = {} # peer_id -> {"pos": Vector3, "team": int, "ttl": float, "node": Node3D}
var stats: Dictionary = {} # peer_id -> {"k": int, "d": int, "a": int}
var assists_ledger: Dictionary = {} # victim_id -> Array[int] (attackers who damaged this round)

# Server/Client runtime
const SNAPSHOT_TICK_STRIDE: int = 1 # 1 = 60 Hz compact binary snapshots; 2 = 30 Hz
const REDUNDANT_INPUT_COUNT: int = 6 # Survives up to 5 consecutive dropped Wi-Fi packets (~85B total)

var _server_time: float = 0.0
var _local_mono_time: float = 0.0
var _render_server_time: float = 0.0
var _target_srv_offset: float = 0.0
var _last_snapshot_srv_time: float = -1.0
var _last_snap_arrival_usec: int = 0
var _snap_arrival_jitter_s: float = 0.0
var _has_snapshot_clock: bool = false
var _phys_tick: int = 0
var _next_drop_id: int = 1
var _local_seq: int = 0
var _local_shot_seq: int = 0
var _recent_client_shots: Array[Dictionary] = [] # Last 3 redundant shots for unreliable Wi-Fi delivery
var _server_seen_shot_seqs: Dictionary = {} # peer_id -> {"max": int, "seen": Dictionary}
var _pending_server_inputs: Dictionary = {} # peer_id -> Array[Dictionary]
var _last_client_seq: Dictionary = {} # peer_id -> int
var _last_client_input: Dictionary = {} # peer_id -> Dictionary
var _client_starve_ticks: Dictionary = {} # peer_id -> int
var _dm_respawn_timers: Dictionary = {} # peer_id -> float
var _dm_timer: float = 300.0
var _dm_ended: bool = false
var _match_winner_text: String = ""

# Practice range tracking
var _practice_shots: int = 0
var _practice_hits: int = 0
var _practice_hs: int = 0
var _practice_last_dmg: float = 0.0
var _round_kill_streak: Dictionary = {} # peer_id -> kills this round (for 1K..ACE indicator!)

# Spectating & 3rd-person death camera
var _spectate_index: int = 0
var _spectate_camera: Camera3D = null
var _spectated_id: int = -1
var _active_spectated_player: PlayerController = null
var _death_cam_active: bool = false
var _death_cam_timer: float = 0.0
var _death_cam_duration: float = 2.0
var _death_cam_back_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _death_cam_start_pos: Vector3 = Vector3.ZERO
var _death_cam_start_look: Vector3 = Vector3.ZERO
var _death_cam_start_fov: float = SettingsManager.LOCKED_HORIZONTAL_FOV
var _death_cam_tilt_sign: float = 1.0
var _death_cam_victim_id: int = -1

# UI state
var _buy_open: bool = false
var _smoke_tablet_open: bool = false
var _pause_open: bool = false
var _settings_open: bool = false
var _results_open: bool = false
var _scoreboard_open: bool = false
var _active_smokes: Array[Node3D] = []
var _heal_sync_accum: float = 0.0
var _local_death_report: String = ""
var _reset_gear_next_round: bool = false
var _round_end_win_banner: String = ""
var _round_end_banner_color: Color = Color.WHITE

var _entities_root: Node3D
var _players_cache: Array[PlayerController] = []
var _fx_root: Node3D
var _minimap_los_timer: float = 0.0
var _cached_revealed_enemies: Array[Vector3] = []
var _scoreboard_refresh_timer: float = 0.0
var _last_scoreboard_open: bool = false
var _warmup_node: Node3D = null
var _active_blast: bool = false
var _blast_pos: Vector3 = Vector3.ZERO
var _blast_elapsed: float = 0.0
var _blast_killed_ids: Dictionary = {}
var _muted_by_focus: bool = false
var _ping_mat: StandardMaterial3D = null
var _ping_beam_mesh: CylinderMesh = null
var _ping_head_mesh: BoxMesh = null
var _aimbot_los_query: PhysicsRayQueryParameters3D = null

func _ready() -> void:
	_entities_root = Node3D.new()
	_entities_root.name = "Entities"
	_entities_root.set_meta("_players_cache", _players_cache)
	add_child(_entities_root)

	_fx_root = Node3D.new()
	_fx_root.name = "FX"
	add_child(_fx_root)

	_setup_mode()
	_load_map()
	_setup_managers()
	_setup_hud()
	_setup_players()
	_prewarm_fx()

	if AudioManager != null:
		AudioManager.register_noise_listener(_on_noise_emitted)
		if not mode.has_rounds():
			AudioManager.stop_music(0.5)

	if NetworkManager.is_server():
		if mode.has_rounds():
			round_mgr.configure(GameState.rounds_to_win, GameState.overtime_enabled)
			round_mgr.start_next_round()
		elif GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
			_dm_timer = GameState.deathmatch_duration
			_dm_ended = false

	NetworkManager.peer_disconnected.connect(_on_peer_left)
	NetworkManager.server_closed.connect(_on_server_closed)
	NetworkManager.peer_game_world_ready.connect(_on_peer_game_world_ready)
	NetworkManager.notify_game_world_ready()
	if NetworkManager.is_server():
		for ready_pid: int in NetworkManager.get_game_world_peers():
			_send_full_sync_to(ready_pid)
	_sync_input_and_mouse()

func _exit_tree() -> void:
	Input.use_accumulated_input = true
	if AudioServer.get_bus_count() > 0:
		var keep_muted: bool = SettingsManager != null and SettingsManager.master_volume <= 0.001
		AudioServer.set_bus_mute(0, keep_muted)
	_muted_by_focus = false
	if SettingsManager != null and SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)
	if NetworkManager != null:
		if NetworkManager.peer_disconnected.is_connected(_on_peer_left):
			NetworkManager.peer_disconnected.disconnect(_on_peer_left)
		if NetworkManager.server_closed.is_connected(_on_server_closed):
			NetworkManager.server_closed.disconnect(_on_server_closed)
		if NetworkManager.peer_game_world_ready.is_connected(_on_peer_game_world_ready):
			NetworkManager.peer_game_world_ready.disconnect(_on_peer_game_world_ready)
	if AudioManager != null:
		AudioManager.unregister_noise_listener(_on_noise_emitted)
		AudioManager.stop_music(0.35)
	TracerLine.clear_pools()
	ImpactFX.clear_pools()
	NetworkManager.notify_game_world_exiting()

func _can_rpc_to_peer(pid: int) -> bool:
	return NetworkManager.can_send_rpc() and pid > 1 and pid != NetworkManager.get_local_peer_id() and pid < 9001 and NetworkManager.is_peer_in_game_world(pid)

func _on_peer_game_world_ready(pid: int) -> void:
	if not NetworkManager.is_server() or not NetworkManager.is_network_active():
		return
	_send_full_sync_to(pid)

func _send_full_sync_to(pid: int) -> void:
	if not _can_rpc_to_peer(pid):
		return
	_rpc_sync_round_state.rpc_id(pid, round_mgr.get_state_dict(), economy_mgr.get_snapshot())
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p == null or not is_instance_valid(p):
			continue
		_rpc_player_respawned.rpc_id(pid, p.peer_id, p.global_position, p.aim_yaw, p.inventory.to_dict(), true)
		_rpc_sync_health.rpc_id(pid, p.peer_id, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive)
		if p.peer_id == pid:
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())

func _rpc_ready_peers(method: StringName, args: Array = []) -> void:
	if not NetworkManager.is_server() or not NetworkManager.can_send_rpc():
		return
	var targets: Array[int] = NetworkManager.get_game_world_peers()
	if targets.is_empty():
		return
	var argc: int = args.size()
	for pid: int in targets:
		match argc:
			0:
				rpc_id(pid, method)
			1:
				rpc_id(pid, method, args[0])
			2:
				rpc_id(pid, method, args[0], args[1])
			3:
				rpc_id(pid, method, args[0], args[1], args[2])
			4:
				rpc_id(pid, method, args[0], args[1], args[2], args[3])
			5:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4])
			6:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5])
			7:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5], args[6])
			8:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7])
			9:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8])
			10:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], args[9])
			11:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], args[9], args[10])
			12:
				rpc_id(pid, method, args[0], args[1], args[2], args[3], args[4], args[5], args[6], args[7], args[8], args[9], args[10], args[11])
			_:
				push_error("GameWorld._rpc_ready_peers: unsupported arg count %d for %s" % [argc, method])

func _prewarm_fx() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# When entering via LoadingScreen, the full staged preload & multi-frame GPU warm-up
	# runs behind the opaque loading overlay right after _ready().
	if LoadingScreen != null and LoadingScreen.is_loading:
		return
	ImpactFX.prewarm()
	TracerLine.prewarm()
	SmokeCloud.prewarm()
	MollyZone.prewarm()
	CurveballFlash.prewarm()
	HealFX.prewarm()
	DisruptionField.prewarm()
	UtilityProjectile.prewarm()
	ObjectiveDevice.prewarm()
	ObjectiveExplosionFX.prewarm()
	PlayerVisual.prewarm()
	FirstPersonViewmodel.prewarm()
	GameHUD.prewarm()

func prepare_gpu_warmup() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _warmup_node != null and is_instance_valid(_warmup_node):
		_warmup_node.queue_free()
		_warmup_node = null

	var lp: PlayerController = _get_local_player()
	if lp != null and lp.viewmodel != null:
		lp.viewmodel.prebuild_weapon_cache()
		lp.viewmodel.set_warmup_show_all(true)
	if hud != null:
		hud.set_warmup_flash(true)

	var cam: Camera3D = lp.camera if (lp != null and lp.camera != null) else _spectate_camera
	if cam == null:
		return

	_warmup_node = Node3D.new()
	_warmup_node.name = "GPUWarmupCluster"
	cam.add_child(_warmup_node)
	_warmup_node.position = Vector3(0.0, 0.0, -1.6)

	var mats: Array[Material] = []
	mats.append_array(ProceduralTextures.get_all_cached_materials())
	mats.append_array(WeaponModelBuilder.get_sample_materials())
	mats.append_array(PlayerVisual.get_warmup_materials())
	mats.append_array(FirstPersonViewmodel.get_warmup_materials())
	mats.append_array(ImpactFX.get_warmup_materials())
	mats.append_array(TracerLine.get_warmup_materials())
	mats.append_array(SmokeCloud.get_warmup_materials())
	mats.append_array(MollyZone.get_warmup_materials())
	mats.append_array(CurveballFlash.get_warmup_materials())
	mats.append_array(HealFX.get_warmup_materials())
	mats.append_array(DisruptionField.get_warmup_materials())
	mats.append_array(UtilityProjectile.get_warmup_materials())
	mats.append_array(ObjectiveDevice.get_warmup_materials())
	mats.append_array(ObjectiveExplosionFX.get_warmup_materials())

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var seen: Dictionary = {}
	var idx: int = 0
	var cols: int = 10
	for mat: Material in mats:
		if mat == null or seen.has(mat.get_instance_id()):
			continue
		seen[mat.get_instance_id()] = true
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cx: int = idx % cols
		var cy: int = idx / cols
		mi.position = Vector3((float(cx) - 4.5) * 0.045, (float(cy) - 2.5) * 0.045, 0.0)
		_warmup_node.add_child(mi)
		idx += 1

func finish_gpu_warmup() -> void:
	if _warmup_node != null and is_instance_valid(_warmup_node):
		_warmup_node.queue_free()
	_warmup_node = null
	var lp: PlayerController = _get_local_player()
	if lp != null and lp.viewmodel != null:
		lp.viewmodel.set_warmup_show_all(false)
	if hud != null:
		hud.set_warmup_flash(false)

func on_loading_screen_finished() -> void:
	_sync_input_and_mouse()

func _setup_mode() -> void:
	match GameState.game_mode:
		GameEnums.GameModeType.COMPETITIVE:
			mode = CompetitiveMode.new(false)
		GameEnums.GameModeType.QUICK_PLAY:
			mode = CompetitiveMode.new(true)
		GameEnums.GameModeType.SKIRMISH:
			mode = SkirmishMode.new()
		GameEnums.GameModeType.DEATHMATCH:
			mode = DeathmatchMode.new(false)
		GameEnums.GameModeType.PRACTICE:
			mode = DeathmatchMode.new(true)
		_:
			mode = CompetitiveMode.new(false)
	add_child(mode)

func _load_map() -> void:
	GameState.map_name = MapRegistry.sanitize_map_for_mode(GameState.map_name, GameState.game_mode)
	map = MapRegistry.create_map(GameState.map_name)
	map.name = "ActiveMap"
	add_child(map)
	for t: Node3D in map.practice_targets:
		if t is PracticeTarget:
			(t as PracticeTarget).target_hit.connect(_on_practice_target_hit)

func _setup_managers() -> void:
	round_mgr = RoundManager.new()
	round_mgr.name = "RoundManager"
	add_child(round_mgr)
	round_mgr.round_start_triggered.connect(_on_round_start)
	round_mgr.phase_changed.connect(_on_phase_changed)
	round_mgr.round_ended.connect(_on_round_ended)
	round_mgr.side_swap_triggered.connect(_on_side_swap)
	round_mgr.match_point_announced.connect(_on_match_point)
	round_mgr.match_ended.connect(_on_match_ended)

	economy_mgr = EconomyManager.new()
	economy_mgr.name = "EconomyManager"
	add_child(economy_mgr)

	obj_mgr = ObjectiveManager.new()
	obj_mgr.name = "ObjectiveManager"
	add_child(obj_mgr)
	obj_device = ObjectiveDevice.new()
	obj_device.name = "ObjectiveDevice"
	obj_device.visible = false
	_entities_root.add_child(obj_device)
	obj_mgr.attach_device_node(obj_device)
	obj_mgr.objective_deploy_started.connect(_on_objective_deploy_started)
	obj_mgr.objective_deployed.connect(_on_objective_deployed)
	obj_mgr.objective_disable_started.connect(_on_objective_disable_started)
	obj_mgr.objective_half_disabled.connect(_on_objective_half_disabled)
	obj_mgr.objective_disabled.connect(_on_objective_disabled)
	obj_mgr.objective_detonated.connect(_on_objective_detonated)
	obj_mgr.objective_beep.connect(_on_objective_beep)
	obj_mgr.interaction_progress_changed.connect(_on_interact_progress)

	_spectate_camera = Camera3D.new()
	_spectate_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_spectate_camera.fov = SettingsManager.LOCKED_HORIZONTAL_FOV
	_spectate_camera.cull_mask &= ~FirstPersonViewmodel.VIEWMODEL_LAYER_BIT
	_spectate_camera.current = false
	add_child(_spectate_camera)

func _setup_hud() -> void:
	if GameState.is_dedicated_server:
		return
	hud = GameHUD.new()
	add_child(hud)
	hud.minimap.set_map(map)
	hud.purchase_menu.buy_weapon_requested.connect(_on_buy_weapon_ui)
	hud.purchase_menu.buy_armor_requested.connect(_on_buy_armor_ui)
	hud.purchase_menu.buy_utility_requested.connect(_on_buy_utility_ui)
	hud.purchase_menu.sell_weapon_requested.connect(_on_sell_weapon_ui)
	hud.purchase_menu.sell_armor_requested.connect(_on_sell_armor_ui)
	hud.purchase_menu.sell_utility_requested.connect(_on_sell_utility_ui)
	hud.purchase_menu.refund_requested.connect(_on_refund_ui)
	hud.purchase_menu.close_requested.connect(_close_buy_menu)
	hud.purchase_menu.team_buy_ping.connect(_on_team_buy_ping)
	hud.smoke_tablet.launch_requested.connect(_on_smoke_tablet_launch)
	hud.smoke_tablet.cancelled.connect(_close_smoke_tablet)
	hud.resume_requested.connect(_toggle_pause)
	hud.respawn_requested.connect(_on_practice_respawn_requested)
	hud.settings_requested.connect(_open_settings)
	hud.return_to_lobby_requested.connect(_on_return_to_lobby)
	hud.quit_to_menu_requested.connect(_on_quit_to_menu)
	hud.rematch_requested.connect(_on_rematch_pressed)
	if SettingsManager != null and not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)

func _get_setting_bool(prop_name: String, default_val: bool) -> bool:
	if SettingsManager == null:
		return default_val
	var v: Variant = SettingsManager.get(prop_name)
	if v == null:
		return default_val
	return bool(v)

func _on_settings_changed() -> void:
	if _muted_by_focus and not _get_setting_bool("mute_when_unfocused", false):
		if AudioServer.get_bus_count() > 0:
			AudioServer.set_bus_mute(0, SettingsManager.master_volume <= 0.001)
		_muted_by_focus = false
	if hud == null:
		return
	_update_hud_frame()
	if hud.minimap != null:
		hud.minimap.queue_redraw()
	if hud.crosshair != null:
		hud.crosshair.queue_redraw()
	if hud.net_stats != null:
		hud.net_stats.visible = SettingsManager.show_net_stats

func _setup_players() -> void:
	if GameState.is_offline_practice:
		_spawn_player_entity(1, SettingsManager.player_name, GameEnums.Team.ATTACKERS, false)
		var local_p: PlayerController = players[1]
		local_p.weapon_ctrl.infinite_ammo = GameState.practice_unlimited_ammo
		local_p.inventory.equip_weapon_id("vandal", -1, -1, true)
		var xf: Transform3D = map.get_spawn_for(GameEnums.Team.ATTACKERS, 0)
		local_p.respawn_at(xf.origin, xf.basis.get_euler().y, false, true)
		return

	if NetworkManager.players.is_empty() and NetworkManager.is_server():
		# Fallback if scene launched directly
		NetworkManager.players[1] = {"name": SettingsManager.player_name, "team": GameEnums.Team.ATTACKERS, "ready": true, "ping": 0, "is_bot": false}

	var all_ids: Array[int] = []
	for pid_var: Variant in NetworkManager.players.keys():
		var pid: int = int(pid_var)
		var info: Dictionary = NetworkManager.players[pid]
		var team: int = int(info.get("team", GameEnums.Team.ATTACKERS))
		var is_b: bool = bool(info.get("is_bot", false))
		_spawn_player_entity(pid, str(info.get("name", "Player")), team, is_b)
		all_ids.append(pid)

	economy_mgr.reset_all(all_ids)

	# In deathmatch, give everyone a crisp starter loadout & spawn distributed
	if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
		for pid: int in all_ids:
			var p: PlayerController = players.get(pid, null) as PlayerController
			if p == null or not is_instance_valid(p):
				continue
			p.inventory.equip_weapon_id("phantom", -1, -1, true)
			p.health_comp.set_armor(GameEnums.ArmorType.HEAVY)
			if NetworkManager.is_server():
				var xf: Transform3D = map.get_safe_deathmatch_spawn(_get_alive_positions(pid))
				p.respawn_at(xf.origin, xf.basis.get_euler().y, true, true)

func _spawn_player_entity(pid: int, p_name: String, team: int, is_b: bool) -> PlayerController:
	if players.has(pid):
		return players[pid] as PlayerController
	var p: PlayerController = PlayerController.new()
	var is_local: bool = (pid == NetworkManager.get_local_peer_id()) and not is_b and not GameState.is_dedicated_server
	var is_srv: bool = NetworkManager.is_server()
	p.name = "Player_%d" % pid
	_entities_root.add_child(p)
	p.configure(pid, p_name, team, is_local, is_srv, is_b)
	p.player_fired.connect(_on_player_fired)
	p.player_dropped_weapon.connect(_on_player_dropped_weapon)
	p.player_threw_utility.connect(_on_player_threw_utility)
	p.player_interact_pulse.connect(_on_player_interact_pulse)
	p.health_comp.died.connect(func(att: int, wid: String, hz: int) -> void: _on_player_died(pid, att, wid, hz))
	if is_local and hud != null:
		p.weapon_ctrl.spread_details_updated.connect(func(me: float, fe: float, te: float, sc: bool, zl: int) -> void:
			hud.crosshair.set_error_state(me, fe, te, sc, zl)
		)
	players[pid] = p
	_players_cache.append(p)
	stats[pid] = {"k": 0, "d": 0, "a": 0}
	economy_mgr.ensure_player(pid)
	if is_b and NetworkManager.is_server():
		bots[pid] = BotController.new(p, GameState.bot_difficulty)
	return p

func _on_peer_left(pid: int) -> void:
	if _active_spectated_player != null and is_instance_valid(_active_spectated_player) and _active_spectated_player.peer_id == pid:
		_active_spectated_player = null
		_spectated_id = -1
	elif _active_spectated_player != null and not is_instance_valid(_active_spectated_player):
		_active_spectated_player = null
		_spectated_id = -1
	if players.has(pid):
		var p: PlayerController = players[pid] as PlayerController
		if NetworkManager.is_server() and mode.has_objective():
			obj_mgr.cancel_interaction_for_actor(pid)
			if obj_mgr.carrier_id == pid and p != null and is_instance_valid(p):
				obj_mgr.drop_from_player(pid, p.global_position)
		if p != null and is_instance_valid(p):
			p.queue_free()
		_players_cache.erase(p)
		players.erase(pid)
		bots.erase(pid)
	_pending_server_inputs.erase(pid)
	_last_client_seq.erase(pid)
	_last_client_input.erase(pid)
	_client_starve_ticks.erase(pid)
	_server_seen_shot_seqs.erase(pid)
	_dm_respawn_timers.erase(pid)
	assists_ledger.erase(pid)
	stats.erase(pid)
	_round_kill_streak.erase(pid)
	if hud != null:
		hud.push_kill_feed("SYSTEM", "LEFT", NetworkManager.get_player_name(pid), false)

func _on_server_closed(reason: String) -> void:
	if _buy_open:
		_close_buy_menu()
	if _pause_open:
		_pause_open = false
		if hud != null:
			hud.set_pause_visible(false)
	_results_open = true
	_sync_input_and_mouse()
	if hud != null:
		hud.show_results("DISCONNECTED", reason, true)

func _is_ui_blocking_mouse() -> bool:
	var loading_active: bool = (LoadingScreen != null and LoadingScreen.is_loading)
	return loading_active or _pause_open or _buy_open or _smoke_tablet_open or _settings_open or _results_open or GameState.is_dedicated_server

func _sync_input_and_mouse() -> void:
	var blocked: bool = _is_ui_blocking_mouse()
	var lp: PlayerController = _get_local_player()
	if lp != null:
		var was_blocked: bool = lp.input_blocked
		lp.input_blocked = blocked
		if blocked:
			lp.clear_queued_buttons()
		elif was_blocked:
			lp.arm_mouse_button_release_guard()
	if blocked:
		_set_mouse_captured(false)
	else:
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.gui_release_focus()
		_set_mouse_captured(true)

func _set_mouse_captured(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
	if Input.get_mouse_mode() != target_mode:
		Input.set_mouse_mode(target_mode)
		Input.use_accumulated_input = not captured
		if captured:
			var lp: PlayerController = _get_local_player()
			if lp != null:
				lp.arm_mouse_warp_guard(75)
				lp.arm_mouse_button_release_guard()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if not GameState.is_dedicated_server and _get_setting_bool("mute_when_unfocused", false) and AudioServer.get_bus_count() > 0:
			AudioServer.set_bus_mute(0, true)
			_muted_by_focus = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if _muted_by_focus and AudioServer.get_bus_count() > 0:
			var keep_muted: bool = SettingsManager != null and SettingsManager.master_volume <= 0.001
			AudioServer.set_bus_mute(0, keep_muted)
			_muted_by_focus = false
		if is_inside_tree() and not _is_ui_blocking_mouse():
			_sync_input_and_mouse()

func _input(event: InputEvent) -> void:
	if GameState.is_dedicated_server or hud == null:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed and event.is_action_released("scoreboard"):
			_scoreboard_open = false

func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_dedicated_server or hud == null or (LoadingScreen != null and LoadingScreen.is_loading):
		return
	# Ability casting intercepts LMB / RMB cleanly when an ability is equipped
	if event is InputEventMouseButton and not _is_ui_blocking_mouse():
		var mb_ab: InputEventMouseButton = event as InputEventMouseButton
		var lp_ab: PlayerController = _get_local_player()
		if mb_ab.pressed and lp_ab != null and lp_ab.health_comp.is_alive and lp_ab.equipped_ability != GameEnums.UtilityType.NONE:
			if mb_ab.button_index == MOUSE_BUTTON_LEFT or mb_ab.button_index == MOUSE_BUTTON_RIGHT:
				var is_left: bool = (mb_ab.button_index == MOUSE_BUTTON_LEFT)
				var eq: int = lp_ab.equipped_ability
				if eq == GameEnums.UtilityType.FLASH:
					_cast_curveball(-1.0 if is_left else 1.0)
				elif eq == GameEnums.UtilityType.MOLLY:
					_cast_molly(not is_left)
				elif eq == GameEnums.UtilityType.HEAL:
					_cast_heal(is_left)
				lp_ab.set_equipped_ability(GameEnums.UtilityType.NONE)
				lp_ab.arm_mouse_button_release_guard()
				get_viewport().set_input_as_handled()
				return
	# Click-to-recapture if OS or alt-tab unlocked the mouse during active gameplay
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and not _is_ui_blocking_mouse() and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			_sync_input_and_mouse()
			get_viewport().set_input_as_handled()
			return
	var is_press_ev: bool = false
	var kev_code: Key = KEY_NONE
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			is_press_ev = true
			kev_code = kev.keycode
	elif event is InputEventMouseButton:
		var mb_act: InputEventMouseButton = event as InputEventMouseButton
		if mb_act.pressed:
			is_press_ev = true
	if is_press_ev:
		if event.is_action_pressed("pause"):
			if _smoke_tablet_open:
				_close_smoke_tablet()
			elif _buy_open:
				_close_buy_menu()
			else:
				var lp_esc: PlayerController = _get_local_player()
				if lp_esc != null and lp_esc.equipped_ability != GameEnums.UtilityType.NONE:
					lp_esc.set_equipped_ability(GameEnums.UtilityType.NONE)
				elif not _settings_open and not _results_open:
					_toggle_pause()
		elif _smoke_tablet_open and not _pause_open and not _settings_open and not _results_open:
			if event.is_action_pressed("utility_smoke"):
				_close_smoke_tablet()
			elif event.is_action_pressed("slot_primary") or event.is_action_pressed("slot_secondary") or event.is_action_pressed("slot_melee") or event.is_action_pressed("slot_objective"):
				_close_smoke_tablet()
			elif event.is_action_pressed("buy_menu"):
				_close_smoke_tablet()
				_toggle_buy_menu()
		elif event.is_action_pressed("buy_menu") and not _pause_open and not _settings_open and not _results_open:
			_toggle_buy_menu()
		elif _buy_open and not _pause_open and not _settings_open and not _results_open:
			if event.is_action_pressed("utility_smoke"):
				_on_buy_utility_ui(GameEnums.UtilityType.SMOKE)
			elif event.is_action_pressed("utility_flash"):
				_on_buy_utility_ui(GameEnums.UtilityType.FLASH)
			elif event.is_action_pressed("utility_molly"):
				_on_buy_utility_ui(GameEnums.UtilityType.MOLLY)
			elif event.is_action_pressed("utility_heal"):
				_on_buy_utility_ui(GameEnums.UtilityType.HEAL)
			elif event.is_action_pressed("utility_disrupt"):
				_on_buy_utility_ui(GameEnums.UtilityType.DISRUPT)
		elif not _is_ui_blocking_mouse() and _get_local_player_alive():
			var lp_u: PlayerController = _get_local_player()
			if event.is_action_pressed("utility_smoke"):
				if lp_u != null and lp_u.inventory.get_utility_count(GameEnums.UtilityType.SMOKE) > 0:
					lp_u.set_equipped_ability(GameEnums.UtilityType.NONE)
					_open_smoke_tablet()
				else:
					AudioManager.play_2d("buy_error", -11.0)
					if hud != null:
						hud.show_banner("NO SKY SMOKE — BUY WITH [%s]" % SettingsManager.get_keybind_label("buy_menu"), 1.3, UITheme.ACCENT_AMBER)
			elif event.is_action_pressed("utility_flash"):
				_toggle_equip_ability(GameEnums.UtilityType.FLASH)
			elif event.is_action_pressed("utility_molly"):
				_toggle_equip_ability(GameEnums.UtilityType.MOLLY)
			elif event.is_action_pressed("utility_heal"):
				_toggle_equip_ability(GameEnums.UtilityType.HEAL)
			elif event.is_action_pressed("ping"):
				_trigger_local_ping()
			elif GameState.is_offline_practice and kev_code == KEY_V:
				respawn_local_practice()
			elif GameState.is_offline_practice and kev_code == KEY_F5:
				reset_local_practice_stats()
			elif event.is_action_pressed("toggle_netstats"):
				SettingsManager.show_net_stats = not SettingsManager.show_net_stats
				SettingsManager.save_settings()
			elif event.is_action_pressed("toggle_aimbot"):
				_toggle_aimbot()
			elif event.is_action_pressed("scoreboard"):
				_scoreboard_open = true
		elif GameState.is_offline_practice and kev_code == KEY_V and not _is_ui_blocking_mouse():
			respawn_local_practice()
		elif GameState.is_offline_practice and kev_code == KEY_F5 and not _is_ui_blocking_mouse():
			reset_local_practice_stats()
		elif event.is_action_pressed("toggle_netstats"):
			SettingsManager.show_net_stats = not SettingsManager.show_net_stats
			SettingsManager.save_settings()
		elif event.is_action_pressed("toggle_aimbot"):
			_toggle_aimbot()
		elif event.is_action_pressed("scoreboard") and not _is_ui_blocking_mouse():
			_scoreboard_open = true
		elif not _get_local_player_alive() and mode.has_rounds() and not _is_ui_blocking_mouse():
			if kev_code == KEY_LEFT or kev_code == KEY_A:
				_stop_death_cam()
				_cycle_spectator(-1)
			elif kev_code == KEY_RIGHT or kev_code == KEY_D:
				_stop_death_cam()
				_cycle_spectator(1)

func _get_local_player() -> PlayerController:
	var lp: PlayerController = players.get(NetworkManager.get_local_peer_id(), null) as PlayerController
	return lp if (lp != null and is_instance_valid(lp)) else null

func _get_local_player_alive() -> bool:
	var lp: PlayerController = _get_local_player()
	return lp != null and lp.health_comp.is_alive

func _toggle_aimbot() -> void:
	SettingsManager.aimbot_enabled = not SettingsManager.aimbot_enabled
	SettingsManager.save_settings()
	SettingsManager.settings_changed.emit()
	if AudioManager != null:
		AudioManager.play_2d("ui_click", -8.0)
	if hud != null:
		var state_txt: String = "ON" if SettingsManager.aimbot_enabled else "OFF"
		var col: Color = UITheme.ACCENT if SettingsManager.aimbot_enabled else UITheme.TEXT_DIM
		hud.show_banner("AIMBOT %s [%s]" % [state_txt, SettingsManager.get_keybind_label("toggle_aimbot")], 1.4, col)

func _has_aimbot_los(space: PhysicsDirectSpaceState3D, from_pos: Vector3, to_pos: Vector3) -> bool:
	if _aimbot_los_query == null:
		_aimbot_los_query = PhysicsRayQueryParameters3D.new()
		_aimbot_los_query.collision_mask = GameEnums.LAYER_WORLD | GameEnums.LAYER_SMOKE
		_aimbot_los_query.collide_with_areas = true
		_aimbot_los_query.collide_with_bodies = true
	_aimbot_los_query.from = from_pos
	_aimbot_los_query.to = to_pos
	return space.intersect_ray(_aimbot_los_query).is_empty()

func _apply_local_aimbot(local_p: PlayerController) -> void:
	if local_p == null or local_p.equipped_ability != GameEnums.UtilityType.NONE:
		return
	var eye_pos: Vector3 = local_p.get_eye_position()
	var current_fwd: Vector3 = -local_p.get_aim_basis().z.normalized()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var is_ffa: bool = (GameState.game_mode == GameEnums.GameModeType.DEATHMATCH)

	var best_dot: float = -2.0
	var best_dir: Vector3 = Vector3.ZERO
	var found: bool = false

	# Check enemy players (including bots)
	for other: PlayerController in _players_cache:
		if other == null or other == local_p or not is_instance_valid(other):
			continue
		if not other.health_comp.is_alive:
			continue
		if not is_ffa and other.team == local_p.team:
			continue
		var target_pos: Vector3 = other.head_hitbox.global_position if other.head_hitbox != null else other.get_eye_position()
		var to_target: Vector3 = target_pos - eye_pos
		if to_target.length_squared() < 0.01:
			continue
		if not _has_aimbot_los(space, eye_pos, target_pos):
			var body_pos: Vector3 = other.body_hitbox.global_position if other.body_hitbox != null else (other.global_position + Vector3(0.0, 1.1, 0.0))
			if not _has_aimbot_los(space, eye_pos, body_pos):
				continue
			to_target = body_pos - eye_pos
		var dir: Vector3 = to_target.normalized()
		var alignment: float = current_fwd.dot(dir)
		if alignment > best_dot:
			best_dot = alignment
			best_dir = dir
			found = true

	# Check practice range targets in offline practice mode
	if GameState.is_offline_practice and map != null:
		for t_node: Node3D in map.practice_targets:
			if t_node == null or not is_instance_valid(t_node) or not (t_node is PracticeTarget):
				continue
			var pt: PracticeTarget = t_node as PracticeTarget
			if not pt.is_alive():
				continue
			var target_pos: Vector3 = pt.get_head_position()
			var to_target: Vector3 = target_pos - eye_pos
			if to_target.length_squared() < 0.01:
				continue
			if not _has_aimbot_los(space, eye_pos, target_pos):
				continue
			var dir: Vector3 = to_target.normalized()
			var alignment: float = current_fwd.dot(dir)
			if alignment > best_dot:
				best_dot = alignment
				best_dir = dir
				found = true

	if not found:
		return

	var target_yaw: float = atan2(-best_dir.x, -best_dir.z)
	var target_pitch: float = asin(clampf(best_dir.y, -1.0, 1.0))

	# Compensate active recoil offset so sustained sprays stay locked on target
	if local_p.weapon_ctrl != null and local_p.weapon_ctrl.recoil_offset.length_squared() > 0.0001:
		target_yaw -= deg_to_rad(local_p.weapon_ctrl.recoil_offset.y)
		target_pitch -= deg_to_rad(local_p.weapon_ctrl.recoil_offset.x)

	local_p.aim_yaw = wrapf(target_yaw, -PI, PI)
	local_p.aim_pitch = clampf(target_pitch, deg_to_rad(-89.0), deg_to_rad(89.0))

func _toggle_pause() -> void:
	if _results_open:
		return
	_pause_open = not _pause_open
	if _pause_open:
		_scoreboard_open = false
	hud.set_pause_visible(_pause_open)
	_sync_input_and_mouse()

func _on_practice_respawn_requested() -> void:
	if _pause_open:
		_pause_open = false
		if hud != null:
			hud.set_pause_visible(false)
	respawn_local_practice()
	_sync_input_and_mouse()

func respawn_local_practice() -> void:
	if not GameState.is_offline_practice or map == null:
		return
	var lp: PlayerController = _get_local_player()
	if lp == null:
		return
	_dm_respawn_timers.erase(lp.peer_id)
	_stop_death_cam()
	var xf: Transform3D = map.get_spawn_for(GameEnums.Team.ATTACKERS, 0)
	lp.weapon_ctrl.infinite_ammo = GameState.practice_unlimited_ammo
	lp.respawn_at(xf.origin, xf.basis.get_euler().y, true, true)
	_local_death_report = ""
	if hud != null:
		hud.set_damage_report(false, "")
		hud.show_banner("RESPAWNED", 1.1, UITheme.ACCENT_TEAL)

func reset_local_practice_stats() -> void:
	if not GameState.is_offline_practice:
		return
	_practice_shots = 0
	_practice_hits = 0
	_practice_hs = 0
	_practice_last_dmg = 0.0
	_round_kill_streak.erase(1)
	respawn_local_practice()
	if hud != null:
		hud.show_banner("STATS RESET", 1.2, UITheme.ACCENT_TEAL)

func _toggle_buy_menu() -> void:
	if _buy_open:
		_close_buy_menu()
		return
	if _results_open:
		return
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive:
		return
	var free_mode: bool = mode.allow_all_weapons()
	var msg: String = ""
	if not free_mode and round_mgr.phase != GameEnums.RoundPhase.PREPARATION:
		msg = "Purchases only allowed during Preparation Phase."
	elif not free_mode and not map.is_in_spawn_area(lp.global_position, lp.team):
		msg = "Move back inside your spawn area to buy."
	if _smoke_tablet_open:
		_close_smoke_tablet()
	var lp_bm: PlayerController = _get_local_player()
	if lp_bm != null and lp_bm.equipped_ability != GameEnums.UtilityType.NONE:
		lp_bm.set_equipped_ability(GameEnums.UtilityType.NONE)
	_buy_open = true
	_scoreboard_open = false
	_sync_input_and_mouse()
	hud.set_gameplay_hud_visible(false)
	hud.purchase_menu.open_menu(free_mode, economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), msg, _build_local_buy_state(lp))
	if not free_mode:
		hud.purchase_menu.update_phase_timer(round_mgr.phase_timer)

func _close_buy_menu() -> void:
	_buy_open = false
	if hud != null:
		hud.purchase_menu.close_menu()
		hud.set_gameplay_hud_visible(true)
	_sync_input_and_mouse()

func _open_settings() -> void:
	if _settings_open:
		return
	_settings_open = true
	_scoreboard_open = false
	_sync_input_and_mouse()
	var sm: SettingsMenu = SettingsMenu.new()
	sm.closed.connect(func() -> void:
		_settings_open = false
		var lp: PlayerController = _get_local_player()
		if lp != null and lp.camera != null and (lp.weapon_ctrl == null or not lp.weapon_ctrl.is_ads):
			lp.camera.keep_aspect = Camera3D.KEEP_WIDTH
			lp.camera.fov = SettingsManager.LOCKED_HORIZONTAL_FOV
		_sync_input_and_mouse()
	)
	hud.add_child(sm)

func _on_return_to_lobby() -> void:
	_set_mouse_captured(false)
	if NetworkManager.is_hosting:
		NetworkManager.host_return_to_lobby()
	else:
		NetworkManager.disconnect_game(false)
		GameState.go_to_scene("res://scenes/main.tscn")

func _on_quit_to_menu() -> void:
	_set_mouse_captured(false)
	NetworkManager.disconnect_game(false)
	GameState.go_to_scene("res://scenes/main.tscn")

func _on_rematch_pressed() -> void:
	if not NetworkManager.is_server():
		return
	_results_open = false
	_pause_open = false
	_buy_open = false
	_settings_open = false
	_scoreboard_open = false
	_dm_respawn_timers.clear()
	_round_kill_streak.clear()
	_recent_client_shots.clear()
	_server_seen_shot_seqs.clear()
	_pending_server_inputs.clear()
	_last_client_input.clear()
	_client_starve_ticks.clear()
	_active_blast = false
	_blast_elapsed = 0.0
	_blast_killed_ids.clear()
	_clear_active_utility_entities()
	_clear_dropped_weapons()
	_clear_active_pings()
	assists_ledger.clear()
	_stop_death_cam()
	_local_death_report = ""
	_reset_gear_next_round = false
	if hud != null:
		hud.purchase_menu.close_menu()
		hud.set_gameplay_hud_visible(true)
		hud.set_pause_visible(false)
		hud.set_damage_report(false, "")
		hud.set_spectator(false)
		hud.show_results("", "", false)
	for pid: int in stats.keys():
		stats[pid] = {"k": 0, "d": 0, "a": 0}
	var all_ids: Array[int] = []
	for pid: int in players.keys():
		all_ids.append(pid)
	economy_mgr.reset_all(all_ids)
	if mode.has_rounds():
		round_mgr.configure(GameState.rounds_to_win, GameState.overtime_enabled)
		round_mgr.start_next_round()
	elif GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
		_dm_timer = GameState.deathmatch_duration
		_dm_ended = false
		for pid: int in players.keys():
			var rp: PlayerController = players[pid] as PlayerController
			if rp == null or not is_instance_valid(rp):
				continue
			var xf: Transform3D = map.get_safe_deathmatch_spawn(_get_alive_positions(pid))
			rp.respawn_at(xf.origin, xf.basis.get_euler().y, true, true)
			rp.health_comp.set_armor(GameEnums.ArmorType.HEAVY)
			if NetworkManager.is_network_active():
				_rpc_ready_peers(&"_rpc_player_respawned", [pid, xf.origin, xf.basis.get_euler().y, rp.inventory.to_dict(), true])
				_rpc_ready_peers(&"_rpc_sync_health", [pid, rp.health_comp.health, rp.health_comp.armor, rp.health_comp.armor_type, rp.health_comp.is_alive])
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_match_restart")
	_sync_input_and_mouse()

# === RENDER-FRAME INTERPOLATION & FIXED 60HZ SIMULATION LOOP ===

func _process(delta: float) -> void:
	_local_mono_time += delta
	if not NetworkManager.is_server() and _has_snapshot_clock:
		# Adaptive jitter buffer delay: tight (~44ms) on wired LAN, wider automatically on spiky Wi-Fi.
		var expected_snap_dt: float = float(SNAPSHOT_TICK_STRIDE) / 60.0
		var enet_jit_s: float = NetworkManager.diagnostics.jitter_ms * 0.001
		var jit_s: float = maxf(enet_jit_s, _snap_arrival_jitter_s)
		var loss_pct: float = NetworkManager.diagnostics.packet_loss_pct
		var loss_pad: float = 0.0
		if loss_pct > 6.0:
			loss_pad = 0.045
		elif loss_pct > 2.0:
			loss_pad = 0.022
		var target_delay: float = clampf(
			expected_snap_dt * 2.5 + jit_s * 2.5 + loss_pad,
			SnapshotInterpolator.MIN_INTERP_DELAY,
			SnapshotInterpolator.MAX_INTERP_DELAY
		)

		# Smooth PLL clock slew (+/-4% max) so Wi-Fi jitter spikes never shake remote players.
		var desired_srv_time: float = _local_mono_time + _target_srv_offset
		var clock_err: float = desired_srv_time - _render_server_time
		if absf(clock_err) > 0.25:
			_render_server_time = desired_srv_time
		else:
			var time_scale: float = clampf(1.0 + clock_err * 0.5, 0.96, 1.04)
			_render_server_time += delta * time_scale

		var local_pid: int = NetworkManager.get_local_peer_id()
		var reported_delay_ms: float = target_delay * 1000.0
		for pid_v: Variant in players.keys():
			var pid: int = int(pid_v)
			if pid == local_pid:
				continue
			var rp: PlayerController = players[pid] as PlayerController
			if rp != null and is_instance_valid(rp) and rp.health_comp.is_alive:
				rp.interpolator.set_target_interp_delay(target_delay)
				rp.interpolator.update_delay(delta)
				reported_delay_ms = rp.interpolator.interp_delay * 1000.0
				rp.apply_remote_sample(rp.interpolator.sample(_render_server_time))
		NetworkManager.diagnostics.interp_delay_ms = reported_delay_ms

	_update_hud_frame(delta)

func _physics_process(delta: float) -> void:
	var is_srv: bool = NetworkManager.is_server()
	_server_time += delta
	_phys_tick += 1

	# On remote clients, keep remote player capsules synced to the smoothed render clock
	# before local prediction moves/collides.
	if not is_srv and _has_snapshot_clock:
		var local_pid: int = NetworkManager.get_local_peer_id()
		for pid_v: Variant in players.keys():
			var pid: int = int(pid_v)
			if pid == local_pid:
				continue
			var rp: PlayerController = players[pid] as PlayerController
			if rp != null and is_instance_valid(rp) and rp.health_comp.is_alive:
				rp.apply_remote_sample(rp.interpolator.sample(_render_server_time))

	# 1. Local player input capture & client-side prediction
	var local_p: PlayerController = _get_local_player()
	if local_p != null and local_p.health_comp.is_alive:
		if SettingsManager.aimbot_enabled and not local_p.is_bot and not local_p.input_blocked and not _is_ui_blocking_mouse():
			_apply_local_aimbot(local_p)
		_local_seq += 1
		var inp: Dictionary = local_p.capture_and_clear_local_input(_local_seq)
		if is_srv:
			# Listen server / offline executes directly
			local_p.frozen_for_prep = (mode.has_rounds() and round_mgr.phase == GameEnums.RoundPhase.PREPARATION)
			local_p.locked_for_objective = _is_player_locked_for_objective(local_p.peer_id)
			local_p.simulate_movement(inp, delta, true)
			local_p.process_actions_and_weapon(inp, delta, _can_fire_now())
			local_p.last_processed_seq = _local_seq
		else:
			# Remote client predicts immediately and sends redundant input packet
			local_p.frozen_for_prep = (mode.has_rounds() and round_mgr.phase == GameEnums.RoundPhase.PREPARATION)
			local_p.locked_for_objective = _is_player_locked_for_objective(local_p.peer_id)
			local_p.simulate_movement(inp, delta, true)
			local_p.prediction.record(
				_local_seq,
				inp,
				local_p.global_position,
				local_p.velocity,
				local_p.is_on_floor(),
				local_p.is_crouched,
				delta,
				local_p.get_prediction_extra_state()
			)
			local_p.process_actions_and_weapon(inp, delta, _can_fire_now())
			var redundant: Array[Dictionary] = local_p.prediction.get_redundant_inputs(REDUNDANT_INPUT_COUNT)
			if NetworkManager.server_in_game_world and NetworkManager.can_send_rpc():
				var input_bytes: PackedByteArray = NetCodec.encode_inputs(redundant)
				_rpc_submit_inputs.rpc_id(1, input_bytes)
				NetworkManager.diagnostics.record_send(input_bytes.size())
			NetworkManager.diagnostics.pending_inputs = local_p.prediction.get_pending_count()
			NetworkManager.diagnostics.reconcile_error_m = local_p.prediction.last_reconcile_error
			NetworkManager.diagnostics.reconcile_count = local_p.prediction.reconcile_count

	# 2. Server-only simulation of remote clients, bots, lag-comp history, rounds, objectives, DM
	if is_srv:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		for pid_var: Variant in players.keys():
			var pid: int = int(pid_var)
			var p: PlayerController = players[pid] as PlayerController
			if p == null or not is_instance_valid(p):
				continue
			p.frozen_for_prep = (mode.has_rounds() and round_mgr.phase == GameEnums.RoundPhase.PREPARATION)
			p.locked_for_objective = _is_player_locked_for_objective(pid)
			if p.is_bot:
				var bot: BotController = bots.get(pid, null) as BotController
				if bot != null:
					var binp: Dictionary = bot.generate_input(delta, map, players, obj_mgr, round_mgr.phase, space)
					p.simulate_movement(binp, delta, false)
					p.process_actions_and_weapon(binp, delta, _can_fire_now())
			elif pid != NetworkManager.get_local_peer_id():
				var queue: Array = _pending_server_inputs.get(pid, [])
				if not queue.is_empty():
					# Target a tight 1-2 tick jitter cushion; gently drain 1 extra tick once
					# queue exceeds 3 ticks (50ms) so Wi-Fi bursts never build persistent lag.
					var steps_to_run: int = 2 if queue.size() > 3 else 1
					for _si: int in range(steps_to_run):
						if queue.is_empty():
							break
						var cinp: Dictionary = queue.pop_front() as Dictionary
						p.simulate_movement(cinp, delta, false)
						p.process_actions_and_weapon(cinp, delta, _can_fire_now())
						p.last_processed_seq = int(cinp["seq"])
						_last_client_input[pid] = cinp
					_client_starve_ticks[pid] = 0
				else:
					var starve: int = int(_client_starve_ticks.get(pid, 0)) + 1
					_client_starve_ticks[pid] = starve
					var prev_inp: Dictionary = _last_client_input.get(pid, {}) as Dictionary
					var repeat_inp: Dictionary = {
						"seq": p.last_processed_seq,
						"mx": float(prev_inp.get("mx", 0.0)) if starve <= 2 else 0.0,
						"my": float(prev_inp.get("my", 0.0)) if starve <= 2 else 0.0,
						"yaw": float(prev_inp.get("yaw", p.aim_yaw)),
						"pitch": float(prev_inp.get("pitch", p.aim_pitch)),
						"btn": (int(prev_inp.get("btn", 0)) & (PlayerInput.BTN_CROUCH | PlayerInput.BTN_WALK)) if starve <= 2 else 0,
					}
					p.simulate_movement(repeat_inp, delta, false)

		lag_comp.record_frame(_server_time, players)

		# Mode ticks
		if mode.has_rounds():
			if round_mgr.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED:
				obj_mgr.step_countdown(delta)
			round_mgr.step(delta)
			if round_mgr.phase == GameEnums.RoundPhase.ACTIVE or round_mgr.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED:
				var att_a: int = 0
				var def_a: int = 0
				for pid_v: Variant in players.keys():
					var pp: PlayerController = players[pid_v] as PlayerController
					if pp != null and is_instance_valid(pp) and pp.health_comp.is_alive:
						if pp.team == GameEnums.Team.ATTACKERS:
							att_a += 1
						elif pp.team == GameEnums.Team.DEFENDERS:
							def_a += 1
				round_mgr.resolve_round_outcome(att_a, def_a, obj_mgr.state)
		elif GameState.game_mode == GameEnums.GameModeType.DEATHMATCH and not _dm_ended:
			_dm_timer = maxf(0.0, _dm_timer - delta)
			for pid_v: Variant in players.keys():
				var p_oob: PlayerController = players[pid_v] as PlayerController
				if p_oob != null and p_oob.health_comp.is_alive and p_oob.global_position.y < -12.0:
					_dm_respawn_timers[int(pid_v)] = 0.0
			for pid_v: Variant in _dm_respawn_timers.keys():
				var pid_i: int = int(pid_v)
				_dm_respawn_timers[pid_i] = float(_dm_respawn_timers[pid_i]) - delta
				if float(_dm_respawn_timers[pid_i]) <= 0.0:
					_dm_respawn_timers.erase(pid_i)
					if players.has(pid_i):
						var xf: Transform3D = map.get_safe_deathmatch_spawn(_get_alive_positions(pid_i))
						var rp: PlayerController = players[pid_i] as PlayerController
						if rp == null or not is_instance_valid(rp):
							continue
						rp.respawn_at(xf.origin, xf.basis.get_euler().y, true, true)
						rp.health_comp.set_armor(GameEnums.ArmorType.HEAVY)
						if pid_i == NetworkManager.get_local_peer_id() and hud != null:
							_local_death_report = ""
							hud.set_damage_report(false, "")
						if NetworkManager.is_network_active():
							_rpc_ready_peers(&"_rpc_player_respawned", [pid_i, xf.origin, xf.basis.get_euler().y, rp.inventory.to_dict(), true])
							_rpc_ready_peers(&"_rpc_sync_health", [pid_i, rp.health_comp.health, rp.health_comp.armor, rp.health_comp.armor_type, rp.health_comp.is_alive])
			if _dm_timer <= 0.0:
				_finish_deathmatch()
		elif GameState.is_offline_practice:
			# Practice range auto-respawn (on death or out-of-bounds fall)
			var lp_pr: PlayerController = _get_local_player()
			if lp_pr != null and lp_pr.health_comp.is_alive and lp_pr.global_position.y < -12.0:
				respawn_local_practice()
			for pid_v: Variant in _dm_respawn_timers.keys():
				var pid_i: int = int(pid_v)
				_dm_respawn_timers[pid_i] = float(_dm_respawn_timers[pid_i]) - delta
				if float(_dm_respawn_timers[pid_i]) <= 0.0:
					_dm_respawn_timers.erase(pid_i)
					if pid_i == NetworkManager.get_local_peer_id():
						respawn_local_practice()
					elif players.has(pid_i):
						var pp_pr: PlayerController = players[pid_i] as PlayerController
						if pp_pr != null and is_instance_valid(pp_pr):
							var axf: Transform3D = map.get_spawn_for(GameEnums.Team.ATTACKERS, 0)
							pp_pr.respawn_at(axf.origin, axf.basis.get_euler().y, false, true)

		if _active_blast:
			_step_objective_blast(delta)

		# Broadcast 30 Hz world state snapshots to remote clients
		if NetworkManager.is_network_active():
			_heal_sync_accum += delta
			if _heal_sync_accum >= 0.20:
				_heal_sync_accum = 0.0
				for pid_h: Variant in players.keys():
					var ph: PlayerController = players[pid_h] as PlayerController
					if ph != null and ph.health_comp.is_alive and ph.heal_remaining > 0.0:
						_rpc_ready_peers(&"_rpc_sync_health", [ph.peer_id, ph.health_comp.health, ph.health_comp.armor, ph.health_comp.armor_type, ph.health_comp.is_alive])
			if (_phys_tick % SNAPSHOT_TICK_STRIDE) == 0:
				_broadcast_snapshot()

func _can_fire_now() -> bool:
	if mode.has_rounds():
		return round_mgr.phase != GameEnums.RoundPhase.MATCH_END
	return not _dm_ended

func _is_player_locked_for_objective(pid: int) -> bool:
	if not mode.has_objective() or obj_mgr == null:
		return false
	return obj_mgr.interact_actor_id == pid and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYING or obj_mgr.state == GameEnums.ObjectiveState.DISABLING)

func _get_alive_positions(exclude_pid: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		if pid == exclude_pid:
			continue
		var p: PlayerController = players[pid] as PlayerController
		if p != null and p.health_comp.is_alive:
			out.append(p.global_position)
	return out

# === ROUND EVENTS (SERVER) ===

func _on_round_start(rnum: int) -> void:
	if not NetworkManager.is_server():
		return
	map.set_barriers_active(true)
	assists_ledger.clear()
	_round_kill_streak.clear()
	_active_blast = false
	_blast_elapsed = 0.0
	_blast_killed_ids.clear()
	_clear_dropped_weapons()
	_clear_active_utility_entities()
	_clear_active_pings()
	_local_death_report = ""
	_stop_death_cam()

	# Pick an Attacker to carry the Objective Device
	var att_ids: Array[int] = []
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p != null and is_instance_valid(p) and p.team == GameEnums.Team.ATTACKERS:
			att_ids.append(p.peer_id)
	var carrier: int = att_ids[rnum % att_ids.size()] if not att_ids.is_empty() else -1

	var att_idx: int = 0
	var def_idx: int = 0
	var force_reset: bool = _reset_gear_next_round
	_reset_gear_next_round = false
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var p: PlayerController = players[pid] as PlayerController
		if p == null or not is_instance_valid(p):
			continue
		var retain: bool = (rnum > 1 and p.health_comp.is_alive and not force_reset)
		var xf: Transform3D
		if p.team == GameEnums.Team.ATTACKERS:
			xf = map.get_spawn_for(GameEnums.Team.ATTACKERS, att_idx)
			att_idx += 1
		else:
			xf = map.get_spawn_for(GameEnums.Team.DEFENDERS, def_idx)
			def_idx += 1
		p.inventory.has_objective = (pid == carrier)
		p.respawn_at(xf.origin, xf.basis.get_euler().y, retain, retain)
		# Give bots sensible gear during prep phase
		if p.is_bot:
			_bot_auto_buy(p)
		if NetworkManager.is_network_active():
			_rpc_ready_peers(&"_rpc_player_respawned", [pid, xf.origin, xf.basis.get_euler().y, p.inventory.to_dict(), retain])
			_rpc_ready_peers(&"_rpc_sync_health", [pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive])

	obj_mgr.reset_for_round(map.objective_spawn_pos, carrier)
	_sync_match_meta()

func _bot_auto_buy(p: PlayerController) -> void:
	var creds: int = economy_mgr.get_credits(p.peer_id)
	if creds >= 3900:
		if economy_mgr.try_spend(p.peer_id, 2900):
			p.inventory.equip_weapon_id("phantom" if p.team == GameEnums.Team.DEFENDERS else "vandal", -1, -1, true)
		if economy_mgr.try_spend(p.peer_id, 1000):
			p.health_comp.set_armor(GameEnums.ArmorType.HEAVY)
	elif creds >= 2000:
		if economy_mgr.try_spend(p.peer_id, 1600):
			p.inventory.equip_weapon_id("spectre", -1, -1, true)
		if economy_mgr.try_spend(p.peer_id, 400):
			p.health_comp.set_armor(GameEnums.ArmorType.LIGHT)

func _on_noise_emitted(source_pos: Vector3, radius: float, source_peer_id: int, source_team: int, kind: String) -> void:
	if not NetworkManager.is_server():
		return
	for bot_v: Variant in bots.values():
		var bot: BotController = bot_v as BotController
		if bot != null:
			bot.on_noise_heard(source_pos, radius, source_peer_id, source_team, kind)

func _on_phase_changed(phase: int, _timer: float, _rnum: int) -> void:
	if phase == GameEnums.RoundPhase.ACTIVE:
		map.set_barriers_active(false)
		if _buy_open:
			_close_buy_menu()
		if AudioManager != null:
			AudioManager.stop_music(0.55)
		if hud != null:
			hud.show_banner("ROUND LIVE", 1.6, UITheme.ACCENT_GREEN)
			AudioManager.play_2d("round_start", -6.0)
	elif phase == GameEnums.RoundPhase.PREPARATION:
		map.set_barriers_active(true)
		if AudioManager != null and not GameState.is_dedicated_server:
			AudioManager.play_music("preround", 0.65)
		if NetworkManager.is_server() and obj_mgr != null:
			obj_mgr.cancel_any_interaction()
		if hud != null:
			hud.update_interact(false, "", 0.0, false, -1.0)
			hud.show_banner("ROUND %d — BUY PHASE (%s)" % [round_mgr.round_number, SettingsManager.get_keybind_label("buy_menu")], 2.4, UITheme.TEXT_MAIN)
			hud.set_damage_report(false, "")
			hud.set_spectator(false)
	elif phase == GameEnums.RoundPhase.ROUND_END or phase == GameEnums.RoundPhase.HALFTIME or phase == GameEnums.RoundPhase.MATCH_END:
		if _smoke_tablet_open:
			_close_smoke_tablet()
		if NetworkManager.is_server() and obj_mgr != null:
			obj_mgr.cancel_any_interaction()
		if hud != null:
			hud.update_interact(false, "", 0.0, false, -1.0)
			hud.set_prompt("")
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])

func _on_round_ended(winner: int, reason: int, att_s: int, def_s: int) -> void:
	if NetworkManager.is_server():
		var teams: Dictionary = {}
		for pid_v: Variant in players.keys():
			var tp: PlayerController = players[pid_v] as PlayerController
			if tp != null and is_instance_valid(tp):
				teams[pid_v] = tp.team
		economy_mgr.award_round_end(winner, teams)
		_sync_match_meta()

	var lp: PlayerController = _get_local_player()
	if hud != null and lp != null:
		var won: bool = (lp.team == winner)
		var why: String = ""
		match reason:
			GameEnums.RoundEndReason.OBJECTIVE_DETONATED:
				why = "Objective Detonated"
			GameEnums.RoundEndReason.OBJECTIVE_DISABLED:
				why = "Objective Disabled"
			GameEnums.RoundEndReason.TIME_EXPIRED:
				why = "Time Expired"
			_:
				why = "Team Eliminated"
		hud.show_banner("%s — %s (%d:%d)" % ["ROUND WON" if won else "ROUND LOST", why, att_s, def_s], 4.2, UITheme.ACCENT_GREEN if won else UITheme.ACCENT)
		AudioManager.play_2d("round_win" if won else "round_loss", -5.0)

func _on_side_swap(_att_s: int, _def_s: int) -> void:
	_reset_gear_next_round = true
	if NetworkManager.is_server():
		var all_ids: Array[int] = []
		for pid_v: Variant in players.keys():
			var p: PlayerController = players[pid_v] as PlayerController
			if p == null or not is_instance_valid(p):
				continue
			p.set_team(GameEnums.Team.DEFENDERS if p.team == GameEnums.Team.ATTACKERS else GameEnums.Team.ATTACKERS)
			p.inventory.reset_default()
			p.health_comp.reset(false)
			all_ids.append(p.peer_id)
			if NetworkManager.players.has(p.peer_id):
				NetworkManager.players[p.peer_id]["team"] = p.team
		economy_mgr.reset_all(all_ids)
		if NetworkManager.is_network_active():
			NetworkManager._rpc_sync_players.rpc(NetworkManager.players)
			_rpc_ready_peers(&"_rpc_side_swap_notify")
	if hud != null:
		hud.show_banner("HALFTIME — SIDES SWAPPED", 3.0, Color(1.0, 0.85, 0.30))

func _on_match_point(team: int) -> void:
	if hud != null:
		hud.show_banner("MATCH POINT — %s" % GameEnums.team_name(team).to_upper(), 2.8, Color(1.0, 0.78, 0.24))

func _on_match_ended(winner: int, att_s: int, def_s: int) -> void:
	if _buy_open:
		_close_buy_menu()
	if _pause_open:
		_pause_open = false
		if hud != null:
			hud.set_pause_visible(false)
	_results_open = true
	_sync_input_and_mouse()
	var lp: PlayerController = _get_local_player()
	var title: String = "VICTORY" if (lp != null and lp.team == winner) else "DEFEAT"
	var body: String = "%s win the match %d — %d\n\n%s" % [GameEnums.team_name(winner), att_s, def_s, _format_match_summary()]
	if hud != null:
		hud.show_results(title, body, true)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_match_ended", [winner, att_s, def_s])

func _finish_deathmatch() -> void:
	_dm_ended = true
	if _buy_open:
		_close_buy_menu()
	if _pause_open:
		_pause_open = false
		if hud != null:
			hud.set_pause_visible(false)
	_results_open = true
	_sync_input_and_mouse()
	var best_pid: int = -1
	var best_k: int = -1
	for pid_v: Variant in stats.keys():
		var k: int = int(stats[pid_v]["k"])
		if k > best_k:
			best_k = k
			best_pid = int(pid_v)
	var wname: String = NetworkManager.get_player_name(best_pid) if best_pid >= 0 else "Nobody"
	if hud != null:
		hud.show_results("MATCH COMPLETE", "Winner: %s (%d Kills)\n\n%s" % [wname, best_k, _format_match_summary()], true)
	if NetworkManager.is_network_active() and NetworkManager.is_server():
		_rpc_ready_peers(&"_rpc_dm_ended", [wname, best_k])

func _format_match_summary() -> String:
	var lines: Array[String] = []
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var p: PlayerController = players[pid] as PlayerController
		if p == null or not is_instance_valid(p):
			continue
		var st: Dictionary = stats.get(pid, {"k": 0, "d": 0, "a": 0})
		lines.append("%s — %d / %d / %d" % [p.player_name, int(st["k"]), int(st["d"]), int(st["a"])])
	return "\n".join(lines)

# === SHOOTING, HITSCAN, & LAG COMPENSATION ===

func _collect_shot_excludes(shooter: PlayerController) -> Array[RID]:
	var excludes: Array[RID] = [shooter.get_rid()]
	for hb: Area3D in [shooter.head_hitbox, shooter.body_hitbox, shooter.limbs_hitbox]:
		if hb != null:
			excludes.append(hb.get_rid())
	# Exclude teammates' hitboxes so friendly fire is impossible and teammates never swallow shots
	for pid_v: Variant in players.keys():
		var other: PlayerController = players[pid_v] as PlayerController
		if other == null or other == shooter or not other.health_comp.is_alive:
			continue
		if not GameEnums.can_damage(shooter.team, other.team, shooter.peer_id, other.peer_id):
			for hb: Area3D in [other.head_hitbox, other.body_hitbox, other.limbs_hitbox]:
				if hb != null:
					excludes.append(hb.get_rid())
	return excludes

func _on_player_fired(shooter: PlayerController, w: WeaponResource, origin: Vector3, dirs: PackedVector3Array, is_alt: bool = false) -> void:
	if GameState.is_offline_practice and shooter.is_local_player and w.fire_mode != GameEnums.FireMode.MELEE:
		_practice_shots += dirs.size()

	# Play 3D shot audio for non-first-person shooters (e.g. bots on host/offline; host excludes self from _rpc_cosmetic_shot)
	if not GameState.is_dedicated_server and not shooter._is_first_person_view() and AudioManager != null:
		if w.fire_mode == GameEnums.FireMode.MELEE:
			var skey: String = "melee_heavy" if is_alt else w.sound_key
			AudioManager.play_3d(skey, origin, -3.0, randf_range(0.95, 1.05), 30.0)
		else:
			AudioManager.play_shot_3d(w.sound_key, origin)

	# Spawn crisp muzzle-origin directional tracer (all guns for local shooter; unsilenced only for others) and smoke trail (snipers), clamped to hit distance so streaks never pierce walls.
	if not GameState.is_dedicated_server and w.fire_mode != GameEnums.FireMode.MELEE:
		var is_sniper: bool = w.category == GameEnums.WeaponCategory.SNIPER
		var is_op: bool = w.id == "operator"
		var show_tracer: bool = shooter.is_local_player or shooter.is_spectated or not w.is_silenced or GameState.game_mode == GameEnums.GameModeType.DEATHMATCH
		if show_tracer or is_sniper:
			var muz: Vector3 = shooter.viewmodel.get_muzzle_world_pos() if (shooter.is_local_player and shooter.viewmodel != null) else origin
			var t_col: Color = TracerLine.OP_TRACER_COLOR if is_op else (TracerLine.SILENCED_TRACER_COLOR if w.is_silenced else TracerLine.DEFAULT_TRACER_COLOR)
			var smoke_dur: float = 2.4 if is_op else 1.8
			var space_tr: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
			var tr_excl: Array[RID] = _collect_shot_excludes(shooter)
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
			rq.collision_mask = GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER | GameEnums.LAYER_HITBOX
			rq.collide_with_areas = true
			rq.collide_with_bodies = true
			rq.exclude = tr_excl
			for d: Vector3 in dirs:
				if not d.is_finite() or d.length_squared() <= 0.0001:
					continue
				var nd_tr: Vector3 = d.normalized()
				var end_p: Vector3 = origin + nd_tr * minf(w.max_range, 60.0)
				rq.from = origin
				rq.to = end_p
				var rhit: Dictionary = space_tr.intersect_ray(rq)
				if not rhit.is_empty():
					end_p = rhit["position"] as Vector3
				if show_tracer:
					TracerLine.spawn(_fx_root, muz, end_p, t_col, is_op)
				if is_sniper:
					TracerLine.spawn_smoke_trail(_fx_root, muz, end_p, smoke_dur)

	if NetworkManager.is_server():
		var rewind_sec: float = 0.0
		if not shooter.is_bot and shooter.peer_id != NetworkManager.get_local_peer_id():
			rewind_sec = clampf(float(NetworkManager.get_peer_ping(shooter.peer_id)) * 0.0005, 0.0, LagCompensation.MAX_REWIND_SECONDS)
		_server_resolve_shot(shooter, w, origin, dirs, rewind_sec, is_alt)
		if NetworkManager.is_network_active():
			_rpc_ready_peers(&"_rpc_cosmetic_shot", [shooter.peer_id, w.id, origin, dirs, is_alt])
	elif shooter.is_local_player:
		# Client sends redundant compact shot batch with exact rendered view timestamp
		# (unreliable on channel 2 so lost Wi-Fi packets never stall a spray).
		_local_shot_seq += 1
		var now_msec: int = Time.get_ticks_msec()
		var pruned: Array[Dictionary] = []
		for prev_s: Dictionary in _recent_client_shots:
			if now_msec - int(prev_s.get("sent_msec", 0)) <= 500:
				pruned.append(prev_s)
		pruned.append({
			"seq": _local_shot_seq,
			"wid": w.id,
			"is_alt": is_alt,
			"view_time": _get_local_render_view_time(),
			"origin": origin,
			"dirs": dirs,
			"sent_msec": now_msec,
		})
		while pruned.size() > 3:
			pruned.pop_front()
		_recent_client_shots = pruned
		if NetworkManager.server_in_game_world and NetworkManager.can_send_rpc():
			var shot_bytes: PackedByteArray = NetCodec.encode_shots(_recent_client_shots)
			_rpc_client_shot.rpc_id(1, shot_bytes)
			NetworkManager.diagnostics.record_send(shot_bytes.size())

func _get_local_render_view_time() -> float:
	if not _has_snapshot_clock:
		return -1.0
	var local_pid: int = NetworkManager.get_local_peer_id()
	var interp_s: float = SnapshotInterpolator.DEFAULT_INTERP_DELAY
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		if pid == local_pid:
			continue
		var rp: PlayerController = players[pid] as PlayerController
		if rp != null and rp.interpolator != null:
			interp_s = rp.interpolator.interp_delay
			break
	return maxf(0.0, _render_server_time - interp_s)

func _server_resolve_shot(shooter: PlayerController, w: WeaponResource, origin: Vector3, dirs: PackedVector3Array, rewind_sec: float, is_alt: bool = false) -> void:
	if shooter == null or not is_instance_valid(shooter) or w == null or not origin.is_finite():
		return
	var shooter_id: int = shooter.peer_id
	var shooter_team: int = shooter.team
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var shot_excludes: Array[RID] = _collect_shot_excludes(shooter)
	var collected_hits: Array[Dictionary] = []
	lag_comp.execute_rewound(shooter_id, rewind_sec, _server_time, players, func() -> bool:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
		q.collision_mask = GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER | GameEnums.LAYER_HITBOX
		q.collide_with_areas = true
		q.collide_with_bodies = true
		q.exclude = shot_excludes
		for d: Vector3 in dirs:
			if not d.is_finite() or d.length_squared() <= 0.0001:
				continue
			var nd: Vector3 = d.normalized()
			var end_p: Vector3 = origin + nd * w.max_range
			q.from = origin
			q.to = end_p

			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				continue
			var hit_pos: Vector3 = hit["position"] as Vector3
			var hit_normal: Vector3 = hit["normal"] as Vector3
			var collider: Object = hit["collider"]
			var dist: float = origin.distance_to(hit_pos)

			if collider is Area3D:
				var area: Area3D = collider as Area3D
				if area.has_meta("target_node"):
					var tnode: PracticeTarget = area.get_meta("target_node") as PracticeTarget
					if tnode != null and is_instance_valid(tnode):
						collected_hits.append({
							"kind": "target",
							"node": tnode,
							"hz": int(area.get_meta("hit_zone", GameEnums.HitZone.BODY)),
							"nd": nd,
							"dist": dist,
							"hit_pos": hit_pos,
							"hit_normal": hit_normal,
						})
				elif area.has_meta("player_id"):
					if mode.has_rounds() and round_mgr.phase == GameEnums.RoundPhase.PREPARATION:
						continue
					var vid: int = int(area.get_meta("player_id"))
					collected_hits.append({
						"kind": "player",
						"vid": vid,
						"hz": int(area.get_meta("hit_zone", GameEnums.HitZone.BODY)),
						"nd": nd,
						"dist": dist,
						"hit_pos": hit_pos,
						"hit_normal": hit_normal,
					})
			else:
				collected_hits.append({
					"kind": "world",
					"hit_pos": hit_pos,
					"hit_normal": hit_normal,
				})
		return true
	)

	# Apply damage, deaths, drops, and RPCs AFTER lag-comp restores player transforms.
	var is_melee_attack: bool = w.fire_mode == GameEnums.FireMode.MELEE
	var is_alt_melee: bool = is_alt and is_melee_attack
	for rec: Dictionary in collected_hits:
		var kind: String = str(rec["kind"])
		if kind == "target":
			var tnode: PracticeTarget = rec["node"] as PracticeTarget
			if tnode == null or not is_instance_valid(tnode):
				continue
			var hz: int = int(rec["hz"])
			var nd: Vector3 = rec["nd"] as Vector3
			var dist: float = float(rec["dist"])
			var t_backstab: bool = is_alt_melee and WeaponResource.is_backstab(origin, nd, tnode.global_position, tnode.rotation.y + PI)
			var dmg: float = w.compute_damage(dist, hz, is_alt_melee, t_backstab)
			var tkilled: bool = tnode.apply_target_hit(dmg, hz)
			_practice_hits += 1
			_practice_last_dmg = dmg
			if hz == GameEnums.HitZone.HEAD:
				_practice_hs += 1
				if not GameState.is_dedicated_server:
					ImpactFX.spawn_decal(_fx_root, rec["hit_pos"] as Vector3, rec["hit_normal"] as Vector3, true, is_melee_attack, is_alt_melee, true)
			if hud != null:
				hud.crosshair.trigger_hitmarker(hz == GameEnums.HitZone.HEAD)
				if tkilled:
					var t_stk: int = (int(_round_kill_streak.get(1, 0)) % KillIndicatorUI.MAX_TIER) + 1
					_round_kill_streak[1] = t_stk
					_trigger_local_kill_fx(t_stk, hz == GameEnums.HitZone.HEAD, "TARGET")
				else:
					var t_pitch: float = randf_range(0.99, 1.02) if hz == GameEnums.HitZone.HEAD else randf_range(0.97, 1.03)
					AudioManager.play_2d("hit_head" if hz == GameEnums.HitZone.HEAD else "hit_body", -4.0, t_pitch)
		elif kind == "player":
			var vid: int = int(rec["vid"])
			var victim: PlayerController = players.get(vid, null) as PlayerController
			if victim == null or not is_instance_valid(victim) or not victim.health_comp.is_alive:
				continue
			if not GameEnums.can_damage(shooter_team, victim.team, shooter_id, vid):
				continue
			var hz: int = int(rec["hz"])
			var nd: Vector3 = rec["nd"] as Vector3
			var dist: float = float(rec["dist"])
			var hit_pos: Vector3 = rec["hit_pos"] as Vector3
			var hit_normal: Vector3 = rec["hit_normal"] as Vector3
			var backstab: bool = is_alt_melee and WeaponResource.is_backstab(origin, nd, victim.global_position, victim.aim_yaw)
			var dmg: float = w.compute_damage(dist, hz, is_alt_melee, backstab)
			victim.record_hit_momentum(nd, _compute_kill_impulse(w, hz), hz)
			var res: Dictionary = victim.health_comp.apply_damage(dmg, shooter_id, w.id, hz)
			if is_instance_valid(shooter) and shooter.health_comp != null:
				shooter.health_comp.record_damage_dealt(vid, float(res["applied"]), hz)
			_record_assist(vid, shooter_id)
			var is_hs: bool = (hz == GameEnums.HitZone.HEAD)
			_notify_hit_confirm(shooter_id, is_hs, bool(res["killed"]))
			if NetworkManager.is_network_active():
				if is_instance_valid(victim):
					_rpc_ready_peers(&"_rpc_sync_health", [vid, victim.health_comp.health, victim.health_comp.armor, victim.health_comp.armor_type, victim.health_comp.is_alive])
				_rpc_ready_peers(&"_rpc_spawn_impact", [hit_pos, hit_normal, true, is_melee_attack, is_alt_melee, is_hs])
			if not GameState.is_dedicated_server:
				ImpactFX.spawn_decal(_fx_root, hit_pos, hit_normal, true, is_melee_attack, is_alt_melee, is_hs)
		else:
			var hit_pos: Vector3 = rec["hit_pos"] as Vector3
			var hit_normal: Vector3 = rec["hit_normal"] as Vector3
			if NetworkManager.is_network_active():
				_rpc_ready_peers(&"_rpc_spawn_impact", [hit_pos, hit_normal, false, is_melee_attack, is_alt_melee])
			if not GameState.is_dedicated_server:
				ImpactFX.spawn_decal(_fx_root, hit_pos, hit_normal, false, is_melee_attack, is_alt_melee)
				AudioManager.play_3d("impact", hit_pos, -12.0, randf_range(0.9, 1.15), 25.0)

func _record_assist(victim_id: int, attacker_id: int) -> void:
	var list: Array = assists_ledger.get(victim_id, [])
	if not list.has(attacker_id):
		list.append(attacker_id)
	assists_ledger[victim_id] = list

func _trigger_local_kill_fx(streak: int, is_hs: bool, victim_name: String) -> void:
	if hud == null:
		return
	hud.kill_indicator.trigger_kill(streak, is_hs, victim_name)
	if not GameState.is_dedicated_server:
		AudioManager.play_kill_streak(streak)

func _notify_hit_confirm(shooter_id: int, is_hs: bool, killed: bool) -> void:
	if shooter_id == NetworkManager.get_local_peer_id() and hud != null:
		hud.crosshair.trigger_hitmarker(is_hs)
		if not killed:
			var h_pitch: float = randf_range(0.99, 1.02) if is_hs else randf_range(0.97, 1.03)
			AudioManager.play_2d("hit_head" if is_hs else "hit_body", -4.0, h_pitch)
	elif _can_rpc_to_peer(shooter_id):
		var sp: PlayerController = players.get(shooter_id, null) as PlayerController
		if sp != null and is_instance_valid(sp) and not sp.is_bot:
			_rpc_hit_confirm.rpc_id(shooter_id, is_hs, killed)

func _compute_kill_impulse(w: WeaponResource, hit_zone: int) -> float:
	# Tame, grounded bullet-direction momentum (no excessive flinging/launch).
	if w == null:
		return 2.4
	var base: float = 2.4
	match w.category:
		GameEnums.WeaponCategory.SNIPER:
			base = 4.2 if w.id == "operator" else 3.4
		GameEnums.WeaponCategory.SHOTGUN:
			base = 3.6
		GameEnums.WeaponCategory.HEAVY:
			base = 2.9
		GameEnums.WeaponCategory.RIFLE:
			base = 2.6
		GameEnums.WeaponCategory.SMG:
			base = 2.1
		GameEnums.WeaponCategory.SIDEARM:
			base = 1.8
		GameEnums.WeaponCategory.MELEE:
			base = 1.5
	if hit_zone == GameEnums.HitZone.HEAD:
		base *= 1.12
	elif hit_zone == GameEnums.HitZone.LIMBS:
		base *= 0.80
	return clampf(base, 0.0, 4.8)

func _sanitize_death_vel(raw_vel: Vector3) -> Vector3:
	var h: Vector2 = Vector2(raw_vel.x, raw_vel.z)
	if h.length() > 5.0:
		h = h.normalized() * 5.0
	return Vector3(h.x, clampf(raw_vel.y, -4.0, 2.2), h.y)

func _on_player_died(victim_id: int, attacker_id: int, weapon_id: String, hit_zone: int) -> void:
	if not NetworkManager.is_server():
		return
	var victim: PlayerController = players.get(victim_id, null) as PlayerController
	if victim == null:
		return

	var death_hit_dir: Vector3 = victim._last_hit_dir
	var death_vel: Vector3 = _sanitize_death_vel(victim.velocity)
	var death_impulse: float = clampf(victim._last_hit_impulse, 0.0, 4.8)
	var is_hs_anim: bool = (hit_zone == GameEnums.HitZone.HEAD)
	if death_impulse <= 0.0 and death_hit_dir.length_squared() < 0.0001:
		var attacker_p: PlayerController = players.get(attacker_id, null) as PlayerController
		if attacker_p != null and attacker_p != victim:
			var from_att: Vector3 = victim.global_position - attacker_p.global_position
			from_att.y = 0.0
			if from_att.length_squared() > 0.01:
				death_hit_dir = from_att.normalized()
				death_impulse = _compute_kill_impulse(WeaponRegistry.get_weapon(weapon_id), hit_zone)
	victim.trigger_death_animation(death_hit_dir, death_vel, death_impulse, is_hs_anim)

	# Cancel any active plant/defuse interaction (preserves half-defuse checkpoint!) and drop device if carrying
	if mode.has_objective():
		obj_mgr.cancel_interaction_for_actor(victim_id)
		if obj_mgr.carrier_id == victim_id:
			victim.inventory.has_objective = false
			obj_mgr.drop_from_player(victim_id, victim.global_position)

	# Drop primary weapon into world (tame pop so guns settle near the body)
	if mode.has_rounds() and not victim.inventory.primary.is_empty():
		var dropped: Dictionary = victim.inventory.primary.duplicate()
		victim.inventory.primary = {}
		_spawn_dropped_weapon(dropped, victim.global_position + Vector3.UP * 1.05, Vector3(randf_range(-0.8, 0.8), 1.9, randf_range(-0.8, 0.8)))

	# Stats & rewards
	if stats.has(victim_id):
		stats[victim_id]["d"] = int(stats[victim_id]["d"]) + 1
	if attacker_id != victim_id and stats.has(attacker_id):
		stats[attacker_id]["k"] = int(stats[attacker_id]["k"]) + 1
		if mode.has_economy():
			economy_mgr.reward_kill(attacker_id)
	# Assists
	for aid_v: Variant in assists_ledger.get(victim_id, []):
		var aid: int = int(aid_v)
		if aid != attacker_id and stats.has(aid):
			stats[aid]["a"] = int(stats[aid]["a"]) + 1
	assists_ledger.erase(victim_id)
	_round_kill_streak.erase(victim_id)

	var w: WeaponResource = WeaponRegistry.get_weapon(weapon_id)
	var wname: String = "DETONATION" if weapon_id == "bomb" else (w.display_name if w != null else weapon_id)
	var kname: String = "BOMB" if weapon_id == "bomb" else NetworkManager.get_player_name(attacker_id)
	var vname: String = victim.player_name
	var is_hs: bool = (hit_zone == GameEnums.HitZone.HEAD)

	if hud != null:
		hud.push_kill_feed(kname, wname, vname, is_hs)
		if attacker_id == NetworkManager.get_local_peer_id() and attacker_id != victim_id:
			var stk: int = int(_round_kill_streak.get(attacker_id, 0)) + 1
			_round_kill_streak[attacker_id] = stk
			_trigger_local_kill_fx(stk, is_hs, vname)
	if victim_id == NetworkManager.get_local_peer_id():
		if _buy_open:
			_close_buy_menu()
		if _smoke_tablet_open:
			_close_smoke_tablet()
		_start_death_cam(victim, attacker_id, death_hit_dir)
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_kill_event", [attacker_id, victim_id, kname, wname, vname, is_hs, stats, victim.health_comp.received_from, victim.health_comp.dealt_to, death_hit_dir, death_vel, death_impulse])
	if victim_id == NetworkManager.get_local_peer_id():
		_show_local_damage_report(victim.health_comp.received_from, victim.health_comp.dealt_to)

	# Deathmatch / Practice respawn timers
	if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH and not _dm_ended:
		_dm_respawn_timers[victim_id] = 2.2
		if attacker_id != victim_id and int(stats.get(attacker_id, {}).get("k", 0)) >= GameState.deathmatch_score_limit:
			_finish_deathmatch()
	elif GameState.is_offline_practice:
		_dm_respawn_timers[victim_id] = 1.5

func _show_local_damage_report(received: Dictionary, dealt: Dictionary) -> void:
	if hud == null:
		return
	var lines: Array[String] = ["DAMAGE REPORT"]
	lines.append("— Received —")
	if received.is_empty():
		lines.append("None")
	else:
		for aid_v: Variant in received.keys():
			var e: Dictionary = received[aid_v]
			lines.append("%s: %d (%d hits, %d HS)" % [NetworkManager.get_player_name(int(aid_v)), int(roundf(float(e["dmg"]))), int(e["hits"]), int(e["hs"])])
	lines.append("— Dealt —")
	if dealt.is_empty():
		lines.append("None")
	else:
		for vid_v: Variant in dealt.keys():
			var e: Dictionary = dealt[vid_v]
			lines.append("%s: %d (%d hits, %d HS)" % [NetworkManager.get_player_name(int(vid_v)), int(roundf(float(e["dmg"]))), int(e["hits"]), int(e["hs"])])
	_local_death_report = "\n".join(lines)
	hud.set_damage_report(true, _local_death_report)

# === DROPPED WEAPONS, UTILITY, & OBJECTIVE ===

func _on_player_dropped_weapon(p: PlayerController, entry: Dictionary, pos: Vector3, impulse: Vector3) -> void:
	if NetworkManager.is_server():
		_spawn_dropped_weapon(entry, pos, impulse, p.peer_id if p != null else -1)

func _spawn_dropped_weapon(entry: Dictionary, pos: Vector3, impulse: Vector3, dropper_id: int = -1) -> void:
	var did: int = _next_drop_id
	_next_drop_id += 1
	var dw: DroppedWeapon = DroppedWeapon.new()
	_entities_root.add_child(dw)
	dw.setup(did, str(entry["id"]), int(entry["mag"]), int(entry["reserve"]), pos, impulse, dropper_id)
	dropped_weapons[did] = dw
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_spawn_drop", [did, str(entry["id"]), int(entry["mag"]), int(entry["reserve"]), pos, impulse])

func _clear_dropped_weapons() -> void:
	for did_v: Variant in dropped_weapons.keys():
		var n: Node = dropped_weapons[did_v] as Node
		if is_instance_valid(n):
			n.queue_free()
	dropped_weapons.clear()
	if NetworkManager.is_network_active() and NetworkManager.is_server():
		_rpc_ready_peers(&"_rpc_clear_drops")

func _on_player_threw_utility(p: PlayerController, kind: int, origin: Vector3, dir: Vector3) -> void:
	if not NetworkManager.is_server():
		return
	if kind == GameEnums.UtilityType.HEAL:
		p.apply_heal_over_time(100.0, 4.0)
		_spawn_heal_fx_node(p.peer_id)
		if NetworkManager.is_network_active():
			_rpc_ready_peers(&"_rpc_spawn_heal_fx", [p.peer_id])
			if _can_rpc_to_peer(p.peer_id):
				_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())
		return
	var thrower_vel: Vector3 = p.velocity
	if kind == GameEnums.UtilityType.FLASH:
		_server_spawn_curveball(p.peer_id, origin, dir, -1.0, thrower_vel)
		if NetworkManager.is_network_active():
			_rpc_ready_peers(&"_rpc_spawn_curveball", [p.peer_id, origin, dir, -1.0, thrower_vel])
			if _can_rpc_to_peer(p.peer_id):
				_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())
		return
	var proj: UtilityProjectile = UtilityProjectile.new()
	_entities_root.add_child(proj)
	proj.setup(kind, p.peer_id, origin, dir, false, thrower_vel)
	proj.detonated.connect(_on_utility_detonated)
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_spawn_utility_fx", [kind, p.peer_id, origin, dir, false, thrower_vel])
		if _can_rpc_to_peer(p.peer_id):
			_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())

func _clear_active_utility_entities() -> void:
	_active_smokes.clear()
	if _entities_root != null:
		for child: Node in _entities_root.get_children():
			if child is SmokeCloud or child is MollyZone or child is DisruptionField or child is CurveballFlash or child is UtilityProjectile or child is HealFX:
				child.queue_free()
	if _smoke_tablet_open:
		_close_smoke_tablet()

func _toggle_equip_ability(utype: int) -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive:
		return
	if lp.equipped_ability == utype:
		lp.set_equipped_ability(GameEnums.UtilityType.NONE)
		return
	if lp.inventory.get_utility_count(utype) <= 0:
		AudioManager.play_2d("buy_error", -11.0)
		if hud != null:
			hud.show_banner("NO %s — BUY WITH [B]" % GameEnums.utility_name(utype).to_upper(), 1.3, UITheme.ACCENT_AMBER)
		return
	lp.set_equipped_ability(utype)
	AudioManager.play_2d("switch", -6.0, 1.15)

func _open_smoke_tablet() -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive or hud == null:
		return
	var charges: int = lp.inventory.get_utility_count(GameEnums.UtilityType.SMOKE)
	if charges <= 0:
		return
	_smoke_tablet_open = true
	_scoreboard_open = false
	_sync_input_and_mouse()
	var mates: Array[Dictionary] = []
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p != null and p != lp and p.team == lp.team and lp.team != GameEnums.Team.FREE_FOR_ALL:
			mates.append({"pos": p.global_position, "alive": p.health_comp.is_alive, "name": p.player_name})
	hud.smoke_tablet.open_tablet(map, charges, lp.global_position, lp.aim_yaw, mates, _collect_active_smoke_positions())

func _close_smoke_tablet() -> void:
	_smoke_tablet_open = false
	if hud != null:
		hud.smoke_tablet.close_tablet()
	_sync_input_and_mouse()

func _collect_active_smoke_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in range(_active_smokes.size() - 1, -1, -1):
		var s: Node3D = _active_smokes[i]
		if s == null or not is_instance_valid(s):
			_active_smokes.remove_at(i)
		else:
			out.append(s.global_position)
	return out

func _on_smoke_tablet_launch(positions: Array[Vector3]) -> void:
	_smoke_tablet_open = false
	_sync_input_and_mouse()
	if positions.is_empty():
		return
	if NetworkManager.is_server():
		_server_cast_smoke(NetworkManager.get_local_peer_id(), positions)
	else:
		_rpc_request_cast_smoke.rpc_id(1, positions)

func _ground_smoke_pos(raw_pos: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(raw_pos.x, 28.0, raw_pos.z), Vector3(raw_pos.x, -4.0, raw_pos.z), GameEnums.LAYER_WORLD)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"] as Vector3
	return Vector3(raw_pos.x, 0.0, raw_pos.z)

func _spawn_smoke_node(pos: Vector3, sky_drop: bool = true) -> void:
	var sc: SmokeCloud = SmokeCloud.new()
	_entities_root.add_child(sc)
	sc.setup(pos, 4.2, 16.0, sky_drop)
	_active_smokes.append(sc)

func _server_cast_smoke(pid: int, raw_positions: Array) -> void:
	var p: PlayerController = players.get(pid, null) as PlayerController
	if p == null or not p.health_comp.is_alive:
		return
	var final_positions: Array[Vector3] = []
	for pv: Variant in raw_positions:
		if final_positions.size() >= 3:
			break
		if not (pv is Vector3):
			continue
		var rp: Vector3 = pv as Vector3
		if not rp.is_finite():
			continue
		if not p.inventory.consume_utility(GameEnums.UtilityType.SMOKE):
			break
		var d2: Vector2 = Vector2(rp.x - p.global_position.x, rp.z - p.global_position.z)
		if d2.length() > SmokeTabletUI.MAX_DEPLOY_RANGE + 1.0:
			d2 = d2.normalized() * SmokeTabletUI.MAX_DEPLOY_RANGE
			rp = Vector3(p.global_position.x + d2.x, rp.y, p.global_position.z + d2.y)
		var gp: Vector3 = _ground_smoke_pos(rp)
		_spawn_smoke_node(gp, true)
		final_positions.append(gp)
	if not final_positions.is_empty() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_spawn_smoke", [final_positions])
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())

func _cast_curveball(curve_dir: float) -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive:
		return
	var fwd: Vector3 = -lp.get_aim_basis().z.normalized()
	var origin: Vector3 = lp.get_eye_position() + fwd * 0.55
	if NetworkManager.is_server():
		_server_cast_curveball(lp.peer_id, origin, fwd, curve_dir)
	else:
		_rpc_request_cast_curveball.rpc_id(1, origin, fwd, curve_dir)

func _server_spawn_curveball(thrower_id: int, origin: Vector3, dir: Vector3, curve_dir: float, thrower_velocity: Vector3 = Vector3.ZERO) -> void:
	var cb: CurveballFlash = CurveballFlash.new()
	_entities_root.add_child(cb)
	cb.setup(thrower_id, origin, dir, curve_dir, thrower_velocity)
	cb.detonated.connect(func(pos: Vector3, tid: int) -> void: _on_utility_detonated(GameEnums.UtilityType.FLASH, pos, tid))

func _server_cast_curveball(pid: int, origin: Vector3, dir: Vector3, curve_dir: float) -> void:
	var p: PlayerController = players.get(pid, null) as PlayerController
	if p == null or not p.health_comp.is_alive:
		return
	var eye_pos: Vector3 = p.get_eye_position()
	if not origin.is_finite() or origin.distance_to(eye_pos) > 2.5:
		origin = eye_pos
	var safe_dir: Vector3 = dir.normalized() if (dir.is_finite() and dir.length_squared() > 0.0001) else -p.get_aim_basis().z.normalized()
	if not p.inventory.consume_utility(GameEnums.UtilityType.FLASH):
		return
	var thrower_vel: Vector3 = p.velocity
	_server_spawn_curveball(pid, origin, safe_dir, curve_dir, thrower_vel)
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_spawn_curveball", [pid, origin, safe_dir, curve_dir, thrower_vel])
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())

func _cast_molly(is_lob: bool = false) -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive:
		return
	var fwd: Vector3 = -lp.get_aim_basis().z.normalized()
	var origin: Vector3 = lp.get_eye_position() + fwd * 0.55
	if NetworkManager.is_server():
		_server_cast_molly(lp.peer_id, origin, fwd, is_lob)
	else:
		_rpc_request_cast_molly.rpc_id(1, origin, fwd, is_lob)

func _server_cast_molly(pid: int, origin: Vector3, dir: Vector3, is_lob: bool = false) -> void:
	var p: PlayerController = players.get(pid, null) as PlayerController
	if p == null or not p.health_comp.is_alive:
		return
	var eye_pos: Vector3 = p.get_eye_position()
	if not origin.is_finite() or origin.distance_to(eye_pos) > 2.5:
		origin = eye_pos
	var safe_dir: Vector3 = dir.normalized() if (dir.is_finite() and dir.length_squared() > 0.0001) else -p.get_aim_basis().z.normalized()
	if not p.inventory.consume_utility(GameEnums.UtilityType.MOLLY):
		return
	var thrower_vel: Vector3 = p.velocity
	var proj: UtilityProjectile = UtilityProjectile.new()
	_entities_root.add_child(proj)
	proj.setup(GameEnums.UtilityType.MOLLY, pid, origin, safe_dir, is_lob, thrower_vel)
	proj.detonated.connect(_on_utility_detonated)
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_spawn_utility_fx", [GameEnums.UtilityType.MOLLY, pid, origin, safe_dir, is_lob, thrower_vel])
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())

func _find_healable_ally(caster: PlayerController) -> PlayerController:
	if caster == null or caster.team == GameEnums.Team.FREE_FOR_ALL:
		return null
	var eye: Vector3 = caster.get_eye_position()
	var fwd: Vector3 = -caster.get_aim_basis().z.normalized()
	var best: PlayerController = null
	var best_score: float = 0.88 # ~28 degree cone
	for pid_v: Variant in players.keys():
		var other: PlayerController = players[pid_v] as PlayerController
		if other == null or other == caster or not other.health_comp.is_alive:
			continue
		if other.team != caster.team or other.health_comp.health >= other.health_comp.max_health - 0.5:
			continue
		var to_other: Vector3 = other.get_eye_position() - eye
		var dist: float = to_other.length()
		if dist > 18.0 or dist < 0.01:
			continue
		var dot_v: float = fwd.dot(to_other / dist)
		if dot_v > best_score:
			best_score = dot_v
			best = other
	return best

func _cast_heal(prefer_ally: bool) -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive:
		return
	var target: PlayerController = lp
	if prefer_ally:
		var ally: PlayerController = _find_healable_ally(lp)
		if ally != null:
			target = ally
	var target_id: int = target.peer_id
	if NetworkManager.is_server():
		_server_cast_heal(lp.peer_id, target_id)
	else:
		_rpc_request_cast_heal.rpc_id(1, target_id)

func _spawn_heal_fx_node(target_id: int) -> void:
	var tp: PlayerController = players.get(target_id, null) as PlayerController
	if tp == null or not is_instance_valid(tp):
		return
	var fx: HealFX = HealFX.new()
	_entities_root.add_child(fx)
	fx.setup(tp, 4.0)
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("heal_cast", tp.global_position, -1.0, 1.0, 35.0)

func _server_cast_heal(pid: int, target_id: int) -> void:
	var caster: PlayerController = players.get(pid, null) as PlayerController
	var target: PlayerController = players.get(target_id, null) as PlayerController
	if caster == null or not caster.health_comp.is_alive:
		return
	if target == null or not target.health_comp.is_alive:
		target = caster
	if target != caster:
		if target.team != caster.team or caster.global_position.distance_to(target.global_position) > 20.0:
			target = caster
	# Don't waste heal orb if target is already full HP
	if target.health_comp.health >= target.health_comp.max_health - 0.5:
		if caster.health_comp.health < caster.health_comp.max_health - 0.5:
			target = caster
		else:
			if pid == NetworkManager.get_local_peer_id() and hud != null:
				hud.show_banner("ALREADY AT FULL HP", 1.2, UITheme.ACCENT_TEAL)
			return
	if not caster.inventory.consume_utility(GameEnums.UtilityType.HEAL):
		return
	target.apply_heal_over_time(100.0, 4.0)
	_spawn_heal_fx_node(target.peer_id)
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_spawn_heal_fx", [target.peer_id])
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, caster.inventory.to_dict())

func _on_utility_detonated(kind: int, pos: Vector3, thrower_id: int) -> void:
	var thrower: PlayerController = players.get(thrower_id, null) as PlayerController
	var thrower_team: int = thrower.team if thrower != null else GameEnums.Team.NONE
	match kind:
		GameEnums.UtilityType.SMOKE:
			_spawn_smoke_node(pos, false)
		GameEnums.UtilityType.DISRUPT:
			var df: DisruptionField = DisruptionField.new()
			_entities_root.add_child(df)
			df.setup(pos, 4.5, 7.5, thrower_id, thrower_team)
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("disrupt_pop", pos, -2.0, 1.0, 45.0)
		GameEnums.UtilityType.MOLLY:
			var mz: MollyZone = MollyZone.new()
			_entities_root.add_child(mz)
			mz.setup(pos, 4.2, 5.0, thrower_id, thrower_team)
			if NetworkManager.is_server():
				mz.set_damage_targets(players, map.practice_targets if map != null else [])
				mz.player_burned.connect(func(vid: int, _amt: float, att_id: int) -> void:
					if not is_instance_valid(self) or not is_inside_tree():
						return
					_record_assist(vid, att_id)
					var vp: PlayerController = players.get(vid, null) as PlayerController
					if vp != null and is_instance_valid(vp):
						_notify_hit_confirm(att_id, false, not vp.health_comp.is_alive)
						if NetworkManager.is_network_active():
							_rpc_ready_peers(&"_rpc_sync_health", [vid, vp.health_comp.health, vp.health_comp.armor, vp.health_comp.armor_type, vp.health_comp.is_alive])
				)
				mz.player_self_healed.connect(func(pid_h: int, _amt: float) -> void:
					if not is_instance_valid(self) or not is_inside_tree():
						return
					var hp_p: PlayerController = players.get(pid_h, null) as PlayerController
					if hp_p != null and is_instance_valid(hp_p):
						hp_p.heal_glow = 0.14
						if NetworkManager.is_network_active():
							_rpc_ready_peers(&"_rpc_sync_health", [pid_h, hp_p.health_comp.health, hp_p.health_comp.armor, hp_p.health_comp.armor_type, hp_p.health_comp.is_alive])
				)
				mz.target_burned.connect(func(_tn: Node3D, amt: float, killed: bool) -> void:
					if not is_instance_valid(self) or not is_inside_tree():
						return
					_practice_hits += 1
					_practice_last_dmg = amt
					if hud != null and thrower_id == NetworkManager.get_local_peer_id():
						hud.crosshair.trigger_hitmarker(false)
						if killed:
							var t_stk: int = (int(_round_kill_streak.get(1, 0)) % KillIndicatorUI.MAX_TIER) + 1
							_round_kill_streak[1] = t_stk
							_trigger_local_kill_fx(t_stk, false, "TARGET")
				)
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("molly_pop", pos, -1.0, 1.0, 48.0)
		GameEnums.UtilityType.FLASH:
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("flash_pop", pos, 0.0, 1.0, 50.0)
			if NetworkManager.is_server():
				var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
				for pid_v: Variant in players.keys():
					var p: PlayerController = players[pid_v] as PlayerController
					if p == null or not p.health_comp.is_alive:
						continue
					# Flash BOTH yourself and enemies within visible sightlines!
					var is_self: bool = (p.peer_id == thrower_id)
					if not is_self and not GameEnums.can_damage(thrower_team, p.team, thrower_id, p.peer_id):
						continue
					var eye_p: Vector3 = p.get_eye_position()
					var d: float = eye_p.distance_to(pos)
					if d > 34.0:
						continue
					if GameWorld.is_flash_line_blocked(space, eye_p, pos):
						continue
					var delta_flash: Vector3 = pos - eye_p
					var to_flash: Vector3 = delta_flash.normalized() if delta_flash.length_squared() > 0.0001 else Vector3.FORWARD
					var facing: float = (-p.get_aim_basis().z).dot(to_flash)
					var dist_f: float = clampf(1.0 - (d / 42.0), 0.35, 1.0)
					var face_f: float = 0.30 if facing <= -0.15 else lerpf(0.72, 1.0, clampf((facing + 0.15) / 0.65, 0.0, 1.0))
					var strength: float = clampf(dist_f * face_f * 1.15, 0.24, 1.0)
					p.apply_flash(strength, pos)
					if _can_rpc_to_peer(int(pid_v)) and not p.is_bot:
						_rpc_apply_flash.rpc_id(int(pid_v), strength, pos)

static func is_flash_line_blocked(space: PhysicsDirectSpaceState3D, eye_pos: Vector3, flash_pos: Vector3) -> bool:
	var mask: int = GameEnums.LAYER_WORLD | GameEnums.LAYER_SMOKE
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye_pos, flash_pos, mask)
	q.collide_with_areas = true
	q.collide_with_bodies = true
	if not space.intersect_ray(q).is_empty():
		return true
	# Reverse ray catches smoke domes containing eye_pos since hit_from_inside defaults to false,
	# while still allowing a flash popped inside the same hollow smoke dome to blind.
	var q_rev: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(flash_pos, eye_pos, mask)
	q_rev.collide_with_areas = true
	q_rev.collide_with_bodies = true
	return not space.intersect_ray(q_rev).is_empty()

func _on_player_interact_pulse(p: PlayerController, holding: bool) -> void:
	if not NetworkManager.is_server():
		return
	if not dropped_weapons.is_empty():
		# Clear dropper auto-pickup block once they move away from the weapon they dropped
		for did_v: Variant in dropped_weapons.keys():
			var dw_check: DroppedWeapon = dropped_weapons[did_v] as DroppedWeapon
			if dw_check != null and is_instance_valid(dw_check):
				dw_check.update_dropper_distance(p.peer_id, p.global_position.distance_to(dw_check.global_position))

	# 1. Pick up dropped weapons (manual on interact press, or auto-pickup into an empty slot)
	var is_busy_obj: bool = _is_player_locked_for_objective(p.peer_id)
	if not dropped_weapons.is_empty() and not is_busy_obj and p.health_comp.is_alive:
		if holding:
			for did_v: Variant in dropped_weapons.keys():
				var dw: DroppedWeapon = dropped_weapons[did_v] as DroppedWeapon
				if dw != null and is_instance_valid(dw) and dw.can_pickup() and p.global_position.distance_to(dw.global_position) <= 2.3:
					var picked_did: int = int(did_v)
					var prev: Dictionary = p.inventory.equip_weapon_id(dw.weapon_id, dw.mag, dw.reserve, true)
					if not prev.is_empty():
						_spawn_dropped_weapon(prev, p.get_eye_position(), Vector3(0, 1.5, 0), p.peer_id)
					dw.queue_free()
					dropped_weapons.erase(picked_did)
					if NetworkManager.is_network_active():
						_rpc_ready_peers(&"_rpc_remove_drop", [picked_did])
						if _can_rpc_to_peer(p.peer_id):
							_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())
					break
		else:
			for did_v: Variant in dropped_weapons.keys():
				var dw: DroppedWeapon = dropped_weapons[did_v] as DroppedWeapon
				if dw == null or not is_instance_valid(dw) or not dw.can_auto_pickup_for(p.peer_id):
					continue
				if p.global_position.distance_to(dw.global_position) > 2.3:
					continue
				var w_res: WeaponResource = WeaponRegistry.get_weapon(dw.weapon_id)
				if w_res == null:
					continue
				if w_res.slot != GameEnums.WeaponSlot.PRIMARY and w_res.slot != GameEnums.WeaponSlot.SECONDARY:
					continue
				if not p.inventory.get_slot_entry(w_res.slot).is_empty():
					continue
				var auto_did: int = int(did_v)
				var allow_auto_equip: bool = (p.peer_id != NetworkManager.get_local_peer_id()) or _get_setting_bool("auto_equip_best_weapon", true)
				var should_switch: bool = allow_auto_equip and (p.equipped_ability == GameEnums.UtilityType.NONE) and (
					w_res.slot == GameEnums.WeaponSlot.PRIMARY or p.inventory.primary.is_empty()
				)
				p.inventory.equip_weapon_id(dw.weapon_id, dw.mag, dw.reserve, should_switch)
				dw.queue_free()
				dropped_weapons.erase(auto_did)
				if NetworkManager.is_network_active():
					_rpc_ready_peers(&"_rpc_remove_drop", [auto_did])
					if _can_rpc_to_peer(p.peer_id):
						_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())
				break

	# 2. Objective pickup / deploy / disable
	if mode.has_objective():
		if obj_mgr.try_pickup(p.peer_id, p.team, p.global_position):
			p.inventory.has_objective = true
			if _can_rpc_to_peer(p.peer_id) and not p.is_bot:
				_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())
		var can_obj_interact: bool = (not mode.has_rounds()) or (round_mgr.phase == GameEnums.RoundPhase.ACTIVE or round_mgr.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED)
		if can_obj_interact:
			var site: String = map.is_in_site(p.global_position)
			obj_mgr.update_interaction(p.peer_id, p.team, p.global_position, holding, p.health_comp.is_alive, site, get_physics_process_delta_time())
		elif obj_mgr.interact_actor_id == p.peer_id:
			obj_mgr.cancel_interaction_for_actor(p.peer_id)

func _on_objective_deploy_started(_actor_id: int, pos: Vector3) -> void:
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_plant_start", pos, 1.0, 1.0, 50.0)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_obj_event", ["plant_start", pos, "", 0.0, _actor_id])

func _on_objective_deployed(deployer_id: int, site: String, pos: Vector3) -> void:
	if NetworkManager.is_server():
		round_mgr.notify_objective_deployed()
		if mode.has_economy():
			economy_mgr.reward_plant(deployer_id)
		if players.has(deployer_id):
			var dp: PlayerController = players[deployer_id] as PlayerController
			if dp != null and is_instance_valid(dp):
				dp.inventory.has_objective = false
				if dp.inventory.active_slot == GameEnums.WeaponSlot.OBJECTIVE:
					dp.inventory.active_slot = GameEnums.WeaponSlot.PRIMARY if not dp.inventory.primary.is_empty() else GameEnums.WeaponSlot.SECONDARY
					dp.inventory.inventory_changed.emit()
				if _can_rpc_to_peer(deployer_id) and not dp.is_bot:
					_rpc_sync_inventory.rpc_id(deployer_id, dp.inventory.to_dict())
		_sync_match_meta()
		if NetworkManager.is_network_active():
			_rpc_ready_peers(&"_rpc_obj_event", ["planted", pos, site, 0.0, deployer_id])
	if hud != null:
		hud.show_banner("BOMB PLANTED — SITE %s" % site, 3.0, Color(1.0, 0.35, 0.25))
		if deployer_id == NetworkManager.get_local_peer_id():
			hud.trigger_objective_complete_burst("PLANTED", Color(1.0, 0.56, 0.20))
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_planted", pos, 3.0, 1.0, 75.0)

func _on_objective_disable_started(_actor_id: int, pos: Vector3, from_half: bool) -> void:
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_defuse_start", pos, 2.5, 1.22 if from_half else 1.0, 62.0)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_obj_event", ["defuse_start", pos, "", 1.0 if from_half else 0.0, _actor_id])

func _on_objective_half_disabled(actor_id: int, pos: Vector3) -> void:
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_half_defuse", pos, 2.5, 1.0, 60.0)
	if hud != null:
		var lp: PlayerController = _get_local_player()
		if lp != null and lp.team == GameEnums.Team.DEFENDERS:
			hud.show_banner("HALF DEFUSED — 50% CHECKPOINT SAVED", 2.0, Color(0.18, 0.96, 0.72))
		if actor_id == NetworkManager.get_local_peer_id():
			hud.trigger_objective_half_flash()
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_obj_event", ["half_defused", pos, "", 0.5, actor_id])

func _on_objective_disabled(disabler_id: int) -> void:
	var pos: Vector3 = obj_mgr.deployed_pos
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_defused", pos, 3.0, 1.0, 75.0)
	if hud != null:
		hud.show_banner("BOMB DEFUSED", 3.0, UITheme.ACCENT_BLUE)
		if disabler_id == NetworkManager.get_local_peer_id():
			hud.trigger_objective_complete_burst("DEFUSED", Color(0.22, 0.88, 1.0))
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_obj_event", ["defused", pos, "", 1.0, disabler_id])

func _on_objective_detonated() -> void:
	var pos: Vector3 = obj_mgr.deployed_pos
	_active_blast = true
	_blast_pos = pos
	_blast_elapsed = 0.0
	_blast_killed_ids.clear()
	_play_objective_explosion_fx(pos)
	if hud != null:
		hud.show_banner("BOMB DETONATED", 3.0, UITheme.ACCENT)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_obj_event", ["detonated", pos, "", 1.0, -1])

func _step_objective_blast(delta: float) -> void:
	_blast_elapsed += delta
	var radius: float = ObjectiveExplosionFX.get_radius_at(_blast_elapsed)
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		if _blast_killed_ids.has(pid):
			continue
		var p: PlayerController = players[pid] as PlayerController
		if p == null or not p.health_comp.is_alive:
			continue
		if p.global_position.distance_to(_blast_pos) <= radius:
			_blast_killed_ids[pid] = true
			var away: Vector3 = p.global_position - _blast_pos
			away.y = 0.0
			p._last_hit_dir = away.normalized() if away.length_squared() > 0.001 else Vector3.BACK
			p._last_hit_impulse = 4.5
			p.health_comp.apply_damage(999.0, -1, "bomb", GameEnums.HitZone.BODY)
			if NetworkManager.is_network_active():
				_rpc_ready_peers(&"_rpc_sync_health", [pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive])
	if _blast_elapsed >= ObjectiveExplosionFX.EXPAND_DURATION:
		_active_blast = false

func _play_objective_explosion_fx(pos: Vector3) -> void:
	if GameState.is_dedicated_server:
		return
	AudioManager.play_3d("obj_explode", pos, 5.5, 0.95, 110.0)
	ObjectiveExplosionFX.spawn(_fx_root, pos)
	var lp: PlayerController = _get_local_player()
	var dist: float = lp.global_position.distance_to(pos) if lp != null else 10.0
	var intensity: float = clampf(1.0 - (dist / 42.0), 0.25, 1.0)
	if lp != null and lp.health_comp.is_alive:
		lp.trigger_blast_shake(intensity)

func _on_objective_beep(pos: Vector3, urgency: float) -> void:
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_beep", pos, -2.0 + urgency * 4.0, 1.0 + urgency * 0.45, 60.0)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_obj_beep", [pos, urgency])

func _on_interact_progress(actor_id: int, kind: String, progress: float) -> void:
	var half: bool = obj_mgr.disable_halfway_reached if obj_mgr != null else false
	var rem: float = obj_mgr.get_remaining_interaction_time() if obj_mgr != null else -1.0
	if actor_id == NetworkManager.get_local_peer_id() and hud != null:
		hud.update_interact(not kind.is_empty(), kind, progress, half, rem)
	elif NetworkManager.is_network_active() and NetworkManager.is_server():
		var p: PlayerController = players.get(actor_id, null) as PlayerController
		if p != null and is_instance_valid(p) and not p.is_bot and _can_rpc_to_peer(actor_id):
			_rpc_interact_progress.rpc_id(actor_id, kind, progress, half, rem)

func _on_practice_target_hit(_dmg: float, _hz: int, _killed: bool) -> void:
	pass

# === BUYING / ECONOMY (SERVER VALIDATED) ===

func _on_buy_weapon_ui(wid: String) -> void:
	if NetworkManager.is_server():
		var res: String = _server_buy_weapon(NetworkManager.get_local_peer_id(), wid)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "weapon"))
	else:
		_rpc_request_buy_weapon.rpc_id(1, wid)

func _on_buy_armor_ui(armor_type: int) -> void:
	if NetworkManager.is_server():
		var res: String = _server_buy_armor(NetworkManager.get_local_peer_id(), armor_type)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "armor"))
	else:
		_rpc_request_buy_armor.rpc_id(1, armor_type)

func _on_buy_utility_ui(utype: int) -> void:
	if NetworkManager.is_server():
		var res: String = _server_buy_utility(NetworkManager.get_local_peer_id(), utype)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "utility"))
	else:
		_rpc_request_buy_utility.rpc_id(1, utype)

func _on_sell_weapon_ui(wid: String) -> void:
	if NetworkManager.is_server():
		var res: String = _server_sell_weapon(NetworkManager.get_local_peer_id(), wid)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "refund"))
	else:
		_rpc_request_sell_weapon.rpc_id(1, wid)

func _on_sell_armor_ui(armor_type: int) -> void:
	if NetworkManager.is_server():
		var res: String = _server_sell_armor(NetworkManager.get_local_peer_id(), armor_type)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "refund"))
	else:
		_rpc_request_sell_armor.rpc_id(1, armor_type)

func _on_sell_utility_ui(utype: int) -> void:
	if NetworkManager.is_server():
		var res: String = _server_sell_utility(NetworkManager.get_local_peer_id(), utype)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "refund"))
	else:
		_rpc_request_sell_utility.rpc_id(1, utype)

func _on_refund_ui() -> void:
	if NetworkManager.is_server():
		var res: String = _server_refund(NetworkManager.get_local_peer_id())
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res, _build_local_buy_state(lp), _classify_buy_sound(res, "refund"))
	else:
		_rpc_request_refund.rpc_id(1)

func _classify_buy_sound(msg: String, success_kind: String) -> String:
	var low: String = msg.to_lower()
	if low.contains("insufficient") or low.contains("cannot") or low.contains("ended") or low.contains("return") or low.contains("invalid") or low.contains("already") or low.contains("maximum") or low.contains("nothing") or low.contains("n/a") or low.contains("heavy shields") or low.contains("not owned") or low.contains("not equipped"):
		return "error"
	return success_kind

func _on_team_buy_ping(wname: String) -> void:
	NetworkManager.send_chat("Requesting %s!" % wname)

func _can_player_buy(p: PlayerController) -> String:
	if p == null or not p.health_comp.is_alive:
		return "Cannot buy while eliminated."
	if mode.allow_all_weapons():
		return ""
	if round_mgr.phase != GameEnums.RoundPhase.PREPARATION:
		return "Buy phase has ended."
	if not map.is_in_spawn_area(p.global_position, p.team):
		return "Return to spawn area to buy."
	return ""

func _server_buy_weapon(pid: int, wid: String) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w == null or w.slot == GameEnums.WeaponSlot.MELEE:
		return "Invalid weapon."
	var cur_slot_entry: Dictionary = p.inventory.get_slot_entry(w.slot)
	var cur_id: String = str(cur_slot_entry.get("id", ""))
	if cur_id == w.id:
		var cur_mag: int = int(cur_slot_entry.get("mag", w.magazine_size))
		var cur_reserve: int = int(cur_slot_entry.get("reserve", w.reserve_ammo))
		var ammo_used: bool = (cur_mag < w.magazine_size or cur_reserve < w.reserve_ammo)
		if ammo_used:
			p.inventory.equip_weapon_id(w.id, w.magazine_size, w.reserve_ammo, true)
			if NetworkManager.is_network_active() and _can_rpc_to_peer(pid):
				_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
			return "Rebought %s." % w.display_name
		p.inventory.switch_slot(w.slot)
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		return "%s already equipped." % w.display_name
	if not mode.allow_all_weapons():
		if not economy_mgr.try_spend(pid, w.cost):
			return "Insufficient credits ($%d needed)." % w.cost
		p.inventory.prep_purchases.append({"kind": "weapon", "slot": w.slot, "cost": w.cost, "id": w.id, "prev_id": cur_id})
	p.inventory.equip_weapon_id(w.id, -1, -1, true)
	if NetworkManager.is_network_active():
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Equipped %s." % w.display_name

func _server_buy_armor(pid: int, armor_type: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	var prev_type: int = p.health_comp.armor_type
	var prev_armor: float = p.health_comp.armor
	var target_max: float = p.health_comp.heavy_armor_value if armor_type == GameEnums.ArmorType.HEAVY else p.health_comp.light_armor_value
	if prev_type == armor_type and prev_armor >= target_max - 0.1:
		return "Shields already equipped."
	if not mode.allow_all_weapons() and armor_type == GameEnums.ArmorType.LIGHT and prev_type == GameEnums.ArmorType.HEAVY:
		return "Heavy shields already active."
	var cost: int = EconomyManager.get_armor_cost(armor_type)
	var is_upgrade: bool = (not mode.allow_all_weapons() and armor_type == GameEnums.ArmorType.HEAVY and prev_type == GameEnums.ArmorType.LIGHT)
	if is_upgrade:
		cost = maxi(0, EconomyManager.get_armor_cost(GameEnums.ArmorType.HEAVY) - EconomyManager.get_armor_cost(GameEnums.ArmorType.LIGHT))
	if not mode.allow_all_weapons():
		if not economy_mgr.try_spend(pid, cost):
			return "Insufficient credits ($%d needed)." % cost
		p.inventory.prep_purchases.append({"kind": "armor", "cost": cost, "prev_type": prev_type, "prev_armor": prev_armor})
	p.health_comp.set_armor(armor_type)
	if NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_sync_health", [pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive])
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Upgraded to Heavy Shields." if is_upgrade else ("Heavy Shields equipped." if armor_type == GameEnums.ArmorType.HEAVY else "Light Shields equipped.")

func _server_buy_utility(pid: int, utype: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	var cost: int = GameEnums.utility_cost(utype)
	var max_c: int = GameEnums.utility_max_charges(utype)
	if max_c <= 0:
		return "Invalid ability."
	if p.inventory.get_utility_count(utype) >= max_c:
		return "Maximum %s carried." % GameEnums.utility_name(utype)
	if not mode.allow_all_weapons():
		if not economy_mgr.try_spend(pid, cost):
			return "Insufficient credits ($%d needed)." % cost
		p.inventory.prep_purchases.append({"kind": "utility", "utype": utype, "cost": cost})
	p.inventory.add_utility(utype, 1)
	if NetworkManager.is_network_active():
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Bought %s." % GameEnums.utility_name(utype)

func _server_sell_weapon(pid: int, wid: String) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w == null or w.slot == GameEnums.WeaponSlot.MELEE:
		return "Invalid weapon."
	var cur_slot_entry: Dictionary = p.inventory.get_slot_entry(w.slot)
	if str(cur_slot_entry.get("id", "")) != w.id:
		return "%s not owned." % w.display_name
	if w.slot == GameEnums.WeaponSlot.SECONDARY and w.id == WeaponRegistry.get_default_secondary():
		return "Cannot sell default sidearm."
	if mode.allow_all_weapons():
		if w.slot == GameEnums.WeaponSlot.PRIMARY:
			p.inventory.primary = {}
			if p.inventory.active_slot == GameEnums.WeaponSlot.PRIMARY:
				p.inventory.active_slot = GameEnums.WeaponSlot.SECONDARY if not p.inventory.secondary.is_empty() else GameEnums.WeaponSlot.MELEE
		else:
			p.inventory.equip_weapon_id(WeaponRegistry.get_default_secondary(), -1, -1, true)
		p.inventory.inventory_changed.emit()
		if NetworkManager.is_network_active() and _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		return "Sold %s." % w.display_name
	var found_idx: int = -1
	for i: int in range(p.inventory.prep_purchases.size() - 1, -1, -1):
		var entry: Dictionary = p.inventory.prep_purchases[i]
		if str(entry.get("kind", "")) == "weapon" and str(entry.get("id", "")) == w.id:
			found_idx = i
			break
	if found_idx < 0:
		return "Cannot sell carried weapon."
	var entry: Dictionary = p.inventory.prep_purchases[found_idx]
	p.inventory.prep_purchases.remove_at(found_idx)
	var cost: int = int(entry.get("cost", 0))
	economy_mgr.add_credits(pid, cost)
	var prev_id: String = str(entry.get("prev_id", ""))
	if w.slot == GameEnums.WeaponSlot.PRIMARY:
		if not prev_id.is_empty():
			p.inventory.equip_weapon_id(prev_id, -1, -1, true)
		else:
			p.inventory.primary = {}
			if p.inventory.active_slot == GameEnums.WeaponSlot.PRIMARY:
				p.inventory.active_slot = GameEnums.WeaponSlot.SECONDARY if not p.inventory.secondary.is_empty() else GameEnums.WeaponSlot.MELEE
	else:
		var fallback_id: String = prev_id if not prev_id.is_empty() else WeaponRegistry.get_default_secondary()
		p.inventory.equip_weapon_id(fallback_id, -1, -1, true)
	p.inventory.inventory_changed.emit()
	if NetworkManager.is_network_active():
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Sold %s (+$%d)." % [w.display_name, cost]

func _server_sell_armor(pid: int, armor_type: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	if p.health_comp.armor_type != armor_type or p.health_comp.armor <= 0.0:
		return "Shields not equipped."
	if mode.allow_all_weapons():
		p.health_comp.set_armor(GameEnums.ArmorType.NONE)
		if NetworkManager.is_network_active():
			_rpc_ready_peers(&"_rpc_sync_health", [pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive])
		return "Sold Shields."
	var found_idx: int = -1
	for i: int in range(p.inventory.prep_purchases.size() - 1, -1, -1):
		if str(p.inventory.prep_purchases[i].get("kind", "")) == "armor":
			found_idx = i
			break
	if found_idx < 0:
		return "Cannot sell carried shields."
	var entry: Dictionary = p.inventory.prep_purchases[found_idx]
	p.inventory.prep_purchases.remove_at(found_idx)
	var cost: int = int(entry.get("cost", 0))
	economy_mgr.add_credits(pid, cost)
	var prev_type: int = int(entry.get("prev_type", GameEnums.ArmorType.NONE))
	var prev_armor: float = float(entry.get("prev_armor", 0.0))
	p.health_comp.sync_state(p.health_comp.health, prev_armor, prev_type, p.health_comp.is_alive)
	if NetworkManager.is_network_active():
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_health", [pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive])
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Sold Shields (+$%d)." % cost

func _server_sell_utility(pid: int, utype: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	if p.inventory.get_utility_count(utype) <= 0:
		return "%s not owned." % GameEnums.utility_name(utype)
	if mode.allow_all_weapons():
		p.inventory.consume_utility(utype)
		if NetworkManager.is_network_active() and _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		return "Sold %s." % GameEnums.utility_name(utype)
	var found_idx: int = -1
	for i: int in range(p.inventory.prep_purchases.size() - 1, -1, -1):
		var entry: Dictionary = p.inventory.prep_purchases[i]
		if str(entry.get("kind", "")) == "utility" and int(entry.get("utype", -1)) == utype:
			found_idx = i
			break
	if found_idx < 0:
		return "Cannot sell carried ability."
	var entry: Dictionary = p.inventory.prep_purchases[found_idx]
	p.inventory.prep_purchases.remove_at(found_idx)
	var cost: int = int(entry.get("cost", 0))
	economy_mgr.add_credits(pid, cost)
	p.inventory.consume_utility(utype)
	if NetworkManager.is_network_active():
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Sold %s (+$%d)." % [GameEnums.utility_name(utype), cost]

func _server_refund(pid: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	if mode.allow_all_weapons():
		return "Refunds N/A in free mode."
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	if p.inventory.prep_purchases.is_empty():
		return "Nothing to refund."
	var last: Dictionary = p.inventory.prep_purchases.pop_back() as Dictionary
	var cost: int = int(last.get("cost", 0))
	economy_mgr.add_credits(pid, cost)
	match str(last.get("kind", "")):
		"weapon":
			var prev_id: String = str(last.get("prev_id", ""))
			if int(last.get("slot", -1)) == GameEnums.WeaponSlot.PRIMARY:
				if not prev_id.is_empty():
					p.inventory.equip_weapon_id(prev_id, -1, -1, true)
				else:
					p.inventory.primary = {}
					p.inventory.active_slot = GameEnums.WeaponSlot.SECONDARY
			else:
				var fallback_id: String = prev_id if not prev_id.is_empty() else WeaponRegistry.get_default_secondary()
				p.inventory.equip_weapon_id(fallback_id, -1, -1, true)
			p.inventory.inventory_changed.emit()
		"armor":
			var prev_type: int = int(last.get("prev_type", GameEnums.ArmorType.NONE))
			var prev_armor: float = float(last.get("prev_armor", 0.0))
			p.health_comp.sync_state(p.health_comp.health, prev_armor, prev_type, p.health_comp.is_alive)
		"utility":
			p.inventory.consume_utility(int(last.get("utype", 0)))
	if NetworkManager.is_network_active():
		if _can_rpc_to_peer(pid):
			_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_ready_peers(&"_rpc_sync_health", [pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive])
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])
	return "Refunded $%d." % cost

func _build_local_buy_state(p: PlayerController) -> Dictionary:
	var streak: int = int(economy_mgr.team_loss_streak.get(p.team, 0))
	var loss_pay: int = 0
	if not GameState.loss_rewards.is_empty():
		var next_idx: int = clampi(streak, 0, GameState.loss_rewards.size() - 1)
		loss_pay = GameState.loss_rewards[next_idx]
	var min_next: int = clampi(economy_mgr.get_credits(p.peer_id) + loss_pay, 0, GameState.max_credits)
	var can_buy_now: bool = _can_player_buy(p).is_empty()
	var ref_weapons: Dictionary = {}
	var ref_armor: bool = false
	var ref_utils: Dictionary = {}
	for entry: Dictionary in p.inventory.prep_purchases:
		var k: String = str(entry.get("kind", ""))
		if k == "weapon":
			ref_weapons[str(entry.get("id", ""))] = true
		elif k == "armor":
			ref_armor = true
		elif k == "utility":
			var ut: int = int(entry.get("utype", 0))
			ref_utils[ut] = int(ref_utils.get(ut, 0)) + 1
	var last_cost: int = int(p.inventory.prep_purchases.back().get("cost", 0)) if not p.inventory.prep_purchases.is_empty() else 0
	return {
		"can_buy": can_buy_now,
		"min_next_round": min_next,
		"primary_id": str(p.inventory.primary.get("id", "")),
		"secondary_id": str(p.inventory.secondary.get("id", "")),
		"primary_mag": int(p.inventory.primary.get("mag", -1)),
		"primary_reserve": int(p.inventory.primary.get("reserve", -1)),
		"secondary_mag": int(p.inventory.secondary.get("mag", -1)),
		"secondary_reserve": int(p.inventory.secondary.get("reserve", -1)),
		"armor_type": p.health_comp.armor_type,
		"armor": p.health_comp.armor,
		"utility": p.inventory.utility.duplicate(),
		"refundable_count": p.inventory.prep_purchases.size(),
		"refundable_last_cost": last_cost,
		"refundable_weapons": ref_weapons,
		"refundable_armor": ref_armor,
		"refundable_utils": ref_utils,
	}

func _build_teammate_buy_info(team: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var local_pid: int = NetworkManager.get_local_peer_id()
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p != null and is_instance_valid(p) and p.team == team:
			var w: WeaponResource = p.inventory.get_active_weapon()
			out.append({
				"name": p.player_name,
				"credits": economy_mgr.get_credits(p.peer_id),
				"weapon": w.display_name if w != null else "None",
				"armor": int(ceilf(p.health_comp.armor)),
				"armor_type": p.health_comp.armor_type,
				"is_local": p.peer_id == local_pid,
			})
	return out

# === SPECTATING & DEATH CAMERA ===

func _start_death_cam(victim: PlayerController, attacker_id: int, hit_dir: Vector3) -> void:
	if victim == null or GameState.is_dedicated_server:
		return
	_death_cam_active = true
	_death_cam_timer = 0.0
	_death_cam_victim_id = victim.peer_id
	if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
		_death_cam_duration = 2.1
	elif GameState.is_offline_practice:
		_death_cam_duration = 1.45
	else:
		_death_cam_duration = 2.15

	# Capture eye position & view forward for a seamless, tame pullback instead of an abrupt cut
	_death_cam_start_pos = victim.camera.global_position if victim.camera != null else victim.get_eye_position()
	_death_cam_start_fov = victim.camera.fov if victim.camera != null else SettingsManager.LOCKED_HORIZONTAL_FOV
	var fwd_start: Vector3 = -victim.get_aim_basis().z.normalized()
	_death_cam_start_look = _death_cam_start_pos + fwd_start * 3.0
	_death_cam_tilt_sign = 1.0 if (hit_dir.dot(victim.get_aim_basis().x) >= 0.0) else -1.0

	# Place the camera opposite the killer / behind the player with a calm 3/4 framing
	if victim.viewmodel != null:
		victim.viewmodel.visible = false
	if hud != null:
		hud.set_crosshair_suppressed(true)
	if _spectate_camera != null:
		_spectate_camera.global_position = _death_cam_start_pos
		_spectate_camera.fov = _death_cam_start_fov
		if _death_cam_start_pos.distance_squared_to(_death_cam_start_look) > 0.001:
			_spectate_camera.look_at(_death_cam_start_look, Vector3.UP)
		_spectate_camera.current = true
	var back_dir: Vector3 = Vector3.ZERO
	if attacker_id >= 0 and attacker_id != victim.peer_id and players.has(attacker_id):
		var att: PlayerController = players[attacker_id] as PlayerController
		if att != null:
			var away_from_att: Vector3 = victim.global_position - att.global_position
			away_from_att.y = 0.0
			if away_from_att.length_squared() > 0.04:
				back_dir = away_from_att.normalized()
	if back_dir.length_squared() < 0.01:
		var hd: Vector3 = Vector3(hit_dir.x, 0.0, hit_dir.z)
		if hd.length_squared() > 0.01:
			back_dir = hd.normalized()
		else:
			back_dir = Basis(Vector3.UP, victim.aim_yaw) * Vector3(0.0, 0.0, 1.0)
	var side_dir: Vector3 = Vector3(-back_dir.z, 0.0, back_dir.x)
	_death_cam_back_dir = (back_dir + side_dir * 0.28).normalized()

func _stop_death_cam() -> void:
	_death_cam_active = false
	_death_cam_timer = 0.0
	_death_cam_victim_id = -1
	if _spectate_camera != null:
		_spectate_camera.rotation.z = 0.0
		_spectate_camera.fov = SettingsManager.LOCKED_HORIZONTAL_FOV

func _update_death_cam(dt: float, lp: PlayerController) -> void:
	if not _death_cam_active or _spectate_camera == null or lp == null:
		return
	_death_cam_timer += clampf(dt, 0.001, 0.05)
	var t: float = clampf(_death_cam_timer / maxf(0.25, _death_cam_duration), 0.0, 1.0)
	# Smooth cubic ease-out pullback from eye height down to a grounded 3/4 view
	var ease_pos: float = 1.0 - pow(1.0 - t, 3.0)
	var ease_look: float = 1.0 - pow(1.0 - t, 2.4)

	var focus_pos: Vector3 = lp.visual.get_corpse_focus_world_pos() if lp.visual != null else (lp.global_position + Vector3(0.0, 0.45, 0.0))
	var cam_height: float = lerpf(1.42, 0.90, ease_pos)
	var cam_dist: float = lerpf(2.85, 2.42, ease_pos)
	var orbit_pos: Vector3 = focus_pos + _death_cam_back_dir * cam_dist + Vector3(0.0, cam_height, 0.0)
	var desired_pos: Vector3 = _death_cam_start_pos.lerp(orbit_pos, ease_pos)

	# Keep camera from clipping behind walls or ceilings
	if get_world_3d() != null:
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var ray_origin: Vector3 = focus_pos + Vector3(0.0, 0.35, 0.0)
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, desired_pos, GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER)
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var hit_p: Vector3 = hit["position"] as Vector3
			var hit_n: Vector3 = hit["normal"] as Vector3
			desired_pos = hit_p + hit_n * 0.28

	_spectate_camera.current = true
	_spectate_camera.global_position = desired_pos
	_spectate_camera.fov = lerpf(_death_cam_start_fov, SettingsManager.LOCKED_HORIZONTAL_FOV, ease_pos)
	var body_target: Vector3 = focus_pos + Vector3(0.0, lerpf(0.22, 0.02, ease_pos), 0.0)
	var look_target: Vector3 = _death_cam_start_look.lerp(body_target, ease_look)
	if desired_pos.distance_squared_to(look_target) > 0.001:
		_spectate_camera.look_at(look_target, Vector3.UP)
	# Subtle, tame initial tilt (peaks ~3.2° then levels back gently — zero dizzy spin)
	var tilt_env: float = sin(minf(t * 2.2, 1.0) * PI * 0.5) * pow(1.0 - t, 1.45)
	_spectate_camera.rotation.z = deg_to_rad(3.2 * _death_cam_tilt_sign * tilt_env)

	if _death_cam_timer >= _death_cam_duration and mode.has_rounds():
		_spectate_camera.rotation.z = 0.0
		_death_cam_active = false

func _set_spectated_target(sp: PlayerController) -> void:
	if _active_spectated_player == sp:
		return
	if _active_spectated_player != null and is_instance_valid(_active_spectated_player):
		_active_spectated_player.set_spectated(false)
	_active_spectated_player = sp
	if _active_spectated_player != null and is_instance_valid(_active_spectated_player):
		_active_spectated_player.set_spectated(true)

func _cycle_spectator(dir: int) -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null:
		return
	var mates: Array[int] = []
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p.peer_id != lp.peer_id and p.team == lp.team and p.health_comp.is_alive:
			mates.append(p.peer_id)
	if mates.is_empty():
		_spectated_id = -1
		return
	_spectate_index = posmod(_spectate_index + dir, mates.size())
	_spectated_id = mates[_spectate_index]

# === HUD UPDATE ===

func _update_hud_frame(dt: float = -1.0) -> void:
	if hud == null:
		return
	var frame_dt: float = dt if dt >= 0.0 else get_physics_process_delta_time()
	var lp: PlayerController = _get_local_player()
	if lp == null:
		return

	# Hollow smokes use opaque 3D inner backfaces so gun/players inside stay fully visible
	hud.set_smoke_blind(0.0)

	var abil_hint: String = ""
	if lp.health_comp.is_alive and lp.equipped_ability != GameEnums.UtilityType.NONE:
		match lp.equipped_ability:
			GameEnums.UtilityType.FLASH:
				abil_hint = "CURVEBALL  —  ◄ [LMB] Curve Left   •   [RMB] Curve Right ►"
			GameEnums.UtilityType.MOLLY:
				abil_hint = "HOT HANDS  —  [LMB] Throw Far   •   [RMB] Short Lob"
			GameEnums.UtilityType.HEAL:
				var h_ally: PlayerController = _find_healable_ally(lp)
				if h_ally != null:
					abil_hint = "HEALING ORB  —  [LMB] Heal %s   •   [RMB] Self-Heal" % h_ally.player_name
				else:
					abil_hint = "HEALING ORB  —  [LMB] Self-Heal   •   [RMB] Self-Heal"
	hud.update_abilities(lp.inventory.utility, lp.equipped_ability, abil_hint)

	# 3rd-person panning-down death cam (temporary for the dead player) & 1st-person spectating
	if not lp.health_comp.is_alive:
		if _death_cam_active:
			_set_spectated_target(null)
			hud.set_crosshair_suppressed(true)
			_update_death_cam(frame_dt, lp)
			if mode.has_rounds():
				hud.set_spectator(true, "ELIMINATED   [A/D to spectate]")
			else:
				hud.set_spectator(true, "ELIMINATED — RESPAWNING...")
		elif mode.has_rounds():
			var cur_sp: PlayerController = players.get(_spectated_id, null) as PlayerController if _spectated_id >= 0 else null
			if cur_sp == null or not is_instance_valid(cur_sp) or not cur_sp.health_comp.is_alive:
				_cycle_spectator(1)
			var sp: PlayerController = players.get(_spectated_id, null) as PlayerController if _spectated_id >= 0 else null
			if sp != null and is_instance_valid(sp):
				_spectate_camera.current = false
				_set_spectated_target(sp)
				hud.set_crosshair_suppressed(false)
				hud.set_spectator(true, "SPECTATING: %s  (HP %d)   [A/D switch]" % [sp.player_name, int(ceilf(sp.health_comp.health))])
			else:
				_set_spectated_target(null)
				hud.set_crosshair_suppressed(true)
				hud.set_spectator(true, "WAITING FOR NEXT ROUND...")
		else:
			_set_spectated_target(null)
			hud.set_crosshair_suppressed(true)
	else:
		if _death_cam_active:
			_stop_death_cam()
		_set_spectated_target(null)
		_spectate_camera.current = false
		if lp.camera != null:
			lp.camera.current = true
		hud.set_crosshair_suppressed(false)
		hud.set_spectator(false)

	var view_p: PlayerController = _active_spectated_player if (_active_spectated_player != null and is_instance_valid(_active_spectated_player)) else lp
	hud.set_flash(view_p.flash_amount, view_p.flash_screen_uv, view_p.flash_seed)
	hud.set_heal_glow(view_p.heal_glow)
	if view_p != lp and view_p.weapon_ctrl != null:
		hud.crosshair.set_error_state(
			view_p.weapon_ctrl.movement_spread_deg,
			view_p.weapon_ctrl.fire_spread,
			view_p.weapon_ctrl.current_spread_deg,
			view_p.weapon_ctrl.is_scoped,
			view_p.weapon_ctrl.zoom_level
		)

	var w: WeaponResource = view_p.weapon_ctrl.current_weapon
	hud.update_vitals(
		view_p.health_comp.health,
		view_p.health_comp.armor,
		economy_mgr.get_credits(view_p.peer_id),
		w.display_name if w != null else "None",
		view_p.weapon_ctrl.mag,
		view_p.weapon_ctrl.reserve,
		view_p.weapon_ctrl.infinite_ammo,
		view_p.inventory.get_utility_count(GameEnums.UtilityType.SMOKE),
		view_p.inventory.get_utility_count(GameEnums.UtilityType.FLASH),
		view_p.inventory.get_utility_count(GameEnums.UtilityType.DISRUPT)
	)

	var p_id: String = str(view_p.inventory.primary.get("id", "")) if not view_p.inventory.primary.is_empty() else ""
	var s_id: String = str(view_p.inventory.secondary.get("id", "")) if not view_p.inventory.secondary.is_empty() else ""
	var m_id: String = str(view_p.inventory.melee.get("id", "knife")) if not view_p.inventory.melee.is_empty() else "knife"
	var p_res: WeaponResource = WeaponRegistry.get_weapon(p_id) if not p_id.is_empty() else null
	var s_res: WeaponResource = WeaponRegistry.get_weapon(s_id) if not s_id.is_empty() else null
	var carrying_bomb: bool = mode.has_objective() and obj_mgr.carrier_id == view_p.peer_id
	var act_slot: int = -1 if view_p.equipped_ability != GameEnums.UtilityType.NONE else view_p.inventory.active_slot
	hud.update_loadout(
		p_id,
		s_id,
		m_id,
		act_slot,
		carrying_bomb,
		p_res.display_name if p_res != null else "",
		s_res.display_name if s_res != null else ""
	)

	var timer_val: float = round_mgr.phase_timer if mode.has_rounds() else _dm_timer
	var phase_txt: String = "PRACTICE"
	if mode.has_rounds():
		match round_mgr.phase:
			GameEnums.RoundPhase.PREPARATION:
				phase_txt = "BUY PHASE"
			GameEnums.RoundPhase.ACTIVE:
				phase_txt = "ROUND %d" % round_mgr.round_number
			GameEnums.RoundPhase.OBJECTIVE_PLANTED:
				phase_txt = "DEVICE ACTIVE"
				timer_val = obj_mgr.countdown_remaining
			GameEnums.RoundPhase.ROUND_END:
				phase_txt = "ROUND END"
			GameEnums.RoundPhase.HALFTIME:
				phase_txt = "HALFTIME"
			GameEnums.RoundPhase.MATCH_END:
				phase_txt = "MATCH END"
	elif GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
		phase_txt = "DM (%d LIMIT)" % GameState.deathmatch_score_limit

	var obj_txt: String = ""
	if mode.has_objective():
		if obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING:
			obj_txt = "SITE %s • 50%%" % obj_mgr.deployed_site if obj_mgr.disable_halfway_reached else "SITE %s" % obj_mgr.deployed_site
		elif obj_mgr.carrier_id == lp.peer_id:
			obj_txt = "YOU HAVE BOMB"

	hud.update_round_bar(
		round_mgr.att_score,
		round_mgr.def_score,
		timer_val,
		phase_txt,
		obj_txt,
		map.get_nearest_callout(lp.global_position)
	)
	if hud.purchase_menu.visible:
		hud.purchase_menu.update_phase_timer(timer_val)

	# Context prompt
	var prompt: String = ""
	var interact_lbl: String = SettingsManager.get_keybind_label("interact")
	var obj_slot_lbl: String = SettingsManager.get_keybind_label("slot_objective")
	if mode.has_objective() and lp.health_comp.is_alive and round_mgr.phase != GameEnums.RoundPhase.PREPARATION and round_mgr.phase != GameEnums.RoundPhase.ROUND_END:
		if lp.team == GameEnums.Team.ATTACKERS and obj_mgr.carrier_id == lp.peer_id and not map.is_in_site(lp.global_position).is_empty():
			prompt = "Hold [%s] or [%s+LMB] to Plant Bomb" % [interact_lbl, obj_slot_lbl]
		elif lp.team == GameEnums.Team.DEFENDERS and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING) and lp.global_position.distance_to(obj_mgr.deployed_pos) <= 2.8:
			prompt = "Hold [%s] to Defuse Bomb (50%% Saved)" % interact_lbl if obj_mgr.disable_halfway_reached else "Hold [%s] to Defuse Bomb" % interact_lbl
	if prompt.is_empty():
		for did_v: Variant in dropped_weapons.keys():
			var dw: DroppedWeapon = dropped_weapons[did_v] as DroppedWeapon
			if dw != null and is_instance_valid(dw) and lp.global_position.distance_to(dw.global_position) <= 2.3:
				var dw_res: WeaponResource = WeaponRegistry.get_weapon(dw.weapon_id)
				prompt = "Press [%s] to pick up %s" % [interact_lbl, dw_res.display_name if dw_res != null else dw.weapon_id]
				break
	hud.set_prompt(prompt)

	# Practice stats
	if GameState.is_offline_practice:
		var acc: float = (float(_practice_hits) / maxf(1.0, float(_practice_shots))) * 100.0
		hud.set_practice_info("SHOTS: %d  |  HITS: %d (%.0f%%)  |  HS: %d  |  LAST DMG: %d\n[B] Switch Weapon   [R] Reload   [V] Respawn   [F5] Reset   [F3] Net Stats" % [_practice_shots, _practice_hits, acc, _practice_hs, int(roundf(_practice_last_dmg))])
	else:
		hud.set_practice_info("")

	# Minimap data — throttle enemy LOS raycasts to ~12 Hz instead of 60 Hz for high FPS!
	var mates: Array[Dictionary] = []
	_minimap_los_timer -= frame_dt
	var refresh_los: bool = _minimap_los_timer <= 0.0
	if refresh_los:
		_minimap_los_timer = 0.08
		_cached_revealed_enemies.clear()
	var los_space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if refresh_los else null
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p == null or not is_instance_valid(p) or p == lp:
			continue
		if p.team == lp.team and lp.team != GameEnums.Team.FREE_FOR_ALL:
			mates.append({"pos": p.global_position, "alive": p.health_comp.is_alive, "name": p.player_name})
			if p.visual != null:
				p.visual.set_enemy_highlight(false)
				p.visual.set_show_overhead(p.health_comp.is_alive, Color(0.22, 0.90, 0.72))
		else:
			if p.visual != null:
				p.visual.set_enemy_highlight(true)
				p.visual.set_show_overhead(false)
			if refresh_los and los_space != null and p.health_comp.is_alive and lp.health_comp.is_alive and lp.global_position.distance_squared_to(p.global_position) < 784.0:
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(lp.get_eye_position(), p.get_eye_position(), GameEnums.LAYER_WORLD | GameEnums.LAYER_SMOKE)
				q.collide_with_areas = true
				q.collide_with_bodies = true
				if los_space.intersect_ray(q).is_empty():
					_cached_revealed_enemies.append(p.global_position)

	# Update tactical pings TTL and collect visible team pings
	var ping_positions: Array[Vector3] = []
	var dt_ping: float = frame_dt
	for ping_pid_v: Variant in _active_pings.keys():
		var pg_entry: Dictionary = _active_pings[ping_pid_v] as Dictionary
		var ttl: float = float(pg_entry["ttl"]) - dt_ping
		if ttl <= 0.0:
			var pg_node: Node = pg_entry.get("node", null) as Node
			if pg_node != null and is_instance_valid(pg_node):
				pg_node.queue_free()
			_active_pings.erase(ping_pid_v)
		else:
			pg_entry["ttl"] = ttl
			if int(pg_entry["team"]) == lp.team or lp.team == GameEnums.Team.FREE_FOR_ALL:
				ping_positions.append(pg_entry["pos"] as Vector3)

	var show_obj: bool = mode.has_objective() and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING or (obj_mgr.state == GameEnums.ObjectiveState.DROPPED and lp.team == GameEnums.Team.ATTACKERS))
	hud.minimap.update_data(lp.global_position, lp.aim_yaw, lp.team, mates, _cached_revealed_enemies, obj_mgr.get_known_position(), show_obj, ping_positions)
	if _smoke_tablet_open:
		hud.smoke_tablet.update_live_state(lp.global_position, lp.aim_yaw, mates, _collect_active_smoke_positions())

	# Scoreboard — rebuild at 4 Hz while held open instead of destroying/creating nodes 60 times/sec!
	if _scoreboard_open:
		_scoreboard_refresh_timer -= frame_dt
		if not _last_scoreboard_open or _scoreboard_refresh_timer <= 0.0:
			_scoreboard_refresh_timer = 0.25
			_last_scoreboard_open = true
			var rows: Array[Dictionary] = []
			for pid_v: Variant in players.keys():
				var pid: int = int(pid_v)
				var p: PlayerController = players[pid] as PlayerController
				if p == null or not is_instance_valid(p):
					continue
				var st: Dictionary = stats.get(pid, {"k": 0, "d": 0, "a": 0})
				rows.append({
					"name": p.player_name,
					"team": p.team,
					"k": int(st["k"]),
					"d": int(st["d"]),
					"a": int(st["a"]),
					"credits": economy_mgr.get_credits(pid),
					"ping": NetworkManager.get_peer_ping(pid),
					"alive": p.health_comp.is_alive,
				})
			hud.update_scoreboard(true, rows)
	elif _last_scoreboard_open:
		_last_scoreboard_open = false
		hud.update_scoreboard(false, [])

# === NETWORKING SNAPSHOTS & RPCs ===

func _broadcast_snapshot() -> void:
	var pstates: Dictionary = {}
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var p: PlayerController = players[pid] as PlayerController
		if p == null or not is_instance_valid(p):
			continue
		pstates[pid] = {
			"p": p.global_position,
			"v": p.velocity,
			"y": p.aim_yaw,
			"pi": p.aim_pitch,
			"c": p.is_crouched,
			"g": p.is_on_floor(),
			"a": p.health_comp.is_alive,
			"w": p.inventory.get_active_weapon_id(),
			"seq": p.last_processed_seq,
		}
	var obj_s: Dictionary = {
		"st": obj_mgr.state,
		"cid": obj_mgr.carrier_id,
		"site": obj_mgr.deployed_site,
		"pos": obj_mgr.get_known_position(),
		"cd": obj_mgr.countdown_remaining,
		"half": obj_mgr.disable_halfway_reached,
		"iprog": obj_mgr.interact_progress,
		"iactor": obj_mgr.interact_actor_id,
	}
	var snap_bytes: PackedByteArray = NetCodec.encode_snapshot(_server_time, pstates, obj_s, round_mgr.phase_timer, _dm_timer)
	_rpc_ready_peers(&"_rpc_world_snapshot", [snap_bytes])
	NetworkManager.diagnostics.record_send(snap_bytes.size())

func _sync_match_meta() -> void:
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_ready_peers(&"_rpc_sync_round_state", [round_mgr.get_state_dict(), economy_mgr.get_snapshot()])

@rpc("any_peer", "unreliable", "call_remote", 1)
func _rpc_submit_inputs(payload: PackedByteArray) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not players.has(sender):
		return
	var inputs: Array[Dictionary] = NetCodec.decode_inputs(payload)
	if inputs.is_empty():
		return
	var last_seq: int = int(_last_client_seq.get(sender, 0))
	var q: Array = _pending_server_inputs.get(sender, [])
	for s: Dictionary in inputs:
		var seq: int = int(s["seq"])
		if seq > last_seq:
			last_seq = seq
			q.append(s)
	while q.size() > 8:
		q.pop_front()
	_last_client_seq[sender] = last_seq
	_pending_server_inputs[sender] = q
	NetworkManager.diagnostics.record_recv(payload.size())

@rpc("authority", "unreliable", "call_remote", 1)
func _rpc_world_snapshot(payload: PackedByteArray) -> void:
	var snap: Dictionary = NetCodec.decode_snapshot(payload)
	if snap.is_empty():
		return
	var srv_time: float = float(snap["t"])
	if _has_snapshot_clock and srv_time <= _last_snapshot_srv_time:
		return
	var pstates: Dictionary = snap["players"] as Dictionary
	var obj_s: Dictionary = snap["obj"] as Dictionary
	var r_timer: float = float(snap["r_timer"])
	var dm_t: float = float(snap["dm_t"])
	NetworkManager.diagnostics.record_recv(payload.size(), true)

	# Measure snapshot arrival jitter cleanly for adaptive Wi-Fi buffering
	var now_usec: int = Time.get_ticks_usec()
	if _last_snap_arrival_usec > 0 and _has_snapshot_clock:
		var arr_dt: float = float(now_usec - _last_snap_arrival_usec) * 0.000001
		var expected_dt: float = maxf(0.001, srv_time - _last_snapshot_srv_time)
		var jitter_sample: float = clampf(absf(arr_dt - expected_dt), 0.0, 0.25)
		_snap_arrival_jitter_s = lerpf(_snap_arrival_jitter_s, jitter_sample, 0.12 if jitter_sample > _snap_arrival_jitter_s else 0.04)
	_last_snap_arrival_usec = now_usec

	_last_snapshot_srv_time = srv_time
	_server_time = srv_time
	var sample_offset: float = srv_time - _local_mono_time
	if not _has_snapshot_clock or absf(sample_offset - _target_srv_offset) > 0.25:
		_target_srv_offset = sample_offset
		_render_server_time = srv_time
		_has_snapshot_clock = true
	else:
		# Min-biased clock estimate: earlier (lower-latency) arrivals pull faster than
		# late Wi-Fi jitter spikes, preventing jitter from shaking enemy transforms.
		var off_diff: float = clampf(sample_offset - _target_srv_offset, -0.015, 0.015)
		var alpha: float = 0.06 if off_diff > 0.0 else 0.015
		_target_srv_offset += off_diff * alpha

	round_mgr.phase_timer = r_timer
	_dm_timer = dm_t

	if not obj_s.is_empty():
		obj_mgr.apply_remote_state(
			int(obj_s["st"]),
			int(obj_s["cid"]),
			str(obj_s["site"]),
			obj_s["pos"] as Vector3,
			float(obj_s["cd"]),
			bool(obj_s.get("half", false)),
			float(obj_s.get("iprog", 0.0)),
			int(obj_s.get("iactor", -1))
		)

	var local_id: int = NetworkManager.get_local_peer_id()
	for pid_v: Variant in pstates.keys():
		var pid: int = int(pid_v)
		if not players.has(pid):
			continue
		var p: PlayerController = players[pid] as PlayerController
		var d: Dictionary = pstates[pid_v] as Dictionary
		if pid == local_id:
			p.prediction.reconcile(
				int(d["seq"]),
				d["p"] as Vector3,
				d["v"] as Vector3,
				bool(d["g"]),
				bool(d["c"]),
				p,
				1.0 / 60.0
			)
		else:
			p.interpolator.push_snapshot(
				srv_time,
				d["p"] as Vector3,
				float(d["y"]),
				float(d["pi"]),
				bool(d["c"]),
				bool(d["g"]),
				d["v"] as Vector3
			)
			if p.visual != null:
				p.visual.set_weapon(str(d["w"]))

@rpc("any_peer", "reliable")
func _rpc_request_full_sync() -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_send_full_sync_to(sender)

@rpc("authority", "reliable")
func _rpc_sync_round_state(r_dict: Dictionary, e_dict: Dictionary) -> void:
	var prev_round: int = round_mgr.round_number
	var prev_phase: int = round_mgr.phase
	round_mgr.apply_state_dict(r_dict)
	economy_mgr.apply_snapshot(e_dict)
	if not GameState.is_dedicated_server and AudioManager != null and round_mgr.phase != prev_phase:
		if round_mgr.phase == GameEnums.RoundPhase.PREPARATION:
			AudioManager.play_music("preround", 0.65)
		elif round_mgr.phase == GameEnums.RoundPhase.ACTIVE or round_mgr.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED:
			AudioManager.stop_music(0.55)
	if not NetworkManager.is_server() and round_mgr.round_number > prev_round:
		_recent_client_shots.clear()
		_clear_active_utility_entities()
		_clear_dropped_weapons()
		_clear_active_pings()
	if hud != null and hud.purchase_menu.visible:
		var lp: PlayerController = _get_local_player()
		if lp != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), "", _build_local_buy_state(lp))

@rpc("authority", "reliable")
func _rpc_player_respawned(pid: int, pos: Vector3, yaw: float, inv_dict: Dictionary, retain: bool) -> void:
	if not players.has(pid):
		return
	var p: PlayerController = players[pid] as PlayerController
	p.inventory.from_dict(inv_dict)
	p.respawn_at(pos, yaw, retain, true)
	p.inventory.from_dict(inv_dict)
	p._sync_active_weapon_to_ctrl(true)
	if pid == NetworkManager.get_local_peer_id() and hud != null:
		_stop_death_cam()
		_local_death_report = ""
		hud.set_damage_report(false, "")

@rpc("authority", "reliable", "call_remote", 2)
func _rpc_sync_health(pid: int, hp: float, armor: float, atype: int, alive: bool) -> void:
	if players.has(pid):
		(players[pid] as PlayerController).health_comp.sync_state(hp, armor, atype, alive)
		if pid == NetworkManager.get_local_peer_id() and not alive:
			if _buy_open:
				_close_buy_menu()
			if _smoke_tablet_open:
				_close_smoke_tablet()

@rpc("authority", "reliable")
func _rpc_sync_inventory(inv_dict: Dictionary) -> void:
	var lp: PlayerController = _get_local_player()
	if lp != null:
		lp.inventory.from_dict(inv_dict)
		lp._sync_active_weapon_to_ctrl(false)

@rpc("any_peer", "unreliable", "call_remote", 2)
func _rpc_client_shot(payload: PackedByteArray) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var shooter: PlayerController = players.get(sender, null) as PlayerController
	if shooter == null or not shooter.health_comp.is_alive or not _can_fire_now():
		return
	var shots: Array[Dictionary] = NetCodec.decode_shots(payload)
	if shots.is_empty():
		return
	NetworkManager.diagnostics.record_recv(payload.size())
	var dedup_state: Dictionary = _server_seen_shot_seqs.get(sender, {"max": 0, "seen": {}}) as Dictionary
	var peer_ping: int = NetworkManager.get_peer_ping(sender)
	for sh: Dictionary in shots:
		if not NetCodec.accept_shot_seq(dedup_state, int(sh["seq"])):
			continue
		var wid: String = str(sh["wid"])
		var origin: Vector3 = sh["origin"] as Vector3
		var dirs: PackedVector3Array = sh["dirs"] as PackedVector3Array
		var is_alt: bool = bool(sh["is_alt"])
		var view_time: float = float(sh["view_time"])
		# Basic validation: origin must be finite and close to player's authoritative eye position
		var eye_pos: Vector3 = shooter.get_eye_position()
		if not origin.is_finite() or origin.distance_to(eye_pos) > 2.2:
			origin = eye_pos
		var w: WeaponResource = WeaponRegistry.get_weapon(wid)
		if w == null:
			continue
		if dirs.size() > maxi(1, w.pellets) + 1:
			continue
		var valid_alt: bool = is_alt and ((w.fire_mode == GameEnums.FireMode.MELEE and w.alt_melee_damage > 0.0) or w.alt_burst_count > 1)
		var rewind_sec: float = LagCompensation.compute_clamped_rewind(_server_time, view_time, peer_ping)
		_server_resolve_shot(shooter, w, origin, dirs, rewind_sec, valid_alt)
		if not GameState.is_dedicated_server:
			_spawn_cosmetic_shot_local(sender, w, origin, dirs, valid_alt)
		_rpc_ready_peers(&"_rpc_cosmetic_shot", [sender, wid, origin, dirs, valid_alt])
	_server_seen_shot_seqs[sender] = dedup_state

func _spawn_cosmetic_shot_local(shooter_id: int, w: WeaponResource, origin: Vector3, dirs: PackedVector3Array, is_alt: bool = false) -> void:
	if GameState.is_dedicated_server or w == null or not origin.is_finite():
		return
	var is_heavy_melee: bool = is_alt and w.fire_mode == GameEnums.FireMode.MELEE
	if AudioManager != null:
		if w.fire_mode == GameEnums.FireMode.MELEE:
			var skey: String = "melee_heavy" if is_heavy_melee else w.sound_key
			AudioManager.play_3d(skey, origin, -3.0, randf_range(0.95, 1.05), 30.0)
		else:
			AudioManager.play_shot_3d(w.sound_key, origin)
	var sp: PlayerController = players.get(shooter_id, null) as PlayerController
	var valid_sp: bool = (sp != null and is_instance_valid(sp))
	if valid_sp and sp.visual != null:
		sp.visual.trigger_fire_anim(is_heavy_melee)
	if w.fire_mode != GameEnums.FireMode.MELEE:
		var is_sniper_c: bool = w.category == GameEnums.WeaponCategory.SNIPER
		var is_op_c: bool = w.id == "operator"
		var show_tracer_c: bool = (valid_sp and sp.is_spectated) or not w.is_silenced or GameState.game_mode == GameEnums.GameModeType.DEATHMATCH
		if show_tracer_c or is_sniper_c:
			var t_col_c: Color = TracerLine.OP_TRACER_COLOR if is_op_c else (TracerLine.SILENCED_TRACER_COLOR if w.is_silenced else TracerLine.DEFAULT_TRACER_COLOR)
			var space_c: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
			rq.collision_mask = GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER | GameEnums.LAYER_HITBOX
			rq.collide_with_areas = true
			rq.collide_with_bodies = true
			if valid_sp:
				rq.exclude = _collect_shot_excludes(sp)
			var max_d: float = minf(w.max_range, 60.0)
			for d: Vector3 in dirs:
				if not d.is_finite() or d.length_squared() <= 0.0001:
					continue
				var nd: Vector3 = d.normalized()
				var end_p: Vector3 = origin + nd * max_d
				rq.from = origin
				rq.to = end_p
				var rhit: Dictionary = space_c.intersect_ray(rq)
				if not rhit.is_empty():
					end_p = rhit["position"] as Vector3
				if show_tracer_c:
					TracerLine.spawn(_fx_root, origin, end_p, t_col_c, is_op_c)
				if is_sniper_c:
					var smoke_dur_c: float = 2.4 if is_op_c else 1.8
					TracerLine.spawn_smoke_trail(_fx_root, origin, end_p, smoke_dur_c)

@rpc("authority", "unreliable", "call_remote", 3)
func _rpc_cosmetic_shot(shooter_id: int, wid: String, origin: Vector3, dirs: PackedVector3Array, is_alt: bool = false) -> void:
	if shooter_id == NetworkManager.get_local_peer_id() or GameState.is_dedicated_server:
		return
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	_spawn_cosmetic_shot_local(shooter_id, w, origin, dirs, is_alt)

@rpc("authority", "unreliable", "call_remote", 3)
func _rpc_spawn_impact(hit_pos: Vector3, hit_normal: Vector3, is_player: bool, is_melee: bool = false, is_alt: bool = false, is_headshot: bool = false) -> void:
	if GameState.is_dedicated_server:
		return
	ImpactFX.spawn_decal(_fx_root, hit_pos, hit_normal, is_player, is_melee, is_alt, is_headshot)
	if not is_player:
		AudioManager.play_3d("impact", hit_pos, -12.0, randf_range(0.9, 1.15), 25.0)

@rpc("authority", "reliable", "call_remote", 2)
func _rpc_hit_confirm(is_hs: bool, killed: bool) -> void:
	if hud != null:
		hud.crosshair.trigger_hitmarker(is_hs)
		if not killed:
			var h_pitch: float = randf_range(0.99, 1.02) if is_hs else randf_range(0.97, 1.03)
			AudioManager.play_2d("hit_head" if is_hs else "hit_body", -4.0, h_pitch)

@rpc("authority", "reliable")
func _rpc_kill_event(aid: int, vid: int, kname: String, wname: String, vname: String, is_hs: bool, new_stats: Dictionary, received: Dictionary, dealt: Dictionary, death_hit_dir: Vector3 = Vector3.ZERO, death_vel: Vector3 = Vector3.ZERO, death_impulse: float = 0.0) -> void:
	stats = new_stats.duplicate(true)
	_round_kill_streak.erase(vid)
	var tame_vel: Vector3 = _sanitize_death_vel(death_vel)
	var tame_imp: float = clampf(death_impulse, 0.0, 4.8)
	if players.has(vid):
		var vp: PlayerController = players[vid] as PlayerController
		if vp != null:
			vp.trigger_death_animation(death_hit_dir, tame_vel, tame_imp, is_hs)
			if vid == NetworkManager.get_local_peer_id():
				if _buy_open:
					_close_buy_menu()
				if _smoke_tablet_open:
					_close_smoke_tablet()
				_start_death_cam(vp, aid, death_hit_dir)
	if hud != null:
		hud.push_kill_feed(kname, wname, vname, is_hs)
		if aid == NetworkManager.get_local_peer_id() and aid != vid:
			var stk: int = int(_round_kill_streak.get(aid, 0)) + 1
			_round_kill_streak[aid] = stk
			_trigger_local_kill_fx(stk, is_hs, vname)
	if vid == NetworkManager.get_local_peer_id():
		_show_local_damage_report(received, dealt)

@rpc("authority", "reliable")
func _rpc_spawn_drop(did: int, wid: String, p_mag: int, p_res: int, pos: Vector3, impulse: Vector3) -> void:
	if dropped_weapons.has(did):
		return
	var dw: DroppedWeapon = DroppedWeapon.new()
	_entities_root.add_child(dw)
	dw.setup(did, wid, p_mag, p_res, pos, impulse)
	dropped_weapons[did] = dw

@rpc("authority", "reliable")
func _rpc_remove_drop(did: int) -> void:
	if dropped_weapons.has(did):
		var n: Node = dropped_weapons[did] as Node
		if is_instance_valid(n):
			n.queue_free()
		dropped_weapons.erase(did)

@rpc("authority", "reliable")
func _rpc_clear_drops() -> void:
	for did_v: Variant in dropped_weapons.keys():
		var n: Node = dropped_weapons[did_v] as Node
		if is_instance_valid(n):
			n.queue_free()
	dropped_weapons.clear()

func _trigger_local_ping() -> void:
	var lp: PlayerController = _get_local_player()
	if lp == null or not lp.health_comp.is_alive or _entities_root == null:
		return
	var origin: Vector3 = lp.get_eye_position()
	var dir: Vector3 = -lp.get_aim_basis().z.normalized()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + dir * 120.0, GameEnums.LAYER_WORLD)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return
	var hit_pos: Vector3 = hit["position"] as Vector3
	_spawn_or_replace_ping(lp.peer_id, lp.team, hit_pos)
	if not GameState.is_dedicated_server:
		AudioManager.play_2d("buy_request", -6.0, 1.15)
	if NetworkManager.is_network_active():
		if NetworkManager.is_server():
			for pid_v: Variant in players.keys():
				var other_id: int = int(pid_v)
				var other_p: PlayerController = players[pid_v] as PlayerController
				if other_id != lp.peer_id and other_p != null and is_instance_valid(other_p) and not other_p.is_bot and other_p.team == lp.team and _can_rpc_to_peer(other_id):
					_rpc_spawn_ping.rpc_id(other_id, lp.peer_id, lp.team, hit_pos)
		else:
			_rpc_request_ping.rpc_id(1, hit_pos)

func _spawn_or_replace_ping(pid: int, p_team: int, pos: Vector3) -> void:
	if _active_pings.has(pid):
		var old_n: Node = (_active_pings[pid] as Dictionary).get("node", null) as Node
		if old_n != null and is_instance_valid(old_n):
			old_n.queue_free()
	var marker: Node3D = null
	if DisplayServer.get_name() != "headless" and _entities_root != null:
		marker = Node3D.new()
		marker.name = "Ping_%d" % pid
		marker.position = pos
		if _ping_mat == null:
			_ping_mat = StandardMaterial3D.new()
			_ping_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_ping_mat.albedo_color = Color(0.25, 0.96, 1.0, 0.85)
			_ping_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_ping_beam_mesh = CylinderMesh.new()
			_ping_beam_mesh.top_radius = 0.018
			_ping_beam_mesh.bottom_radius = 0.032
			_ping_beam_mesh.height = 3.2
			_ping_beam_mesh.radial_segments = 10
			_ping_head_mesh = BoxMesh.new()
			_ping_head_mesh.size = Vector3(0.28, 0.28, 0.28)
		var beam: MeshInstance3D = MeshInstance3D.new()
		beam.mesh = _ping_beam_mesh
		beam.position = Vector3(0.0, 1.6, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.material_override = _ping_mat
		marker.add_child(beam)
		var head: MeshInstance3D = MeshInstance3D.new()
		head.mesh = _ping_head_mesh
		head.position = Vector3(0.0, 3.45, 0.0)
		head.rotation_degrees = Vector3(45.0, 45.0, 0.0)
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.material_override = _ping_mat
		marker.add_child(head)
		_entities_root.add_child(marker)
	_active_pings[pid] = {
		"pos": pos,
		"team": p_team,
		"ttl": 5.0,
		"node": marker,
	}

func _clear_active_pings() -> void:
	for ping_pid_v: Variant in _active_pings.keys():
		var pg_entry: Dictionary = _active_pings[ping_pid_v] as Dictionary
		var pg_node: Node = pg_entry.get("node", null) as Node
		if pg_node != null and is_instance_valid(pg_node):
			pg_node.queue_free()
	_active_pings.clear()

@rpc("any_peer", "reliable")
func _rpc_request_ping(pos: Vector3) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not players.has(sender):
		return
	var sp: PlayerController = players[sender] as PlayerController
	if sp == null or not sp.health_comp.is_alive:
		return
	if not is_finite(pos.x) or not is_finite(pos.y) or not is_finite(pos.z):
		return
	var lp: PlayerController = _get_local_player()
	if lp != null and lp.team == sp.team:
		_spawn_or_replace_ping(sender, sp.team, pos)
		if not GameState.is_dedicated_server:
			AudioManager.play_2d("buy_request", -7.0, 1.05)
	for pid_v: Variant in players.keys():
		var other_id: int = int(pid_v)
		var other_p: PlayerController = players[pid_v] as PlayerController
		if _can_rpc_to_peer(other_id) and other_p != null and is_instance_valid(other_p) and not other_p.is_bot and other_p.team == sp.team:
			_rpc_spawn_ping.rpc_id(other_id, sender, sp.team, pos)

@rpc("authority", "reliable")
func _rpc_spawn_ping(pid: int, p_team: int, pos: Vector3) -> void:
	if NetworkManager.is_server():
		return
	_spawn_or_replace_ping(pid, p_team, pos)
	if not GameState.is_dedicated_server:
		AudioManager.play_2d("buy_request", -7.0, 1.05)

@rpc("authority", "reliable")
func _rpc_spawn_utility_fx(kind: int, pid: int, origin: Vector3, dir: Vector3, is_lob: bool = false, thrower_velocity: Vector3 = Vector3.ZERO) -> void:
	if NetworkManager.is_server():
		return
	if not origin.is_finite() or not dir.is_finite() or dir.length_squared() <= 0.0001:
		return
	var proj: UtilityProjectile = UtilityProjectile.new()
	_entities_root.add_child(proj)
	proj.setup(kind, pid, origin, dir, is_lob, thrower_velocity)
	proj.detonated.connect(_on_utility_detonated)

@rpc("authority", "reliable")
func _rpc_apply_flash(strength: float, world_pos: Vector3 = Vector3.ZERO) -> void:
	var lp: PlayerController = _get_local_player()
	if lp != null:
		lp.apply_flash(strength, world_pos)

@rpc("any_peer", "reliable")
func _rpc_request_cast_smoke(positions: Array) -> void:
	if not NetworkManager.is_server():
		return
	_server_cast_smoke(multiplayer.get_remote_sender_id(), positions)

@rpc("authority", "reliable")
func _rpc_spawn_smoke(positions: Array) -> void:
	if NetworkManager.is_server():
		return
	for pv: Variant in positions:
		if pv is Vector3:
			_spawn_smoke_node(pv as Vector3, true)

@rpc("any_peer", "reliable")
func _rpc_request_cast_curveball(origin: Vector3, dir: Vector3, curve_dir: float) -> void:
	if not NetworkManager.is_server():
		return
	_server_cast_curveball(multiplayer.get_remote_sender_id(), origin, dir, curve_dir)

@rpc("authority", "reliable")
func _rpc_spawn_curveball(thrower_id: int, origin: Vector3, dir: Vector3, curve_dir: float, thrower_velocity: Vector3 = Vector3.ZERO) -> void:
	if NetworkManager.is_server():
		return
	if not origin.is_finite() or not dir.is_finite() or dir.length_squared() <= 0.0001:
		return
	var cb: CurveballFlash = CurveballFlash.new()
	_entities_root.add_child(cb)
	cb.setup(thrower_id, origin, dir, curve_dir, thrower_velocity)
	cb.detonated.connect(func(pos: Vector3, tid: int) -> void: _on_utility_detonated(GameEnums.UtilityType.FLASH, pos, tid))

@rpc("any_peer", "reliable")
func _rpc_request_cast_molly(origin: Vector3, dir: Vector3, is_lob: bool = false) -> void:
	if not NetworkManager.is_server():
		return
	_server_cast_molly(multiplayer.get_remote_sender_id(), origin, dir, is_lob)

@rpc("any_peer", "reliable")
func _rpc_request_cast_heal(target_id: int) -> void:
	if not NetworkManager.is_server():
		return
	_server_cast_heal(multiplayer.get_remote_sender_id(), target_id)

@rpc("authority", "reliable")
func _rpc_spawn_heal_fx(target_id: int) -> void:
	if NetworkManager.is_server():
		return
	_spawn_heal_fx_node(target_id)

@rpc("authority", "reliable")
func _rpc_interact_progress(kind: String, progress: float, half_reached: bool = false, remaining_sec: float = -1.0) -> void:
	if hud != null:
		hud.update_interact(not kind.is_empty(), kind, progress, half_reached, remaining_sec)

@rpc("authority", "unreliable")
func _rpc_obj_beep(pos: Vector3, urgency: float) -> void:
	if NetworkManager.is_server() or GameState.is_dedicated_server:
		return
	if obj_device != null:
		obj_device.trigger_beep_flash(urgency)
	AudioManager.play_3d("obj_beep", pos, -2.0 + urgency * 4.0, 1.0 + urgency * 0.45, 60.0)

@rpc("authority", "reliable")
func _rpc_obj_event(kind: String, pos: Vector3, site: String, value: float, actor_id: int = -1) -> void:
	if NetworkManager.is_server():
		return
	var is_me: bool = (actor_id == NetworkManager.get_local_peer_id())
	match kind:
		"plant_start":
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("obj_plant_start", pos, 1.0, 1.0, 50.0)
		"planted":
			if obj_device != null:
				obj_device.trigger_plant_complete_burst()
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("obj_planted", pos, 3.0, 1.0, 75.0)
			if hud != null:
				hud.show_banner("BOMB PLANTED — SITE %s" % site, 3.0, Color(1.0, 0.35, 0.25))
				if is_me:
					hud.trigger_objective_complete_burst("PLANTED", Color(1.0, 0.56, 0.20))
		"defuse_start":
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("obj_defuse_start", pos, 2.5, 1.22 if value > 0.5 else 1.0, 62.0)
		"half_defused":
			if obj_device != null:
				obj_device.trigger_half_defuse_burst()
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("obj_half_defuse", pos, 2.5, 1.0, 60.0)
			if hud != null:
				var lp: PlayerController = _get_local_player()
				if lp != null and lp.team == GameEnums.Team.DEFENDERS:
					hud.show_banner("HALF DEFUSED — 50% CHECKPOINT SAVED", 2.0, Color(0.18, 0.96, 0.72))
				if is_me:
					hud.trigger_objective_half_flash()
		"defused":
			if obj_device != null:
				obj_device.trigger_defused_burst()
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("obj_defused", pos, 3.0, 1.0, 75.0)
			if hud != null:
				hud.show_banner("BOMB DEFUSED", 3.0, UITheme.ACCENT_BLUE)
				if is_me:
					hud.trigger_objective_complete_burst("DEFUSED", Color(0.22, 0.88, 1.0))
		"detonated":
			_play_objective_explosion_fx(pos)
			if hud != null:
				hud.show_banner("BOMB DETONATED", 3.0, UITheme.ACCENT)

@rpc("any_peer", "reliable")
func _rpc_request_buy_weapon(wid: String) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_buy_weapon(sender, wid)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "weapon"))

@rpc("any_peer", "reliable")
func _rpc_request_buy_armor(atype: int) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_buy_armor(sender, atype)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "armor"))

@rpc("any_peer", "reliable")
func _rpc_request_buy_utility(utype: int) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_buy_utility(sender, utype)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "utility"))

@rpc("any_peer", "reliable")
func _rpc_request_sell_weapon(wid: String) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_sell_weapon(sender, wid)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "refund"))

@rpc("any_peer", "reliable")
func _rpc_request_sell_armor(atype: int) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_sell_armor(sender, atype)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "refund"))

@rpc("any_peer", "reliable")
func _rpc_request_sell_utility(utype: int) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_sell_utility(sender, utype)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "refund"))

@rpc("any_peer", "reliable")
func _rpc_request_refund() -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_refund(sender)
	if _can_rpc_to_peer(sender):
		_rpc_buy_feedback.rpc_id(sender, msg, _classify_buy_sound(msg, "refund"))

@rpc("authority", "reliable")
func _rpc_buy_feedback(msg: String, sound_kind: String = "") -> void:
	var lp: PlayerController = _get_local_player()
	if lp != null and hud != null and hud.purchase_menu.visible:
		hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), msg, _build_local_buy_state(lp), sound_kind)

@rpc("authority", "reliable")
func _rpc_side_swap_notify() -> void:
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p != null and is_instance_valid(p):
			p.set_team(GameEnums.Team.DEFENDERS if p.team == GameEnums.Team.ATTACKERS else GameEnums.Team.ATTACKERS)
	if hud != null:
		hud.show_banner("HALFTIME — SIDES SWAPPED", 3.0, Color(1.0, 0.85, 0.30))

@rpc("authority", "reliable")
func _rpc_match_ended(winner: int, att_s: int, def_s: int) -> void:
	if _buy_open:
		_close_buy_menu()
	if _pause_open:
		_pause_open = false
		if hud != null:
			hud.set_pause_visible(false)
	_results_open = true
	_sync_input_and_mouse()
	var lp: PlayerController = _get_local_player()
	if hud != null:
		hud.show_results("VICTORY" if (lp != null and lp.team == winner) else "DEFEAT", "%s win %d — %d" % [GameEnums.team_name(winner), att_s, def_s], true)

@rpc("authority", "reliable")
func _rpc_dm_ended(winner_name: String, kills: int) -> void:
	_dm_ended = true
	if _buy_open:
		_close_buy_menu()
	if _pause_open:
		_pause_open = false
		if hud != null:
			hud.set_pause_visible(false)
	_results_open = true
	_sync_input_and_mouse()
	if hud != null:
		hud.show_results("MATCH COMPLETE", "Winner: %s (%d Kills)" % [winner_name, kills], true)

@rpc("authority", "reliable")
func _rpc_match_restart() -> void:
	_dm_ended = false
	_results_open = false
	_pause_open = false
	_buy_open = false
	_settings_open = false
	_scoreboard_open = false
	_round_kill_streak.clear()
	_dm_respawn_timers.clear()
	_recent_client_shots.clear()
	_active_blast = false
	_blast_elapsed = 0.0
	_blast_killed_ids.clear()
	_reset_gear_next_round = false
	_clear_active_utility_entities()
	_clear_dropped_weapons()
	_clear_active_pings()
	assists_ledger.clear()
	_stop_death_cam()
	_local_death_report = ""
	if hud != null:
		hud.purchase_menu.close_menu()
		hud.set_gameplay_hud_visible(true)
		hud.set_pause_visible(false)
		hud.set_damage_report(false, "")
		hud.set_spectator(false)
		hud.show_results("", "", false)
	for pid: int in stats.keys():
		stats[pid] = {"k": 0, "d": 0, "a": 0}
	_sync_input_and_mouse()
