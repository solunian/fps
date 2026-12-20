class_name MapRegistry
extends RefCounted

const MAP_CATALOG: Array[Dictionary] = [
	{
		"id": "ascent",
		"name": "Ascent",
		"size_label": "Large",
		"category": "tactical",
		"modes": [
			GameEnums.GameModeType.COMPETITIVE,
			GameEnums.GameModeType.QUICK_PLAY,
			GameEnums.GameModeType.DEATHMATCH,
		],
	},
	{
		"id": "warehouse",
		"name": "Warehouse",
		"size_label": "Compact",
		"category": "tactical",
		"modes": [
			GameEnums.GameModeType.COMPETITIVE,
			GameEnums.GameModeType.QUICK_PLAY,
			GameEnums.GameModeType.DEATHMATCH,
		],
	},
	{
		"id": "courtyard",
		"name": "Courtyard",
		"size_label": "Small",
		"category": "skirmish",
		"modes": [
			GameEnums.GameModeType.SKIRMISH,
			GameEnums.GameModeType.DEATHMATCH,
		],
	},
	{
		"id": "dockside",
		"name": "Dockside",
		"size_label": "Small",
		"category": "skirmish",
		"modes": [
			GameEnums.GameModeType.SKIRMISH,
			GameEnums.GameModeType.DEATHMATCH,
		],
	},
	{
		"id": "arena",
		"name": "Arena",
		"size_label": "Small",
		"category": "skirmish",
		"modes": [
			GameEnums.GameModeType.SKIRMISH,
			GameEnums.GameModeType.DEATHMATCH,
			GameEnums.GameModeType.PRACTICE,
		],
	},
]

static func get_allowed_maps(mode: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in MAP_CATALOG:
		var modes: Array = entry["modes"] as Array
		if modes.has(mode):
			result.append(entry)
	return result

static func get_allowed_map_ids(mode: int) -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in get_allowed_maps(mode):
		ids.append(str(entry["id"]))
	return ids

static func is_map_allowed_for_mode(map_id: String, mode: int) -> bool:
	var target: String = map_id.to_lower()
	for entry: Dictionary in get_allowed_maps(mode):
		if str(entry["id"]) == target:
			return true
	return false

static func get_default_map_for_mode(mode: int) -> String:
	match mode:
		GameEnums.GameModeType.COMPETITIVE, GameEnums.GameModeType.QUICK_PLAY:
			return "ascent"
		GameEnums.GameModeType.SKIRMISH:
			return "courtyard"
		GameEnums.GameModeType.DEATHMATCH, GameEnums.GameModeType.PRACTICE:
			return "arena"
		_:
			var allowed: Array[String] = get_allowed_map_ids(mode)
			return allowed[0] if not allowed.is_empty() else "ascent"

static func sanitize_map_for_mode(map_id: String, mode: int) -> String:
	var target: String = map_id.to_lower()
	if is_map_allowed_for_mode(target, mode):
		return target
	return get_default_map_for_mode(mode)

static func get_map_info(map_id: String) -> Dictionary:
	var target: String = map_id.to_lower()
	for entry: Dictionary in MAP_CATALOG:
		if str(entry["id"]) == target:
			return entry
	return {}

static func get_map_display_name(map_id: String) -> String:
	var info: Dictionary = get_map_info(map_id)
	if info.is_empty():
		return map_id.capitalize()
	return str(info["name"])

static func create_map(map_id: String) -> MapBase:
	match map_id.to_lower():
		"ascent":
			return AscentMap.new()
		"courtyard":
			return CourtyardMap.new()
		"dockside":
			return DocksideMap.new()
		"arena":
			return ArenaMap.new()
		"warehouse":
			return WarehouseMap.new()
		_:
			return AscentMap.new()
