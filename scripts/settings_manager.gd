extends Node

signal settings_changed

const SETTINGS_PATH: String = "user://settings.cfg"

# Controls & Camera
var mouse_sensitivity: float = 0.0022
var ads_sensitivity_multiplier: float = 0.65
var fov: float = 90.0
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

# Video
var resolution: Vector2i = Vector2i(1280, 720)
var fullscreen: bool = false
var vsync: bool = true
var max_fps: int = 120
var graphics_quality: int = 1 # 0=Low, 1=Medium, 2=High

# Network / Diagnostics
var show_net_stats: bool = false

# Keybinds (action_name -> physical_keycode)
var keybinds: Dictionary = {}

const REBINDABLE_ACTIONS: Array[String] = [
	"move_forward",
	"move_back",
	"move_left",
	"move_right",
	"jump",
	"walk",
	"crouch",
	"reload",
	"interact",
	"drop_weapon",
	"buy_menu",
	"scoreboard",
	"slot_primary",
	"slot_secondary",
	"slot_melee",
	"toggle_netstats",
]

var _default_keybinds: Dictionary = {}

func _ready() -> void:
	_capture_default_keybinds()
	load_settings()
	apply_all()

func _capture_default_keybinds() -> void:
	for action: String in REBINDABLE_ACTIONS:
		if InputMap.has_action(action):
			var events: Array[InputEvent] = InputMap.action_get_events(action)
			for ev: InputEvent in events:
				if ev is InputEventKey:
					var kev: InputEventKey = ev as InputEventKey
					var code: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
					_default_keybinds[action] = code
					break

func load_settings(path: String = SETTINGS_PATH) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK:
		return

	mouse_sensitivity = float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
	ads_sensitivity_multiplier = float(cfg.get_value("controls", "ads_sensitivity_multiplier", ads_sensitivity_multiplier))
	fov = float(cfg.get_value("controls", "fov", fov))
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

	var res_x: int = int(cfg.get_value("video", "res_x", resolution.x))
	var res_y: int = int(cfg.get_value("video", "res_y", resolution.y))
	resolution = Vector2i(max(640, res_x), max(480, res_y))
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("video", "vsync", vsync))
	max_fps = int(cfg.get_value("video", "max_fps", max_fps))
	graphics_quality = int(cfg.get_value("video", "graphics_quality", graphics_quality))

	show_net_stats = bool(cfg.get_value("network", "show_net_stats", show_net_stats))

	keybinds.clear()
	if cfg.has_section("keybinds"):
		for action: String in cfg.get_section_keys("keybinds"):
			keybinds[action] = int(cfg.get_value("keybinds", action, 0))

func save_settings(path: String = SETTINGS_PATH) -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("profile", "player_name", player_name)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "ads_sensitivity_multiplier", ads_sensitivity_multiplier)
	cfg.set_value("controls", "fov", fov)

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

	cfg.set_value("video", "res_x", resolution.x)
	cfg.set_value("video", "res_y", resolution.y)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "vsync", vsync)
	cfg.set_value("video", "max_fps", max_fps)
	cfg.set_value("video", "graphics_quality", graphics_quality)

	cfg.set_value("network", "show_net_stats", show_net_stats)

	for action: String in keybinds.keys():
		cfg.set_value("keybinds", action, keybinds[action])

	return cfg.save(path)

func apply_all() -> void:
	apply_audio()
	apply_video()
	apply_keybinds()
	settings_changed.emit()

func apply_audio() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(max(0.0001, master_volume)))
		AudioServer.set_bus_mute(master_idx, master_volume <= 0.001)
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx == -1:
		AudioServer.add_bus()
		sfx_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(max(0.0001, sfx_volume)))
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.001)

func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = max_fps
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(resolution)

func apply_keybinds() -> void:
	for action: String in REBINDABLE_ACTIONS:
		if not InputMap.has_action(action):
			continue
		var desired_code: int = int(keybinds.get(action, _default_keybinds.get(action, 0)))
		if desired_code <= 0:
			continue
		InputMap.action_erase_events(action)
		var kev: InputEventKey = InputEventKey.new()
		kev.physical_keycode = desired_code as Key
		InputMap.action_add_event(action, kev)

func set_keybind(action: String, physical_keycode: int) -> void:
	if not InputMap.has_action(action):
		return
	keybinds[action] = physical_keycode
	apply_keybinds()
	settings_changed.emit()

func reset_keybinds() -> void:
	keybinds.clear()
	apply_keybinds()
	settings_changed.emit()

func get_keybind_label(action: String) -> String:
	var code: int = int(keybinds.get(action, _default_keybinds.get(action, 0)))
	if code <= 0:
		return "Unbound"
	return OS.get_keycode_string(code as Key)
