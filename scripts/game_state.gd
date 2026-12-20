extends Node

# Match configuration synced from lobby / CLI
var game_mode: int = GameEnums.GameModeType.COMPETITIVE
var map_name: String = "ascent"
var max_players: int = 4 # Default 2v2 for small LAN matches
var rounds_to_win: int = 13
var short_match: bool = false
var overtime_enabled: bool = true
var deathmatch_score_limit: int = 40
var deathmatch_duration: float = 300.0
var fill_with_bots: bool = true
var bot_difficulty: int = GameEnums.BotDifficulty.MEDIUM
var practice_unlimited_ammo: bool = true
var practice_target_move: bool = true
var is_dedicated_server: bool = false
var is_offline_practice: bool = false

# Default economy / timing config
var starting_credits: int = 800
var max_credits: int = 9000
var win_reward: int = 3000
var loss_rewards: Array[int] = [1900, 2400, 2900]
var kill_reward: int = 200
var plant_reward: int = 300

var prep_time: float = 25.0
var round_time: float = 100.0
var deploy_time: float = 4.0
var objective_countdown: float = 45.0
var disable_time: float = 7.0
var round_end_time: float = 5.0
var armor_absorption: float = 0.66

func apply_mode_defaults(mode: int) -> void:
	game_mode = mode
	match mode:
		GameEnums.GameModeType.COMPETITIVE:
			map_name = MapRegistry.get_default_map_for_mode(mode)
			rounds_to_win = 7 if short_match else 13
			prep_time = 25.0
			round_time = 100.0
			starting_credits = 800
			win_reward = 3000
			loss_rewards = [1900, 2400, 2900]
			is_offline_practice = false
		GameEnums.GameModeType.QUICK_PLAY:
			map_name = MapRegistry.get_default_map_for_mode(mode)
			rounds_to_win = 5
			prep_time = 12.0
			round_time = 75.0
			starting_credits = 1600
			win_reward = 3800
			loss_rewards = [2600, 3200, 3600]
			is_offline_practice = false
		GameEnums.GameModeType.SKIRMISH:
			map_name = MapRegistry.get_default_map_for_mode(mode)
			rounds_to_win = 5
			prep_time = 10.0
			round_time = 45.0
			starting_credits = 2900
			win_reward = 4200
			loss_rewards = [3200, 3600, 4000]
			is_offline_practice = false
		GameEnums.GameModeType.DEATHMATCH:
			map_name = MapRegistry.get_default_map_for_mode(mode)
			prep_time = 0.0
			round_time = deathmatch_duration
			is_offline_practice = false
		GameEnums.GameModeType.PRACTICE:
			map_name = MapRegistry.get_default_map_for_mode(mode)
			prep_time = 0.0
			round_time = 9999.0
			is_offline_practice = true

func get_config_dict() -> Dictionary:
	return {
		"game_mode": game_mode,
		"map_name": map_name,
		"max_players": max_players,
		"rounds_to_win": rounds_to_win,
		"short_match": short_match,
		"overtime_enabled": overtime_enabled,
		"deathmatch_score_limit": deathmatch_score_limit,
		"deathmatch_duration": deathmatch_duration,
		"fill_with_bots": fill_with_bots,
		"bot_difficulty": bot_difficulty,
	}

func apply_config_dict(d: Dictionary) -> void:
	if d.has("game_mode"):
		game_mode = int(d["game_mode"])
	if d.has("map_name"):
		map_name = str(d["map_name"])
	map_name = MapRegistry.sanitize_map_for_mode(map_name, game_mode)
	if d.has("max_players"):
		max_players = clampi(int(d["max_players"]), 2, 10)
	if d.has("short_match"):
		short_match = bool(d["short_match"])
	if d.has("rounds_to_win"):
		rounds_to_win = clampi(int(d["rounds_to_win"]), 1, 20)
	if d.has("overtime_enabled"):
		overtime_enabled = bool(d["overtime_enabled"])
	if d.has("deathmatch_score_limit"):
		deathmatch_score_limit = clampi(int(d["deathmatch_score_limit"]), 5, 100)
	if d.has("deathmatch_duration"):
		deathmatch_duration = clampf(float(d["deathmatch_duration"]), 60.0, 1200.0)
	if d.has("fill_with_bots"):
		fill_with_bots = bool(d["fill_with_bots"])
	if d.has("bot_difficulty"):
		bot_difficulty = clampi(int(d["bot_difficulty"]), 0, 2)

	match game_mode:
		GameEnums.GameModeType.COMPETITIVE:
			prep_time = 25.0
			round_time = 100.0
			starting_credits = 800
			win_reward = 3000
			loss_rewards = [1900, 2400, 2900]
		GameEnums.GameModeType.QUICK_PLAY:
			rounds_to_win = 5
			prep_time = 12.0
			round_time = 75.0
			starting_credits = 1600
			win_reward = 3800
			loss_rewards = [2600, 3200, 3600]
		GameEnums.GameModeType.SKIRMISH:
			rounds_to_win = 5
			prep_time = 10.0
			round_time = 45.0
			starting_credits = 2900
			win_reward = 4200
			loss_rewards = [3200, 3600, 4000]
		GameEnums.GameModeType.DEATHMATCH:
			prep_time = 0.0
			round_time = deathmatch_duration
		GameEnums.GameModeType.PRACTICE:
			prep_time = 0.0
			round_time = 9999.0

func go_to_scene(scene_path: String) -> void:
	if scene_path == "res://scenes/game_world.tscn" and DisplayServer.get_name() != "headless" and not is_dedicated_server and LoadingScreen != null:
		LoadingScreen.load_scene(scene_path)
		return
	get_tree().change_scene_to_file(scene_path)
