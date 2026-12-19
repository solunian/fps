extends Control

var _join_panel: PanelContainer
var _ip_edit: LineEdit
var _port_edit: LineEdit
var _status_lbl: Label
var _server_list: VBoxContainer
var _settings_open: bool = false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	# Check CLI arguments for dedicated headless server mode
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	if args.has("--dedicated") or args.has("--server"):
		_boot_dedicated_server(args)
		return

	_build_ui()
	NetworkManager.connected_to_server.connect(_on_connected)
	NetworkManager.connection_failed.connect(_on_conn_failed)
	NetworkManager.servers_discovered.connect(_on_servers_found)

func _boot_dedicated_server(args: PackedStringArray) -> void:
	var port: int = GameEnums.DEFAULT_PORT
	var max_p: int = 10
	for i: int in range(args.size()):
		if args[i] == "--port" and i + 1 < args.size():
			port = int(args[i + 1])
		elif args[i] == "--max-players" and i + 1 < args.size():
			max_p = clampi(int(args[i + 1]), 2, 10)
		elif args[i] == "--mode" and i + 1 < args.size():
			var m: String = args[i + 1].to_lower()
			if m == "dm" or m == "deathmatch":
				GameState.apply_mode_defaults(GameEnums.GameModeType.DEATHMATCH)
			elif m == "quick":
				GameState.apply_mode_defaults(GameEnums.GameModeType.QUICK_PLAY)
			else:
				GameState.apply_mode_defaults(GameEnums.GameModeType.COMPETITIVE)
		elif args[i] == "--map" and i + 1 < args.size():
			GameState.map_name = args[i + 1].to_lower()
	GameState.max_players = max_p
	var err: Error = NetworkManager.host_game(port, max_p, true)
	if err != OK:
		push_error("Dedicated server failed to bind port %d" % port)
		get_tree().quit(1)
		return
	print("FPS Dedicated Server listening on UDP port %d (%s, %s)" % [port, GameEnums.mode_name(GameState.game_mode), GameState.map_name])
	GameState.go_to_scene("res://scenes/lobby.tscn")

func _build_ui() -> void:
	# Clean minimalist dark gradient-style backdrop
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.08, 0.10, 0.13, 1.0)
	add_child(bg)

	# Subtle tactical accent bar along left edge
	var stripe: ColorRect = ColorRect.new()
	stripe.position = Vector2(0, 0)
	stripe.size = Vector2(8, 2000)
	stripe.color = UITheme.ACCENT
	add_child(stripe)

	# Left menu column
	var left: VBoxContainer = VBoxContainer.new()
	left.position = Vector2(76, 110)
	left.custom_minimum_size = Vector2(310, 480)
	left.add_theme_constant_override("separation", 12)
	add_child(left)

	var title: Label = UITheme.make_label("FPS", 64, UITheme.TEXT_MAIN)
	left.add_child(title)
	var sub: Label = UITheme.make_label("TACTICAL MULTIPLAYER SHOOTER", 13, UITheme.ACCENT)
	left.add_child(sub)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	left.add_child(spacer)

	var play_b: Button = UITheme.make_button("PLAY  (QUICK MATCH vs BOTS)", true, 46)
	play_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		GameState.apply_mode_defaults(GameEnums.GameModeType.QUICK_PLAY)
		GameState.fill_with_bots = true
		GameState.max_players = 4
		NetworkManager.host_game(GameEnums.DEFAULT_PORT, 4, false)
		NetworkManager.fill_bot_slots()
		GameState.go_to_scene("res://scenes/game_world.tscn")
	)
	left.add_child(play_b)

	var host_b: Button = UITheme.make_button("HOST LAN MATCH", false, 44)
	host_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		GameState.apply_mode_defaults(GameEnums.GameModeType.COMPETITIVE)
		var err: Error = NetworkManager.host_game(GameEnums.DEFAULT_PORT, 10, false)
		if err == OK:
			GameState.go_to_scene("res://scenes/lobby.tscn")
		else:
			_status_lbl.text = "Could not host on port %d" % GameEnums.DEFAULT_PORT
	)
	left.add_child(host_b)

	var join_b: Button = UITheme.make_button("JOIN LAN MATCH", false, 44)
	join_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		_join_panel.visible = not _join_panel.visible
		if _join_panel.visible:
			NetworkManager.start_lan_scan()
		else:
			NetworkManager.stop_lan_scan()
	)
	left.add_child(join_b)

	var prac_b: Button = UITheme.make_button("PRACTICE RANGE", false, 44)
	prac_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		NetworkManager.disconnect_game(false)
		GameState.apply_mode_defaults(GameEnums.GameModeType.PRACTICE)
		GameState.go_to_scene("res://scenes/game_world.tscn")
	)
	left.add_child(prac_b)

	var set_b: Button = UITheme.make_button("SETTINGS", false, 42)
	set_b.pressed.connect(_open_settings)
	left.add_child(set_b)

	var quit_b: Button = UITheme.make_button("QUIT", false, 42)
	quit_b.pressed.connect(func() -> void: get_tree().quit())
	left.add_child(quit_b)

	_status_lbl = UITheme.make_label("Local IP: %s  |  UDP Port: %d" % [NetworkManager.get_local_ip(), GameEnums.DEFAULT_PORT], 12, UITheme.TEXT_MUTED)
	left.add_child(_status_lbl)

	# Right panel: Join LAN browser + manual IP
	_join_panel = PanelContainer.new()
	_join_panel.position = Vector2(460, 150)
	_join_panel.custom_minimum_size = Vector2(540, 380)
	_join_panel.visible = false
	_join_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1))
	add_child(_join_panel)

	var jvb: VBoxContainer = VBoxContainer.new()
	jvb.add_theme_constant_override("separation", 10)
	_join_panel.add_child(jvb)
	jvb.add_child(UITheme.make_label("JOIN LAN SERVER", 20, UITheme.TEXT_MAIN))

	var manual: HBoxContainer = HBoxContainer.new()
	manual.add_theme_constant_override("separation", 8)
	_ip_edit = LineEdit.new()
	_ip_edit.text = "127.0.0.1"
	_ip_edit.placeholder_text = "Host IP (e.g. 192.168.1.42)"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	manual.add_child(_ip_edit)
	_port_edit = LineEdit.new()
	_port_edit.text = str(GameEnums.DEFAULT_PORT)
	_port_edit.custom_minimum_size = Vector2(82, 0)
	manual.add_child(_port_edit)
	var conn_b: Button = UITheme.make_button("CONNECT", true, 36)
	conn_b.custom_minimum_size = Vector2(105, 36)
	conn_b.pressed.connect(func() -> void:
		var ip: String = _ip_edit.text.strip_edges()
		var port: int = int(_port_edit.text.strip_edges())
		if port <= 0:
			port = GameEnums.DEFAULT_PORT
		_status_lbl.text = "Connecting to %s:%d..." % [ip, port]
		NetworkManager.join_game(ip, port)
	)
	manual.add_child(conn_b)
	jvb.add_child(manual)

	var scan_row: HBoxContainer = HBoxContainer.new()
	var slbl: Label = UITheme.make_label("DISCOVERED LAN SERVERS", 12, UITheme.TEXT_MUTED)
	slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scan_row.add_child(slbl)
	var refresh_b: Button = UITheme.make_button("REFRESH", false, 28)
	refresh_b.custom_minimum_size = Vector2(90, 28)
	refresh_b.pressed.connect(func() -> void: NetworkManager.send_lan_probe())
	scan_row.add_child(refresh_b)
	jvb.add_child(scan_row)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jvb.add_child(sc)
	_server_list = VBoxContainer.new()
	_server_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_list.add_theme_constant_override("separation", 6)
	sc.add_child(_server_list)
	_server_list.add_child(UITheme.make_label("Scanning local network on UDP port %d..." % GameEnums.DISCOVERY_PORT, 12, UITheme.TEXT_MUTED))

func _on_servers_found(servers: Array) -> void:
	if _server_list == null:
		return
	for c: Node in _server_list.get_children():
		c.queue_free()
	if servers.is_empty():
		_server_list.add_child(UITheme.make_label("No LAN servers found yet. Host one or connect by IP.", 12, UITheme.TEXT_MUTED))
		return
	for s_v: Variant in servers:
		var s: Dictionary = s_v as Dictionary
		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = UITheme.make_label("%s  |  %s  |  %d/%d  |  %s:%d" % [
			str(s.get("name", "Server")),
			GameEnums.mode_name(int(s.get("mode", 0))),
			int(s.get("players", 0)),
			int(s.get("max_players", 4)),
			str(s.get("ip", "")),
			int(s.get("port", GameEnums.DEFAULT_PORT)),
		], 12, UITheme.TEXT_MAIN)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var jb: Button = UITheme.make_button("JOIN", true, 28)
		jb.custom_minimum_size = Vector2(72, 28)
		var ip: String = str(s.get("ip", "127.0.0.1"))
		var port: int = int(s.get("port", GameEnums.DEFAULT_PORT))
		jb.pressed.connect(func() -> void: NetworkManager.join_game(ip, port))
		row.add_child(jb)
		_server_list.add_child(row)

func _on_connected() -> void:
	NetworkManager.stop_lan_scan()
	GameState.go_to_scene("res://scenes/lobby.tscn")

func _on_conn_failed(reason: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = reason

func _open_settings() -> void:
	if _settings_open:
		return
	_settings_open = true
	var sm: SettingsMenu = SettingsMenu.new()
	sm.closed.connect(func() -> void: _settings_open = false)
	add_child(sm)
