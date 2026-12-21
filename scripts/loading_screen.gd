extends CanvasLayer

# Persistent full-screen loading overlay (layer 100) that preloads all assets,
# procedural PBR textures, weapon models, utility FX, and compiles GPU shader pipelines
# inside the live GameWorld lighting/environment before handing control to the player.

enum LoadStage {
	IDLE,
	INIT,
	TEXTURES,
	WEAPONS,
	GAME_AUDIO,
	FX,
	SCENE_LOAD,
	WAIT_WORLD,
	PREBUILD_VM,
	GPU_WARMUP,
	MENU_INIT,
	MENU_TEXTURES,
	MENU_MUSIC,
	MENU_BUILD,
	MENU_WARMUP,
	DONE,
}

var is_loading: bool = false
var menu_preloaded: bool = false

var _stage: int = LoadStage.IDLE
var _target_scene: String = ""
var _tex_idx: int = 0
var _wpn_idx: int = 0
var _gun_idx: int = 0
var _gun_keys: Array[String] = []
var _menu_tex_idx: int = 0
var _menu_tex_paths: Array[String] = []
var _menu_music_idx: int = 0
var _menu_music_keys: Array[String] = []
var _menu_build_cb: Callable = Callable()
var _menu_warmup_frames: int = 0
var _weapons_list: Array[WeaponResource] = []
var _warmup_frames: int = 0
var _assets_preloaded_once: bool = false
var _game_audio_preloaded_once: bool = false
var _threaded_started: bool = false
var _target_progress: float = 0.0
var _display_progress: float = 0.0

var _root: Control
var _mode_badge_lbl: Label
var _title_lbl: Label
var _subtitle_lbl: Label
var _status_lbl: Label
var _pct_lbl: Label
var _bar_fill: ColorRect
var _bar_tip: ColorRect
var _bar_track: Control
var _accent_bar: ColorRect
var _fade_tween: Tween

const WARMUP_FRAME_COUNT: int = 3
const MENU_WARMUP_FRAME_COUNT: int = 2
const TEX_PER_FRAME: int = 2
const WEAPONS_PER_FRAME: int = 4
const GUN_AUDIO_PER_FRAME: int = 3

class FrameDecor extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var line_col: Color = Color(UITheme.TEXT_MAIN.r, UITheme.TEXT_MAIN.g, UITheme.TEXT_MAIN.b, 0.08)
		var tick_col: Color = Color(UITheme.TEXT_MAIN.r, UITheme.TEXT_MAIN.g, UITheme.TEXT_MAIN.b, 0.24)
		var m: float = 40.0
		var cl: float = 16.0
		# Symmetric hairline corner ticks in restrained warm chalk
		draw_line(Vector2(m, m), Vector2(m + cl, m), tick_col, 1.0)
		draw_line(Vector2(m, m), Vector2(m, m + cl), tick_col, 1.0)
		draw_line(Vector2(w - m, m), Vector2(w - m - cl, m), tick_col, 1.0)
		draw_line(Vector2(w - m, m), Vector2(w - m, m + cl), tick_col, 1.0)
		draw_line(Vector2(m, h - m), Vector2(m + cl, h - m), tick_col, 1.0)
		draw_line(Vector2(m, h - m), Vector2(m, h - m - cl), tick_col, 1.0)
		draw_line(Vector2(w - m, h - m), Vector2(w - m - cl, h - m), tick_col, 1.0)
		draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - cl), tick_col, 1.0)
		# Quiet horizontal framing hairlines flanking the title
		var cy: float = h * 0.45
		draw_line(Vector2(m + 24.0, cy), Vector2(w * 0.28, cy), line_col, 1.0)
		draw_line(Vector2(w * 0.72, cy), Vector2(w - m - 24.0, cy), line_col, 1.0)

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_process(false)
	if DisplayServer.get_name() == "headless":
		return
	_build_ui()

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Calm matte obsidian canvas with a single subtle diagonal light plane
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
	float plane = smoothstep(-0.10, 0.30, (uv.x * 0.68 + uv.y * 0.36) - 0.64);
	col += vec3(0.012, 0.015, 0.020) * plane;
	float vig = smoothstep(0.42, 1.15, length((uv - vec2(0.5, 0.5)) * vec2(1.25, 1.15)));
	col *= mix(1.0, 0.76, vig);
	COLOR = vec4(col, 1.0);
}
"""
	var bg_mat: ShaderMaterial = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	_root.add_child(bg)

	# Restrained hairline corner ticks & title framing lines
	var decor: FrameDecor = FrameDecor.new()
	decor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(decor)

	# Centered match header (zero boxed pill badges, zero fuzzy shadows)
	var center_vb: VBoxContainer = VBoxContainer.new()
	center_vb.set_anchors_preset(Control.PRESET_CENTER)
	center_vb.offset_left = -360
	center_vb.offset_right = 360
	center_vb.offset_top = -112
	center_vb.offset_bottom = 54
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.add_theme_constant_override("separation", 10)
	_root.add_child(center_vb)

	_mode_badge_lbl = UITheme.make_label("MATCH", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 4)
	center_vb.add_child(_mode_badge_lbl)

	_title_lbl = UITheme.make_label("ASCENT", 84, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 6)
	center_vb.add_child(_title_lbl)

	var bar_row: HBoxContainer = HBoxContainer.new()
	bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(48, 2)
	_accent_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_accent_bar.color = UITheme.ACCENT
	bar_row.add_child(_accent_bar)
	center_vb.add_child(bar_row)

	_subtitle_lbl = UITheme.make_label("LOADING MATCH", 11, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 3)
	center_vb.add_child(_subtitle_lbl)

	# Open bottom progress dock with razor-thin 2px progress bar (no nested card)
	var dock: MarginContainer = MarginContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -108
	dock.add_theme_constant_override("margin_left", 72)
	dock.add_theme_constant_override("margin_right", 72)
	dock.add_theme_constant_override("margin_bottom", 48)
	_root.add_child(dock)

	var dock_vb: VBoxContainer = VBoxContainer.new()
	dock_vb.add_theme_constant_override("separation", 10)
	dock.add_child(dock_vb)

	var info_hb: HBoxContainer = HBoxContainer.new()
	info_hb.add_theme_constant_override("separation", 12)
	dock_vb.add_child(info_hb)

	_status_lbl = UITheme.make_label("Initializing...", 12, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_hb.add_child(_status_lbl)

	_pct_lbl = UITheme.make_label("0%", 20, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY_SEMI, 1)
	info_hb.add_child(_pct_lbl)

	_bar_track = Control.new()
	_bar_track.custom_minimum_size = Vector2(0, 2)
	_bar_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track_bg: ColorRect = ColorRect.new()
	track_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	track_bg.color = Color(UITheme.TEXT_MAIN.r, UITheme.TEXT_MAIN.g, UITheme.TEXT_MAIN.b, 0.14)
	_bar_track.add_child(track_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.anchor_right = 0.0
	_bar_fill.color = UITheme.ACCENT
	_bar_track.add_child(_bar_fill)

	_bar_tip = ColorRect.new()
	_bar_tip.anchor_left = 0.0
	_bar_tip.anchor_right = 0.0
	_bar_tip.anchor_top = 0.0
	_bar_tip.anchor_bottom = 1.0
	_bar_tip.offset_left = -2
	_bar_tip.offset_right = 1
	_bar_tip.offset_top = -1
	_bar_tip.offset_bottom = 1
	_bar_tip.color = UITheme.TEXT_MAIN
	_bar_track.add_child(_bar_tip)

	dock_vb.add_child(_bar_track)

func preload_main_menu(on_ready_to_build: Callable, banner_paths: Array[String]) -> void:
	if DisplayServer.get_name() == "headless" or GameState.is_dedicated_server or menu_preloaded:
		menu_preloaded = true
		if on_ready_to_build.is_valid():
			on_ready_to_build.call()
		return
	if is_loading and (_stage == LoadStage.MENU_INIT or _stage == LoadStage.MENU_TEXTURES or _stage == LoadStage.MENU_MUSIC or _stage == LoadStage.MENU_BUILD or _stage == LoadStage.MENU_WARMUP):
		return
	if _root == null:
		_build_ui()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
		_fade_tween = null

	is_loading = true
	_target_scene = ""
	_stage = LoadStage.MENU_INIT
	_menu_build_cb = on_ready_to_build
	_menu_tex_paths = banner_paths.duplicate()
	_menu_tex_idx = 0
	_menu_music_keys = AudioManager.get_menu_music_keys() if AudioManager != null else []
	_menu_music_idx = 0
	_menu_warmup_frames = MENU_WARMUP_FRAME_COUNT
	_target_progress = 0.04
	_display_progress = 0.04

	if _mode_badge_lbl != null:
		_mode_badge_lbl.text = "TACTICAL ARENA"
	if _title_lbl != null:
		_title_lbl.text = "FPS"
	if _subtitle_lbl != null:
		_subtitle_lbl.text = "CACHING MENU ASSETS"
	_set_status("Preparing interface...", 0.04)

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.modulate.a = 1.0
	visible = true
	set_process(true)

func load_scene(scene_path: String) -> void:
	if DisplayServer.get_name() == "headless" or GameState.is_dedicated_server:
		get_tree().change_scene_to_file(scene_path)
		return
	if is_loading and _target_scene == scene_path:
		return
	if _root == null:
		_build_ui()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
		_fade_tween = null

	is_loading = true
	_target_scene = scene_path
	_stage = LoadStage.INIT
	_tex_idx = 0
	_wpn_idx = 0
	_warmup_frames = 0
	_threaded_started = false
	_target_progress = 0.02
	_display_progress = 0.02

	var map_disp: String = MapRegistry.get_map_display_name(GameState.map_name).to_upper()
	var mode_disp: String = GameEnums.mode_name(GameState.game_mode).to_upper()
	if _mode_badge_lbl != null:
		_mode_badge_lbl.text = mode_disp
	_title_lbl.text = map_disp
	_subtitle_lbl.text = "PRELOADING ASSETS"
	_set_status("Starting preload...", 0.02)

	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.modulate.a = 0.0
	visible = true
	set_process(true)
	_fade_tween = create_tween()
	_fade_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_property(_root, "modulate:a", 1.0, 0.14)

func _set_status(text: String, progress: float) -> void:
	if _status_lbl != null:
		_status_lbl.text = text
	_target_progress = maxf(_target_progress, clampf(progress, 0.0, 1.0))

func _process(delta: float) -> void:
	_display_progress = lerpf(_display_progress, _target_progress, clampf(delta * 14.0, 0.0, 1.0))
	if absf(_target_progress - _display_progress) < 0.005:
		_display_progress = _target_progress
	var p: float = clampf(_display_progress, 0.0, 1.0)
	if _bar_fill != null:
		_bar_fill.anchor_right = p
		_bar_fill.color = UITheme.ACCENT.lerp(UITheme.ACCENT_TEAL, smoothstep(0.80, 1.0, p))
	if _bar_tip != null:
		_bar_tip.anchor_left = p
		_bar_tip.anchor_right = p
		_bar_tip.visible = p > 0.015 and p < 0.995
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % int(roundf(p * 100.0))

	match _stage:
		LoadStage.INIT:
			_step_init()
		LoadStage.TEXTURES:
			_step_textures()
		LoadStage.WEAPONS:
			_step_weapons()
		LoadStage.GAME_AUDIO:
			_step_game_audio()
		LoadStage.FX:
			_step_fx()
		LoadStage.SCENE_LOAD:
			_step_scene_load()
		LoadStage.WAIT_WORLD:
			_step_wait_world()
		LoadStage.PREBUILD_VM:
			_step_prebuild_vm()
		LoadStage.GPU_WARMUP:
			_step_gpu_warmup()
		LoadStage.MENU_INIT:
			_step_menu_init()
		LoadStage.MENU_TEXTURES:
			_step_menu_textures()
		LoadStage.MENU_MUSIC:
			_step_menu_music()
		LoadStage.MENU_BUILD:
			_step_menu_build()
		LoadStage.MENU_WARMUP:
			_step_menu_warmup()
		LoadStage.DONE:
			_finish()

func _step_menu_init() -> void:
	UITheme.build_app_theme()
	ModeBanner.prewarm_shader()
	if AudioManager != null:
		AudioManager.preload_ui_sfx()
	_set_status("Preloading mode artwork...", 0.14)
	_stage = LoadStage.MENU_TEXTURES

func _step_menu_textures() -> void:
	var total: int = _menu_tex_paths.size()
	if _menu_tex_idx < total:
		ModeBanner.load_banner_texture(_menu_tex_paths[_menu_tex_idx])
		_menu_tex_idx += 1
		var frac: float = float(_menu_tex_idx) / maxf(1.0, float(total))
		_set_status("Preloading mode artwork... (%d/%d)" % [_menu_tex_idx, total], 0.14 + frac * 0.24)
		return
	_set_status("Caching menu audio...", 0.38)
	_stage = LoadStage.MENU_MUSIC

func _step_menu_music() -> void:
	var total: int = _menu_music_keys.size()
	if _menu_music_idx < total:
		if AudioManager != null:
			AudioManager.preload_music_track(_menu_music_keys[_menu_music_idx])
		_menu_music_idx += 1
		var frac: float = float(_menu_music_idx) / maxf(1.0, float(total))
		_set_status("Caching menu audio... (%d/%d)" % [_menu_music_idx, total], 0.38 + frac * 0.48)
		return
	_set_status("Building main menu...", 0.88)
	_stage = LoadStage.MENU_BUILD

func _step_menu_build() -> void:
	menu_preloaded = true
	var cb: Callable = _menu_build_cb
	_menu_build_cb = Callable()
	if cb.is_valid():
		cb.call()
	_menu_warmup_frames = MENU_WARMUP_FRAME_COUNT
	_set_status("Warming up interface...", 0.94)
	_stage = LoadStage.MENU_WARMUP

func _step_menu_warmup() -> void:
	_menu_warmup_frames -= 1
	var done_frac: float = float(MENU_WARMUP_FRAME_COUNT - _menu_warmup_frames) / float(MENU_WARMUP_FRAME_COUNT)
	_set_status("Ready", 0.94 + done_frac * 0.06)
	if _menu_warmup_frames <= 0:
		_display_progress = 1.0
		if _bar_fill != null:
			_bar_fill.anchor_right = 1.0
			_bar_fill.color = UITheme.ACCENT_TEAL
		if _bar_tip != null:
			_bar_tip.visible = false
		if _pct_lbl != null:
			_pct_lbl.text = "100%"
		_stage = LoadStage.DONE

func _step_init() -> void:
	if not _threaded_started:
		_threaded_started = true
		var req_err: Error = ResourceLoader.load_threaded_request(_target_scene)
		if req_err != OK:
			push_warning("LoadingScreen: threaded request returned %d for %s" % [req_err, _target_scene])
	WeaponRegistry.ensure_loaded()
	_weapons_list = WeaponRegistry.get_all_weapons()
	UITheme.build_app_theme()
	GameHUD.prewarm()
	if AudioManager != null:
		_gun_keys = AudioManager.get_gunshot_preload_keys()
	else:
		_gun_keys = []
	_gun_idx = 0
	if _assets_preloaded_once and _game_audio_preloaded_once:
		_set_status("Loading map...", 0.72)
		_stage = LoadStage.SCENE_LOAD
	elif _assets_preloaded_once:
		_set_status("Caching combat audio...", 0.56)
		_stage = LoadStage.GAME_AUDIO
	else:
		_set_status("Generating map textures...", 0.10)
		_stage = LoadStage.TEXTURES

func _step_textures() -> void:
	var presets: Array[String] = ProceduralTextures.PRESET_NAMES
	var total: int = presets.size()
	var end_idx: int = mini(_tex_idx + TEX_PER_FRAME, total)
	while _tex_idx < end_idx:
		ProceduralTextures.prewarm_preset(presets[_tex_idx])
		_tex_idx += 1
	var frac: float = float(_tex_idx) / maxf(1.0, float(total))
	_set_status("Generating map textures... (%d/%d)" % [_tex_idx, total], 0.10 + frac * 0.32)
	if _tex_idx >= total:
		ProceduralTextures.get_contact_shadow_texture()
		ProceduralTextures.get_site_decal_texture(Color(0.95, 0.30, 0.28))
		ProceduralTextures.get_site_decal_texture(Color(0.24, 0.72, 0.96))
		_stage = LoadStage.WEAPONS

func _step_weapons() -> void:
	var total: int = _weapons_list.size()
	var end_idx: int = mini(_wpn_idx + WEAPONS_PER_FRAME, total)
	while _wpn_idx < end_idx:
		WeaponModelBuilder.prewarm_weapon(_weapons_list[_wpn_idx])
		_wpn_idx += 1
	var frac: float = float(_wpn_idx) / maxf(1.0, float(total))
	_set_status("Preloading weapon models... (%d/%d)" % [_wpn_idx, total], 0.42 + frac * 0.14)
	if _wpn_idx >= total:
		_gun_idx = 0
		_stage = LoadStage.GAME_AUDIO

func _step_game_audio() -> void:
	if _game_audio_preloaded_once or AudioManager == null:
		_stage = LoadStage.FX
		return
	var total: int = _gun_keys.size()
	var end_idx: int = mini(_gun_idx + GUN_AUDIO_PER_FRAME, total)
	while _gun_idx < end_idx:
		AudioManager.preload_gunshot_key(_gun_keys[_gun_idx])
		_gun_idx += 1
	var frac: float = float(_gun_idx) / maxf(1.0, float(total))
	_set_status("Caching combat audio... (%d/%d)" % [_gun_idx, total], 0.56 + frac * 0.12)
	if _gun_idx >= total:
		AudioManager.preload_core_sfx()
		AudioManager.preload_music_track("preround")
		_game_audio_preloaded_once = true
		_stage = LoadStage.FX

func _step_fx() -> void:
	PlayerVisual.prewarm()
	FirstPersonViewmodel.prewarm()
	ImpactFX.prewarm()
	TracerLine.prewarm()
	SmokeCloud.prewarm()
	MollyZone.prewarm()
	CurveballFlash.prewarm()
	HealFX.prewarm()
	DisruptionField.prewarm()
	UtilityProjectile.prewarm()
	ObjectiveDevice.prewarm()
	ObjectiveExplosionFX.prewarm()
	_assets_preloaded_once = true
	_set_status("Loading map...", 0.74)
	_stage = LoadStage.SCENE_LOAD

func _step_scene_load() -> void:
	var prog: Array = []
	var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(_target_scene, prog)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		var p: float = float(prog[0]) if not prog.is_empty() else 0.0
		_set_status("Loading map...", 0.74 + p * 0.08)
		return
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var packed: PackedScene = ResourceLoader.load_threaded_get(_target_scene) as PackedScene
		if packed != null:
			_set_status("Building world...", 0.84)
			get_tree().change_scene_to_packed(packed)
			_stage = LoadStage.WAIT_WORLD
			return
	# Fallback if threaded load failed
	push_warning("LoadingScreen: falling back to synchronous load for %s" % _target_scene)
	get_tree().change_scene_to_file(_target_scene)
	_stage = LoadStage.WAIT_WORLD

func _step_wait_world() -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		return
	var gw: GameWorld = cur as GameWorld
	if gw == null:
		if cur.scene_file_path != _target_scene:
			_stage = LoadStage.DONE
		return
	if not gw.is_node_ready():
		return
	_set_status("Caching viewmodels & shaders...", 0.88)
	_stage = LoadStage.PREBUILD_VM

func _step_prebuild_vm() -> void:
	var gw: GameWorld = get_tree().current_scene as GameWorld
	if gw == null:
		_stage = LoadStage.DONE
		return
	gw.prepare_gpu_warmup()
	_warmup_frames = WARMUP_FRAME_COUNT
	_set_status("Compiling GPU shaders...", 0.94)
	_stage = LoadStage.GPU_WARMUP

func _step_gpu_warmup() -> void:
	var cur: Node = get_tree().current_scene
	if cur == null or not (cur is GameWorld):
		_stage = LoadStage.DONE
		return
	_warmup_frames -= 1
	var done_frac: float = float(WARMUP_FRAME_COUNT - _warmup_frames) / float(WARMUP_FRAME_COUNT)
	_set_status("Compiling GPU shaders...", 0.94 + done_frac * 0.06)
	if _warmup_frames <= 0:
		_display_progress = 1.0
		if _bar_fill != null:
			_bar_fill.anchor_right = 1.0
			_bar_fill.color = UITheme.ACCENT_TEAL
		if _bar_tip != null:
			_bar_tip.visible = false
		if _pct_lbl != null:
			_pct_lbl.text = "100%"
		_stage = LoadStage.DONE

func _finish() -> void:
	var gw: GameWorld = get_tree().current_scene as GameWorld
	if gw != null:
		gw.finish_gpu_warmup()
	is_loading = false
	_stage = LoadStage.IDLE
	set_process(false)
	if gw != null:
		gw.on_loading_screen_finished()
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
		_fade_tween = null
	if _root != null and DisplayServer.get_name() != "headless":
		_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_tween = create_tween()
		_fade_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_fade_tween.tween_property(_root, "modulate:a", 0.0, 0.22)
		_fade_tween.tween_callback(func() -> void:
			if not is_loading:
				visible = false
		)
	else:
		visible = false
