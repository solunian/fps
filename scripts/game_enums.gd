class_name GameEnums
extends RefCounted

enum Team {
	NONE = 0,
	ATTACKERS = 1,
	DEFENDERS = 2,
	FREE_FOR_ALL = 3,
}

enum GameModeType {
	COMPETITIVE = 0,
	QUICK_PLAY = 1,
	DEATHMATCH = 2,
	PRACTICE = 3,
}

enum RoundPhase {
	WAITING = 0,
	PREPARATION = 1,
	ACTIVE = 2,
	OBJECTIVE_PLANTED = 3,
	ROUND_END = 4,
	HALFTIME = 5,
	MATCH_END = 6,
}

enum RoundEndReason {
	NONE = 0,
	ATTACKERS_ELIMINATED_ALL = 1,
	DEFENDERS_ELIMINATED_ALL = 2,
	OBJECTIVE_DETONATED = 3,
	OBJECTIVE_DISABLED = 4,
	TIME_EXPIRED = 5,
}

enum WeaponSlot {
	PRIMARY = 0,
	SECONDARY = 1,
	MELEE = 2,
	UTILITY = 3,
	OBJECTIVE = 4,
}

enum WeaponCategory {
	SIDEARM = 0,
	SMG = 1,
	SHOTGUN = 2,
	RIFLE = 3,
	SNIPER = 4,
	MELEE = 5,
	HEAVY = 6,
}

enum FireMode {
	SEMI = 0,
	AUTO = 1,
	BURST = 2,
	MELEE = 3,
}

enum HitZone {
	BODY = 0,
	HEAD = 1,
	LIMBS = 2,
}

enum UtilityType {
	NONE = 0,
	SMOKE = 1,
	FLASH = 2,
	DISRUPT = 3,
}

enum ArmorType {
	NONE = 0,
	LIGHT = 1,
	HEAVY = 2,
}

enum ObjectiveState {
	UNASSIGNED = 0,
	CARRIED = 1,
	DROPPED = 2,
	DEPLOYING = 3,
	DEPLOYED = 4,
	DISABLING = 5,
	DISABLED = 6,
	DETONATED = 7,
}

enum BotDifficulty {
	EASY = 0,
	MEDIUM = 1,
	HARD = 2,
}

const LAYER_WORLD: int = 1 << 0
const LAYER_PLAYER: int = 1 << 1
const LAYER_HITBOX: int = 1 << 2
const LAYER_INTERACTABLE: int = 1 << 3
const LAYER_PROJECTILE: int = 1 << 4
const LAYER_SMOKE: int = 1 << 5
const LAYER_BARRIER: int = 1 << 6

const DEFAULT_PORT: int = 27015
const DISCOVERY_PORT: int = 27016

static func team_name(team: int) -> String:
	match team:
		Team.ATTACKERS:
			return "Attackers"
		Team.DEFENDERS:
			return "Defenders"
		Team.FREE_FOR_ALL:
			return "FFA"
		_:
			return "Spectator"

static func team_color(team: int) -> Color:
	match team:
		Team.ATTACKERS:
			return Color(0.92, 0.36, 0.24)
		Team.DEFENDERS:
			return Color(0.24, 0.62, 0.92)
		Team.FREE_FOR_ALL:
			return Color(0.90, 0.72, 0.24)
		_:
			return Color(0.70, 0.72, 0.76)

static func mode_name(mode: int) -> String:
	match mode:
		GameModeType.COMPETITIVE:
			return "Competitive"
		GameModeType.QUICK_PLAY:
			return "Quick Play"
		GameModeType.DEATHMATCH:
			return "Deathmatch"
		GameModeType.PRACTICE:
			return "Practice Range"
		_:
			return "Unknown"

static func difficulty_name(diff: int) -> String:
	match diff:
		BotDifficulty.EASY:
			return "Easy"
		BotDifficulty.MEDIUM:
			return "Medium"
		BotDifficulty.HARD:
			return "Hard"
		_:
			return "Medium"

static func utility_name(u: int) -> String:
	match u:
		UtilityType.SMOKE:
			return "Smoke"
		UtilityType.FLASH:
			return "Flash"
		UtilityType.DISRUPT:
			return "Disruption"
		_:
			return "None"

static func utility_cost(u: int) -> int:
	match u:
		UtilityType.SMOKE:
			return 200
		UtilityType.FLASH:
			return 200
		UtilityType.DISRUPT:
			return 300
		_:
			return 0
