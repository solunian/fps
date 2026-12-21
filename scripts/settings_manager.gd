extends Node

signal settings_changed
signal graphics_quality_changed(quality: int)

const SETTINGS_PATH: String = "user://settings.cfg"

const LOCKED_HORIZONTAL_FOV: float = 103.0
const REFERENCE_ASPECT_RATIO: float = 16.0 / 9.0

const VALORANT_YAW_DEG: float = 0.07
const VALORANT_SENS_MIN: float = 0.01
const VALORANT_SENS_MAX: float = 10.0
const VALORANT_SENS_STEP: float = 0.001
const VALORANT_SENS_DEFAULT: float = 0.4
const SENSITIVITY_SCALE_VERSION: int = 2

# Controls & Camera
var mouse_sensitivity: float = VALORANT_SENS_DEFAULT
var ads_sensitivity_multiplier: float = 0.65
var fov: float = LOCKED_HORIZONTAL_FOV
var player_name: String = "Player"

# Valorant-style Crosshair & Error Settings
var crosshair_color: Color = Color(0.0, 1.0, 0.72, 1.0)
var crosshair_inner_opacity: float = 0.95
var crosshair_size: float = 6.0
var crosshair_thickness: float = 2.0
var crosshair_gap: float = 3.0
var crosshair_outline: bool = true
var crosshair_outline_opacity: float = 0.65
var crosshair_center_dot: bool = false
var crosshair_center_dot_size: float = 2.0
var crosshair_dynamic: bool = true
var crosshair_movement_error: bool = true
var crosshair_firing_error: bool = true
var crosshair_movement_error_mult: float = 1.0
var crosshair_firing_error_mult: float = 1.0

# Audio
var master_volume: float = 0.8
var sfx_volume: float = 0.85
var music_volume: float = 0.65

# Video
var resolution: Vector2i = Vector2i(1280, 720)
var fullscreen: bool = true
var vsync: bool = true
var max_fps: int = 120
var graphics_quality: int = 1 # 0=Low, 1=Medium, 2=High

# Gameplay
var enemy_highlight_color: String = "red" # "red", "purple", "yellow"
var minimap_rotate: bool = false
var minimap_size: float = 1.0
var show_fps_counter: bool = false
var minimal_hud: bool = false
var auto_equip_best_weapon: bool = true
var aimbot_enabled: bool = false

# Audio QoL
var mute_when_unfocused: bool = false

const ENEMY_HIGHLIGHT_OPTIONS: Array[Dictionary] = [
	{"id": "red", "name": "Red", "color": Color(1.0, 0.24, 0.24, 1.0)},
	{"id": "purple", "name": "Purple", "color": Color(0.74, 0.30, 1.0, 1.0)},
	{"id": "yellow", "name": "Yellow", "color": Color(1.0, 0.88, 0.18, 1.0)},
]

# Network / Diagnostics
var show_net_stats: bool = false
var online_registry_url: String = ""
var online_prefer_relay: bool = true

# Keybinds (action_name -> encoded binding: int physical_keycode (legacy), "key:<code>", "mouse:<btn>", or "none")
var keybinds: Dictionary = {}

const REBINDABLE_ACTIONS: Array[String] = [
	# Movement
	"move_forward",
	"move_back",
	"move_left",
	"move_right",
	"jump",
	"walk",
	"crouch",
	# Combat
	"fire",
	"alt_fire",
	"reload",
	"interact",
	"drop_weapon",
	# Weapons
	"slot_primary",
	"slot_secondary",
	"slot_melee",
	"slot_objective",
	"next_weapon",
	"prev_weapon",
	# Abilities
	"utility_smoke",
	"utility_flash",
	"utility_molly",
	"utility_heal",
	# Communication & UI
	"ping",
	"buy_menu",
	"scoreboard",
	"toggle_netstats",
	"toggle_aimbot",
]

const KEYBIND_CATEGORIES: Array[Dictionary] = [
	{
		"title": "Movement",
		"actions": ["move_forward", "move_back", "move_left", "move_right", "jump", "walk", "crouch"],
	},
	{
		"title": "Combat",
		"actions": ["fire", "alt_fire", "reload", "interact", "drop_weapon"],
	},
	{
		"title": "Weapons",
		"actions": ["slot_primary", "slot_secondary", "slot_melee", "slot_objective", "next_weapon", "prev_weapon"],
	},
	{
		"title": "Abilities",
		"actions": ["utility_smoke", "utility_flash", "utility_molly", "utility_heal"],
	},
	{
		"title": "Communication & Interface",
		"actions": ["ping", "buy_menu", "scoreboard", "toggle_netstats", "toggle_aimbot"],
	},
]

const ACTION_DISPLAY_NAMES: Dictionary = {
	"move_forward": "Move Forward",
	"move_back": "Move Backward",
	"move_left": "Move Left",
	"move_right": "Move Right",
	"jump": "Jump",
	"walk": "Walk (Slow)",
	"crouch": "Crouch",
	"fire": "Fire / Primary Use",
	"alt_fire": "Alt Fire / ADS",
	"reload": "Reload",
	"interact": "Interact / Pickup / Plant",
	"drop_weapon": "Drop Weapon",
	"slot_primary": "Primary Weapon",
	"slot_secondary": "Sidearm",
	"slot_melee": "Melee Knife",
	"slot_objective": "Equip Spike / Bomb",
	"next_weapon": "Next Weapon",
	"prev_weapon": "Previous Weapon",
	"utility_smoke": "Ability 1 — Sky Smoke",
	"utility_flash": "Ability 2 — Curveball Flash",
	"utility_molly": "Ability 3 — Hot Hands",
	"utility_heal": "Ultimate — Healing Orb",
	"ping": "Tactical Ping",
	"buy_menu": "Buy Menu",
	"scoreboard": "Scoreboard",
	"toggle_netstats": "Toggle Net Stats",
	"toggle_aimbot": "Toggle Aimbot",
}

var _default_keybinds: Dictionary = {}
var _last_shadow_atlas_size: int = -1
var _last_graphics_quality: int = -1
var _fullscreen_guard_queued: bool = false
var _window_focused: bool = true

func _ready() -> void:
	_capture_default_keybinds()
	load_settings()
	apply_all(_is_desktop_display())
	if _is_desktop_display():
		var win: Window = get_window()
		if win != null and not win.focus_entered.is_connected(_queue_fullscreen_guard):
			win.focus_entered.connect(_queue_fullscreen_guard)

func _is_desktop_display() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.has_feature("web")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED:
		_window_focused = true
		apply_audio()
		_queue_fullscreen_guard()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
		apply_audio()

func _queue_fullscreen_guard() -> void:
	if not _is_desktop_display() or not fullscreen or _fullscreen_guard_queued:
		return
	_fullscreen_guard_queued = true
	call_deferred("_ensure_fullscreen_if_enabled")

func _ensure_fullscreen_if_enabled() -> void:
	_fullscreen_guard_queued = false
	if not _is_desktop_display() or not fullscreen:
		return
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_MINIMIZED:
		return
	if mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

static func encode_input_event(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var kev: InputEventKey = ev as InputEventKey
		var code: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
		if code > 0:
			return "key:%d" % code
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index > 0:
			return "mouse:%d" % int(mb.button_index)
	return "none"

static func normalize_binding(raw: Variant) -> String:
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if s.begins_with("key:") or s.begins_with("mouse:") or s == "none":
			return s
		if s.is_valid_int():
			var n: int = s.to_int()
			return ("key:%d" % n) if n > 0 else "none"
		return "none"
	if raw is int:
		var code: int = int(raw)
		return ("key:%d" % code) if code > 0 else "none"
	return "none"

static func decode_input_event(binding: Variant) -> InputEvent:
	var enc: String = normalize_binding(binding)
	if enc.begins_with("key:"):
		var code: int = enc.substr(4).to_int()
		if code <= 0:
			return null
		var kev: InputEventKey = InputEventKey.new()
		kev.physical_keycode = code as Key
		return kev
	if enc.begins_with("mouse:"):
		var btn_idx: int = enc.substr(6).to_int()
		if btn_idx <= 0:
			return null
		var mb: InputEventMouseButton = InputEventMouseButton.new()
		mb.button_index = btn_idx as MouseButton
		return mb
	return null

static func format_binding_label(binding: Variant) -> String:
	var enc: String = normalize_binding(binding)
	if enc.begins_with("key:"):
		var code: int = enc.substr(4).to_int()
		if code <= 0:
			return "Unbound"
		return OS.get_keycode_string(code as Key)
	if enc.begins_with("mouse:"):
		var btn_idx: int = enc.substr(6).to_int()
		match btn_idx:
			MOUSE_BUTTON_LEFT:
				return "LMB"
			MOUSE_BUTTON_RIGHT:
				return "RMB"
			MOUSE_BUTTON_MIDDLE:
				return "MMB"
			MOUSE_BUTTON_WHEEL_UP:
				return "Wheel Up"
			MOUSE_BUTTON_WHEEL_DOWN:
				return "Wheel Down"
			MOUSE_BUTTON_WHEEL_LEFT:
				return "Wheel Left"
			MOUSE_BUTTON_WHEEL_RIGHT:
				return "Wheel Right"
			MOUSE_BUTTON_XBUTTON1:
				return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2:
				return "Mouse 5"
			_:
				return "Mouse %d" % btn_idx
	return "Unbound"

func _capture_default_keybinds() -> void:
	for action: String in REBINDABLE_ACTIONS:
		if InputMap.has_action(action):
			var events: Array[InputEvent] = InputMap.action_get_events(action)
			for ev: InputEvent in events:
				var enc: String = encode_input_event(ev)
				if enc != "none":
					_default_keybinds[action] = enc
					break

static func normalize_mouse_sensitivity(val: float) -> float:
	if not is_finite(val):
		return VALORANT_SENS_DEFAULT
	var rounded: float = roundf(val / VALORANT_SENS_STEP) * VALORANT_SENS_STEP
	return clampf(rounded, VALORANT_SENS_MIN, VALORANT_SENS_MAX)

static func radians_per_count_to_valorant(rad_per_count: float) -> float:
	if not is_finite(rad_per_count) or rad_per_count <= 0.0:
		return VALORANT_SENS_DEFAULT
	return normalize_mouse_sensitivity(rad_to_deg(rad_per_count) / VALORANT_YAW_DEG)

func get_mouse_look_radians_per_count() -> float:
	return normalize_mouse_sensitivity(mouse_sensitivity) * deg_to_rad(VALORANT_YAW_DEG)

func load_settings(path: String = SETTINGS_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK:
		return

	var sens_version: int = int(cfg.get_value("controls", "sensitivity_version", 1))
	if cfg.has_section_key("controls", "mouse_sensitivity"):
		var raw_sens: float = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
		if sens_version < SENSITIVITY_SCALE_VERSION:
			mouse_sensitivity = radians_per_count_to_valorant(raw_sens)
		else:
			mouse_sensitivity = normalize_mouse_sensitivity(raw_sens)
	else:
		mouse_sensitivity = normalize_mouse_sensitivity(mouse_sensitivity)
	ads_sensitivity_multiplier = clampf(float(cfg.get_value("controls", "ads_sensitivity_multiplier", ads_sensitivity_multiplier)), 0.1, 2.0)
	fov = LOCKED_HORIZONTAL_FOV
	player_name = str(cfg.get_value("profile", "player_name", player_name))

	var ch_col: Variant = cfg.get_value("crosshair", "color", crosshair_color)
	if ch_col is Color:
		crosshair_color = ch_col
	crosshair_inner_opacity = float(cfg.get_value("crosshair", "inner_opacity", crosshair_inner_opacity))
	crosshair_size = float(cfg.get_value("crosshair", "size", crosshair_size))
	crosshair_thickness = float(cfg.get_value("crosshair", "thickness", crosshair_thickness))
	crosshair_gap = float(cfg.get_value("crosshair", "gap", crosshair_gap))
	crosshair_outline = bool(cfg.get_value("crosshair", "outline", crosshair_outline))
	crosshair_outline_opacity = float(cfg.get_value("crosshair", "outline_opacity", crosshair_outline_opacity))
	crosshair_center_dot = bool(cfg.get_value("crosshair", "center_dot", crosshair_center_dot))
	crosshair_center_dot_size = float(cfg.get_value("crosshair", "center_dot_size", crosshair_center_dot_size))
	crosshair_dynamic = bool(cfg.get_value("crosshair", "dynamic", crosshair_dynamic))
	crosshair_movement_error = bool(cfg.get_value("crosshair", "movement_error", crosshair_movement_error))
	crosshair_firing_error = bool(cfg.get_value("crosshair", "firing_error", crosshair_firing_error))
	crosshair_movement_error_mult = float(cfg.get_value("crosshair", "movement_error_mult", crosshair_movement_error_mult))
	crosshair_firing_error_mult = float(cfg.get_value("crosshair", "firing_error_mult", crosshair_firing_error_mult))

	master_volume = float(cfg.get_value("audio", "master_volume", master_volume))
	sfx_volume = float(cfg.get_value("audio", "sfx_volume", sfx_volume))
	music_volume = float(cfg.get_value("audio", "music_volume", music_volume))
	mute_when_unfocused = bool(cfg.get_value("audio", "mute_when_unfocused", mute_when_unfocused))

	var res_x: int = int(cfg.get_value("video", "res_x", resolution.x))
	var res_y: int = int(cfg.get_value("video", "res_y", resolution.y))
	resolution = Vector2i(max(640, res_x), max(480, res_y))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("video", "vsync", vsync))
	max_fps = int(cfg.get_value("video", "max_fps", max_fps))
	graphics_quality = int(cfg.get_value("video", "graphics_quality", graphics_quality))

	enemy_highlight_color = normalize_enemy_highlight_color(str(cfg.get_value("gameplay", "enemy_highlight_color", enemy_highlight_color)))
	minimap_rotate = bool(cfg.get_value("gameplay", "minimap_rotate", minimap_rotate))
	minimap_size = clampf(float(cfg.get_value("gameplay", "minimap_size", minimap_size)), 0.8, 1.25)
	show_fps_counter = bool(cfg.get_value("gameplay", "show_fps_counter", show_fps_counter))
	minimal_hud = bool(cfg.get_value("gameplay", "minimal_hud", minimal_hud))
	auto_equip_best_weapon = bool(cfg.get_value("gameplay", "auto_equip_best_weapon", auto_equip_best_weapon))
	aimbot_enabled = bool(cfg.get_value("gameplay", "aimbot_enabled", aimbot_enabled))

	show_net_stats = bool(cfg.get_value("network", "show_net_stats", show_net_stats))
	online_registry_url = str(cfg.get_value("network", "online_registry_url", online_registry_url)).strip_edges()
	online_prefer_relay = bool(cfg.get_value("network", "online_prefer_relay", online_prefer_relay))

	keybinds.clear()
	if cfg.has_section("keybinds"):
		for action: String in cfg.get_section_keys("keybinds"):
			var raw_val: Variant = cfg.get_value("keybinds", action, "none")
			var norm: String = normalize_binding(raw_val)
			if norm != "none":
				keybinds[action] = norm

func save_settings(path: String = SETTINGS_PATH) -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("profile", "player_name", player_name)
	mouse_sensitivity = normalize_mouse_sensitivity(mouse_sensitivity)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "sensitivity_version", SENSITIVITY_SCALE_VERSION)
	cfg.set_value("controls", "ads_sensitivity_multiplier", ads_sensitivity_multiplier)
	cfg.set_value("controls", "fov", LOCKED_HORIZONTAL_FOV)

	cfg.set_value("crosshair", "color", crosshair_color)
	cfg.set_value("crosshair", "inner_opacity", crosshair_inner_opacity)
	cfg.set_value("crosshair", "size", crosshair_size)
	cfg.set_value("crosshair", "thickness", crosshair_thickness)
	cfg.set_value("crosshair", "gap", crosshair_gap)
	cfg.set_value("crosshair", "outline", crosshair_outline)
	cfg.set_value("crosshair", "outline_opacity", crosshair_outline_opacity)
	cfg.set_value("crosshair", "center_dot", crosshair_center_dot)
	cfg.set_value("crosshair", "center_dot_size", crosshair_center_dot_size)
	cfg.set_value("crosshair", "dynamic", crosshair_dynamic)
	cfg.set_value("crosshair", "movement_error", crosshair_movement_error)
	cfg.set_value("crosshair", "firing_error", crosshair_firing_error)
	cfg.set_value("crosshair", "movement_error_mult", crosshair_movement_error_mult)
	cfg.set_value("crosshair", "firing_error_mult", crosshair_firing_error_mult)

	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "mute_when_unfocused", mute_when_unfocused)

	cfg.set_value("video", "res_x", resolution.x)
	cfg.set_value("video", "res_y", resolution.y)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "graphics_quality", graphics_quality)

	cfg.set_value("gameplay", "enemy_highlight_color", normalize_enemy_highlight_color(enemy_highlight_color))
	cfg.set_value("gameplay", "minimap_rotate", minimap_rotate)
	cfg.set_value("gameplay", "minimap_size", clampf(minimap_size, 0.8, 1.25))
	cfg.set_value("gameplay", "show_fps_counter", show_fps_counter)
	cfg.set_value("gameplay", "minimal_hud", minimal_hud)
	cfg.set_value("gameplay", "auto_equip_best_weapon", auto_equip_best_weapon)
	cfg.set_value("gameplay", "aimbot_enabled", aimbot_enabled)

	cfg.set_value("network", "show_net_stats", show_net_stats)
	cfg.set_value("network", "online_registry_url", online_registry_url.strip_edges())
	cfg.set_value("network", "online_prefer_relay", online_prefer_relay)

	for action: String in keybinds.keys():
		cfg.set_value("keybinds", action, keybinds[action])

	return cfg.save(path)

func apply_all(apply_window_mode: bool = false) -> void:
	apply_audio()
	apply_video(apply_window_mode)
	apply_keybinds()
	settings_changed.emit()

func is_window_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return fullscreen
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func apply_audio() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(max(0.0001, master_volume)))
		var unfocused_mute: bool = mute_when_unfocused and _is_desktop_display() and not _window_focused
		AudioServer.set_bus_mute(master_idx, master_volume <= 0.001 or unfocused_mute)
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx == -1:
		AudioServer.add_bus()
		sfx_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(max(0.0001, sfx_volume)))
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.001)
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx == -1:
		AudioServer.add_bus()
		music_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(music_idx, "Music")
		AudioServer.set_bus_send(music_idx, "Master")
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(max(0.0001, music_volume)))
		AudioServer.set_bus_mute(music_idx, music_volume <= 0.001)

func apply_video(apply_window_mode: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = max_fps
	var target_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != target_vsync:
		DisplayServer.window_set_vsync_mode(target_vsync)

	if apply_window_mode:
		if fullscreen:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			if is_window_fullscreen():
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			if not OS.has_feature("web"):
				if DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS):
					DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				if DisplayServer.window_get_size() != resolution:
					DisplayServer.window_set_size(resolution)

	apply_graphics_quality()

func apply_graphics_quality() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var q: int = clampi(graphics_quality, 0, 2)
	var atlas_size: int = 512 if q == 0 else (2048 if q == 1 else 4096)
	if atlas_size != _last_shadow_atlas_size:
		_last_shadow_atlas_size = atlas_size
		RenderingServer.directional_shadow_atlas_set_size(atlas_size, true)
	var vp: Viewport = get_viewport()
	match q:
		0:
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_DISABLED
		1:
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_DISABLED
		_:
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
			if vp != null:
				vp.msaa_3d = Viewport.MSAA_2X
	if q != _last_graphics_quality:
		_last_graphics_quality = q
		graphics_quality_changed.emit(q)

func apply_keybinds() -> void:
	for action: String in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var desired: Variant = keybinds.get(action, _default_keybinds.get(action, "none"))
		var enc: String = normalize_binding(desired)
		if enc == "none":
			continue
		var ev: InputEvent = decode_input_event(enc)
		if ev == null:
			continue
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, ev)

func set_keybind(action: String, physical_keycode: int) -> void:
	set_keybind_encoded(action, "key:%d" % physical_keycode if physical_keycode > 0 else "none")

func set_keybind_mouse(action: String, button_index: int) -> void:
	set_keybind_encoded(action, "mouse:%d" % button_index if button_index > 0 else "none")

func set_keybind_event(action: String, ev: InputEvent) -> void:
	set_keybind_encoded(action, encode_input_event(ev))

func set_keybind_encoded(action: String, encoded: String) -> void:
	if not InputMap.has_action(action):
		return
	var norm: String = normalize_binding(encoded)
	if norm == "none":
		keybinds.erase(action)
	else:
		keybinds[action] = norm
	apply_keybinds()
	settings_changed.emit()

func reset_keybinds() -> void:
	keybinds.clear()
	apply_keybinds()
	settings_changed.emit()

func get_action_display_name(action: String) -> String:
	if ACTION_DISPLAY_NAMES.has(action):
		return str(ACTION_DISPLAY_NAMES[action])
	return action.replace("_", " ").capitalize()

func get_keybind_encoded(action: String) -> String:
	return normalize_binding(keybinds.get(action, _default_keybinds.get(action, "none")))

static func normalize_enemy_highlight_color(raw: String) -> String:
	var id: String = raw.strip_edges().to_lower()
	for opt: Dictionary in ENEMY_HIGHLIGHT_OPTIONS:
		if str(opt["id"]) == id:
			return id
	return "red"

func get_enemy_highlight_color() -> Color:
	var norm: String = normalize_enemy_highlight_color(enemy_highlight_color)
	for opt: Dictionary in ENEMY_HIGHLIGHT_OPTIONS:
		if str(opt["id"]) == norm:
			return opt["color"] as Color
	return ENEMY_HIGHLIGHT_OPTIONS[0]["color"] as Color

func set_enemy_highlight_color(id: String) -> void:
	var norm: String = normalize_enemy_highlight_color(id)
	if enemy_highlight_color == norm:
		return
	enemy_highlight_color = norm
	settings_changed.emit()

func export_crosshair_code() -> String:
	var hex: String = crosshair_color.to_html(false).to_upper()
	var sz: int = int(roundf(clampf(crosshair_size, 0.0, 20.0)))
	var th: int = int(roundf(clampf(crosshair_thickness, 1.0, 8.0)))
	var gap: int = int(roundf(clampf(crosshair_gap, 0.0, 20.0)))
	var out_flag: int = 1 if crosshair_outline else 0
	var dot_flag: int = 1 if crosshair_center_dot else 0
	var ds: int = int(roundf(clampf(crosshair_center_dot_size, 1.0, 6.0)))
	var mv_flag: int = 1 if crosshair_movement_error else 0
	var fr_flag: int = 1 if crosshair_firing_error else 0
	var op_pct: int = int(roundf(clampf(crosshair_inner_opacity, 0.1, 1.0) * 100.0))
	return "CH1|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [hex, sz, th, gap, out_flag, dot_flag, ds, mv_flag, fr_flag, op_pct]

func import_crosshair_code(code: String) -> bool:
	var trimmed: String = code.strip_edges()
	var parts: PackedStringArray = trimmed.split("|", true)
	if parts.size() != 11 or parts[0] != "CH1":
		return false

	var hex: String = parts[1].strip_edges()
	if hex.length() != 6 or not Color.html_is_valid(hex):
		return false

	if not parts[2].is_valid_float() or not parts[3].is_valid_float() or not parts[4].is_valid_float():
		return false
	var sz: float = parts[2].to_float()
	var th: float = parts[3].to_float()
	var gap: float = parts[4].to_float()
	if is_nan(sz) or is_inf(sz) or sz < 0.0 or sz > 20.0:
		return false
	if is_nan(th) or is_inf(th) or th < 1.0 or th > 8.0:
		return false
	if is_nan(gap) or is_inf(gap) or gap < 0.0 or gap > 20.0:
		return false

	var out_s: String = parts[5]
	var dot_s: String = parts[6]
	if (out_s != "0" and out_s != "1") or (dot_s != "0" and dot_s != "1"):
		return false

	if not parts[7].is_valid_float():
		return false
	var ds: float = parts[7].to_float()
	if is_nan(ds) or is_inf(ds) or ds < 1.0 or ds > 6.0:
		return false

	var mv_s: String = parts[8]
	var fr_s: String = parts[9]
	if (mv_s != "0" and mv_s != "1") or (fr_s != "0" and fr_s != "1"):
		return false

	if not parts[10].is_valid_float():
		return false
	var op_pct: float = parts[10].to_float()
	if is_nan(op_pct) or is_inf(op_pct) or op_pct < 10.0 or op_pct > 100.0:
		return false

	crosshair_color = Color.html(hex)
	crosshair_size = sz
	crosshair_thickness = th
	crosshair_gap = gap
	crosshair_outline = (out_s == "1")
	crosshair_center_dot = (dot_s == "1")
	crosshair_center_dot_size = ds
	crosshair_movement_error = (mv_s == "1")
	crosshair_firing_error = (fr_s == "1")
	crosshair_inner_opacity = clampf(op_pct / 100.0, 0.1, 1.0)
	settings_changed.emit()
	return true

func get_keybind_label(action: String) -> String:
	return format_binding_label(keybinds.get(action, _default_keybinds.get(action, "none")))
