extends Node

var _elapsed: float = 0.0
var _connected: bool = false
var _got_chat: bool = false
var _got_match: bool = false
var _done: bool = false

func _ready() -> void:
	# Persist across scene change into GameWorld!
	get_parent().call_deferred("remove_child", self)
	get_tree().root.call_deferred("add_child", self)
	call_deferred("_start")

func _start() -> void:
	NetworkManager.connected_to_server.connect(func() -> void:
		_connected = true
		print("[NET-CLI] Connected to server!")
	)
	NetworkManager.chat_message_received.connect(func(s: String, t: String, _tm: int) -> void:
		print("[NET-CLI] Chat: %s: %s" % [s, t])
		if t.contains("Welcome"):
			_got_chat = true
	)
	NetworkManager.match_start_requested.connect(func() -> void:
		_got_match = true
		print("[NET-CLI] Match start RPC received!")
	)
	NetworkManager.servers_discovered.connect(func(servers: Array) -> void:
		for server: Dictionary in servers:
			if server.ip == "127.0.0.1" and int(server.port) == 27025:
				NetworkManager.join_game(server.ip, int(server.port))
				return
	)
	NetworkManager.start_lan_scan()

func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	if _connected and _got_chat and _got_match and NetworkManager.diagnostics.packets_received >= 5:
		_done = true
		var cur: Node = get_tree().current_scene
		var snaps: int = NetworkManager.diagnostics.packets_received
		var ping_ms: int = NetworkManager.diagnostics.ping_ms
		print("[NET-CLI] In scene=%s, recv_pkts=%d, ping=%dms. PASS" % [
			cur.name if cur != null else "null", snaps, ping_ms
		])
		var ok: bool = (cur is GameWorld) and snaps > 0
		NetworkManager.disconnect_game(false)
		get_tree().quit(0 if ok else 1)
	if _elapsed > 8.0:
		_done = true
		push_error("[NET-CLI] Failed: connected=%s chat=%s match=%s" % [_connected, _got_chat, _got_match])
		get_tree().quit(1)
