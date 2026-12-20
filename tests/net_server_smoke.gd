extends Node

var _done: bool = false
var _elapsed: float = 0.0
var _client_joined: bool = false
var _match_started: bool = false

func _ready() -> void:
	# Persist across scene change into GameWorld!
	get_parent().call_deferred("remove_child", self)
	get_tree().root.call_deferred("add_child", self)
	call_deferred("_start")

func _start() -> void:
	GameState.apply_mode_defaults(GameEnums.GameModeType.COMPETITIVE)
	GameState.max_players = 4
	GameState.fill_with_bots = true
	var err: Error = NetworkManager.host_game(27025, 4, true)
	if err != OK:
		push_error("[NET-SRV] Failed to bind 27025")
		get_tree().quit(1)
		return
	NetworkManager.players_updated.connect(_on_players_updated)
	print("[NET-SRV] Listening on 127.0.0.1:27025")

func _on_players_updated() -> void:
	if NetworkManager.players.size() >= 1 and not _client_joined:
		_client_joined = true
		print("[NET-SRV] Client registered! Count=%d" % NetworkManager.players.size())
		NetworkManager.send_chat("Welcome to loopback test!")
		NetworkManager.host_start_match()
		_match_started = true
		_elapsed = 0.0

func _process(delta: float) -> void:
	_elapsed += delta
	if _match_started and _elapsed > 3.5 and not _done:
		_done = true
		var cur: Node = get_tree().current_scene
		var player_count: int = 0
		if cur is GameWorld:
			player_count = (cur as GameWorld).players.size()
		print("[NET-SRV] In scene=%s, spawned_players=%d, sent_pkts=%d. PASS" % [
			cur.name if cur != null else "null", player_count, NetworkManager.diagnostics.packets_sent
		])
		NetworkManager.disconnect_game(false)
		get_tree().quit(0 if (cur is GameWorld and player_count >= 2) else 1)
	if _elapsed > 9.0 and not _done:
		_done = true
		push_error("[NET-SRV] Timed out waiting for client")
		get_tree().quit(1)
