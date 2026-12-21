extends Node

signal peer_connected(peer_id: int)
signal peer_disconnected(peer_id: int)
signal server_started(port: int)
signal connected_to_server
signal connection_failed(reason: String)
signal server_closed(reason: String)
signal players_updated
signal chat_message_received(sender: String, text: String, team: int)
signal match_config_updated
signal servers_discovered(servers: Array)
signal match_start_requested
signal return_to_lobby_requested
signal peer_game_world_ready(peer_id: int)
signal online_status_changed(status_text: String)
signal online_room_ready(code: String, room: Dictionary)
signal online_rooms_updated(rooms: Array, error_msg: String)

enum TransportMode {
	ENET = 0,
	WEBSOCKET = 1,
	RELAY = 2,
}

const DISCOVERY_MAGIC: String = "FPS_LAN_V1"
const HEARTBEAT_INTERVAL_SEC: float = 15.0
const RelayPeerScript := preload("res://networking/ws_relay_peer.gd")
const OnlineServiceScript := preload("res://networking/online_service.gd")

# Dedicated ENet channels prevent head-of-line blocking on Wi-Fi packet loss:
# 0 = reliable ordered state/round/economy/lobby/chat
# 1 = unreliable world snapshots & redundant client inputs
# 2 = reliable combat/hit confirms/health sync
# 3 = unreliable cosmetics, tracers, impacts, ping/pong
const NET_CHANNEL_COUNT: int = 4
const CH_STATE: int = 0
const CH_SNAPSHOT: int = 1
const CH_COMBAT: int = 2
const CH_COSMETIC: int = 3

var enet_peer: ENetMultiplayerPeer = null
var ws_peer: WebSocketMultiplayerPeer = null
var relay_peer: RelayPeerScript = null
var transport_mode: int = TransportMode.ENET
var is_hosting: bool = false
var is_connected_client: bool = false
var active_port: int = GameEnums.DEFAULT_PORT
var server_ip_hint: String = "127.0.0.1"

# Online cloud state (Cloudflare Workers directory / relay / dedicated server)
var online_service: OnlineServiceScript = null
var online_room_code: String = ""
var online_host_token: String = ""
var online_is_public: bool = true
var online_server_name: String = ""
var online_public_host_override: String = ""
var online_ws_url: String = ""
var online_relay_url: String = ""
var online_status: String = ""
var online_registered: bool = false
var _online_heartbeat_timer: float = 0.0
var _online_pending_host: bool = false
var _online_pending_max_players: int = 10
var _online_pending_dedicated: bool = false
var _online_pending_port: int = GameEnums.DEFAULT_PORT
var _online_pending_transport: int = TransportMode.RELAY
var _online_re_register_cooldown: float = 0.0

# peer_id -> {"name": String, "team": int, "ready": bool, "ping": int, "is_bot": bool}
var players: Dictionary = {}
var diagnostics: NetworkDiagnostics = NetworkDiagnostics.new()

# LAN UDP discovery
var _udp_listen: PacketPeerUDP = null
var _udp_query: PacketPeerUDP = null
var _query_timer: float = 0.0
var _ping_timer: float = 0.0
var _stats_timer: float = 0.0
var _discovered: Dictionary = {} # "ip:port" -> info dict
var _is_scanning: bool = false
var _next_bot_id: int = 9001

# Scene readiness tracking so GameWorld RPCs are never sent before a peer loads GameWorld
var _peers_in_game_world: Dictionary = {} # peer_id -> true
var server_in_game_world: bool = false
var local_in_game_world: bool = false

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	server_ip_hint = get_local_ip()
	online_service = OnlineServiceScript.new()
	online_service.name = "OnlineService"
	add_child(online_service)
	online_service.rooms_fetched.connect(_on_online_rooms_fetched)
	online_service.room_registered.connect(_on_online_room_registered)
	online_service.room_resolved.connect(_on_online_room_resolved)
	online_service.heartbeat_completed.connect(_on_online_heartbeat_completed)
	online_service.upnp_completed.connect(_on_upnp_completed)

func _exit_tree() -> void:
	if online_service != null and is_hosting and not online_room_code.is_empty() and not online_host_token.is_empty():
		online_service.unregister_room(online_room_code, online_host_token)

static func transport_name(mode: int) -> String:
	match mode:
		TransportMode.WEBSOCKET:
			return "WS"
		TransportMode.RELAY:
			return "RELAY"
		_:
			return "ENET"

static func transport_from_string(raw: String) -> int:
	var s: String = raw.strip_edges().to_lower()
	if s == "ws" or s == "websocket":
		return TransportMode.WEBSOCKET
	if s == "relay":
		return TransportMode.RELAY
	return TransportMode.ENET

static func transport_to_string(mode: int) -> String:
	match mode:
		TransportMode.WEBSOCKET:
			return "ws"
		TransportMode.RELAY:
			return "relay"
		_:
			return "enet"

func _process(delta: float) -> void:
	diagnostics.update(delta)

	# Reply directly to the ephemeral port each browser bound.
	if is_hosting and _udp_listen != null:
		while _udp_listen.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _udp_listen.get_packet()
			var from_ip: String = _udp_listen.get_packet_ip()
			var from_port: int = _udp_listen.get_packet_port()
			var msg: String = pkt.get_string_from_utf8()
			if msg == DISCOVERY_MAGIC + "|PING":
				_send_beacon_to(from_ip, from_port)

	# Client LAN discovery listener
	if _is_scanning and _udp_query != null:
		while _udp_query.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _udp_query.get_packet()
			var from_ip: String = _udp_query.get_packet_ip()
			var msg: String = pkt.get_string_from_utf8()
			if msg.begins_with(DISCOVERY_MAGIC + "|INFO|"):
				var json_str: String = msg.substr((DISCOVERY_MAGIC + "|INFO|").length())
				var parsed: Variant = JSON.parse_string(json_str)
				if parsed is Dictionary:
					var d: Dictionary = parsed as Dictionary
					d["ip"] = from_ip
					d["last_seen"] = Time.get_ticks_msec()
					var key: String = "%s:%d" % [from_ip, int(d.get("port", GameEnums.DEFAULT_PORT))]
					_discovered[key] = d
		_query_timer += delta
		if _query_timer >= 1.0:
			_query_timer = 0.0
			send_lan_probe()
			_prune_and_emit_servers()

	# Fast ENet / Relay transport stats polling (RTT, jitter, packet loss) every 250ms
	if (is_connected_client or is_hosting) and (enet_peer != null or relay_peer != null):
		_stats_timer += delta
		if _stats_timer >= 0.25:
			_stats_timer = 0.0
			_poll_enet_stats()

	# Online directory heartbeat while hosting an online room/dedicated server
	if is_hosting and online_registered and not online_room_code.is_empty() and not online_host_token.is_empty():
		_online_heartbeat_timer += delta
		if _online_heartbeat_timer >= HEARTBEAT_INTERVAL_SEC:
			_online_heartbeat_timer = 0.0
			_send_online_heartbeat()
	elif _online_re_register_cooldown > 0.0:
		_online_re_register_cooldown = maxf(0.0, _online_re_register_cooldown - delta)
		if _online_re_register_cooldown <= 0.0 and is_hosting and online_service != null and online_room_code.is_empty() and not online_server_name.is_empty():
			_register_current_room_online()

	# Periodic ping measurement fallback & scoreboard sync
	if is_connected_client or is_hosting:
		_ping_timer += delta
		if _ping_timer >= 1.0:
			_ping_timer = 0.0
			if not is_hosting and multiplayer.has_multiplayer_peer():
				_rpc_ping.rpc_id(1, Time.get_ticks_msec())
			elif is_hosting:
				_broadcast_pings()

func is_network_active() -> bool:
	return multiplayer.has_multiplayer_peer() and (is_hosting or is_connected_client)

func is_server() -> bool:
	if not is_network_active():
		return true
	return multiplayer.is_server()

func get_local_peer_id() -> int:
	if not is_network_active():
		return 1
	return multiplayer.get_unique_id()

func get_local_ip() -> String:
	return _select_lan_ip(IP.get_local_interfaces())

func _select_lan_ip(interfaces: Array) -> String:
	var best_ip := "127.0.0.1"
	var best_score := -1
	for adapter: Dictionary in interfaces:
		var device := str(adapter.get("name", "")).to_lower()
		var label := str(adapter.get("friendly", "")).to_lower()
		# Windows often exposes a GUID as the device name. Check both names.
		var virtual := false
		for marker: String in ["warp", "cloudflare", "vpn", "tun", "tap", "wireguard", "tailscale", "zerotier", "virtual", "vethernet", "vmnet", "vbox", "docker", "bridge"]:
			if marker in device or marker in label:
				virtual = true
				break
		var physical := device.begins_with("en") or device.begins_with("eth") or device.begins_with("wl") or "wi-fi" in label or "ethernet" in label
		for address: String in adapter.get("addresses", []):
			if ":" in address or not address.is_valid_ip_address() or address.begins_with("127.") or address == "0.0.0.0":
				continue
			var second := address.get_slice(".", 1).to_int()
			var private_ip := address.begins_with("10.") or address.begins_with("192.168.") or (address.begins_with("172.") and second >= 16 and second <= 31)
			# Keep tunnels available for VPN-only games and link-local for direct cables.
			var score := 0 if virtual else (4 if physical else 2)
			if private_ip:
				score += 1
			if address.begins_with("169.254."):
				score = 0
			if score > best_score:
				best_score = score
				best_ip = address
	return best_ip

func host_game(port: int = GameEnums.DEFAULT_PORT, max_players: int = 10, dedicated: bool = false) -> Error:
	disconnect_game(false)
	active_port = port
	server_ip_hint = get_local_ip()
	GameState.is_dedicated_server = dedicated
	GameState.is_offline_practice = false

	enet_peer = ENetMultiplayerPeer.new()
	var err: Error = enet_peer.create_server(port, maxi(2, max_players), NET_CHANNEL_COUNT)
	if err != OK:
		enet_peer = null
		connection_failed.emit("Failed to host on port %d (error %d)" % [port, err])
		return err

	multiplayer.multiplayer_peer = enet_peer
	is_hosting = true
	is_connected_client = false
	players.clear()

	if not dedicated:
		players[1] = {
			"name": SettingsManager.player_name,
			"team": GameEnums.Team.ATTACKERS,
			"ready": true,
			"ping": 0,
			"is_bot": false,
		}

	_start_lan_beacon()
	players_updated.emit()
	server_started.emit(port)
	return OK

func join_game(ip: String, port: int = GameEnums.DEFAULT_PORT) -> Error:
	if OS.has_feature("web"):
		connection_failed.emit("Web builds cannot use direct UDP/ENet. Join a Cloud Relay or WS room.")
		return ERR_UNAVAILABLE
	disconnect_game(false)
	active_port = port
	server_ip_hint = ip
	transport_mode = TransportMode.ENET
	GameState.is_dedicated_server = false
	GameState.is_offline_practice = false

	enet_peer = ENetMultiplayerPeer.new()
	var err: Error = enet_peer.create_client(ip, port, NET_CHANNEL_COUNT)
	if err != OK:
		enet_peer = null
		connection_failed.emit("Failed to connect to %s:%d (error %d)" % [ip, port, err])
		return err

	multiplayer.multiplayer_peer = enet_peer
	is_hosting = false
	is_connected_client = false
	players.clear()
	return OK

func join_websocket(ws_url: String) -> Error:
	disconnect_game(false)
	transport_mode = TransportMode.WEBSOCKET
	online_ws_url = ws_url
	server_ip_hint = ws_url
	GameState.is_dedicated_server = false
	GameState.is_offline_practice = false

	ws_peer = WebSocketMultiplayerPeer.new()
	ws_peer.outbound_buffer_size = 262144
	ws_peer.inbound_buffer_size = 262144
	var err: Error = ws_peer.create_client(ws_url)
	if err != OK:
		ws_peer = null
		connection_failed.emit("Failed to connect via WebSocket to %s (error %d)" % [ws_url, err])
		return err

	multiplayer.multiplayer_peer = ws_peer
	is_hosting = false
	is_connected_client = false
	players.clear()
	_set_online_status("Connecting via WebSocket...")
	return OK

func join_relay(relay_url: String, code: String = "") -> Error:
	disconnect_game(false)
	transport_mode = TransportMode.RELAY
	online_relay_url = relay_url
	online_room_code = OnlineServiceScript.normalize_room_code(code)
	server_ip_hint = online_room_code if not online_room_code.is_empty() else relay_url
	GameState.is_dedicated_server = false
	GameState.is_offline_practice = false

	relay_peer = RelayPeerScript.new()
	var err: Error = relay_peer.connect_as_client(relay_url)
	if err != OK:
		relay_peer = null
		connection_failed.emit("Failed to connect to Cloud Relay (error %d)" % err)
		return err

	multiplayer.multiplayer_peer = relay_peer
	is_hosting = false
	is_connected_client = false
	players.clear()
	_set_online_status("Connecting to room %s via Cloud Relay..." % online_room_code)
	return OK

func join_by_code(code: String) -> void:
	if online_service == null:
		connection_failed.emit("Online service unavailable.")
		return
	var clean_code: String = OnlineServiceScript.normalize_room_code(code)
	_set_online_status("Looking up room %s..." % clean_code)
	online_service.lookup_room_code(clean_code)

func join_online_room(room: Dictionary) -> Error:
	var t_mode: int = transport_from_string(str(room.get("transport", "enet")))
	var code: String = OnlineServiceScript.normalize_room_code(str(room.get("code", "")))
	online_room_code = code
	match t_mode:
		TransportMode.RELAY:
			var rurl: String = str(room.get("relay_url", ""))
			if rurl.is_empty() and online_service != null:
				rurl = OnlineServiceScript.build_relay_url(online_service.get_registry_url(), code)
			if rurl.is_empty():
				connection_failed.emit("Missing relay URL for room %s." % code)
				return ERR_INVALID_PARAMETER
			return join_relay(rurl, code)
		TransportMode.WEBSOCKET:
			var wurl: String = str(room.get("ws_url", ""))
			if wurl.is_empty():
				connection_failed.emit("Missing WebSocket URL for room %s." % code)
				return ERR_INVALID_PARAMETER
			var ws_err: Error = join_websocket(wurl)
			if ws_err == OK:
				online_room_code = code
			return ws_err
		_:
			var host_ip: String = str(room.get("host", ""))
			var port: int = int(room.get("port", GameEnums.DEFAULT_PORT))
			if host_ip.is_empty():
				connection_failed.emit("Room %s has no host address." % code)
				return ERR_INVALID_PARAMETER
			var enet_err: Error = join_game(host_ip, port)
			if enet_err == OK:
				online_room_code = code
				_set_online_status("Connecting directly to %s (%s:%d)..." % [code, host_ip, port])
			return enet_err

func refresh_online_rooms() -> void:
	if online_service != null:
		online_service.fetch_rooms()

func host_online_game(
	t_mode: int = TransportMode.RELAY,
	port: int = GameEnums.DEFAULT_PORT,
	max_players: int = 10,
	is_public: bool = true,
	dedicated: bool = false,
	server_name: String = "",
	public_host_override: String = "",
	ws_url_override: String = ""
) -> Error:
	if online_service == null or not online_service.has_registry_url():
		var msg: String = "Set a Cloudflare Worker Registry URL first (see cloud/lobby-worker/README.md)."
		_set_online_status(msg)
		connection_failed.emit(msg)
		return ERR_UNCONFIGURED
	if OS.has_feature("web") and t_mode != TransportMode.RELAY:
		var msg: String = "Web builds can only host via Cloud Relay."
		_set_online_status(msg)
		connection_failed.emit(msg)
		return ERR_UNAVAILABLE

	disconnect_game(false)
	active_port = port
	online_is_public = is_public
	online_server_name = server_name.strip_edges()
	if online_server_name.is_empty():
		online_server_name = "FPS Dedicated Server" if dedicated else "%s's Online Lobby" % SettingsManager.player_name
	online_public_host_override = public_host_override.strip_edges()
	online_ws_url = ws_url_override.strip_edges()
	transport_mode = t_mode
	_online_pending_host = true
	_online_pending_max_players = maxi(2, max_players)
	_online_pending_dedicated = dedicated
	_online_pending_port = port
	_online_pending_transport = t_mode
	GameState.max_players = clampi(max_players, 2, 10)
	GameState.is_dedicated_server = dedicated
	GameState.is_offline_practice = false

	# For direct ENet or direct WebSocket, bind the local listener immediately.
	if t_mode == TransportMode.ENET:
		var err: Error = host_game(port, max_players, dedicated)
		if err != OK:
			_online_pending_host = false
			return err
		# Restore online metadata cleared by host_game -> disconnect_game.
		transport_mode = TransportMode.ENET
		online_is_public = is_public
		online_server_name = server_name.strip_edges() if not server_name.strip_edges().is_empty() else ("FPS Dedicated Server" if dedicated else "%s's Online Lobby" % SettingsManager.player_name)
		online_public_host_override = public_host_override.strip_edges()
		online_ws_url = ws_url_override.strip_edges()
		_online_pending_host = true
		_online_pending_max_players = maxi(2, max_players)
		_online_pending_dedicated = dedicated
		_online_pending_port = port
		_online_pending_transport = t_mode
		if not dedicated and online_public_host_override.is_empty():
			_set_online_status("Opening UPnP port UDP %d & registering room..." % port)
			online_service.start_upnp_mapping(port)
		else:
			_set_online_status("Registering ENet server online...")
		_register_current_room_online()
		return OK

	if t_mode == TransportMode.WEBSOCKET:
		server_ip_hint = online_ws_url if not online_ws_url.is_empty() else "ws://0.0.0.0:%d" % port
		ws_peer = WebSocketMultiplayerPeer.new()
		ws_peer.outbound_buffer_size = 262144
		ws_peer.inbound_buffer_size = 262144
		var ws_err: Error = ws_peer.create_server(port)
		if ws_err != OK:
			ws_peer = null
			_online_pending_host = false
			connection_failed.emit("Failed to bind WebSocket server on port %d (err %d)" % [port, ws_err])
			return ws_err
		multiplayer.multiplayer_peer = ws_peer
		is_hosting = true
		is_connected_client = false
		players.clear()
		if not dedicated:
			players[1] = {
				"name": SettingsManager.player_name,
				"team": GameEnums.Team.ATTACKERS,
				"ready": true,
				"ping": 0,
				"is_bot": false,
			}
		players_updated.emit()
		server_started.emit(port)
		_set_online_status("Registering WebSocket server online...")
		_register_current_room_online()
		return OK

	# Cloud Relay: register room first to receive code + host_token, then open host WS.
	_set_online_status("Creating Cloud Relay room...")
	_register_current_room_online()
	return OK

func _register_current_room_online() -> void:
	if online_service == null:
		return
	var payload: Dictionary = {
		"name": online_server_name if not online_server_name.is_empty() else ("%s's Server" % SettingsManager.player_name),
		"port": _online_pending_port if _online_pending_host else active_port,
		"transport": transport_to_string(_online_pending_transport if _online_pending_host else transport_mode),
		"mode": GameState.game_mode,
		"map": GameState.map_name,
		"players": players.size(),
		"max_players": GameState.max_players,
		"is_public": online_is_public,
		"is_dedicated": GameState.is_dedicated_server,
		"version": str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
	}
	if not online_public_host_override.is_empty():
		payload["host"] = online_public_host_override
	if not online_ws_url.is_empty():
		payload["ws_url"] = online_ws_url
	online_service.register_room(payload)

func _send_online_heartbeat() -> void:
	if online_service == null or online_room_code.is_empty() or online_host_token.is_empty():
		return
	online_service.send_heartbeat(online_room_code, online_host_token, {
		"name": online_server_name,
		"mode": GameState.game_mode,
		"map": GameState.map_name,
		"players": players.size(),
		"max_players": GameState.max_players,
		"is_public": online_is_public,
	})

func _set_online_status(msg: String) -> void:
	online_status = msg
	online_status_changed.emit(msg)

func _on_online_rooms_fetched(rooms: Array, error_msg: String) -> void:
	online_rooms_updated.emit(rooms, error_msg)

func _on_online_room_resolved(room: Dictionary, error_msg: String) -> void:
	if not error_msg.is_empty() or room.is_empty():
		_set_online_status(error_msg if not error_msg.is_empty() else "Room not found.")
		connection_failed.emit(online_status)
		return
	join_online_room(room)

func _on_online_room_registered(room: Dictionary, host_token: String, error_msg: String) -> void:
	if not error_msg.is_empty() or room.is_empty():
		_online_pending_host = false
		_set_online_status("Online registration failed: %s" % error_msg)
		if _online_pending_transport == TransportMode.RELAY and not is_hosting:
			connection_failed.emit(online_status)
		return

	online_room_code = OnlineServiceScript.normalize_room_code(str(room.get("code", "")))
	online_host_token = host_token
	online_registered = true
	_online_heartbeat_timer = 0.0
	var registered_transport: int = transport_from_string(str(room.get("transport", "enet")))
	if registered_transport == TransportMode.ENET:
		var detected_host: String = str(room.get("host", ""))
		if not detected_host.is_empty():
			server_ip_hint = detected_host
	elif registered_transport == TransportMode.RELAY:
		online_relay_url = str(room.get("relay_url", ""))
		if online_relay_url.is_empty() and online_service != null:
			online_relay_url = OnlineServiceScript.build_relay_url(online_service.get_registry_url(), online_room_code)
		if not is_hosting:
			relay_peer = RelayPeerScript.new()
			var err: Error = relay_peer.connect_as_host(online_relay_url, online_host_token)
			if err != OK:
				relay_peer = null
				_online_pending_host = false
				online_service.unregister_room(online_room_code, online_host_token)
				online_room_code = ""
				online_host_token = ""
				online_registered = false
				connection_failed.emit("Failed to open Cloud Relay host socket (err %d)" % err)
				return
			multiplayer.multiplayer_peer = relay_peer
			is_hosting = true
			is_connected_client = false
			transport_mode = TransportMode.RELAY
			server_ip_hint = online_room_code
			players.clear()
			if not _online_pending_dedicated:
				players[1] = {
					"name": SettingsManager.player_name,
					"team": GameEnums.Team.ATTACKERS,
					"ready": true,
					"ping": 0,
					"is_bot": false,
				}
			players_updated.emit()
			server_started.emit(0)

	_online_pending_host = false
	var vis: String = "LISTED" if online_is_public else "CODE ONLY"
	_set_online_status("ONLINE · %s · %s" % [transport_name(transport_mode), vis])
	online_room_ready.emit(online_room_code, room)

func _on_online_heartbeat_completed(ok: bool, error_msg: String) -> void:
	if not ok and ("not found" in error_msg.to_lower() or "expired" in error_msg.to_lower()):
		online_registered = false
		online_room_code = ""
		online_host_token = ""
		_online_re_register_cooldown = 2.0

func _on_upnp_completed(ok: bool, external_ip: String, status_msg: String) -> void:
	if ok:
		if not external_ip.is_empty():
			server_ip_hint = external_ip
		_set_online_status("UPnP OPEN · %s" % ("LISTED" if online_is_public else "CODE ONLY"))
	else:
		_set_online_status(status_msg)

func disconnect_game(emit_signal_flag: bool = true) -> void:
	stop_lan_scan()
	_stop_lan_beacon()
	if online_service != null:
		if is_hosting and not online_room_code.is_empty() and not online_host_token.is_empty():
			online_service.unregister_room(online_room_code, online_host_token)
		online_service.clear_upnp_mapping()
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	enet_peer = null
	ws_peer = null
	relay_peer = null
	transport_mode = TransportMode.ENET
	var was_active: bool = is_hosting or is_connected_client
	is_hosting = false
	is_connected_client = false
	online_room_code = ""
	online_host_token = ""
	online_relay_url = ""
	online_ws_url = ""
	online_registered = false
	online_server_name = ""
	online_public_host_override = ""
	_online_heartbeat_timer = 0.0
	_online_pending_host = false
	_online_re_register_cooldown = 0.0
	_set_online_status("")
	_peers_in_game_world.clear()
	server_in_game_world = false
	local_in_game_world = false
	players.clear()
	if emit_signal_flag and was_active:
		server_closed.emit("Disconnected")

func _start_lan_beacon() -> void:
	_stop_lan_beacon()
	_udp_listen = PacketPeerUDP.new()
	var err: Error = _udp_listen.bind(GameEnums.DISCOVERY_PORT, "0.0.0.0")
	if err != OK:
		push_warning("LAN discovery unavailable on UDP %d. Join by IP instead." % GameEnums.DISCOVERY_PORT)
		_udp_listen = null

func _stop_lan_beacon() -> void:
	if _udp_listen != null:
		_udp_listen.close()
		_udp_listen = null

func _send_beacon_to(ip: String, port: int) -> void:
	if _udp_listen == null:
		return
	var info: Dictionary = {
		"name": "%s's Server" % SettingsManager.player_name if not GameState.is_dedicated_server else "FPS Dedicated Server",
		"port": active_port,
		"mode": GameState.game_mode,
		"map": GameState.map_name,
		"players": players.size(),
		"max_players": GameState.max_players,
	}
	var payload: String = DISCOVERY_MAGIC + "|INFO|" + JSON.stringify(info)
	_udp_listen.set_dest_address(ip, port)
	_udp_listen.put_packet(payload.to_utf8_buffer())

func start_lan_scan() -> void:
	stop_lan_scan()
	_discovered.clear()
	_udp_query = PacketPeerUDP.new()
	var err: Error = _udp_query.bind(0, "0.0.0.0")
	if err != OK:
		_udp_query = null
		return
	_udp_query.set_broadcast_enabled(true)
	_query_timer = 0.0
	_is_scanning = true
	send_lan_probe()

func send_lan_probe() -> void:
	if _udp_query == null:
		return
	var pkt: PackedByteArray = (DISCOVERY_MAGIC + "|PING").to_utf8_buffer()
	_udp_query.set_dest_address("255.255.255.255", GameEnums.DISCOVERY_PORT)
	_udp_query.put_packet(pkt)
	_udp_query.set_dest_address("127.0.0.1", GameEnums.DISCOVERY_PORT)
	_udp_query.put_packet(pkt)

func stop_lan_scan() -> void:
	_is_scanning = false
	if _udp_query != null:
		_udp_query.close()
		_udp_query = null

func _prune_and_emit_servers() -> void:
	var now: int = Time.get_ticks_msec()
	var list: Array = []
	for key: String in _discovered.keys():
		var d: Dictionary = _discovered[key]
		if now - int(d.get("last_seen", 0)) > 6000:
			_discovered.erase(key)
		else:
			list.append(d)
	servers_discovered.emit(list)

func _on_peer_connected(id: int) -> void:
	if is_hosting:
		peer_connected.emit(id)
		# Wait for client to register name; send config right away
		_rpc_sync_config.rpc_id(id, GameState.get_config_dict())

func _on_peer_disconnected(id: int) -> void:
	_peers_in_game_world.erase(id)
	if players.has(id):
		players.erase(id)
		players_updated.emit()
		if is_hosting:
			_rpc_sync_players.rpc(players)
	peer_disconnected.emit(id)

func _on_connected_to_server() -> void:
	is_connected_client = true
	_rpc_register_player.rpc_id(1, SettingsManager.player_name)
	connected_to_server.emit()

func _on_connection_failed() -> void:
	disconnect_game(false)
	connection_failed.emit("Connection failed. Check IP, port, and firewall.")

func _on_server_disconnected() -> void:
	var reason: String = "Host closed the server."
	if relay_peer != null and not relay_peer.get_close_reason().is_empty():
		reason = relay_peer.get_close_reason()
	disconnect_game(false)
	server_closed.emit(reason)

func _pick_balanced_team() -> int:
	if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
		return GameEnums.Team.FREE_FOR_ALL
	var att: int = 0
	var def: int = 0
	for pid: int in players.keys():
		var t: int = int(players[pid]["team"])
		if t == GameEnums.Team.ATTACKERS:
			att += 1
		elif t == GameEnums.Team.DEFENDERS:
			def += 1
	return GameEnums.Team.ATTACKERS if att <= def else GameEnums.Team.DEFENDERS

func _sanitize_name(raw: String) -> String:
	var cleaned: String = raw.strip_edges().substr(0, 20)
	if cleaned.is_empty():
		return "Player"
	return cleaned

func add_bot(team: int = -1) -> int:
	if not is_hosting:
		return -1
	var bid: int = _next_bot_id
	_next_bot_id += 1
	var t: int = team if team > 0 else _pick_balanced_team()
	var bot_names: Array[String] = ["Alpha", "Bravo", "Cobalt", "Delta", "Echo", "Frost", "Ghost", "Kilo", "Nova", "Orion"]
	var bname: String = "BOT %s" % bot_names[bid % bot_names.size()]
	players[bid] = {
		"name": bname,
		"team": t,
		"ready": true,
		"ping": 0,
		"is_bot": true,
	}
	players_updated.emit()
	if is_network_active():
		_rpc_sync_players.rpc(players)
	return bid

func remove_bots() -> void:
	if not is_hosting:
		return
	var to_erase: Array[int] = []
	for pid: int in players.keys():
		if bool(players[pid].get("is_bot", false)):
			to_erase.append(pid)
	for pid: int in to_erase:
		players.erase(pid)
	if not to_erase.is_empty():
		players_updated.emit()
		if is_network_active():
			_rpc_sync_players.rpc(players)

func fill_bot_slots() -> void:
	if not is_hosting:
		return
	remove_bots()
	if not GameState.fill_with_bots:
		return
	var target: int = GameState.max_players
	while players.size() < target:
		add_bot()

func get_player_name(pid: int) -> String:
	if players.has(pid):
		return str(players[pid]["name"])
	return "Player %d" % pid

func get_player_team(pid: int) -> int:
	if players.has(pid):
		return int(players[pid]["team"])
	return GameEnums.Team.NONE

func get_peer_ping(pid: int) -> int:
	if players.has(pid):
		return int(players[pid].get("ping", 0))
	return 0

func set_local_team(team: int) -> void:
	if is_hosting:
		_apply_team_change(1, team)
	elif is_connected_client:
		_rpc_request_team.rpc_id(1, team)

func toggle_local_ready() -> void:
	if is_hosting:
		if players.has(1):
			players[1]["ready"] = not bool(players[1]["ready"])
			players_updated.emit()
			_rpc_sync_players.rpc(players)
	elif is_connected_client:
		_rpc_toggle_ready.rpc_id(1)

func send_chat(text: String) -> void:
	var msg: String = text.strip_edges().substr(0, 140)
	if msg.is_empty():
		return
	if is_hosting:
		var pname: String = get_player_name(1) if players.has(1) else "Server"
		var pteam: int = get_player_team(1)
		_rpc_chat_broadcast.rpc(pname, msg, pteam)
	elif is_connected_client:
		_rpc_chat_submit.rpc_id(1, msg)
	else:
		chat_message_received.emit(SettingsManager.player_name, msg, GameEnums.Team.ATTACKERS)

func update_match_config(cfg: Dictionary) -> void:
	if not is_hosting:
		return
	GameState.apply_config_dict(cfg)
	match_config_updated.emit()
	if is_network_active():
		_rpc_sync_config.rpc(GameState.get_config_dict())

func host_start_match() -> void:
	if not is_hosting:
		return
	if GameState.fill_with_bots:
		fill_bot_slots()
	# Ensure FFA teams for Deathmatch, balanced for Competitive/Quick Play
	if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH:
		for pid: int in players.keys():
			players[pid]["team"] = GameEnums.Team.FREE_FOR_ALL
	else:
		for pid: int in players.keys():
			if int(players[pid]["team"]) != GameEnums.Team.ATTACKERS and int(players[pid]["team"]) != GameEnums.Team.DEFENDERS:
				players[pid]["team"] = _pick_balanced_team()
	_peers_in_game_world.clear()
	server_in_game_world = false
	if is_network_active():
		_rpc_server_game_world_state.rpc(false)
	_rpc_sync_config.rpc(GameState.get_config_dict())
	_rpc_sync_players.rpc(players)
	_rpc_start_match.rpc()

func host_return_to_lobby() -> void:
	if not is_hosting:
		return
	_peers_in_game_world.clear()
	server_in_game_world = false
	if is_network_active():
		_rpc_server_game_world_state.rpc(false)
	_rpc_return_to_lobby.rpc()

func notify_game_world_ready() -> void:
	local_in_game_world = true
	if is_hosting:
		server_in_game_world = true
		if is_network_active():
			_rpc_server_game_world_state.rpc(true)
	elif is_connected_client and multiplayer.has_multiplayer_peer():
		_rpc_client_game_world_ready.rpc_id(1)

func notify_game_world_exiting() -> void:
	local_in_game_world = false
	if is_hosting:
		server_in_game_world = false
		_peers_in_game_world.clear()
		if is_network_active():
			_rpc_server_game_world_state.rpc(false)
	elif is_connected_client and multiplayer.has_multiplayer_peer():
		_rpc_client_game_world_left.rpc_id(1)

func get_game_world_peers() -> Array[int]:
	var out: Array[int] = []
	if not is_network_active():
		return out
	var self_id: int = get_local_peer_id()
	for pid_v: Variant in _peers_in_game_world.keys():
		var pid: int = int(pid_v)
		if pid != self_id:
			out.append(pid)
	return out

func is_peer_in_game_world(pid: int) -> bool:
	return _peers_in_game_world.has(pid)

func _apply_team_change(pid: int, new_team: int) -> void:
	if not players.has(pid):
		return
	if new_team != GameEnums.Team.ATTACKERS and new_team != GameEnums.Team.DEFENDERS and new_team != GameEnums.Team.FREE_FOR_ALL:
		return
	players[pid]["team"] = new_team
	players_updated.emit()
	_rpc_sync_players.rpc(players)

func _poll_enet_stats() -> void:
	if not is_network_active():
		return
	if relay_peer != null and is_connected_client and not is_hosting:
		var relay_rtt: int = relay_peer.get_rtt_ms()
		if relay_rtt > 0:
			diagnostics.ping_ms = clampi(relay_rtt, 0, 2000)
		return
	if enet_peer == null:
		return
	if is_connected_client and not is_hosting:
		var srv_peer: ENetPacketPeer = enet_peer.get_peer(1)
		if srv_peer != null and srv_peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
			var rtt: int = int(srv_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			var rtt_var: float = float(srv_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))
			var loss_raw: float = float(srv_peer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS))
			var loss_pct: float = clampf((loss_raw / 65536.0) * 100.0, 0.0, 100.0)
			if rtt > 0:
				diagnostics.ping_ms = clampi(rtt, 0, 2000)
			diagnostics.jitter_ms = clampf(rtt_var, 0.0, 500.0)
			diagnostics.packet_loss_pct = loss_pct
	elif is_hosting:
		for pid_v: Variant in players.keys():
			var pid: int = int(pid_v)
			if pid == 1 or bool(players[pid].get("is_bot", false)):
				continue
			var cpeer: ENetPacketPeer = enet_peer.get_peer(pid)
			if cpeer != null and cpeer.get_state() == ENetPacketPeer.STATE_CONNECTED:
				var rtt: int = int(cpeer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
				var rtt_var: float = float(cpeer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE))
				var loss_raw: float = float(cpeer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS))
				if rtt > 0:
					players[pid]["ping"] = clampi(rtt, 0, 2000)
				players[pid]["jitter"] = clampf(rtt_var, 0.0, 500.0)
				players[pid]["loss"] = clampf((loss_raw / 65536.0) * 100.0, 0.0, 100.0)

func _broadcast_pings() -> void:
	var ping_map: Dictionary = {}
	for pid: int in players.keys():
		ping_map[pid] = int(players[pid].get("ping", 0))
	if is_network_active():
		_rpc_sync_pings.rpc(ping_map)

# === RPCs ===

@rpc("any_peer", "reliable")
func _rpc_register_player(raw_name: String) -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	players[sender] = {
		"name": _sanitize_name(raw_name),
		"team": _pick_balanced_team(),
		"ready": false,
		"ping": 0,
		"is_bot": false,
	}
	players_updated.emit()
	_rpc_sync_players.rpc(players)
	_rpc_chat_broadcast.rpc("SYSTEM", "%s joined the lobby." % players[sender]["name"], GameEnums.Team.NONE)

@rpc("authority", "reliable")
func _rpc_sync_players(new_players: Dictionary) -> void:
	players = new_players.duplicate(true)
	players_updated.emit()

@rpc("authority", "reliable")
func _rpc_sync_config(cfg: Dictionary) -> void:
	GameState.apply_config_dict(cfg)
	match_config_updated.emit()

@rpc("any_peer", "reliable")
func _rpc_request_team(team: int) -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_apply_team_change(sender, team)

@rpc("any_peer", "reliable")
func _rpc_toggle_ready() -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if players.has(sender):
		players[sender]["ready"] = not bool(players[sender]["ready"])
		players_updated.emit()
		_rpc_sync_players.rpc(players)

@rpc("any_peer", "reliable")
func _rpc_chat_submit(raw_msg: String) -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var msg: String = raw_msg.strip_edges().substr(0, 140)
	if msg.is_empty():
		return
	_rpc_chat_broadcast.rpc(get_player_name(sender), msg, get_player_team(sender))

@rpc("authority", "call_local", "reliable")
func _rpc_chat_broadcast(sender_name: String, text: String, team: int) -> void:
	chat_message_received.emit(sender_name, text, team)

@rpc("authority", "call_local", "reliable")
func _rpc_start_match() -> void:
	match_start_requested.emit()
	GameState.go_to_scene("res://scenes/game_world.tscn")

@rpc("authority", "call_local", "reliable")
func _rpc_return_to_lobby() -> void:
	local_in_game_world = false
	server_in_game_world = false
	_peers_in_game_world.clear()
	return_to_lobby_requested.emit()
	GameState.go_to_scene("res://scenes/lobby.tscn")

@rpc("any_peer", "reliable")
func _rpc_client_game_world_ready() -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_peers_in_game_world[sender] = true
	if server_in_game_world:
		_rpc_server_game_world_state.rpc_id(sender, true)
	peer_game_world_ready.emit(sender)

@rpc("any_peer", "reliable")
func _rpc_client_game_world_left() -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_peers_in_game_world.erase(sender)

@rpc("authority", "reliable")
func _rpc_server_game_world_state(active: bool) -> void:
	server_in_game_world = active

@rpc("any_peer", "unreliable", "call_remote", 3)
func _rpc_ping(client_msec: int) -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	_rpc_pong.rpc_id(sender, client_msec)

@rpc("authority", "unreliable", "call_remote", 3)
func _rpc_pong(client_msec: int) -> void:
	var rtt: int = clampi(Time.get_ticks_msec() - client_msec, 0, 2000)
	if diagnostics.ping_ms <= 0:
		diagnostics.ping_ms = rtt
	_rpc_report_ping.rpc_id(1, rtt)

@rpc("any_peer", "unreliable", "call_remote", 3)
func _rpc_report_ping(rtt_ms: int) -> void:
	if not is_hosting:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if players.has(sender) and int(players[sender].get("ping", 0)) <= 0:
		players[sender]["ping"] = clampi(rtt_ms, 0, 2000)

@rpc("authority", "unreliable", "call_remote", 3)
func _rpc_sync_pings(ping_map: Dictionary) -> void:
	for pid_var: Variant in ping_map.keys():
		var pid: int = int(pid_var)
		if players.has(pid):
			players[pid]["ping"] = int(ping_map[pid_var])
	if diagnostics.ping_ms <= 0:
		diagnostics.ping_ms = int(players.get(get_local_peer_id(), {}).get("ping", diagnostics.ping_ms))
