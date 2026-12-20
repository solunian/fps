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

# Top bar (minimal Valorant translucent strip)
var _top_bar: Control
var _top_bar_bg: Control
var _bl_panel: Control
var _br_panel: Control
var _callout_pill: Control
var _att_score_lbl: Label
var _def_score_lbl: Label
var _timer_lbl: Label
var _phase_lbl: Label
var _obj_status_lbl: Label
var _callout_lbl: Label

# Bottom bar (minimal floating numbers, no heavy boxes)
var _hp_lbl: Label
var _armor_lbl: Label
var _armor_icon: BuyIcon
var _credits_lbl: Label
var _weapon_lbl: Label
var _ammo_lbl: Label
var _reserve_lbl: Label
var _ammo_glyph: Control
var _util_lbl: Label
var _ability_bar: HBoxContainer
var _ability_slots: Dictionary = {} # utype -> {panel, icon, key, pips, underline, color, max}
var _heal_rect: ColorRect
var _ability_hint_lbl: Label

# Right-side Valorant loadout strip
var _loadout_strip: Control
var _loadout_line_gfx: Control
var _loadout_bomb_banner: PanelContainer
var _loadout_slots: Array[Dictionary] = [] # [slot3(melee), slot2(secondary), slot1(primary)]
var _last_loadout_sig: String = ""

# Center overlays
var objective_progress: ObjectiveProgressUI
var _blast_overlay: Control
var _blast_timer: float = 0.0
var _blast_duration: float = 1.65
var _blast_intensity: float = 1.0
var _banner_lbl: Label
var _banner_timer: float = 0.0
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
var _results_title: Label
var _results_body: Label
var _practice_lbl: Label
var _prompt_lbl: Label

var _feed_entries: Array[Dictionary] = []

# Dirty-check caches to eliminate redundant layout/text churn!
var _last_hp: int = -1
var _last_armor: int = -1
var _last_credits: int = -1
var _last_weapon: String = ""
var _last_mag: int = -1
var _last_res: int = -1
var _last_mag_max: int = 1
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
var _last_timer_urgent: bool = false

func _ready() -> void:
	layer = 5
	_build_hud()
	SettingsManager.settings_changed.connect(_refresh_ability_key_labels)

func _refresh_ability_key_labels() -> void:
	for ut_v: Variant in _ability_slots.keys():
		var ut: int = int(ut_v)
		var info: Dictionary = _ability_slots[ut] as Dictionary
		var klbl: Label = info.get("key", null) as Label
		if klbl != null:
			klbl.text = GameEnums.utility_key_label(ut)

func _build_hud() -> void:
	var app_theme: Theme = UITheme.build_app_theme()

	# Inside-smoke solid opaque haze overlay (prevents seeing through smokes when inside)
	_smoke_rect = ColorRect.new()
	_smoke_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_smoke_rect.color = Color(0.10, 0.12, 0.16, 0.0)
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

	# Subtle jade heal vignette pulse overlay
	_heal_rect = ColorRect.new()
	_heal_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_heal_rect.color = Color(0.18, 0.96, 0.62, 0.0)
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

	_callout_pill = Control.new()
	_callout_pill.position = Vector2(16, 186)
	_callout_pill.size = Vector2(220, 22)
	_callout_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout_lbl = UITheme.make_label("", 12, Color(0.95, 0.94, 0.92, 0.92), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 1)
	_callout_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_callout_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_callout_pill.add_child(_callout_lbl)
	add_child(_callout_pill)

	# Top center scoreboard strip (minimal Valorant translucent gradient wing bars + center timer)
	_top_bar = Control.new()
	_top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_bar.offset_left = -310
	_top_bar.offset_right = 310
	_top_bar.offset_top = 8
	_top_bar.offset_bottom = 82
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
	top_hb.custom_minimum_size = Vector2(0, 40)
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override("separation", 28)
	top_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(top_hb)

	_att_score_lbl = UITheme.make_label("0", 26, Color(0.95, 0.96, 0.95, 0.95), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY, 1)
	_att_score_lbl.custom_minimum_size = Vector2(44, 0)
	_att_score_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_att_score_lbl.add_theme_constant_override("shadow_offset_y", 1)

	_timer_lbl = UITheme.make_label("1:40", 28, Color(1.0, 0.99, 0.96, 0.98), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 1)
	_timer_lbl.custom_minimum_size = Vector2(88, 0)
	_timer_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.78))
	_timer_lbl.add_theme_constant_override("shadow_offset_y", 1)

	_def_score_lbl = UITheme.make_label("0", 26, Color(0.95, 0.96, 0.95, 0.95), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 1)
	_def_score_lbl.custom_minimum_size = Vector2(44, 0)
	_def_score_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	_def_score_lbl.add_theme_constant_override("shadow_offset_y", 1)

	top_hb.add_child(_att_score_lbl)
	top_hb.add_child(_timer_lbl)
	top_hb.add_child(_def_score_lbl)

	var sub_hb: HBoxContainer = HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.add_theme_constant_override("separation", 10)
	sub_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_vb.add_child(sub_hb)
	_phase_lbl = UITheme.make_label("", 10, Color(0.92, 0.92, 0.90, 0.72), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	_phase_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_phase_lbl.add_theme_constant_override("shadow_offset_y", 1)
	_obj_status_lbl = UITheme.make_label("", 10, UITheme.ACCENT_AMBER, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	_obj_status_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_obj_status_lbl.add_theme_constant_override("shadow_offset_y", 1)
	sub_hb.add_child(_phase_lbl)
	sub_hb.add_child(_obj_status_lbl)

	# Kill feed top-right (styled pill cards!)
	_kill_feed = VBoxContainer.new()
	_kill_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kill_feed.offset_left = -350
	_kill_feed.offset_right = -14
	_kill_feed.offset_top = 92
	_kill_feed.offset_bottom = 290
	_kill_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_feed.add_theme_constant_override("separation", 5)
	add_child(_kill_feed)

	# Practice stats label
	_practice_lbl = UITheme.make_label("", 12, UITheme.ACCENT_AMBER, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	_practice_lbl.position = Vector2(16, 212)
	_practice_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_practice_lbl.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_practice_lbl)

	# Bottom left: Minimal floating Shield + Armor + large HP (no heavy box!)
	_bl_panel = Control.new()
	_bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bl_panel.offset_left = 26
	_bl_panel.offset_right = 260
	_bl_panel.offset_top = -84
	_bl_panel.offset_bottom = -16
	_bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bl_panel)
	var bl_hb: HBoxContainer = HBoxContainer.new()
	bl_hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bl_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	bl_hb.add_theme_constant_override("separation", 10)
	bl_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bl_panel.add_child(bl_hb)

	var shield_wrap: HBoxContainer = HBoxContainer.new()
	shield_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	shield_wrap.add_theme_constant_override("separation", 4)
	shield_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_armor_icon = BuyIcon.new()
	_armor_icon.setup("shield_heavy", Color(0.92, 0.94, 0.96, 0.78), 1.0, 1.0)
	_armor_icon.custom_minimum_size = Vector2(20, 22)
	shield_wrap.add_child(_armor_icon)
	_armor_lbl = UITheme.make_label("0", 20, Color(0.92, 0.94, 0.96, 0.88), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 0)
	_armor_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_armor_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	_armor_lbl.add_theme_constant_override("shadow_offset_y", 1)
	shield_wrap.add_child(_armor_lbl)
	bl_hb.add_child(shield_wrap)

	_hp_lbl = UITheme.make_label("100", 46, Color(0.98, 0.98, 0.96, 0.98), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 1)
	_hp_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_hp_lbl.add_theme_constant_override("shadow_offset_y", 2)
	bl_hb.add_child(_hp_lbl)

	# Bottom right: Minimal floating Mag + Bullet pips + Reserve, Credits tucked underneath
	_br_panel = Control.new()
	_br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_br_panel.offset_left = -260
	_br_panel.offset_right = -24
	_br_panel.offset_top = -88
	_br_panel.offset_bottom = -14
	_br_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_br_panel)
	var br_vb: VBoxContainer = VBoxContainer.new()
	br_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	br_vb.alignment = BoxContainer.ALIGNMENT_END
	br_vb.add_theme_constant_override("separation", 2)
	br_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_br_panel.add_child(br_vb)

	var br_top: HBoxContainer = HBoxContainer.new()
	br_top.alignment = BoxContainer.ALIGNMENT_END
	br_top.add_theme_constant_override("separation", 8)
	br_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_lbl = UITheme.make_label("Classic", 12, UITheme.TEXT_MUTED)
	_weapon_lbl.visible = false # shown on right-side loadout strip
	_ammo_lbl = UITheme.make_label("12", 42, Color(0.98, 0.98, 0.96, 0.98), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.DISPLAY, 1)
	_ammo_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	_ammo_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_ammo_lbl.add_theme_constant_override("shadow_offset_y", 2)

	_ammo_glyph = Control.new()
	_ammo_glyph.custom_minimum_size = Vector2(14, 24)
	_ammo_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ammo_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_glyph.draw.connect(_draw_ammo_glyph)

	_reserve_lbl = UITheme.make_label("36", 22, Color(0.90, 0.90, 0.88, 0.82), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY_SEMI, 0)
	_reserve_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_reserve_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.80))
	_reserve_lbl.add_theme_constant_override("shadow_offset_y", 1)

	br_top.add_child(_weapon_lbl)
	br_top.add_child(_ammo_lbl)
	br_top.add_child(_ammo_glyph)
	br_top.add_child(_reserve_lbl)
	br_vb.add_child(br_top)

	_credits_lbl = UITheme.make_label("¤ 800", 13, Color(0.94, 0.93, 0.90, 0.88), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI, 1)
	_credits_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_credits_lbl.add_theme_constant_override("shadow_offset_y", 1)
	br_vb.add_child(_credits_lbl)

	_util_lbl = UITheme.make_label("", 11, UITheme.TEXT_MUTED)
	_util_lbl.visible = false
	br_vb.add_child(_util_lbl)

	# Right-side Valorant vertical loadout strip (slots 3 Knife, 2 Sidearm, 1 Primary)
	_build_loadout_strip()

	# Circular Interact / Objective progress ring (center-low, matches KillIndicatorUI style)
	objective_progress = ObjectiveProgressUI.new()
	add_child(objective_progress)

	# Full-screen circular shockwave blast overlay triggered on bomb detonation
	_blast_overlay = Control.new()
	_blast_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blast_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_blast_overlay.draw.connect(_draw_blast_overlay)
	add_child(_blast_overlay)

	# Bottom-center minimal Valorant ability bar (no heavy boxes, slightly larger for visibility)
	_ability_bar = HBoxContainer.new()
	_ability_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_ability_bar.offset_left = -180
	_ability_bar.offset_right = 180
	_ability_bar.offset_top = -86
	_ability_bar.offset_bottom = -14
	_ability_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_ability_bar.add_theme_constant_override("separation", 20)
	_ability_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ability_bar)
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
		slot.custom_minimum_size = Vector2(64, 68)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var svb: VBoxContainer = VBoxContainer.new()
		svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.alignment = BoxContainer.ALIGNMENT_END
		svb.add_theme_constant_override("separation", 4)
		slot.add_child(svb)
		var aicon: BuyIcon = BuyIcon.new()
		aicon.setup(iid, acol, 1.0, 1.0)
		aicon.custom_minimum_size = Vector2(32, 32)
		aicon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		svb.add_child(aicon)
		var pip_hb: HBoxContainer = HBoxContainer.new()
		pip_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pip_hb.add_theme_constant_override("separation", 4)
		var pips: Array[ColorRect] = []
		for _pi: int in range(max_c):
			var pr: ColorRect = ColorRect.new()
			pr.custom_minimum_size = Vector2(9 if max_c >= 3 else (12 if max_c == 2 else 20), 5)
			pr.color = Color(1.0, 1.0, 1.0, 0.35)
			pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip_hb.add_child(pr)
			pips.append(pr)
		svb.add_child(pip_hb)
		var underline: ColorRect = ColorRect.new()
		underline.custom_minimum_size = Vector2(54, 2)
		underline.color = Color(1.0, 1.0, 1.0, 0.32)
		underline.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
		svb.add_child(underline)
		var k_lbl: Label = UITheme.make_label(kstr, 12, Color(0.98, 0.98, 0.96, 0.92), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
		k_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
		k_lbl.add_theme_constant_override("shadow_offset_y", 1)
		svb.add_child(k_lbl)
		_ability_bar.add_child(slot)
		_ability_slots[ut] = {"panel": slot, "icon": aicon, "key": k_lbl, "pips": pips, "underline": underline, "color": acol, "max": max_c}

	# Equipped ability crosshair hint
	_ability_hint_lbl = UITheme.make_label("", 12, Color(1.0, 0.90, 0.62), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 1)
	_ability_hint_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_ability_hint_lbl.offset_left = -280
	_ability_hint_lbl.offset_right = 280
	_ability_hint_lbl.offset_top = 108
	_ability_hint_lbl.offset_bottom = 132
	_ability_hint_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.92))
	_ability_hint_lbl.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_ability_hint_lbl)

	# Context prompt
	_prompt_lbl = UITheme.make_label("", 13, Color(1.0, 0.90, 0.55), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 1)
	_prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_lbl.offset_left = -240
	_prompt_lbl.offset_right = 240
	_prompt_lbl.offset_top = 144
	_prompt_lbl.offset_bottom = 168
	_prompt_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_prompt_lbl.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_prompt_lbl)

	# Announcement banner
	_banner_lbl = UITheme.make_label("", 40, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 3)
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -360
	_banner_lbl.offset_right = 360
	_banner_lbl.offset_top = 98
	_banner_lbl.offset_bottom = 160
	_banner_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_banner_lbl.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_banner_lbl)

	# Damage report (shown after death)
	_damage_report_panel = PanelContainer.new()
	_damage_report_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_damage_report_panel.offset_left = -280
	_damage_report_panel.offset_right = -14
	_damage_report_panel.offset_top = -125
	_damage_report_panel.offset_bottom = 85
	_damage_report_panel.visible = false
	_damage_report_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dr_style: StyleBoxFlat = UITheme.panel_style(UITheme.BG_DARK, UITheme.BORDER, 5, 1, 14, 12)
	_damage_report_panel.add_theme_stylebox_override("panel", dr_style)
	add_child(_damage_report_panel)
	_damage_report_lbl = UITheme.make_label("", 12, UITheme.TEXT_MAIN)
	_damage_report_panel.add_child(_damage_report_lbl)

	# Spectator bar
	_spectator_panel = PanelContainer.new()
	_spectator_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectator_panel.offset_left = -240
	_spectator_panel.offset_right = 240
	_spectator_panel.offset_top = -138
	_spectator_panel.offset_bottom = -92
	_spectator_panel.visible = false
	_spectator_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spectator_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_DARK, UITheme.ACCENT_BLUE, 5, 1, 16, 8))
	add_child(_spectator_panel)
	_spectator_lbl = UITheme.make_label("SPECTATING", 14, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_BOLD, 1)
	_spectator_panel.add_child(_spectator_lbl)

	# Scoreboard (TAB) — crisp aligned grid columns!
	_scoreboard_panel = PanelContainer.new()
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.offset_left = -390
	_scoreboard_panel.offset_right = 390
	_scoreboard_panel.offset_top = -230
	_scoreboard_panel.offset_bottom = 230
	_scoreboard_panel.visible = false
	_scoreboard_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.055, 0.075, 0.105, 0.96), UITheme.BORDER, 6, 1, 20, 16))
	add_child(_scoreboard_panel)
	var sb_vb: VBoxContainer = VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 8)
	var sb_accent: ColorRect = ColorRect.new()
	sb_accent.custom_minimum_size = Vector2(0, 2)
	sb_accent.color = UITheme.ACCENT
	sb_vb.add_child(sb_accent)
	sb_vb.add_child(UITheme.make_label("SCOREBOARD", 24, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 2))
	_scoreboard_rows = VBoxContainer.new()
	_scoreboard_rows.add_theme_constant_override("separation", 4)
	sb_vb.add_child(_scoreboard_rows)
	_scoreboard_panel.add_child(sb_vb)

	# Match Results Screen
	_results_panel = PanelContainer.new()
	_results_panel.theme = app_theme
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -300
	_results_panel.offset_right = 300
	_results_panel.offset_top = -180
	_results_panel.offset_bottom = 180
	_results_panel.visible = false
	_results_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1, 24, 20))
	add_child(_results_panel)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 14)
	var res_accent: ColorRect = ColorRect.new()
	res_accent.custom_minimum_size = Vector2(0, 3)
	res_accent.color = UITheme.ACCENT
	rv.add_child(res_accent)
	_results_title = UITheme.make_label("MATCH COMPLETE", 38, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 3)
	_results_body = UITheme.make_label("", 14, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY)
	rv.add_child(_results_title)
	rv.add_child(_results_body)
	var rb_row: HBoxContainer = HBoxContainer.new()
	rb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rb_row.add_theme_constant_override("separation", 10)
	var rematch_b: Button = UITheme.make_button("PLAY AGAIN", true, 38)
	rematch_b.focus_mode = Control.FOCUS_NONE
	rematch_b.custom_minimum_size = Vector2(140, 38)
	rematch_b.pressed.connect(func() -> void: rematch_requested.emit())
	var lobby_b: Button = UITheme.make_button("LOBBY", false, 38)
	lobby_b.focus_mode = Control.FOCUS_NONE
	lobby_b.custom_minimum_size = Vector2(115, 38)
	lobby_b.pressed.connect(func() -> void: return_to_lobby_requested.emit())
	var menu_b: Button = UITheme.make_button("MAIN MENU", false, 38)
	menu_b.focus_mode = Control.FOCUS_NONE
	menu_b.custom_minimum_size = Vector2(125, 38)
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
	pdim.color = Color(0.02, 0.03, 0.05, 0.72)
	_pause_panel.add_child(pdim)
	var pc: CenterContainer = CenterContainer.new()
	pc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(pc)
	var pp: PanelContainer = PanelContainer.new()
	pp.custom_minimum_size = Vector2(320, 290)
	pp.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1, 22, 18))
	pc.add_child(pp)
	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 10)
	var pp_accent: ColorRect = ColorRect.new()
	pp_accent.custom_minimum_size = Vector2(0, 3)
	pp_accent.color = UITheme.ACCENT
	pvb.add_child(pp_accent)
	pvb.add_child(UITheme.make_label("PAUSED", 30, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.DISPLAY, 3))
	var res_b: Button = UITheme.make_button("RESUME", true, 38)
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

func _process(delta: float) -> void:
	if _blast_timer > 0.0:
		_blast_timer = maxf(0.0, _blast_timer - delta)
		if _blast_overlay != null:
			_blast_overlay.queue_redraw()
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_lbl.text = ""
	var changed: bool = false
	for i: int in range(_feed_entries.size() - 1, -1, -1):
		_feed_entries[i]["t"] = float(_feed_entries[i]["t"]) - delta
		if float(_feed_entries[i]["t"]) <= 0.0:
			_feed_entries.remove_at(i)
			changed = true
	if changed:
		_rebuild_kill_feed()

func show_banner(text: String, duration: float = 3.0, color: Color = UITheme.TEXT_MAIN) -> void:
	_banner_lbl.text = text
	_banner_lbl.add_theme_color_override("font_color", color)
	_banner_timer = duration

func push_kill_feed(killer: String, weapon: String, victim: String, is_headshot: bool) -> void:
	_feed_entries.append({"k": killer, "w": weapon, "v": victim, "t": 5.5, "hs": is_headshot})
	while _feed_entries.size() > 5:
		_feed_entries.pop_front()
	_rebuild_kill_feed()

func _rebuild_kill_feed() -> void:
	for c: Node in _kill_feed.get_children():
		c.queue_free()
	for e: Dictionary in _feed_entries:
		var is_hs: bool = bool(e["hs"])
		var pill: PanelContainer = PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_SHRINK_END
		var ps: StyleBoxFlat = UITheme.panel_style(Color(0.055, 0.075, 0.105, 0.84), UITheme.ACCENT_AMBER if is_hs else UITheme.BORDER_SUBTLE, 4, 1, 10, 4)
		pill.add_theme_stylebox_override("panel", ps)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.add_child(UITheme.make_label(str(e["k"]), 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))
		hb.add_child(UITheme.make_badge(str(e["w"]), UITheme.ACCENT_AMBER if is_hs else UITheme.TEXT_MUTED))
		if is_hs:
			hb.add_child(UITheme.make_badge("HS", UITheme.ACCENT))
		hb.add_child(UITheme.make_label(str(e["v"]), 12, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING))
		pill.add_child(hb)
		_kill_feed.add_child(pill)

func _draw_top_bar_bg() -> void:
	if _top_bar_bg == null:
		return
	var w: float = _top_bar_bg.size.x
	var cx: float = w * 0.5
	var bar_h: float = 38.0
	var bar_y: float = 2.0

	# Attacker wing (left): soft teal-green gradient fading outward
	var att_w: float = 230.0
	var steps: int = 10
	for i: int in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var x0: float = (cx - 56.0) - att_w * t1
		var x1: float = (cx - 56.0) - att_w * t0
		var a: float = lerpf(0.38, 0.0, t0 * t0)
		_top_bar_bg.draw_rect(Rect2(x0, bar_y, x1 - x0 + 0.5, bar_h), Color(0.14, 0.62, 0.54, a), true)

	# Defender wing (right): soft coral-red gradient fading outward
	var def_w: float = 230.0
	for i: int in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var x0: float = (cx + 56.0) + def_w * t0
		var x1: float = (cx + 56.0) + def_w * t1
		var a: float = lerpf(0.38, 0.0, t0 * t0)
		_top_bar_bg.draw_rect(Rect2(x0, bar_y, x1 - x0 + 0.5, bar_h), Color(0.86, 0.24, 0.28, a), true)

	# Subtle translucent center backing behind timer
	_top_bar_bg.draw_rect(Rect2(cx - 56.0, bar_y, 112.0, bar_h), Color(0.05, 0.07, 0.10, 0.26), true)

	# Crisp thin angled chevron under center timer (signature Valorant silhouette)
	var line_col: Color = Color(0.96, 0.96, 0.94, 0.72)
	var cy_bot: float = bar_y + bar_h + 1.0
	_top_bar_bg.draw_line(Vector2(cx - 44.0, cy_bot), Vector2(cx - 12.0, cy_bot + 10.0), line_col, 1.4, true)
	_top_bar_bg.draw_line(Vector2(cx + 44.0, cy_bot), Vector2(cx + 12.0, cy_bot + 10.0), line_col, 1.4, true)
	_top_bar_bg.draw_line(Vector2(cx - 12.0, cy_bot + 10.0), Vector2(cx, cy_bot + 18.0), line_col, 1.4, true)
	_top_bar_bg.draw_line(Vector2(cx + 12.0, cy_bot + 10.0), Vector2(cx, cy_bot + 18.0), line_col, 1.4, true)

	# Tiny diamond pips at outer ends of wings
	var dp_l: Vector2 = Vector2(cx - 56.0 - att_w + 14.0, bar_y + bar_h * 0.5)
	_top_bar_bg.draw_colored_polygon(PackedVector2Array([
		dp_l + Vector2(0, -5), dp_l + Vector2(5, 0), dp_l + Vector2(0, 5), dp_l + Vector2(-5, 0)
	]), Color(0.28, 0.92, 0.78, 0.55))
	var dp_r: Vector2 = Vector2(cx + 56.0 + def_w - 14.0, bar_y + bar_h * 0.5)
	_top_bar_bg.draw_colored_polygon(PackedVector2Array([
		dp_r + Vector2(0, -5), dp_r + Vector2(5, 0), dp_r + Vector2(0, 5), dp_r + Vector2(-5, 0)
	]), Color(1.0, 0.36, 0.40, 0.55))

func _draw_ammo_glyph() -> void:
	if _ammo_glyph == null:
		return
	var col: Color = Color(0.95, 0.94, 0.90, 0.78)
	for i: int in range(3):
		var bx: float = 1.0 + float(i) * 4.2
		_ammo_glyph.draw_rect(Rect2(bx, 6.0, 2.6, 12.0), col, true)
		_ammo_glyph.draw_colored_polygon(PackedVector2Array([
			Vector2(bx, 6.0), Vector2(bx + 1.3, 2.5), Vector2(bx + 2.6, 6.0)
		]), col)

func _build_loadout_strip() -> void:
	_loadout_strip = Control.new()
	_loadout_strip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_loadout_strip.offset_left = -256
	_loadout_strip.offset_right = -14
	_loadout_strip.offset_top = -356
	_loadout_strip.offset_bottom = -96
	_loadout_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loadout_strip)

	# Optional "YOU HAVE THE BOMB" badge above the loadout stack (matches Image 4)
	_loadout_bomb_banner = PanelContainer.new()
	_loadout_bomb_banner.position = Vector2(68, 0)
	_loadout_bomb_banner.size = Vector2(158, 30)
	_loadout_bomb_banner.visible = false
	_loadout_bomb_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loadout_bomb_banner.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.92, 0.90, 0.84, 0.24), Color(1.0, 0.95, 0.80, 0.42), 2, 1, 8, 3))
	var b_hb: HBoxContainer = HBoxContainer.new()
	b_hb.alignment = BoxContainer.ALIGNMENT_END
	b_hb.add_theme_constant_override("separation", 6)
	b_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_lbl: Label = UITheme.make_label("YOU HAVE BOMB", 10, Color(1.0, 0.98, 0.92, 0.96), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	b_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.72))
	b_lbl.add_theme_constant_override("shadow_offset_y", 1)
	b_hb.add_child(b_lbl)
	_loadout_bomb_banner.add_child(b_hb)
	_loadout_strip.add_child(_loadout_bomb_banner)

	# Vertical rail + diamonds + chevrons drawn behind slot keys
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
		row.size = Vector2(242, row_h)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loadout_strip.add_child(row)

		var icon: BuyIcon = BuyIcon.new()
		icon.setup("knife" if slot_enum == GameEnums.WeaponSlot.MELEE else "classic", Color(1.0, 1.0, 1.0, 0.42), 2.0, 2.0)
		icon.position = Vector2(46, 2)
		icon.size = Vector2(142, 42 if slot_enum != GameEnums.WeaponSlot.PRIMARY else 46)
		row.add_child(icon)

		var name_lbl: Label = UITheme.make_label("", 11, Color(1.0, 1.0, 1.0, 0.96), HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
		name_lbl.position = Vector2(12, 44 if slot_enum != GameEnums.WeaponSlot.PRIMARY else 48)
		name_lbl.size = Vector2(174, 18)
		name_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		name_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(name_lbl)

		var k_lbl: Label = UITheme.make_label(key_str, 11, Color(0.95, 0.95, 0.92, 0.72), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 0)
		k_lbl.position = Vector2(226, 15)
		k_lbl.size = Vector2(16, 18)
		k_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
		k_lbl.add_theme_constant_override("shadow_offset_y", 1)
		row.add_child(k_lbl)

		_loadout_slots.append({
			"slot": slot_enum,
			"row": row,
			"icon": icon,
			"name": name_lbl,
			"key": k_lbl,
			"active": false,
			"has_item": (slot_enum != GameEnums.WeaponSlot.PRIMARY),
			"cy": top_y + 24.0,
		})

func _draw_loadout_line_gfx() -> void:
	if _loadout_line_gfx == null:
		return
	var rail_x: float = 204.0
	var seg_col: Color = Color(0.95, 0.95, 0.92, 0.40)
	for entry: Dictionary in _loadout_slots:
		if not bool(entry.get("has_item", false)):
			continue
		var cy: float = float(entry["cy"])
		var is_act: bool = bool(entry["active"])
		var col: Color = Color(1.0, 1.0, 1.0, 0.98) if is_act else Color(0.92, 0.92, 0.90, 0.44)

		# Vertical line segments above and below diamond marker
		_loadout_line_gfx.draw_line(Vector2(rail_x, cy - 26.0), Vector2(rail_x, cy - 8.0), seg_col, 1.2)
		_loadout_line_gfx.draw_line(Vector2(rail_x, cy + 8.0), Vector2(rail_x, cy + 28.0), seg_col, 1.2)

		# Small diamond marker
		var r: float = 4.6 if is_act else 3.6
		_loadout_line_gfx.draw_colored_polygon(PackedVector2Array([
			Vector2(rail_x, cy - r),
			Vector2(rail_x + r, cy),
			Vector2(rail_x, cy + r),
			Vector2(rail_x - r, cy),
		]), col)

		# Subtle chevron » pointing right to key number
		var ch_col: Color = Color(1.0, 1.0, 1.0, 0.85 if is_act else 0.36)
		for ci: int in range(2):
			var ox: float = rail_x + 8.0 + float(ci) * 4.0
			_loadout_line_gfx.draw_line(Vector2(ox, cy - 4.0), Vector2(ox + 3.2, cy), ch_col, 1.2, true)
			_loadout_line_gfx.draw_line(Vector2(ox + 3.2, cy), Vector2(ox, cy + 4.0), ch_col, 1.2, true)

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
			if icon.icon_id != icon_id:
				icon.setup(icon_id, Color(1.0, 1.0, 1.0, 0.98 if is_act else 0.38), 2.0, 2.0)
			else:
				icon.set_tint(Color(1.0, 1.0, 1.0, 0.98 if is_act else 0.38))
			name_lbl.text = str(names.get(slot_enum, "")) if is_act else ""
			k_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.98) if is_act else Color(0.92, 0.92, 0.90, 0.54))
	if _loadout_line_gfx != null:
		_loadout_line_gfx.queue_redraw()

func update_vitals(hp: float, armor: float, credits: int, weapon_name: String, mag: int, reserve: int, inf: bool, _u_smoke: int, _u_flash: int, _u_disrupt: int) -> void:
	var hp_i: int = int(ceilf(hp))
	if hp_i != _last_hp:
		_last_hp = hp_i
		_hp_lbl.text = "%d" % hp_i
		var is_low: bool = hp_i <= 30
		if is_low != _last_hp_low:
			_last_hp_low = is_low
			_hp_lbl.add_theme_color_override("font_color", UITheme.ACCENT if is_low else Color(0.98, 0.98, 0.96, 0.98))

	var ap_i: int = int(ceilf(armor))
	if ap_i != _last_armor:
		_last_armor = ap_i
		_armor_lbl.text = "%d" % ap_i
		var ap_col: Color = Color(0.95, 0.96, 0.98, 0.92) if ap_i > 0 else Color(0.80, 0.84, 0.88, 0.42)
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

	if mag != _last_mag or reserve != _last_res:
		_last_mag = mag
		_last_res = reserve
		if mag > _last_mag_max:
			_last_mag_max = mag
		if inf and mag >= 0:
			_ammo_lbl.text = "∞"
			_reserve_lbl.text = ""
			if _ammo_glyph != null:
				_ammo_glyph.visible = false
		else:
			_ammo_lbl.text = "%d" % mag
			_reserve_lbl.text = "%d" % reserve
			if _ammo_glyph != null:
				_ammo_glyph.visible = true
		var ratio: float = 1.0 if inf else clampf(float(mag) / maxf(1.0, float(_last_mag_max)), 0.0, 1.0)
		var ammo_low: bool = (not inf and ratio <= 0.25 and _last_mag_max > 1)
		if ammo_low != _last_ammo_low:
			_last_ammo_low = ammo_low
			_ammo_lbl.add_theme_color_override("font_color", UITheme.ACCENT if ammo_low else Color(0.98, 0.98, 0.96, 0.98))

func update_round_bar(att: int, def: int, timer_sec: float, phase_text: String, obj_text: String, callout: String) -> void:
	if att != _last_att:
		_last_att = att
		_att_score_lbl.text = "%d" % att
	if def != _last_def:
		_last_def = def
		_def_score_lbl.text = "%d" % def
	var s: int = maxi(0, int(ceilf(timer_sec)))
	if s != _last_sec:
		_last_sec = s
		_timer_lbl.text = "%d:%02d" % [s / 60, s % 60]
		var urgent: bool = (s <= 15 and s > 0) or phase_text == "DEVICE ACTIVE"
		if urgent != _last_timer_urgent:
			_last_timer_urgent = urgent
			_timer_lbl.add_theme_color_override("font_color", UITheme.ACCENT if urgent else Color(1.0, 0.99, 0.96, 0.98))
	if phase_text != _last_phase:
		_last_phase = phase_text
		_phase_lbl.text = phase_text if (phase_text == "BUY PHASE" or phase_text == "DEVICE ACTIVE" or phase_text == "HALFTIME" or phase_text == "MATCH END") else ""
	if obj_text != _last_obj:
		_last_obj = obj_text
		_obj_status_lbl.text = obj_text
	if callout != _last_callout:
		_last_callout = callout
		_callout_lbl.text = callout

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
	var ease_out: float = 1.0 - pow(1.0 - u, 2.8)
	var fade: float = pow(1.0 - u, 1.55) * _blast_intensity
	var sz: Vector2 = _blast_overlay.size
	var center: Vector2 = sz * 0.5
	var max_r: float = maxf(sz.x, sz.y) * 0.85

	# Warm radial screen flash
	if u < 0.42:
		var fa: float = pow(1.0 - u / 0.42, 2.0) * 0.58 * _blast_intensity
		_blast_overlay.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.72, 0.42, fa))

	# Expanding circular blast shockwave rings on screen
	_blast_overlay.draw_arc(center, max_r * ease_out, 0.0, TAU, 72, Color(1.0, 0.82, 0.48, fade * 0.72), 18.0 * (1.0 - u * 0.6))
	if u > 0.08:
		var u2: float = clampf((u - 0.08) / 0.92, 0.0, 1.0)
		var e2: float = 1.0 - pow(1.0 - u2, 2.4)
		_blast_overlay.draw_arc(center, max_r * 0.85 * e2, 0.0, TAU, 72, Color(1.0, 0.34, 0.20, pow(1.0 - u2, 1.4) * 0.58 * _blast_intensity), 26.0 * (1.0 - u2 * 0.5))

func set_prompt(text: String) -> void:
	if text != _last_prompt:
		_last_prompt = text
		_prompt_lbl.text = text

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

		// Long, sharp radiating starburst rays matching Phoenix flash reference
		float r1 = pow(max(0.0001, abs(cos(ang * 4.5 + 0.35 + seed_phase))), 20.0);
		float r2 = pow(max(0.0001, abs(sin(ang * 6.5 - 0.8 + seed_phase * 0.7))), 15.0);
		float r3 = pow(max(0.0001, abs(cos(ang * 13.0 + 1.2 + seed_phase * 0.4))), 28.0);
		float r4 = 0.5 + 0.5 * cos(ang * 34.0 - 0.4 + seed_phase * 1.1);
		float rays = clamp(r1 * 1.0 + r2 * 0.72 + r3 * 0.58 + r4 * 0.16, 0.0, 1.35);

		float ray_falloff = exp(-dist * 0.95);
		float core_glow = exp(-dist * 7.2);
		float mid_glow = exp(-dist * 2.4);

		// Warm muted orange-brown wash filling the entire screen
		vec3 bg_col = vec3(0.45, 0.27, 0.20);
		vec3 ray_orange = vec3(0.96, 0.36, 0.15);
		vec3 ray_gold = vec3(1.0, 0.78, 0.35);
		vec3 core_white = vec3(1.0, 0.98, 0.74);

		vec3 col = bg_col;
		col = mix(col, ray_orange, clamp(rays * (0.48 + 0.52 * ray_falloff), 0.0, 1.0));
		col = mix(col, ray_gold, clamp(mid_glow * 0.62 + rays * mid_glow * 0.58, 0.0, 1.0));
		col = mix(col, core_white, clamp(core_glow * 1.30, 0.0, 1.0));

		float peak_wash = smoothstep(0.75, 1.0, intensity);
		col = mix(col, vec3(1.0, 0.90, 0.68), peak_wash * 0.18);

		float base_a = smoothstep(0.0, 0.42, intensity);
		float a = clamp(base_a + (1.0 - base_a) * mid_glow * intensity * 0.35, 0.0, 1.0);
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
		_heal_rect.color.a = clampf(amount, 0.0, 0.22)

func set_smoke_blind(amount: float) -> void:
	if _smoke_rect != null:
		_smoke_rect.color.a = clampf(amount, 0.0, 0.995)

func update_abilities(counts: Dictionary, equipped_utype: int, hint_text: String = "") -> void:
	for ut_v: Variant in _ability_slots.keys():
		var ut: int = int(ut_v)
		var info: Dictionary = _ability_slots[ut] as Dictionary
		var aicon: BuyIcon = info["icon"] as BuyIcon
		var klbl: Label = info["key"] as Label
		var pips: Array = info["pips"] as Array
		var underline: ColorRect = info.get("underline", null) as ColorRect
		var acol: Color = info["color"] as Color
		var cnt: int = int(counts.get(ut, 0))
		var is_eq: bool = (ut == equipped_utype and equipped_utype != GameEnums.UtilityType.NONE)
		var has_any: bool = cnt > 0
		var icon_col: Color = Color(1.0, 1.0, 1.0, 1.0) if is_eq else (Color(acol.r, acol.g, acol.b, 0.98) if has_any else Color(0.88, 0.88, 0.85, 0.42))
		aicon.set_tint(icon_col)
		klbl.add_theme_color_override("font_color", Color.WHITE if is_eq else (Color(0.98, 0.98, 0.96, 0.95) if has_any else Color(0.88, 0.88, 0.85, 0.48)))
		if underline != null:
			underline.color = UITheme.ACCENT_TEAL if is_eq else (Color(1.0, 1.0, 1.0, 0.72) if has_any else Color(1.0, 1.0, 1.0, 0.22))
			underline.custom_minimum_size.y = 3 if is_eq else 2
		for i: int in range(pips.size()):
			var pr: ColorRect = pips[i] as ColorRect
			pr.color = Color(1.0, 1.0, 1.0, 1.0) if i < cnt else Color(1.0, 1.0, 1.0, 0.28)
	if _ability_hint_lbl != null:
		_ability_hint_lbl.text = hint_text

func set_practice_info(text: String) -> void:
	if text != _last_practice:
		_last_practice = text
		_practice_lbl.text = text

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
		_callout_pill.visible = show_it
	if _top_bar != null:
		_top_bar.visible = show_it
	if _bl_panel != null:
		_bl_panel.visible = show_it
	if _br_panel != null:
		_br_panel.visible = show_it
	if _loadout_strip != null:
		_loadout_strip.visible = show_it
	if _banner_lbl != null:
		_banner_lbl.visible = show_it
	if _practice_lbl != null:
		_practice_lbl.visible = show_it
	if _prompt_lbl != null:
		_prompt_lbl.visible = show_it
	if _kill_feed != null:
		_kill_feed.visible = show_it
	if _ability_bar != null:
		_ability_bar.visible = show_it
	if _ability_hint_lbl != null:
		_ability_hint_lbl.visible = show_it
	if objective_progress != null and not show_it:
		objective_progress.update_state(false, "", 0.0)

func is_pause_visible() -> bool:
	return _pause_panel.visible

func show_results(title: String, body: String, show_it: bool = true) -> void:
	_results_title.text = title
	_results_body.text = body
	_results_panel.visible = show_it

func update_scoreboard(show_it: bool, rows: Array[Dictionary]) -> void:
	_scoreboard_panel.visible = show_it
	if not show_it:
		return
	for c: Node in _scoreboard_rows.get_children():
		c.queue_free()

	# Crisp column headers
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	var cols: Array[Array] = [
		["PLAYER", 230, HORIZONTAL_ALIGNMENT_LEFT],
		["TEAM", 110, HORIZONTAL_ALIGNMENT_LEFT],
		["K", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["D", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["A", 54, HORIZONTAL_ALIGNMENT_RIGHT],
		["CREDITS", 92, HORIZONTAL_ALIGNMENT_RIGHT],
		["PING", 72, HORIZONTAL_ALIGNMENT_RIGHT],
	]
	for cd: Array in cols:
		var l: Label = UITheme.make_label(str(cd[0]), 11, UITheme.TEXT_MUTED, cd[2] as HorizontalAlignment, UITheme.FontRole.UI_BOLD, 1)
		l.custom_minimum_size = Vector2(float(cd[1]), 0)
		hdr_row.add_child(l)
	_scoreboard_rows.add_child(hdr_row)

	var local_name: String = SettingsManager.player_name
	for r: Dictionary in rows:
		var team: int = int(r.get("team", 0))
		var tcol: Color = GameEnums.team_color(team)
		var is_me: bool = (str(r.get("name", "")) == local_name)
		var row_card: PanelContainer = PanelContainer.new()
		var rs: StyleBoxFlat = UITheme.panel_style(
			Color(tcol.r * 0.22, tcol.g * 0.22, tcol.b * 0.22, 0.72) if is_me else Color(0.10, 0.13, 0.18, 0.78),
			tcol if is_me else UITheme.BORDER_SUBTLE,
			3, 1, 10, 5
		)
		row_card.add_theme_stylebox_override("panel", rs)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var ping: int = int(r.get("ping", 0))
		var ping_col: Color = UITheme.ACCENT_GREEN if ping < 45 else (UITheme.ACCENT_AMBER if ping < 95 else UITheme.ACCENT)
		var vals: Array[Array] = [
			[str(r.get("name", "")).substr(0, 22), 220, HORIZONTAL_ALIGNMENT_LEFT, UITheme.TEXT_MAIN, UITheme.FontRole.HEADING],
			[GameEnums.team_name(team), 110, HORIZONTAL_ALIGNMENT_LEFT, tcol, UITheme.FontRole.UI_BOLD],
			[str(int(r.get("k", 0))), 54, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.TEXT_MAIN, UITheme.FontRole.UI_SEMI],
			[str(int(r.get("d", 0))), 54, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.TEXT_MUTED, UITheme.FontRole.UI],
			[str(int(r.get("a", 0))), 54, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.TEXT_MUTED, UITheme.FontRole.UI],
			["$%d" % int(r.get("credits", 0)), 92, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.ACCENT_GREEN, UITheme.FontRole.UI_SEMI],
			["%dms" % ping, 72, HORIZONTAL_ALIGNMENT_RIGHT, ping_col, UITheme.FontRole.UI_SEMI],
		]
		for vd: Array in vals:
			var l: Label = UITheme.make_label(str(vd[0]), 12, vd[3] as Color, vd[2] as HorizontalAlignment, int(vd[4]))
			l.custom_minimum_size = Vector2(float(vd[1]), 0)
			hb.add_child(l)
		row_card.add_child(hb)
		_scoreboard_rows.add_child(row_card)
