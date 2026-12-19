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
var stats: Dictionary = {} # peer_id -> {"k": int, "d": int, "a": int}
var assists_ledger: Dictionary = {} # victim_id -> Array[int] (attackers who damaged this round)

# Server/Client runtime
var _server_time: float = 0.0
var _snap_accum: float = 0.0
var _next_drop_id: int = 1
var _local_seq: int = 0
var _pending_server_inputs: Dictionary = {} # peer_id -> Array[Dictionary]
var _last_client_seq: Dictionary = {} # peer_id -> int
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

# Spectating
var _spectate_index: int = 0
var _spectate_camera: Camera3D = null
var _spectated_id: int = -1

# UI state
var _buy_open: bool = false
var _pause_open: bool = false
var _scoreboard_open: bool = false
var _local_death_report: String = ""
var _settings_open: bool = false
var _round_end_win_banner: String = ""
var _round_end_banner_color: Color = Color.WHITE

var _entities_root: Node3D
var _fx_root: Node3D

func _ready() -> void:
	_entities_root = Node3D.new()
	_entities_root.name = "Entities"
	add_child(_entities_root)

	_fx_root = Node3D.new()
	_fx_root.name = "FX"
	add_child(_fx_root)

	_setup_mode()
	_load_map()
	_setup_managers()
	_setup_hud()
	_setup_players()

	if NetworkManager.is_server():
		if mode.has_rounds():
			round_mgr.configure(GameState.rounds_to_win, GameState.overtime_enabled)
			round_mgr.start_next_round()
		elif GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
			_dm_timer = GameState.deathmatch_duration
			_dm_ended = false
	else:
		_rpc_request_full_sync.rpc_id(1)

	NetworkManager.peer_disconnected.connect(_on_peer_left)
	NetworkManager.server_closed.connect(_on_server_closed)
	_set_mouse_captured(not GameState.is_dedicated_server)

func _setup_mode() -> void:
	match GameState.game_mode:
		GameEnums.GameModeType.COMPETITIVE:
			mode = CompetitiveMode.new(false)
		GameEnums.GameModeType.QUICK_PLAY:
			mode = CompetitiveMode.new(true)
		GameEnums.GameModeType.DEATHMATCH:
			mode = DeathmatchMode.new(false)
		GameEnums.GameModeType.PRACTICE:
			mode = DeathmatchMode.new(true)
		_:
			mode = CompetitiveMode.new(false)
	add_child(mode)

func _load_map() -> void:
	if GameState.map_name == "arena":
		map = ArenaMap.new()
	else:
		map = WarehouseMap.new()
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
	obj_mgr.objective_deployed.connect(_on_objective_deployed)
	obj_mgr.objective_disabled.connect(_on_objective_disabled)
	obj_mgr.objective_detonated.connect(_on_objective_detonated)
	obj_mgr.objective_beep.connect(_on_objective_beep)
	obj_mgr.interaction_progress_changed.connect(_on_interact_progress)

	_spectate_camera = Camera3D.new()
	_spectate_camera.fov = SettingsManager.fov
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
	hud.purchase_menu.refund_requested.connect(_on_refund_ui)
	hud.purchase_menu.close_requested.connect(_close_buy_menu)
	hud.purchase_menu.team_buy_ping.connect(_on_team_buy_ping)
	hud.resume_requested.connect(_toggle_pause)
	hud.settings_requested.connect(_open_settings)
	hud.return_to_lobby_requested.connect(_on_return_to_lobby)
	hud.quit_to_menu_requested.connect(_on_quit_to_menu)
	hud.rematch_requested.connect(_on_rematch_pressed)

func _setup_players() -> void:
	if GameState.is_offline_practice:
		_spawn_player_entity(1, SettingsManager.player_name, GameEnums.Team.ATTACKERS, false)
		var local_p: PlayerController = players[1]
		local_p.weapon_ctrl.infinite_ammo = GameState.practice_unlimited_ammo
		local_p.inventory.equip_weapon_id("vandal", -1, -1, true)
		var xf: Transform3D = map.get_spawn_for(GameEnums.Team.ATTACKERS, 0)
		local_p.respawn_at(xf.origin, xf.basis.get_euler().y, false, true)
		if GameState.fill_with_bots:
			_spawn_player_entity(9001, "BOT Target", GameEnums.Team.DEFENDERS, true)
			var bp: PlayerController = players[9001]
			bp.inventory.equip_weapon_id("spectre", -1, -1, true)
			var bxf: Transform3D = map.get_spawn_for(GameEnums.Team.DEFENDERS, 0)
			bp.respawn_at(bxf.origin, bxf.basis.get_euler().y, false, true)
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
			var p: PlayerController = players[pid]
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
	p.configure(pid, p_name, team, is_local, is_srv, is_b)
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
	stats[pid] = {"k": 0, "d": 0, "a": 0}
	economy_mgr.ensure_player(pid)
	if is_b and NetworkManager.is_server():
		bots[pid] = BotController.new(p, GameState.bot_difficulty)
	return p

func _on_peer_left(pid: int) -> void:
	if players.has(pid):
		var p: PlayerController = players[pid] as PlayerController
		if NetworkManager.is_server() and mode.has_objective() and obj_mgr.carrier_id == pid:
			obj_mgr.drop_from_player(pid, p.global_position)
		if is_instance_valid(p):
			p.queue_free()
		players.erase(pid)
		bots.erase(pid)
	if hud != null:
		hud.push_kill_feed("SYSTEM", "LEFT", NetworkManager.get_player_name(pid), false)

func _on_server_closed(reason: String) -> void:
	_set_mouse_captured(false)
	if hud != null:
		hud.show_results("DISCONNECTED", reason, true)

func _set_mouse_captured(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_dedicated_server or hud == null:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if event.is_action_pressed("pause"):
				if _buy_open:
					_close_buy_menu()
				elif not _settings_open:
					_toggle_pause()
			elif event.is_action_pressed("buy_menu") and not _pause_open and not _settings_open:
				_toggle_buy_menu()
			elif event.is_action_pressed("toggle_netstats"):
				SettingsManager.show_net_stats = not SettingsManager.show_net_stats
				SettingsManager.save_settings()
			elif event.is_action_pressed("scoreboard"):
				_scoreboard_open = true
			elif not _get_local_player_alive() and mode.has_rounds():
				if kev.keycode == KEY_LEFT or kev.keycode == KEY_A:
					_cycle_spectator(-1)
				elif kev.keycode == KEY_RIGHT or kev.keycode == KEY_D:
					_cycle_spectator(1)
		elif not kev.pressed and event.is_action_released("scoreboard"):
			_scoreboard_open = false

func _get_local_player() -> PlayerController:
	return players.get(NetworkManager.get_local_peer_id(), null) as PlayerController

func _get_local_player_alive() -> bool:
	var lp: PlayerController = _get_local_player()
	return lp != null and lp.health_comp.is_alive

func _toggle_pause() -> void:
	_pause_open = not _pause_open
	hud.set_pause_visible(_pause_open)
	var lp: PlayerController = _get_local_player()
	if lp != null:
		lp.input_blocked = _pause_open or _buy_open or _settings_open
	_set_mouse_captured(not (_pause_open or _buy_open or _settings_open))

func _toggle_buy_menu() -> void:
	if _buy_open:
		_close_buy_menu()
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
	_buy_open = true
	lp.input_blocked = true
	_set_mouse_captured(false)
	hud.purchase_menu.open_menu(free_mode, economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), msg)

func _close_buy_menu() -> void:
	_buy_open = false
	if hud != null:
		hud.purchase_menu.visible = false
	var lp: PlayerController = _get_local_player()
	if lp != null:
		lp.input_blocked = _pause_open or _settings_open
	if not _pause_open and not _settings_open:
		_set_mouse_captured(true)

func _open_settings() -> void:
	if _settings_open:
		return
	_settings_open = true
	var sm: SettingsMenu = SettingsMenu.new()
	sm.closed.connect(func() -> void:
		_settings_open = false
		var lp: PlayerController = _get_local_player()
		if lp != null:
			lp.input_blocked = _pause_open or _buy_open
			if lp.camera != null:
				lp.camera.fov = SettingsManager.fov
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
	if hud != null:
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
			var xf: Transform3D = map.get_safe_deathmatch_spawn(_get_alive_positions(pid))
			(players[pid] as PlayerController).respawn_at(xf.origin, xf.basis.get_euler().y, true, true)
	if NetworkManager.is_network_active():
		_rpc_match_restart.rpc()

# === FIXED 60HZ SIMULATION LOOP ===

func _physics_process(delta: float) -> void:
	var is_srv: bool = NetworkManager.is_server()
	_server_time += delta

	# On remote clients, interpolate other players BEFORE local prediction so
	# local player movement collides against their current-tick positions.
	if not is_srv:
		var local_pid: int = NetworkManager.get_local_peer_id()
		for pid_v: Variant in players.keys():
			var pid: int = int(pid_v)
			if pid == local_pid:
				continue
			var rp: PlayerController = players[pid] as PlayerController
			if rp != null and rp.health_comp.is_alive:
				var sample: Dictionary = rp.interpolator.sample(_server_time)
				if not sample.is_empty():
					rp.global_position = sample["pos"] as Vector3
					rp.aim_yaw = float(sample["yaw"])
					rp.aim_pitch = float(sample["pitch"])
					rp.rotation.y = rp.aim_yaw
					var crouched: bool = bool(sample["crouched"])
					if rp.is_crouched != crouched:
						rp.is_crouched = crouched
						rp._update_capsule_and_hitboxes()

	# 1. Local player input capture & client-side prediction
	var local_p: PlayerController = _get_local_player()
	if local_p != null and local_p.health_comp.is_alive:
		_local_seq += 1
		var inp: Dictionary = local_p.capture_and_clear_local_input(_local_seq)
		if is_srv:
			# Listen server / offline executes directly
			local_p.frozen_for_prep = (mode.has_rounds() and round_mgr.phase == GameEnums.RoundPhase.PREPARATION)
			local_p.simulate_movement(inp, delta, true)
			local_p.process_actions_and_weapon(inp, delta, _can_fire_now())
			local_p.last_processed_seq = _local_seq
		else:
			# Remote client predicts immediately and sends redundant input packet
			local_p.frozen_for_prep = (mode.has_rounds() and round_mgr.phase == GameEnums.RoundPhase.PREPARATION)
			local_p.simulate_movement(inp, delta, true)
			local_p.prediction.record(_local_seq, inp, local_p.global_position, local_p.velocity, local_p.is_on_floor(), local_p.is_crouched)
			local_p.process_actions_and_weapon(inp, delta, _can_fire_now())
			var redundant: Array[Dictionary] = local_p.prediction.get_redundant_inputs(3)
			_rpc_submit_inputs.rpc_id(1, redundant)
			NetworkManager.diagnostics.record_send(48 * redundant.size())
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
			if p.is_bot:
				var bot: BotController = bots.get(pid, null) as BotController
				if bot != null:
					var binp: Dictionary = bot.generate_input(delta, map, players, obj_mgr, round_mgr.phase, space)
					p.simulate_movement(binp, delta, false)
					p.process_actions_and_weapon(binp, delta, _can_fire_now())
			elif pid != NetworkManager.get_local_peer_id():
				var queue: Array = _pending_server_inputs.get(pid, [])
				if not queue.is_empty():
					var cinp: Dictionary = queue.pop_front() as Dictionary
					p.simulate_movement(cinp, delta, false)
					p.process_actions_and_weapon(cinp, delta, _can_fire_now())
					p.last_processed_seq = int(cinp["seq"])
				else:
					p.simulate_movement(PlayerInput.make_empty(p.last_processed_seq), delta, false)

		lag_comp.record_frame(_server_time, players)

		# Mode ticks
		if mode.has_rounds():
			round_mgr.step(delta)
			if round_mgr.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED:
				obj_mgr.step_countdown(delta)
			if round_mgr.phase == GameEnums.RoundPhase.ACTIVE or round_mgr.phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED:
				var att_a: int = 0
				var def_a: int = 0
				for pid_v: Variant in players.keys():
					var pp: PlayerController = players[pid_v] as PlayerController
					if pp.health_comp.is_alive:
						if pp.team == GameEnums.Team.ATTACKERS:
							att_a += 1
						elif pp.team == GameEnums.Team.DEFENDERS:
							def_a += 1
				round_mgr.resolve_round_outcome(att_a, def_a, obj_mgr.state)
		elif GameState.game_mode == GameEnums.GameModeType.DEATHMATCH and not _dm_ended:
			_dm_timer = maxf(0.0, _dm_timer - delta)
			for pid_v: Variant in _dm_respawn_timers.keys():
				var pid_i: int = int(pid_v)
				_dm_respawn_timers[pid_i] = float(_dm_respawn_timers[pid_i]) - delta
				if float(_dm_respawn_timers[pid_i]) <= 0.0:
					_dm_respawn_timers.erase(pid_i)
					if players.has(pid_i):
						var xf: Transform3D = map.get_safe_deathmatch_spawn(_get_alive_positions(pid_i))
						var rp: PlayerController = players[pid_i] as PlayerController
						rp.respawn_at(xf.origin, xf.basis.get_euler().y, true, true)
						rp.health_comp.set_armor(GameEnums.ArmorType.HEAVY)
						if NetworkManager.is_network_active():
							_rpc_player_respawned.rpc(pid_i, xf.origin, xf.basis.get_euler().y, rp.inventory.to_dict(), true)
			if _dm_timer <= 0.0:
				_finish_deathmatch()
		elif GameState.is_offline_practice:
			# Practice target bot auto-respawns
			for pid_v: Variant in _dm_respawn_timers.keys():
				var pid_i: int = int(pid_v)
				_dm_respawn_timers[pid_i] = float(_dm_respawn_timers[pid_i]) - delta
				if float(_dm_respawn_timers[pid_i]) <= 0.0:
					_dm_respawn_timers.erase(pid_i)
					if players.has(pid_i):
						var bxf: Transform3D = map.get_spawn_for(GameEnums.Team.DEFENDERS, 0)
						(players[pid_i] as PlayerController).respawn_at(bxf.origin, bxf.basis.get_euler().y, false, true)

		# Broadcast 30 Hz world state snapshots to remote clients
		if NetworkManager.is_network_active():
			_snap_accum += delta
			if _snap_accum >= 1.0 / 30.0:
				_snap_accum = 0.0
				_broadcast_snapshot()

	_update_hud_frame()

func _can_fire_now() -> bool:
	if mode.has_rounds():
		return round_mgr.phase != GameEnums.RoundPhase.PREPARATION and round_mgr.phase != GameEnums.RoundPhase.MATCH_END
	return not _dm_ended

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
	_clear_dropped_weapons()
	_local_death_report = ""

	# Pick an Attacker to carry the Objective Device
	var att_ids: Array[int] = []
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p.team == GameEnums.Team.ATTACKERS:
			att_ids.append(p.peer_id)
	var carrier: int = att_ids[rnum % att_ids.size()] if not att_ids.is_empty() else -1

	var att_idx: int = 0
	var def_idx: int = 0
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var p: PlayerController = players[pid] as PlayerController
		var retain: bool = (rnum > 1 and p.health_comp.is_alive and not round_mgr.sides_swapped)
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
			_rpc_player_respawned.rpc(pid, xf.origin, xf.basis.get_euler().y, p.inventory.to_dict(), retain)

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

func _on_phase_changed(phase: int, _timer: float, _rnum: int) -> void:
	if phase == GameEnums.RoundPhase.ACTIVE:
		map.set_barriers_active(false)
		if _buy_open:
			_close_buy_menu()
		if hud != null:
			hud.show_banner("ROUND LIVE", 1.8, UITheme.ACCENT_GREEN)
			AudioManager.play_2d("round_start", -6.0)
	elif phase == GameEnums.RoundPhase.PREPARATION:
		map.set_barriers_active(true)
		if hud != null:
			hud.show_banner("ROUND %d — BUY PHASE (B)" % round_mgr.round_number, 2.5, UITheme.TEXT_MAIN)
			hud.set_damage_report(false, "")
			hud.set_spectator(false)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_sync_round_state.rpc(round_mgr.get_state_dict(), economy_mgr.get_snapshot())

func _on_round_ended(winner: int, reason: int, att_s: int, def_s: int) -> void:
	if NetworkManager.is_server():
		var teams: Dictionary = {}
		for pid_v: Variant in players.keys():
			teams[pid_v] = (players[pid_v] as PlayerController).team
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
	if NetworkManager.is_server():
		var all_ids: Array[int] = []
		for pid_v: Variant in players.keys():
			var p: PlayerController = players[pid_v] as PlayerController
			p.set_team(GameEnums.Team.DEFENDERS if p.team == GameEnums.Team.ATTACKERS else GameEnums.Team.ATTACKERS)
			p.inventory.reset_default()
			p.health_comp.reset(false)
			all_ids.append(p.peer_id)
			if NetworkManager.players.has(p.peer_id):
				NetworkManager.players[p.peer_id]["team"] = p.team
		economy_mgr.reset_all(all_ids)
		if NetworkManager.is_network_active():
			NetworkManager._rpc_sync_players.rpc(NetworkManager.players)
			_rpc_side_swap_notify.rpc()
	if hud != null:
		hud.show_banner("HALFTIME — SIDES SWAPPED", 3.0, Color(1.0, 0.85, 0.30))

func _on_match_point(team: int) -> void:
	if hud != null:
		hud.show_banner("MATCH POINT — %s" % GameEnums.team_name(team).to_upper(), 2.8, Color(1.0, 0.78, 0.24))

func _on_match_ended(winner: int, att_s: int, def_s: int) -> void:
	_set_mouse_captured(false)
	var lp: PlayerController = _get_local_player()
	var title: String = "VICTORY" if (lp != null and lp.team == winner) else "DEFEAT"
	var body: String = "%s win the match %d — %d\n\n%s" % [GameEnums.team_name(winner), att_s, def_s, _format_match_summary()]
	if hud != null:
		hud.show_results(title, body, true)
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_match_ended.rpc(winner, att_s, def_s)

func _finish_deathmatch() -> void:
	_dm_ended = true
	_set_mouse_captured(false)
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
		_rpc_dm_ended.rpc(wname, best_k)

func _format_match_summary() -> String:
	var lines: Array[String] = []
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var st: Dictionary = stats.get(pid, {"k": 0, "d": 0, "a": 0})
		lines.append("%s — %d / %d / %d" % [(players[pid] as PlayerController).player_name, int(st["k"]), int(st["d"]), int(st["a"])])
	return "\n".join(lines)

# === SHOOTING, HITSCAN, & LAG COMPENSATION ===

func _on_player_fired(shooter: PlayerController, w: WeaponResource, origin: Vector3, dirs: PackedVector3Array) -> void:
	if GameState.is_offline_practice and shooter.is_local_player and w.fire_mode != GameEnums.FireMode.MELEE:
		_practice_shots += dirs.size()

	# Spawn crisp muzzle-origin directional tracer (silenced guns keep tracers subtle for shooter only)
	if not GameState.is_dedicated_server and w.fire_mode != GameEnums.FireMode.MELEE:
		var muz: Vector3 = shooter.viewmodel.get_muzzle_world_pos() if shooter.is_local_player else origin
		var t_col: Color = Color(0.95, 0.90, 0.72) if w.is_silenced else Color(1.0, 0.88, 0.50)
		for d: Vector3 in dirs:
			TracerLine.spawn(_fx_root, muz, origin + d * minf(w.max_range, 56.0), t_col)

	if NetworkManager.is_server():
		var rewind_sec: float = 0.0
		if not shooter.is_bot and shooter.peer_id != NetworkManager.get_local_peer_id():
			rewind_sec = clampf(float(NetworkManager.get_peer_ping(shooter.peer_id)) * 0.0005, 0.0, LagCompensation.MAX_REWIND_SECONDS)
		_server_resolve_shot(shooter, w, origin, dirs, rewind_sec)
		if NetworkManager.is_network_active():
			_rpc_cosmetic_shot.rpc(shooter.peer_id, w.id, origin, dirs)
	elif shooter.is_local_player:
		# Client sends fired ray info for validation & server-authoritative hitscan (client never declares hits!)
		_rpc_client_shot.rpc_id(1, w.id, origin, dirs)

func _server_resolve_shot(shooter: PlayerController, w: WeaponResource, origin: Vector3, dirs: PackedVector3Array, rewind_sec: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	lag_comp.execute_rewound(shooter.peer_id, rewind_sec, _server_time, players, func() -> bool:
		for d: Vector3 in dirs:
			var nd: Vector3 = d.normalized()
			var end_p: Vector3 = origin + nd * w.max_range
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, end_p, GameEnums.LAYER_WORLD | GameEnums.LAYER_HITBOX)
			q.collide_with_areas = true
			q.collide_with_bodies = true
			var excludes: Array[RID] = [shooter.get_rid()]
			for hb: Area3D in [shooter.head_hitbox, shooter.body_hitbox, shooter.limbs_hitbox]:
				if hb != null:
					excludes.append(hb.get_rid())
			q.exclude = excludes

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
					if tnode != null:
						var hz: int = int(area.get_meta("hit_zone", GameEnums.HitZone.BODY))
						var dmg: float = w.compute_damage(dist, hz)
						var tkilled: bool = tnode.apply_target_hit(dmg, hz)
						_practice_hits += 1
						_practice_last_dmg = dmg
						if hz == GameEnums.HitZone.HEAD:
							_practice_hs += 1
						if hud != null:
							hud.crosshair.trigger_hitmarker(hz == GameEnums.HitZone.HEAD)
							if tkilled:
								var t_stk: int = (int(_round_kill_streak.get(1, 0)) % 5) + 1
								_round_kill_streak[1] = t_stk
								hud.kill_indicator.trigger_kill(t_stk, hz == GameEnums.HitZone.HEAD, "TARGET")
								AudioManager.play_kill_streak(t_stk)
							else:
								AudioManager.play_2d("hit_head" if hz == GameEnums.HitZone.HEAD else "hit_body", -4.0)
				elif area.has_meta("player_id"):
					var vid: int = int(area.get_meta("player_id"))
					if vid != shooter.peer_id and players.has(vid):
						var victim: PlayerController = players[vid] as PlayerController
						if victim.team != shooter.team or shooter.team == GameEnums.Team.FREE_FOR_ALL:
							var hz: int = int(area.get_meta("hit_zone", GameEnums.HitZone.BODY))
							var dmg: float = w.compute_damage(dist, hz)
							var res: Dictionary = victim.health_comp.apply_damage(dmg, shooter.peer_id, w.id, hz)
							shooter.health_comp.record_damage_dealt(vid, float(res["applied"]), hz)
							_record_assist(vid, shooter.peer_id)
							_notify_hit_confirm(shooter.peer_id, hz == GameEnums.HitZone.HEAD, bool(res["killed"]))
							if NetworkManager.is_network_active():
								_rpc_sync_health.rpc(vid, victim.health_comp.health, victim.health_comp.armor, victim.health_comp.armor_type, victim.health_comp.is_alive)
								_rpc_spawn_impact.rpc(hit_pos, hit_normal, true)
							elif not GameState.is_dedicated_server:
								ImpactFX.spawn_decal(_fx_root, hit_pos, hit_normal, true)
			else:
				if NetworkManager.is_network_active():
					_rpc_spawn_impact.rpc(hit_pos, hit_normal, false)
				elif not GameState.is_dedicated_server:
					ImpactFX.spawn_decal(_fx_root, hit_pos, hit_normal, false)
					AudioManager.play_3d("impact", hit_pos, -12.0, randf_range(0.9, 1.15), 25.0)
		return true
	)

func _record_assist(victim_id: int, attacker_id: int) -> void:
	var list: Array = assists_ledger.get(victim_id, [])
	if not list.has(attacker_id):
		list.append(attacker_id)
	assists_ledger[victim_id] = list

func _notify_hit_confirm(shooter_id: int, is_hs: bool, killed: bool) -> void:
	if shooter_id == NetworkManager.get_local_peer_id() and hud != null:
		hud.crosshair.trigger_hitmarker(is_hs)
		if not killed:
			AudioManager.play_2d("hit_head" if is_hs else "hit_body", -4.0)
	elif NetworkManager.is_network_active() and shooter_id != 1:
		var sp: PlayerController = players.get(shooter_id, null) as PlayerController
		if sp != null and not sp.is_bot:
			_rpc_hit_confirm.rpc_id(shooter_id, is_hs, killed)

func _on_player_died(victim_id: int, attacker_id: int, weapon_id: String, hit_zone: int) -> void:
	if not NetworkManager.is_server():
		return
	var victim: PlayerController = players.get(victim_id, null) as PlayerController
	if victim == null:
		return

	# Drop objective device if carrying
	if mode.has_objective() and obj_mgr.carrier_id == victim_id:
		victim.inventory.has_objective = false
		obj_mgr.drop_from_player(victim_id, victim.global_position)

	# Drop primary weapon into world
	if mode.has_rounds() and not victim.inventory.primary.is_empty():
		var dropped: Dictionary = victim.inventory.primary.duplicate()
		victim.inventory.primary = {}
		_spawn_dropped_weapon(dropped, victim.global_position + Vector3.UP * 1.1, Vector3(randf_range(-1, 1), 2.5, randf_range(-1, 1)))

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

	var w: WeaponResource = WeaponRegistry.get_weapon(weapon_id)
	var wname: String = w.display_name if w != null else weapon_id
	var kname: String = NetworkManager.get_player_name(attacker_id)
	var vname: String = victim.player_name
	var is_hs: bool = (hit_zone == GameEnums.HitZone.HEAD)

	if hud != null:
		hud.push_kill_feed(kname, wname, vname, is_hs)
		if attacker_id == NetworkManager.get_local_peer_id() and attacker_id != victim_id:
			var stk: int = int(_round_kill_streak.get(attacker_id, 0)) + 1
			_round_kill_streak[attacker_id] = stk
			hud.kill_indicator.trigger_kill(stk, is_hs, vname)
			AudioManager.play_kill_streak(stk)
	if NetworkManager.is_network_active():
		_rpc_kill_event.rpc(attacker_id, victim_id, kname, wname, vname, is_hs, stats, victim.health_comp.received_from, victim.health_comp.dealt_to)
	elif victim_id == NetworkManager.get_local_peer_id():
		_show_local_damage_report(victim.health_comp.received_from, victim.health_comp.dealt_to)

	# Deathmatch / Practice respawn timers
	if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH and not _dm_ended:
		_dm_respawn_timers[victim_id] = 2.2
		if attacker_id != victim_id and int(stats.get(attacker_id, {}).get("k", 0)) >= GameState.deathmatch_score_limit:
			_finish_deathmatch()
	elif GameState.is_offline_practice and victim_id != 1:
		_dm_respawn_timers[victim_id] = 2.0

func _show_local_damage_report(received: Dictionary, dealt: Dictionary) -> void:
	if hud == null:
		return
	var lines: Array[String] = ["DAMAGE REPORT"]
	lines.append("— Received —")
	for aid_v: Variant in received.keys():
		var e: Dictionary = received[aid_v]
		lines.append("%s: %d (%d hits, %d HS)" % [NetworkManager.get_player_name(int(aid_v)), int(roundf(float(e["dmg"]))), int(e["hits"]), int(e["hs"])])
	lines.append("— Dealt —")
	for vid_v: Variant in dealt.keys():
		var e: Dictionary = dealt[vid_v]
		lines.append("%s: %d (%d hits, %d HS)" % [NetworkManager.get_player_name(int(vid_v)), int(roundf(float(e["dmg"]))), int(e["hits"]), int(e["hs"])])
	_local_death_report = "\n".join(lines)
	hud.set_damage_report(true, _local_death_report)

# === DROPPED WEAPONS, UTILITY, & OBJECTIVE ===

func _on_player_dropped_weapon(_p: PlayerController, entry: Dictionary, pos: Vector3, impulse: Vector3) -> void:
	if NetworkManager.is_server():
		_spawn_dropped_weapon(entry, pos, impulse)

func _spawn_dropped_weapon(entry: Dictionary, pos: Vector3, impulse: Vector3) -> void:
	var did: int = _next_drop_id
	_next_drop_id += 1
	var dw: DroppedWeapon = DroppedWeapon.new()
	_entities_root.add_child(dw)
	dw.setup(did, str(entry["id"]), int(entry["mag"]), int(entry["reserve"]), pos, impulse)
	dropped_weapons[did] = dw
	if NetworkManager.is_network_active():
		_rpc_spawn_drop.rpc(did, str(entry["id"]), int(entry["mag"]), int(entry["reserve"]), pos, impulse)

func _clear_dropped_weapons() -> void:
	for did_v: Variant in dropped_weapons.keys():
		var n: Node = dropped_weapons[did_v] as Node
		if is_instance_valid(n):
			n.queue_free()
	dropped_weapons.clear()
	if NetworkManager.is_network_active() and NetworkManager.is_server():
		_rpc_clear_drops.rpc()

func _on_player_threw_utility(p: PlayerController, kind: int, origin: Vector3, dir: Vector3) -> void:
	if not NetworkManager.is_server():
		return
	var proj: UtilityProjectile = UtilityProjectile.new()
	_entities_root.add_child(proj)
	proj.setup(kind, p.peer_id, origin, dir)
	proj.detonated.connect(_on_utility_detonated)
	if NetworkManager.is_network_active():
		_rpc_spawn_utility_fx.rpc(kind, p.peer_id, origin, dir)

func _on_utility_detonated(kind: int, pos: Vector3, _thrower_id: int) -> void:
	match kind:
		GameEnums.UtilityType.SMOKE:
			var sc: SmokeCloud = SmokeCloud.new()
			_entities_root.add_child(sc)
			sc.setup(pos)
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("smoke_pop", pos, -2.0, 1.0, 45.0)
		GameEnums.UtilityType.DISRUPT:
			var df: DisruptionField = DisruptionField.new()
			_entities_root.add_child(df)
			df.setup(pos)
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("disrupt_pop", pos, -2.0, 1.0, 45.0)
		GameEnums.UtilityType.FLASH:
			if not GameState.is_dedicated_server:
				AudioManager.play_3d("flash_pop", pos, 0.0, 1.0, 50.0)
			var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
			for pid_v: Variant in players.keys():
				var p: PlayerController = players[pid_v] as PlayerController
				if not p.health_comp.is_alive:
					continue
				var d: float = p.get_eye_position().distance_to(pos)
				if d > 24.0:
					continue
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p.get_eye_position(), pos, GameEnums.LAYER_WORLD)
				if not space.intersect_ray(q).is_empty():
					continue
				var to_flash: Vector3 = (pos - p.get_eye_position()).normalized()
				var facing: float = (-p.get_aim_basis().z).dot(to_flash)
				var strength: float = clampf((1.0 - d / 24.0) * (0.25 + maxf(0.0, facing) * 0.85), 0.0, 1.0)
				if strength > 0.15:
					p.apply_flash(strength)
					if NetworkManager.is_network_active() and int(pid_v) != 1 and not p.is_bot:
						_rpc_apply_flash.rpc_id(int(pid_v), strength)

func _on_player_interact_pulse(p: PlayerController, holding: bool) -> void:
	if not NetworkManager.is_server():
		return
	# 1. Pick up dropped weapons on E press
	if holding:
		var picked_did: int = -1
		for did_v: Variant in dropped_weapons.keys():
			var dw: DroppedWeapon = dropped_weapons[did_v] as DroppedWeapon
			if dw != null and is_instance_valid(dw) and dw.can_pickup() and p.global_position.distance_to(dw.global_position) <= 2.3:
				picked_did = int(did_v)
				var prev: Dictionary = p.inventory.equip_weapon_id(dw.weapon_id, dw.mag, dw.reserve, true)
				if not prev.is_empty():
					_spawn_dropped_weapon(prev, p.get_eye_position(), Vector3(0, 1.5, 0))
				dw.queue_free()
				dropped_weapons.erase(picked_did)
				if NetworkManager.is_network_active():
					_rpc_remove_drop.rpc(picked_did)
					_rpc_sync_inventory.rpc_id(p.peer_id, p.inventory.to_dict())
				break

	# 2. Objective pickup / deploy / disable
	if mode.has_objective():
		if obj_mgr.try_pickup(p.peer_id, p.team, p.global_position):
			p.inventory.has_objective = true
		var site: String = map.is_in_site(p.global_position)
		obj_mgr.update_interaction(p.peer_id, p.team, p.global_position, holding, p.health_comp.is_alive, site, get_physics_process_delta_time())

func _on_objective_deployed(deployer_id: int, site: String, pos: Vector3) -> void:
	if NetworkManager.is_server():
		round_mgr.notify_objective_deployed()
		if mode.has_economy():
			economy_mgr.reward_plant(deployer_id)
		if players.has(deployer_id):
			(players[deployer_id] as PlayerController).inventory.has_objective = false
		_sync_match_meta()
	if hud != null:
		hud.show_banner("OBJECTIVE DEPLOYED — SITE %s" % site, 3.0, Color(1.0, 0.35, 0.25))
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_beep", pos, 2.0, 1.0, 65.0)

func _on_objective_disabled(_disabler_id: int) -> void:
	if hud != null:
		hud.show_banner("OBJECTIVE DISABLED", 3.0, UITheme.ACCENT_BLUE)

func _on_objective_detonated() -> void:
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_explode", obj_mgr.deployed_pos, 4.0, 0.9, 90.0)
	if hud != null:
		hud.show_banner("OBJECTIVE DETONATED", 3.0, UITheme.ACCENT)

func _on_objective_beep(pos: Vector3, urgency: float) -> void:
	if not GameState.is_dedicated_server:
		AudioManager.play_3d("obj_beep", pos, -2.0 + urgency * 4.0, 1.0 + urgency * 0.45, 60.0)

func _on_interact_progress(actor_id: int, kind: String, progress: float) -> void:
	if actor_id == NetworkManager.get_local_peer_id() and hud != null:
		hud.update_interact(not kind.is_empty(), kind, progress)
	elif NetworkManager.is_network_active() and NetworkManager.is_server():
		var p: PlayerController = players.get(actor_id, null) as PlayerController
		if p != null and not p.is_bot:
			_rpc_interact_progress.rpc_id(actor_id, kind, progress)

func _on_practice_target_hit(_dmg: float, _hz: int, _killed: bool) -> void:
	pass

# === BUYING / ECONOMY (SERVER VALIDATED) ===

func _on_buy_weapon_ui(wid: String) -> void:
	if NetworkManager.is_server():
		var res: String = _server_buy_weapon(NetworkManager.get_local_peer_id(), wid)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res)
	else:
		_rpc_request_buy_weapon.rpc_id(1, wid)

func _on_buy_armor_ui(armor_type: int) -> void:
	if NetworkManager.is_server():
		var res: String = _server_buy_armor(NetworkManager.get_local_peer_id(), armor_type)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res)
	else:
		_rpc_request_buy_armor.rpc_id(1, armor_type)

func _on_buy_utility_ui(utype: int) -> void:
	if NetworkManager.is_server():
		var res: String = _server_buy_utility(NetworkManager.get_local_peer_id(), utype)
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res)
	else:
		_rpc_request_buy_utility.rpc_id(1, utype)

func _on_refund_ui() -> void:
	if NetworkManager.is_server():
		var res: String = _server_refund(NetworkManager.get_local_peer_id())
		var lp: PlayerController = _get_local_player()
		if lp != null and hud != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), res)
	else:
		_rpc_request_refund.rpc_id(1)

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
	if not mode.allow_all_weapons():
		if not economy_mgr.try_spend(pid, w.cost):
			return "Insufficient credits ($%d needed)." % w.cost
		p.inventory.prep_purchases.append({"kind": "weapon", "slot": w.slot, "cost": w.cost, "id": w.id})
	p.inventory.equip_weapon_id(w.id, -1, -1, true)
	if NetworkManager.is_network_active() and pid != 1:
		_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_sync_round_state.rpc(round_mgr.get_state_dict(), economy_mgr.get_snapshot())
	return "Equipped %s." % w.display_name

func _server_buy_armor(pid: int, armor_type: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	var cost: int = EconomyManager.get_armor_cost(armor_type)
	if not mode.allow_all_weapons():
		if not economy_mgr.try_spend(pid, cost):
			return "Insufficient credits ($%d needed)." % cost
		p.inventory.prep_purchases.append({"kind": "armor", "cost": cost})
	p.health_comp.set_armor(armor_type)
	if NetworkManager.is_network_active() and pid != 1:
		_rpc_sync_health.rpc(pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive)
		_rpc_sync_round_state.rpc(round_mgr.get_state_dict(), economy_mgr.get_snapshot())
	return "Armor equipped."

func _server_buy_utility(pid: int, utype: int) -> String:
	var p: PlayerController = players.get(pid, null) as PlayerController
	var err: String = _can_player_buy(p)
	if not err.is_empty():
		return err
	var cost: int = GameEnums.utility_cost(utype)
	if p.inventory.get_utility_count(utype) >= 2:
		return "Maximum %s carried." % GameEnums.utility_name(utype)
	if not mode.allow_all_weapons():
		if not economy_mgr.try_spend(pid, cost):
			return "Insufficient credits ($%d needed)." % cost
		p.inventory.prep_purchases.append({"kind": "utility", "utype": utype, "cost": cost})
	p.inventory.add_utility(utype, 1)
	if NetworkManager.is_network_active() and pid != 1:
		_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_sync_round_state.rpc(round_mgr.get_state_dict(), economy_mgr.get_snapshot())
	return "Bought %s." % GameEnums.utility_name(utype)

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
			if int(last.get("slot", -1)) == GameEnums.WeaponSlot.PRIMARY:
				p.inventory.primary = {}
				p.inventory.active_slot = GameEnums.WeaponSlot.SECONDARY
			else:
				p.inventory.equip_weapon_id(WeaponRegistry.get_default_secondary(), -1, -1, true)
			p.inventory.inventory_changed.emit()
		"armor":
			p.health_comp.set_armor(GameEnums.ArmorType.NONE)
		"utility":
			p.inventory.consume_utility(int(last.get("utype", 0)))
	if NetworkManager.is_network_active() and pid != 1:
		_rpc_sync_inventory.rpc_id(pid, p.inventory.to_dict())
		_rpc_sync_health.rpc(pid, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive)
		_rpc_sync_round_state.rpc(round_mgr.get_state_dict(), economy_mgr.get_snapshot())
	return "Refunded $%d." % cost

func _build_teammate_buy_info(team: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p.team == team:
			var w: WeaponResource = p.inventory.get_active_weapon()
			out.append({
				"name": p.player_name,
				"credits": economy_mgr.get_credits(p.peer_id),
				"weapon": w.display_name if w != null else "None",
			})
	return out

# === SPECTATING ===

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

func _update_hud_frame() -> void:
	if hud == null:
		return
	var lp: PlayerController = _get_local_player()
	if lp == null:
		return

	hud.set_flash(lp.flash_amount)

	# Spectating fallback when dead in competitive/quick play
	if not lp.health_comp.is_alive and mode.has_rounds():
		if _spectated_id < 0 or not players.has(_spectated_id) or not (players[_spectated_id] as PlayerController).health_comp.is_alive:
			_cycle_spectator(1)
		if _spectated_id >= 0 and players.has(_spectated_id):
			var sp: PlayerController = players[_spectated_id] as PlayerController
			_spectate_camera.current = true
			_spectate_camera.global_position = sp.get_eye_position()
			_spectate_camera.global_transform.basis = sp.get_aim_basis()
			hud.set_spectator(true, "SPECTATING: %s  (HP %d)   [A/D switch]" % [sp.player_name, int(ceilf(sp.health_comp.health))])
		else:
			hud.set_spectator(true, "WAITING FOR NEXT ROUND...")
	else:
		_spectate_camera.current = false
		if lp.camera != null:
			lp.camera.current = true
		hud.set_spectator(false)

	var w: WeaponResource = lp.weapon_ctrl.current_weapon
	hud.update_vitals(
		lp.health_comp.health,
		lp.health_comp.armor,
		economy_mgr.get_credits(lp.peer_id),
		w.display_name if w != null else "None",
		lp.weapon_ctrl.mag,
		lp.weapon_ctrl.reserve,
		lp.weapon_ctrl.infinite_ammo,
		lp.inventory.get_utility_count(GameEnums.UtilityType.SMOKE),
		lp.inventory.get_utility_count(GameEnums.UtilityType.FLASH),
		lp.inventory.get_utility_count(GameEnums.UtilityType.DISRUPT)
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
			obj_txt = "SITE %s" % obj_mgr.deployed_site
		elif obj_mgr.carrier_id == lp.peer_id:
			obj_txt = "YOU HAVE DEVICE"

	hud.update_round_bar(
		round_mgr.att_score,
		round_mgr.def_score,
		timer_val,
		phase_txt,
		obj_txt,
		map.get_nearest_callout(lp.global_position)
	)

	# Context prompt
	var prompt: String = ""
	if mode.has_objective() and lp.health_comp.is_alive:
		if lp.team == GameEnums.Team.ATTACKERS and obj_mgr.carrier_id == lp.peer_id and not map.is_in_site(lp.global_position).is_empty():
			prompt = "Hold [E] to Deploy Objective Device"
		elif lp.team == GameEnums.Team.DEFENDERS and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING) and lp.global_position.distance_to(obj_mgr.deployed_pos) <= 2.8:
			prompt = "Hold [E] to Disable Device"
	if prompt.is_empty():
		for did_v: Variant in dropped_weapons.keys():
			var dw: DroppedWeapon = dropped_weapons[did_v] as DroppedWeapon
			if dw != null and is_instance_valid(dw) and lp.global_position.distance_to(dw.global_position) <= 2.3:
				var dw_res: WeaponResource = WeaponRegistry.get_weapon(dw.weapon_id)
				prompt = "Press [E] to pick up %s" % (dw_res.display_name if dw_res != null else dw.weapon_id)
				break
	hud.set_prompt(prompt)

	# Practice stats
	if GameState.is_offline_practice:
		var acc: float = (float(_practice_hits) / maxf(1.0, float(_practice_shots))) * 100.0
		hud.set_practice_info("SHOTS: %d  |  HITS: %d (%.0f%%)  |  HS: %d  |  LAST DMG: %d\n[B] Switch Weapon   [R] Reload   [F3] Net Stats" % [_practice_shots, _practice_hits, acc, _practice_hs, int(roundf(_practice_last_dmg))])
	else:
		hud.set_practice_info("")

	# Minimap data (only show enemies that are legitimately visible!)
	var mates: Array[Dictionary] = []
	var enemies: Array[Vector3] = []
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		if p == lp:
			continue
		if p.team == lp.team and lp.team != GameEnums.Team.FREE_FOR_ALL:
			mates.append({"pos": p.global_position, "alive": p.health_comp.is_alive, "name": p.player_name})
			if p.visual != null:
				p.visual.set_show_overhead(p.health_comp.is_alive, Color(0.32, 0.85, 0.65))
		else:
			if p.visual != null:
				p.visual.set_show_overhead(false)
			if p.health_comp.is_alive and lp.health_comp.is_alive and lp.global_position.distance_to(p.global_position) < 28.0:
				var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(lp.get_eye_position(), p.get_eye_position(), GameEnums.LAYER_WORLD | GameEnums.LAYER_SMOKE)
				q.collide_with_areas = true
				q.collide_with_bodies = true
				if space.intersect_ray(q).is_empty():
					enemies.append(p.global_position)

	var show_obj: bool = mode.has_objective() and (obj_mgr.state == GameEnums.ObjectiveState.DEPLOYED or obj_mgr.state == GameEnums.ObjectiveState.DISABLING or (obj_mgr.state == GameEnums.ObjectiveState.DROPPED and lp.team == GameEnums.Team.ATTACKERS))
	hud.minimap.update_data(lp.global_position, lp.aim_yaw, lp.team, mates, enemies, obj_mgr.get_known_position(), show_obj)

	# Scoreboard
	if _scoreboard_open:
		var rows: Array[Dictionary] = []
		for pid_v: Variant in players.keys():
			var pid: int = int(pid_v)
			var p: PlayerController = players[pid] as PlayerController
			var st: Dictionary = stats.get(pid, {"k": 0, "d": 0, "a": 0})
			rows.append({
				"name": p.player_name,
				"team": p.team,
				"k": int(st["k"]),
				"d": int(st["d"]),
				"a": int(st["a"]),
				"credits": economy_mgr.get_credits(pid),
				"ping": NetworkManager.get_peer_ping(pid),
			})
		hud.update_scoreboard(true, rows)
	else:
		hud.update_scoreboard(false, [])

# === NETWORKING SNAPSHOTS & RPCs ===

func _broadcast_snapshot() -> void:
	var pstates: Dictionary = {}
	for pid_v: Variant in players.keys():
		var pid: int = int(pid_v)
		var p: PlayerController = players[pid] as PlayerController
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
	}
	_rpc_world_snapshot.rpc(_server_time, pstates, obj_s, round_mgr.phase_timer, _dm_timer)
	NetworkManager.diagnostics.record_send(42 * pstates.size())

func _sync_match_meta() -> void:
	if NetworkManager.is_server() and NetworkManager.is_network_active():
		_rpc_sync_round_state.rpc(round_mgr.get_state_dict(), economy_mgr.get_snapshot())

@rpc("any_peer", "unreliable")
func _rpc_submit_inputs(inputs: Array) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if not players.has(sender):
		return
	var last_seq: int = int(_last_client_seq.get(sender, 0))
	var q: Array = _pending_server_inputs.get(sender, [])
	for raw_v: Variant in inputs:
		if not (raw_v is Dictionary):
			continue
		var s: Dictionary = PlayerInput.sanitize(raw_v as Dictionary)
		var seq: int = int(s["seq"])
		if seq > last_seq:
			last_seq = seq
			q.append(s)
	while q.size() > 12:
		q.pop_front()
	_last_client_seq[sender] = last_seq
	_pending_server_inputs[sender] = q
	NetworkManager.diagnostics.record_recv(48 * inputs.size())

@rpc("authority", "unreliable")
func _rpc_world_snapshot(srv_time: float, pstates: Dictionary, obj_s: Dictionary, r_timer: float, dm_t: float) -> void:
	NetworkManager.diagnostics.record_recv(42 * pstates.size(), true)
	_server_time = srv_time
	round_mgr.phase_timer = r_timer
	_dm_timer = dm_t

	obj_mgr.apply_remote_state(int(obj_s["st"]), int(obj_s["cid"]), str(obj_s["site"]), obj_s["pos"] as Vector3, float(obj_s["cd"]))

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
			p.interpolator.push_snapshot(srv_time, d["p"] as Vector3, float(d["y"]), float(d["pi"]), bool(d["c"]), bool(d["g"]))
			if p.visual != null:
				p.visual.set_weapon(str(d["w"]))

@rpc("any_peer", "reliable")
func _rpc_request_full_sync() -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_rpc_sync_round_state.rpc_id(sender, round_mgr.get_state_dict(), economy_mgr.get_snapshot())
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		_rpc_sync_health.rpc_id(sender, p.peer_id, p.health_comp.health, p.health_comp.armor, p.health_comp.armor_type, p.health_comp.is_alive)
		if p.peer_id == sender:
			_rpc_sync_inventory.rpc_id(sender, p.inventory.to_dict())

@rpc("authority", "reliable")
func _rpc_sync_round_state(r_dict: Dictionary, e_dict: Dictionary) -> void:
	round_mgr.apply_state_dict(r_dict)
	economy_mgr.apply_snapshot(e_dict)
	if hud != null and hud.purchase_menu.visible:
		var lp: PlayerController = _get_local_player()
		if lp != null:
			hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team))

@rpc("authority", "reliable")
func _rpc_player_respawned(pid: int, pos: Vector3, yaw: float, inv_dict: Dictionary, retain: bool) -> void:
	if not players.has(pid):
		return
	var p: PlayerController = players[pid] as PlayerController
	p.inventory.from_dict(inv_dict)
	p.respawn_at(pos, yaw, retain, true)
	p.inventory.from_dict(inv_dict)
	p._sync_active_weapon_to_ctrl(true)

@rpc("authority", "reliable")
func _rpc_sync_health(pid: int, hp: float, armor: float, atype: int, alive: bool) -> void:
	if players.has(pid):
		(players[pid] as PlayerController).health_comp.sync_state(hp, armor, atype, alive)

@rpc("authority", "reliable")
func _rpc_sync_inventory(inv_dict: Dictionary) -> void:
	var lp: PlayerController = _get_local_player()
	if lp != null:
		lp.inventory.from_dict(inv_dict)
		lp._sync_active_weapon_to_ctrl(false)

@rpc("any_peer", "reliable")
func _rpc_client_shot(wid: String, origin: Vector3, dirs: PackedVector3Array) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var shooter: PlayerController = players.get(sender, null) as PlayerController
	if shooter == null or not shooter.health_comp.is_alive or not _can_fire_now():
		return
	# Basic validation: origin must be close to player's authoritative eye position
	if origin.distance_to(shooter.get_eye_position()) > 2.2:
		origin = shooter.get_eye_position()
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w == null:
		return
	if dirs.size() > maxi(1, w.pellets) + 1:
		return
	var rewind_sec: float = clampf(float(NetworkManager.get_peer_ping(sender)) * 0.0005, 0.0, LagCompensation.MAX_REWIND_SECONDS)
	_server_resolve_shot(shooter, w, origin, dirs, rewind_sec)
	_rpc_cosmetic_shot.rpc(sender, wid, origin, dirs)

@rpc("authority", "unreliable")
func _rpc_cosmetic_shot(shooter_id: int, wid: String, origin: Vector3, dirs: PackedVector3Array) -> void:
	if shooter_id == NetworkManager.get_local_peer_id() or GameState.is_dedicated_server:
		return
	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w != null:
		AudioManager.play_3d(w.sound_key, origin, -3.0, randf_range(0.95, 1.05), 65.0)
	if players.has(shooter_id):
		var sp: PlayerController = players[shooter_id] as PlayerController
		if sp.visual != null:
			sp.visual.trigger_fire_anim()
	if w != null and not w.is_silenced:
		for d: Vector3 in dirs:
			TracerLine.spawn(_fx_root, origin, origin + d * 48.0)

@rpc("authority", "unreliable")
func _rpc_spawn_impact(hit_pos: Vector3, hit_normal: Vector3, is_player: bool) -> void:
	if GameState.is_dedicated_server:
		return
	ImpactFX.spawn_decal(_fx_root, hit_pos, hit_normal, is_player)
	if not is_player:
		AudioManager.play_3d("impact", hit_pos, -12.0, randf_range(0.9, 1.15), 25.0)

@rpc("authority", "reliable")
func _rpc_hit_confirm(is_hs: bool, killed: bool) -> void:
	if hud != null:
		hud.crosshair.trigger_hitmarker(is_hs)
		if not killed:
			AudioManager.play_2d("hit_head" if is_hs else "hit_body", -4.0)

@rpc("authority", "reliable")
func _rpc_kill_event(aid: int, vid: int, kname: String, wname: String, vname: String, is_hs: bool, new_stats: Dictionary, received: Dictionary, dealt: Dictionary) -> void:
	stats = new_stats.duplicate(true)
	if hud != null:
		hud.push_kill_feed(kname, wname, vname, is_hs)
		if aid == NetworkManager.get_local_peer_id() and aid != vid:
			var stk: int = int(_round_kill_streak.get(aid, 0)) + 1
			_round_kill_streak[aid] = stk
			hud.kill_indicator.trigger_kill(stk, is_hs, vname)
			AudioManager.play_kill_streak(stk)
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

@rpc("authority", "reliable")
func _rpc_spawn_utility_fx(kind: int, pid: int, origin: Vector3, dir: Vector3) -> void:
	if NetworkManager.is_server():
		return
	var proj: UtilityProjectile = UtilityProjectile.new()
	_entities_root.add_child(proj)
	proj.setup(kind, pid, origin, dir)
	proj.detonated.connect(_on_utility_detonated)

@rpc("authority", "reliable")
func _rpc_apply_flash(strength: float) -> void:
	var lp: PlayerController = _get_local_player()
	if lp != null:
		lp.apply_flash(strength)

@rpc("authority", "reliable")
func _rpc_interact_progress(kind: String, progress: float) -> void:
	if hud != null:
		hud.update_interact(not kind.is_empty(), kind, progress)

@rpc("any_peer", "reliable")
func _rpc_request_buy_weapon(wid: String) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_buy_weapon(sender, wid)
	_rpc_buy_feedback.rpc_id(sender, msg)

@rpc("any_peer", "reliable")
func _rpc_request_buy_armor(atype: int) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_buy_armor(sender, atype)
	_rpc_buy_feedback.rpc_id(sender, msg)

@rpc("any_peer", "reliable")
func _rpc_request_buy_utility(utype: int) -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_buy_utility(sender, utype)
	_rpc_buy_feedback.rpc_id(sender, msg)

@rpc("any_peer", "reliable")
func _rpc_request_refund() -> void:
	if not NetworkManager.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = _server_refund(sender)
	_rpc_buy_feedback.rpc_id(sender, msg)

@rpc("authority", "reliable")
func _rpc_buy_feedback(msg: String) -> void:
	var lp: PlayerController = _get_local_player()
	if lp != null and hud != null and hud.purchase_menu.visible:
		hud.purchase_menu.refresh(economy_mgr.get_credits(lp.peer_id), _build_teammate_buy_info(lp.team), msg)

@rpc("authority", "reliable")
func _rpc_side_swap_notify() -> void:
	for pid_v: Variant in players.keys():
		var p: PlayerController = players[pid_v] as PlayerController
		p.set_team(GameEnums.Team.DEFENDERS if p.team == GameEnums.Team.ATTACKERS else GameEnums.Team.ATTACKERS)
	if hud != null:
		hud.show_banner("HALFTIME — SIDES SWAPPED", 3.0, Color(1.0, 0.85, 0.30))

@rpc("authority", "reliable")
func _rpc_match_ended(winner: int, att_s: int, def_s: int) -> void:
	_set_mouse_captured(false)
	var lp: PlayerController = _get_local_player()
	if hud != null:
		hud.show_results("VICTORY" if (lp != null and lp.team == winner) else "DEFEAT", "%s win %d — %d" % [GameEnums.team_name(winner), att_s, def_s], true)

@rpc("authority", "reliable")
func _rpc_dm_ended(winner_name: String, kills: int) -> void:
	_dm_ended = true
	_set_mouse_captured(false)
	if hud != null:
		hud.show_results("MATCH COMPLETE", "Winner: %s (%d Kills)" % [winner_name, kills], true)

@rpc("authority", "reliable")
func _rpc_match_restart() -> void:
	if hud != null:
		hud.show_results("", "", false)
	for pid: int in stats.keys():
		stats[pid] = {"k": 0, "d": 0, "a": 0}
