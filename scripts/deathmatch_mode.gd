class_name DeathmatchMode
extends GameMode

var is_practice: bool = false

func _init(practice: bool = false) -> void:
	is_practice = practice
	mode_type = GameEnums.GameModeType.PRACTICE if practice else GameEnums.GameModeType.DEATHMATCH

func has_economy() -> bool:
	return false

func has_rounds() -> bool:
	return false

func has_objective() -> bool:
	return false

func allows_respawn() -> bool:
	return true

func allow_all_weapons() -> bool:
	return true
