class_name ModeBanner
extends Control

signal banner_hovered(banner: ModeBanner)
signal banner_unhovered(banner: ModeBanner)
signal banner_selected(banner: ModeBanner)

const BANNER_SHADER_CODE: String = """
shader_type canvas_item;

uniform float hover_t : hint_range(0.0, 1.0) = 0.0;
uniform vec4 accent_color : source_color = vec4(1.0, 0.275, 0.333, 1.0);
uniform vec2 rect_size = vec2(180.0, 480.0);
uniform vec2 tex_size = vec2(512.0, 768.0);
uniform float notch_px = 40.0;
uniform float top_clip_px = 0.0;
uniform float side_inset_px = 4.0;
uniform float has_tex = 0.0;
uniform float sheen_phase = 0.0;

void fragment() {
	vec2 px = UV * rect_size;
	float w = max(1.0, rect_size.x);
	float h = max(1.0, rect_size.y);

	// Side inset mask so crisp vertical borders frame the artwork
	float left_d = px.x - side_inset_px;
	float right_d = (w - side_inset_px) - px.x;
	float top_d = px.y - top_clip_px;

	// Pointed bottom V-chevron silhouette: sides meet at bottom center (w * 0.5, h)
	float nx = abs(px.x - w * 0.5) / max(1.0, w * 0.5 - side_inset_px);
	float bottom_y = h - notch_px * nx;
	float bot_d = bottom_y - px.y;

	float edge_d = min(min(left_d, right_d), min(top_d, bot_d));
	float mask = smoothstep(-0.75, 0.75, edge_d);
	if (mask <= 0.001) {
		discard;
	}

	vec3 col;
	if (has_tex > 0.5) {
		// Cover-fit UVs preserving 2:3 aspect ratio without stretching
		float rect_aspect = w / h;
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

		// Grayscale monolith state when unhovered
		float luma = dot(raw, vec3(0.299, 0.587, 0.114));
		float mono = pow(clamp(luma, 0.0, 1.0), 1.08) * 0.56;
		vec3 gray_col = vec3(mono * 0.94, mono * 0.97, mono * 1.02) + vec3(0.025, 0.028, 0.034);

		// Vibrant saturated state when hovered
		float sat_boost = 1.22;
		vec3 viv = mix(vec3(luma), raw, sat_boost);
		viv = clamp(viv * 1.12, 0.0, 1.0);
		// Subtle accent wash at top & bottom corners so mode color owns the frame
		float vert_rim = smoothstep(0.62, 1.0, abs(UV.y - 0.45) * 1.45);
		viv = mix(viv, viv * 0.65 + accent_color.rgb * 0.42, vert_rim * 0.48);
		viv += accent_color.rgb * 0.06;

		col = mix(gray_col, viv, hover_t);
	} else {
		// Graceful dark gradient fallback if PNG isn't present yet
		vec3 dark_top = mix(vec3(0.10, 0.11, 0.13), accent_color.rgb * 0.24 + vec3(0.07), hover_t);
		vec3 dark_bot = mix(vec3(0.045, 0.05, 0.06), accent_color.rgb * 0.12 + vec3(0.03), hover_t);
		col = mix(dark_top, dark_bot, UV.y);
	}

	// Dark top & bottom readability gradient (stronger at bottom for divider/title)
	float top_shade = smoothstep(0.28, 0.0, UV.y) * mix(0.45, 0.28, hover_t);
	float bot_shade = smoothstep(0.56, 0.96, UV.y) * mix(0.76, 0.64, hover_t);
	col *= (1.0 - max(top_shade, bot_shade));

	// Subtle side edge darkening to give vertical monolithic depth
	float side_ao = smoothstep(0.55, 1.0, nx) * 0.28;
	col *= (1.0 - side_ao);

	// Crisp diagonal sheen sweep on hover
	float diag = (UV.x * 0.72 + UV.y * 0.45) - mix(-0.35, 1.35, sheen_phase);
	float sheen = smoothstep(0.11, 0.0, abs(diag)) * hover_t * 0.14 * (1.0 - step(0.99, sheen_phase));
	col += mix(vec3(1.0), accent_color.rgb, 0.35) * sheen;

	// Subtle inner color glow right along the bottom V-edge when hovered
	float v_glow = smoothstep(26.0, 0.0, bot_d) * hover_t * 0.42;
	col += accent_color.rgb * v_glow;

	COLOR = vec4(col, mask);
}
"""

var mode_id: int = GameEnums.GameModeType.COMPETITIVE
var mode_title: String = "COMPETITIVE"
var mode_tag: String = "DEFUSE"
var mode_subtitle: String = "Bomb Plant & Defuse"
var slot_code: String = "03"
var accent_color: Color = Color(1.0, 0.275, 0.333)
var image_path: String = ""
var banner_height: float = 520.0
var notch_height: float = 36.0
var is_selected: bool = false

var _hover_t: float = 0.0
var _sheen_phase: float = 0.0
var _is_hovered: bool = false
var _tween: Tween = null
var _sheen_tween: Tween = null
var _texture: Texture2D = null

var _visual_root: Control = null
var _under_glow: _BannerUnderGlow = null
var _art_rect: TextureRect = null
var _art_mat: ShaderMaterial = null
var _fallback_art: _BannerFallback = null
var _chrome_overlay: _BannerChrome = null
var _title_plate: Control = null
var _hover_title_lbl: Label = null
var _hover_sub_lbl: Label = null
var _quiet_title_lbl: Label = null
var _launch_hint_lbl: Label = null
var _crest_lbl: Label = null
static var _texture_cache: Dictionary = {}
static var _banner_shader_cache: Shader = null

var _tag_style: StyleBoxFlat = null
var _tag_lbl: Label = null
var _tag_panel: PanelContainer = null

static func _get_banner_shader() -> Shader:
	if _banner_shader_cache == null:
		_banner_shader_cache = Shader.new()
		_banner_shader_cache.code = BANNER_SHADER_CODE
	return _banner_shader_cache

static func prewarm_shader() -> void:
	_get_banner_shader()

static func load_banner_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _texture_cache.has(res_path):
		return _texture_cache[res_path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		var res: Resource = load(res_path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_texture_cache[res_path] = tex
	return tex

func configure(config: Dictionary) -> void:
	mode_id = int(config.get("mode_id", GameEnums.GameModeType.COMPETITIVE))
	mode_title = str(config.get("title", "MODE"))
	mode_tag = str(config.get("tag", ""))
	mode_subtitle = str(config.get("subtitle", ""))
	slot_code = str(config.get("code", "01"))
	accent_color = config.get("accent", UITheme.ACCENT) as Color
	image_path = str(config.get("image_path", ""))
	banner_height = float(config.get("height", 460.0))
	notch_height = float(config.get("notch_height", 34.0))
	custom_minimum_size = Vector2(148.0, banner_height)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL

func get_texture() -> Texture2D:
	if _texture == null and not image_path.is_empty():
		_texture = load_banner_texture(image_path)
	return _texture

func reload_artwork() -> void:
	_texture = load_banner_texture(image_path)
	if _art_rect != null and _art_mat != null:
		if _texture != null:
			_art_rect.texture = _texture
			_art_mat.set_shader_parameter("tex_size", Vector2(_texture.get_width(), _texture.get_height()))
			_art_mat.set_shader_parameter("has_tex", 1.0)
			if _fallback_art != null:
				_fallback_art.visible = false
		else:
			_art_mat.set_shader_parameter("has_tex", 0.0)
			if _fallback_art != null:
				_fallback_art.visible = true

func set_selected(selected: bool) -> void:
	is_selected = selected
	if _chrome_overlay != null:
		_chrome_overlay.selected = selected
		_chrome_overlay.queue_redraw()

func _ready() -> void:
	_texture = load_banner_texture(image_path)
	_build_layers()
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	resized.connect(_sync_layout)
	call_deferred("_sync_layout")
	_apply_visual_state(0.0)

func _build_layers() -> void:
	# Stationary outer hit box, animated inner visual container so hover lift never flickers
	_visual_root = Control.new()
	_visual_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual_root)

	# 1. Under-glow / drop fade extending below the pointed bottom V-tip
	_under_glow = _BannerUnderGlow.new()
	_under_glow.accent_color = accent_color
	_under_glow.notch_height = notch_height
	_visual_root.add_child(_under_glow)

	# 2. Clipped artwork layer with grayscale -> vibrant hover shader
	_art_mat = ShaderMaterial.new()
	_art_mat.shader = _get_banner_shader()
	_art_mat.set_shader_parameter("accent_color", accent_color)
	_art_mat.set_shader_parameter("notch_px", notch_height)
	_art_mat.set_shader_parameter("top_clip_px", 10.0)
	_art_mat.set_shader_parameter("side_inset_px", 4.0)
	_art_mat.set_shader_parameter("hover_t", 0.0)
	_art_mat.set_shader_parameter("sheen_phase", 0.0)

	_art_rect = TextureRect.new()
	_art_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_art_rect.material = _art_mat
	if _texture != null:
		_art_rect.texture = _texture
		_art_mat.set_shader_parameter("tex_size", Vector2(_texture.get_width(), _texture.get_height()))
		_art_mat.set_shader_parameter("has_tex", 1.0)
	else:
		# Blank 1x1 texture so shader still runs and clips cleanly
		var empty_img: Image = Image.create(2, 2, false, Image.FORMAT_RGBA8)
		empty_img.fill(Color(0.08, 0.09, 0.11, 1.0))
		_art_rect.texture = ImageTexture.create_from_image(empty_img)
		_art_mat.set_shader_parameter("tex_size", Vector2(2.0, 2.0))
		_art_mat.set_shader_parameter("has_tex", 0.0)
	_visual_root.add_child(_art_rect)

	# 3. Procedural geometric silhouette fallback (only visible if PNG missing)
	_fallback_art = _BannerFallback.new()
	_fallback_art.mode_id = mode_id
	_fallback_art.accent_color = accent_color
	_fallback_art.notch_height = notch_height
	_fallback_art.visible = (_texture == null)
	_visual_root.add_child(_fallback_art)

	# 4. Crisp borders, top crest tab, side stripes, chevron watermark, V-edge trim & bottom pip
	_chrome_overlay = _BannerChrome.new()
	_chrome_overlay.accent_color = accent_color
	_chrome_overlay.notch_height = notch_height
	_visual_root.add_child(_chrome_overlay)

	# 5. Top crest code label ("01".."05")
	_crest_lbl = UITheme.make_label(slot_code, 10, Color(0.72, 0.75, 0.78, 0.90), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	_crest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual_root.add_child(_crest_lbl)

	# 6. Tag pill centered on the lower-third divider bar
	_tag_panel = PanelContainer.new()
	_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_lbl = UITheme.make_label(mode_tag, 10, Color(0.76, 0.79, 0.82), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_panel.add_child(_tag_lbl)
	_visual_root.add_child(_tag_panel)

	# 7. Quiet muted title below the divider (visible when unhovered, fades out cleanly on hover)
	_quiet_title_lbl = UITheme.make_label(mode_title, 18, Color(0.68, 0.71, 0.75, 0.88), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 2)
	_quiet_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_text_shadow(_quiet_title_lbl, 0.85, 0, 2)
	_visual_root.add_child(_quiet_title_lbl)

	# 7b. Crisp small launch cue swapping into the quiet title slot on hover (no duplicate title)
	_launch_hint_lbl = UITheme.make_label("CLICK TO PLAY", 10, Color(1.0, 1.0, 1.0, 0.94), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 3)
	_launch_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_text_shadow(_launch_hint_lbl, 0.90, 0, 1)
	_launch_hint_lbl.modulate.a = 0.0
	_visual_root.add_child(_launch_hint_lbl)

	# 8. Oversized bold hover mode title plate centered in banner (pops vividly on hover)
	_title_plate = Control.new()
	_title_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_bg: ColorRect = ColorRect.new()
	plate_bg.name = "PlateBg"
	plate_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	plate_bg.color = Color(0.035, 0.040, 0.050, 0.84)
	plate_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_plate.add_child(plate_bg)

	var top_line: ColorRect = ColorRect.new()
	top_line.name = "TopLine"
	top_line.anchor_left = 0.0
	top_line.anchor_right = 1.0
	top_line.offset_top = 0.0
	top_line.offset_bottom = 2.0
	top_line.color = accent_color
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_plate.add_child(top_line)

	var bot_line: ColorRect = ColorRect.new()
	bot_line.name = "BotLine"
	bot_line.anchor_left = 0.0
	bot_line.anchor_right = 1.0
	bot_line.anchor_top = 1.0
	bot_line.anchor_bottom = 1.0
	bot_line.offset_top = -2.0
	bot_line.offset_bottom = 0.0
	bot_line.color = accent_color
	bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_plate.add_child(bot_line)

	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_hover_title_lbl = UITheme.make_label(mode_title, 26, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 2)
	_hover_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_title_lbl.clip_text = false
	UITheme.apply_text_shadow(_hover_title_lbl, 0.92, 0, 2)
	title_vb.add_child(_hover_title_lbl)

	_hover_sub_lbl = UITheme.make_label(mode_subtitle.to_upper(), 9, accent_color.lightened(0.28), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	_hover_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_vb.add_child(_hover_sub_lbl)

	_title_plate.add_child(title_vb)
	_visual_root.add_child(_title_plate)

func _sync_layout() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 20.0 or h < 40.0:
		return

	if _art_mat != null:
		_art_mat.set_shader_parameter("rect_size", Vector2(w, h))
		_art_mat.set_shader_parameter("notch_px", notch_height)

	if _under_glow != null:
		_under_glow.position = Vector2(-12.0, h - notch_height - 6.0)
		_under_glow.size = Vector2(w + 24.0, notch_height + 54.0)
		_under_glow.queue_redraw()

	if _chrome_overlay != null:
		_chrome_overlay.size = Vector2(w, h)
		_chrome_overlay.queue_redraw()

	if _fallback_art != null:
		_fallback_art.size = Vector2(w, h)
		_fallback_art.queue_redraw()

	if _crest_lbl != null:
		_crest_lbl.size = Vector2(36.0, 16.0)
		_crest_lbl.position = Vector2((w - 36.0) * 0.5, 4.0)

	var divider_y: float = h - notch_height - 56.0
	if _tag_panel != null:
		var ps: Vector2 = _tag_panel.get_combined_minimum_size()
		_tag_panel.size = ps
		_tag_panel.position = Vector2((w - ps.x) * 0.5, divider_y - ps.y * 0.5)

	if _quiet_title_lbl != null:
		var q_size: int = clampi(int(w * 0.115), 15, 22)
		UITheme.apply_font(_quiet_title_lbl, UITheme.FontRole.DISPLAY, q_size, 2)
		_quiet_title_lbl.size = Vector2(w - 12.0, 30.0)
		_quiet_title_lbl.position = Vector2(6.0, divider_y + 12.0)

	if _launch_hint_lbl != null:
		_launch_hint_lbl.size = Vector2(w - 16.0, 20.0)
		_launch_hint_lbl.position = Vector2(8.0, divider_y + 18.0)

	if _title_plate != null:
		var plate_h: float = 60.0
		var max_center_y: float = divider_y - 16.0 - plate_h * 0.5
		var plate_cy: float = minf(h * 0.61, max_center_y)
		_title_plate.position = Vector2(6.0, plate_cy - plate_h * 0.5)
		_title_plate.size = Vector2(w - 12.0, plate_h)
		if _hover_title_lbl != null:
			var t_size: int = clampi(int(w * 0.132), 18, 25)
			var t_spacing: int = 2
			if mode_title.length() >= 10:
				t_size = clampi(int(w * 0.112), 16, 21)
				t_spacing = 1
			UITheme.apply_font(_hover_title_lbl, UITheme.FontRole.DISPLAY, t_size, t_spacing)

func _apply_visual_state(t: float) -> void:
	_hover_t = t
	if _art_mat != null:
		_art_mat.set_shader_parameter("hover_t", t)
	if _chrome_overlay != null:
		_chrome_overlay.hover_t = t
		_chrome_overlay.queue_redraw()
	if _under_glow != null:
		_under_glow.hover_t = t
		_under_glow.queue_redraw()
	if _fallback_art != null:
		_fallback_art.hover_t = t
		_fallback_art.queue_redraw()

	# Smooth vertical lift on hover without shifting hit rect
	if _visual_root != null:
		_visual_root.position.y = lerpf(0.0, -10.0, t)

	# Crest badge text color
	if _crest_lbl != null:
		_crest_lbl.add_theme_color_override("font_color", Color(0.70, 0.73, 0.76, 0.85).lerp(Color(0.05, 0.06, 0.08, 1.0), t))

	# Tag pill style transitions from muted slate to bright accent fill
	if _tag_panel != null and _tag_lbl != null:
		if _tag_style == null:
			_tag_style = StyleBoxFlat.new()
			_tag_style.set_border_width_all(1)
			_tag_style.set_corner_radius_all(0)
			_tag_style.anti_aliasing = false
			_tag_style.content_margin_left = 9
			_tag_style.content_margin_right = 9
			_tag_style.content_margin_top = 2
			_tag_style.content_margin_bottom = 2
			_tag_panel.add_theme_stylebox_override("panel", _tag_style)
		var bg_idle: Color = Color(0.09, 0.10, 0.12, 0.96)
		var bg_hov: Color = accent_color
		_tag_style.bg_color = bg_idle.lerp(bg_hov, t)
		_tag_style.border_color = Color(0.45, 0.48, 0.52, 0.65).lerp(accent_color.lightened(0.28), t)
		_tag_lbl.add_theme_color_override("font_color", Color(0.72, 0.75, 0.78).lerp(Color(0.05, 0.06, 0.08), t))

	# Quiet title fades out completely on hover so there is zero duplicate label;
	# subtle launch cue fades into the slot below the tag pill
	if _quiet_title_lbl != null:
		_quiet_title_lbl.modulate.a = clampf(1.0 - t * 2.2, 0.0, 1.0)
		_quiet_title_lbl.visible = _quiet_title_lbl.modulate.a > 0.01

	if _launch_hint_lbl != null:
		_launch_hint_lbl.modulate.a = smoothstep(0.35, 1.0, t)
		_launch_hint_lbl.visible = _launch_hint_lbl.modulate.a > 0.01

	if _title_plate != null:
		_title_plate.modulate.a = smoothstep(0.08, 0.92, t)
		_title_plate.visible = t > 0.02
		var sc_y: float = lerpf(0.72, 1.0, t)
		_title_plate.pivot_offset = _title_plate.size * 0.5
		_title_plate.scale = Vector2(1.0, sc_y)

func _on_mouse_entered() -> void:
	_is_hovered = true
	AudioManager.play_2d("buy_hover", -20.0, randf_range(0.98, 1.04))
	_animate_hover(1.0)
	_trigger_sheen()
	banner_hovered.emit(self)

func _on_mouse_exited() -> void:
	_is_hovered = false
	_animate_hover(0.0)
	banner_unhovered.emit(self)

func _animate_hover(target: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_CUBIC)
	_tween.set_ease(Tween.EASE_OUT)
	var dur: float = 0.16 if target > _hover_t else 0.14
	_tween.tween_method(_apply_visual_state, _hover_t, target, dur)

func _trigger_sheen() -> void:
	if _sheen_tween != null and _sheen_tween.is_valid():
		_sheen_tween.kill()
	_sheen_phase = 0.0
	_sheen_tween = create_tween()
	_sheen_tween.tween_method(func(v: float) -> void:
		_sheen_phase = v
		if _art_mat != null:
			_art_mat.set_shader_parameter("sheen_phase", v)
	, 0.0, 1.0, 0.36)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_2d("ui_click", -8.0)
			banner_selected.emit(self)
			accept_event()
	elif event.is_action_pressed("ui_accept"):
		AudioManager.play_2d("ui_click", -8.0)
		banner_selected.emit(self)
		accept_event()

# Subtle vertical glow / shadow beneath the pointed bottom chevron
class _BannerUnderGlow extends Control:
	var accent_color: Color = Color.RED
	var notch_height: float = 34.0
	var hover_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 10.0 or h < 10.0:
			return
		var col_base: Color = Color(0.0, 0.0, 0.0, 0.42).lerp(Color(accent_color.r, accent_color.g, accent_color.b, 0.32), hover_t)
		var steps: int = 10
		var band_h: float = (h - notch_height * 0.4) / float(steps)
		var inset_base: float = 12.0
		for i: int in range(steps):
			var frac: float = float(i) / float(steps)
			var alpha: float = col_base.a * pow(1.0 - frac, 1.9)
			var y0: float = frac * (h - notch_height * 0.4)
			var spread: float = frac * lerpf(4.0, 10.0, hover_t)
			var pts: PackedVector2Array = PackedVector2Array([
				Vector2(inset_base - spread, y0),
				Vector2(w * 0.5, y0 + notch_height * 0.85),
				Vector2(w - inset_base + spread, y0),
				Vector2(w - inset_base + spread, y0 + band_h + 1.0),
				Vector2(w * 0.5, y0 + notch_height * 0.85 + band_h + 1.0),
				Vector2(inset_base - spread, y0 + band_h + 1.0),
			])
			draw_colored_polygon(pts, Color(col_base.r, col_base.g, col_base.b, alpha))

# Clean procedural vector emblem silhouette if a banner PNG is missing on disk
class _BannerFallback extends Control:
	var mode_id: int = 0
	var accent_color: Color = Color.RED
	var notch_height: float = 34.0
	var hover_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 40.0 or h < 80.0:
			return
		var c: Vector2 = Vector2(w * 0.5, h * 0.40)
		var r: float = minf(w, h) * 0.28
		var ink: Color = Color(0.55, 0.58, 0.62, 0.28).lerp(accent_color.lightened(0.20), hover_t)
		var ink_dim: Color = Color(0.35, 0.38, 0.42, 0.16).lerp(Color(accent_color.r, accent_color.g, accent_color.b, 0.35), hover_t)
		draw_circle(c, r * 1.15, Color(ink.r, ink.g, ink.b, 0.06 + hover_t * 0.10))
		match mode_id:
			GameEnums.GameModeType.COMPETITIVE:
				# Spike diamond silhouette
				var pts: PackedVector2Array = PackedVector2Array([
					c + Vector2(0.0, -r * 1.1),
					c + Vector2(r * 0.65, 0.0),
					c + Vector2(0.0, r * 1.1),
					c + Vector2(-r * 0.65, 0.0),
				])
				draw_colored_polygon(pts, ink_dim)
				draw_polyline(pts + PackedVector2Array([pts[0]]), ink, 2.0, true)
			GameEnums.GameModeType.DEATHMATCH:
				# Crossed blades / reticle
				draw_line(c + Vector2(-r, -r), c + Vector2(r, r), ink, 3.0)
				draw_line(c + Vector2(r, -r), c + Vector2(-r, r), ink, 3.0)
				draw_arc(c, r * 0.72, 0.0, TAU, 24, ink_dim, 2.0)
			GameEnums.GameModeType.PRACTICE:
				# Concentric bullseye target
				draw_arc(c, r, 0.0, TAU, 28, ink, 2.0)
				draw_arc(c, r * 0.6, 0.0, TAU, 24, ink, 2.0)
				draw_circle(c, r * 0.22, ink)
			GameEnums.GameModeType.SKIRMISH:
				# Twin opposing chevrons
				draw_polyline(PackedVector2Array([c + Vector2(-r * 0.9, -r * 0.5), c + Vector2(-r * 0.15, 0.0), c + Vector2(-r * 0.9, r * 0.5)]), ink, 3.0)
				draw_polyline(PackedVector2Array([c + Vector2(r * 0.9, -r * 0.5), c + Vector2(r * 0.15, 0.0), c + Vector2(r * 0.9, r * 0.5)]), ink, 3.0)
			_:
				# Quick play stacked lightning chevrons
				for i: int in range(3):
					var oy: float = float(i - 1) * (r * 0.48)
					draw_polyline(PackedVector2Array([
						c + Vector2(-r * 0.72, oy + r * 0.22),
						c + Vector2(0.0, oy - r * 0.22),
						c + Vector2(r * 0.72, oy + r * 0.22),
					]), ink, 2.5)

# Crisp architectural frame chrome drawn over the clipped banner artwork
class _BannerChrome extends Control:
	var accent_color: Color = Color.RED
	var notch_height: float = 34.0
	var hover_t: float = 0.0
	var selected: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w < 20.0 or h < 40.0:
			return

		var gray_border: Color = Color(0.38, 0.41, 0.45, 0.62)
		var gray_dim: Color = Color(0.24, 0.27, 0.31, 0.50)
		var gray_crest: Color = Color(0.22, 0.24, 0.28, 0.95)
		var bright: Color = accent_color
		var bright_hi: Color = accent_color.lightened(0.28)

		var border_col: Color = gray_border.lerp(bright, hover_t)
		var stripe_col: Color = Color(0.85, 0.88, 0.92, 0.08).lerp(Color(bright.r, bright.g, bright.b, 0.45), hover_t)
		var crest_col: Color = gray_crest.lerp(bright, hover_t)
		var border_w: float = lerpf(1.2, 2.6, hover_t)

		var side_x_l: float = 4.0
		var side_x_r: float = w - 4.0
		var top_y: float = 10.0
		var corner_y: float = h - notch_height
		var tip: Vector2 = Vector2(w * 0.5, h)

		# Subtle chevron watermark lines near upper-mid zone
		var wm_col: Color = Color(0.85, 0.88, 0.92, 0.045).lerp(Color(bright.r, bright.g, bright.b, 0.14), hover_t)
		for i: int in range(3):
			var cy: float = 48.0 + float(i) * 26.0
			draw_polyline(PackedVector2Array([
				Vector2(18.0, cy + 12.0),
				Vector2(w * 0.5, cy),
				Vector2(w - 18.0, cy + 12.0),
			]), wm_col, 1.0, false)

		# Subtle vertical inner edge stripes
		draw_line(Vector2(10.0, top_y + 12.0), Vector2(10.0, corner_y - 12.0), stripe_col, 1.0)
		draw_line(Vector2(w - 10.0, top_y + 12.0), Vector2(w - 10.0, corner_y - 12.0), stripe_col, 1.0)

		# Outer sharp metallic banner outline (including bottom V-cutout)
		var outline: PackedVector2Array = PackedVector2Array([
			Vector2(side_x_l, top_y),
			Vector2(side_x_r, top_y),
			Vector2(side_x_r, corner_y),
			tip,
			Vector2(side_x_l, corner_y),
			Vector2(side_x_l, top_y),
		])
		draw_polyline(outline, border_col, border_w, true)

		# Crisp top accent bar
		var top_bar_col: Color = Color(0.32, 0.35, 0.39, 0.95).lerp(bright_hi, hover_t)
		draw_rect(Rect2(side_x_l - 1.0, top_y - 3.0, (side_x_r - side_x_l) + 2.0, 5.0), top_bar_col, true)

		# Centered notched crest tab at the very top
		var tab_hw: float = 24.0
		var tab_h: float = 19.0
		var tab_pts: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.5 - tab_hw, 0.0),
			Vector2(w * 0.5 + tab_hw, 0.0),
			Vector2(w * 0.5 + tab_hw - 6.0, tab_h),
			Vector2(w * 0.5 - tab_hw + 6.0, tab_h),
		])
		draw_colored_polygon(tab_pts, crest_col)
		draw_polyline(tab_pts + PackedVector2Array([tab_pts[0]]), border_col, 1.2, true)

		# Lower-third horizontal divider bar behind the tag pill
		var divider_y: float = h - notch_height - 56.0
		var div_col: Color = Color(0.55, 0.58, 0.62, 0.45).lerp(bright_hi, hover_t)
		draw_line(Vector2(side_x_l + 6.0, divider_y), Vector2(side_x_r - 6.0, divider_y), div_col, lerpf(1.0, 2.0, hover_t))

		# Bold bottom V-chevron trim along BOTH diagonal edges
		var v_trim_col: Color = gray_dim.lerp(bright_hi, hover_t)
		var v_trim_w: float = lerpf(3.0, 5.0, hover_t)
		draw_line(Vector2(side_x_l, corner_y), tip, v_trim_col, v_trim_w, true)
		draw_line(Vector2(side_x_r, corner_y), tip, v_trim_col, v_trim_w, true)

		# Inner parallel fine V-line
		var inner_offset: float = 11.0
		var inner_col: Color = Color(0.55, 0.58, 0.62, 0.22).lerp(Color(bright_hi.r, bright_hi.g, bright_hi.b, 0.72), hover_t)
		draw_line(
			Vector2(side_x_l + 6.0, corner_y - inner_offset),
			Vector2(w * 0.5, h - inner_offset - 2.0),
			inner_col,
			1.0,
			true
		)
		draw_line(
			Vector2(side_x_r - 6.0, corner_y - inner_offset),
			Vector2(w * 0.5, h - inner_offset - 2.0),
			inner_col,
			1.0,
			true
		)

		# Tiny inverted diamond pip near the bottom tip
		var pip_c: Vector2 = Vector2(w * 0.5, h - 18.0)
		var pip_r: float = lerpf(3.5, 5.0, hover_t)
		var pip_pts: PackedVector2Array = PackedVector2Array([
			pip_c + Vector2(0.0, -pip_r),
			pip_c + Vector2(pip_r, 0.0),
			pip_c + Vector2(0.0, pip_r),
			pip_c + Vector2(-pip_r, 0.0),
		])
		var pip_col: Color = Color(0.45, 0.48, 0.52, 0.72).lerp(Color.WHITE, hover_t)
		draw_colored_polygon(pip_pts, pip_col)

		# Subtle unselected-but-active selection marker dot just above the V-tip when not hovered
		if selected and hover_t < 0.25:
			var sel_col: Color = Color(accent_color.r, accent_color.g, accent_color.b, (1.0 - hover_t * 3.0) * 0.75)
			draw_line(Vector2(w * 0.5 - 16.0, h - notch_height - 9.0), Vector2(w * 0.5 + 16.0, h - notch_height - 9.0), sel_col, 2.0)
