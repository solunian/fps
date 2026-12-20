extends Control

var _players_box: VBoxContainer
var _roster_count_lbl: Label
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

func _glass_panel_style(border_col: Color = Color(0.30, 0.40, 0.52, 0.42), pad_h: int = 18, pad_v: int = 16) -> StyleBoxFlat:
	var s: StyleBoxFlat = UITheme.panel_style(Color(0.068, 0.095, 0.135, 0.84), border_col, 5, 1, pad_h, pad_v)
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	s.shadow_size = 16
	s.shadow_offset = Vector2(0, 6)
	return s

func _team_button(text: String, tint: Color, min_h: int = 36) -> Button:
	var b: Button = UITheme.make_button(text, false, min_h, UITheme.FontRole.UI_BOLD, 1)
	var n: StyleBoxFlat = UITheme.panel_style(Color(tint.r * 0.14 + 0.05, tint.g * 0.14 + 0.07, tint.b * 0.14 + 0.10, 0.88), Color(tint.r, tint.g, tint.b, 0.52), 4, 1, 12, 6)
	n.border_width_left = 3
	var h: StyleBoxFlat = UITheme.panel_style(Color(tint.r * 0.24 + 0.06, tint.g * 0.24 + 0.08, tint.b * 0.24 + 0.12, 0.96), tint, 4, 1, 12, 6)
	h.border_width_left = 3
	var p: StyleBoxFlat = UITheme.panel_style(Color(tint.r * 0.18 + 0.04, tint.g * 0.18 + 0.06, tint.b * 0.18 + 0.08, 0.98), tint, 4, 1, 12, 6)
	p.border_width_left = 3
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	return b

func _build_ui() -> void:
	# Matching atmospheric diagonal slate-navy backdrop
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	vec3 deep = vec3(0.036, 0.052, 0.078);
	vec3 slate = vec3(0.068, 0.098, 0.142);
	vec3 col = mix(deep, slate, smoothstep(0.0, 1.0, uv.x * 0.65 + (1.0 - uv.y) * 0.50));
	float diag = smoothstep(-0.25, 0.28, (uv.x * 0.70 + uv.y * 0.44) - 0.62);
	col += vec3(0.014, 0.022, 0.034) * diag;
	float glow = exp(-length((uv - vec2(0.86, 0.16)) * vec2(1.1, 1.8)) * 2.5);
	col += vec3(0.20, 0.045, 0.060) * glow;
	float glow2 = exp(-length((uv - vec2(0.10, 0.88)) * vec2(1.15, 1.85)) * 2.7);
	col += vec3(0.020, 0.13, 0.125) * glow2;
	float gx = smoothstep(0.982, 1.0, fract(uv.x * 26.0));
	float gy = smoothstep(0.982, 1.0, fract(uv.y * 15.0));
	col += vec3(0.032, 0.050, 0.072) * max(gx, gy) * 0.30;
	COLOR = vec4(col, 1.0);
}
"""
	var bg_mat: ShaderMaterial = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	add_child(bg)

	var stripe: ColorRect = ColorRect.new()
	stripe.set_anchors_preset(Control.PRESET_TOP_WIDE)
	stripe.offset_bottom = 3
	stripe.color = UITheme.ACCENT
	add_child(stripe)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.add_child(UITheme.make_label("//  CUSTOM LAN SESSION", 10, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	var title: Label = UITheme.make_label("MATCH LOBBY", 34, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2)
	title_vb.add_child(title)
	hdr.add_child(title_vb)

	var addr_chip: PanelContainer = PanelContainer.new()
	addr_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	addr_chip.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.056, 0.080, 0.118, 0.85), Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.42), 4, 1, 12, 6))
	var addr_hb: HBoxContainer = HBoxContainer.new()
	addr_hb.add_theme_constant_override("separation", 8)
	var dot: ColorRect = ColorRect.new()
	dot.custom_minimum_size = Vector2(6, 6)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UITheme.ACCENT_TEAL
	addr_hb.add_child(dot)
	_addr_lbl = UITheme.make_label("HOST: %s" % LobbyManager.get_host_address_display(), 12, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	addr_hb.add_child(_addr_lbl)
	addr_chip.add_child(addr_hb)
	hdr.add_child(addr_chip)

	_copy_btn = UITheme.make_button("COPY IP", false, 34)
	_copy_btn.custom_minimum_size = Vector2(92, 34)
	_copy_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(LobbyManager.get_host_address_display())
		_copy_btn.text = "COPIED!"
		_copy_btn.add_theme_color_override("font_color", UITheme.ACCENT_TEAL)
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if is_instance_valid(_copy_btn):
				_copy_btn.text = "COPY IP"
				_copy_btn.add_theme_color_override("font_color", UITheme.TEXT_MAIN)
		)
	)
	hdr.add_child(_copy_btn)

	var leave_b: Button = UITheme.make_button("LEAVE LOBBY", false, 34)
	leave_b.custom_minimum_size = Vector2(126, 34)
	leave_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	leave_b.pressed.connect(func() -> void:
		NetworkManager.disconnect_game(false)
		GameState.go_to_scene("res://scenes/main.tscn")
	)
	hdr.add_child(leave_b)
	root.add_child(hdr)

	var hdr_rule: ColorRect = ColorRect.new()
	hdr_rule.custom_minimum_size = Vector2(0, 1)
	hdr_rule.color = Color(0.75, 0.84, 0.94, 0.10)
	root.add_child(hdr_rule)

	# Body split
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)

	# Left panel: Players
	var p_panel: PanelContainer = PanelContainer.new()
	p_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_panel.add_theme_stylebox_override("panel", _glass_panel_style())
	body.add_child(p_panel)

	var p_vb: VBoxContainer = VBoxContainer.new()
	p_vb.add_theme_constant_override("separation", 12)
	p_panel.add_child(p_vb)

	var roster_hdr_row: HBoxContainer = HBoxContainer.new()
	var roster_hdr: Control = UITheme.make_section_header("Squad Roster")
	roster_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_hdr_row.add_child(roster_hdr)
	_roster_count_lbl = UITheme.make_label("0 / 4 PLAYERS", 10, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	_roster_count_lbl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	roster_hdr_row.add_child(_roster_count_lbl)
	p_vb.add_child(roster_hdr_row)

	var team_row: HBoxContainer = HBoxContainer.new()
	team_row.add_theme_constant_override("separation", 8)
	var att_b: Button = _team_button("JOIN ATTACKERS", GameEnums.team_color(GameEnums.Team.ATTACKERS), 36)
	att_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	att_b.pressed.connect(func() -> void: NetworkManager.set_local_team(GameEnums.Team.ATTACKERS))
	var def_b: Button = _team_button("JOIN DEFENDERS", GameEnums.team_color(GameEnums.Team.DEFENDERS), 36)
	def_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	def_b.pressed.connect(func() -> void: NetworkManager.set_local_team(GameEnums.Team.DEFENDERS))
	var rdy_b: Button = UITheme.make_button("TOGGLE READY", true, 36)
	rdy_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rdy_b.pressed.connect(func() -> void: NetworkManager.toggle_local_ready())
	team_row.add_child(att_b)
	team_row.add_child(def_b)
	team_row.add_child(rdy_b)
	p_vb.add_child(team_row)

	var list_wrap: PanelContainer = PanelContainer.new()
	list_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_wrap.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.044, 0.062, 0.092, 0.56), Color(0.26, 0.34, 0.45, 0.28), 4, 1, 10, 10))
	p_vb.add_child(list_wrap)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_wrap.add_child(sc)
	_players_box = VBoxContainer.new()
	_players_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_box.add_theme_constant_override("separation", 7)
	sc.add_child(_players_box)

	# Right panel: Settings + Chat
	var r_vb: VBoxContainer = VBoxContainer.new()
	r_vb.custom_minimum_size = Vector2(420, 0)
	r_vb.add_theme_constant_override("separation", 14)
	body.add_child(r_vb)

	var is_host: bool = NetworkManager.is_hosting

	var s_panel: PanelContainer = PanelContainer.new()
	s_panel.add_theme_stylebox_override("panel", _glass_panel_style())
	r_vb.add_child(s_panel)
	var svb: VBoxContainer = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 9)
	s_panel.add_child(svb)

	var set_hdr_row: HBoxContainer = HBoxContainer.new()
	set_hdr_row.add_theme_constant_override("separation", 8)
	var set_hdr: Control = UITheme.make_section_header("Match Settings")
	set_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_hdr_row.add_child(set_hdr)
	set_hdr_row.add_child(UITheme.make_badge("HOST CONTROLS" if is_host else "VIEW ONLY", UITheme.ACCENT_TEAL if is_host else UITheme.TEXT_MUTED))
	svb.add_child(set_hdr_row)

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
		_refresh_players()
	)
	svb.add_child(_labeled("Lobby Size", _maxp_opt))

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

	var toggles_card: PanelContainer = PanelContainer.new()
	toggles_card.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.050, 0.072, 0.104, 0.72), Color(0.26, 0.34, 0.45, 0.28), 4, 1, 10, 6))
	var toggles_vb: VBoxContainer = VBoxContainer.new()
	toggles_vb.add_theme_constant_override("separation", 3)
	toggles_card.add_child(toggles_vb)

	_bot_cb = CheckBox.new()
	_bot_cb.text = "Fill empty slots with Bots"
	_bot_cb.button_pressed = GameState.fill_with_bots
	_bot_cb.toggled.connect(func(on: bool) -> void:
		GameState.fill_with_bots = on
		_push_config()
	)
	toggles_vb.add_child(_bot_cb)

	_short_cb = CheckBox.new()
	_short_cb.text = "Short Match (First to 7)"
	_short_cb.button_pressed = GameState.short_match
	_short_cb.toggled.connect(func(on: bool) -> void:
		GameState.short_match = on
		if GameState.game_mode == GameEnums.GameModeType.COMPETITIVE:
			GameState.rounds_to_win = 7 if on else 13
		_push_config()
	)
	toggles_vb.add_child(_short_cb)

	_ot_cb = CheckBox.new()
	_ot_cb.text = "Enable Overtime (Win by 2)"
	_ot_cb.button_pressed = GameState.overtime_enabled
	_ot_cb.toggled.connect(func(on: bool) -> void:
		GameState.overtime_enabled = on
		_push_config()
	)
	toggles_vb.add_child(_ot_cb)
	svb.add_child(toggles_card)

	var start_sep: ColorRect = ColorRect.new()
	start_sep.custom_minimum_size = Vector2(0, 1)
	start_sep.color = Color(0.75, 0.84, 0.94, 0.08)
	svb.add_child(start_sep)

	_start_btn = UITheme.make_button("START MATCH" if is_host else "WAITING FOR HOST...", true, 46, UITheme.FontRole.HEADING_BOLD, 2)
	_start_btn.pressed.connect(func() -> void: NetworkManager.host_start_match())
	svb.add_child(_start_btn)

	# Chat panel
	var c_panel: PanelContainer = PanelContainer.new()
	c_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c_panel.add_theme_stylebox_override("panel", _glass_panel_style(Color(0.30, 0.40, 0.52, 0.42), 16, 14))
	r_vb.add_child(c_panel)
	var cvb: VBoxContainer = VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 8)
	c_panel.add_child(cvb)
	cvb.add_child(UITheme.make_section_header("Lobby Chat"))

	var chat_box: PanelContainer = PanelContainer.new()
	chat_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_box.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.044, 0.062, 0.092, 0.78), Color(0.26, 0.34, 0.45, 0.30), 4, 1, 10, 8))
	cvb.add_child(chat_box)

	_chat_log = RichTextLabel.new()
	_chat_log.bbcode_enabled = true
	_chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_log.scroll_following = true
	chat_box.add_child(_chat_log)

	var crow: HBoxContainer = HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Type message..."
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(_submit_chat)
	var send_b: Button = UITheme.make_button("SEND", false, 34)
	send_b.custom_minimum_size = Vector2(76, 34)
	send_b.pressed.connect(func() -> void: _submit_chat(_chat_input.text))
	crow.add_child(_chat_input)
	crow.add_child(send_b)
	cvb.add_child(crow)

	for ctrl: Control in [_mode_opt, _map_opt, _maxp_opt, _bot_cb, _diff_opt, _short_cb, _ot_cb, _start_btn]:
		if ctrl is BaseButton:
			(ctrl as BaseButton).disabled = not is_host

func _labeled(txt: String, ctrl: Control) -> Control:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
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
	_refresh_players()

func _refresh_players() -> void:
	if _players_box == null:
		return
	for c: Node in _players_box.get_children():
		c.queue_free()
	var keys: Array = NetworkManager.players.keys()
	if _roster_count_lbl != null:
		_roster_count_lbl.text = "%d / %d PLAYERS" % [keys.size(), GameState.max_players]
	for pid_v: Variant in keys:
		var pid: int = int(pid_v)
		var info: Dictionary = NetworkManager.players[pid]
		var team: int = int(info.get("team", 0))
		var tcol: Color = GameEnums.team_color(team)
		var is_bot: bool = bool(info.get("is_bot", false))
		var is_lobby_host: bool = (pid == 1 and not is_bot)
		var rdy: bool = bool(info.get("ready", false))

		var card: PanelContainer = PanelContainer.new()
		var bg_tint: Color = Color(
			lerpf(0.088, tcol.r, 0.08),
			lerpf(0.122, tcol.g, 0.08),
			lerpf(0.168, tcol.b, 0.08),
			0.92
		)
		var b_col: Color = Color(tcol.r, tcol.g, tcol.b, 0.36)
		var s: StyleBoxFlat = UITheme.panel_style(bg_tint, b_col, 4, 1, 12, 9)
		s.border_width_left = 4
		s.border_color = tcol
		card.add_theme_stylebox_override("panel", s)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)

		var name_lbl: Label = UITheme.make_label(str(info.get("name", "Player")), 14, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(name_lbl)

		if is_lobby_host:
			hb.add_child(UITheme.make_badge("HOST", UITheme.ACCENT_AMBER))
		elif is_bot:
			hb.add_child(UITheme.make_badge("BOT", UITheme.TEXT_MUTED))

		hb.add_child(UITheme.make_badge(GameEnums.team_name(team).to_upper(), tcol))
		hb.add_child(UITheme.make_badge("READY" if rdy else "WAIT", UITheme.ACCENT_GREEN if rdy else UITheme.TEXT_MUTED))

		var ping: int = int(info.get("ping", 0))
		var ping_col: Color = UITheme.ACCENT_GREEN if ping < 45 else (UITheme.ACCENT_AMBER if ping < 95 else UITheme.ACCENT)
		var ping_lbl: Label = UITheme.make_label("%dms" % ping, 11, ping_col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI)
		ping_lbl.custom_minimum_size = Vector2(44, 0)
		hb.add_child(ping_lbl)

		card.add_child(hb)
		_players_box.add_child(card)

func _submit_chat(txt: String) -> void:
	NetworkManager.send_chat(txt)
	_chat_input.text = ""

func _on_chat(sender: String, text: String, team: int) -> void:
	if _chat_log == null:
		return
	var col: Color = GameEnums.team_color(team)
	_chat_log.append_text("[color=#%s][b]%s:[/b][/color] %s\n" % [col.to_html(false), sender, text])
