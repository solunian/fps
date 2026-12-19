class_name GameMode
extends Node

var mode_type: int = GameEnums.GameModeType.COMPETITIVE

func has_economy() -> bool:
	return false

func has_rounds() -> bool:
	return false

func has_objective() -> bool:
	return false

func allows_respawn() -> bool:
	return false

func allow_all_weapons() -> bool:
	return false

func get_mode_label() -> String:
	return GameEnums.mode_name(mode_type)
