class_name RoundManager
extends Node

signal phase_changed(phase: int, timer: float, round_number: int)
signal round_ended(winning_team: int, reason: int, att_score: int, def_score: int)
signal side_swap_triggered(att_score: int, def_score: int)
signal match_point_announced(team: int)
signal match_ended(winning_team: int, att_score: int, def_score: int)
signal round_start_triggered(round_number: int)

var phase: int = GameEnums.RoundPhase.WAITING
var phase_timer: float = 0.0
var round_number: int = 0
var att_score: int = 0
var def_score: int = 0
var rounds_to_win: int = 13
var halftime_round: int = 12
var sides_swapped: bool = false
var overtime_enabled: bool = true
var in_overtime: bool = false
var match_winner: int = GameEnums.Team.NONE

func configure(p_rounds_to_win: int, p_overtime: bool) -> void:
	rounds_to_win = maxi(1, p_rounds_to_win)
	halftime_round = maxi(1, rounds_to_win - 1)
	overtime_enabled = p_overtime
	reset_match()

func reset_match() -> void:
	phase = GameEnums.RoundPhase.WAITING
	phase_timer = 0.0
	round_number = 0
	att_score = 0
	def_score = 0
	sides_swapped = false
	in_overtime = false
	match_winner = GameEnums.Team.NONE

func start_next_round() -> void:
	round_number += 1
	phase = GameEnums.RoundPhase.PREPARATION
	phase_timer = GameState.prep_time
	round_start_triggered.emit(round_number)
	phase_changed.emit(phase, phase_timer, round_number)

func notify_objective_deployed() -> void:
	if phase == GameEnums.RoundPhase.ACTIVE:
		phase = GameEnums.RoundPhase.OBJECTIVE_PLANTED
		# Slight buffer so ObjectiveManager always triggers detonation before this safeguard expires
		phase_timer = GameState.objective_countdown + 0.5
		phase_changed.emit(phase, phase_timer, round_number)

func resolve_round_outcome(att_alive: int, def_alive: int, obj_state: int) -> void:
	if phase != GameEnums.RoundPhase.ACTIVE and phase != GameEnums.RoundPhase.OBJECTIVE_PLANTED:
		return

	# Deterministic simultaneous resolution priority:
	# 1. Detonation -> Attackers win
	# 2. Disabled -> Defenders win
	# 3. Before plant: Defender elimination -> Attackers win; Attacker elimination -> Defenders win
	# 4. After plant: Eliminating all Attackers does NOT end round! Only Defender elimination ends early.
	if obj_state == GameEnums.ObjectiveState.DETONATED:
		_finish_round(GameEnums.Team.ATTACKERS, GameEnums.RoundEndReason.OBJECTIVE_DETONATED)
	elif obj_state == GameEnums.ObjectiveState.DISABLED:
		_finish_round(GameEnums.Team.DEFENDERS, GameEnums.RoundEndReason.OBJECTIVE_DISABLED)
	elif phase == GameEnums.RoundPhase.OBJECTIVE_PLANTED:
		if def_alive <= 0:
			_finish_round(GameEnums.Team.ATTACKERS, GameEnums.RoundEndReason.DEFENDERS_ELIMINATED_ALL)
	else:
		if def_alive <= 0 and att_alive > 0:
			_finish_round(GameEnums.Team.ATTACKERS, GameEnums.RoundEndReason.DEFENDERS_ELIMINATED_ALL)
		elif att_alive <= 0:
			_finish_round(GameEnums.Team.DEFENDERS, GameEnums.RoundEndReason.ATTACKERS_ELIMINATED_ALL)

func step(delta: float) -> void:
	if phase == GameEnums.RoundPhase.WAITING or phase == GameEnums.RoundPhase.MATCH_END:
		return
	phase_timer = maxf(0.0, phase_timer - delta)
	if phase_timer > 0.0:
		return

	match phase:
		GameEnums.RoundPhase.PREPARATION:
			phase = GameEnums.RoundPhase.ACTIVE
			phase_timer = GameState.round_time
			phase_changed.emit(phase, phase_timer, round_number)
		GameEnums.RoundPhase.ACTIVE:
			_finish_round(GameEnums.Team.DEFENDERS, GameEnums.RoundEndReason.TIME_EXPIRED)
		GameEnums.RoundPhase.OBJECTIVE_PLANTED:
			# ObjectiveManager triggers detonation directly; safeguard if timer reaches zero
			_finish_round(GameEnums.Team.ATTACKERS, GameEnums.RoundEndReason.OBJECTIVE_DETONATED)
		GameEnums.RoundPhase.ROUND_END:
			_advance_after_round_end()
		GameEnums.RoundPhase.HALFTIME:
			start_next_round()

func _finish_round(winner: int, reason: int) -> void:
	if winner == GameEnums.Team.ATTACKERS:
		att_score += 1
	elif winner == GameEnums.Team.DEFENDERS:
		def_score += 1
	phase = GameEnums.RoundPhase.ROUND_END
	phase_timer = GameState.round_end_time
	round_ended.emit(winner, reason, att_score, def_score)
	phase_changed.emit(phase, phase_timer, round_number)

func _advance_after_round_end() -> void:
	# Check match win (with optional win-by-2 overtime)
	var target: int = rounds_to_win
	if overtime_enabled and att_score == rounds_to_win - 1 and def_score == rounds_to_win - 1:
		in_overtime = true
	if in_overtime:
		if (att_score >= rounds_to_win or def_score >= rounds_to_win) and abs(att_score - def_score) >= 2:
			_end_match(GameEnums.Team.ATTACKERS if att_score > def_score else GameEnums.Team.DEFENDERS)
			return
	else:
		if att_score >= target:
			_end_match(GameEnums.Team.ATTACKERS)
			return
		if def_score >= target:
			_end_match(GameEnums.Team.DEFENDERS)
			return

	# Halftime side swap once
	if not sides_swapped and (att_score + def_score) == halftime_round:
		sides_swapped = true
		var tmp: int = att_score
		att_score = def_score
		def_score = tmp
		phase = GameEnums.RoundPhase.HALFTIME
		phase_timer = 3.0
		side_swap_triggered.emit(att_score, def_score)
		phase_changed.emit(phase, phase_timer, round_number)
		return

	# Match point announcements
	if att_score == target - 1 and not in_overtime:
		match_point_announced.emit(GameEnums.Team.ATTACKERS)
	elif def_score == target - 1 and not in_overtime:
		match_point_announced.emit(GameEnums.Team.DEFENDERS)

	start_next_round()

func _end_match(winner: int) -> void:
	match_winner = winner
	phase = GameEnums.RoundPhase.MATCH_END
	phase_timer = 0.0
	match_ended.emit(winner, att_score, def_score)
	phase_changed.emit(phase, phase_timer, round_number)

func get_state_dict() -> Dictionary:
	return {
		"phase": phase,
		"timer": phase_timer,
		"round": round_number,
		"att": att_score,
		"def": def_score,
		"ot": in_overtime,
		"winner": match_winner,
		"swapped": sides_swapped,
	}

func apply_state_dict(d: Dictionary) -> void:
	var old_phase: int = phase
	var old_round: int = round_number
	phase = int(d.get("phase", phase))
	phase_timer = float(d.get("timer", phase_timer))
	round_number = int(d.get("round", round_number))
	att_score = int(d.get("att", att_score))
	def_score = int(d.get("def", def_score))
	in_overtime = bool(d.get("ot", in_overtime))
	match_winner = int(d.get("winner", match_winner))
	sides_swapped = bool(d.get("swapped", sides_swapped))
	if phase != old_phase or round_number != old_round:
		phase_changed.emit(phase, phase_timer, round_number)
