extends Control

var _join_panel: PanelContainer
var _ip_edit: LineEdit
var _port_edit: LineEdit
var _status_lbl: Label
var _name_badge: Label
var _server_list: VBoxContainer
var _right_decor: Control
var _settings_open: bool = false

# Minimal geometric emblem/framing rendered delicately on the right side of the
# main menu so the composition feels balanced and cinematic without clutter.
class HeroFrameDecor extends Control:
	var _t: float = 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 100.0 or h < 100.0:
			return
		var line_soft: Color = Color(0.84, 0.89, 0.96, 0.065)
		var line_mid: Color = Color(0.84, 0.89, 0.96, 0.13)
		var teal_soft: Color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.24)
		var coral_soft: Color = Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.30)

		# Subtle right-side architectural focal rings (offset nicely right of menu column)
		var c: Vector2 = Vector2(w * 0.69, h * 0.49)
		var base_r: float = minf(w, h) * 0.255

		draw_arc(c, base_r * 1.18, -0.35, 1.15, 48, line_soft, 1.0, true)
		draw_arc(c, base_r * 1.18, PI - 0.55, PI + 0.85, 48, line_soft, 1.0, true)
		draw_arc(c, base_r, 0.0, TAU, 96, line_soft, 1.0, true)

		# Slowly drifting precision arc segments
		var rot_a: float = _t * 0.08
		draw_arc(c, base_r * 0.82, rot_a, rot_a + 1.05, 40, teal_soft, 1.6, true)
		draw_arc(c, base_r * 0.82, rot_a + PI, rot_a + PI + 0.85, 40, coral_soft, 1.6, true)

		# Crisp cardinal crosshair ticks around the focal circle
		var inner_t: float = base_r * 0.92
		var outer_t: float = base_r * 1.08
		for i: int in range(4):
			var ang: float = float(i) * PI * 0.5
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			draw_line(c + dir * inner_t, c + dir * outer_t, line_mid, 1.2)

		# Minimal diagonal architectural vector guides
		var dx: float = base_r * 1.38
		draw_line(c + Vector2(-dx * 0.65, dx * 0.42), c + Vector2(dx * 0.68, -dx * 0.44), line_soft, 1.0)
		draw_line(c + Vector2(base_r * 0.72, -base_r * 0.72), c + Vector2(base_r * 1.12, -base_r * 0.72), line_mid, 1.0)

		# Inner minimalist diamond emblem
		var dr: float = base_r * 0.24
		var dpts: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -dr),
			c + Vector2(dr, 0.0),
			c + Vector2(0.0, dr),
			c + Vector2(-dr, 0.0),
			c + Vector2(0.0, -dr),
		])
		draw_polyline(dpts, line_mid, 1.2, true)
		var dr2: float = dr * 0.42
		var dpts2: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -dr2),
			c + Vector2(dr2, 0.0),
			c + Vector2(0.0, dr2),
			c + Vector2(-dr2, 0.0),
		])
		draw_colored_polygon(dpts2, Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.78))
		draw_circle(c, 3.0, UITheme.TEXT_MAIN)

		# Fine 8px corner L-brackets in the right canvas viewport
		var m_r: float = 42.0
		var m_t: float = 82.0
		var m_b: float = 72.0
		var cl: float = 16.0
		draw_line(Vector2(w - m_r, m_t), Vector2(w - m_r - cl, m_t), teal_soft, 1.4)
		draw_line(Vector2(w - m_r, m_t), Vector2(w - m_r, m_t + cl), teal_soft, 1.4)
		draw_line(Vector2(w - m_r, h - m_b), Vector2(w - m_r - cl, h - m_b), line_mid, 1.2)
		draw_line(Vector2(w - m_r, h - m_b), Vector2(w - m_r, h - m_b - cl), line_mid, 1.2)

		# Crisp technical label along upper right bracket
		var f: Font = UITheme.get_font(UITheme.FontRole.UI_SEMI, 2)
		if f != null:
			draw_string(f, c + Vector2(-base_r * 0.42, base_r * 1.32), "SECTOR 01  //  5v5 TACTICAL OPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.72, 0.80, 0.88, 0.34))
			draw_string(f, Vector2(c.x + base_r * 0.72, c.y - base_r * 0.72 - 7.0), "LIVE BUILD", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.42))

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

func _make_menu_button(text: String, primary: bool, min_h: int, accent_col: Color = UITheme.ACCENT_TEAL) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if not primary else HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(0, min_h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var role: int = UITheme.FontRole.HEADING_BOLD if primary else UITheme.FontRole.UI_SEMI
	UITheme.apply_font(b, role, 14 if primary else 13, 1)
	b.add_theme_color_override("font_color", Color.WHITE if primary else UITheme.TEXT_MAIN)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.56))

	var n: StyleBoxFlat = StyleBoxFlat.new()
	var h: StyleBoxFlat = StyleBoxFlat.new()
	var p: StyleBoxFlat = StyleBoxFlat.new()

	if primary:
		n.bg_color = Color(0.92, 0.24, 0.30, 0.96)
		n.border_color = Color(1.0, 0.52, 0.55, 0.85)
		n.border_width_top = 1
		n.border_width_bottom = 1
		n.border_width_left = 1
		n.border_width_right = 1
		n.shadow_color = Color(0.95, 0.20, 0.28, 0.28)
		n.shadow_size = 12
		n.shadow_offset = Vector2(0, 4)

		h.bg_color = Color(1.0, 0.32, 0.38, 1.0)
		h.border_color = Color(1.0, 0.72, 0.74, 1.0)
		h.border_width_top = 1
		h.border_width_bottom = 1
		h.border_width_left = 1
		h.border_width_right = 1
		h.shadow_color = Color(1.0, 0.26, 0.33, 0.38)
		h.shadow_size = 16
		h.shadow_offset = Vector2(0, 4)

		p.bg_color = Color(0.76, 0.17, 0.23, 1.0)
		p.border_color = UITheme.ACCENT
		p.set_border_width_all(1)
	else:
		n.bg_color = Color(0.088, 0.122, 0.168, 0.76)
		n.border_color = Color(0.32, 0.42, 0.53, 0.32)
		n.border_width_left = 2
		n.border_width_right = 1
		n.border_width_top = 1
		n.border_width_bottom = 1

		h.bg_color = Color(0.135, 0.186, 0.252, 0.90)
		h.border_color = accent_col
		h.border_width_left = 3
		h.border_width_right = 1
		h.border_width_top = 1
		h.border_width_bottom = 1

		p.bg_color = Color(0.072, 0.100, 0.142, 0.94)
		p.border_color = accent_col
		p.border_width_left = 3
		p.border_width_right = 1
		p.border_width_top = 1
		p.border_width_bottom = 1

	for sb: StyleBoxFlat in [n, h, p]:
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 18 if not primary else 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8

	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)
	b.mouse_entered.connect(func() -> void:
		AudioManager.play_2d("buy_hover", -20.0, randf_range(0.98, 1.04))
	)
	return b

func _make_footer_hint(key_txt: String, desc_txt: String) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	var cap: PanelContainer = PanelContainer.new()
	var s: StyleBoxFlat = UITheme.panel_style(Color(0.095, 0.132, 0.182, 0.78), Color(0.35, 0.45, 0.56, 0.36), 3, 1, 6, 1)
	cap.add_theme_stylebox_override("panel", s)
	cap.add_child(UITheme.make_label(key_txt, 10, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 0))
	hb.add_child(cap)
	var dl: Label = UITheme.make_label(desc_txt, 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY)
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(dl)
	return hb

func _build_ui() -> void:
	# Refined atmospheric slate-navy diagonal gradient backdrop shader (no harsh edge!)
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec3 deep = vec3(0.036, 0.052, 0.078);
	vec3 slate = vec3(0.068, 0.098, 0.142);
	vec3 col = mix(deep, slate, smoothstep(0.0, 1.0, uv.x * 0.65 + (1.0 - uv.y) * 0.50));
	// Soft feathered diagonal plane (gentle atmospheric light shift, not a harsh cut)
	float diag = (uv.x * 0.72 + uv.y * 0.46) - 0.66;
	float band = smoothstep(-0.22, 0.24, diag);
	col += vec3(0.016, 0.024, 0.038) * band;
	float sheen = exp(-abs(diag - 0.02) * 14.0) * 0.020;
	col += vec3(0.65, 0.78, 0.96) * sheen;
	// Restrained breathing coral atmospheric glow top-right
	float breath = 0.92 + 0.08 * sin(t * 0.55);
	float glow = exp(-length((uv - vec2(0.84, 0.20)) * vec2(1.05, 1.75)) * 2.25);
	col += vec3(0.25, 0.052, 0.070) * glow * breath;
	// Subtle mint-teal rim bottom-left
	float glow2 = exp(-length((uv - vec2(0.11, 0.89)) * vec2(1.15, 1.85)) * 2.65);
	col += vec3(0.024, 0.145, 0.140) * glow2;
	// Faint edge-weighted tactical grid
	float gx = smoothstep(0.980, 1.0, fract(uv.x * 24.0));
	float gy = smoothstep(0.980, 1.0, fract(uv.y * 14.0));
	float grid_mask = 0.22 + 0.36 * smoothstep(0.15, 0.72, length(uv - vec2(0.28, 0.50)));
	col += vec3(0.042, 0.064, 0.088) * max(gx, gy) * grid_mask;
	// Subtle vignette for crisp depth framing
	float vig = smoothstep(0.42, 1.15, length((uv - vec2(0.46, 0.48)) * vec2(1.25, 1.18)));
	col *= mix(1.0, 0.74, vig);
	COLOR = vec4(col, 1.0);
}
"""
	var bg_mat: ShaderMaterial = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	add_child(bg)

	# Delicate right-canvas geometric focal ring (dims cleanly when LAN browser opens)
	_right_decor = HeroFrameDecor.new()
	_right_decor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_right_decor)

	# Crisp vertical left accent bar
	var stripe: ColorRect = ColorRect.new()
	stripe.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	stripe.offset_right = 5
	stripe.color = UITheme.ACCENT
	add_child(stripe)

	# Responsive full-rect margin wrapper
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 68)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 12)
	margin.add_child(outer_vb)

	# Top info strip (version + subtle divider + player chip)
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	var ver_lbl: Label = UITheme.make_label("BUILD 1.0  •  GL COMPATIBILITY  •  60 HZ TICK", 10, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 2)
	ver_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ver_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(ver_lbl)

	var name_chip: PanelContainer = PanelContainer.new()
	name_chip.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.070, 0.098, 0.142, 0.80), Color(0.30, 0.40, 0.52, 0.42), 4, 1, 12, 5))
	var nhb: HBoxContainer = HBoxContainer.new()
	nhb.add_theme_constant_override("separation", 8)
	var live_dot: ColorRect = ColorRect.new()
	live_dot.custom_minimum_size = Vector2(6, 6)
	live_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	live_dot.color = UITheme.ACCENT_TEAL
	nhb.add_child(live_dot)
	nhb.add_child(UITheme.make_badge("AGENT", UITheme.ACCENT_TEAL))
	_name_badge = UITheme.make_label(SettingsManager.player_name.to_upper(), 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1)
	nhb.add_child(_name_badge)
	name_chip.add_child(nhb)
	top_bar.add_child(name_chip)
	outer_vb.add_child(top_bar)

	var top_rule: ColorRect = ColorRect.new()
	top_rule.custom_minimum_size = Vector2(0, 1)
	top_rule.color = Color(0.75, 0.84, 0.94, 0.08)
	outer_vb.add_child(top_rule)

	# Center content split: Left hero & nav column | Right dynamic LAN browser card
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 56)
	outer_vb.add_child(body)

	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size = Vector2(360, 0)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 9)
	body.add_child(left)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 2)
	title_box.add_child(UITheme.make_label("//  COMPETITIVE ARENA  •  LAN READY", 10, Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.85), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	var hero_title: Label = UITheme.make_label("FPS", 96, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 5)
	hero_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.42))
	hero_title.add_theme_constant_override("shadow_offset_x", 0)
	hero_title.add_theme_constant_override("shadow_offset_y", 5)
	title_box.add_child(hero_title)

	var sub_row: HBoxContainer = HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	var bar: ColorRect = ColorRect.new()
	bar.custom_minimum_size = Vector2(32, 3)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.color = UITheme.ACCENT
	sub_row.add_child(bar)
	sub_row.add_child(UITheme.make_label("TACTICAL MULTIPLAYER SHOOTER", 11, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 3))
	title_box.add_child(sub_row)
	left.add_child(title_box)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	left.add_child(spacer)

	var nav_rule: ColorRect = ColorRect.new()
	nav_rule.custom_minimum_size = Vector2(0, 1)
	nav_rule.color = Color(0.75, 0.84, 0.94, 0.12)
	left.add_child(nav_rule)

	var spacer2: Control = Control.new()
	spacer2.custom_minimum_size = Vector2(0, 6)
	left.add_child(spacer2)

	var play_b: Button = _make_menu_button("PLAY  —  QUICK MATCH vs BOTS", true, 50)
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

	var skirmish_b: Button = _make_menu_button("SKIRMISH  —  SMALL MAP DUEL", false, 43, UITheme.ACCENT_TEAL)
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

	var host_b: Button = _make_menu_button("HOST LAN MATCH", false, 43, UITheme.ACCENT_BLUE)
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

	var join_b: Button = _make_menu_button("JOIN LAN MATCH", false, 43, UITheme.ACCENT_BLUE)
	join_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		_set_join_panel_visible(not _join_panel.visible)
	)
	left.add_child(join_b)

	var prac_b: Button = _make_menu_button("PRACTICE RANGE", false, 43, UITheme.ACCENT_AMBER)
	prac_b.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		NetworkManager.disconnect_game(false)
		GameState.apply_mode_defaults(GameEnums.GameModeType.PRACTICE)
		GameState.go_to_scene("res://scenes/game_world.tscn")
	)
	left.add_child(prac_b)

	var util_spacer: Control = Control.new()
	util_spacer.custom_minimum_size = Vector2(0, 4)
	left.add_child(util_spacer)

	var btn_split: HBoxContainer = HBoxContainer.new()
	btn_split.add_theme_constant_override("separation", 8)
	var set_b: Button = _make_menu_button("SETTINGS", false, 40, UITheme.TEXT_MAIN)
	set_b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	set_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_b.pressed.connect(_open_settings)
	var quit_b: Button = _make_menu_button("QUIT", false, 40, UITheme.ACCENT)
	quit_b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	quit_b.custom_minimum_size = Vector2(112, 40)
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
	_join_panel.custom_minimum_size = Vector2(540, 410)
	_join_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_join_panel.visible = false
	var jp_style: StyleBoxFlat = UITheme.panel_style(Color(0.064, 0.090, 0.130, 0.92), Color(0.32, 0.42, 0.54, 0.52), 5, 1, 22, 18)
	jp_style.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	jp_style.shadow_size = 24
	jp_style.shadow_offset = Vector2(0, 8)
	_join_panel.add_theme_stylebox_override("panel", jp_style)
	right_center.add_child(_join_panel)

	var jvb: VBoxContainer = VBoxContainer.new()
	jvb.add_theme_constant_override("separation", 12)
	_join_panel.add_child(jvb)
	var j_accent: ColorRect = ColorRect.new()
	j_accent.custom_minimum_size = Vector2(0, 3)
	j_accent.color = UITheme.ACCENT
	jvb.add_child(j_accent)

	var jhdr: HBoxContainer = HBoxContainer.new()
	var jtitle_vb: VBoxContainer = VBoxContainer.new()
	jtitle_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jtitle_vb.add_theme_constant_override("separation", 1)
	jtitle_vb.add_child(UITheme.make_label("JOIN LAN SERVER", 21, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1))
	jtitle_vb.add_child(UITheme.make_label("Connect directly by IP or select a discovered local match.", 11, UITheme.TEXT_MUTED))
	jhdr.add_child(jtitle_vb)
	var jclose: Button = UITheme.make_button("×", false, 30, UITheme.FontRole.UI_BOLD, 0)
	UITheme.apply_font(jclose, UITheme.FontRole.UI_BOLD, 18, 0)
	jclose.custom_minimum_size = Vector2(32, 30)
	jclose.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	jclose.pressed.connect(func() -> void: _set_join_panel_visible(false))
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
	conn_b.custom_minimum_size = Vector2(108, 36)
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
	slbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scan_row.add_child(slbl)
	var refresh_b: Button = UITheme.make_button("REFRESH", false, 28)
	refresh_b.custom_minimum_size = Vector2(92, 28)
	refresh_b.pressed.connect(func() -> void: NetworkManager.send_lan_probe())
	scan_row.add_child(refresh_b)
	jvb.add_child(scan_row)

	var list_frame: PanelContainer = PanelContainer.new()
	list_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_frame.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.044, 0.062, 0.090, 0.85), Color(0.24, 0.32, 0.42, 0.36), 4, 1, 10, 8))
	jvb.add_child(list_frame)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_frame.add_child(sc)
	_server_list = VBoxContainer.new()
	_server_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_list.add_theme_constant_override("separation", 6)
	sc.add_child(_server_list)
	_server_list.add_child(UITheme.make_label("Scanning local network on UDP port %d..." % GameEnums.DISCOVERY_PORT, 12, UITheme.TEXT_MUTED))

	# Footer status strip with subtle hairline & keycap badges
	var bot_rule: ColorRect = ColorRect.new()
	bot_rule.custom_minimum_size = Vector2(0, 1)
	bot_rule.color = Color(0.75, 0.84, 0.94, 0.08)
	outer_vb.add_child(bot_rule)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_status_lbl = UITheme.make_label("LOCAL IP: %s  •  UDP %d" % [NetworkManager.get_local_ip(), GameEnums.DEFAULT_PORT], 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_status_lbl)

	footer.add_child(_make_footer_hint("B", "Armory"))
	footer.add_child(_make_footer_hint("R", "Reload"))
	footer.add_child(_make_footer_hint("F3", "Net Stats"))
	outer_vb.add_child(footer)

func _set_join_panel_visible(show_panel: bool) -> void:
	_join_panel.visible = show_panel
	if _right_decor != null:
		_right_decor.modulate.a = 0.22 if show_panel else 1.0
	if show_panel:
		NetworkManager.start_lan_scan()
	else:
		NetworkManager.stop_lan_scan()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not _settings_open:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE and _join_panel != null and _join_panel.visible:
			_set_join_panel_visible(false)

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
		var cs: StyleBoxFlat = UITheme.panel_style(Color(0.092, 0.128, 0.178, 0.90), Color(0.28, 0.37, 0.48, 0.42), 4, 1, 12, 8)
		cs.border_width_left = 3
		cs.border_color = UITheme.ACCENT_TEAL
		card.add_theme_stylebox_override("panel", cs)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info_vb: VBoxContainer = VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 2)
		var sname: String = str(s.get("name", "Server"))
		var ip: String = str(s.get("ip", "127.0.0.1"))
		var port: int = int(s.get("port", GameEnums.DEFAULT_PORT))
		info_vb.add_child(UITheme.make_label(sname, 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))
		info_vb.add_child(UITheme.make_label("%s:%d" % [ip, port], 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI))
		row.add_child(info_vb)

		row.add_child(UITheme.make_badge(GameEnums.mode_name(int(s.get("mode", 0))).to_upper(), UITheme.ACCENT_BLUE))
		var pcount: Label = UITheme.make_label("%d/%d" % [int(s.get("players", 0)), int(s.get("max_players", 4))], 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD)
		pcount.custom_minimum_size = Vector2(40, 0)
		row.add_child(pcount)

		var jb: Button = UITheme.make_button("JOIN", true, 30)
		jb.custom_minimum_size = Vector2(72, 30)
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
