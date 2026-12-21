extends Control

const OnlineServiceScript := preload("res://networking/online_service.gd")

const BANNER_CONFIGS: Array[Dictionary] = [
	{
		"mode_id": GameEnums.GameModeType.QUICK_PLAY,
		"code": "01",
		"title": "QUICK PLAY",
		"tag": "5V5",
		"subtitle": "Fast Rounds",
		"accent": Color(0.110, 0.910, 0.753), # #1CE8C0 electric cyan-mint
		"image_path": "res://assets/menu/mode_quickplay.png",
		"height": 412.0,
		"top_offset": 56.0,
		"notch_height": 32.0,
	},
	{
		"mode_id": GameEnums.GameModeType.SKIRMISH,
		"code": "02",
		"title": "SKIRMISH",
		"tag": "2V2",
		"subtitle": "Close Quarters",
		"accent": Color(1.0, 0.722, 0.188), # #FFB830 bright amber-gold
		"image_path": "res://assets/menu/mode_skirmish.png",
		"height": 464.0,
		"top_offset": 30.0,
		"notch_height": 36.0,
	},
	{
		"mode_id": GameEnums.GameModeType.COMPETITIVE,
		"code": "03",
		"title": "COMPETITIVE",
		"tag": "DEFUSE",
		"subtitle": "Bomb Plant & Defuse",
		"accent": Color(1.0, 0.275, 0.333), # #FF4655 signal coral-red
		"image_path": "res://assets/menu/mode_competitive.png",
		"height": 520.0,
		"top_offset": 2.0,
		"notch_height": 40.0,
	},
	{
		"mode_id": GameEnums.GameModeType.DEATHMATCH,
		"code": "04",
		"title": "DEATHMATCH",
		"tag": "FFA / DM",
		"subtitle": "Free-For-All",
		"accent": Color(1.0, 0.420, 0.169), # #FF6B2B bright fiery orange
		"image_path": "res://assets/menu/mode_deathmatch.png",
		"height": 464.0,
		"top_offset": 30.0,
		"notch_height": 36.0,
	},
	{
		"mode_id": GameEnums.GameModeType.PRACTICE,
		"code": "05",
		"title": "PRACTICE",
		"tag": "SOLO",
		"subtitle": "Aim Range",
		"accent": Color(0.231, 0.643, 1.0), # #3BA4FF tactical sky-blue
		"image_path": "res://assets/menu/mode_practice.png",
		"height": 412.0,
		"top_offset": 56.0,
		"notch_height": 32.0,
	},
]

const BACKDROP_SHADER_CODE: String = """
shader_type canvas_item;

uniform vec4 ambient_tint : source_color = vec4(1.0, 0.275, 0.333, 1.0);
uniform float ambient_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	// Deep obsidian-black base
	vec3 base_lo = vec3(0.028, 0.030, 0.037);
	vec3 base_hi = vec3(0.056, 0.054, 0.058);
	vec3 col = mix(base_lo, base_hi, smoothstep(0.0, 1.0, uv.x * 0.48 + (1.0 - uv.y) * 0.52));

	// Subtle diagonal warm-gold / amber atmospheric light streaks (inspired by moody tactical lobbies)
	float s1 = (uv.x * 0.78 + uv.y * 0.52) - 0.48;
	float streak1 = exp(-pow(s1 * 6.5, 2.0));
	float s2 = (uv.x * 0.64 + uv.y * 0.56) - 0.92;
	float streak2 = exp(-pow(s2 * 5.2, 2.0));
	float s3 = (uv.x * 0.88 - uv.y * 0.35) - 0.14;
	float streak3 = exp(-pow(s3 * 7.8, 2.0));
	vec3 amber = vec3(0.86, 0.60, 0.24);
	col += amber * (streak1 * 0.055 + streak2 * 0.042 + streak3 * 0.022);

	// Soft subtle floor horizon bounce under the 5-banner pyramid
	float floor_glow = exp(-pow((uv.x - 0.58) * 2.2, 2.0)) * smoothstep(0.55, 0.98, uv.y) * (1.0 - smoothstep(0.95, 1.05, uv.y));
	col += mix(amber, ambient_tint.rgb, ambient_strength * 0.72) * floor_glow * (0.045 + ambient_strength * 0.075);

	// Restrained radial tint behind the center banner pyramid responding to hovered mode
	float d_center = length((uv - vec2(0.58, 0.46)) * vec2(1.05, 1.25));
	float halo = exp(-pow(d_center * 2.1, 2.0));
	col += ambient_tint.rgb * halo * (0.025 + ambient_strength * 0.085);

	// Soft edge vignette keeping focus locked onto the banner monoliths
	float vig = smoothstep(0.42, 1.15, length((uv - vec2(0.52, 0.48)) * vec2(1.18, 1.12)));
	col *= mix(1.0, 0.52, vig);

	COLOR = vec4(col, 1.0);
}
"""

const PREVIEW_SHADER_CODE: String = """
shader_type canvas_item;

uniform vec2 rect_size = vec2(218.0, 118.0);
uniform vec2 tex_size = vec2(512.0, 768.0);
uniform vec4 accent_color : source_color = vec4(1.0, 0.275, 0.333, 1.0);
uniform float has_tex = 0.0;

void fragment() {
	vec3 col;
	if (has_tex > 0.5) {
		float rect_aspect = rect_size.x / max(1.0, rect_size.y);
		float tex_aspect = max(0.01, tex_size.x / max(1.0, tex_size.y));
		vec2 cuv = UV;
		if (rect_aspect > tex_aspect) {
			float scale_y = tex_aspect / rect_aspect;
			cuv.y = (UV.y - 0.5) * scale_y + 0.5;
		} else {
			float scale_x = rect_aspect / tex_aspect;
			cuv.x = (UV.x - 0.5) * scale_x + 0.5;
		}
		cuv = clamp(cuv, vec2(0.002), vec2(0.998));
		vec3 raw = texture(TEXTURE, cuv).rgb;
		col = clamp(raw * 1.04, 0.0, 1.0);
	} else {
		col = mix(vec3(0.09, 0.10, 0.13), accent_color.rgb * 0.28 + vec3(0.05), 1.0 - UV.y);
	}
	float bot_fade = smoothstep(0.52, 1.0, UV.y) * 0.65;
	col *= (1.0 - bot_fade);
	col += accent_color.rgb * smoothstep(0.82, 1.0, UV.y) * 0.22;
	COLOR = vec4(col, 1.0);
}
"""

static var _backdrop_shader_cache: Shader = null
static var _preview_shader_cache: Shader = null

var _bg_mat: ShaderMaterial = null
var _bg_tint_tween: Tween = null
var _preview_tag_style: StyleBoxFlat = null
var _cta_normal_style: StyleBoxFlat = null
var _cta_hover_style: StyleBoxFlat = null
var _cta_pressed_style: StyleBoxFlat = null
var _join_overlay: Control = null
var _join_panel: PanelContainer = null
var _online_overlay: Control = null
var _online_tab_buttons: Array[Button] = []
var _online_tab_views: Array[Control] = []
var _online_code_edit: LineEdit = null
var _online_registry_edit: LineEdit = null
var _online_host_name_edit: LineEdit = null
var _online_transport_opt: OptionButton = null
var _online_public_cb: CheckBox = null
var _online_status_lbl: Label = null
var _online_server_list: VBoxContainer = null
var _waiting_for_online_host: bool = false
var _is_dedicated_boot: bool = false
var _ip_edit: LineEdit = null
var _port_edit: LineEdit = null
var _status_lbl: Label = null
var _name_badge: Label = null
var _sidebar_operator_lbl: Label = null
var _server_list: VBoxContainer = null
var _settings_open: bool = false

var _banners: Array[ModeBanner] = []
var _active_mode_idx: int = 2 # Default: COMPETITIVE (center tallest banner)
var _hovered_mode_idx: int = -1

var _preview_tex_rect: TextureRect = null
var _preview_mat: ShaderMaterial = null
var _preview_accent_bar: ColorRect = null
var _preview_tag_panel: PanelContainer = null
var _preview_tag_lbl: Label = null
var _preview_title_lbl: Label = null
var _preview_sub_lbl: Label = null
var _preview_status_dot: ColorRect = null
var _cta_button: Button = null

# Bold angled/chamfered top-left title plaque (crisp white/coral framing, all English)
class TitlePlaque extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(220.0, 82.0)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 30.0:
			return
		var cut: float = 12.0
		var body_pts: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(w - cut, 0.0),
			Vector2(w, cut),
			Vector2(w, h),
			Vector2(0.0, h),
		])
		# Matte dark carbon fill
		draw_colored_polygon(body_pts, Color(0.048, 0.052, 0.064, 0.94))

		# Crisp coral-red left vertical accent slash
		draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(6.0, 0.0),
			Vector2(6.0, h),
			Vector2(0.0, h),
		]), UITheme.ACCENT)

		# Bold white/chalk top-left architectural framing corner
		draw_polyline(PackedVector2Array([
			Vector2(0.0, 22.0),
			Vector2(0.0, 0.0),
			Vector2(w - cut, 0.0),
			Vector2(w, cut),
			Vector2(w, 24.0),
		]), Color(0.95, 0.94, 0.92, 0.92), 2.0, true)

		# Quiet bottom & lower-right hairline
		draw_polyline(PackedVector2Array([
			Vector2(w, 24.0),
			Vector2(w, h),
			Vector2(0.0, h),
		]), Color(0.94, 0.93, 0.90, 0.18), 1.0, true)

		# Coral corner triangle accent on the top-right chamfer
		draw_colored_polygon(PackedVector2Array([
			Vector2(w - cut - 14.0, 0.0),
			Vector2(w - cut, 0.0),
			Vector2(w, cut),
			Vector2(w, cut + 6.0),
		]), Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.85))

# Minimal crisp tactical geometric icons for top bar and sidebar rows
class MiniGlyph extends Control:
	var kind: String = "host"
	var glyph_color: Color = Color(0.75, 0.78, 0.82)

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(16.0, 16.0)
		resized.connect(queue_redraw)

	func set_glyph_color(col: Color) -> void:
		glyph_color = col
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.36
		match kind:
			"host":
				draw_arc(c, r, 0.0, TAU, 16, glyph_color, 1.3)
				draw_circle(c, 2.0, glyph_color)
			"globe":
				draw_arc(c, r, 0.0, TAU, 20, glyph_color, 1.2)
				draw_line(c + Vector2(-r, 0.0), c + Vector2(r, 0.0), glyph_color, 1.0)
				draw_line(c + Vector2(0.0, -r), c + Vector2(0.0, r), glyph_color, 1.0)
			"join":
				draw_rect(Rect2(c - Vector2(r, r * 0.65), Vector2(r * 2.0, r * 1.3)), glyph_color, false, 1.3)
				draw_line(c + Vector2(-r * 0.4, 0.0), c + Vector2(r * 0.5, 0.0), glyph_color, 1.3)
				draw_polyline(PackedVector2Array([c + Vector2(r * 0.15, -r * 0.3), c + Vector2(r * 0.5, 0.0), c + Vector2(r * 0.15, r * 0.3)]), glyph_color, 1.3)
			"settings":
				draw_arc(c, r * 0.68, 0.0, TAU, 12, glyph_color, 1.4)
				for i: int in range(4):
					var ang: float = float(i) * (PI * 0.5)
					draw_line(c + Vector2(cos(ang), sin(ang)) * (r * 0.68), c + Vector2(cos(ang), sin(ang)) * (r * 1.1), glyph_color, 1.5)
			"quit":
				draw_line(c + Vector2(-r * 0.65, -r * 0.65), c + Vector2(r * 0.65, r * 0.65), glyph_color, 1.5)
				draw_line(c + Vector2(r * 0.65, -r * 0.65), c + Vector2(-r * 0.65, r * 0.65), glyph_color, 1.5)
			"crosshair":
				draw_arc(c, r * 0.68, 0.0, TAU, 14, glyph_color, 1.1)
				draw_line(c + Vector2(-r, 0.0), c + Vector2(-r * 0.3, 0.0), glyph_color, 1.1)
				draw_line(c + Vector2(r * 0.3, 0.0), c + Vector2(r, 0.0), glyph_color, 1.1)
			"signal":
				for i: int in range(3):
					var bx: float = c.x - r * 0.65 + float(i) * (r * 0.65)
					var bh: float = r * (0.6 + float(i) * 0.45)
					draw_line(Vector2(bx, c.y + r * 0.7), Vector2(bx, c.y + r * 0.7 - bh), glyph_color, 1.6)
			"shield":
				var pts: PackedVector2Array = PackedVector2Array([
					c + Vector2(-r * 0.7, -r * 0.7),
					c + Vector2(r * 0.7, -r * 0.7),
					c + Vector2(r * 0.7, r * 0.05),
					c + Vector2(0.0, r * 0.9),
					c + Vector2(-r * 0.7, r * 0.05),
					c + Vector2(-r * 0.7, -r * 0.7),
				])
				draw_polyline(pts, glyph_color, 1.1, true)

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

	if DisplayServer.get_name() != "headless" and LoadingScreen != null and not LoadingScreen.menu_preloaded:
		var banner_paths: Array[String] = []
		for cfg: Dictionary in BANNER_CONFIGS:
			var p: String = str(cfg.get("image_path", ""))
			if not p.is_empty():
				banner_paths.append(p)
		LoadingScreen.preload_main_menu(Callable(self, "_finish_menu_boot"), banner_paths)
		return

	_finish_menu_boot()

func _finish_menu_boot() -> void:
	if not is_inside_tree():
		return
	_build_ui()
	_set_active_mode_preview(_active_mode_idx, false)
	if AudioManager != null:
		AudioManager.play_music("lobby", 1.1)

	if not NetworkManager.connected_to_server.is_connected(_on_connected):
		NetworkManager.connected_to_server.connect(_on_connected)
	if not NetworkManager.connection_failed.is_connected(_on_conn_failed):
		NetworkManager.connection_failed.connect(_on_conn_failed)
	if not NetworkManager.servers_discovered.is_connected(_on_servers_found):
		NetworkManager.servers_discovered.connect(_on_servers_found)
	if not NetworkManager.online_rooms_updated.is_connected(_on_online_rooms_updated):
		NetworkManager.online_rooms_updated.connect(_on_online_rooms_updated)
	if not NetworkManager.online_status_changed.is_connected(_on_online_status_changed):
		NetworkManager.online_status_changed.connect(_on_online_status_changed)
	if not NetworkManager.online_room_ready.is_connected(_on_online_room_ready):
		NetworkManager.online_room_ready.connect(_on_online_room_ready)
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)

func _exit_tree() -> void:
	if NetworkManager != null:
		if NetworkManager.connected_to_server.is_connected(_on_connected):
			NetworkManager.connected_to_server.disconnect(_on_connected)
		if NetworkManager.connection_failed.is_connected(_on_conn_failed):
			NetworkManager.connection_failed.disconnect(_on_conn_failed)
		if NetworkManager.servers_discovered.is_connected(_on_servers_found):
			NetworkManager.servers_discovered.disconnect(_on_servers_found)
		if NetworkManager.online_rooms_updated.is_connected(_on_online_rooms_updated):
			NetworkManager.online_rooms_updated.disconnect(_on_online_rooms_updated)
		if NetworkManager.online_status_changed.is_connected(_on_online_status_changed):
			NetworkManager.online_status_changed.disconnect(_on_online_status_changed)
		if NetworkManager.online_room_ready.is_connected(_on_online_room_ready):
			NetworkManager.online_room_ready.disconnect(_on_online_room_ready)
	if SettingsManager != null and SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _on_settings_changed() -> void:
	var uname: String = SettingsManager.player_name.to_upper()
	if _name_badge != null:
		_name_badge.text = uname
	if _sidebar_operator_lbl != null:
		_sidebar_operator_lbl.text = uname

func _boot_dedicated_server(args: PackedStringArray) -> void:
	var port: int = GameEnums.DEFAULT_PORT
	var max_p: int = 10
	var use_online: bool = false
	var is_public: bool = true
	var t_mode: int = NetworkManager.TransportMode.ENET
	var public_host: String = ""
	var ws_url: String = ""
	var srv_name: String = "FPS Dedicated Server"
	var registry_url: String = ""
	for i: int in range(args.size()):
		if args[i] == "--port" and i + 1 < args.size():
			port = int(args[i + 1])
		elif args[i] == "--max-players" and i + 1 < args.size():
			max_p = clampi(int(args[i + 1]), 2, 10)
		elif args[i] == "--online":
			use_online = true
		elif args[i] == "--private":
			is_public = false
		elif args[i] == "--transport" and i + 1 < args.size():
			t_mode = NetworkManager.transport_from_string(args[i + 1])
		elif args[i] == "--public-host" and i + 1 < args.size():
			public_host = args[i + 1].strip_edges()
		elif args[i] == "--ws-url" and i + 1 < args.size():
			ws_url = args[i + 1].strip_edges()
		elif args[i] == "--server-name" and i + 1 < args.size():
			srv_name = args[i + 1].strip_edges()
		elif args[i] == "--registry-url" and i + 1 < args.size():
			registry_url = args[i + 1].strip_edges()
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
	if not registry_url.is_empty() and NetworkManager.online_service != null:
		NetworkManager.online_service.registry_url_override = OnlineServiceScript.normalize_registry_url(registry_url)
	var err: Error = OK
	if use_online:
		if t_mode == NetworkManager.TransportMode.RELAY:
			_is_dedicated_boot = true
			_waiting_for_online_host = true
			if not NetworkManager.online_room_ready.is_connected(_on_online_room_ready):
				NetworkManager.online_room_ready.connect(_on_online_room_ready)
			if not NetworkManager.connection_failed.is_connected(_on_conn_failed):
				NetworkManager.connection_failed.connect(_on_conn_failed)
		err = NetworkManager.host_online_game(t_mode, port, max_p, is_public, true, srv_name, public_host, ws_url)
		if err != OK:
			_waiting_for_online_host = false
			_is_dedicated_boot = false
			push_error("Online dedicated server failed to start (err=%d)" % err)
			get_tree().quit(1)
			return
		print("FPS Online Dedicated Server starting (%s, %s, %s, max=%d)" % [NetworkManager.transport_name(t_mode), GameEnums.mode_name(GameState.game_mode), GameState.map_name, max_p])
		if t_mode == NetworkManager.TransportMode.RELAY:
			return
	else:
		err = NetworkManager.host_game(port, max_p, true)
		if err != OK:
			push_error("Dedicated server failed to bind port %d" % port)
			get_tree().quit(1)
			return
		print("FPS Dedicated Server listening on UDP port %d (%s, %s)" % [port, GameEnums.mode_name(GameState.game_mode), GameState.map_name])
	GameState.go_to_scene("res://scenes/lobby.tscn")

func _launch_mode(mode_id: int) -> void:
	AudioManager.play_2d("ui_click", -8.0)
	match mode_id:
		GameEnums.GameModeType.QUICK_PLAY:
			GameState.apply_mode_defaults(GameEnums.GameModeType.QUICK_PLAY)
			GameState.fill_with_bots = true
			GameState.max_players = 4
			var err: Error = NetworkManager.host_game(GameEnums.DEFAULT_PORT, 4, false)
			if err == OK:
				NetworkManager.fill_bot_slots()
				GameState.go_to_scene("res://scenes/game_world.tscn")
			elif _status_lbl != null:
				_status_lbl.text = "Could not host on port %d" % GameEnums.DEFAULT_PORT
		GameEnums.GameModeType.SKIRMISH:
			GameState.apply_mode_defaults(GameEnums.GameModeType.SKIRMISH)
			GameState.fill_with_bots = true
			GameState.max_players = 4
			var err: Error = NetworkManager.host_game(GameEnums.DEFAULT_PORT, 4, false)
			if err == OK:
				NetworkManager.fill_bot_slots()
				GameState.go_to_scene("res://scenes/game_world.tscn")
			elif _status_lbl != null:
				_status_lbl.text = "Could not host on port %d" % GameEnums.DEFAULT_PORT
		GameEnums.GameModeType.COMPETITIVE:
			GameState.apply_mode_defaults(GameEnums.GameModeType.COMPETITIVE)
			var err: Error = NetworkManager.host_game(GameEnums.DEFAULT_PORT, 10, false)
			if err == OK:
				GameState.go_to_scene("res://scenes/lobby.tscn")
			elif _status_lbl != null:
				_status_lbl.text = "Could not host on port %d" % GameEnums.DEFAULT_PORT
		GameEnums.GameModeType.DEATHMATCH:
			GameState.apply_mode_defaults(GameEnums.GameModeType.DEATHMATCH)
			GameState.fill_with_bots = true
			GameState.max_players = 6
			var err: Error = NetworkManager.host_game(GameEnums.DEFAULT_PORT, 6, false)
			if err == OK:
				NetworkManager.fill_bot_slots()
				GameState.go_to_scene("res://scenes/game_world.tscn")
			elif _status_lbl != null:
				_status_lbl.text = "Could not host on port %d" % GameEnums.DEFAULT_PORT
		GameEnums.GameModeType.PRACTICE:
			NetworkManager.disconnect_game(false)
			GameState.apply_mode_defaults(GameEnums.GameModeType.PRACTICE)
			GameState.go_to_scene("res://scenes/game_world.tscn")

func _build_ui() -> void:
	# 1. Dramatic dark backdrop with diagonal warm-amber atmospheric light streaks
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _backdrop_shader_cache == null:
		_backdrop_shader_cache = Shader.new()
		_backdrop_shader_cache.code = BACKDROP_SHADER_CODE
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = _backdrop_shader_cache
	_bg_mat.set_shader_parameter("ambient_tint", UITheme.ACCENT)
	_bg_mat.set_shader_parameter("ambient_strength", 0.0)
	bg.material = _bg_mat
	add_child(bg)

	# 2. Root vertical layout
	var root_vb: VBoxContainer = VBoxContainer.new()
	root_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_vb.add_theme_constant_override("separation", 0)
	add_child(root_vb)

	# Minimal slim top utility bar
	root_vb.add_child(_build_top_bar())

	# Main workspace area
	var content_margin: MarginContainer = MarginContainer.new()
	content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.add_theme_constant_override("margin_left", 24)
	content_margin.add_theme_constant_override("margin_right", 24)
	content_margin.add_theme_constant_override("margin_top", 14)
	content_margin.add_theme_constant_override("margin_bottom", 10)
	root_vb.add_child(content_margin)

	var body_hb: HBoxContainer = HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 24)
	content_margin.add_child(body_hb)

	# Left column: Top-left angled title plaque + docked compact sidebar
	body_hb.add_child(_build_left_rail())

	# Right main stage: 5-banner stepped pyramid + bottom-center Play CTA
	body_hb.add_child(_build_banner_stage())

	# Subtle bottom divider & quiet footer
	root_vb.add_child(UITheme.make_divider(false, 0.10, UITheme.TEXT_MAIN))
	root_vb.add_child(_build_footer())

	# Full-screen Join LAN & Online modal drawers
	_build_join_overlay()
	_build_online_overlay()

func _build_top_bar() -> Control:
	var bar_panel: PanelContainer = PanelContainer.new()
	bar_panel.custom_minimum_size = Vector2(0.0, 34.0)
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color(0.024, 0.026, 0.032, 0.88)
	s.border_color = Color(0.94, 0.93, 0.90, 0.10)
	s.border_width_bottom = 1
	s.anti_aliasing = false
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	bar_panel.add_theme_stylebox_override("panel", s)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	bar_panel.add_child(hb)

	var brand_dot: ColorRect = ColorRect.new()
	brand_dot.custom_minimum_size = Vector2(6.0, 6.0)
	brand_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_dot.color = UITheme.ACCENT
	hb.add_child(brand_dot)

	var ver_lbl: Label = UITheme.make_label("FPS  //  v1.0", 10, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	ver_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ver_lbl)

	var mode_tag: Label = UITheme.make_label("TACTICAL ARENA", 10, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 2)
	mode_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(mode_tag)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)

	# Clean minimal tactical utility glyphs
	for glyph_kind: String in ["crosshair", "shield", "signal"]:
		var g: MiniGlyph = MiniGlyph.new()
		g.kind = glyph_kind
		g.glyph_color = Color(0.62, 0.65, 0.70, 0.58)
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(g)

	var vdiv: ColorRect = UITheme.make_divider(true, 0.14, UITheme.TEXT_MAIN)
	vdiv.custom_minimum_size = Vector2(1.0, 14.0)
	vdiv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(vdiv)

	hb.add_child(_make_profile_button())
	return bar_panel

func _make_profile_button() -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(118.0, 26.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.tooltip_text = "Open Settings"
	var n: StyleBoxFlat = UITheme.panel_style(Color(0.075, 0.082, 0.098, 0.78), UITheme.BORDER_SUBTLE, 0, 1, 10, 2)
	var h: StyleBoxFlat = UITheme.panel_style(Color(0.118, 0.130, 0.156, 0.96), UITheme.BORDER_STRONG, 0, 1, 10, 2)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", n)
	btn.add_theme_stylebox_override("focus", h)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 7)
	var dot: ColorRect = ColorRect.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.custom_minimum_size = Vector2(5.0, 5.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UITheme.ACCENT_TEAL
	hb.add_child(dot)

	_name_badge = UITheme.make_label(SettingsManager.player_name.to_upper(), 10, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	_name_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_name_badge)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hb)

	btn.text = ""
	btn.add_child(center)
	hb.resized.connect(func() -> void:
		btn.custom_minimum_size = Vector2(maxf(112.0, hb.size.x + 24.0), 26.0)
	)
	btn.custom_minimum_size = Vector2(maxf(112.0, hb.get_combined_minimum_size().x + 24.0), 26.0)
	btn.pressed.connect(_open_settings)
	return btn

func _build_left_rail() -> Control:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(220.0, 0.0)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)

	# Top-left angled tactical title plaque
	var plaque: TitlePlaque = TitlePlaque.new()
	plaque.custom_minimum_size = Vector2(220.0, 82.0)
	var p_margin: MarginContainer = MarginContainer.new()
	p_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_margin.add_theme_constant_override("margin_left", 18)
	p_margin.add_theme_constant_override("margin_right", 14)
	p_margin.add_theme_constant_override("margin_top", 8)
	p_margin.add_theme_constant_override("margin_bottom", 8)
	p_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(p_margin)

	var p_vb: VBoxContainer = VBoxContainer.new()
	p_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vb.add_theme_constant_override("separation", 0)
	p_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_margin.add_child(p_vb)

	var title_lbl: Label = UITheme.make_label("FPS", 40, Color(0.96, 0.95, 0.93), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 4)
	title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_vb.add_child(title_lbl)

	var sub_hb: HBoxContainer = HBoxContainer.new()
	sub_hb.add_theme_constant_override("separation", 6)
	sub_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sub_tick: ColorRect = ColorRect.new()
	sub_tick.custom_minimum_size = Vector2(14.0, 2.0)
	sub_tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub_tick.color = UITheme.ACCENT
	sub_hb.add_child(sub_tick)
	var sub_lbl: Label = UITheme.make_label("SELECT MODE  //  LOBBY", 9, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	sub_hb.add_child(sub_lbl)
	p_vb.add_child(sub_hb)
	col.add_child(plaque)

	# Docked compact sidebar panel
	var sidebar: PanelContainer = PanelContainer.new()
	sidebar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb_style: StyleBoxFlat = UITheme.panel_style(Color(0.045, 0.050, 0.062, 0.90), Color(0.94, 0.93, 0.90, 0.14), 0, 1, 0, 0)
	sidebar.add_theme_stylebox_override("panel", sb_style)
	col.add_child(sidebar)

	var svb: VBoxContainer = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 0)
	sidebar.add_child(svb)

	# Top preview thumbnail area (dynamically tracks hovered/selected mode)
	var prev_wrap: Control = Control.new()
	prev_wrap.custom_minimum_size = Vector2(218.0, 122.0)
	prev_wrap.clip_contents = true
	svb.add_child(prev_wrap)

	if _preview_shader_cache == null:
		_preview_shader_cache = Shader.new()
		_preview_shader_cache.code = PREVIEW_SHADER_CODE
	_preview_mat = ShaderMaterial.new()
	_preview_mat.shader = _preview_shader_cache
	_preview_mat.set_shader_parameter("rect_size", Vector2(218.0, 122.0))
	_preview_mat.set_shader_parameter("accent_color", UITheme.ACCENT)
	_preview_mat.set_shader_parameter("has_tex", 0.0)

	_preview_tex_rect = TextureRect.new()
	_preview_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_preview_tex_rect.material = _preview_mat
	var placeholder_img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
	placeholder_img.fill(Color(0.07, 0.08, 0.10, 1.0))
	_preview_tex_rect.texture = ImageTexture.create_from_image(placeholder_img)
	prev_wrap.add_child(_preview_tex_rect)

	prev_wrap.resized.connect(func() -> void:
		if _preview_mat != null:
			_preview_mat.set_shader_parameter("rect_size", prev_wrap.size)
	)

	# Corner tag badge over preview image
	_preview_tag_panel = PanelContainer.new()
	_preview_tag_panel.position = Vector2(10.0, 10.0)
	_preview_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_tag_lbl = UITheme.make_label("DEFUSE", 9, Color(0.04, 0.05, 0.06), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	_preview_tag_panel.add_child(_preview_tag_lbl)
	prev_wrap.add_child(_preview_tag_panel)

	# Mode accent bar along bottom edge of preview thumbnail
	_preview_accent_bar = ColorRect.new()
	_preview_accent_bar.anchor_left = 0.0
	_preview_accent_bar.anchor_right = 1.0
	_preview_accent_bar.anchor_top = 1.0
	_preview_accent_bar.anchor_bottom = 1.0
	_preview_accent_bar.offset_top = -3.0
	_preview_accent_bar.offset_bottom = 0.0
	_preview_accent_bar.color = UITheme.ACCENT
	prev_wrap.add_child(_preview_accent_bar)

	# Compact mode label + status strip
	var info_pad: MarginContainer = MarginContainer.new()
	info_pad.add_theme_constant_override("margin_left", 14)
	info_pad.add_theme_constant_override("margin_right", 14)
	info_pad.add_theme_constant_override("margin_top", 12)
	info_pad.add_theme_constant_override("margin_bottom", 12)
	svb.add_child(info_pad)

	var info_vb: VBoxContainer = VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 3)
	info_pad.add_child(info_vb)

	_preview_title_lbl = UITheme.make_label("COMPETITIVE", 22, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2)
	info_vb.add_child(_preview_title_lbl)

	_preview_sub_lbl = UITheme.make_label("Bomb Plant & Defuse", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	info_vb.add_child(_preview_sub_lbl)

	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 6)
	_preview_status_dot = ColorRect.new()
	_preview_status_dot.custom_minimum_size = Vector2(5.0, 5.0)
	_preview_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_status_dot.color = UITheme.ACCENT
	status_row.add_child(_preview_status_dot)
	status_row.add_child(UITheme.make_label("READY  ·  LOCAL", 9, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	info_vb.add_child(status_row)

	svb.add_child(UITheme.make_divider(false, 0.12, UITheme.TEXT_MAIN))

	# Compact sidebar action rows
	var online_row: Button = _make_sidebar_row("ONLINE", "globe", UITheme.TEXT_MAIN, UITheme.ACCENT)
	online_row.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		_set_join_panel_visible(false)
		_set_online_panel_visible(not _online_overlay.visible)
	)
	svb.add_child(online_row)
	svb.add_child(UITheme.make_divider(false, 0.08, UITheme.TEXT_MAIN))

	var host_row: Button = _make_sidebar_row("HOST LAN", "host", UITheme.TEXT_MAIN, UITheme.ACCENT_TEAL)
	host_row.pressed.connect(func() -> void:
		_launch_mode(GameEnums.GameModeType.COMPETITIVE)
	)
	svb.add_child(host_row)
	svb.add_child(UITheme.make_divider(false, 0.08, UITheme.TEXT_MAIN))

	var join_row: Button = _make_sidebar_row("JOIN LAN", "join", UITheme.TEXT_MAIN, UITheme.ACCENT_AMBER)
	join_row.pressed.connect(func() -> void:
		AudioManager.play_2d("ui_click", -8.0)
		_set_join_panel_visible(not _join_overlay.visible)
	)
	svb.add_child(join_row)
	svb.add_child(UITheme.make_divider(false, 0.08, UITheme.TEXT_MAIN))

	var set_row: Button = _make_sidebar_row("SETTINGS", "settings", UITheme.TEXT_MAIN, Color(0.94, 0.93, 0.90))
	set_row.pressed.connect(_open_settings)
	svb.add_child(set_row)
	svb.add_child(UITheme.make_divider(false, 0.08, UITheme.TEXT_MAIN))

	var quit_row: Button = _make_sidebar_row("QUIT", "quit", UITheme.TEXT_MUTED, UITheme.ACCENT)
	quit_row.pressed.connect(func() -> void: get_tree().quit())
	svb.add_child(quit_row)

	# Quiet bottom operator strip inside sidebar
	svb.add_child(UITheme.make_divider(false, 0.12, UITheme.TEXT_MAIN))
	var op_pad: MarginContainer = MarginContainer.new()
	op_pad.add_theme_constant_override("margin_left", 14)
	op_pad.add_theme_constant_override("margin_right", 14)
	op_pad.add_theme_constant_override("margin_top", 9)
	op_pad.add_theme_constant_override("margin_bottom", 9)
	svb.add_child(op_pad)

	var op_hb: HBoxContainer = HBoxContainer.new()
	op_hb.add_theme_constant_override("separation", 6)
	op_pad.add_child(op_hb)
	var op_key: Label = UITheme.make_label("OPERATOR", 9, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	op_key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	op_hb.add_child(op_key)
	_sidebar_operator_lbl = UITheme.make_label(SettingsManager.player_name.to_upper(), 10, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	op_hb.add_child(_sidebar_operator_lbl)

	# Flexible vertical spacer below sidebar
	var flex_pad: Control = Control.new()
	flex_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(flex_pad)

	return col

func _make_sidebar_row(label_text: String, glyph_kind: String, idle_col: Color, hover_accent: Color) -> Button:
	var b: Button = Button.new()
	b.custom_minimum_size = Vector2(0.0, 44.0)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.text = ""

	var n: StyleBoxFlat = UITheme.panel_style(Color(0.055, 0.060, 0.074, 0.45), Color(0, 0, 0, 0), 0, 0, 0, 0)
	var h: StyleBoxFlat = StyleBoxFlat.new()
	h.bg_color = Color(hover_accent.r, hover_accent.g, hover_accent.b, 0.12)
	h.border_color = hover_accent
	h.border_width_left = 3
	h.anti_aliasing = false
	var p: StyleBoxFlat = StyleBoxFlat.new()
	p.bg_color = Color(hover_accent.r, hover_accent.g, hover_accent.b, 0.22)
	p.border_color = hover_accent
	p.border_width_left = 3
	p.anti_aliasing = false

	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", h)

	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	b.add_child(margin)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 10)
	margin.add_child(hb)

	var glyph: MiniGlyph = MiniGlyph.new()
	glyph.kind = glyph_kind
	glyph.glyph_color = idle_col.lerp(UITheme.TEXT_DIM, 0.25)
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(glyph)

	var lbl: Label = UITheme.make_label(label_text, 12, idle_col, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(lbl)

	var chev: Label = UITheme.make_label("›", 15, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 0)
	chev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(chev)

	b.mouse_entered.connect(func() -> void:
		AudioManager.play_2d("buy_hover", -20.0, randf_range(0.98, 1.04))
		glyph.set_glyph_color(hover_accent)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		chev.add_theme_color_override("font_color", hover_accent)
	)
	b.mouse_exited.connect(func() -> void:
		glyph.set_glyph_color(idle_col.lerp(UITheme.TEXT_DIM, 0.25))
		lbl.add_theme_color_override("font_color", idle_col)
		chev.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	)
	return b

func _build_banner_stage() -> Control:
	var stage_vb: VBoxContainer = VBoxContainer.new()
	stage_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_vb.add_theme_constant_override("separation", 10)

	# Upper container holding the 5 stepped banners centered vertically/horizontally
	var pyramid_wrap: CenterContainer = CenterContainer.new()
	pyramid_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pyramid_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_vb.add_child(pyramid_wrap)

	var banner_row: HBoxContainer = HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", 14)
	banner_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pyramid_wrap.add_child(banner_row)

	# Dynamically widen banners slightly on large viewports while staying crisp at 1280x720
	pyramid_wrap.resized.connect(func() -> void:
		var avail_w: float = maxf(760.0, pyramid_wrap.size.x - 12.0)
		var gap_total: float = 14.0 * 4.0
		var bw: float = clampf((avail_w - gap_total) / 5.0, 148.0, 212.0)
		for b: ModeBanner in _banners:
			b.custom_minimum_size = Vector2(bw, b.banner_height)
	)

	_banners.clear()
	for i: int in range(BANNER_CONFIGS.size()):
		var cfg: Dictionary = BANNER_CONFIGS[i]
		var slot: VBoxContainer = VBoxContainer.new()
		slot.add_theme_constant_override("separation", 0)
		slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

		# Stepped top offset creates the symmetrical arch/pyramid silhouette
		var top_pad: Control = Control.new()
		top_pad.custom_minimum_size = Vector2(0.0, float(cfg.get("top_offset", 0.0)))
		top_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(top_pad)

		var banner: ModeBanner = ModeBanner.new()
		banner.configure(cfg)
		banner.custom_minimum_size = Vector2(174.0, float(cfg.get("height", 440.0)))
		var idx: int = i
		banner.banner_hovered.connect(func(_b: ModeBanner) -> void:
			_hovered_mode_idx = idx
			_set_active_mode_preview(idx, true)
		)
		banner.banner_unhovered.connect(func(_b: ModeBanner) -> void:
			if _hovered_mode_idx == idx:
				_hovered_mode_idx = -1
				_set_active_mode_preview(_active_mode_idx, false)
		)
		banner.banner_selected.connect(func(_b: ModeBanner) -> void:
			_active_mode_idx = idx
			_update_selection_markers()
			_set_active_mode_preview(idx, true)
			var mode_id: int = int(cfg.get("mode_id", GameEnums.GameModeType.COMPETITIVE))
			if AudioManager != null:
				AudioManager.play_mode_music(mode_id, 0.55)
			_launch_mode(mode_id)
		)
		slot.add_child(banner)
		banner_row.add_child(slot)
		_banners.append(banner)

	_update_selection_markers()

	# Bottom-center flat tactical PLAY CTA button
	var cta_row: HBoxContainer = HBoxContainer.new()
	cta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_vb.add_child(cta_row)

	_cta_button = Button.new()
	_cta_button.custom_minimum_size = Vector2(280.0, 44.0)
	_cta_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UITheme.apply_font(_cta_button, UITheme.FontRole.DISPLAY, 20, 3)
	_cta_button.add_theme_color_override("font_color", Color.WHITE)
	_cta_button.add_theme_color_override("font_hover_color", Color.WHITE)
	_cta_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	_cta_button.mouse_entered.connect(func() -> void:
		AudioManager.play_2d("buy_hover", -20.0, randf_range(0.98, 1.04))
	)
	_cta_button.pressed.connect(func() -> void:
		var target_cfg: Dictionary = BANNER_CONFIGS[_active_mode_idx]
		_launch_mode(int(target_cfg.get("mode_id", GameEnums.GameModeType.COMPETITIVE)))
	)
	cta_row.add_child(_cta_button)

	return stage_vb

func _update_selection_markers() -> void:
	for i: int in range(_banners.size()):
		_banners[i].set_selected(i == _active_mode_idx)

func _set_active_mode_preview(idx: int, is_hover_focus: bool) -> void:
	if idx < 0 or idx >= BANNER_CONFIGS.size():
		return
	var cfg: Dictionary = BANNER_CONFIGS[idx]
	var accent: Color = cfg.get("accent", UITheme.ACCENT) as Color
	var title_str: String = str(cfg.get("title", "COMPETITIVE"))
	var tag_str: String = str(cfg.get("tag", ""))
	var sub_str: String = str(cfg.get("subtitle", ""))
	if is_hover_focus and AudioManager != null:
		AudioManager.play_mode_music(int(cfg.get("mode_id", GameEnums.GameModeType.COMPETITIVE)), 0.55)

	# Update sidebar preview thumbnail
	var tex: Texture2D = null
	if idx < _banners.size():
		tex = _banners[idx].get_texture()
	else:
		tex = ModeBanner.load_banner_texture(str(cfg.get("image_path", "")))

	if _preview_tex_rect != null and _preview_mat != null:
		_preview_mat.set_shader_parameter("accent_color", accent)
		if tex != null:
			_preview_tex_rect.texture = tex
			_preview_mat.set_shader_parameter("tex_size", Vector2(tex.get_width(), tex.get_height()))
			_preview_mat.set_shader_parameter("has_tex", 1.0)
		else:
			_preview_mat.set_shader_parameter("has_tex", 0.0)

	if _preview_accent_bar != null:
		_preview_accent_bar.color = accent
	if _preview_status_dot != null:
		_preview_status_dot.color = accent
	if _preview_title_lbl != null:
		_preview_title_lbl.text = title_str
	if _preview_sub_lbl != null:
		_preview_sub_lbl.text = sub_str
	if _preview_tag_panel != null and _preview_tag_lbl != null:
		if _preview_tag_style == null:
			_preview_tag_style = UITheme.panel_style(accent, accent.lightened(0.24), 0, 1, 7, 2)
			_preview_tag_panel.add_theme_stylebox_override("panel", _preview_tag_style)
		else:
			_preview_tag_style.bg_color = accent
			_preview_tag_style.border_color = accent.lightened(0.24)
		_preview_tag_lbl.text = tag_str

	# Update bottom-center PLAY CTA button styling
	if _cta_button != null:
		_cta_button.text = "PLAY  %s" % title_str
		if _cta_normal_style == null:
			_cta_normal_style = StyleBoxFlat.new()
			_cta_normal_style.border_width_top = 2
			_cta_normal_style.anti_aliasing = false
			_cta_hover_style = StyleBoxFlat.new()
			_cta_hover_style.border_color = Color(1.0, 1.0, 1.0, 0.72)
			_cta_hover_style.border_width_top = 2
			_cta_hover_style.anti_aliasing = false
			_cta_pressed_style = StyleBoxFlat.new()
			_cta_pressed_style.border_width_top = 2
			_cta_pressed_style.anti_aliasing = false
			_cta_button.add_theme_stylebox_override("normal", _cta_normal_style)
			_cta_button.add_theme_stylebox_override("hover", _cta_hover_style)
			_cta_button.add_theme_stylebox_override("pressed", _cta_pressed_style)
			_cta_button.add_theme_stylebox_override("focus", _cta_hover_style)
		_cta_normal_style.bg_color = accent
		_cta_normal_style.border_color = accent.lightened(0.25)
		_cta_hover_style.bg_color = accent.lightened(0.12)
		_cta_pressed_style.bg_color = accent.darkened(0.18)
		_cta_pressed_style.border_color = accent

	# Smoothly pulse backdrop ambient glow toward the hovered banner color
	if _bg_mat != null:
		_bg_mat.set_shader_parameter("ambient_tint", accent)
		if _bg_tint_tween != null and _bg_tint_tween.is_valid():
			_bg_tint_tween.kill()
		var target_str: float = 0.85 if is_hover_focus else 0.0
		var cur_str: float = float(_bg_mat.get_shader_parameter("ambient_strength"))
		_bg_tint_tween = create_tween()
		_bg_tint_tween.set_trans(Tween.TRANS_CUBIC)
		_bg_tint_tween.set_ease(Tween.EASE_OUT)
		_bg_tint_tween.tween_method(func(v: float) -> void:
			_bg_mat.set_shader_parameter("ambient_strength", v)
		, cur_str, target_str, 0.22)

func _build_footer() -> Control:
	var pad: MarginContainer = MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 7)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 20)
	pad.add_child(footer)

	_status_lbl = UITheme.make_label("LOCAL %s  ·  UDP %d" % [NetworkManager.get_local_ip(), GameEnums.DEFAULT_PORT], 10, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 2)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_status_lbl)

	var hints_lbl: Label = UITheme.make_label("B  ARMORY     ·     R  RELOAD     ·     F3  NET STATS", 10, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI, 2)
	hints_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(hints_lbl)
	return pad

func _build_join_overlay() -> void:
	_join_overlay = Control.new()
	_join_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_join_overlay.visible = false
	add_child(_join_overlay)

	# Darkened click-outside scrim
	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.015, 0.018, 0.024, 0.72)
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_set_join_panel_visible(false)
	)
	_join_overlay.add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_join_overlay.add_child(center)

	_join_panel = PanelContainer.new()
	_join_panel.custom_minimum_size = Vector2(540.0, 410.0)
	_join_panel.add_theme_stylebox_override("panel", UITheme.accent_panel_style(UITheme.BG_PANEL, UITheme.BORDER, UITheme.ACCENT, 0, 2, 24, 20))
	center.add_child(_join_panel)

	var jvb: VBoxContainer = VBoxContainer.new()
	jvb.add_theme_constant_override("separation", 14)
	_join_panel.add_child(jvb)

	var jhdr: HBoxContainer = HBoxContainer.new()
	var jtitle_vb: VBoxContainer = VBoxContainer.new()
	jtitle_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jtitle_vb.add_theme_constant_override("separation", 2)
	jtitle_vb.add_child(UITheme.make_label("JOIN LAN", 24, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2))
	jtitle_vb.add_child(UITheme.make_label("Connect by IP address or pick a local session.", 12, UITheme.TEXT_MUTED))
	jhdr.add_child(jtitle_vb)
	var jclose: Button = UITheme.make_button("×", false, 30, UITheme.FontRole.UI_BOLD, 0)
	UITheme.apply_font(jclose, UITheme.FontRole.UI_BOLD, 18, 0)
	jclose.custom_minimum_size = Vector2(32.0, 30.0)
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
	_port_edit.custom_minimum_size = Vector2(78.0, 0.0)
	manual.add_child(_port_edit)
	var conn_b: Button = UITheme.make_button("CONNECT", true, 36)
	conn_b.custom_minimum_size = Vector2(104.0, 36.0)
	conn_b.pressed.connect(func() -> void:
		var ip: String = _ip_edit.text.strip_edges()
		var port: int = int(_port_edit.text.strip_edges())
		if ip.count(":") == 1:
			port = ip.get_slice(":", 1).strip_edges().to_int()
			ip = ip.get_slice(":", 0).strip_edges()
		elif _port_edit.text.strip_edges().is_empty():
			port = GameEnums.DEFAULT_PORT
		if ip.is_empty() or port < 1 or port > 65535:
			if _status_lbl != null:
				_status_lbl.text = "Enter a valid host address and port (1–65535)."
			return
		if _status_lbl != null:
			_status_lbl.text = "Connecting to %s:%d..." % [ip, port]
		NetworkManager.join_game(ip, port)
	)
	manual.add_child(conn_b)
	jvb.add_child(manual)

	jvb.add_child(UITheme.make_divider(false, 0.12, UITheme.TEXT_MAIN))

	var scan_row: HBoxContainer = HBoxContainer.new()
	var slbl: Label = UITheme.make_label("DISCOVERED SESSIONS", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scan_row.add_child(slbl)
	var refresh_b: Button = UITheme.make_button("REFRESH", false, 28)
	refresh_b.custom_minimum_size = Vector2(88.0, 28.0)
	refresh_b.pressed.connect(func() -> void: NetworkManager.send_lan_probe())
	scan_row.add_child(refresh_b)
	jvb.add_child(scan_row)

	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	jvb.add_child(sc)
	_server_list = VBoxContainer.new()
	_server_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_server_list.add_theme_constant_override("separation", 0)
	sc.add_child(_server_list)
	_server_list.add_child(UITheme.make_label("Scanning local network (UDP %d)..." % GameEnums.DISCOVERY_PORT, 12, UITheme.TEXT_DIM))

func _set_join_panel_visible(show_panel: bool) -> void:
	if _join_overlay != null:
		_join_overlay.visible = show_panel
	if show_panel:
		_set_online_panel_visible(false)
		NetworkManager.start_lan_scan()
	else:
		NetworkManager.stop_lan_scan()

func _set_online_panel_visible(show_panel: bool) -> void:
	if _online_overlay != null:
		_online_overlay.visible = show_panel
	if show_panel:
		if _online_registry_edit != null:
			_online_registry_edit.text = SettingsManager.online_registry_url
		if _online_host_name_edit != null and _online_host_name_edit.text.is_empty():
			_online_host_name_edit.text = "%s's Lobby" % SettingsManager.player_name
		_select_online_tab(0)
		if NetworkManager.online_service != null and NetworkManager.online_service.has_registry_url():
			NetworkManager.refresh_online_rooms()

func _select_online_tab(idx: int) -> void:
	for i: int in range(_online_tab_views.size()):
		_online_tab_views[i].visible = (i == idx)
	for i: int in range(_online_tab_buttons.size()):
		var b: Button = _online_tab_buttons[i]
		var active: bool = (i == idx)
		var st: StyleBoxFlat = UITheme.panel_style(
			Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.20) if active else Color(0.067, 0.078, 0.098, 0.70),
			UITheme.ACCENT if active else UITheme.BORDER_SUBTLE,
			0, 1, 10, 6
		)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st)
		b.add_theme_color_override("font_color", Color.WHITE if active else UITheme.TEXT_MUTED)
	if idx == 1 and NetworkManager.online_service != null and NetworkManager.online_service.has_registry_url():
		NetworkManager.refresh_online_rooms()

func _persist_registry_url_from_ui() -> void:
	if _online_registry_edit == null:
		return
	var cleaned: String = OnlineServiceScript.normalize_registry_url(_online_registry_edit.text)
	SettingsManager.online_registry_url = cleaned
	SettingsManager.save_settings()
	if NetworkManager.online_service != null:
		NetworkManager.online_service.registry_url_override = ""

func _build_online_overlay() -> void:
	_online_overlay = Control.new()
	_online_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_online_overlay.visible = false
	add_child(_online_overlay)

	var scrim: ColorRect = ColorRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.015, 0.018, 0.024, 0.76)
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_set_online_panel_visible(false)
	)
	_online_overlay.add_child(scrim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_online_overlay.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(620.0, 470.0)
	panel.add_theme_stylebox_override("panel", UITheme.accent_panel_style(UITheme.BG_PANEL, UITheme.BORDER, UITheme.ACCENT_TEAL, 0, 2, 24, 20))
	center.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	title_vb.add_child(UITheme.make_label("ONLINE MULTIPLAYER", 24, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2))
	title_vb.add_child(UITheme.make_label("Free-tier cloud directory, 6-char join codes & zero-port-forward relay.", 12, UITheme.TEXT_MUTED))
	hdr.add_child(title_vb)
	var close_b: Button = UITheme.make_button("×", false, 30, UITheme.FontRole.UI_BOLD, 0)
	UITheme.apply_font(close_b, UITheme.FontRole.UI_BOLD, 18, 0)
	close_b.custom_minimum_size = Vector2(32.0, 30.0)
	close_b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_b.pressed.connect(func() -> void: _set_online_panel_visible(false))
	hdr.add_child(close_b)
	vb.add_child(hdr)

	# Shared Registry URL bar
	var reg_row: HBoxContainer = HBoxContainer.new()
	reg_row.add_theme_constant_override("separation", 8)
	var reg_lbl: Label = UITheme.make_label("REGISTRY", 10, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	reg_lbl.custom_minimum_size = Vector2(72.0, 0.0)
	reg_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reg_row.add_child(reg_lbl)
	_online_registry_edit = LineEdit.new()
	_online_registry_edit.text = SettingsManager.online_registry_url
	_online_registry_edit.placeholder_text = "https://fps-online-lobby.<subdomain>.workers.dev"
	_online_registry_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_registry_edit.text_submitted.connect(func(_t: String) -> void:
		_persist_registry_url_from_ui()
		if _online_status_lbl != null:
			_online_status_lbl.text = "Saved registry URL."
	)
	reg_row.add_child(_online_registry_edit)
	var save_reg_b: Button = UITheme.make_button("SAVE", false, 32)
	save_reg_b.custom_minimum_size = Vector2(68.0, 32.0)
	save_reg_b.pressed.connect(func() -> void:
		_persist_registry_url_from_ui()
		if _online_status_lbl != null:
			_online_status_lbl.text = "Saved registry URL." if not SettingsManager.online_registry_url.is_empty() else "Cleared registry URL."
	)
	reg_row.add_child(save_reg_b)
	vb.add_child(reg_row)

	# Tab selector
	var tabs_row: HBoxContainer = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	_online_tab_buttons.clear()
	_online_tab_views.clear()
	var tab_names: Array[String] = ["JOIN BY CODE", "SERVER BROWSER", "HOST ONLINE"]
	for i: int in range(tab_names.size()):
		var tb: Button = Button.new()
		tb.text = tab_names[i]
		tb.custom_minimum_size = Vector2(0.0, 34.0)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		UITheme.apply_font(tb, UITheme.FontRole.UI_BOLD, 11, 2)
		var idx: int = i
		tb.pressed.connect(func() -> void: _select_online_tab(idx))
		tabs_row.add_child(tb)
		_online_tab_buttons.append(tb)
	vb.add_child(tabs_row)

	var views_wrap: Control = Control.new()
	views_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(views_wrap)

	# Tab 0: JOIN BY CODE
	var join_code_vb: VBoxContainer = VBoxContainer.new()
	join_code_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	join_code_vb.add_theme_constant_override("separation", 12)
	views_wrap.add_child(join_code_vb)
	_online_tab_views.append(join_code_vb)

	join_code_vb.add_child(UITheme.make_label("Enter a 6-character room code shared by your friend or dedicated server.", 12, UITheme.TEXT_MUTED))
	var code_row: HBoxContainer = HBoxContainer.new()
	code_row.add_theme_constant_override("separation", 8)
	_online_code_edit = LineEdit.new()
	_online_code_edit.placeholder_text = "e.g. K7M9QX"
	_online_code_edit.max_length = 8
	_online_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_code_edit.text_changed.connect(func(new_text: String) -> void:
		var up: String = new_text.to_upper()
		if up != new_text:
			var caret: int = _online_code_edit.caret_column
			_online_code_edit.text = up
			_online_code_edit.caret_column = caret
	)
	_online_code_edit.text_submitted.connect(func(_t: String) -> void: _on_join_code_pressed())
	code_row.add_child(_online_code_edit)
	var join_code_b: Button = UITheme.make_button("JOIN ROOM", true, 38)
	join_code_b.custom_minimum_size = Vector2(128.0, 38.0)
	join_code_b.pressed.connect(_on_join_code_pressed)
	code_row.add_child(join_code_b)
	join_code_vb.add_child(code_row)

	var hint_lbl: Label = UITheme.make_label("Works across the internet — Cloud Relay rooms require zero port forwarding or VPNs.\nDirect ENet & WebSocket dedicated servers are supported automatically.", 11, UITheme.TEXT_DIM)
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	join_code_vb.add_child(hint_lbl)

	# Tab 1: SERVER BROWSER
	var browser_vb: VBoxContainer = VBoxContainer.new()
	browser_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	browser_vb.add_theme_constant_override("separation", 10)
	views_wrap.add_child(browser_vb)
	_online_tab_views.append(browser_vb)

	var br_hdr: HBoxContainer = HBoxContainer.new()
	var br_lbl: Label = UITheme.make_label("PUBLIC SESSIONS", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	br_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br_hdr.add_child(br_lbl)
	var refresh_online_b: Button = UITheme.make_button("REFRESH", false, 28)
	refresh_online_b.custom_minimum_size = Vector2(92.0, 28.0)
	refresh_online_b.pressed.connect(func() -> void:
		_persist_registry_url_from_ui()
		if _online_status_lbl != null:
			_online_status_lbl.text = "Fetching online sessions..."
		NetworkManager.refresh_online_rooms()
	)
	br_hdr.add_child(refresh_online_b)
	browser_vb.add_child(br_hdr)

	var br_scroll: ScrollContainer = ScrollContainer.new()
	br_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser_vb.add_child(br_scroll)
	_online_server_list = VBoxContainer.new()
	_online_server_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_online_server_list.add_theme_constant_override("separation", 0)
	br_scroll.add_child(_online_server_list)
	_online_server_list.add_child(UITheme.make_label("Enter a Registry URL above and press REFRESH to list online rooms.", 12, UITheme.TEXT_DIM))

	# Tab 2: HOST ONLINE
	var host_vb: VBoxContainer = VBoxContainer.new()
	host_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	host_vb.add_theme_constant_override("separation", 10)
	views_wrap.add_child(host_vb)
	_online_tab_views.append(host_vb)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	var n_lbl: Label = UITheme.make_label("Lobby Name", 12, UITheme.TEXT_MUTED)
	n_lbl.custom_minimum_size = Vector2(116.0, 0.0)
	name_row.add_child(n_lbl)
	_online_host_name_edit = LineEdit.new()
	_online_host_name_edit.text = "%s's Lobby" % SettingsManager.player_name
	_online_host_name_edit.max_length = 40
	_online_host_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_online_host_name_edit)
	host_vb.add_child(name_row)

	var tr_row: HBoxContainer = HBoxContainer.new()
	tr_row.add_theme_constant_override("separation", 10)
	var tr_lbl: Label = UITheme.make_label("Connection", 12, UITheme.TEXT_MUTED)
	tr_lbl.custom_minimum_size = Vector2(116.0, 0.0)
	tr_row.add_child(tr_lbl)
	_online_transport_opt = OptionButton.new()
	_online_transport_opt.add_item("Cloud Relay (Zero Port Forward — Free Tier)", NetworkManager.TransportMode.RELAY)
	if not OS.has_feature("web"):
		_online_transport_opt.add_item("Direct ENet + UPnP (Lowest Latency)", NetworkManager.TransportMode.ENET)
	_online_transport_opt.select(0 if (SettingsManager.online_prefer_relay or OS.has_feature("web")) else 1)
	_online_transport_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_row.add_child(_online_transport_opt)
	host_vb.add_child(tr_row)

	_online_public_cb = CheckBox.new()
	_online_public_cb.text = "List publicly in Online Server Browser (uncheck for Code-Only private lobby)"
	_online_public_cb.button_pressed = true
	host_vb.add_child(_online_public_cb)

	var host_online_b: Button = UITheme.make_button("CREATE ONLINE LOBBY", true, 40)
	host_online_b.pressed.connect(_on_host_online_pressed)
	host_vb.add_child(host_online_b)

	vb.add_child(UITheme.make_divider(false, 0.12, UITheme.TEXT_MAIN))
	_online_status_lbl = UITheme.make_label("Deploy cloud/lobby-worker/ (free tier) or enter an existing Registry URL.", 11, UITheme.TEXT_DIM)
	_online_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_online_status_lbl)

func _on_join_code_pressed() -> void:
	_persist_registry_url_from_ui()
	var code: String = OnlineServiceScript.normalize_room_code(_online_code_edit.text)
	if not OnlineServiceScript.is_valid_room_code(code):
		if _online_status_lbl != null:
			_online_status_lbl.text = "Enter a valid 6-character room code (e.g. K7M9QX)."
		return
	_waiting_for_online_host = false
	if _online_status_lbl != null:
		_online_status_lbl.text = "Looking up room %s..." % code
	NetworkManager.join_by_code(code)

func _on_host_online_pressed() -> void:
	_persist_registry_url_from_ui()
	if NetworkManager.online_service == null or not NetworkManager.online_service.has_registry_url():
		if _online_status_lbl != null:
			_online_status_lbl.text = "Enter your Cloudflare Worker Registry URL above first."
		return
	var selected_id: int = _online_transport_opt.get_selected_id()
	SettingsManager.online_prefer_relay = (selected_id == NetworkManager.TransportMode.RELAY)
	SettingsManager.save_settings()
	GameState.apply_mode_defaults(GameEnums.GameModeType.COMPETITIVE)
	var lobby_name: String = _online_host_name_edit.text.strip_edges()
	var is_pub: bool = _online_public_cb.button_pressed
	_waiting_for_online_host = true
	var err: Error = NetworkManager.host_online_game(selected_id, GameEnums.DEFAULT_PORT, 10, is_pub, false, lobby_name)
	if err != OK:
		_waiting_for_online_host = false
		return
	if selected_id == NetworkManager.TransportMode.ENET:
		_waiting_for_online_host = false
		GameState.go_to_scene("res://scenes/lobby.tscn")

func _on_online_room_ready(code: String, _room: Dictionary) -> void:
	if _waiting_for_online_host:
		_waiting_for_online_host = false
		if _is_dedicated_boot:
			_is_dedicated_boot = false
			print("FPS Online Dedicated Server ready (code=%s)" % code)
		GameState.go_to_scene("res://scenes/lobby.tscn")

func _on_online_status_changed(status_text: String) -> void:
	if _online_status_lbl != null and not status_text.is_empty():
		_online_status_lbl.text = status_text
	if _status_lbl != null and not status_text.is_empty():
		_status_lbl.text = status_text

func _on_online_rooms_updated(rooms: Array, error_msg: String) -> void:
	if _online_server_list == null:
		return
	for c: Node in _online_server_list.get_children():
		c.queue_free()
	if not error_msg.is_empty():
		if _online_status_lbl != null:
			_online_status_lbl.text = error_msg
		_online_server_list.add_child(UITheme.make_label(error_msg, 12, UITheme.ACCENT))
		return
	if rooms.is_empty():
		if _online_status_lbl != null:
			_online_status_lbl.text = "No public online rooms right now."
		_online_server_list.add_child(UITheme.make_label("No active online rooms. Host one in the HOST ONLINE tab!", 12, UITheme.TEXT_DIM))
		return
	if _online_status_lbl != null:
		_online_status_lbl.text = "%d online session(s) found." % rooms.size()
	for i: int in range(rooms.size()):
		if not (rooms[i] is Dictionary):
			continue
		var r: Dictionary = rooms[i] as Dictionary
		var row_wrap: VBoxContainer = VBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 0)
		var row_pad: MarginContainer = MarginContainer.new()
		row_pad.add_theme_constant_override("margin_top", 8)
		row_pad.add_theme_constant_override("margin_bottom", 8)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info_vb: VBoxContainer = VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 1)
		var sname: String = str(r.get("name", "Online Server"))
		var code: String = str(r.get("code", ""))
		var map_id: String = str(r.get("map", "ascent")).to_upper()
		var tr_str: String = str(r.get("transport", "enet")).to_upper()
		info_vb.add_child(UITheme.make_label(sname, 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))
		info_vb.add_child(UITheme.make_label("CODE %s  ·  %s  ·  %s" % [code, map_id, tr_str], 10, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1))
		row.add_child(info_vb)
		var tr_col: Color = UITheme.ACCENT_TEAL if tr_str == "RELAY" else (UITheme.ACCENT_AMBER if tr_str == "WS" else UITheme.ACCENT_BLUE)
		var tr_badge: Label = UITheme.make_label(tr_str, 10, tr_col, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		tr_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tr_badge)
		var pcount: Label = UITheme.make_label("%d/%d" % [int(r.get("players", 0)), int(r.get("max_players", 4))], 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD)
		pcount.custom_minimum_size = Vector2(38.0, 0.0)
		pcount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pcount)
		var jb: Button = UITheme.make_button("JOIN", true, 28)
		jb.custom_minimum_size = Vector2(64.0, 28.0)
		jb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var room_copy: Dictionary = r.duplicate(true)
		jb.pressed.connect(func() -> void:
			_waiting_for_online_host = false
			NetworkManager.join_online_room(room_copy)
		)
		row.add_child(jb)
		row_pad.add_child(row)
		row_wrap.add_child(row_pad)
		if i < rooms.size() - 1:
			row_wrap.add_child(UITheme.make_divider(false, 0.10, UITheme.TEXT_MAIN))
		_online_server_list.add_child(row_wrap)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not _settings_open:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			if _online_overlay != null and _online_overlay.visible:
				_set_online_panel_visible(false)
			elif _join_overlay != null and _join_overlay.visible:
				_set_join_panel_visible(false)

func _on_servers_found(servers: Array) -> void:
	if _server_list == null:
		return
	for c: Node in _server_list.get_children():
		c.queue_free()
	if servers.is_empty():
		_server_list.add_child(UITheme.make_label("No LAN sessions found. Host one or connect by IP.", 12, UITheme.TEXT_DIM))
		return
	for i: int in range(servers.size()):
		var s: Dictionary = servers[i] as Dictionary
		var row_wrap: VBoxContainer = VBoxContainer.new()
		row_wrap.add_theme_constant_override("separation", 0)

		var row_pad: MarginContainer = MarginContainer.new()
		row_pad.add_theme_constant_override("margin_top", 8)
		row_pad.add_theme_constant_override("margin_bottom", 8)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var info_vb: VBoxContainer = VBoxContainer.new()
		info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vb.add_theme_constant_override("separation", 1)
		var sname: String = str(s.get("name", "Server"))
		var ip: String = str(s.get("ip", "127.0.0.1"))
		var port: int = int(s.get("port", GameEnums.DEFAULT_PORT))
		info_vb.add_child(UITheme.make_label(sname, 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))
		info_vb.add_child(UITheme.make_label("%s:%d" % [ip, port], 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI))
		row.add_child(info_vb)

		var mode_lbl: Label = UITheme.make_label(GameEnums.mode_name(int(s.get("mode", 0))).to_upper(), 10, UITheme.ACCENT_BLUE, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		mode_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mode_lbl)

		var pcount: Label = UITheme.make_label("%d/%d" % [int(s.get("players", 0)), int(s.get("max_players", 4))], 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD)
		pcount.custom_minimum_size = Vector2(40.0, 0.0)
		pcount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pcount)

		var jb: Button = UITheme.make_button("JOIN", true, 28)
		jb.custom_minimum_size = Vector2(68.0, 28.0)
		jb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		jb.pressed.connect(func() -> void: NetworkManager.join_game(ip, port))
		row.add_child(jb)
		row_pad.add_child(row)
		row_wrap.add_child(row_pad)
		if i < servers.size() - 1:
			row_wrap.add_child(UITheme.make_divider(false, 0.10, UITheme.TEXT_MAIN))
		_server_list.add_child(row_wrap)

func _on_connected() -> void:
	NetworkManager.stop_lan_scan()
	GameState.go_to_scene("res://scenes/lobby.tscn")

func _on_conn_failed(reason: String) -> void:
	_waiting_for_online_host = false
	if _is_dedicated_boot:
		_is_dedicated_boot = false
		push_error("Online dedicated server failed to start: %s" % reason)
		get_tree().quit(1)
		return
	if _join_overlay != null and _join_overlay.visible:
		NetworkManager.start_lan_scan()
	if _online_status_lbl != null:
		_online_status_lbl.text = reason
	if _status_lbl != null:
		_status_lbl.text = reason

func _open_settings() -> void:
	if _settings_open:
		return
	_settings_open = true
	var sm: SettingsMenu = SettingsMenu.new()
	sm.closed.connect(func() -> void: _settings_open = false)
	add_child(sm)
