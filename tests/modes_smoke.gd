extends Node

var _stage: int = 0
var _timer: float = 0.0
var _ok: bool = true

func _ready() -> void:
	get_parent().call_deferred("remove_child", self)
	get_tree().root.call_deferred("add_child", self)
	call_deferred("_next_stage")

func _next_stage() -> void:
	_timer = 0.0
	match _stage:
		0:
			print("[MODES] Stage 0: MainMenu")
			get_tree().change_scene_to_file("res://scenes/main.tscn")
		1:
			print("[MODES] Stage 1: Practice Range")
			GameState.apply_mode_defaults(GameEnums.GameModeType.PRACTICE)
			get_tree().change_scene_to_file("res://scenes/game_world.tscn")
		2:
			var gw: GameWorld = get_tree().current_scene as GameWorld
			if gw == null or gw.map.practice_targets.size() < 5:
				push_error("[MODES] Practice targets missing!")
				_ok = false
			elif gw.players.size() != 1:
				push_error("[MODES] Practice range should have 0 enemies (got %d players)!" % gw.players.size())
				_ok = false
			else:
				print("[MODES] Practice Range OK (players=%d, targets=%d)" % [gw.players.size(), gw.map.practice_targets.size()])
				# Exercise movement simulation on local player
				var p: PlayerController = gw.players[1] as PlayerController
				var start_pos: Vector3 = p.global_position
				var start_z: float = p.global_position.z
				var fwd: Dictionary = {"seq": 100, "mx": 0.0, "my": -1.0, "yaw": 0.0, "pitch": 0.0, "btn": 0}
				for _i: int in range(30):
					p.simulate_movement(fwd, 1.0 / 60.0, false)
				print("[MODES] Player movement deltaZ=%.2fm (OK=%s)" % [p.global_position.z - start_z, p.global_position.z < start_z - 0.5])
				if not (p.global_position.z < start_z - 0.5):
					_ok = false
				# Exercise buy weapon -> close buy menu -> input unblocked
				gw._toggle_buy_menu()
				gw._on_buy_weapon_ui("phantom")
				gw._close_buy_menu()
				if gw._buy_open or p.input_blocked or p.inventory.get_active_weapon_id() != "phantom":
					push_error("[MODES] Buy menu equip/close left bad state! open=%s blocked=%s wid=%s" % [gw._buy_open, p.input_blocked, p.inventory.get_active_weapon_id()])
					_ok = false
				# Exercise practice respawn restores position, HP, and keeps weapon
				p.health_comp.apply_damage(150.0, 99, "vandal", GameEnums.HitZone.HEAD)
				gw.respawn_local_practice()
				if not p.health_comp.is_alive or p.global_position.distance_to(start_pos) > 0.2 or p.inventory.get_active_weapon_id() != "phantom":
					push_error("[MODES] Practice respawn failed! alive=%s dist=%.2f wid=%s" % [p.health_comp.is_alive, p.global_position.distance_to(start_pos), p.inventory.get_active_weapon_id()])
					_ok = false
				else:
					print("[MODES] Practice Buy + Respawn OK")
			print("[MODES] Stage 2: Deathmatch (host + bots)")
			GameState.apply_mode_defaults(GameEnums.GameModeType.DEATHMATCH)
			GameState.max_players = 4
			GameState.fill_with_bots = true
			NetworkManager.host_game(27029, 4, false)
			NetworkManager.fill_bot_slots()
			get_tree().change_scene_to_file("res://scenes/game_world.tscn")
		3:
			var gw2: GameWorld = get_tree().current_scene as GameWorld
			if gw2 == null or gw2.players.size() < 4:
				push_error("[MODES] Deathmatch failed to spawn 4 players!")
				_ok = false
			else:
				print("[MODES] Deathmatch OK (players=%d, mode=%d)" % [gw2.players.size(), GameState.game_mode])
			NetworkManager.disconnect_game(false)
			print("[MODES] Stage 3: Skirmish (host + bots on Courtyard)")
			GameState.apply_mode_defaults(GameEnums.GameModeType.SKIRMISH)
			GameState.max_players = 4
			GameState.fill_with_bots = true
			NetworkManager.host_game(27031, 4, false)
			NetworkManager.fill_bot_slots()
			get_tree().change_scene_to_file("res://scenes/game_world.tscn")
		4:
			var gw3: GameWorld = get_tree().current_scene as GameWorld
			if gw3 == null or gw3.players.size() < 4 or gw3.map.map_id != "courtyard" or gw3.mode.has_objective():
				push_error("[MODES] Skirmish check failed!")
				_ok = false
			else:
				print("[MODES] Skirmish OK (map=%s, players=%d)" % [gw3.map.map_id, gw3.players.size()])
			NetworkManager.disconnect_game(false)
			print("[MODES] Stage 4: Lobby")
			NetworkManager.host_game(27030, 4, false)
			get_tree().change_scene_to_file("res://scenes/lobby.tscn")
		5:
			print("[MODES] Lobby OK. Cleaning up.")
			NetworkManager.disconnect_game(false)
			print("[MODES] ALL STAGES %s" % ("PASSED" if _ok else "FAILED"))
			get_tree().quit(0 if _ok else 1)

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= 0.9:
		_stage += 1
		_next_stage()
