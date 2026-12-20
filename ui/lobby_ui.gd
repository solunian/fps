extends Control

var _players_box: VBoxContainer
var _chat_log: RichTextLabel
var _chat_input: LineEdit
var _addr_lbl: Label
var _mode_opt: OptionButton
var _map_opt: OptionButton
var _maxp_opt: OptionButton
var _bot_cb: CheckBox
var _diff_opt: OptionButton
var _short_cb: CheckBox
var _ot_cb: CheckBox
var _start_btn: Button
var _copy_btn: Button

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_app_theme()
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build_ui()
	NetworkManager.players_updated.connect(_refresh_players)
	NetworkManager.chat_message_received.connect(_on_chat)
	NetworkManager.match_config_updated.connect(_sync_controls_from_state)
	NetworkManager.server_closed.connect(func(_r: String) -> void:
		GameState.go_to_scene("res://scenes/main.tscn")
	)
	_refresh_players()
	_sync_controls_from_state()

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.055, 0.075, 0.105, 1.0)
	add_child(bg)

	var stripe: ColorRect = ColorRect.new()
	stripe.set_anchors_preset(Control.PRESET_TOP_WIDE)
	stripe.offset_bottom = 4
	stripe.color = UITheme.ACCENT
	add_child(stripe)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var title: Label = UITheme.make_label("MATCH LOBBY", 32, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	_addr_lbl = UITheme.make_label("HOST: %s" % LobbyManager.get_host_address_display(), 13, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	hdr.add_child(_addr_lbl)
	_copy_btn = UITheme.make_button("COPY IP", false, 32)
	_copy_btn.custom_minimum_size = Vector2(88, 32)
	_copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(LobbyManager.get_host_address_display())
		_copy_btn.text = "COPIED!"
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if is_instance_valid(_copy_btn):
				_copy_btn.text = "COPY IP"
		)
	)
	hdr.add_child(_copy_btn)
	var leave_b: Button = UITheme.make_button("LEAVE LOBBY", false, 32)
	leave_b.custom_minimum_size = Vector2(124, 32)
	leave_b.pressed.connect(func() -> void:
		NetworkManager.disconnect_game(false)
		GameState.go_to_scene("res://scenes/main.tscn")
	)
	hdr.add_child(leave_b)
	root.add_child(hdr)

	# Body split
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# Left panel: Players
	var p_panel: PanelContainer = PanelContainer.new()
	p_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1, 16, 14))
	body.add_child(p_panel)

	var p_vb: VBoxContainer = VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 10)
	p_panel.add_child(p_vb)
	p_vb.add_child(UITheme.make_section_header("Squad Roster"))

	var team_row: HBoxContainer = HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	var att_b: Button = UITheme.make_button("JOIN ATTACKERS", false, 34)
	att_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	att_b.pressed.connect(func() -> void: NetworkManager.set_local_team(GameEnums.Team.ATTACKERS))
	var def_b: Button = UITheme.make_button("JOIN DEFENDERS", false, 34)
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
	_players_box.add_theme_constant_override("separation", 6)
	sc.add_child(_players_box)

	# Right panel: Settings + Chat
	var r_vb: VBoxContainer = VBoxContainer.new()
	r_vb.custom_minimum_size = Vector2(400, 0)
	r_vb.add_theme_constant_override("separation", 12)
	body.add_child(r_vb)

	var s_panel: PanelContainer = PanelContainer.new()
	s_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1, 16, 14))
	r_vb.add_child(s_panel)
	var svb: VBoxContainer = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 8)
	s_panel.add_child(svb)
	svb.add_child(UITheme.make_section_header("Match Settings (Host Only)"))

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
	svb.add_child(_labeled("Game Mode", _mode_opt))

	_map_opt = OptionButton.new()
	_map_opt.item_selected.connect(func(idx: int) -> void:
		var allowed: Array[Dictionary] = MapRegistry.get_allowed_maps(GameState.game_mode)
		if idx >= 0 and idx < allowed.size():
			GameState.map_name = str(allowed[idx]["id"])
		_push_config()
	)
	svb.add_child(_labeled("Map", _map_opt))
	_refresh_map_options()

	_maxp_opt = OptionButton.new()
	for n: int in [2, 4, 6, 8, 10]:
		_maxp_opt.add_item("%d (%dv%d)" % [n, n / 2, n / 2], n)
	_maxp_opt.select(1)
	_maxp_opt.item_selected.connect(func(idx: int) -> void:
		GameState.max_players = _maxp_opt.get_item_id(idx)
		_push_config()
	)
	svb.add_child(_labeled("Lobby Size", _maxp_opt))

	_bot_cb = CheckBox.new()
	_bot_cb.text = "Fill empty slots with Bots"
	_bot_cb.button_pressed = GameState.fill_with_bots
	_bot_cb.toggled.connect(func(on: bool) -> void:
		GameState.fill_with_bots = on
		_push_config()
	)
	svb.add_child(_bot_cb)

	_diff_opt = OptionButton.new()
	_diff_opt.add_item("Easy", 0)
	_diff_opt.add_item("Medium", 1)
	_diff_opt.add_item("Hard", 2)
	_diff_opt.select(GameState.bot_difficulty)
	_diff_opt.item_selected.connect(func(idx: int) -> void:
		GameState.bot_difficulty = idx
		_push_config()
	)
	svb.add_child(_labeled("Bot Difficulty", _diff_opt))

	_short_cb = CheckBox.new()
	_short_cb.text = "Short Match (First to 7)"
	_short_cb.button_pressed = GameState.short_match
	_short_cb.toggled.connect(func(on: bool) -> void:
		GameState.short_match = on
		if GameState.game_mode == GameEnums.GameModeType.COMPETITIVE:
			GameState.rounds_to_win = 7 if on else 13
		_push_config()
	)
	svb.add_child(_short_cb)

	_ot_cb = CheckBox.new()
	_ot_cb.text = "Enable Overtime (Win by 2)"
	_ot_cb.button_pressed = GameState.overtime_enabled
	_ot_cb.toggled.connect(func(on: bool) -> void:
		GameState.overtime_enabled = on
		_push_config()
	)
	svb.add_child(_ot_cb)

	_start_btn = UITheme.make_button("START MATCH", true, 44, UITheme.FontRole.HEADING_BOLD, 1)
	_start_btn.pressed.connect(func() -> void: NetworkManager.host_start_match())
	svb.add_child(_start_btn)

	# Chat panel
	var c_panel: PanelContainer = PanelContainer.new()
	c_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1, 16, 12))
	r_vb.add_child(c_panel)
	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	c_panel.add_child(cvb)
	cvb.add_child(UITheme.make_section_header("Lobby Chat"))
	_chat_log = RichTextLabel.new()
	_chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_log.scroll_following = true
	cvb.add_child(_chat_log)
	var crow: HBoxContainer = HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Type message..."
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(_submit_chat)
	var send_b: Button = UITheme.make_button("SEND", false, 32)
	send_b.custom_minimum_size = Vector2(72, 32)
	send_b.pressed.connect(func() -> void: _submit_chat(_chat_input.text))
	crow.add_child(_chat_input)
	crow.add_child(send_b)
	cvb.add_child(crow)

	var is_host: bool = NetworkManager.is_hosting
	for ctrl: Control in [_mode_opt, _map_opt, _maxp_opt, _bot_cb, _diff_opt, _short_cb, _ot_cb, _start_btn]:
		if ctrl is BaseButton:
			(ctrl as BaseButton).disabled = not is_host

func _labeled(txt: String, ctrl: Control) -> Control:
	var hb: HBoxContainer = HBoxContainer.new()
	var l: Label = UITheme.make_label(txt, 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	l.custom_minimum_size = Vector2(124, 0)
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

func _sync_controls_from_state() -> void:
	for i: int in range(_mode_opt.item_count):
		if _mode_opt.get_item_id(i) == GameState.game_mode:
			_mode_opt.select(i)
	_refresh_map_options()
	for i: int in range(_maxp_opt.item_count):
		if _maxp_opt.get_item_id(i) == GameState.max_players:
			_maxp_opt.select(i)
	_bot_cb.button_pressed = GameState.fill_with_bots
	_diff_opt.select(GameState.bot_difficulty)
	_short_cb.button_pressed = GameState.short_match
	_ot_cb.button_pressed = GameState.overtime_enabled
	_addr_lbl.text = "HOST: %s" % LobbyManager.get_host_address_display()

func _refresh_players() -> void:
	for c: Node in _players_box.get_children():
		c.queue_free()
	for pid_v: Variant in NetworkManager.players.keys():
		var pid: int = int(pid_v)
		var info: Dictionary = NetworkManager.players[pid]
		var team: int = int(info.get("team", 0))
		var tcol: Color = GameEnums.team_color(team)
		var card: PanelContainer = PanelContainer.new()
		var s: StyleBoxFlat = UITheme.panel_style(UITheme.BG_CARD, UITheme.BORDER_SUBTLE, 4, 1, 12, 8)
		card.add_theme_stylebox_override("panel", s)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var tbar: ColorRect = ColorRect.new()
		tbar.custom_minimum_size = Vector2(4, 22)
		tbar.color = tcol
		hb.add_child(tbar)
		var n: Label = UITheme.make_label(str(info.get("name", "Player")), 14, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(n)
		hb.add_child(UITheme.make_badge(GameEnums.team_name(team).to_upper(), tcol))
		var rdy: bool = bool(info.get("ready", false))
		hb.add_child(UITheme.make_badge("READY" if rdy else "WAIT", UITheme.ACCENT_GREEN if rdy else UITheme.TEXT_MUTED))
		var ping: int = int(info.get("ping", 0))
		var ping_col: Color = UITheme.ACCENT_GREEN if ping < 45 else (UITheme.ACCENT_AMBER if ping < 95 else UITheme.ACCENT)
		hb.add_child(UITheme.make_label("%dms" % ping, 11, ping_col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI))
		card.add_child(hb)
		_players_box.add_child(card)

func _submit_chat(txt: String) -> void:
	NetworkManager.send_chat(txt)
	_chat_input.text = ""

func _on_chat(sender: String, text: String, team: int) -> void:
	if _chat_log == null:
		return
	var col: Color = GameEnums.team_color(team)
	_chat_log.append_text("[color=#%s]%s:[/color] %s\n" % [col.to_html(false), sender, text])
