extends Control

var _players_box: VBoxContainer
var _roster_count_lbl: Label
var _chat_log: RichTextLabel
var _chat_input: LineEdit
var _addr_lbl: Label
var _online_status_lbl: Label
var _mode_opt: OptionButton
var _map_opt: OptionButton
var _maxp_opt: OptionButton
var _bot_cb: CheckBox
var _diff_opt: OptionButton
var _short_cb: CheckBox
var _ot_cb: CheckBox
var _start_btn: Button
var _copy_btn: Button
var _starting_match: bool = false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_app_theme()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build_ui()
	NetworkManager.players_updated.connect(_refresh_players)
	NetworkManager.chat_message_received.connect(_on_chat)
	NetworkManager.match_config_updated.connect(_sync_controls_from_state)
	NetworkManager.online_room_ready.connect(_on_online_room_ready)
	NetworkManager.online_status_changed.connect(_on_online_status_changed)
	NetworkManager.server_closed.connect(_on_server_closed)
	_refresh_players()
	_sync_controls_from_state()
	_refresh_address_display()
	if AudioManager != null:
		AudioManager.play_mode_music(GameState.game_mode, 0.65)

func _exit_tree() -> void:
	if NetworkManager != null:
		if NetworkManager.players_updated.is_connected(_refresh_players):
			NetworkManager.players_updated.disconnect(_refresh_players)
		if NetworkManager.chat_message_received.is_connected(_on_chat):
			NetworkManager.chat_message_received.disconnect(_on_chat)
		if NetworkManager.match_config_updated.is_connected(_sync_controls_from_state):
			NetworkManager.match_config_updated.disconnect(_sync_controls_from_state)
		if NetworkManager.online_room_ready.is_connected(_on_online_room_ready):
			NetworkManager.online_room_ready.disconnect(_on_online_room_ready)
		if NetworkManager.online_status_changed.is_connected(_on_online_status_changed):
			NetworkManager.online_status_changed.disconnect(_on_online_status_changed)
		if NetworkManager.server_closed.is_connected(_on_server_closed):
			NetworkManager.server_closed.disconnect(_on_server_closed)

func _on_online_room_ready(_code: String, _room: Dictionary) -> void:
	_refresh_address_display()

func _on_online_status_changed(_status: String) -> void:
	_refresh_address_display()

func _on_server_closed(_reason: String) -> void:
	GameState.go_to_scene("res://scenes/main.tscn")

func _on_start_match_pressed() -> void:
	if _starting_match or not NetworkManager.is_hosting:
		return
	_starting_match = true
	if _start_btn != null:
		_start_btn.disabled = true
	NetworkManager.host_start_match()

func _team_button(text: String, tint: Color, min_h: int = 34) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(b, UITheme.FontRole.UI_BOLD, 12, 1)
	b.add_theme_color_override("font_color", UITheme.TEXT_MAIN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)

	var n: StyleBoxFlat = StyleBoxFlat.new()
	n.bg_color = Color(tint.r, tint.g, tint.b, 0.08)
	n.border_color = Color(tint.r, tint.g, tint.b, 0.45)
	n.border_width_bottom = 2
	n.border_width_top = 1
	n.border_width_left = 1
	n.border_width_right = 1
	n.set_corner_radius_all(0)
	n.content_margin_left = 12
	n.content_margin_right = 12
	n.content_margin_top = 6
	n.content_margin_bottom = 6

	var h: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	h.bg_color = Color(tint.r, tint.g, tint.b, 0.20)
	h.border_color = tint

	var p: StyleBoxFlat = n.duplicate() as StyleBoxFlat
	p.bg_color = Color(tint.r, tint.g, tint.b, 0.14)
	p.border_color = tint

	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	return b

func _build_ui() -> void:
	# Calm matte obsidian backdrop matching Main Menu (zero glowing blobs, zero grid)
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	vec3 obsidian = vec3(0.043, 0.051, 0.063);
	vec3 carbon = vec3(0.067, 0.078, 0.098);
	vec3 col = mix(obsidian, carbon, smoothstep(0.0, 1.0, uv.x * 0.55 + (1.0 - uv.y) * 0.45));
	float plane = smoothstep(-0.10, 0.30, (uv.x * 0.66 + uv.y * 0.36) - 0.64);
	col += vec3(0.012, 0.015, 0.020) * plane;
	COLOR = vec4(col, 1.0);
}
"""
	var bg_mat: ShaderMaterial = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	add_child(bg)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# Clean minimal header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	var title_hb: HBoxContainer = HBoxContainer.new()
	title_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_hb.add_theme_constant_override("separation", 12)
	var coral_pip: ColorRect = ColorRect.new()
	coral_pip.custom_minimum_size = Vector2(3, 28)
	coral_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coral_pip.color = UITheme.ACCENT
	title_hb.add_child(coral_pip)
	var title: Label = UITheme.make_label("MATCH LOBBY", 34, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2)
	title_hb.add_child(title)
	hdr.add_child(title_hb)

	var addr_vb: VBoxContainer = VBoxContainer.new()
	addr_vb.add_theme_constant_override("separation", 1)
	addr_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var addr_hb: HBoxContainer = HBoxContainer.new()
	addr_hb.add_theme_constant_override("separation", 8)
	var dot: ColorRect = ColorRect.new()
	dot.custom_minimum_size = Vector2(5, 5)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UITheme.ACCENT_TEAL
	addr_hb.add_child(dot)
	_addr_lbl = UITheme.make_label(LobbyManager.get_host_address_display(), 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	addr_hb.add_child(_addr_lbl)
	addr_vb.add_child(addr_hb)
	_online_status_lbl = UITheme.make_label(NetworkManager.online_status, 9, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	_online_status_lbl.visible = not NetworkManager.online_status.is_empty()
	addr_vb.add_child(_online_status_lbl)
	hdr.add_child(addr_vb)

	_copy_btn = UITheme.make_button(_copy_button_label(), false, 32)
	_copy_btn.custom_minimum_size = Vector2(96, 32)
	_copy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(LobbyManager.get_copy_value())
		_copy_btn.text = "COPIED"
		_copy_btn.add_theme_color_override("font_color", UITheme.ACCENT_TEAL)
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if is_instance_valid(_copy_btn):
				_copy_btn.text = _copy_button_label()
				_copy_btn.add_theme_color_override("font_color", UITheme.TEXT_MAIN)
		)
	)
	hdr.add_child(_copy_btn)

	var leave_b: Button = UITheme.make_button("LEAVE", false, 32)
	leave_b.custom_minimum_size = Vector2(84, 32)
	leave_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	leave_b.pressed.connect(func() -> void:
		NetworkManager.disconnect_game(false)
		GameState.go_to_scene("res://scenes/main.tscn")
	)
	hdr.add_child(leave_b)
	root.add_child(hdr)

	root.add_child(UITheme.make_divider(false, 0.14, UITheme.TEXT_MAIN))

	# Open architectural two-column layout separated by a single hairline
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	root.add_child(body)

	# Left column: Roster
	var p_vb: VBoxContainer = VBoxContainer.new()
	p_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_vb.add_theme_constant_override("separation", 12)
	body.add_child(p_vb)

	var roster_hdr_row: HBoxContainer = HBoxContainer.new()
	roster_hdr_row.add_theme_constant_override("separation", 10)
	var roster_lbl: Label = UITheme.make_label("ROSTER", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	roster_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_hdr_row.add_child(roster_lbl)
	_roster_count_lbl = UITheme.make_label("0 / 4 PLAYERS", 11, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI, 1)
	roster_hdr_row.add_child(_roster_count_lbl)
	p_vb.add_child(roster_hdr_row)
	p_vb.add_child(UITheme.make_divider(false, 0.14, UITheme.TEXT_MAIN))

	var team_row: HBoxContainer = HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	var att_b: Button = _team_button("JOIN ATTACKERS", GameEnums.team_color(GameEnums.Team.ATTACKERS), 34)
	att_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	att_b.pressed.connect(func() -> void: NetworkManager.set_local_team(GameEnums.Team.ATTACKERS))
	var def_b: Button = _team_button("JOIN DEFENDERS", GameEnums.team_color(GameEnums.Team.DEFENDERS), 34)
	def_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	def_b.pressed.connect(func() -> void: NetworkManager.set_local_team(GameEnums.Team.DEFENDERS))
	var rdy_b: Button = UITheme.make_button("TOGGLE READY", true, 34)
	rdy_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rdy_b.pressed.connect(func() -> void: NetworkManager.toggle_local_ready())
	team_row.add_child(att_b)
	team_row.add_child(def_b)
	team_row.add_child(rdy_b)
	p_vb.add_child(team_row)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_vb.add_child(sc)
	_players_box = VBoxContainer.new()
	_players_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_box.add_theme_constant_override("separation", 0)
	sc.add_child(_players_box)

	# Single vertical architectural divider between roster and right column
	body.add_child(UITheme.make_divider(true, 0.12, UITheme.TEXT_MAIN))

	# Right column: Match Settings + Chat (flat matte open layout, zero nested card boxes)
	var r_vb: VBoxContainer = VBoxContainer.new()
	r_vb.custom_minimum_size = Vector2(396, 0)
	r_vb.add_theme_constant_override("separation", 10)
	body.add_child(r_vb)

	var is_host: bool = NetworkManager.is_hosting

	var set_hdr_row: HBoxContainer = HBoxContainer.new()
	set_hdr_row.add_theme_constant_override("separation", 8)
	var set_lbl: Label = UITheme.make_label("MATCH SETTINGS", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	set_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_hdr_row.add_child(set_lbl)
	set_hdr_row.add_child(UITheme.make_label("HOST" if is_host else "VIEW ONLY", 10, UITheme.ACCENT_TEAL if is_host else UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 2))
	r_vb.add_child(set_hdr_row)
	r_vb.add_child(UITheme.make_divider(false, 0.14, UITheme.TEXT_MAIN))

	_mode_opt = OptionButton.new()
	_mode_opt.add_item("Competitive", GameEnums.GameModeType.COMPETITIVE)
	_mode_opt.add_item("Quick Play", GameEnums.GameModeType.QUICK_PLAY)
	_mode_opt.add_item("Skirmish", GameEnums.GameModeType.SKIRMISH)
	_mode_opt.add_item("Deathmatch", GameEnums.GameModeType.DEATHMATCH)
	_mode_opt.item_selected.connect(func(idx: int) -> void:
		var m: int = _mode_opt.get_item_id(idx)
		GameState.apply_mode_defaults(m)
		_refresh_map_options()
		_push_config()
	)
	r_vb.add_child(_labeled("Mode", _mode_opt))

	_map_opt = OptionButton.new()
	_map_opt.item_selected.connect(func(idx: int) -> void:
		var allowed: Array[Dictionary] = MapRegistry.get_allowed_maps(GameState.game_mode)
		if idx >= 0 and idx < allowed.size():
			GameState.map_name = str(allowed[idx]["id"])
		_push_config()
	)
	r_vb.add_child(_labeled("Map", _map_opt))
	_refresh_map_options()

	_maxp_opt = OptionButton.new()
	for n: int in [2, 4, 6, 8, 10]:
		_maxp_opt.add_item("%d (%dv%d)" % [n, n / 2, n / 2], n)
	_maxp_opt.select(1)
	_maxp_opt.item_selected.connect(func(idx: int) -> void:
		GameState.max_players = _maxp_opt.get_item_id(idx)
		_push_config()
		_refresh_players()
	)
	r_vb.add_child(_labeled("Lobby Size", _maxp_opt))

	_diff_opt = OptionButton.new()
	_diff_opt.add_item("Easy", 0)
	_diff_opt.add_item("Medium", 1)
	_diff_opt.add_item("Hard", 2)
	_diff_opt.select(GameState.bot_difficulty)
	_diff_opt.item_selected.connect(func(idx: int) -> void:
		GameState.bot_difficulty = idx
		_push_config()
	)
	r_vb.add_child(_labeled("Bot Difficulty", _diff_opt))

	r_vb.add_child(UITheme.make_divider(false, 0.10, UITheme.TEXT_MAIN))

	_bot_cb = CheckBox.new()
	_bot_cb.text = "Fill empty slots with Bots"
	_bot_cb.button_pressed = GameState.fill_with_bots
	_bot_cb.toggled.connect(func(on: bool) -> void:
		GameState.fill_with_bots = on
		_push_config()
	)
	r_vb.add_child(_bot_cb)

	_short_cb = CheckBox.new()
	_short_cb.text = "Short Match (First to 7)"
	_short_cb.button_pressed = GameState.short_match
	_short_cb.toggled.connect(func(on: bool) -> void:
		GameState.short_match = on
		if GameState.game_mode == GameEnums.GameModeType.COMPETITIVE:
			GameState.rounds_to_win = 7 if on else 13
		_push_config()
	)
	r_vb.add_child(_short_cb)

	_ot_cb = CheckBox.new()
	_ot_cb.text = "Enable Overtime (Win by 2)"
	_ot_cb.button_pressed = GameState.overtime_enabled
	_ot_cb.toggled.connect(func(on: bool) -> void:
		GameState.overtime_enabled = on
		_push_config()
	)
	r_vb.add_child(_ot_cb)

	var pre_start_pad: Control = Control.new()
	pre_start_pad.custom_minimum_size = Vector2(0, 4)
	r_vb.add_child(pre_start_pad)

	_start_btn = UITheme.make_button("START MATCH" if is_host else "WAITING FOR HOST", true, 44, UITheme.FontRole.HEADING_BOLD, 2)
	_start_btn.pressed.connect(_on_start_match_pressed)
	r_vb.add_child(_start_btn)

	var mid_pad: Control = Control.new()
	mid_pad.custom_minimum_size = Vector2(0, 12)
	r_vb.add_child(mid_pad)

	# Chat section (open, minimal hairline framing)
	r_vb.add_child(UITheme.make_section_header("Chat"))

	var chat_pad: PanelContainer = PanelContainer.new()
	chat_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_pad.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.051, 0.063, 0.078, 0.65), UITheme.BORDER_SUBTLE, 0, 1, 10, 8))
	r_vb.add_child(chat_pad)

	_chat_log = RichTextLabel.new()
	_chat_log.bbcode_enabled = true
	_chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_log.scroll_following = true
	chat_pad.add_child(_chat_log)

	var crow: HBoxContainer = HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Message..."
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(_submit_chat)
	var send_b: Button = UITheme.make_button("SEND", false, 34)
	send_b.custom_minimum_size = Vector2(72, 34)
	send_b.pressed.connect(func() -> void: _submit_chat(_chat_input.text))
	crow.add_child(_chat_input)
	crow.add_child(send_b)
	r_vb.add_child(crow)

	for ctrl: Control in [_mode_opt, _map_opt, _maxp_opt, _bot_cb, _diff_opt, _short_cb, _ot_cb, _start_btn]:
		if ctrl is BaseButton:
			(ctrl as BaseButton).disabled = not is_host

func _labeled(txt: String, ctrl: Control) -> Control:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var l: Label = UITheme.make_label(txt, 13, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	l.custom_minimum_size = Vector2(118, 0)
	hb.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(ctrl)
	return hb

func _push_config() -> void:
	if NetworkManager.is_hosting:
		NetworkManager.update_match_config(GameState.get_config_dict())

func _refresh_map_options() -> void:
	if _map_opt == null:
		return
	var allowed: Array[Dictionary] = MapRegistry.get_allowed_maps(GameState.game_mode)
	_map_opt.clear()
	var selected_idx: int = 0
	for i: int in range(allowed.size()):
		var entry: Dictionary = allowed[i]
		var label: String = "%s (%s)" % [str(entry["name"]), str(entry["size_label"])]
		_map_opt.add_item(label, i)
		if str(entry["id"]) == GameState.map_name:
			selected_idx = i
	if not allowed.is_empty():
		_map_opt.select(selected_idx)
		GameState.map_name = MapRegistry.sanitize_map_for_mode(GameState.map_name, GameState.game_mode)

func _copy_button_label() -> String:
	return "COPY CODE" if not NetworkManager.online_room_code.is_empty() else "COPY IP"

func _refresh_address_display() -> void:
	if _addr_lbl != null:
		_addr_lbl.text = LobbyManager.get_host_address_display()
	if _copy_btn != null and _copy_btn.text != "COPIED":
		_copy_btn.text = _copy_button_label()
	if _online_status_lbl != null:
		_online_status_lbl.text = NetworkManager.online_status
		_online_status_lbl.visible = not NetworkManager.online_status.is_empty()

func _sync_controls_from_state() -> void:
	for i: int in range(_mode_opt.item_count):
		if _mode_opt.get_item_id(i) == GameState.game_mode:
			_mode_opt.select(i)
	_refresh_map_options()
	for i: int in range(_maxp_opt.item_count):
		if _maxp_opt.get_item_id(i) == GameState.max_players:
			_maxp_opt.select(i)
	_bot_cb.set_pressed_no_signal(GameState.fill_with_bots)
	_diff_opt.select(GameState.bot_difficulty)
	_short_cb.set_pressed_no_signal(GameState.short_match)
	_ot_cb.set_pressed_no_signal(GameState.overtime_enabled)
	_refresh_address_display()
	_refresh_players()
	if AudioManager != null:
		AudioManager.play_mode_music(GameState.game_mode, 0.65)

func _refresh_players() -> void:
	if _players_box == null:
		return
	for c: Node in _players_box.get_children():
		c.queue_free()
	var keys: Array = NetworkManager.players.keys()
	if _roster_count_lbl != null:
		_roster_count_lbl.text = "%d / %d PLAYERS" % [keys.size(), GameState.max_players]
	for idx: int in range(keys.size()):
		var pid: int = int(keys[idx])
		var info: Dictionary = NetworkManager.players[pid]
		var team: int = int(info.get("team", 0))
		var tcol: Color = GameEnums.team_color(team)
		var is_bot: bool = bool(info.get("is_bot", false))
		var is_lobby_host: bool = (pid == 1 and not is_bot)
		var rdy: bool = bool(info.get("ready", false))

		var row_wrap: VBoxContainer = VBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 0)

		var row_bg: ColorRect = ColorRect.new()
		row_bg.color = Color(0.067, 0.078, 0.098, 0.45) if idx % 2 == 0 else Color(0.0, 0.0, 0.0, 0.0)
		row_bg.custom_minimum_size = Vector2(0, 44)

		var pad: MarginContainer = MarginContainer.new()
		pad.set_anchors_preset(Control.PRESET_FULL_RECT)
		pad.add_theme_constant_override("margin_left", 6)
		pad.add_theme_constant_override("margin_right", 10)
		pad.add_theme_constant_override("margin_top", 6)
		pad.add_theme_constant_override("margin_bottom", 6)
		row_bg.add_child(pad)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)

		var team_pip: ColorRect = ColorRect.new()
		team_pip.custom_minimum_size = Vector2(2, 18)
		team_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		team_pip.color = tcol
		hb.add_child(team_pip)

		var name_lbl: Label = UITheme.make_label(str(info.get("name", "Player")), 14, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(name_lbl)

		if is_lobby_host:
			var h_lbl: Label = UITheme.make_label("HOST", 10, UITheme.ACCENT_AMBER, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 2)
			h_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(h_lbl)
		elif is_bot:
			var b_lbl: Label = UITheme.make_label("BOT", 10, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 2)
			b_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			hb.add_child(b_lbl)

		var team_lbl: Label = UITheme.make_label(GameEnums.team_name(team).to_upper(), 10, tcol, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		team_lbl.custom_minimum_size = Vector2(82, 0)
		team_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(team_lbl)

		var rdy_lbl: Label = UITheme.make_label("READY" if rdy else "WAIT", 10, UITheme.ACCENT_TEAL if rdy else UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 2)
		rdy_lbl.custom_minimum_size = Vector2(54, 0)
		rdy_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(rdy_lbl)

		var ping: int = int(info.get("ping", 0))
		var ping_col: Color = UITheme.ACCENT_TEAL if ping < 45 else (UITheme.ACCENT_AMBER if ping < 95 else UITheme.ACCENT)
		var ping_lbl: Label = UITheme.make_label("%dms" % ping, 11, ping_col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI)
		ping_lbl.custom_minimum_size = Vector2(46, 0)
		ping_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ping_lbl)

		pad.add_child(hb)
		row_wrap.add_child(row_bg)
		row_wrap.add_child(UITheme.make_divider(false, 0.09, UITheme.TEXT_MAIN))
		_players_box.add_child(row_wrap)

func _submit_chat(txt: String) -> void:
	NetworkManager.send_chat(txt)
	_chat_input.text = ""

func _on_chat(sender: String, text: String, team: int) -> void:
	if _chat_log == null:
		return
	var col: Color = GameEnums.team_color(team)
	_chat_log.push_color(col)
	_chat_log.push_bold()
	_chat_log.add_text("%s:" % sender)
	_chat_log.pop()
	_chat_log.pop()
	_chat_log.add_text(" %s\n" % text)
