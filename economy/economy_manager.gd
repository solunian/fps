class_name EconomyManager
extends Node

signal economy_updated

# peer_id -> credits
var credits: Dictionary = {}
var team_loss_streak: Dictionary = {
	GameEnums.Team.ATTACKERS: 0,
	GameEnums.Team.DEFENDERS: 0,
}

func reset_all(player_ids: Array[int]) -> void:
	credits.clear()
	for pid: int in player_ids:
		credits[pid] = GameState.starting_credits
	team_loss_streak[GameEnums.Team.ATTACKERS] = 0
	team_loss_streak[GameEnums.Team.DEFENDERS] = 0
	economy_updated.emit()

func ensure_player(pid: int) -> void:
	if not credits.has(pid):
		credits[pid] = GameState.starting_credits

func get_credits(pid: int) -> int:
	return int(credits.get(pid, 0))

func add_credits(pid: int, amount: int) -> void:
	ensure_player(pid)
	credits[pid] = clampi(int(credits[pid]) + amount, 0, GameState.max_credits)
	economy_updated.emit()

func try_spend(pid: int, amount: int) -> bool:
	ensure_player(pid)
	if amount < 0 or int(credits[pid]) < amount:
		return false
	credits[pid] = int(credits[pid]) - amount
	economy_updated.emit()
	return true

func reward_kill(killer_id: int) -> void:
	add_credits(killer_id, GameState.kill_reward)

func reward_plant(planter_id: int) -> void:
	add_credits(planter_id, GameState.plant_reward)

func award_round_end(winning_team: int, player_teams: Dictionary) -> void:
	var losing_team: int = GameEnums.Team.DEFENDERS if winning_team == GameEnums.Team.ATTACKERS else GameEnums.Team.ATTACKERS
	team_loss_streak[winning_team] = 0
	var streak: int = int(team_loss_streak.get(losing_team, 0)) + 1
	team_loss_streak[losing_team] = streak

	var loss_pay: int = 0
	if not GameState.loss_rewards.is_empty():
		var loss_idx: int = clampi(streak - 1, 0, GameState.loss_rewards.size() - 1)
		loss_pay = GameState.loss_rewards[loss_idx]

	for pid_var: Variant in player_teams.keys():
		var pid: int = int(pid_var)
		var team: int = int(player_teams[pid_var])
		if team == winning_team:
			add_credits(pid, GameState.win_reward)
		elif team == losing_team:
			add_credits(pid, loss_pay)

static func get_armor_cost(armor_type: int) -> int:
	match armor_type:
		GameEnums.ArmorType.LIGHT:
			return 400
		GameEnums.ArmorType.HEAVY:
			return 1000
		_:
			return 0

func get_snapshot() -> Dictionary:
	return {
		"credits": credits.duplicate(),
		"loss_streak": team_loss_streak.duplicate(),
	}

func apply_snapshot(snap: Dictionary) -> void:
	credits.clear()
	var c_var: Variant = snap.get("credits", {})
	if c_var is Dictionary:
		var c: Dictionary = c_var as Dictionary
		for k: Variant in c.keys():
			credits[int(k)] = int(c[k])
	var ls_var: Variant = snap.get("loss_streak", {})
	if ls_var is Dictionary:
		var ls: Dictionary = ls_var as Dictionary
		for k: Variant in ls.keys():
			team_loss_streak[int(k)] = int(ls[k])
	economy_updated.emit()
