class_name LobbyManager
extends RefCounted

static func are_all_ready(players: Dictionary) -> bool:
	if players.is_empty():
		return false
	for pid: int in players.keys():
		if not bool(players[pid].get("ready", false)):
			return false
	return true

static func count_team(players: Dictionary, team: int) -> int:
	var c: int = 0
	for pid: int in players.keys():
		if int(players[pid].get("team", 0)) == team:
			c += 1
	return c

static func get_host_address_display() -> String:
	if not NetworkManager.online_room_code.is_empty():
		var t_label: String = NetworkManager.transport_name(NetworkManager.transport_mode)
		return "CODE: %s  ·  %s" % [NetworkManager.online_room_code, t_label]
	return "%s:%d" % [NetworkManager.server_ip_hint, NetworkManager.active_port]

static func get_copy_value() -> String:
	if not NetworkManager.online_room_code.is_empty():
		return NetworkManager.online_room_code
	return "%s:%d" % [NetworkManager.server_ip_hint, NetworkManager.active_port]
