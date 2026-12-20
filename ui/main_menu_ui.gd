extends Control

var _join_panel: PanelContainer
var _ip_edit: LineEdit
var _port_edit: LineEdit
var _status_lbl: Label
var _name_badge: Label
var _server_list: VBoxContainer
var _settings_open: bool = false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_app_theme()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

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
	SettingsManager.settings_changed.connect(_on_settings_changed)

func _on_settings_changed() -> void:
	if _name_badge != null:
		_name_badge.text = SettingsManager.player_name.to_upper()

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
			elif m == "skirmish":
				GameState.apply_mode_defaults(GameEnums.GameModeType.SKIRMISH)
			else:
				GameState.apply_mode_defaults(GameEnums.GameModeType.COMPETITIVE)
		elif args[i] == "--map" and i + 1 < args.size():
			GameState.map_name = MapRegistry.sanitize_map_for_mode(args[i + 1].to_lower(), GameState.game_mode)
	GameState.max_players = max_p
	var err: Error = NetworkManager.host_game(port, max_p, true)
	if err != OK:
		push_error("Dedicated server failed to bind port %d" % port)
		get_tree().quit(1)
		return
	print("FPS Dedicated Server listening on UDP port %d (%s, %s)" % [port, GameEnums.mode_name(GameState.game_mode), GameState.map_name])
	GameState.go_to_scene("res://scenes/lobby.tscn")

func _build_ui() -> void:
	# Sleek Valorant-inspired diagonal geometric gradient backdrop shader
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	vec3 dark_l = vec3(0.048, 0.068, 0.098);
	vec3 mid = vec3(0.082, 0.115, 0.160);
	vec3 col = mix(dark_l, mid, smoothstep(0.0, 1.0, uv.x * 0.7 + (1.0 - uv.y) * 0.5));
	// Diagonal architectural band
	float band = smoothstep(0.0, 0.008, (uv.x * 0.75 + uv.y * 0.45) - 0.62);
	col += vec3(0.025, 0.035, 0.05) * band;
	// Subtle coral atmospheric glow top-right
	float glow = exp(-length((uv - vec2(0.86, 0.22)) * vec2(1.1, 1.8)) * 2.4);
	col += vec3(0.32, 0.07, 0.09) * glow;
	// Subtle teal rim bottom-left
	float glow2 = exp(-length((uv - vec2(0.12, 0.90)) * vec2(1.2, 1.9)) * 2.8);
	col += vec3(0.03, 0.16, 0.15) * glow2;
	// Faint tactical grid
	float gx = smoothstep(0.975, 1.0, fract(uv.x * 24.0));
	float gy = smoothstep(0.975, 1.0, fract(uv.y * 14.0));
	col += vec3(0.04, 0.06, 0.08) * max(gx, gy) * 0.45;
	COLOR = vec4(col, 1.0);
}
"""
	var bg_mat: ShaderMaterial = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	add_child(bg)

	# Crisp vertical left accent bar
	var stripe: ColorRect = ColorRect.new()
	stripe.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	stripe.offset_right = 6
	stripe.color = UITheme.ACCENT
	add_child(stripe)

	# Responsive full-rect margin wrapper
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 68)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 36)
	add_child(margin)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 14)
	margin.add_child(outer_vb)

	# Top info strip (player badge + version)
	var top_bar: HBoxContainer = HBoxContainer.new()
	var ver_lbl: Label = UITheme.make_label("BUILD 1.0  •  GL COMPAT", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(ver_lbl)
	var name_chip: PanelContainer = PanelContainer.new()
	name_chip.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.08, 0.11, 0.16, 0.85), UITheme.BORDER, 4, 1, 12, 5))
	var nhb: HBoxContainer = HBoxContainer.new()
	nhb.add_theme_constant_override("separation", 8)
	nhb.add_child(UITheme.make_badge("AGENT", UITheme.ACCENT_TEAL))
	_name_badge = UITheme.make_label(SettingsManager.player_name.to_upper(), 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1)
	nhb.add_child(_name_badge)
	name_chip.add_child(nhb)
	top_bar.add_child(name_chip)
	outer_vb.add_child(top_bar)

	# Center content split: Left menu column | Right dynamic panel (Join LAN browser)
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 56)
	outer_vb.add_child(body)

	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(340, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	title_box.add_child(UITheme.make_label("FPS", 86, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 4))
	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 8)
	var bar: ColorRect = ColorRect.new()
	bar.custom_minimum_size = Vector2(28, 3)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.color = UITheme.ACCENT
	sub_row.add_child(bar)
	sub_row.add_child(UITheme.make_label("TACTICAL MULTIPLAYER SHOOTER", 12, UITheme.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	title_box.add_child(sub_row)
	left.add_child(title_box)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	left.add_child(spacer)

	var play_b: Button = UITheme.make_button("PLAY  —  QUICK MATCH vs BOTS", true, 48, UITheme.FontRole.HEADING_BOLD, 1)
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

	var skirmish_b: Button = UITheme.make_button("SKIRMISH  —  SMALL MAP DUEL", false, 44)
	skirmish_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		GameState.apply_mode_defaults(GameEnums.GameModeType.SKIRMISH)
		GameState.fill_with_bots = true
		GameState.max_players = 4
		NetworkManager.host_game(GameEnums.DEFAULT_PORT, 4, false)
		NetworkManager.fill_bot_slots()
		GameState.go_to_scene("res://scenes/game_world.tscn")
	)
	left.add_child(skirmish_b)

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

	var btn_split: HBoxContainer = HBoxContainer.new()
	btn_split.add_theme_constant_override("separation", 8)
	var set_b: Button = UITheme.make_button("SETTINGS", false, 42)
	set_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_b.pressed.connect(_open_settings)
	var quit_b: Button = UITheme.make_button("QUIT", false, 42)
	quit_b.custom_minimum_size = Vector2(110, 42)
	quit_b.pressed.connect(func() -> void: get_tree().quit())
	btn_split.add_child(set_b)
	btn_split.add_child(quit_b)
	left.add_child(btn_split)

	# Right area: Join LAN browser card (vertically centered)
	var right_center: VBoxContainer = VBoxContainer.new()
	right_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_center.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(right_center)

	_join_panel = PanelContainer.new()
	_join_panel.custom_minimum_size = Vector2(520, 390)
	_join_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_join_panel.visible = false
	_join_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1, 20, 16))
	right_center.add_child(_join_panel)

	var jvb: VBoxContainer = VBoxContainer.new()
	jvb.add_theme_constant_override("separation", 10)
	_join_panel.add_child(jvb)
	var j_accent: ColorRect = ColorRect.new()
	j_accent.custom_minimum_size = Vector2(0, 3)
	j_accent.color = UITheme.ACCENT
	jvb.add_child(j_accent)

	var jhdr: HBoxContainer = HBoxContainer.new()
	var jtitle: Label = UITheme.make_label("JOIN LAN SERVER", 20, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1)
	jtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jhdr.add_child(jtitle)
	var jclose: Button = UITheme.make_button("×", false, 28, UITheme.FontRole.UI_BOLD, 0)
	UITheme.apply_font(jclose, UITheme.FontRole.UI_BOLD, 18, 0)
	jclose.custom_minimum_size = Vector2(32, 28)
	jclose.pressed.connect(func() -> void:
		_join_panel.visible = false
		NetworkManager.stop_lan_scan()
	)
	jhdr.add_child(jclose)
	jvb.add_child(jhdr)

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
		if ip.count(":") == 1:
			port = ip.get_slice(":", 1).strip_edges().to_int()
			ip = ip.get_slice(":", 0).strip_edges()
		elif _port_edit.text.strip_edges().is_empty():
			port = GameEnums.DEFAULT_PORT
		if ip.is_empty() or port < 1 or port > 65535:
			_status_lbl.text = "Enter a host address and a port from 1 to 65535."
			return
		_status_lbl.text = "Connecting to %s:%d..." % [ip, port]
		NetworkManager.join_game(ip, port)
	)
	manual.add_child(conn_b)
	jvb.add_child(manual)

	var scan_row: HBoxContainer = HBoxContainer.new()
	var slbl: Label = UITheme.make_label("DISCOVERED LAN SERVERS", 11, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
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

	# Footer status strip
	_status_lbl = UITheme.make_label("Local IP: %s  •  UDP Port: %d  •  [B] Armory  [R] Reload  [F3] Net Stats" % [NetworkManager.get_local_ip(), GameEnums.DEFAULT_PORT], 12, UITheme.TEXT_MUTED)
	outer_vb.add_child(_status_lbl)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not _settings_open:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE and _join_panel != null and _join_panel.visible:
			_join_panel.visible = false
			NetworkManager.stop_lan_scan()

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
		var card: PanelContainer = PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_CARD, UITheme.BORDER_SUBTLE, 4, 1, 12, 8))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lbl: Label = UITheme.make_label("%s  •  %s  •  %d/%d  •  %s:%d" % [
			str(s.get("name", "Server")),
			GameEnums.mode_name(int(s.get("mode", 0))),
			int(s.get("players", 0)),
			int(s.get("max_players", 4)),
			str(s.get("ip", "")),
			int(s.get("port", GameEnums.DEFAULT_PORT)),
		], 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var jb: Button = UITheme.make_button("JOIN", true, 28)
		jb.custom_minimum_size = Vector2(72, 28)
		var ip: String = str(s.get("ip", "127.0.0.1"))
		var port: int = int(s.get("port", GameEnums.DEFAULT_PORT))
		jb.pressed.connect(func() -> void: NetworkManager.join_game(ip, port))
		row.add_child(jb)
		card.add_child(row)
		_server_list.add_child(card)

func _on_connected() -> void:
	NetworkManager.stop_lan_scan()
	GameState.go_to_scene("res://scenes/lobby.tscn")

func _on_conn_failed(reason: String) -> void:
	if _join_panel != null and _join_panel.visible:
		NetworkManager.start_lan_scan()
	if _status_lbl != null:
		_status_lbl.text = reason

func _open_settings() -> void:
	if _settings_open:
		return
	_settings_open = true
	var sm: SettingsMenu = SettingsMenu.new()
	sm.closed.connect(func() -> void: _settings_open = false)
	add_child(sm)
