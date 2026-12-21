class_name GameHUD
extends CanvasLayer

signal resume_requested
signal respawn_requested
signal settings_requested
signal return_to_lobby_requested
signal quit_to_menu_requested
signal rematch_requested
signal spectate_next_requested
signal spectate_prev_requested

# Carbon & Chalk palette (sharp matte tactical aesthetic)
const C_CARBON: Color = Color(0.043, 0.051, 0.063, 1.0)      # #0B0D10
const C_CARBON_ELEV: Color = Color(0.067, 0.078, 0.098, 1.0) # #111419
const C_CARBON_ROW: Color = Color(0.090, 0.106, 0.133, 1.0)  # #171B22
const C_CHALK: Color = Color(0.941, 0.929, 0.902, 1.0)       # #F0EDE6
const C_ASH: Color = Color(0.557, 0.588, 0.627, 1.0)         # #8E96A0
const C_GRAPHITE: Color = Color(0.329, 0.361, 0.400, 1.0)    # #545C66
const C_CORAL: Color = Color(1.0, 0.275, 0.333, 1.0)         # #FF4655 (enemy / danger / focal / urgent)
const C_JADE: Color = Color(0.196, 0.831, 0.612, 1.0)        # #32D49C (ally / ready / credits / positive)
const C_AMBER: Color = Color(0.910, 0.722, 0.294, 1.0)       # #E8B84B (objective / bomb / warning)

var crosshair: CrosshairUI
var kill_indicator: KillIndicatorUI
var minimap: MinimapUI
var purchase_menu: PurchaseMenu
var smoke_tablet: SmokeTabletUI
var net_stats: NetStatsOverlay

# Top bar (flat architectural matte carbon strip + hairline team rules)
var _top_bar: Control
var _top_bar_bg: Control
var _bl_panel: Control
var _br_panel: Control
var _callout_pill: PanelContainer
var _practice_panel: PanelContainer
var _att_score_lbl: Label
var _def_score_lbl: Label
var _timer_lbl: Label
var _phase_lbl: Label
var _obj_status_pill: PanelContainer
var _obj_status_lbl: Label
var _callout_lbl: Label

# Minimal corner FPS + Ping micro-counter
var _fps_ping_lbl: Label
var _fps_accum: float = 0.35
var _last_hud_mm_h: float = -1.0
var _last_minimal_hud: bool = false
var _last_show_fps: bool = false
var _last_show_net: bool = false
var _aimbot_lbl: Label
var _last_aimbot_on: bool = false
var _last_aimbot_key: String = ""

# Bottom bar (floating tabular numerals + razor-thin meters)
var _hp_lbl: Label
var _hp_bar_fill: ColorRect
var _hp_bar_track: Control
var _armor_lbl: Label
var _armor_icon: BuyIcon
var _credits_lbl: Label
var _weapon_lbl: Label
var _ammo_lbl: Label
var _reserve_lbl: Label
var _ammo_sep_lbl: Label
var _ammo_glyph: Control
var _util_lbl: Label
var _ability_wrap: Control
var _ability_bar: HBoxContainer
var _ability_slots: Dictionary = {} # utype -> {panel, icon, keycap, key, pips, underline, color, max, last_sig}
var _ability_hint_pill: PanelContainer
var _ability_hint_lbl: Label

# Screen-space subtle feedback overlays
var _damage_vignette: TextureRect
var _heal_rect: TextureRect
var _damage_flash_alpha: float = 0.0
var _armor_break_flash: float = 0.0
var _hp_pulse_time: float = 0.0
var _ammo_pulse_time: float = 0.0
var _timer_pulse_time: float = 0.0
var _hp_pop: float = 0.0

# Right-side tactical loadout strip
var _loadout_strip: Control
var _loadout_line_gfx: Control
var _loadout_bomb_banner: PanelContainer
var _loadout_slots: Array[Dictionary] = [] # [slot3(melee), slot2(secondary), slot1(primary)]
var _last_loadout_sig: String = ""

# Center overlays
var objective_progress: ObjectiveProgressUI
var _blast_overlay: Control
var _blast_timer: float = 0.0
var _blast_duration: float = 1.45
var _blast_intensity: float = 1.0
var _banner_wrap: Control
var _banner_top_line: ColorRect
var _banner_bot_line: ColorRect
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _banner_duration: float = 3.0
var _kill_feed: VBoxContainer
var _flash_rect: ColorRect
var _flash_mat: ShaderMaterial
var _smoke_rect: ColorRect
var _damage_report_panel: PanelContainer
var _damage_report_lbl: Label
var _spectator_panel: PanelContainer
var _spectator_lbl: Label
var _scoreboard_panel: PanelContainer
var _scoreboard_rows: VBoxContainer
var _pause_panel: Control
var _pause_respawn_btn: Button
var _results_panel: PanelContainer
var _results_accent: ColorRect
var _results_title: Label
var _results_body: Label
var _practice_lbl: Label
var _prompt_pill: PanelContainer
var _prompt_lbl: Label

var _feed_entries: Array[Dictionary] = []
var _hud_gameplay_visible: bool = true
var _crosshair_suppressed: bool = false

# Dirty-check caches to eliminate redundant layout/text churn
var _last_hp: int = -1
var _last_armor: int = -1
var _last_credits: int = -1
var _last_weapon: String = ""
var _last_mag: int = -1
var _last_res: int = -1
var _last_mag_max: int = 1
var _last_inf: bool = false
var _last_att: int = -1
var _last_def: int = -1
var _last_sec: int = -1
var _last_phase: String = ""
var _last_obj: String = ""
var _last_callout: String = ""
var _last_prompt: String = ""
var _last_practice: String = ""
var _last_flash: float = -1.0
var _last_flash_uv: Vector2 = Vector2(-10.0, -10.0)
var _last_hp_low: bool = false
var _last_ammo_low: bool = false
var _last_ammo_empty: bool = false
var _last_timer_urgent: bool = false
var _last_timer_planted: bool = false
var _last_ability_hint: String = ""

# Pre-cached shared gradient textures
static var _grad_br_tex: ImageTexture = null
static var _grad_banner_tex: ImageTexture = null
static var _vignette_dmg_tex: ImageTexture = null
static var _vignette_heal_tex: ImageTexture = null

static func _setting_bool(key: String, fallback: bool = false) -> bool:
	var v: Variant = SettingsManager.get(key)
	return bool(v) if v != null else fallback

static func _flat_box(
	bg: Color,
	border: Color = Color(0.0, 0.0, 0.0, 0.0),
	bw: int = 0,
	pad_h: int = 0,
	pad_v: int = 0,
	radius: int = 0
) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.shadow_size = 0
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

static func _hairline(a: float = 0.16) -> Color:
	return Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, a)

func _ready() -> void:
	layer = 5
	_ensure_textures()
	_build_hud()
	_sync_layout_from_settings(true)
	SettingsManager.settings_changed.connect(_on_settings_changed)

func _on_settings_changed() -> void:
	_refresh_ability_key_labels()
	_sync_layout_from_settings(true)

static func _ensure_textures() -> void:
	if _grad_br_tex != null:
		return
	_grad_br_tex = UITheme.make_linear_gradient_texture(
		96, 4, Color(0.043, 0.051, 0.063, 0.0), Color(0.043, 0.051, 0.063, 0.44), true
	)
	var b_img: Image = Image.create(128, 4, false, Image.FORMAT_RGBA8)
	for x: int in range(128):
		var u: float = absf((float(x) / 127.0) * 2.0 - 1.0)
		var a: float = pow(maxf(0.0, 1.0 - u), 1.8) * 0.78
		var col: Color = Color(0.043, 0.051, 0.063, a)
		for y: int in range(4):
			b_img.set_pixel(x, y, col)
	_grad_banner_tex = ImageTexture.create_from_image(b_img)
	_vignette_dmg_tex = UITheme.make_radial_vignette_texture(96, Color(0.95, 0.18, 0.22, 1.0), 0.46, 1.08, 2.0)
	_vignette_heal_tex = UITheme.make_radial_vignette_texture(96, Color(0.196, 0.831, 0.612, 1.0), 0.50, 1.08, 1.9)

func _refresh_ability_key_labels() -> void:
	for ut_v: Variant in _ability_slots.keys():
		var ut: int = int(ut_v)
		var info: Dictionary = _ability_slots[ut] as Dictionary
		var klbl: Label = info.get("key", null) as Label
		if klbl != null:
			klbl.text = GameEnums.utility_key_label(ut)

func _sync_layout_from_settings(force: bool = false) -> void:
	if minimap != null:
		minimap.apply_settings()
	var mm_h: float = minimap.size.y if minimap != null else 174.0
	var is_min: bool = _setting_bool("minimal_hud", false)
	var show_fps: bool = _setting_bool("show_fps_counter", false)
	var show_net: bool = SettingsManager.show_net_stats
	var aimbot_on: bool = _setting_bool("aimbot_enabled", false)
	var aimbot_key: String = SettingsManager.get_keybind_label("toggle_aimbot")

	if not force and absf(mm_h - _last_hud_mm_h) < 0.5 and is_min == _last_minimal_hud and show_fps == _last_show_fps and show_net == _last_show_net and aimbot_on == _last_aimbot_on and aimbot_key == _last_aimbot_key:
		return

	_last_hud_mm_h = mm_h
	_last_minimal_hud = is_min
	_last_show_fps = show_fps
	_last_show_net = show_net
	_last_aimbot_on = aimbot_on
	_last_aimbot_key = aimbot_key

	# Dynamically anchor callout & practice panel cleanly below scaled minimap
	if _callout_pill != null:
		_callout_pill.position = Vector2(14.0, 14.0 + mm_h + 6.0)
		if is_min:
			var empty_s: StyleBoxEmpty = StyleBoxEmpty.new()
			empty_s.content_margin_left = 1
			empty_s.content_margin_right = 1
			empty_s.content_margin_top = 1
			empty_s.content_margin_bottom = 1
			_callout_pill.add_theme_stylebox_override("panel", empty_s)
		else:
			var call_s: StyleBoxFlat = _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78), _hairline(0.16), 0, 8, 3, 0)
			call_s.border_width_left = 2
			call_s.border_color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.78)
			_callout_pill.add_theme_stylebox_override("panel", call_s)
	if _practice_panel != null:
		_practice_panel.position = Vector2(14.0, 14.0 + mm_h + 32.0)

	# Respect minimal_hud for verbose ability hint pill
	if _ability_hint_pill != null:
		_ability_hint_pill.visible = _hud_gameplay_visible and not is_min and not _last_ability_hint.is_empty()

	# Coordinate top-right stack: FPS micro-counter -> NetStats -> Aimbot badge -> Kill feed
	if _fps_ping_lbl != null:
		_fps_ping_lbl.visible = _hud_gameplay_visible and show_fps
		if show_fps:
			_fps_accum = 0.35
	var aimbot_top: float = 10.0
	if show_net and show_fps:
		aimbot_top = 92.0
	elif show_net:
		aimbot_top = 72.0
	elif show_fps:
		aimbot_top = 28.0
	if _aimbot_lbl != null:
		_aimbot_lbl.text = "AIMBOT ON [%s]" % aimbot_key
		_aimbot_lbl.offset_top = aimbot_top
		_aimbot_lbl.offset_bottom = aimbot_top + 16.0
		_aimbot_lbl.visible = _hud_gameplay_visible and aimbot_on
	if _kill_feed != null:
		var kf_top: float = 16.0
		if show_net and show_fps:
			kf_top = 100.0
		elif show_net:
			kf_top = 78.0
		elif show_fps:
			kf_top = 36.0
		if aimbot_on:
			kf_top = maxf(kf_top, aimbot_top + 22.0)
		_kill_feed.offset_top = kf_top
		_kill_feed.offset_bottom = kf_top + 220.0

func _build_hud() -> void:
	var app_theme: Theme = UITheme.build_app_theme()

	# Inside-smoke atmospheric haze overlay
	_smoke_rect = ColorRect.new()
	_smoke_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_smoke_rect.color = Color(0.11, 0.14, 0.18, 0.0)
	_smoke_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_smoke_rect)

	# Full-screen starburst flash overlay
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color.WHITE
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.visible = false
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = get_flash_shader()
	_flash_rect.material = _flash_mat
	add_child(_flash_rect)

	# Subtle radial edge damage / low-HP vignette
	_damage_vignette = TextureRect.new()
	_damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.texture = _vignette_dmg_tex
	_damage_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_damage_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_damage_vignette.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_vignette)

	# Subtle radial jade heal pulse
	_heal_rect = TextureRect.new()
	_heal_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_heal_rect.texture = _vignette_heal_tex
	_heal_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_heal_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_heal_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_heal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heal_rect)

	crosshair = CrosshairUI.new()
	add_child(crosshair)

	kill_indicator = KillIndicatorUI.new()
	add_child(kill_indicator)

	# Minimap top-left
	minimap = MinimapUI.new()
	minimap.position = Vector2(14, 14)
	add_child(minimap)

	# Callout strip below minimap (flat matte, 0px corners, left mint-jade tick)
	_callout_pill = PanelContainer.new()
	_callout_pill.position = Vector2(14, 194)
	_callout_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var call_s: StyleBoxFlat = _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78), _hairline(0.16), 0, 8, 3, 0)
	call_s.border_width_left = 2
	call_s.border_color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.78)
	_callout_pill.add_theme_stylebox_override("panel", call_s)
	_callout_lbl = UITheme.make_label("", 11, C_CHALK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_callout_lbl, 0.65, 0, 1)
	_callout_pill.add_child(_callout_lbl)
	_callout_pill.visible = false
	add_child(_callout_pill)

	# Practice stats compact flat matte block
	_practice_panel = PanelContainer.new()
	_practice_panel.position = Vector2(14, 220)
	_practice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prac_s: StyleBoxFlat = _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.80), _hairline(0.16), 1, 10, 6, 0)
	prac_s.border_width_left = 2
	prac_s.border_color = Color(C_AMBER.r, C_AMBER.g, C_AMBER.b, 0.82)
	_practice_panel.add_theme_stylebox_override("panel", prac_s)
	_practice_lbl = UITheme.make_label("", 11, C_AMBER, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 0)
	_practice_lbl.add_theme_constant_override("line_spacing", 3)
	_practice_panel.add_child(_practice_lbl)
	_practice_panel.visible = false
	add_child(_practice_panel)

	# Top center scoreboard strip (flat matte carbon plate + razor hairline team rules)
	_top_bar = Control.new()
	_top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_bar.offset_left = -280
	_top_bar.offset_right = 280
	_top_bar.offset_top = 8
	_top_bar.offset_bottom = 78
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top_bar)

	_top_bar_bg = Control.new()
	_top_bar_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_top_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar_bg.draw.connect(_draw_top_bar_bg)
	_top_bar.add_child(_top_bar_bg)

	var top_vb: VBoxContainer = VBoxContainer.new()
	top_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_vb.alignment = BoxContainer.ALIGNMENT_BEGIN
	top_vb.add_theme_constant_override("separation", 4)
	top_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(top_vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.custom_minimum_size = Vector2(0, 38)
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override("separation", 24)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(top_hb)

	_att_score_lbl = UITheme.make_label("0", 24, C_JADE, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY, 1)
	_att_score_lbl.custom_minimum_size = Vector2(44, 0)
	UITheme.apply_text_shadow(_att_score_lbl, 0.55, 0, 1)

	_timer_lbl = UITheme.make_label("1:40", 26, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	_timer_lbl.custom_minimum_size = Vector2(88, 0)
	UITheme.apply_text_shadow(_timer_lbl, 0.60, 0, 1)

	_def_score_lbl = UITheme.make_label("0", 24, C_CORAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 1)
	_def_score_lbl.custom_minimum_size = Vector2(44, 0)
	UITheme.apply_text_shadow(_def_score_lbl, 0.55, 0, 1)

	top_hb.add_child(_att_score_lbl)
	top_hb.add_child(_timer_lbl)
	top_hb.add_child(_def_score_lbl)

	var sub_hb: HBoxContainer = HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.add_theme_constant_override("separation", 8)
	sub_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(sub_hb)

	_phase_lbl = UITheme.make_label("", 10, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	UITheme.apply_text_shadow(_phase_lbl, 0.70, 0, 1)
	sub_hb.add_child(_phase_lbl)

	_obj_status_pill = PanelContainer.new()
	_obj_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_status_pill.visible = false
	var obj_s: StyleBoxFlat = _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.86), Color(C_AMBER.r, C_AMBER.g, C_AMBER.b, 0.56), 1, 7, 1, 0)
	_obj_status_pill.add_theme_stylebox_override("panel", obj_s)
	_obj_status_lbl = UITheme.make_label("", 9, C_AMBER, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	_obj_status_pill.add_child(_obj_status_lbl)
	sub_hb.add_child(_obj_status_pill)

	# QoL: Minimal corner FPS + Ping micro-counter (top-right, zero box border clutter)
	_fps_ping_lbl = UITheme.make_label("", 10, Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.80), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI, 1)
	_fps_ping_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_ping_lbl.offset_left = -220
	_fps_ping_lbl.offset_right = -14
	_fps_ping_lbl.offset_top = 10
	_fps_ping_lbl.offset_bottom = 26
	_fps_ping_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_text_shadow(_fps_ping_lbl, 0.65, 0, 1)
	_fps_ping_lbl.visible = false
	add_child(_fps_ping_lbl)

	# Aimbot status indicator (top-right, visible only while enabled)
	_aimbot_lbl = UITheme.make_label("", 10, C_CORAL, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	_aimbot_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_aimbot_lbl.offset_left = -220
	_aimbot_lbl.offset_right = -14
	_aimbot_lbl.offset_top = 10
	_aimbot_lbl.offset_bottom = 26
	_aimbot_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_text_shadow(_aimbot_lbl, 0.72, 0, 1)
	_aimbot_lbl.visible = false
	add_child(_aimbot_lbl)

	# Kill feed top-right (flat horizontal rows, thin right status tick, inline weapon/HS)
	_kill_feed = VBoxContainer.new()
	_kill_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kill_feed.offset_left = -380
	_kill_feed.offset_right = -14
	_kill_feed.offset_top = 16
	_kill_feed.offset_bottom = 236
	_kill_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_feed.add_theme_constant_override("separation", 3)
	add_child(_kill_feed)

	# Bottom left: Clean floating Armor + Display HP + razor 2px HP bar
	_bl_panel = Control.new()
	_bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bl_panel.offset_left = 0
	_bl_panel.offset_right = 290
	_bl_panel.offset_top = -96
	_bl_panel.offset_bottom = 0
	_bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bl_panel)

	var bl_vb: VBoxContainer = VBoxContainer.new()
	bl_vb.anchor_left = 0.0
	bl_vb.anchor_right = 1.0
	bl_vb.anchor_top = 1.0
	bl_vb.anchor_bottom = 1.0
	bl_vb.offset_left = 24
	bl_vb.offset_right = -24
	bl_vb.offset_top = -80
	bl_vb.offset_bottom = -16
	bl_vb.alignment = BoxContainer.ALIGNMENT_END
	bl_vb.add_theme_constant_override("separation", 3)
	bl_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bl_panel.add_child(bl_vb)

	var bl_hb: HBoxContainer = HBoxContainer.new()
	bl_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	bl_hb.add_theme_constant_override("separation", 12)
	bl_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_vb.add_child(bl_hb)

	var shield_wrap: HBoxContainer = HBoxContainer.new()
	shield_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shield_wrap.add_theme_constant_override("separation", 4)
	shield_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_icon = BuyIcon.new()
	_armor_icon.setup("shield_heavy", Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.85), 1.0, 1.0)
	_armor_icon.custom_minimum_size = Vector2(18, 20)
	shield_wrap.add_child(_armor_icon)
	_armor_lbl = UITheme.make_label("0", 20, C_CHALK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 0)
	_armor_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_armor_lbl, 0.62, 0, 1)
	shield_wrap.add_child(_armor_lbl)
	bl_hb.add_child(shield_wrap)

	_hp_lbl = UITheme.make_label("100", 48, C_CHALK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 1)
	_hp_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_hp_lbl, 0.65, 0, 1)
	bl_hb.add_child(_hp_lbl)

	# Razor-thin 2px HP meter bar
	_hp_bar_track = Control.new()
	_hp_bar_track.custom_minimum_size = Vector2(148, 2)
	_hp_bar_track.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hp_bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track_bg: ColorRect = ColorRect.new()
	track_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track_bg.color = _hairline(0.18)
	track_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_track.add_child(track_bg)
	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.anchor_left = 0.0
	_hp_bar_fill.anchor_right = 1.0
	_hp_bar_fill.anchor_top = 0.0
	_hp_bar_fill.anchor_bottom = 1.0
	_hp_bar_fill.color = C_CHALK
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_track.add_child(_hp_bar_fill)
	bl_vb.add_child(_hp_bar_track)

	# Bottom right: Subtle edge wash + Floating Ammo + 3-tick glyph + Credits
	_br_panel = Control.new()
	_br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_br_panel.offset_left = -290
	_br_panel.offset_right = 0
	_br_panel.offset_top = -96
	_br_panel.offset_bottom = 0
	_br_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_br_panel)

	var br_bg: TextureRect = TextureRect.new()
	br_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	br_bg.texture = _grad_br_tex
	br_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	br_bg.stretch_mode = TextureRect.STRETCH_SCALE
	br_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_panel.add_child(br_bg)

	var br_vb: VBoxContainer = VBoxContainer.new()
	br_vb.anchor_left = 0.0
	br_vb.anchor_right = 1.0
	br_vb.anchor_top = 1.0
	br_vb.anchor_bottom = 1.0
	br_vb.offset_left = 20
	br_vb.offset_right = -24
	br_vb.offset_top = -84
	br_vb.offset_bottom = -16
	br_vb.alignment = BoxContainer.ALIGNMENT_END
	br_vb.add_theme_constant_override("separation", 1)
	br_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_panel.add_child(br_vb)

	var br_top: HBoxContainer = HBoxContainer.new()
	br_top.alignment = BoxContainer.ALIGNMENT_END
	br_top.add_theme_constant_override("separation", 8)
	br_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_lbl = UITheme.make_label("Classic", 11, C_ASH)
	_weapon_lbl.visible = false

	_ammo_lbl = UITheme.make_label("12", 44, C_CHALK, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY, 1)
	_ammo_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	UITheme.apply_text_shadow(_ammo_lbl, 0.65, 0, 1)

	_ammo_glyph = Control.new()
	_ammo_glyph.custom_minimum_size = Vector2(13, 18)
	_ammo_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ammo_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_glyph.draw.connect(_draw_ammo_glyph)

	_ammo_sep_lbl = UITheme.make_label("/", 18, Color(C_ASH.r, C_ASH.g, C_ASH.b, 0.55), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY_SEMI, 0)
	_ammo_sep_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_ammo_sep_lbl, 0.55, 0, 1)

	_reserve_lbl = UITheme.make_label("36", 22, Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.78), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 0)
	_reserve_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_reserve_lbl, 0.60, 0, 1)

	br_top.add_child(_weapon_lbl)
	br_top.add_child(_ammo_lbl)
	br_top.add_child(_ammo_glyph)
	br_top.add_child(_ammo_sep_lbl)
	br_top.add_child(_reserve_lbl)
	br_vb.add_child(br_top)

	_credits_lbl = UITheme.make_label("¤ 800", 12, Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.90), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_credits_lbl, 0.60, 0, 1)
	br_vb.add_child(_credits_lbl)

	_util_lbl = UITheme.make_label("", 11, C_ASH)
	_util_lbl.visible = false
	br_vb.add_child(_util_lbl)

	# Right-side tactical vertical loadout strip
	_build_loadout_strip()

	# Precision radial objective progress ring
	objective_progress = ObjectiveProgressUI.new()
	add_child(objective_progress)

	# Restrained shockwave blast overlay triggered on bomb detonation
	_blast_overlay = Control.new()
	_blast_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blast_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blast_overlay.draw.connect(_draw_blast_overlay)
	add_child(_blast_overlay)

	# Bottom-center flat sharp ability bar (0px tiles, thin bottom active bar, flat pips)
	_ability_wrap = Control.new()
	_ability_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ability_wrap.offset_left = -180
	_ability_wrap.offset_right = 180
	_ability_wrap.offset_top = -94
	_ability_wrap.offset_bottom = 0
	_ability_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ability_wrap)

	_ability_bar = HBoxContainer.new()
	_ability_bar.anchor_left = 0.0
	_ability_bar.anchor_right = 1.0
	_ability_bar.anchor_top = 1.0
	_ability_bar.anchor_bottom = 1.0
	_ability_bar.offset_top = -80
	_ability_bar.offset_bottom = -14
	_ability_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_ability_bar.add_theme_constant_override("separation", 8)
	_ability_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_wrap.add_child(_ability_bar)

	var abil_defs: Array[Array] = [
		[GameEnums.UtilityType.SMOKE, GameEnums.utility_key_label(GameEnums.UtilityType.SMOKE), "util_smoke", C_CHALK],
		[GameEnums.UtilityType.FLASH, GameEnums.utility_key_label(GameEnums.UtilityType.FLASH), "util_flash", C_CHALK],
		[GameEnums.UtilityType.MOLLY, GameEnums.utility_key_label(GameEnums.UtilityType.MOLLY), "util_molly", C_CHALK],
		[GameEnums.UtilityType.HEAL, GameEnums.utility_key_label(GameEnums.UtilityType.HEAL), "util_heal", C_JADE],
	]
	for ad: Array in abil_defs:
		var ut: int = int(ad[0])
		var kstr: String = str(ad[1])
		var iid: String = str(ad[2])
		var acol: Color = ad[3] as Color
		var max_c: int = GameEnums.utility_max_charges(ut)

		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(58, 64)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", _make_ability_slot_style(false, true))

		var svb: VBoxContainer = VBoxContainer.new()
		svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.alignment = BoxContainer.ALIGNMENT_END
		svb.add_theme_constant_override("separation", 4)
		slot.add_child(svb)

		var aicon: BuyIcon = BuyIcon.new()
		aicon.setup(iid, acol, 1.0, 1.0)
		aicon.custom_minimum_size = Vector2(24, 24)
		aicon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		svb.add_child(aicon)

		var pip_hb: HBoxContainer = HBoxContainer.new()
		pip_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pip_hb.add_theme_constant_override("separation", 3)
		var pips: Array[PanelContainer] = []
		var pw: int = 8 if max_c >= 3 else (12 if max_c == 2 else 22)
		for _pi: int in range(max_c):
			var pr: PanelContainer = PanelContainer.new()
			pr.custom_minimum_size = Vector2(pw, 3)
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pr.add_theme_stylebox_override("panel", _make_pip_style(false, false))
			pip_hb.add_child(pr)
			pips.append(pr)
		svb.add_child(pip_hb)

		var underline: ColorRect = ColorRect.new()
		underline.custom_minimum_size = Vector2(46, 2)
		underline.color = _hairline(0.24)
		underline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(underline)

		# Flat keycap label (no nested 3D border box)
		var kc: PanelContainer = PanelContainer.new()
		kc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		kc.add_theme_stylebox_override("panel", _make_flat_keycap_style(false, true))
		var k_lbl: Label = UITheme.make_label(kstr, 9, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
		kc.add_child(k_lbl)
		svb.add_child(kc)

		_ability_bar.add_child(slot)
		_ability_slots[ut] = {
			"panel": slot,
			"icon": aicon,
			"keycap": kc,
			"key": k_lbl,
			"pips": pips,
			"underline": underline,
			"color": acol,
			"max": max_c,
			"last_sig": "",
		}

	# Equipped ability crosshair hint (flat matte bar, hidden when minimal_hud)
	var ab_hint_cc: CenterContainer = CenterContainer.new()
	ab_hint_cc.set_anchors_preset(Control.PRESET_CENTER)
	ab_hint_cc.offset_left = -320
	ab_hint_cc.offset_right = 320
	ab_hint_cc.offset_top = 108
	ab_hint_cc.offset_bottom = 132
	ab_hint_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ab_hint_cc)

	_ability_hint_pill = PanelContainer.new()
	_ability_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_hint_pill.visible = false
	_ability_hint_pill.add_theme_stylebox_override("panel", _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78), _hairline(0.14), 1, 10, 3, 0))
	_ability_hint_lbl = UITheme.make_label("", 10, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	_ability_hint_pill.add_child(_ability_hint_lbl)
	ab_hint_cc.add_child(_ability_hint_pill)

	# Context prompt (flat matte strip, sharp amber hairline, zero shadow)
	var prompt_cc: CenterContainer = CenterContainer.new()
	prompt_cc.set_anchors_preset(Control.PRESET_CENTER)
	prompt_cc.offset_left = -320
	prompt_cc.offset_right = 320
	prompt_cc.offset_top = 56
	prompt_cc.offset_bottom = 84
	prompt_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt_cc)

	_prompt_pill = PanelContainer.new()
	_prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_pill.visible = false
	_prompt_pill.add_theme_stylebox_override("panel", _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.86), Color(C_AMBER.r, C_AMBER.g, C_AMBER.b, 0.58), 1, 12, 3, 0))
	_prompt_lbl = UITheme.make_label("", 11, C_AMBER, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	_prompt_pill.add_child(_prompt_lbl)
	prompt_cc.add_child(_prompt_pill)

	# Announcement banner (matte obsidian horizontal strip + razor 1px hairlines)
	_banner_wrap = Control.new()
	_banner_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_wrap.offset_left = -420
	_banner_wrap.offset_right = 420
	_banner_wrap.offset_top = 94
	_banner_wrap.offset_bottom = 154
	_banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.visible = false
	add_child(_banner_wrap)

	var b_bg: TextureRect = TextureRect.new()
	b_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b_bg.texture = _grad_banner_tex
	b_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b_bg.stretch_mode = TextureRect.STRETCH_SCALE
	b_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.add_child(b_bg)

	_banner_top_line = ColorRect.new()
	_banner_top_line.anchor_left = 0.24
	_banner_top_line.anchor_right = 0.76
	_banner_top_line.anchor_top = 0.0
	_banner_top_line.anchor_bottom = 0.0
	_banner_top_line.offset_bottom = 1.0
	_banner_top_line.color = _hairline(0.32)
	_banner_top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.add_child(_banner_top_line)

	_banner_bot_line = ColorRect.new()
	_banner_bot_line.anchor_left = 0.24
	_banner_bot_line.anchor_right = 0.76
	_banner_bot_line.anchor_top = 1.0
	_banner_bot_line.anchor_bottom = 1.0
	_banner_bot_line.offset_top = -1.0
	_banner_bot_line.color = _hairline(0.32)
	_banner_bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.add_child(_banner_bot_line)

	_banner_lbl = UITheme.make_label("", 34, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 4)
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_text_shadow(_banner_lbl, 0.55, 0, 1)
	_banner_wrap.add_child(_banner_lbl)

	# Damage report (flat sharp matte carbon panel, 1px hairline + 2px top coral accent)
	_damage_report_panel = PanelContainer.new()
	_damage_report_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_damage_report_panel.offset_left = -286
	_damage_report_panel.offset_right = -14
	_damage_report_panel.offset_top = -125
	_damage_report_panel.offset_bottom = 86
	_damage_report_panel.visible = false
	_damage_report_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dr_style: StyleBoxFlat = _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.90), _hairline(0.18), 1, 16, 14, 0)
	_damage_report_panel.add_theme_stylebox_override("panel", dr_style)
	add_child(_damage_report_panel)
	var dr_vb: VBoxContainer = VBoxContainer.new()
	dr_vb.add_theme_constant_override("separation", 8)
	var dr_acc: ColorRect = ColorRect.new()
	dr_acc.custom_minimum_size = Vector2(0, 2)
	dr_acc.color = C_CORAL
	dr_vb.add_child(dr_acc)
	dr_vb.add_child(UITheme.make_label("COMBAT REPORT", 10, C_ASH, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	dr_vb.add_child(UITheme.make_divider(false, 0.16, C_CHALK))
	_damage_report_lbl = UITheme.make_label("", 12, C_CHALK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	_damage_report_lbl.add_theme_constant_override("line_spacing", 4)
	dr_vb.add_child(_damage_report_lbl)
	_damage_report_panel.add_child(dr_vb)

	# Spectator bar (flat sharp matte strip)
	_spectator_panel = PanelContainer.new()
	_spectator_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectator_panel.offset_left = -240
	_spectator_panel.offset_right = 240
	_spectator_panel.offset_top = -142
	_spectator_panel.offset_bottom = -102
	_spectator_panel.visible = false
	_spectator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spectator_panel.add_theme_stylebox_override("panel", _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.88), _hairline(0.24), 1, 18, 7, 0))
	add_child(_spectator_panel)
	_spectator_lbl = UITheme.make_label("SPECTATING", 12, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	_spectator_panel.add_child(_spectator_lbl)

	# Scoreboard (TAB) — sharp flat matte architectural overlay with hairline row dividers
	_scoreboard_panel = PanelContainer.new()
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.offset_left = -404
	_scoreboard_panel.offset_right = 404
	_scoreboard_panel.offset_top = -248
	_scoreboard_panel.offset_bottom = 248
	_scoreboard_panel.visible = false
	_scoreboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_panel.add_theme_stylebox_override("panel", _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.94), _hairline(0.22), 1, 24, 20, 0))
	add_child(_scoreboard_panel)
	var sb_vb: VBoxContainer = VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 10)
	var sb_top_bar: HBoxContainer = HBoxContainer.new()
	sb_top_bar.add_theme_constant_override("separation", 0)
	var sb_l_acc: ColorRect = ColorRect.new()
	sb_l_acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_l_acc.custom_minimum_size = Vector2(0, 2)
	sb_l_acc.color = C_JADE
	var sb_r_acc: ColorRect = ColorRect.new()
	sb_r_acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_r_acc.custom_minimum_size = Vector2(0, 2)
	sb_r_acc.color = C_CORAL
	sb_top_bar.add_child(sb_l_acc)
	sb_top_bar.add_child(sb_r_acc)
	sb_vb.add_child(sb_top_bar)
	sb_vb.add_child(UITheme.make_label("SCOREBOARD", 22, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 4))
	_scoreboard_rows = VBoxContainer.new()
	_scoreboard_rows.add_theme_constant_override("separation", 0)
	sb_vb.add_child(_scoreboard_rows)
	_scoreboard_panel.add_child(sb_vb)

	# Match Results Screen (flat matte carbon, 0px corners, 2px top accent rule)
	_results_panel = PanelContainer.new()
	_results_panel.theme = app_theme
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -310
	_results_panel.offset_right = 310
	_results_panel.offset_top = -188
	_results_panel.offset_bottom = 188
	_results_panel.visible = false
	_results_panel.add_theme_stylebox_override("panel", _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.95), _hairline(0.24), 1, 28, 24, 0))
	add_child(_results_panel)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 14)
	_results_accent = ColorRect.new()
	_results_accent.custom_minimum_size = Vector2(0, 2)
	_results_accent.color = C_CORAL
	rv.add_child(_results_accent)
	_results_title = UITheme.make_label("MATCH COMPLETE", 38, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 4)
	_results_body = UITheme.make_label("", 13, C_ASH, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY_MEDIUM)
	_results_body.add_theme_constant_override("line_spacing", 5)
	rv.add_child(_results_title)
	rv.add_child(UITheme.make_divider(false, 0.16, C_CHALK))
	rv.add_child(_results_body)
	var rb_row: HBoxContainer = HBoxContainer.new()
	rb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rb_row.add_theme_constant_override("separation", 10)
	var rematch_b: Button = UITheme.make_button("PLAY AGAIN", true, 40)
	rematch_b.focus_mode = Control.FOCUS_NONE
	rematch_b.custom_minimum_size = Vector2(146, 40)
	rematch_b.pressed.connect(func() -> void: rematch_requested.emit())
	var lobby_b: Button = UITheme.make_button("LOBBY", false, 40)
	lobby_b.focus_mode = Control.FOCUS_NONE
	lobby_b.custom_minimum_size = Vector2(116, 40)
	lobby_b.pressed.connect(func() -> void: return_to_lobby_requested.emit())
	var menu_b: Button = UITheme.make_button("MAIN MENU", false, 40)
	menu_b.focus_mode = Control.FOCUS_NONE
	menu_b.custom_minimum_size = Vector2(128, 40)
	menu_b.pressed.connect(func() -> void: quit_to_menu_requested.emit())
	rb_row.add_child(rematch_b)
	rb_row.add_child(lobby_b)
	rb_row.add_child(menu_b)
	rv.add_child(rb_row)
	_results_panel.add_child(rv)

	# Pause menu (flat sharp matte carbon panel, generous padding, zero drop shadow)
	_pause_panel = Control.new()
	_pause_panel.theme = app_theme
	_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	var pdim: ColorRect = ColorRect.new()
	pdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pdim.color = Color(0.02, 0.024, 0.03, 0.72)
	_pause_panel.add_child(pdim)
	var pc: CenterContainer = CenterContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(pc)
	var pp: PanelContainer = PanelContainer.new()
	pp.custom_minimum_size = Vector2(332, 316)
	pp.add_theme_stylebox_override("panel", _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.95), _hairline(0.24), 1, 26, 22, 0))
	pc.add_child(pp)
	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 10)
	var pp_accent: ColorRect = ColorRect.new()
	pp_accent.custom_minimum_size = Vector2(0, 2)
	pp_accent.color = C_CORAL
	pvb.add_child(pp_accent)
	var ptitle: Label = UITheme.make_label("PAUSED", 30, C_CHALK, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 5)
	pvb.add_child(ptitle)
	pvb.add_child(UITheme.make_label("ESC TO RESUME", 10, C_ASH, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2))
	pvb.add_child(UITheme.make_divider(false, 0.16, C_CHALK))
	var res_b: Button = UITheme.make_button("RESUME", true, 40)
	res_b.focus_mode = Control.FOCUS_NONE
	res_b.pressed.connect(func() -> void: resume_requested.emit())
	_pause_respawn_btn = UITheme.make_button("RESPAWN", false, 38)
	_pause_respawn_btn.focus_mode = Control.FOCUS_NONE
	_pause_respawn_btn.visible = GameState.is_offline_practice
	_pause_respawn_btn.pressed.connect(func() -> void: respawn_requested.emit())
	var set_b: Button = UITheme.make_button("SETTINGS", false, 38)
	set_b.focus_mode = Control.FOCUS_NONE
	set_b.pressed.connect(func() -> void: settings_requested.emit())
	var lob_b: Button = UITheme.make_button("RETURN TO LOBBY", false, 38)
	lob_b.focus_mode = Control.FOCUS_NONE
	lob_b.pressed.connect(func() -> void: return_to_lobby_requested.emit())
	var q_b: Button = UITheme.make_button("QUIT TO MENU", false, 38)
	q_b.focus_mode = Control.FOCUS_NONE
	q_b.pressed.connect(func() -> void: quit_to_menu_requested.emit())
	pvb.add_child(res_b)
	pvb.add_child(_pause_respawn_btn)
	pvb.add_child(set_b)
	pvb.add_child(lob_b)
	pvb.add_child(q_b)
	pp.add_child(pvb)
	add_child(_pause_panel)

	purchase_menu = PurchaseMenu.new()
	add_child(purchase_menu)

	smoke_tablet = SmokeTabletUI.new()
	add_child(smoke_tablet)

	net_stats = NetStatsOverlay.new()
	add_child(net_stats)

func _make_ability_slot_style(is_eq: bool, has_any: bool) -> StyleBoxFlat:
	var bg: Color = Color(C_CARBON_ELEV.r, C_CARBON_ELEV.g, C_CARBON_ELEV.b, 0.86) if is_eq else (Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.62) if has_any else Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.34))
	var bd: Color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.72) if is_eq else (_hairline(0.20) if has_any else _hairline(0.09))
	return _flat_box(bg, bd, 1, 5, 5, 0)

func _make_pip_style(filled: bool, is_eq: bool) -> StyleBoxFlat:
	var bg: Color = (C_JADE if is_eq else C_CHALK) if filled else Color(0.0, 0.0, 0.0, 0.0)
	var bd: Color = Color(0.0, 0.0, 0.0, 0.0) if filled else _hairline(0.32)
	return _flat_box(bg, bd, 0 if filled else 1, 0, 0, 0)

func _make_flat_keycap_style(is_eq: bool, has_any: bool) -> StyleBoxFlat:
	var bg: Color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.16) if is_eq else Color(0.0, 0.0, 0.0, 0.0)
	var bd: Color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.70) if is_eq else (_hairline(0.22) if has_any else _hairline(0.10))
	return _flat_box(bg, bd, 1, 5, 1, 0)

func _process(delta: float) -> void:
	# Update minimal FPS + Ping micro-counter
	if _fps_ping_lbl != null and _fps_ping_lbl.visible:
		_fps_accum += delta
		if _fps_accum >= 0.35:
			_fps_accum = 0.0
			var fps: int = int(Engine.get_frames_per_second())
			if GameState.is_offline_practice:
				_fps_ping_lbl.text = "%d FPS" % fps
			else:
				var ping: int = NetworkManager.diagnostics.ping_ms
				_fps_ping_lbl.text = "%d FPS  ·  %d ms" % [fps, ping]

	# Bomb detonation shockwave decay
	if _blast_timer > 0.0:
		_blast_timer = maxf(0.0, _blast_timer - delta)
		if _blast_overlay != null:
			_blast_overlay.queue_redraw()

	# Smooth banner fade-out over final 0.45s
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		if _banner_wrap != null:
			if _banner_timer <= 0.0:
				_banner_lbl.text = ""
				_banner_wrap.visible = false
				_banner_wrap.modulate.a = 1.0
			else:
				var fade_in: float = clampf((_banner_duration - _banner_timer) / 0.12, 0.0, 1.0)
				var fade_out: float = clampf(_banner_timer / 0.45, 0.0, 1.0)
				_banner_wrap.modulate.a = minf(fade_in, fade_out)

	# Damage flash & restrained low-HP pulse
	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * 2.4)
	if _armor_break_flash > 0.0:
		_armor_break_flash = maxf(0.0, _armor_break_flash - delta * 2.0)
		if _armor_lbl != null and _last_armor == 0:
			var ap_col: Color = Color(C_ASH.r, C_ASH.g, C_ASH.b, 0.55).lerp(C_CORAL, _armor_break_flash * 0.85)
			_armor_lbl.add_theme_color_override("font_color", ap_col)
			if _armor_icon != null:
				_armor_icon.set_tint(ap_col)

	var low_hp_pulse: float = 0.0
	if _last_hp_low and _last_hp > 0:
		_hp_pulse_time += delta * 5.0
		var p: float = 0.5 + 0.5 * sin(_hp_pulse_time)
		low_hp_pulse = 0.10 + 0.12 * p
		if _hp_lbl != null:
			_hp_lbl.add_theme_color_override("font_color", C_CORAL.lerp(C_CHALK, p * 0.25))
		if _hp_bar_fill != null:
			_hp_bar_fill.color = C_CORAL.lerp(Color(1.0, 0.55, 0.52, 1.0), p * 0.30)
	if _damage_vignette != null:
		var vig_a: float = clampf(maxf(_damage_flash_alpha * 0.52, low_hp_pulse), 0.0, 0.58)
		_damage_vignette.modulate.a = vig_a

	# Subtle HP damage pop decay
	if _hp_pop > 0.0 and _hp_lbl != null:
		_hp_pop = maxf(0.0, _hp_pop - delta * 5.0)
		var sc: float = 1.0 + _hp_pop * 0.08
		_hp_lbl.pivot_offset = _hp_lbl.size * 0.5
		_hp_lbl.scale = Vector2.ONE if _hp_pop <= 0.0 else Vector2(sc, sc)

	# Low/empty ammo pulse
	if (_last_ammo_low or _last_ammo_empty) and not _last_inf:
		_ammo_pulse_time += delta * (6.8 if _last_ammo_empty else 4.0)
		var ap: float = 0.5 + 0.5 * sin(_ammo_pulse_time)
		if _ammo_lbl != null:
			_ammo_lbl.add_theme_color_override("font_color", C_CORAL.lerp(C_CHALK, ap * (0.28 if _last_ammo_empty else 0.16)))

	# Urgent timer pulse (last 10s or planted device)
	if (_last_timer_urgent or _last_timer_planted) and _timer_lbl != null:
		_timer_pulse_time += delta * (5.8 if _last_timer_planted else 4.4)
		var tp: float = 0.5 + 0.5 * sin(_timer_pulse_time)
		_timer_lbl.add_theme_color_override("font_color", C_CORAL.lerp(C_CHALK, tp * 0.25))
		if _top_bar_bg != null:
			_top_bar_bg.queue_redraw()

	# Smooth kill feed fade-out
	var changed: bool = false
	for i: int in range(_feed_entries.size() - 1, -1, -1):
		var e: Dictionary = _feed_entries[i]
		e["t"] = float(e["t"]) - delta
		e["age"] = float(e.get("age", 0.0)) + delta
		var pill: Control = e.get("node", null) as Control
		if pill != null and is_instance_valid(pill):
			var age: float = float(e["age"])
			var rem: float = float(e["t"])
			pill.modulate.a = clampf(rem / 0.80, 0.0, 1.0) * clampf(age / 0.12, 0.0, 1.0)
		if float(e["t"]) <= 0.0:
			_feed_entries.remove_at(i)
			changed = true
	if changed:
		_rebuild_kill_feed()

func show_banner(text: String, duration: float = 3.0, color: Color = UITheme.TEXT_MAIN) -> void:
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", color)
	_banner_duration = maxf(0.25, duration)
	_banner_timer = _banner_duration
	if _banner_top_line != null:
		_banner_top_line.color = Color(color.r, color.g, color.b, 0.45)
	if _banner_bot_line != null:
		_banner_bot_line.color = Color(color.r, color.g, color.b, 0.45)
	if _banner_wrap != null:
		_banner_wrap.visible = not text.is_empty()
		_banner_wrap.modulate.a = 0.0 if not text.is_empty() else 1.0

func push_kill_feed(killer: String, weapon: String, victim: String, is_headshot: bool) -> void:
	_feed_entries.append({"k": killer, "w": weapon, "v": victim, "t": 5.5, "age": 0.0, "hs": is_headshot, "node": null})
	while _feed_entries.size() > 5:
		_feed_entries.pop_front()
	_rebuild_kill_feed()

func _rebuild_kill_feed() -> void:
	for c: Node in _kill_feed.get_children():
		c.queue_free()
	var local_name: String = SettingsManager.player_name
	for e: Dictionary in _feed_entries:
		var kname: String = str(e["k"])
		var vname: String = str(e["v"])
		var wname: String = str(e["w"]).to_upper()
		var is_hs: bool = bool(e["hs"])
		var is_sys: bool = (kname == "SYSTEM")
		var is_local_kill: bool = (kname == local_name and not local_name.is_empty())
		var is_local_death: bool = (vname == local_name and not local_name.is_empty())
		var is_self: bool = (kname == vname)

		var edge_col: Color = C_AMBER if is_sys else (C_CORAL if (is_local_death or is_hs) else (C_JADE if is_local_kill else _hairline(0.32)))
		var bg_col: Color = Color(0.11, 0.048, 0.055, 0.86) if is_local_death else (Color(0.045, 0.075, 0.068, 0.86) if is_local_kill else Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.80))

		# Clean flat horizontal strip + thin 2px right status tick (NO nested pills!)
		var row: PanelContainer = PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_SHRINK_END
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rs: StyleBoxFlat = _flat_box(bg_col, edge_col, 0, 10, 4, 0)
		rs.border_width_right = 2
		rs.border_color = edge_col
		row.add_theme_stylebox_override("panel", rs)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.alignment = BoxContainer.ALIGNMENT_END
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var k_col: Color = C_AMBER if is_sys else (C_JADE if is_local_kill else C_CHALK)
		hb.add_child(UITheme.make_label(kname, 11, k_col, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))

		var w_col: Color = C_AMBER if is_sys else C_ASH
		hb.add_child(UITheme.make_label(wname, 9, w_col, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1))

		if is_hs:
			hb.add_child(UITheme.make_label("HS", 9, C_CORAL, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1))

		var v_col: Color = C_CORAL if (is_local_death or is_self) else Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.72)
		hb.add_child(UITheme.make_label(vname, 11, v_col, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))

		row.add_child(hb)
		var rem: float = float(e["t"])
		var age: float = float(e.get("age", 0.0))
		row.modulate.a = clampf(rem / 0.80, 0.0, 1.0) * clampf(age / 0.12, 0.0, 1.0)
		e["node"] = row
		_kill_feed.add_child(row)

func _draw_top_bar_bg() -> void:
	if _top_bar_bg == null:
		return
	var w: float = _top_bar_bg.size.x
	var cx: float = w * 0.5
	var bar_h: float = 36.0
	var bar_y: float = 1.0
	var center_hw: float = 52.0
	var wing_w: float = 196.0
	var urg_t: float = (0.5 + 0.5 * sin(_timer_pulse_time)) if (_last_timer_urgent or _last_timer_planted) else 0.0

	# Subtle flat matte carbon wings fading gently outward
	_top_bar_bg.draw_polygon(
		PackedVector2Array([
			Vector2(cx - center_hw - wing_w, bar_y),
			Vector2(cx - center_hw, bar_y),
			Vector2(cx - center_hw, bar_y + bar_h),
			Vector2(cx - center_hw - wing_w, bar_y + bar_h),
		]),
		PackedColorArray([
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.0),
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78),
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78),
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.0),
		])
	)
	_top_bar_bg.draw_polygon(
		PackedVector2Array([
			Vector2(cx + center_hw, bar_y),
			Vector2(cx + center_hw + wing_w, bar_y),
			Vector2(cx + center_hw + wing_w, bar_y + bar_h),
			Vector2(cx + center_hw, bar_y + bar_h),
		]),
		PackedColorArray([
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78),
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.0),
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.0),
			Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.78),
		])
	)

	# Razor 1px team-colored top & bottom hairline rules fading gently outward
	var jade_hi: Color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.62)
	var jade_lo: Color = Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.0)
	_top_bar_bg.draw_polyline_colors(
		PackedVector2Array([Vector2(cx - center_hw - wing_w, bar_y + 0.5), Vector2(cx - center_hw, bar_y + 0.5)]),
		PackedColorArray([jade_lo, Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.30)]), 1.0, false
	)
	_top_bar_bg.draw_polyline_colors(
		PackedVector2Array([Vector2(cx - center_hw - wing_w, bar_y + bar_h - 0.5), Vector2(cx - center_hw, bar_y + bar_h - 0.5)]),
		PackedColorArray([jade_lo, jade_hi]), 1.0, false
	)

	var coral_hi: Color = Color(C_CORAL.r, C_CORAL.g, C_CORAL.b, 0.62)
	var coral_lo: Color = Color(C_CORAL.r, C_CORAL.g, C_CORAL.b, 0.0)
	_top_bar_bg.draw_polyline_colors(
		PackedVector2Array([Vector2(cx + center_hw, bar_y + 0.5), Vector2(cx + center_hw + wing_w, bar_y + 0.5)]),
		PackedColorArray([Color(C_CORAL.r, C_CORAL.g, C_CORAL.b, 0.30), coral_lo]), 1.0, false
	)
	_top_bar_bg.draw_polyline_colors(
		PackedVector2Array([Vector2(cx + center_hw, bar_y + bar_h - 0.5), Vector2(cx + center_hw + wing_w, bar_y + bar_h - 0.5)]),
		PackedColorArray([coral_hi, coral_lo]), 1.0, false
	)

	# Matte carbon center timer plate
	var center_col: Color = Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.88).lerp(Color(0.24, 0.06, 0.07, 0.92), urg_t * 0.65)
	_top_bar_bg.draw_rect(Rect2(cx - center_hw, bar_y, center_hw * 2.0, bar_h), center_col, true)

	# Razor 1px top & bottom rules + side separators
	var rule_col: Color = _hairline(0.28).lerp(C_CORAL, urg_t * 0.85)
	_top_bar_bg.draw_line(Vector2(cx - center_hw, bar_y + 0.5), Vector2(cx + center_hw, bar_y + 0.5), rule_col, 1.0)
	_top_bar_bg.draw_line(Vector2(cx - center_hw, bar_y + bar_h - 0.5), Vector2(cx + center_hw, bar_y + bar_h - 0.5), rule_col, 1.0)
	_top_bar_bg.draw_line(Vector2(cx - center_hw, bar_y + 1.0), Vector2(cx - center_hw, bar_y + bar_h - 1.0), _hairline(0.16), 1.0)
	_top_bar_bg.draw_line(Vector2(cx + center_hw, bar_y + 1.0), Vector2(cx + center_hw, bar_y + bar_h - 1.0), _hairline(0.16), 1.0)

	# Minimal single center underline micro-tick
	var tick_col: Color = C_CORAL if (_last_timer_urgent or _last_timer_planted) else Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.55)
	_top_bar_bg.draw_line(Vector2(cx - 14.0, bar_y + bar_h + 2.5), Vector2(cx + 14.0, bar_y + bar_h + 2.5), tick_col, 1.5)

func _draw_ammo_glyph() -> void:
	if _ammo_glyph == null:
		return
	var ratio: float = 1.0 if _last_inf else clampf(float(maxi(0, _last_mag)) / maxf(1.0, float(_last_mag_max)), 0.0, 1.0)
	var lit_count: int = 0 if _last_mag <= 0 else (3 if ratio > 0.66 else (2 if ratio > 0.30 else 1))
	var active_col: Color = C_CORAL if _last_ammo_low else Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.88)
	var dim_col: Color = _hairline(0.20)
	# Ultra-minimal 3-tick vertical fill glyph
	for i: int in range(3):
		var col: Color = active_col if i < lit_count else dim_col
		var bx: float = 1.0 + float(i) * 4.5
		_ammo_glyph.draw_rect(Rect2(bx, 2.0, 2.0, 14.0), col, true)

func _build_loadout_strip() -> void:
	_loadout_strip = Control.new()
	_loadout_strip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_loadout_strip.offset_left = -252
	_loadout_strip.offset_right = -14
	_loadout_strip.offset_top = -344
	_loadout_strip.offset_bottom = -96
	_loadout_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loadout_strip)

	# Restrained flat "BOMB" badge (0px corners, matte carbon, hairline amber rule)
	_loadout_bomb_banner = PanelContainer.new()
	_loadout_bomb_banner.position = Vector2(126, 4)
	_loadout_bomb_banner.size = Vector2(110, 22)
	_loadout_bomb_banner.visible = false
	_loadout_bomb_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bb_s: StyleBoxFlat = _flat_box(Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.88), Color(C_AMBER.r, C_AMBER.g, C_AMBER.b, 0.60), 1, 8, 2, 0)
	bb_s.border_width_left = 2
	bb_s.border_color = C_AMBER
	_loadout_bomb_banner.add_theme_stylebox_override("panel", bb_s)
	var b_hb: HBoxContainer = HBoxContainer.new()
	b_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	b_hb.add_theme_constant_override("separation", 6)
	b_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_pip: ColorRect = ColorRect.new()
	b_pip.custom_minimum_size = Vector2(5, 5)
	b_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_pip.color = C_AMBER
	b_hb.add_child(b_pip)
	b_hb.add_child(UITheme.make_label("BOMB", 10, C_AMBER, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2))
	_loadout_bomb_banner.add_child(b_hb)
	_loadout_strip.add_child(_loadout_bomb_banner)

	# Minimal vertical hair-rule rail + flat active slot wash
	_loadout_line_gfx = Control.new()
	_loadout_line_gfx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loadout_line_gfx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_line_gfx.draw.connect(_draw_loadout_line_gfx)
	_loadout_strip.add_child(_loadout_line_gfx)

	var slot_defs: Array[Array] = [
		[GameEnums.WeaponSlot.MELEE, "3", 38.0, 58.0],
		[GameEnums.WeaponSlot.SECONDARY, "2", 104.0, 58.0],
		[GameEnums.WeaponSlot.PRIMARY, "1", 170.0, 70.0],
	]
	_loadout_slots.clear()
	for sd: Array in slot_defs:
		var slot_enum: int = int(sd[0])
		var key_str: String = str(sd[1])
		var top_y: float = float(sd[2])
		var row_h: float = float(sd[3])

		var row: Control = Control.new()
		row.position = Vector2(0, top_y)
		row.size = Vector2(238, row_h)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loadout_strip.add_child(row)

		var icon: BuyIcon = BuyIcon.new()
		icon.setup("knife" if slot_enum == GameEnums.WeaponSlot.MELEE else "classic", Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.56), 2.0, 2.0)
		icon.position = Vector2(46, 2)
		icon.size = Vector2(138, 38 if slot_enum != GameEnums.WeaponSlot.PRIMARY else 42)
		row.add_child(icon)

		var name_lbl: Label = UITheme.make_label("", 10, C_CHALK, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		name_lbl.position = Vector2(14, 41 if slot_enum != GameEnums.WeaponSlot.PRIMARY else 46)
		name_lbl.size = Vector2(172, 16)
		UITheme.apply_text_shadow(name_lbl, 0.65, 0, 1)
		row.add_child(name_lbl)

		var k_lbl: Label = UITheme.make_label(key_str, 10, C_ASH, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 0)
		k_lbl.position = Vector2(218, 16)
		k_lbl.size = Vector2(16, 16)
		UITheme.apply_text_shadow(k_lbl, 0.60, 0, 1)
		row.add_child(k_lbl)

		_loadout_slots.append({
			"slot": slot_enum,
			"row": row,
			"icon": icon,
			"name": name_lbl,
			"key": k_lbl,
			"active": false,
			"has_item": (slot_enum != GameEnums.WeaponSlot.PRIMARY),
			"top_y": top_y,
			"row_h": row_h,
			"cy": top_y + 24.0,
		})

func _draw_loadout_line_gfx() -> void:
	if _loadout_line_gfx == null:
		return
	var rail_x: float = 204.0
	var rail_col: Color = _hairline(0.20)
	for entry: Dictionary in _loadout_slots:
		if not bool(entry.get("has_item", false)):
			continue
		var top_y: float = float(entry["top_y"])
		var row_h: float = float(entry["row_h"])
		var cy: float = float(entry["cy"])
		var is_act: bool = bool(entry["active"])

		# Subtle flat matte active wash + razor 2px right coral/chalk bar
		if is_act:
			_loadout_line_gfx.draw_rect(
				Rect2(34.0, top_y, rail_x - 35.0, row_h - 4.0),
				Color(C_CARBON_ELEV.r, C_CARBON_ELEV.g, C_CARBON_ELEV.b, 0.62),
				true
			)
			_loadout_line_gfx.draw_line(
				Vector2(rail_x - 1.0, top_y),
				Vector2(rail_x - 1.0, top_y + row_h - 4.0),
				C_CORAL,
				2.0
			)

		# Minimal vertical hairline rail segment
		_loadout_line_gfx.draw_line(Vector2(rail_x, top_y), Vector2(rail_x, top_y + row_h - 4.0), rail_col, 1.0)

		# Crisp micro-tick node on active slot
		if is_act:
			_loadout_line_gfx.draw_rect(Rect2(rail_x + 3.0, cy - 1.0, 5.0, 2.0), C_CHALK, true)

func update_loadout(primary_id: String, secondary_id: String, melee_id: String, active_slot: int, has_objective: bool, primary_name: String = "", secondary_name: String = "") -> void:
	var sig: String = "%s|%s|%s|%d|%d" % [primary_id, secondary_id, melee_id, active_slot, 1 if has_objective else 0]
	if sig == _last_loadout_sig:
		return
	_last_loadout_sig = sig

	if _loadout_bomb_banner != null:
		_loadout_bomb_banner.visible = has_objective

	var ids: Dictionary = {
		GameEnums.WeaponSlot.PRIMARY: primary_id,
		GameEnums.WeaponSlot.SECONDARY: secondary_id,
		GameEnums.WeaponSlot.MELEE: melee_id if not melee_id.is_empty() else "knife",
	}
	var names: Dictionary = {
		GameEnums.WeaponSlot.PRIMARY: primary_name.to_upper() if not primary_name.is_empty() else primary_id.to_upper(),
		GameEnums.WeaponSlot.SECONDARY: secondary_name.to_upper() if not secondary_name.is_empty() else secondary_id.to_upper(),
		GameEnums.WeaponSlot.MELEE: "MELEE",
	}

	for entry: Dictionary in _loadout_slots:
		var slot_enum: int = int(entry["slot"])
		var wid: String = str(ids.get(slot_enum, ""))
		var has_item: bool = not wid.is_empty()
		var is_act: bool = has_item and (slot_enum == active_slot)
		entry["has_item"] = has_item
		entry["active"] = is_act
		var row: Control = entry["row"] as Control
		var icon: BuyIcon = entry["icon"] as BuyIcon
		var name_lbl: Label = entry["name"] as Label
		var k_lbl: Label = entry["key"] as Label
		row.visible = has_item
		if has_item:
			var icon_id: String = "knife" if slot_enum == GameEnums.WeaponSlot.MELEE else wid
			var tint: Color = C_CHALK if is_act else Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.48)
			if icon.icon_id != icon_id:
				icon.setup(icon_id, tint, 2.0, 2.0)
			else:
				icon.set_tint(tint)
			name_lbl.text = str(names.get(slot_enum, "")) if is_act else ""
			k_lbl.add_theme_color_override("font_color", C_CHALK if is_act else C_ASH)
	if _loadout_line_gfx != null:
		_loadout_line_gfx.queue_redraw()

func update_vitals(hp: float, armor: float, credits: int, weapon_name: String, mag: int, reserve: int, inf: bool, _u_smoke: int, _u_flash: int, _u_disrupt: int) -> void:
	var hp_i: int = int(ceilf(hp))
	if hp_i != _last_hp:
		if _last_hp > 0 and hp_i < _last_hp and hp_i >= 0:
			var dmg_ratio: float = clampf(float(_last_hp - hp_i) / 40.0, 0.25, 1.0)
			_damage_flash_alpha = maxf(_damage_flash_alpha, dmg_ratio * 0.78)
			_hp_pop = 1.0
		_last_hp = hp_i
		_hp_lbl.text = "%d" % hp_i
		var is_low: bool = hp_i <= 30
		if is_low != _last_hp_low:
			_last_hp_low = is_low
			if not is_low:
				_hp_lbl.add_theme_color_override("font_color", C_CHALK)
		if _hp_bar_fill != null:
			_hp_bar_fill.anchor_right = clampf(float(hp_i) / 100.0, 0.0, 1.0)
			if not is_low:
				_hp_bar_fill.color = C_AMBER if hp_i <= 55 else C_CHALK

	var ap_i: int = int(ceilf(armor))
	if ap_i != _last_armor:
		if _last_armor > 0 and ap_i == 0:
			_armor_break_flash = 1.0
		_last_armor = ap_i
		_armor_lbl.text = "%d" % ap_i
		var ap_col: Color = C_CHALK if ap_i > 0 else Color(C_ASH.r, C_ASH.g, C_ASH.b, 0.45)
		_armor_lbl.add_theme_color_override("font_color", ap_col)
		if _armor_icon != null:
			_armor_icon.set_tint(ap_col)

	if credits != _last_credits:
		_last_credits = credits
		if GameState.game_mode == GameEnums.GameModeType.DEATHMATCH or GameState.game_mode == GameEnums.GameModeType.PRACTICE:
			_credits_lbl.text = ""
		else:
			var s: String = str(absi(credits))
			if s.length() > 3:
				s = s.substr(0, s.length() - 3) + "," + s.substr(s.length() - 3)
			_credits_lbl.text = "¤ " + s

	if weapon_name != _last_weapon:
		_last_weapon = weapon_name
		_weapon_lbl.text = weapon_name
		_last_mag_max = maxi(1, mag)

	if mag != _last_mag or reserve != _last_res or inf != _last_inf:
		_last_mag = mag
		_last_res = reserve
		_last_inf = inf
		if mag > _last_mag_max:
			_last_mag_max = mag
		if inf and mag >= 0:
			_ammo_lbl.text = "∞"
			_reserve_lbl.text = ""
			if _ammo_sep_lbl != null:
				_ammo_sep_lbl.visible = false
			if _ammo_glyph != null:
				_ammo_glyph.visible = false
		else:
			_ammo_lbl.text = "%d" % mag
			_reserve_lbl.text = "%d" % reserve
			if _ammo_sep_lbl != null:
				_ammo_sep_lbl.visible = true
			if _ammo_glyph != null:
				_ammo_glyph.visible = true
		var ratio: float = 1.0 if inf else clampf(float(mag) / maxf(1.0, float(_last_mag_max)), 0.0, 1.0)
		var ammo_empty: bool = (not inf and mag <= 0 and _last_mag_max > 0)
		var ammo_low: bool = (not inf and ratio <= 0.25 and _last_mag_max > 1)
		_last_ammo_empty = ammo_empty
		if ammo_low != _last_ammo_low:
			_last_ammo_low = ammo_low
			if not ammo_low:
				_ammo_lbl.add_theme_color_override("font_color", C_CHALK)
		if _ammo_glyph != null:
			_ammo_glyph.queue_redraw()

func update_round_bar(att: int, def: int, timer_sec: float, phase_text: String, obj_text: String, callout: String) -> void:
	if att != _last_att:
		_last_att = att
		_att_score_lbl.text = "%d" % att
	if def != _last_def:
		_last_def = def
		_def_score_lbl.text = "%d" % def
	var s: int = maxi(0, int(ceilf(timer_sec)))
	var planted: bool = (phase_text == "DEVICE ACTIVE")
	if s != _last_sec or planted != _last_timer_planted:
		_last_sec = s
		_last_timer_planted = planted
		_timer_lbl.text = "%d:%02d" % [s / 60, s % 60]
		var urgent: bool = (s <= 10 and s > 0) or planted
		if urgent != _last_timer_urgent:
			_last_timer_urgent = urgent
			if not urgent:
				_timer_lbl.add_theme_color_override("font_color", C_CHALK)
				if _top_bar_bg != null:
					_top_bar_bg.queue_redraw()
	if phase_text != _last_phase:
		_last_phase = phase_text
		_phase_lbl.text = phase_text if (phase_text == "BUY PHASE" or phase_text == "DEVICE ACTIVE" or phase_text == "HALFTIME" or phase_text == "MATCH END") else ""
		var pcol: Color = C_CORAL if phase_text == "DEVICE ACTIVE" else (C_JADE if phase_text == "BUY PHASE" else C_ASH)
		_phase_lbl.add_theme_color_override("font_color", pcol)
	if obj_text != _last_obj:
		_last_obj = obj_text
		_obj_status_lbl.text = obj_text
		if _obj_status_pill != null:
			_obj_status_pill.visible = not obj_text.is_empty()
	if callout != _last_callout:
		_last_callout = callout
		_callout_lbl.text = callout
		if _callout_pill != null:
			_callout_pill.visible = _hud_gameplay_visible and not callout.is_empty()

func update_interact(active: bool, label_txt: String, progress: float, half_reached: bool = false, remaining_sec: float = -1.0) -> void:
	if objective_progress != null:
		objective_progress.update_state(active, label_txt, progress, half_reached, remaining_sec)

func trigger_objective_half_flash() -> void:
	if objective_progress != null:
		objective_progress.trigger_half_checkpoint_flash()

func trigger_objective_complete_burst(label_txt: String, col: Color) -> void:
	if objective_progress != null:
		objective_progress.trigger_complete_burst(label_txt, col)

func trigger_blast_flash(intensity: float = 1.0) -> void:
	_blast_intensity = clampf(intensity, 0.2, 1.0)
	_blast_timer = _blast_duration
	if _blast_overlay != null:
		_blast_overlay.queue_redraw()

func _draw_blast_overlay() -> void:
	if _blast_timer <= 0.0 or _blast_overlay == null:
		return
	var u: float = 1.0 - (_blast_timer / _blast_duration)
	var ease_out: float = 1.0 - pow(1.0 - u, 3.0)
	var fade: float = pow(1.0 - u, 1.8) * _blast_intensity
	var sz: Vector2 = _blast_overlay.size
	var center: Vector2 = sz * 0.5
	var max_r: float = maxf(sz.x, sz.y) * 0.80

	if u < 0.30:
		var fa: float = pow(1.0 - u / 0.30, 2.2) * 0.24 * _blast_intensity
		_blast_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.78, 0.52, fa))

	_blast_overlay.draw_arc(center, max_r * ease_out, 0.0, TAU, 72, Color(C_AMBER.r, C_AMBER.g, C_AMBER.b, fade * 0.52), 5.0 * (1.0 - u * 0.65), true)
	if u > 0.08:
		var u2: float = clampf((u - 0.08) / 0.92, 0.0, 1.0)
		var e2: float = 1.0 - pow(1.0 - u2, 2.5)
		_blast_overlay.draw_arc(center, max_r * 0.82 * e2, 0.0, TAU, 72, Color(C_CORAL.r, C_CORAL.g, C_CORAL.b, pow(1.0 - u2, 1.7) * 0.38 * _blast_intensity), 6.0 * (1.0 - u2 * 0.60), true)

func set_prompt(text: String) -> void:
	if text != _last_prompt:
		_last_prompt = text
		_prompt_lbl.text = text
		if _prompt_pill != null:
			_prompt_pill.visible = _hud_gameplay_visible and not text.is_empty()

static var _flash_shader_cache: Shader = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_flash_shader()

static func get_flash_shader() -> Shader:
	if _flash_shader_cache != null:
		return _flash_shader_cache
	var flash_shader: Shader = Shader.new()
	flash_shader.code = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center_uv = vec2(0.5, 0.5);
uniform float aspect = 1.777;
uniform float seed_phase = 0.0;

void fragment() {
	if (intensity <= 0.004) {
		COLOR = vec4(0.0);
	} else {
		vec2 d = UV - center_uv;
		vec2 da = vec2(d.x * aspect, d.y);
		float dist = length(da);
		float ang = atan(da.y, da.x);

		float r1 = pow(max(0.0001, abs(cos(ang * 4.5 + 0.35 + seed_phase))), 18.0);
		float r2 = pow(max(0.0001, abs(sin(ang * 6.5 - 0.8 + seed_phase * 0.7))), 14.0);
		float r3 = pow(max(0.0001, abs(cos(ang * 13.0 + 1.2 + seed_phase * 0.4))), 26.0);
		float r4 = 0.5 + 0.5 * cos(ang * 32.0 - 0.4 + seed_phase * 1.1);
		float rays = clamp(r1 * 0.96 + r2 * 0.70 + r3 * 0.54 + r4 * 0.14, 0.0, 1.30);

		float ray_falloff = exp(-dist * 0.92);
		float core_glow = exp(-dist * 6.8);
		float mid_glow = exp(-dist * 2.3);

		vec3 bg_col = vec3(0.52, 0.33, 0.22);
		vec3 ray_orange = vec3(0.98, 0.44, 0.18);
		vec3 ray_gold = vec3(1.0, 0.82, 0.42);
		vec3 core_white = vec3(1.0, 0.98, 0.80);

		vec3 col = bg_col;
		col = mix(col, ray_orange, clamp(rays * (0.48 + 0.52 * ray_falloff), 0.0, 1.0));
		col = mix(col, ray_gold, clamp(mid_glow * 0.64 + rays * mid_glow * 0.56, 0.0, 1.0));
		col = mix(col, core_white, clamp(core_glow * 1.28, 0.0, 1.0));

		float peak_wash = smoothstep(0.74, 1.0, intensity);
		col = mix(col, vec3(1.0, 0.92, 0.74), peak_wash * 0.22);

		float base_a = smoothstep(0.0, 0.42, intensity);
		float a = clamp(base_a + (1.0 - base_a) * mid_glow * intensity * 0.34, 0.0, 1.0);
		COLOR = vec4(col, a);
	}
}
"""
	_flash_shader_cache = flash_shader
	return _flash_shader_cache

func set_warmup_flash(active: bool) -> void:
	if _flash_rect == null or _flash_mat == null:
		return
	if active:
		_flash_mat.set_shader_parameter("intensity", 0.5)
		_flash_rect.visible = true
	else:
		_flash_mat.set_shader_parameter("intensity", 0.0)
		_flash_rect.visible = false

func set_flash(amount: float, center_uv: Vector2 = Vector2(0.5, 0.5), seed_phase: float = 0.0) -> void:
	var a: float = clampf(amount, 0.0, 1.0)
	if absf(a - _last_flash) > 0.004 or center_uv.distance_squared_to(_last_flash_uv) > 0.0001:
		_last_flash = a
		_last_flash_uv = center_uv
		if _flash_rect != null:
			_flash_rect.visible = (a > 0.004)
		if _flash_mat != null:
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280, 720)
			var asp: float = vp_sz.x / maxf(1.0, vp_sz.y)
			_flash_mat.set_shader_parameter("intensity", a)
			_flash_mat.set_shader_parameter("center_uv", center_uv)
			_flash_mat.set_shader_parameter("aspect", asp)
			_flash_mat.set_shader_parameter("seed_phase", seed_phase)

func set_heal_glow(amount: float) -> void:
	if _heal_rect != null:
		_heal_rect.modulate.a = clampf(amount * 1.25, 0.0, 0.28)

func set_smoke_blind(amount: float) -> void:
	if _smoke_rect != null:
		_smoke_rect.color.a = clampf(amount, 0.0, 0.995)

func update_abilities(counts: Dictionary, equipped_utype: int, hint_text: String = "") -> void:
	for ut_v: Variant in _ability_slots.keys():
		var ut: int = int(ut_v)
		var info: Dictionary = _ability_slots[ut] as Dictionary
		var cnt: int = int(counts.get(ut, 0))
		var is_eq: bool = (ut == equipped_utype and equipped_utype != GameEnums.UtilityType.NONE)
		var has_any: bool = cnt > 0
		var sig: String = "%d|%d" % [cnt, 1 if is_eq else 0]
		if str(info.get("last_sig", "")) == sig:
			continue
		info["last_sig"] = sig

		var slot: PanelContainer = info["panel"] as PanelContainer
		var aicon: BuyIcon = info["icon"] as BuyIcon
		var kc: PanelContainer = info["keycap"] as PanelContainer
		var klbl: Label = info["key"] as Label
		var pips: Array = info["pips"] as Array
		var underline: ColorRect = info.get("underline", null) as ColorRect
		var acol: Color = info["color"] as Color

		slot.add_theme_stylebox_override("panel", _make_ability_slot_style(is_eq, has_any))
		var icon_col: Color = C_CHALK if is_eq else (Color(acol.r, acol.g, acol.b, 0.94) if has_any else Color(C_ASH.r, C_ASH.g, C_ASH.b, 0.36))
		aicon.set_tint(icon_col)
		kc.add_theme_stylebox_override("panel", _make_flat_keycap_style(is_eq, has_any))
		klbl.add_theme_color_override("font_color", C_JADE if is_eq else (C_CHALK if has_any else C_GRAPHITE))
		if underline != null:
			underline.color = C_JADE if is_eq else (Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.45) if has_any else _hairline(0.10))
			underline.custom_minimum_size.y = 2
		for i: int in range(pips.size()):
			var pr: PanelContainer = pips[i] as PanelContainer
			pr.add_theme_stylebox_override("panel", _make_pip_style(i < cnt, is_eq))

	if hint_text != _last_ability_hint:
		_last_ability_hint = hint_text
		if _ability_hint_lbl != null:
			_ability_hint_lbl.text = hint_text
		if _ability_hint_pill != null:
			_ability_hint_pill.visible = _hud_gameplay_visible and not _setting_bool("minimal_hud", false) and not hint_text.is_empty()

func set_practice_info(text: String) -> void:
	if text != _last_practice:
		_last_practice = text
		_practice_lbl.text = text
		if _practice_panel != null:
			_practice_panel.visible = _hud_gameplay_visible and not text.is_empty()

func set_damage_report(show_it: bool, text: String) -> void:
	_damage_report_panel.visible = show_it
	if show_it:
		_damage_report_lbl.text = text

func set_spectator(show_it: bool, target_text: String = "") -> void:
	if _spectator_panel.visible != show_it:
		_spectator_panel.visible = show_it
	if show_it and _spectator_lbl.text != target_text:
		_spectator_lbl.text = target_text

func set_pause_visible(show_it: bool) -> void:
	_pause_panel.visible = show_it
	if _pause_respawn_btn != null:
		_pause_respawn_btn.visible = GameState.is_offline_practice

func set_crosshair_suppressed(suppressed: bool) -> void:
	_crosshair_suppressed = suppressed
	if crosshair != null:
		if suppressed:
			crosshair.set_error_state(0.0, 0.0, 0.0, false, 0)
		crosshair.visible = _hud_gameplay_visible and not _crosshair_suppressed

func set_gameplay_hud_visible(show_it: bool) -> void:
	_hud_gameplay_visible = show_it
	if crosshair != null:
		crosshair.visible = show_it and not _crosshair_suppressed
	if minimap != null:
		minimap.visible = show_it
	if _callout_pill != null:
		_callout_pill.visible = show_it and not _last_callout.is_empty()
	if _top_bar != null:
		_top_bar.visible = show_it
	if _bl_panel != null:
		_bl_panel.visible = show_it
	if _br_panel != null:
		_br_panel.visible = show_it
	if _loadout_strip != null:
		_loadout_strip.visible = show_it
	if _banner_wrap != null:
		_banner_wrap.visible = show_it and _banner_timer > 0.0 and not _banner_lbl.text.is_empty()
	if _practice_panel != null:
		_practice_panel.visible = show_it and not _last_practice.is_empty()
	if _prompt_pill != null:
		_prompt_pill.visible = show_it and not _last_prompt.is_empty()
	if _kill_feed != null:
		_kill_feed.visible = show_it
	if _ability_wrap != null:
		_ability_wrap.visible = show_it
	if _ability_hint_pill != null:
		_ability_hint_pill.visible = show_it and not _setting_bool("minimal_hud", false) and not _last_ability_hint.is_empty()
	if _fps_ping_lbl != null:
		_fps_ping_lbl.visible = show_it and _setting_bool("show_fps_counter", false)
	if _aimbot_lbl != null:
		_aimbot_lbl.visible = show_it and _setting_bool("aimbot_enabled", false)
	if objective_progress != null and not show_it:
		objective_progress.update_state(false, "", 0.0)

func is_pause_visible() -> bool:
	return _pause_panel.visible

func show_results(title: String, body: String, show_it: bool = true) -> void:
	_results_title.text = title
	_results_body.text = body
	var t_up: String = title.to_upper()
	var acc_col: Color = C_JADE if t_up.contains("VICTORY") else (C_CORAL if (t_up.contains("DEFEAT") or t_up.contains("DISCONNECTED")) else C_AMBER)
	if _results_accent != null:
		_results_accent.color = acc_col
	_results_title.add_theme_color_override("font_color", acc_col if (t_up.contains("VICTORY") or t_up.contains("DEFEAT")) else C_CHALK)
	_results_panel.visible = show_it

func update_scoreboard(show_it: bool, rows: Array[Dictionary]) -> void:
	_scoreboard_panel.visible = show_it
	if not show_it:
		return
	for c: Node in _scoreboard_rows.get_children():
		c.queue_free()

	# Crisp column headers (tabular aligned, hairline divider beneath)
	var hdr_margin: MarginContainer = MarginContainer.new()
	hdr_margin.add_theme_constant_override("margin_left", 12)
	hdr_margin.add_theme_constant_override("margin_right", 12)
	hdr_margin.add_theme_constant_override("margin_bottom", 6)
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var cols: Array[Array] = [
		["PLAYER", 284, HORIZONTAL_ALIGNMENT_LEFT],
		["K", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["D", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["A", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["K/D", 64, HORIZONTAL_ALIGNMENT_RIGHT],
		["CREDITS", 92, HORIZONTAL_ALIGNMENT_RIGHT],
		["PING", 70, HORIZONTAL_ALIGNMENT_RIGHT],
	]
	for cd: Array in cols:
		var l: Label = UITheme.make_label(str(cd[0]), 10, C_ASH, cd[2] as HorizontalAlignment, UITheme.FontRole.UI_BOLD, 1)
		l.custom_minimum_size = Vector2(float(cd[1]), 0)
		hdr_row.add_child(l)
	hdr_margin.add_child(hdr_row)
	_scoreboard_rows.add_child(hdr_margin)
	_scoreboard_rows.add_child(UITheme.make_divider(false, 0.20, C_CHALK))

	# Group rows by team
	var grouped: Dictionary = {}
	var team_order: Array[int] = []
	for r: Dictionary in rows:
		var team: int = int(r.get("team", 0))
		if not grouped.has(team):
			grouped[team] = []
			team_order.append(team)
		(grouped[team] as Array).append(r)

	var local_name: String = SettingsManager.player_name
	for team: int in team_order:
		var tcol: Color = C_JADE if team == GameEnums.Team.ATTACKERS else C_CORAL
		var th_margin: MarginContainer = MarginContainer.new()
		th_margin.add_theme_constant_override("margin_left", 12)
		th_margin.add_theme_constant_override("margin_top", 12)
		th_margin.add_theme_constant_override("margin_bottom", 4)
		var team_hdr: HBoxContainer = HBoxContainer.new()
		team_hdr.add_theme_constant_override("separation", 8)
		var bar_pip: ColorRect = ColorRect.new()
		bar_pip.custom_minimum_size = Vector2(8, 2)
		bar_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_pip.color = tcol
		team_hdr.add_child(bar_pip)
		team_hdr.add_child(UITheme.make_label(GameEnums.team_name(team).to_upper(), 10, tcol, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
		th_margin.add_child(team_hdr)
		_scoreboard_rows.add_child(th_margin)
		_scoreboard_rows.add_child(UITheme.make_divider(false, 0.28, tcol))

		var team_rows: Array = grouped[team] as Array
		for idx: int in range(team_rows.size()):
			var r: Dictionary = team_rows[idx] as Dictionary
			var is_me: bool = (str(r.get("name", "")) == local_name)
			var is_alive: bool = bool(r.get("alive", true))
			var k_val: int = int(r.get("k", 0))
			var d_val: int = int(r.get("d", 0))
			var a_val: int = int(r.get("a", 0))
			var kd_str: String = ("%.2f" % (float(k_val) / maxf(1.0, float(d_val))))
			var ping: int = int(r.get("ping", 0))
			var ping_col: Color = C_JADE if ping < 45 else (C_AMBER if ping < 95 else C_CORAL)

			# Flat row surface (NO bordered card per player!) + hairline divider below
			var row_bg: Color = Color(tcol.r, tcol.g, tcol.b, 0.12) if is_me else (Color(C_CARBON_ROW.r, C_CARBON_ROW.g, C_CARBON_ROW.b, 0.36) if idx % 2 == 0 else Color(0.0, 0.0, 0.0, 0.0))
			var row_panel: PanelContainer = PanelContainer.new()
			var rs: StyleBoxFlat = _flat_box(row_bg, tcol, 0, 12, 7, 0)
			if is_me:
				rs.border_width_left = 2
				rs.border_color = tcol
			row_panel.add_theme_stylebox_override("panel", rs)

			var hb: HBoxContainer = HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)

			# Alive/dead status dot + player name
			var name_hb: HBoxContainer = HBoxContainer.new()
			name_hb.custom_minimum_size = Vector2(284, 0)
			name_hb.add_theme_constant_override("separation", 9)
			var dot: ColorRect = ColorRect.new()
			dot.custom_minimum_size = Vector2(5, 5)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.color = tcol if is_alive else Color(C_GRAPHITE.r, C_GRAPHITE.g, C_GRAPHITE.b, 0.65)
			name_hb.add_child(dot)
			var name_col: Color = C_CHALK if (is_me or is_alive) else C_ASH
			name_hb.add_child(UITheme.make_label(str(r.get("name", "")).substr(0, 26), 12, name_col, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING if is_me else UITheme.FontRole.BODY_MEDIUM))
			hb.add_child(name_hb)

			var vals: Array[Array] = [
				[str(k_val), 54, HORIZONTAL_ALIGNMENT_RIGHT, C_CHALK if is_alive else C_ASH, UITheme.FontRole.UI_SEMI],
				[str(d_val), 54, HORIZONTAL_ALIGNMENT_RIGHT, C_ASH, UITheme.FontRole.UI],
				[str(a_val), 54, HORIZONTAL_ALIGNMENT_RIGHT, C_ASH, UITheme.FontRole.UI],
				[kd_str, 64, HORIZONTAL_ALIGNMENT_RIGHT, C_CHALK if float(k_val) >= float(d_val) else C_ASH, UITheme.FontRole.UI_SEMI],
				["¤ %d" % int(r.get("credits", 0)), 92, HORIZONTAL_ALIGNMENT_RIGHT, C_JADE if is_alive else Color(C_JADE.r, C_JADE.g, C_JADE.b, 0.65), UITheme.FontRole.UI_SEMI],
				["%d ms" % ping, 70, HORIZONTAL_ALIGNMENT_RIGHT, ping_col, UITheme.FontRole.UI_SEMI],
			]
			for vd: Array in vals:
				var l: Label = UITheme.make_label(str(vd[0]), 12, vd[3] as Color, vd[2] as HorizontalAlignment, int(vd[4]))
				l.custom_minimum_size = Vector2(float(vd[1]), 0)
				hb.add_child(l)
			row_panel.add_child(hb)
			_scoreboard_rows.add_child(row_panel)
			_scoreboard_rows.add_child(UITheme.make_divider(false, 0.12, C_CHALK))
