class_name SkirmishMode
extends GameMode

func _init() -> void:
	mode_type = GameEnums.GameModeType.SKIRMISH

func has_economy() -> bool:
	return true

func has_rounds() -> bool:
	return true

func has_objective() -> bool:
	return false

func allows_respawn() -> bool:
	return false

func allow_all_weapons() -> bool:
	return false
