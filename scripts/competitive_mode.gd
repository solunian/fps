class_name CompetitiveMode
extends GameMode

var is_quick_play: bool = false

func _init(quick: bool = false) -> void:
	is_quick_play = quick
	mode_type = GameEnums.GameModeType.QUICK_PLAY if quick else GameEnums.GameModeType.COMPETITIVE

func has_economy() -> bool:
	return true

func has_rounds() -> bool:
	return true

func has_objective() -> bool:
	return true

func allows_respawn() -> bool:
	return false

func allow_all_weapons() -> bool:
	return false
