extends CanvasLayer

# Persistent full-screen loading overlay (layer 100) that preloads all assets,
# procedural PBR textures, weapon models, utility FX, and compiles GPU shader pipelines
# inside the live GameWorld lighting/environment before handing control to the player.

enum LoadStage {
	IDLE,
	INIT,
	TEXTURES,
	WEAPONS,
	FX,
	SCENE_LOAD,
	WAIT_WORLD,
	PREBUILD_VM,
	GPU_WARMUP,
	DONE,
}

var is_loading: bool = false

var _stage: int = LoadStage.IDLE
var _target_scene: String = ""
var _tex_idx: int = 0
var _wpn_idx: int = 0
var _weapons_list: Array[WeaponResource] = []
var _warmup_frames: int = 0
var _assets_preloaded_once: bool = false
var _threaded_started: bool = false
var _target_progress: float = 0.0
var _display_progress: float = 0.0
var _pulse_time: float = 0.0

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
const TEX_PER_FRAME: int = 2
const WEAPONS_PER_FRAME: int = 4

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
		var line_col: Color = Color(0.75, 0.84, 0.94, 0.07)
		var tick_col: Color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.36)
		var m: float = 36.0
		# Hairline perimeter corners
		var cl: float = 20.0
		draw_line(Vector2(m, m), Vector2(m + cl, m), tick_col, 1.5)
		draw_line(Vector2(m, m), Vector2(m, m + cl), tick_col, 1.5)
		draw_line(Vector2(w - m, m), Vector2(w - m - cl, m), line_col, 1.0)
		draw_line(Vector2(w - m, m), Vector2(w - m, m + cl), line_col, 1.0)
		draw_line(Vector2(m, h - m), Vector2(m + cl, h - m), line_col, 1.0)
		draw_line(Vector2(m, h - m), Vector2(m, h - m - cl), line_col, 1.0)
		draw_line(Vector2(w - m, h - m), Vector2(w - m - cl, h - m), tick_col, 1.5)
		draw_line(Vector2(w - m, h - m), Vector2(w - m, h - m - cl), tick_col, 1.5)
		# Subtle horizontal framing rules behind title band
		var cy: float = h * 0.44
		draw_line(Vector2(m + 28.0, cy), Vector2(w * 0.27, cy), line_col, 1.0)
		draw_line(Vector2(w * 0.73, cy), Vector2(w - m - 28.0, cy), line_col, 1.0)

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

	# Atmospheric diagonal slate-navy shader backdrop matching Main Menu
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sh: Shader = Shader.new()
	sh.code = """
shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	vec3 dark_l = vec3(0.036, 0.052, 0.078);
	vec3 mid = vec3(0.072, 0.102, 0.145);
	vec3 col = mix(dark_l, mid, smoothstep(0.0, 1.0, uv.x * 0.65 + (1.0 - uv.y) * 0.55));
	// Diagonal architectural facets
	float band1 = smoothstep(0.0, 0.006, (uv.x * 0.72 + uv.y * 0.42) - 0.62);
	col += vec3(0.018, 0.026, 0.040) * band1;
	float band2 = smoothstep(0.0, 0.005, (uv.x * 0.55 - uv.y * 0.35) - 0.08);
	col += vec3(0.010, 0.016, 0.025) * band2;
	// Subtle coral rim top-right
	float glow = exp(-length((uv - vec2(0.84, 0.20)) * vec2(1.1, 1.8)) * 2.5);
	col += vec3(0.24, 0.055, 0.072) * glow;
	// Subtle mint-teal rim bottom-left
	float glow2 = exp(-length((uv - vec2(0.14, 0.86)) * vec2(1.15, 1.9)) * 2.8);
	col += vec3(0.025, 0.14, 0.135) * glow2;
	// Faint tactical grid fading softly toward center
	float gx = smoothstep(0.980, 1.0, fract(uv.x * 24.0));
	float gy = smoothstep(0.980, 1.0, fract(uv.y * 14.0));
	float edge_mask = smoothstep(0.18, 0.62, length(uv - vec2(0.5, 0.46)));
	col += vec3(0.036, 0.056, 0.078) * max(gx, gy) * (0.28 + 0.32 * edge_mask);
	// Soft vignette
	float vig = smoothstep(0.35, 1.08, length((uv - vec2(0.5, 0.5)) * vec2(1.35, 1.25)));
	col *= mix(1.0, 0.72, vig);
	COLOR = vec4(col, 1.0);
}
"""
	var bg_mat: ShaderMaterial = ShaderMaterial.new()
	bg_mat.shader = sh
	bg.material = bg_mat
	_root.add_child(bg)

	# Geometric hairline frame overlay
	var decor: FrameDecor = FrameDecor.new()
	decor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(decor)

	# Crisp top hairline & left accent stripe
	var top_band: ColorRect = ColorRect.new()
	top_band.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_band.offset_bottom = 3
	top_band.color = UITheme.ACCENT
	_root.add_child(top_band)

	var left_stripe: ColorRect = ColorRect.new()
	left_stripe.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_stripe.offset_right = 5
	left_stripe.color = UITheme.ACCENT
	_root.add_child(left_stripe)

	# Centered match header
	var center_vb: VBoxContainer = VBoxContainer.new()
	center_vb.set_anchors_preset(Control.PRESET_CENTER)
	center_vb.offset_left = -360
	center_vb.offset_right = 360
	center_vb.offset_top = -124
	center_vb.offset_bottom = 52
	center_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	center_vb.add_theme_constant_override("separation", 10)
	_root.add_child(center_vb)

	var pill_row: HBoxContainer = HBoxContainer.new()
	pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var badge: PanelContainer = PanelContainer.new()
	var bs: StyleBoxFlat = UITheme.panel_style(
		Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.14),
		Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.55),
		3, 1, 12, 3
	)
	badge.add_theme_stylebox_override("panel", bs)
	_mode_badge_lbl = UITheme.make_label("MATCH", 11, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	badge.add_child(_mode_badge_lbl)
	pill_row.add_child(badge)
	center_vb.add_child(pill_row)

	_title_lbl = UITheme.make_label("ASCENT", 78, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 5)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.45))
	_title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	center_vb.add_child(_title_lbl)

	var bar_row: HBoxContainer = HBoxContainer.new()
	bar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_row.add_theme_constant_override("separation", 6)
	var b_left: ColorRect = ColorRect.new()
	b_left.custom_minimum_size = Vector2(22, 2)
	b_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_left.color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.65)
	_accent_bar = ColorRect.new()
	_accent_bar.custom_minimum_size = Vector2(76, 3)
	_accent_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_accent_bar.color = UITheme.ACCENT
	var b_right: ColorRect = ColorRect.new()
	b_right.custom_minimum_size = Vector2(22, 2)
	b_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_right.color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.65)
	bar_row.add_child(b_left)
	bar_row.add_child(_accent_bar)
	bar_row.add_child(b_right)
	center_vb.add_child(bar_row)

	_subtitle_lbl = UITheme.make_label("PREPARING MATCH  •  PRELOADING ASSETS", 12, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 2)
	center_vb.add_child(_subtitle_lbl)

	# Bottom progress dock inside sleek translucent card strip
	var dock: MarginContainer = MarginContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -126
	dock.add_theme_constant_override("margin_left", 68)
	dock.add_theme_constant_override("margin_right", 68)
	dock.add_theme_constant_override("margin_bottom", 46)
	_root.add_child(dock)

	var dock_card: PanelContainer = PanelContainer.new()
	dock_card.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.055, 0.080, 0.118, 0.68),
		Color(0.32, 0.42, 0.54, 0.28),
		4, 1, 20, 14
	))
	dock.add_child(dock_card)

	var dock_vb: VBoxContainer = VBoxContainer.new()
	dock_vb.add_theme_constant_override("separation", 10)
	dock_card.add_child(dock_vb)

	var info_hb: HBoxContainer = HBoxContainer.new()
	info_hb.add_theme_constant_override("separation", 12)
	dock_vb.add_child(info_hb)

	var dot: ColorRect = ColorRect.new()
	dot.custom_minimum_size = Vector2(6, 6)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UITheme.ACCENT_TEAL
	info_hb.add_child(dot)

	_status_lbl = UITheme.make_label("Initializing...", 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_hb.add_child(_status_lbl)

	_pct_lbl = UITheme.make_label("0%", 20, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY_SEMI, 1)
	info_hb.add_child(_pct_lbl)

	_bar_track = Control.new()
	_bar_track.custom_minimum_size = Vector2(0, 6)
	_bar_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track_bg: Panel = Panel.new()
	track_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	track_bg.add_theme_stylebox_override("panel", UITheme.panel_style(
		Color(0.09, 0.125, 0.175, 0.92),
		Color(0.30, 0.39, 0.50, 0.34),
		2, 1, 0, 0
	))
	_bar_track.add_child(track_bg)

	_bar_fill = ColorRect.new()
	_bar_fill.anchor_left = 0.0
	_bar_fill.anchor_top = 0.0
	_bar_fill.anchor_bottom = 1.0
	_bar_fill.anchor_right = 0.0
	_bar_fill.offset_top = 1
	_bar_fill.offset_bottom = -1
	_bar_fill.offset_left = 1
	_bar_fill.color = UITheme.ACCENT
	_bar_track.add_child(_bar_fill)

	_bar_tip = ColorRect.new()
	_bar_tip.anchor_left = 0.0
	_bar_tip.anchor_right = 0.0
	_bar_tip.anchor_top = 0.0
	_bar_tip.anchor_bottom = 1.0
	_bar_tip.offset_left = -3
	_bar_tip.offset_right = 2
	_bar_tip.offset_top = -1
	_bar_tip.offset_bottom = 1
	_bar_tip.color = Color(1.0, 0.88, 0.82, 0.95)
	_bar_track.add_child(_bar_tip)

	dock_vb.add_child(_bar_track)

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
	_pulse_time = 0.0

	var map_disp: String = MapRegistry.get_map_display_name(GameState.map_name).to_upper()
	var mode_disp: String = GameEnums.mode_name(GameState.game_mode).to_upper()
	if _mode_badge_lbl != null:
		_mode_badge_lbl.text = mode_disp
	_title_lbl.text = map_disp
	_subtitle_lbl.text = "DEPLOYING  •  PRELOADING TACTICAL ASSETS"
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
	_pulse_time += delta
	_display_progress = lerpf(_display_progress, _target_progress, clampf(delta * 14.0, 0.0, 1.0))
	if absf(_target_progress - _display_progress) < 0.005:
		_display_progress = _target_progress
	var p: float = clampf(_display_progress, 0.0, 1.0)
	if _bar_fill != null:
		_bar_fill.anchor_right = p
		_bar_fill.color = UITheme.ACCENT.lerp(UITheme.ACCENT_TEAL, smoothstep(0.65, 1.0, p))
	if _bar_tip != null:
		_bar_tip.anchor_left = p
		_bar_tip.anchor_right = p
		_bar_tip.visible = p > 0.015 and p < 0.995
	if _pct_lbl != null:
		_pct_lbl.text = "%d%%" % int(roundf(p * 100.0))
	if _accent_bar != null:
		_accent_bar.modulate.a = 0.72 + 0.28 * sin(_pulse_time * 4.2)

	match _stage:
		LoadStage.INIT:
			_step_init()
		LoadStage.TEXTURES:
			_step_textures()
		LoadStage.WEAPONS:
			_step_weapons()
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
		LoadStage.DONE:
			_finish()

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
	if _assets_preloaded_once:
		_set_status("Loading map...", 0.72)
		_stage = LoadStage.SCENE_LOAD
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
	_set_status("Preloading weapon models... (%d/%d)" % [_wpn_idx, total], 0.42 + frac * 0.20)
	if _wpn_idx >= total:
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
