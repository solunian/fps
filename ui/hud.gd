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

var crosshair: CrosshairUI
var kill_indicator: KillIndicatorUI
var minimap: MinimapUI
var purchase_menu: PurchaseMenu
var smoke_tablet: SmokeTabletUI
var net_stats: NetStatsOverlay

# Top bar (sleek high-contrast glass strip with silky vertex-interpolated wings)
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

# Bottom bar (floating numbers over silky soft-edge gradient washes)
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

func _ready() -> void:
	layer = 5
	_ensure_textures()
	_build_hud()
	SettingsManager.settings_changed.connect(_refresh_ability_key_labels)

static func _ensure_textures() -> void:
	if _grad_br_tex != null:
		return
	_grad_br_tex = UITheme.make_linear_gradient_texture(
		96, 4, Color(0.024, 0.036, 0.058, 0.0), Color(0.024, 0.036, 0.058, 0.64), true
	)
	var b_img: Image = Image.create(128, 4, false, Image.FORMAT_RGBA8)
	for x: int in range(128):
		var u: float = absf((float(x) / 127.0) * 2.0 - 1.0)
		var a: float = pow(maxf(0.0, 1.0 - u), 1.65) * 0.62
		var col: Color = Color(0.032, 0.048, 0.076, a)
		for y: int in range(4):
			b_img.set_pixel(x, y, col)
	_grad_banner_tex = ImageTexture.create_from_image(b_img)
	_vignette_dmg_tex = UITheme.make_radial_vignette_texture(96, Color(0.92, 0.14, 0.18, 1.0), 0.44, 1.08, 1.9)
	_vignette_heal_tex = UITheme.make_radial_vignette_texture(96, Color(0.16, 0.94, 0.64, 1.0), 0.48, 1.08, 1.8)

func _refresh_ability_key_labels() -> void:
	for ut_v: Variant in _ability_slots.keys():
		var ut: int = int(ut_v)
		var info: Dictionary = _ability_slots[ut] as Dictionary
		var klbl: Label = info.get("key", null) as Label
		if klbl != null:
			klbl.text = GameEnums.utility_key_label(ut)

func _build_hud() -> void:
	var app_theme: Theme = UITheme.build_app_theme()

	# Inside-smoke atmospheric haze overlay (controlled solely by set_smoke_blind; hollow smoke passes 0.0)
	_smoke_rect = ColorRect.new()
	_smoke_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_smoke_rect.color = Color(0.11, 0.14, 0.18, 0.0)
	_smoke_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_smoke_rect)

	# Full-screen Phoenix-style starburst flash overlay with directional pop indicator
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color.WHITE
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.visible = false
	_flash_mat = ShaderMaterial.new()
	_flash_mat.shader = get_flash_shader()
	_flash_rect.material = _flash_mat
	add_child(_flash_rect)

	# Soft radial edge damage / low-HP vignette overlay
	_damage_vignette = TextureRect.new()
	_damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.texture = _vignette_dmg_tex
	_damage_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_damage_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_damage_vignette.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage_vignette)

	# Soft radial edge jade heal vignette pulse overlay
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

	# Callout pill below minimap (crisp slate-glass badge with left teal pip)
	_callout_pill = PanelContainer.new()
	_callout_pill.position = Vector2(14, 194)
	_callout_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var call_s: StyleBoxFlat = UITheme.glass_panel_style(Color(0.044, 0.062, 0.092, 0.72), UITheme.BORDER_SUBTLE, 3, 1, 8, 3, 0.24, 5)
	call_s.border_width_left = 2
	call_s.border_color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.80)
	_callout_pill.add_theme_stylebox_override("panel", call_s)
	_callout_lbl = UITheme.make_label("", 11, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_callout_lbl, 0.75, 0, 1)
	_callout_pill.add_child(_callout_lbl)
	_callout_pill.visible = false
	add_child(_callout_pill)

	# Practice stats compact translucent card
	_practice_panel = PanelContainer.new()
	_practice_panel.position = Vector2(14, 224)
	_practice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prac_s: StyleBoxFlat = UITheme.glass_panel_style(Color(0.042, 0.060, 0.088, 0.76), Color(UITheme.ACCENT_AMBER.r, UITheme.ACCENT_AMBER.g, UITheme.ACCENT_AMBER.b, 0.36), 4, 1, 10, 6, 0.26, 6)
	prac_s.border_width_left = 2
	prac_s.border_color = Color(UITheme.ACCENT_AMBER.r, UITheme.ACCENT_AMBER.g, UITheme.ACCENT_AMBER.b, 0.82)
	_practice_panel.add_theme_stylebox_override("panel", prac_s)
	_practice_lbl = UITheme.make_label("", 11, Color(1.0, 0.88, 0.56), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 0)
	UITheme.apply_text_shadow(_practice_lbl, 0.75, 0, 1)
	_practice_lbl.add_theme_constant_override("line_spacing", 3)
	_practice_panel.add_child(_practice_lbl)
	_practice_panel.visible = false
	add_child(_practice_panel)

	# Top center scoreboard strip (high-contrast slate-navy center + silky interpolated team wings)
	_top_bar = Control.new()
	_top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_bar.offset_left = -310
	_top_bar.offset_right = 310
	_top_bar.offset_top = 8
	_top_bar.offset_bottom = 86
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
	top_vb.add_theme_constant_override("separation", 3)
	top_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(top_vb)

	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.custom_minimum_size = Vector2(0, 40)
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override("separation", 26)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(top_hb)

	_att_score_lbl = UITheme.make_label("0", 26, Color(0.76, 1.0, 0.93, 0.98), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY, 1)
	_att_score_lbl.custom_minimum_size = Vector2(44, 0)
	UITheme.apply_text_shadow(_att_score_lbl, 0.85, 0, 1)

	_timer_lbl = UITheme.make_label("1:40", 28, Color(1.0, 0.99, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	_timer_lbl.custom_minimum_size = Vector2(92, 0)
	UITheme.apply_text_shadow(_timer_lbl, 0.88, 0, 1)

	_def_score_lbl = UITheme.make_label("0", 26, Color(1.0, 0.82, 0.83, 0.98), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 1)
	_def_score_lbl.custom_minimum_size = Vector2(44, 0)
	UITheme.apply_text_shadow(_def_score_lbl, 0.85, 0, 1)

	top_hb.add_child(_att_score_lbl)
	top_hb.add_child(_timer_lbl)
	top_hb.add_child(_def_score_lbl)

	var sub_hb: HBoxContainer = HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.add_theme_constant_override("separation", 8)
	sub_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(sub_hb)

	_phase_lbl = UITheme.make_label("", 10, Color(0.95, 0.94, 0.91, 0.92), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	UITheme.apply_text_shadow(_phase_lbl, 0.90, 0, 1)
	sub_hb.add_child(_phase_lbl)

	_obj_status_pill = PanelContainer.new()
	_obj_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_status_pill.visible = false
	var obj_s: StyleBoxFlat = UITheme.panel_style(Color(0.055, 0.068, 0.095, 0.80), Color(UITheme.ACCENT_AMBER.r, UITheme.ACCENT_AMBER.g, UITheme.ACCENT_AMBER.b, 0.72), 3, 1, 7, 1)
	_obj_status_pill.add_theme_stylebox_override("panel", obj_s)
	_obj_status_lbl = UITheme.make_label("", 10, UITheme.ACCENT_AMBER, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_obj_status_lbl, 0.80, 0, 1)
	_obj_status_pill.add_child(_obj_status_lbl)
	sub_hb.add_child(_obj_status_pill)

	# Kill feed top-right (sleek pill cards with team/event right bar & smooth fade)
	_kill_feed = VBoxContainer.new()
	_kill_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kill_feed.offset_left = -380
	_kill_feed.offset_right = -14
	_kill_feed.offset_top = 92
	_kill_feed.offset_bottom = 300
	_kill_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_feed.add_theme_constant_override("separation", 5)
	add_child(_kill_feed)

	# Bottom left: Clean floating Armor + Large HP + Sleek slim HP bar (no hard-edged slab)
	_bl_panel = Control.new()
	_bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bl_panel.offset_left = 0
	_bl_panel.offset_right = 310
	_bl_panel.offset_top = -102
	_bl_panel.offset_bottom = 0
	_bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bl_panel)

	var bl_vb: VBoxContainer = VBoxContainer.new()
	bl_vb.anchor_left = 0.0
	bl_vb.anchor_right = 1.0
	bl_vb.anchor_top = 1.0
	bl_vb.anchor_bottom = 1.0
	bl_vb.offset_left = 26
	bl_vb.offset_right = -30
	bl_vb.offset_top = -84
	bl_vb.offset_bottom = -14
	bl_vb.alignment = BoxContainer.ALIGNMENT_END
	bl_vb.add_theme_constant_override("separation", 2)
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
	_armor_icon.setup("shield_heavy", Color(0.92, 0.95, 0.98, 0.88), 1.0, 1.0)
	_armor_icon.custom_minimum_size = Vector2(20, 22)
	shield_wrap.add_child(_armor_icon)
	_armor_lbl = UITheme.make_label("0", 22, Color(0.94, 0.96, 0.98, 0.92), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 0)
	_armor_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_armor_lbl, 0.85, 0, 1)
	_armor_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.42))
	_armor_lbl.add_theme_constant_override("outline_size", 2)
	shield_wrap.add_child(_armor_lbl)
	bl_hb.add_child(shield_wrap)

	_hp_lbl = UITheme.make_label("100", 48, Color(0.99, 0.98, 0.96, 1.0), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 1)
	_hp_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_hp_lbl, 0.88, 0, 2)
	_hp_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.45))
	_hp_lbl.add_theme_constant_override("outline_size", 3)
	bl_hb.add_child(_hp_lbl)

	# Sleek minimal HP meter strip
	_hp_bar_track = Control.new()
	_hp_bar_track.custom_minimum_size = Vector2(158, 4)
	_hp_bar_track.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_hp_bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track_bg: ColorRect = ColorRect.new()
	track_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track_bg.color = Color(0.03, 0.045, 0.072, 0.62)
	track_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_track.add_child(track_bg)
	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.anchor_left = 0.0
	_hp_bar_fill.anchor_right = 1.0
	_hp_bar_fill.anchor_top = 0.0
	_hp_bar_fill.anchor_bottom = 1.0
	_hp_bar_fill.color = Color(0.94, 0.93, 0.90, 0.94)
	_hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar_track.add_child(_hp_bar_fill)
	bl_vb.add_child(_hp_bar_track)

	# Bottom right: Soft-edge gradient backing + Mag + Bullet pips + Reserve + Credits
	_br_panel = Control.new()
	_br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_br_panel.offset_left = -310
	_br_panel.offset_right = 0
	_br_panel.offset_top = -102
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
	br_vb.offset_left = 24
	br_vb.offset_right = -24
	br_vb.offset_top = -88
	br_vb.offset_bottom = -14
	br_vb.alignment = BoxContainer.ALIGNMENT_END
	br_vb.add_theme_constant_override("separation", 2)
	br_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_panel.add_child(br_vb)

	var br_top: HBoxContainer = HBoxContainer.new()
	br_top.alignment = BoxContainer.ALIGNMENT_END
	br_top.add_theme_constant_override("separation", 7)
	br_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_lbl = UITheme.make_label("Classic", 12, UITheme.TEXT_MUTED)
	_weapon_lbl.visible = false # shown on right-side loadout strip

	_ammo_lbl = UITheme.make_label("12", 44, Color(0.99, 0.98, 0.96, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY, 1)
	_ammo_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	UITheme.apply_text_shadow(_ammo_lbl, 0.90, 0, 2)

	_ammo_glyph = Control.new()
	_ammo_glyph.custom_minimum_size = Vector2(15, 24)
	_ammo_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ammo_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_glyph.draw.connect(_draw_ammo_glyph)

	_ammo_sep_lbl = UITheme.make_label("/", 20, Color(0.75, 0.80, 0.86, 0.52), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY_SEMI, 0)
	_ammo_sep_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_ammo_sep_lbl, 0.80, 0, 1)

	_reserve_lbl = UITheme.make_label("36", 22, Color(0.92, 0.91, 0.88, 0.88), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 0)
	_reserve_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.apply_text_shadow(_reserve_lbl, 0.85, 0, 1)

	br_top.add_child(_weapon_lbl)
	br_top.add_child(_ammo_lbl)
	br_top.add_child(_ammo_glyph)
	br_top.add_child(_ammo_sep_lbl)
	br_top.add_child(_reserve_lbl)
	br_vb.add_child(br_top)

	_credits_lbl = UITheme.make_label("¤ 800", 13, Color(0.96, 0.94, 0.88, 0.94), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_credits_lbl, 0.88, 0, 1)
	br_vb.add_child(_credits_lbl)

	_util_lbl = UITheme.make_label("", 11, UITheme.TEXT_MUTED)
	_util_lbl.visible = false
	br_vb.add_child(_util_lbl)

	# Right-side tactical vertical loadout strip (slots 3 Knife, 2 Sidearm, 1 Primary)
	_build_loadout_strip()

	# Circular Interact / Objective progress ring (owned by @killfx)
	objective_progress = ObjectiveProgressUI.new()
	add_child(objective_progress)

	# Full-screen restrained shockwave blast overlay triggered on bomb detonation
	_blast_overlay = Control.new()
	_blast_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blast_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blast_overlay.draw.connect(_draw_blast_overlay)
	add_child(_blast_overlay)

	# Bottom-center clean ability bar (no hard-edged dark backdrop strip)
	_ability_wrap = Control.new()
	_ability_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ability_wrap.offset_left = -220
	_ability_wrap.offset_right = 220
	_ability_wrap.offset_top = -104
	_ability_wrap.offset_bottom = 0
	_ability_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ability_wrap)

	_ability_bar = HBoxContainer.new()
	_ability_bar.anchor_left = 0.0
	_ability_bar.anchor_right = 1.0
	_ability_bar.anchor_top = 1.0
	_ability_bar.anchor_bottom = 1.0
	_ability_bar.offset_top = -90
	_ability_bar.offset_bottom = -12
	_ability_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_ability_bar.add_theme_constant_override("separation", 12)
	_ability_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_wrap.add_child(_ability_bar)

	var abil_defs: Array[Array] = [
		[GameEnums.UtilityType.SMOKE, GameEnums.utility_key_label(GameEnums.UtilityType.SMOKE), "util_smoke", Color(1.0, 0.99, 0.96)],
		[GameEnums.UtilityType.FLASH, GameEnums.utility_key_label(GameEnums.UtilityType.FLASH), "util_flash", Color(1.0, 0.99, 0.96)],
		[GameEnums.UtilityType.MOLLY, GameEnums.utility_key_label(GameEnums.UtilityType.MOLLY), "util_molly", Color(1.0, 0.99, 0.96)],
		[GameEnums.UtilityType.HEAL, GameEnums.utility_key_label(GameEnums.UtilityType.HEAL), "util_heal", Color(0.28, 0.98, 0.76)],
	]
	for ad: Array in abil_defs:
		var ut: int = int(ad[0])
		var kstr: String = str(ad[1])
		var iid: String = str(ad[2])
		var acol: Color = ad[3] as Color
		var max_c: int = GameEnums.utility_max_charges(ut)

		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(62, 74)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", _make_ability_slot_style(false, true))

		var svb: VBoxContainer = VBoxContainer.new()
		svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.alignment = BoxContainer.ALIGNMENT_END
		svb.add_theme_constant_override("separation", 4)
		slot.add_child(svb)

		var aicon: BuyIcon = BuyIcon.new()
		aicon.setup(iid, acol, 1.0, 1.0)
		aicon.custom_minimum_size = Vector2(28, 28)
		aicon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		svb.add_child(aicon)

		var pip_hb: HBoxContainer = HBoxContainer.new()
		pip_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pip_hb.add_theme_constant_override("separation", 3)
		var pips: Array[PanelContainer] = []
		var pw: int = 9 if max_c >= 3 else (12 if max_c == 2 else 22)
		for _pi: int in range(max_c):
			var pr: PanelContainer = PanelContainer.new()
			pr.custom_minimum_size = Vector2(pw, 5)
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pr.add_theme_stylebox_override("panel", _make_pip_style(false, false))
			pip_hb.add_child(pr)
			pips.append(pr)
		svb.add_child(pip_hb)

		var underline: ColorRect = ColorRect.new()
		underline.custom_minimum_size = Vector2(46, 2)
		underline.color = Color(1.0, 1.0, 1.0, 0.25)
		underline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(underline)

		var kc: PanelContainer = UITheme.make_keycap(kstr, false, UITheme.ACCENT_TEAL, true, 10)
		kc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var k_lbl: Label = kc.get_child(0) as Label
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

	# Equipped ability crosshair hint pill (hugs text width cleanly)
	var ab_hint_cc: CenterContainer = CenterContainer.new()
	ab_hint_cc.set_anchors_preset(Control.PRESET_CENTER)
	ab_hint_cc.offset_left = -320
	ab_hint_cc.offset_right = 320
	ab_hint_cc.offset_top = 106
	ab_hint_cc.offset_bottom = 132
	ab_hint_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ab_hint_cc)

	_ability_hint_pill = PanelContainer.new()
	_ability_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_hint_pill.visible = false
	_ability_hint_pill.add_theme_stylebox_override("panel", UITheme.glass_panel_style(Color(0.044, 0.062, 0.092, 0.78), Color(UITheme.ACCENT_AMBER.r, UITheme.ACCENT_AMBER.g, UITheme.ACCENT_AMBER.b, 0.50), 3, 1, 12, 3, 0.24, 5))
	_ability_hint_lbl = UITheme.make_label("", 11, Color(1.0, 0.90, 0.60), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_ability_hint_lbl, 0.85, 0, 1)
	_ability_hint_pill.add_child(_ability_hint_lbl)
	ab_hint_cc.add_child(_ability_hint_pill)

	# Context prompt pill (hugs text width cleanly)
	var prompt_cc: CenterContainer = CenterContainer.new()
	prompt_cc.set_anchors_preset(Control.PRESET_CENTER)
	prompt_cc.offset_left = -320
	prompt_cc.offset_right = 320
	prompt_cc.offset_top = 140
	prompt_cc.offset_bottom = 172
	prompt_cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt_cc)

	_prompt_pill = PanelContainer.new()
	_prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_pill.visible = false
	var pr_s: StyleBoxFlat = UITheme.glass_panel_style(Color(0.042, 0.060, 0.090, 0.84), Color(UITheme.ACCENT_GOLD.r, UITheme.ACCENT_GOLD.g, UITheme.ACCENT_GOLD.b, 0.65), 4, 1, 14, 4, 0.30, 6)
	_prompt_pill.add_theme_stylebox_override("panel", pr_s)
	_prompt_lbl = UITheme.make_label("", 12, Color(1.0, 0.92, 0.62), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(_prompt_lbl, 0.85, 0, 1)
	_prompt_pill.add_child(_prompt_lbl)
	prompt_cc.add_child(_prompt_pill)

	# Announcement banner with soft horizontal gradient strip & hairline accents
	_banner_wrap = Control.new()
	_banner_wrap.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_wrap.offset_left = -420
	_banner_wrap.offset_right = 420
	_banner_wrap.offset_top = 98
	_banner_wrap.offset_bottom = 162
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
	_banner_top_line.anchor_left = 0.22
	_banner_top_line.anchor_right = 0.78
	_banner_top_line.anchor_top = 0.0
	_banner_top_line.anchor_bottom = 0.0
	_banner_top_line.offset_bottom = 1.0
	_banner_top_line.color = Color(UITheme.TEXT_MAIN.r, UITheme.TEXT_MAIN.g, UITheme.TEXT_MAIN.b, 0.35)
	_banner_top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.add_child(_banner_top_line)

	_banner_bot_line = ColorRect.new()
	_banner_bot_line.anchor_left = 0.22
	_banner_bot_line.anchor_right = 0.78
	_banner_bot_line.anchor_top = 1.0
	_banner_bot_line.anchor_bottom = 1.0
	_banner_bot_line.offset_top = -1.0
	_banner_bot_line.color = Color(UITheme.TEXT_MAIN.r, UITheme.TEXT_MAIN.g, UITheme.TEXT_MAIN.b, 0.35)
	_banner_bot_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_wrap.add_child(_banner_bot_line)

	_banner_lbl = UITheme.make_label("", 36, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 3)
	_banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_text_shadow(_banner_lbl, 0.90, 0, 2)
	_banner_wrap.add_child(_banner_lbl)

	# Damage report (shown after death)
	_damage_report_panel = PanelContainer.new()
	_damage_report_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_damage_report_panel.offset_left = -290
	_damage_report_panel.offset_right = -14
	_damage_report_panel.offset_top = -125
	_damage_report_panel.offset_bottom = 90
	_damage_report_panel.visible = false
	_damage_report_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dr_style: StyleBoxFlat = UITheme.accent_panel_style(Color(0.048, 0.068, 0.100, 0.90), UITheme.BORDER, UITheme.ACCENT, 5, 2, 14, 12)
	_damage_report_panel.add_theme_stylebox_override("panel", dr_style)
	add_child(_damage_report_panel)
	var dr_vb: VBoxContainer = VBoxContainer.new()
	dr_vb.add_theme_constant_override("separation", 6)
	dr_vb.add_child(UITheme.make_section_header("Combat Report"))
	_damage_report_lbl = UITheme.make_label("", 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	_damage_report_lbl.add_theme_constant_override("line_spacing", 3)
	dr_vb.add_child(_damage_report_lbl)
	_damage_report_panel.add_child(dr_vb)

	# Spectator bar
	_spectator_panel = PanelContainer.new()
	_spectator_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectator_panel.offset_left = -250
	_spectator_panel.offset_right = 250
	_spectator_panel.offset_top = -146
	_spectator_panel.offset_bottom = -102
	_spectator_panel.visible = false
	_spectator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spec_s: StyleBoxFlat = UITheme.glass_panel_style(Color(0.046, 0.066, 0.098, 0.88), UITheme.ACCENT_BLUE, 5, 1, 18, 8, 0.34, 8)
	spec_s.border_width_left = 2
	spec_s.border_width_right = 2
	_spectator_panel.add_theme_stylebox_override("panel", spec_s)
	add_child(_spectator_panel)
	_spectator_lbl = UITheme.make_label("SPECTATING", 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2)
	UITheme.apply_text_shadow(_spectator_lbl, 0.78, 0, 1)
	_spectator_panel.add_child(_spectator_lbl)

	# Scoreboard (TAB) — team-grouped crisp tactical table
	_scoreboard_panel = PanelContainer.new()
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.offset_left = -400
	_scoreboard_panel.offset_right = 400
	_scoreboard_panel.offset_top = -245
	_scoreboard_panel.offset_bottom = 245
	_scoreboard_panel.visible = false
	_scoreboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_panel.add_theme_stylebox_override("panel", UITheme.glass_panel_style(Color(0.044, 0.062, 0.092, 0.96), UITheme.BORDER_STRONG, 6, 1, 22, 18, 0.50, 16))
	add_child(_scoreboard_panel)
	var sb_vb: VBoxContainer = VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 8)
	var sb_top_bar: HBoxContainer = HBoxContainer.new()
	sb_top_bar.add_theme_constant_override("separation", 0)
	var sb_l_acc: ColorRect = ColorRect.new()
	sb_l_acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_l_acc.custom_minimum_size = Vector2(0, 2)
	sb_l_acc.color = UITheme.ACCENT_TEAL
	var sb_r_acc: ColorRect = ColorRect.new()
	sb_r_acc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_r_acc.custom_minimum_size = Vector2(0, 2)
	sb_r_acc.color = UITheme.ACCENT
	sb_top_bar.add_child(sb_l_acc)
	sb_top_bar.add_child(sb_r_acc)
	sb_vb.add_child(sb_top_bar)
	sb_vb.add_child(UITheme.make_label("SCOREBOARD", 24, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 3))
	_scoreboard_rows = VBoxContainer.new()
	_scoreboard_rows.add_theme_constant_override("separation", 4)
	sb_vb.add_child(_scoreboard_rows)
	_scoreboard_panel.add_child(sb_vb)

	# Match Results Screen
	_results_panel = PanelContainer.new()
	_results_panel.theme = app_theme
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -310
	_results_panel.offset_right = 310
	_results_panel.offset_top = -188
	_results_panel.offset_bottom = 188
	_results_panel.visible = false
	_results_panel.add_theme_stylebox_override("panel", UITheme.glass_panel_style(Color(0.052, 0.072, 0.106, 0.96), UITheme.BORDER_STRONG, 6, 1, 26, 22, 0.52, 18))
	add_child(_results_panel)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 14)
	_results_accent = ColorRect.new()
	_results_accent.custom_minimum_size = Vector2(0, 3)
	_results_accent.color = UITheme.ACCENT
	rv.add_child(_results_accent)
	_results_title = UITheme.make_label("MATCH COMPLETE", 40, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 3)
	UITheme.apply_text_shadow(_results_title, 0.80, 0, 2)
	_results_body = UITheme.make_label("", 14, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY_MEDIUM)
	_results_body.add_theme_constant_override("line_spacing", 4)
	rv.add_child(_results_title)
	rv.add_child(UITheme.make_divider(false, 0.40, UITheme.BORDER))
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

	# Pause menu
	_pause_panel = Control.new()
	_pause_panel.theme = app_theme
	_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	var pdim: ColorRect = ColorRect.new()
	pdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pdim.color = Color(0.016, 0.024, 0.042, 0.68)
	_pause_panel.add_child(pdim)
	var pc: CenterContainer = CenterContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(pc)
	var pp: PanelContainer = PanelContainer.new()
	pp.custom_minimum_size = Vector2(336, 312)
	pp.add_theme_stylebox_override("panel", UITheme.glass_panel_style(Color(0.052, 0.072, 0.106, 0.96), UITheme.BORDER_STRONG, 6, 1, 24, 20, 0.50, 18))
	pc.add_child(pp)
	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 10)
	var pp_accent: ColorRect = ColorRect.new()
	pp_accent.custom_minimum_size = Vector2(0, 3)
	pp_accent.color = UITheme.ACCENT
	pvb.add_child(pp_accent)
	var ptitle: Label = UITheme.make_label("PAUSED", 32, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 4)
	UITheme.apply_text_shadow(ptitle, 0.72, 0, 2)
	pvb.add_child(ptitle)
	pvb.add_child(UITheme.make_label("ESC TO RESUME", 10, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 2))
	pvb.add_child(UITheme.make_divider(false, 0.45, UITheme.BORDER))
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
	var bg: Color = Color(0.055, 0.105, 0.135, 0.68) if is_eq else (Color(0.036, 0.052, 0.080, 0.46) if has_any else Color(0.030, 0.044, 0.068, 0.28))
	var bd: Color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.80) if is_eq else (Color(0.68, 0.76, 0.86, 0.28) if has_any else Color(0.45, 0.52, 0.62, 0.16))
	return UITheme.panel_style(bg, bd, 4, 1, 5, 5)

func _make_pip_style(filled: bool, is_eq: bool) -> StyleBoxFlat:
	var bg: Color = (Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.98) if is_eq else Color(0.98, 0.97, 0.94, 0.96)) if filled else Color(0.08, 0.11, 0.16, 0.58)
	var bd: Color = Color(0.0, 0.0, 0.0, 0.58) if filled else Color(0.75, 0.82, 0.90, 0.32)
	return UITheme.panel_style(bg, bd, 2, 1, 0, 0)

func _process(delta: float) -> void:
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
				var fade_in: float = clampf((_banner_duration - _banner_timer) / 0.14, 0.0, 1.0)
				var fade_out: float = clampf(_banner_timer / 0.45, 0.0, 1.0)
				_banner_wrap.modulate.a = minf(fade_in, fade_out)

	# Damage flash & low-HP radial vignette pulse
	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * 2.4)
	if _armor_break_flash > 0.0:
		_armor_break_flash = maxf(0.0, _armor_break_flash - delta * 2.0)
		if _armor_lbl != null and _last_armor == 0:
			var ap_col: Color = Color(0.78, 0.82, 0.88, 0.52).lerp(UITheme.ACCENT, _armor_break_flash * 0.85)
			_armor_lbl.add_theme_color_override("font_color", ap_col)
			if _armor_icon != null:
				_armor_icon.set_tint(ap_col)

	var low_hp_pulse: float = 0.0
	if _last_hp_low and _last_hp > 0:
		_hp_pulse_time += delta * 5.2
		var p: float = 0.5 + 0.5 * sin(_hp_pulse_time)
		low_hp_pulse = 0.14 + 0.14 * p
		if _hp_lbl != null:
			var hcol: Color = UITheme.ACCENT.lerp(Color(1.0, 0.68, 0.68, 1.0), p * 0.45)
			_hp_lbl.add_theme_color_override("font_color", hcol)
		if _hp_bar_fill != null:
			_hp_bar_fill.color = UITheme.ACCENT.lerp(Color(1.0, 0.58, 0.54, 1.0), p * 0.45)
	if _damage_vignette != null:
		var vig_a: float = clampf(maxf(_damage_flash_alpha * 0.58, low_hp_pulse), 0.0, 0.64)
		_damage_vignette.modulate.a = vig_a

	# Subtle HP damage pop decay
	if _hp_pop > 0.0 and _hp_lbl != null:
		_hp_pop = maxf(0.0, _hp_pop - delta * 4.5)
		var sc: float = 1.0 + _hp_pop * 0.10
		_hp_lbl.pivot_offset = _hp_lbl.size * 0.5
		_hp_lbl.scale = Vector2.ONE if _hp_pop <= 0.0 else Vector2(sc, sc)

	# Low/empty ammo pulse & glyph tint
	if (_last_ammo_low or _last_ammo_empty) and not _last_inf:
		_ammo_pulse_time += delta * (7.0 if _last_ammo_empty else 4.2)
		var ap: float = 0.5 + 0.5 * sin(_ammo_pulse_time)
		if _ammo_lbl != null:
			var acol: Color = UITheme.ACCENT.lerp(Color(1.0, 0.72, 0.68, 1.0), ap * (0.50 if _last_ammo_empty else 0.30))
			_ammo_lbl.add_theme_color_override("font_color", acol)

	# Urgent timer pulse (last 10s or planted device)
	if (_last_timer_urgent or _last_timer_planted) and _timer_lbl != null:
		_timer_pulse_time += delta * (6.2 if _last_timer_planted else 4.6)
		var tp: float = 0.5 + 0.5 * sin(_timer_pulse_time)
		var tcol: Color = UITheme.ACCENT.lerp(Color(1.0, 0.86, 0.80, 1.0), tp * 0.50)
		_timer_lbl.add_theme_color_override("font_color", tcol)
		if _top_bar_bg != null:
			_top_bar_bg.queue_redraw()

	# Smooth kill feed slide-in & fade-out without rebuilding nodes every frame
	var changed: bool = false
	for i: int in range(_feed_entries.size() - 1, -1, -1):
		var e: Dictionary = _feed_entries[i]
		e["t"] = float(e["t"]) - delta
		e["age"] = float(e.get("age", 0.0)) + delta
		var pill: Control = e.get("node", null) as Control
		if pill != null and is_instance_valid(pill):
			var age: float = float(e["age"])
			var rem: float = float(e["t"])
			var alpha: float = clampf(rem / 0.85, 0.0, 1.0) * clampf(age / 0.14, 0.0, 1.0)
			pill.modulate.a = alpha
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
		_banner_top_line.color = Color(color.r, color.g, color.b, 0.42)
	if _banner_bot_line != null:
		_banner_bot_line.color = Color(color.r, color.g, color.b, 0.42)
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

		var edge_col: Color = UITheme.ACCENT_AMBER if is_sys else (UITheme.ACCENT if (is_hs or is_local_death) else (UITheme.ACCENT_TEAL if is_local_kill else UITheme.BORDER_STRONG))
		var bg_col: Color = Color(0.16, 0.055, 0.068, 0.88) if is_local_death else (Color(0.052, 0.112, 0.112, 0.88) if is_local_kill else Color(0.042, 0.060, 0.088, 0.84))
		var bd_col: Color = Color(edge_col.r, edge_col.g, edge_col.b, 0.62 if (is_local_kill or is_local_death or is_hs) else 0.34)

		var pill: PanelContainer = PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_END
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ps: StyleBoxFlat = UITheme.glass_panel_style(bg_col, bd_col, 4, 1, 10, 4, 0.28, 6)
		ps.border_width_right = 3
		ps.border_color = edge_col
		pill.add_theme_stylebox_override("panel", ps)

		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 7)
		hb.alignment = BoxContainer.ALIGNMENT_END
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var k_col: Color = UITheme.ACCENT_AMBER if is_sys else (UITheme.ACCENT_TEAL if is_local_kill else UITheme.TEXT_MAIN)
		var kl: Label = UITheme.make_label(kname, 12, k_col, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		UITheme.apply_text_shadow(kl, 0.65, 0, 1)
		hb.add_child(kl)

		var wp: PanelContainer = PanelContainer.new()
		wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wp_col: Color = UITheme.ACCENT_GOLD if is_hs else (UITheme.ACCENT_AMBER if is_sys else UITheme.TEXT_MUTED)
		wp.add_theme_stylebox_override("panel", UITheme.panel_style(Color(wp_col.r, wp_col.g, wp_col.b, 0.14), Color(wp_col.r, wp_col.g, wp_col.b, 0.44), 3, 1, 6, 1))
		wp.add_child(UITheme.make_label(wname, 9, wp_col, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1))
		hb.add_child(wp)

		if is_hs:
			var hs_p: PanelContainer = PanelContainer.new()
			hs_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hs_p.add_theme_stylebox_override("panel", UITheme.panel_style(Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.24), UITheme.ACCENT, 3, 1, 5, 1))
			hs_p.add_child(UITheme.make_label("HS", 9, Color(1.0, 0.90, 0.90), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1))
			hb.add_child(hs_p)

		var v_col: Color = UITheme.ACCENT if (is_local_death or is_self) else Color(0.76, 0.81, 0.87)
		var vl: Label = UITheme.make_label(vname, 12, v_col, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING)
		UITheme.apply_text_shadow(vl, 0.65, 0, 1)
		hb.add_child(vl)

		pill.add_child(hb)
		var rem: float = float(e["t"])
		var age: float = float(e.get("age", 0.0))
		pill.modulate.a = clampf(rem / 0.85, 0.0, 1.0) * clampf(age / 0.14, 0.0, 1.0)
		e["node"] = pill
		_kill_feed.add_child(pill)

func _draw_top_bar_bg() -> void:
	if _top_bar_bg == null:
		return
	var w: float = _top_bar_bg.size.x
	var cx: float = w * 0.5
	var bar_h: float = 38.0
	var bar_y: float = 2.0
	var center_hw: float = 56.0
	var wing_w: float = 236.0

	# Silky vertex-interpolated Attacker wing (left: deep slate-teal fading smoothly outward)
	_top_bar_bg.draw_polygon(
		PackedVector2Array([
			Vector2(cx - center_hw - wing_w, bar_y),
			Vector2(cx - center_hw, bar_y),
			Vector2(cx - center_hw, bar_y + bar_h),
			Vector2(cx - center_hw - wing_w, bar_y + bar_h),
		]),
		PackedColorArray([
			Color(0.05, 0.18, 0.17, 0.0),
			Color(0.05, 0.24, 0.22, 0.72),
			Color(0.04, 0.18, 0.17, 0.76),
			Color(0.05, 0.18, 0.17, 0.0),
		])
	)
	# Crisp bottom teal hairline accent fading outward
	_top_bar_bg.draw_polyline_colors(
		PackedVector2Array([Vector2(cx - center_hw - wing_w * 0.85, bar_y + bar_h), Vector2(cx - center_hw, bar_y + bar_h)]),
		PackedColorArray([Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.0), Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.85)]),
		1.6,
		true
	)

	# Silky vertex-interpolated Defender wing (right: deep slate-coral fading smoothly outward)
	_top_bar_bg.draw_polygon(
		PackedVector2Array([
			Vector2(cx + center_hw, bar_y),
			Vector2(cx + center_hw + wing_w, bar_y),
			Vector2(cx + center_hw + wing_w, bar_y + bar_h),
			Vector2(cx + center_hw, bar_y + bar_h),
		]),
		PackedColorArray([
			Color(0.28, 0.08, 0.10, 0.72),
			Color(0.22, 0.06, 0.08, 0.0),
			Color(0.22, 0.06, 0.08, 0.0),
			Color(0.24, 0.07, 0.09, 0.76),
		])
	)
	# Crisp bottom coral hairline accent fading outward
	_top_bar_bg.draw_polyline_colors(
		PackedVector2Array([Vector2(cx + center_hw, bar_y + bar_h), Vector2(cx + center_hw + wing_w * 0.85, bar_y + bar_h)]),
		PackedColorArray([Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.85), Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.0)]),
		1.6,
		true
	)

	# High-contrast dark slate center timer plate
	var urg_t: float = (0.5 + 0.5 * sin(_timer_pulse_time)) if (_last_timer_urgent or _last_timer_planted) else 0.0
	var center_col: Color = Color(0.042, 0.060, 0.092, 0.78).lerp(Color(0.32, 0.07, 0.09, 0.82), urg_t * 0.70)
	_top_bar_bg.draw_rect(Rect2(cx - center_hw, bar_y, center_hw * 2.0, bar_h), center_col, true)
	var rim_col: Color = Color(0.95, 0.94, 0.90, 0.34).lerp(UITheme.ACCENT, urg_t * 0.85)
	_top_bar_bg.draw_line(Vector2(cx - center_hw, bar_y + 0.5), Vector2(cx + center_hw, bar_y + 0.5), rim_col, 1.2)
	_top_bar_bg.draw_line(Vector2(cx - center_hw, bar_y + 1.0), Vector2(cx - center_hw, bar_y + bar_h), Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.36), 1.0)
	_top_bar_bg.draw_line(Vector2(cx + center_hw, bar_y + 1.0), Vector2(cx + center_hw, bar_y + bar_h), Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.36), 1.0)

	# Crisp thin angled chevron under center timer
	var line_col: Color = Color(0.96, 0.96, 0.94, 0.65).lerp(UITheme.ACCENT, urg_t * 0.75)
	var cy_bot: float = bar_y + bar_h + 1.0
	_top_bar_bg.draw_line(Vector2(cx - 46.0, cy_bot), Vector2(cx - 12.0, cy_bot + 10.0), line_col, 1.3, true)
	_top_bar_bg.draw_line(Vector2(cx + 46.0, cy_bot), Vector2(cx + 12.0, cy_bot + 10.0), line_col, 1.3, true)
	_top_bar_bg.draw_line(Vector2(cx - 12.0, cy_bot + 10.0), Vector2(cx, cy_bot + 17.0), line_col, 1.3, true)
	_top_bar_bg.draw_line(Vector2(cx + 12.0, cy_bot + 10.0), Vector2(cx, cy_bot + 17.0), line_col, 1.3, true)

	# Subtle diamond pips at outer wing anchors
	var dp_l: Vector2 = Vector2(cx - center_hw - wing_w + 18.0, bar_y + bar_h * 0.5)
	_top_bar_bg.draw_colored_polygon(PackedVector2Array([
		dp_l + Vector2(0, -4), dp_l + Vector2(4, 0), dp_l + Vector2(0, 4), dp_l + Vector2(-4, 0)
	]), Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.55))
	var dp_r: Vector2 = Vector2(cx + center_hw + wing_w - 18.0, bar_y + bar_h * 0.5)
	_top_bar_bg.draw_colored_polygon(PackedVector2Array([
		dp_r + Vector2(0, -4), dp_r + Vector2(4, 0), dp_r + Vector2(0, 4), dp_r + Vector2(-4, 0)
	]), Color(UITheme.ACCENT.r, UITheme.ACCENT.g, UITheme.ACCENT.b, 0.55))

func _draw_ammo_glyph() -> void:
	if _ammo_glyph == null:
		return
	var ratio: float = 1.0 if _last_inf else clampf(float(maxi(0, _last_mag)) / maxf(1.0, float(_last_mag_max)), 0.0, 1.0)
	var lit_count: int = 0 if _last_mag <= 0 else (3 if ratio > 0.66 else (2 if ratio > 0.30 else 1))
	var active_col: Color = UITheme.ACCENT if _last_ammo_low else Color(0.96, 0.95, 0.91, 0.90)
	var dim_col: Color = Color(0.55, 0.62, 0.70, 0.28)
	for i: int in range(3):
		var col: Color = active_col if i < lit_count else dim_col
		var bx: float = 1.0 + float(i) * 4.5
		_ammo_glyph.draw_rect(Rect2(bx - 0.5, 5.5, 3.6, 13.0), Color(0.0, 0.0, 0.0, 0.45), true)
		_ammo_glyph.draw_rect(Rect2(bx, 6.0, 2.6, 12.0), col, true)
		_ammo_glyph.draw_colored_polygon(PackedVector2Array([
			Vector2(bx, 6.0), Vector2(bx + 1.3, 2.5), Vector2(bx + 2.6, 6.0)
		]), col)

func _build_loadout_strip() -> void:
	_loadout_strip = Control.new()
	_loadout_strip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_loadout_strip.offset_left = -268
	_loadout_strip.offset_right = -12
	_loadout_strip.offset_top = -356
	_loadout_strip.offset_bottom = -96
	_loadout_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loadout_strip)

	# Soft wide right-edge gradient backing so weapon icons pop cleanly on sunlit walls/floors
	var strip_bg: TextureRect = TextureRect.new()
	strip_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip_bg.offset_left = -36
	strip_bg.offset_right = 12
	strip_bg.offset_top = 24
	strip_bg.offset_bottom = 6
	strip_bg.texture = _grad_br_tex
	strip_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip_bg.stretch_mode = TextureRect.STRETCH_SCALE
	strip_bg.modulate = Color(1.0, 1.0, 1.0, 0.72)
	strip_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_strip.add_child(strip_bg)

	# "YOU HAVE BOMB" banner with amber accent bar
	_loadout_bomb_banner = PanelContainer.new()
	_loadout_bomb_banner.position = Vector2(78, 0)
	_loadout_bomb_banner.size = Vector2(168, 28)
	_loadout_bomb_banner.visible = false
	_loadout_bomb_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bb_s: StyleBoxFlat = UITheme.glass_panel_style(Color(0.14, 0.10, 0.04, 0.84), Color(UITheme.ACCENT_GOLD.r, UITheme.ACCENT_GOLD.g, UITheme.ACCENT_GOLD.b, 0.72), 3, 1, 9, 3, 0.28, 6)
	bb_s.border_width_left = 3
	bb_s.border_color = UITheme.ACCENT_GOLD
	_loadout_bomb_banner.add_theme_stylebox_override("panel", bb_s)
	var b_hb: HBoxContainer = HBoxContainer.new()
	b_hb.alignment = BoxContainer.ALIGNMENT_END
	b_hb.add_theme_constant_override("separation", 6)
	b_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_pip: ColorRect = ColorRect.new()
	b_pip.custom_minimum_size = Vector2(6, 6)
	b_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b_pip.color = UITheme.ACCENT_GOLD
	b_hb.add_child(b_pip)
	var b_lbl: Label = UITheme.make_label("YOU HAVE BOMB", 10, Color(1.0, 0.94, 0.78, 0.98), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	UITheme.apply_text_shadow(b_lbl, 0.80, 0, 1)
	b_hb.add_child(b_lbl)
	_loadout_bomb_banner.add_child(b_hb)
	_loadout_strip.add_child(_loadout_bomb_banner)

	# Vertical rail + active highlight backdrop + diamonds + chevrons
	_loadout_line_gfx = Control.new()
	_loadout_line_gfx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loadout_line_gfx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_line_gfx.draw.connect(_draw_loadout_line_gfx)
	_loadout_strip.add_child(_loadout_line_gfx)

	# 3 stacked rows: top = Melee (3), mid = Secondary (2), bottom = Primary (1)
	var slot_defs: Array[Array] = [
		[GameEnums.WeaponSlot.MELEE, "3", 38.0, 62.0],
		[GameEnums.WeaponSlot.SECONDARY, "2", 108.0, 62.0],
		[GameEnums.WeaponSlot.PRIMARY, "1", 178.0, 74.0],
	]
	_loadout_slots.clear()
	for sd: Array in slot_defs:
		var slot_enum: int = int(sd[0])
		var key_str: String = str(sd[1])
		var top_y: float = float(sd[2])
		var row_h: float = float(sd[3])

		var row: Control = Control.new()
		row.position = Vector2(0, top_y)
		row.size = Vector2(256, row_h)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loadout_strip.add_child(row)

		var icon: BuyIcon = BuyIcon.new()
		icon.setup("knife" if slot_enum == GameEnums.WeaponSlot.MELEE else "classic", Color(1.0, 1.0, 1.0, 0.62), 2.0, 2.0)
		icon.position = Vector2(56, 3)
		icon.size = Vector2(142, 40 if slot_enum != GameEnums.WeaponSlot.PRIMARY else 44)
		row.add_child(icon)

		var name_lbl: Label = UITheme.make_label("", 11, Color(1.0, 0.99, 0.96, 0.98), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		name_lbl.position = Vector2(16, 44 if slot_enum != GameEnums.WeaponSlot.PRIMARY else 48)
		name_lbl.size = Vector2(180, 18)
		UITheme.apply_text_shadow(name_lbl, 0.90, 0, 1)
		row.add_child(name_lbl)

		var k_lbl: Label = UITheme.make_label(key_str, 11, Color(0.95, 0.95, 0.92, 0.80), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 0)
		k_lbl.position = Vector2(236, 15)
		k_lbl.size = Vector2(18, 18)
		UITheme.apply_text_shadow(k_lbl, 0.88, 0, 1)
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
	var rail_x: float = 212.0
	var seg_col: Color = Color(0.95, 0.95, 0.92, 0.42)
	for entry: Dictionary in _loadout_slots:
		if not bool(entry.get("has_item", false)):
			continue
		var top_y: float = float(entry["top_y"])
		var row_h: float = float(entry["row_h"])
		var cy: float = float(entry["cy"])
		var is_act: bool = bool(entry["active"])

		# Subtle faded active weapon highlight band
		if is_act:
			_loadout_line_gfx.draw_polygon(
				PackedVector2Array([
					Vector2(28.0, top_y),
					Vector2(rail_x - 2.0, top_y),
					Vector2(rail_x - 2.0, top_y + row_h - 6.0),
					Vector2(28.0, top_y + row_h - 6.0),
				]),
				PackedColorArray([
					Color(0.05, 0.08, 0.12, 0.0),
					Color(0.08, 0.16, 0.20, 0.46),
					Color(0.08, 0.16, 0.20, 0.46),
					Color(0.05, 0.08, 0.12, 0.0),
				])
			)
			_loadout_line_gfx.draw_line(
				Vector2(rail_x - 2.0, top_y + 2.0),
				Vector2(rail_x - 2.0, top_y + row_h - 8.0),
				Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.85),
				2.0
			)

		var col: Color = Color(1.0, 1.0, 1.0, 0.98) if is_act else Color(0.92, 0.92, 0.90, 0.56)

		# Vertical rail line segments above and below diamond marker
		_loadout_line_gfx.draw_line(Vector2(rail_x, cy - 26.0), Vector2(rail_x, cy - 8.0), seg_col, 1.2)
		_loadout_line_gfx.draw_line(Vector2(rail_x, cy + 8.0), Vector2(rail_x, cy + 28.0), seg_col, 1.2)

		# Diamond marker with crisp dark rim
		var ro: float = 5.4 if is_act else 4.2
		var r: float = 4.2 if is_act else 3.2
		_loadout_line_gfx.draw_colored_polygon(PackedVector2Array([
			Vector2(rail_x, cy - ro), Vector2(rail_x + ro, cy), Vector2(rail_x, cy + ro), Vector2(rail_x - ro, cy),
		]), Color(0.02, 0.03, 0.05, 0.65))
		_loadout_line_gfx.draw_colored_polygon(PackedVector2Array([
			Vector2(rail_x, cy - r), Vector2(rail_x + r, cy), Vector2(rail_x, cy + r), Vector2(rail_x - r, cy),
		]), UITheme.ACCENT_TEAL if is_act else col)

		# Subtle chevron » pointing right to key number
		var ch_col: Color = Color(1.0, 1.0, 1.0, 0.92 if is_act else 0.44)
		for ci: int in range(2):
			var ox: float = rail_x + 8.0 + float(ci) * 4.2
			_loadout_line_gfx.draw_line(Vector2(ox, cy - 4.0), Vector2(ox + 3.2, cy), ch_col, 1.25, true)
			_loadout_line_gfx.draw_line(Vector2(ox + 3.2, cy), Vector2(ox, cy + 4.0), ch_col, 1.25, true)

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
			var tint: Color = Color(1.0, 0.99, 0.96, 1.0) if is_act else Color(0.92, 0.94, 0.96, 0.62)
			if icon.icon_id != icon_id:
				icon.setup(icon_id, tint, 2.0, 2.0)
			else:
				icon.set_tint(tint)
			name_lbl.text = str(names.get(slot_enum, "")) if is_act else ""
			k_lbl.add_theme_color_override("font_color", UITheme.ACCENT_TEAL if is_act else Color(0.92, 0.93, 0.90, 0.66))
	if _loadout_line_gfx != null:
		_loadout_line_gfx.queue_redraw()

func update_vitals(hp: float, armor: float, credits: int, weapon_name: String, mag: int, reserve: int, inf: bool, _u_smoke: int, _u_flash: int, _u_disrupt: int) -> void:
	var hp_i: int = int(ceilf(hp))
	if hp_i != _last_hp:
		if _last_hp > 0 and hp_i < _last_hp and hp_i >= 0:
			var dmg_ratio: float = clampf(float(_last_hp - hp_i) / 40.0, 0.25, 1.0)
			_damage_flash_alpha = maxf(_damage_flash_alpha, dmg_ratio * 0.85)
			_hp_pop = 1.0
		_last_hp = hp_i
		_hp_lbl.text = "%d" % hp_i
		var is_low: bool = hp_i <= 30
		if is_low != _last_hp_low:
			_last_hp_low = is_low
			if not is_low:
				_hp_lbl.add_theme_color_override("font_color", Color(0.99, 0.98, 0.96, 1.0))
		if _hp_bar_fill != null:
			_hp_bar_fill.anchor_right = clampf(float(hp_i) / 100.0, 0.0, 1.0)
			if not is_low:
				_hp_bar_fill.color = UITheme.ACCENT_AMBER if hp_i <= 55 else Color(0.94, 0.93, 0.90, 0.92)

	var ap_i: int = int(ceilf(armor))
	if ap_i != _last_armor:
		if _last_armor > 0 and ap_i == 0:
			_armor_break_flash = 1.0
		_last_armor = ap_i
		_armor_lbl.text = "%d" % ap_i
		var ap_col: Color = Color(0.94, 0.97, 1.0, 0.96) if ap_i > 0 else Color(0.78, 0.82, 0.88, 0.50)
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
				_ammo_lbl.add_theme_color_override("font_color", Color(0.99, 0.98, 0.96, 1.0))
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
				_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.99, 0.96, 1.0))
				if _top_bar_bg != null:
					_top_bar_bg.queue_redraw()
	if phase_text != _last_phase:
		_last_phase = phase_text
		_phase_lbl.text = phase_text if (phase_text == "BUY PHASE" or phase_text == "DEVICE ACTIVE" or phase_text == "HALFTIME" or phase_text == "MATCH END") else ""
		var pcol: Color = UITheme.ACCENT if phase_text == "DEVICE ACTIVE" else (UITheme.ACCENT_TEAL if phase_text == "BUY PHASE" else Color(0.95, 0.94, 0.91, 0.90))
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
			_callout_pill.visible = not callout.is_empty()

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
	var fade: float = pow(1.0 - u, 1.75) * _blast_intensity
	var sz: Vector2 = _blast_overlay.size
	var center: Vector2 = sz * 0.5
	var max_r: float = maxf(sz.x, sz.y) * 0.80

	# Restrained warm atmospheric pulse instead of harsh blinding fill
	if u < 0.34:
		var fa: float = pow(1.0 - u / 0.34, 2.2) * 0.30 * _blast_intensity
		_blast_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.74, 0.46, fa))

	# Clean dual expanding shockwave rings
	_blast_overlay.draw_arc(center, max_r * ease_out, 0.0, TAU, 72, Color(1.0, 0.86, 0.58, fade * 0.58), 10.0 * (1.0 - u * 0.65), true)
	if u > 0.07:
		var u2: float = clampf((u - 0.07) / 0.93, 0.0, 1.0)
		var e2: float = 1.0 - pow(1.0 - u2, 2.5)
		_blast_overlay.draw_arc(center, max_r * 0.82 * e2, 0.0, TAU, 72, Color(1.0, 0.40, 0.24, pow(1.0 - u2, 1.65) * 0.42 * _blast_intensity), 14.0 * (1.0 - u2 * 0.60), true)

func set_prompt(text: String) -> void:
	if text != _last_prompt:
		_last_prompt = text
		_prompt_lbl.text = text
		if _prompt_pill != null:
			_prompt_pill.visible = not text.is_empty()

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

		// Crisp radiating starburst rays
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
		_heal_rect.modulate.a = clampf(amount * 1.4, 0.0, 0.34)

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
		var icon_col: Color = Color(1.0, 1.0, 1.0, 1.0) if is_eq else (Color(acol.r, acol.g, acol.b, 0.98) if has_any else Color(0.84, 0.87, 0.92, 0.40))
		aicon.set_tint(icon_col)
		kc.add_theme_stylebox_override("panel", UITheme.keycap_style(is_eq, UITheme.ACCENT_TEAL, has_any))
		klbl.add_theme_color_override("font_color", Color.WHITE if is_eq else (UITheme.TEXT_MAIN if has_any else UITheme.TEXT_DIM))
		if underline != null:
			underline.color = UITheme.ACCENT_TEAL if is_eq else (Color(1.0, 1.0, 1.0, 0.72) if has_any else Color(1.0, 1.0, 1.0, 0.16))
			underline.custom_minimum_size.y = 3 if is_eq else 2
		for i: int in range(pips.size()):
			var pr: PanelContainer = pips[i] as PanelContainer
			pr.add_theme_stylebox_override("panel", _make_pip_style(i < cnt, is_eq))

	if hint_text != _last_ability_hint:
		_last_ability_hint = hint_text
		if _ability_hint_lbl != null:
			_ability_hint_lbl.text = hint_text
		if _ability_hint_pill != null:
			_ability_hint_pill.visible = not hint_text.is_empty()

func set_practice_info(text: String) -> void:
	if text != _last_practice:
		_last_practice = text
		_practice_lbl.text = text
		if _practice_panel != null:
			_practice_panel.visible = not text.is_empty()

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

func set_gameplay_hud_visible(show_it: bool) -> void:
	if crosshair != null:
		crosshair.visible = show_it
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
		_ability_hint_pill.visible = show_it and not _last_ability_hint.is_empty()
	if objective_progress != null and not show_it:
		objective_progress.update_state(false, "", 0.0)

func is_pause_visible() -> bool:
	return _pause_panel.visible

func show_results(title: String, body: String, show_it: bool = true) -> void:
	_results_title.text = title
	_results_body.text = body
	var t_up: String = title.to_upper()
	var acc_col: Color = UITheme.ACCENT_TEAL if t_up.contains("VICTORY") else (UITheme.ACCENT if (t_up.contains("DEFEAT") or t_up.contains("DISCONNECTED")) else UITheme.ACCENT_GOLD)
	if _results_accent != null:
		_results_accent.color = acc_col
	_results_title.add_theme_color_override("font_color", acc_col if (t_up.contains("VICTORY") or t_up.contains("DEFEAT")) else UITheme.TEXT_MAIN)
	_results_panel.visible = show_it

func update_scoreboard(show_it: bool, rows: Array[Dictionary]) -> void:
	_scoreboard_panel.visible = show_it
	if not show_it:
		return
	for c: Node in _scoreboard_rows.get_children():
		c.queue_free()

	# Crisp column headers (margin-aligned to match row card inner padding)
	var hdr_margin: MarginContainer = MarginContainer.new()
	hdr_margin.add_theme_constant_override("margin_left", 11)
	hdr_margin.add_theme_constant_override("margin_right", 11)
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var cols: Array[Array] = [
		["PLAYER", 222, HORIZONTAL_ALIGNMENT_LEFT],
		["TEAM", 112, HORIZONTAL_ALIGNMENT_LEFT],
		["K", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["D", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["A", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["CREDITS", 92, HORIZONTAL_ALIGNMENT_RIGHT],
		["PING", 74, HORIZONTAL_ALIGNMENT_RIGHT],
	]
	for cd: Array in cols:
		var l: Label = UITheme.make_label(str(cd[0]), 10, UITheme.TEXT_MUTED, cd[2] as HorizontalAlignment, UITheme.FontRole.UI_BOLD, 1)
		l.custom_minimum_size = Vector2(float(cd[1]), 0)
		hdr_row.add_child(l)
	hdr_margin.add_child(hdr_row)
	_scoreboard_rows.add_child(hdr_margin)
	_scoreboard_rows.add_child(UITheme.make_divider(false, 0.50, UITheme.BORDER))

	# Group rows by team for cleaner tactical scanability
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
		var tcol: Color = GameEnums.team_color(team)
		var team_hdr: HBoxContainer = HBoxContainer.new()
		team_hdr.add_theme_constant_override("separation", 6)
		var bar_pip: ColorRect = ColorRect.new()
		bar_pip.custom_minimum_size = Vector2(3, 12)
		bar_pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar_pip.color = tcol
		team_hdr.add_child(bar_pip)
		team_hdr.add_child(UITheme.make_label(GameEnums.team_name(team).to_upper(), 10, tcol, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
		_scoreboard_rows.add_child(team_hdr)

		var team_rows: Array = grouped[team] as Array
		for idx: int in range(team_rows.size()):
			var r: Dictionary = team_rows[idx] as Dictionary
			var is_me: bool = (str(r.get("name", "")) == local_name)
			var row_bg: Color = Color(tcol.r * 0.22, tcol.g * 0.22, tcol.b * 0.22, 0.80) if is_me else (Color(0.088, 0.118, 0.165, 0.78) if idx % 2 == 0 else Color(0.068, 0.092, 0.130, 0.70))
			var row_card: PanelContainer = PanelContainer.new()
			var rs: StyleBoxFlat = UITheme.panel_style(row_bg, Color(tcol.r, tcol.g, tcol.b, 0.82) if is_me else UITheme.BORDER_SUBTLE, 3, 1, 10, 5)
			if is_me:
				rs.border_width_left = 3
			row_card.add_theme_stylebox_override("panel", rs)

			var hb: HBoxContainer = HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			var ping: int = int(r.get("ping", 0))
			var ping_col: Color = UITheme.ACCENT_GREEN if ping < 45 else (UITheme.ACCENT_AMBER if ping < 95 else UITheme.ACCENT)
			var vals: Array[Array] = [
				[str(r.get("name", "")).substr(0, 22), 222, HORIZONTAL_ALIGNMENT_LEFT, Color.WHITE if is_me else UITheme.TEXT_MAIN, UITheme.FontRole.HEADING],
				[GameEnums.team_name(team), 112, HORIZONTAL_ALIGNMENT_LEFT, tcol, UITheme.FontRole.UI_BOLD],
				[str(int(r.get("k", 0))), 54, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.TEXT_MAIN, UITheme.FontRole.UI_SEMI],
				[str(int(r.get("d", 0))), 54, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.TEXT_MUTED, UITheme.FontRole.UI],
				[str(int(r.get("a", 0))), 54, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.TEXT_MUTED, UITheme.FontRole.UI],
				["$%d" % int(r.get("credits", 0)), 92, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.ACCENT_GREEN, UITheme.FontRole.UI_SEMI],
				["%dms" % ping, 74, HORIZONTAL_ALIGNMENT_RIGHT, ping_col, UITheme.FontRole.UI_SEMI],
			]
			for vd: Array in vals:
				var l: Label = UITheme.make_label(str(vd[0]), 12, vd[3] as Color, vd[2] as HorizontalAlignment, int(vd[4]))
				l.custom_minimum_size = Vector2(float(vd[1]), 0)
				hb.add_child(l)
			row_card.add_child(hb)
			_scoreboard_rows.add_child(row_card)
