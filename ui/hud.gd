class_name GameHUD
extends CanvasLayer

signal resume_requested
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
var net_stats: NetStatsOverlay

# Top bar
var _att_score_lbl: Label
var _def_score_lbl: Label
var _timer_lbl: Label
var _phase_lbl: Label
var _obj_status_lbl: Label
var _callout_lbl: Label

# Bottom bar
var _hp_lbl: Label
var _armor_lbl: Label
var _credits_lbl: Label
var _weapon_lbl: Label
var _ammo_lbl: Label
var _util_lbl: Label

# Center overlays
var _interact_bg: PanelContainer
var _interact_lbl: Label
var _interact_bar: ProgressBar
var _banner_lbl: Label
var _banner_timer: float = 0.0
var _kill_feed: VBoxContainer
var _flash_rect: ColorRect
var _damage_report_panel: PanelContainer
var _damage_report_lbl: Label
var _spectator_panel: PanelContainer
var _spectator_lbl: Label
var _scoreboard_panel: PanelContainer
var _scoreboard_rows: VBoxContainer
var _pause_panel: Control
var _results_panel: PanelContainer
var _results_title: Label
var _results_body: Label
var _practice_lbl: Label
var _prompt_lbl: Label

var _feed_entries: Array[Dictionary] = []

func _ready() -> void:
	layer = 5
	_build_hud()

func _build_hud() -> void:
	# Flash whiteout overlay (behind crosshair/menus)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	crosshair = CrosshairUI.new()
	add_child(crosshair)

	kill_indicator = KillIndicatorUI.new()
	add_child(kill_indicator)

	# Minimap top-left
	minimap = MinimapUI.new()
	minimap.position = Vector2(14, 14)
	add_child(minimap)

	_callout_lbl = UITheme.make_label("", 13, UITheme.TEXT_MUTED)
	_callout_lbl.position = Vector2(14, 178)
	add_child(_callout_lbl)

	# Top center scoreboard strip
	var top_bar: PanelContainer = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_bar.offset_left = -190
	top_bar.offset_right = 190
	top_bar.offset_top = 10
	top_bar.offset_bottom = 72
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.05, 0.07, 0.10, 0.80), UITheme.BORDER, 4, 1))
	add_child(top_bar)

	var top_vb: VBoxContainer = VBoxContainer.new()
	top_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_vb)
	var top_hb: HBoxContainer = HBoxContainer.new()
	top_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hb.add_theme_constant_override("separation", 22)
	top_vb.add_child(top_hb)
	_att_score_lbl = UITheme.make_label("ATT 0", 20, GameEnums.team_color(GameEnums.Team.ATTACKERS))
	_timer_lbl = UITheme.make_label("1:40", 22, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
	_def_score_lbl = UITheme.make_label("DEF 0", 20, GameEnums.team_color(GameEnums.Team.DEFENDERS))
	top_hb.add_child(_att_score_lbl)
	top_hb.add_child(_timer_lbl)
	top_hb.add_child(_def_score_lbl)

	var sub_hb: HBoxContainer = HBoxContainer.new()
	sub_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_hb.add_theme_constant_override("separation", 12)
	top_vb.add_child(sub_hb)
	_phase_lbl = UITheme.make_label("WARMUP", 11, UITheme.TEXT_MUTED)
	_obj_status_lbl = UITheme.make_label("", 11, Color(1.0, 0.80, 0.28))
	sub_hb.add_child(_phase_lbl)
	sub_hb.add_child(_obj_status_lbl)

	# Kill feed top-right
	_kill_feed = VBoxContainer.new()
	_kill_feed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_kill_feed.offset_left = -310
	_kill_feed.offset_right = -14
	_kill_feed.offset_top = 92
	_kill_feed.offset_bottom = 260
	_kill_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_feed.add_theme_constant_override("separation", 4)
	add_child(_kill_feed)

	# Practice stats label (top-left under callout)
	_practice_lbl = UITheme.make_label("", 12, Color(0.98, 0.86, 0.36))
	_practice_lbl.position = Vector2(14, 200)
	add_child(_practice_lbl)

	# Bottom left: Health, Armor, Credits
	var bl: PanelContainer = PanelContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 14
	bl.offset_right = 270
	bl.offset_top = -84
	bl.offset_bottom = -14
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.05, 0.07, 0.10, 0.80), UITheme.BORDER, 4, 1))
	add_child(bl)
	var bl_hb: HBoxContainer = HBoxContainer.new()
	bl_hb.add_theme_constant_override("separation", 18)
	bl_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	bl.add_child(bl_hb)
	_hp_lbl = UITheme.make_label("HP 100", 24, UITheme.TEXT_MAIN)
	_armor_lbl = UITheme.make_label("AP 0", 18, UITheme.ACCENT_BLUE)
	_credits_lbl = UITheme.make_label("$800", 16, UITheme.ACCENT_GREEN)
	bl_hb.add_child(_hp_lbl)
	bl_hb.add_child(_armor_lbl)
	bl_hb.add_child(_credits_lbl)

	# Bottom right: Weapon, Ammo, Utility
	var br: PanelContainer = PanelContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.offset_left = -290
	br.offset_right = -14
	br.offset_top = -84
	br.offset_bottom = -14
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.05, 0.07, 0.10, 0.80), UITheme.BORDER, 4, 1))
	add_child(br)
	var br_vb: VBoxContainer = VBoxContainer.new()
	br.add_child(br_vb)
	var br_top: HBoxContainer = HBoxContainer.new()
	_weapon_lbl = UITheme.make_label("Kestrel 9", 15, UITheme.TEXT_MUTED)
	_weapon_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ammo_lbl = UITheme.make_label("12 / 48", 24, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT)
	br_top.add_child(_weapon_lbl)
	br_top.add_child(_ammo_lbl)
	br_vb.add_child(br_top)
	_util_lbl = UITheme.make_label("", 11, UITheme.TEXT_MUTED)
	_util_lbl.visible = false
	br_vb.add_child(_util_lbl)

	# Interact / Objective progress bar (center-low)
	_interact_bg = PanelContainer.new()
	_interact_bg.set_anchors_preset(Control.PRESET_CENTER)
	_interact_bg.offset_left = -140
	_interact_bg.offset_right = 140
	_interact_bg.offset_top = 80
	_interact_bg.offset_bottom = 132
	_interact_bg.visible = false
	_interact_bg.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_DARK, UITheme.ACCENT, 4, 1))
	add_child(_interact_bg)
	var ivb: VBoxContainer = VBoxContainer.new()
	_interact_lbl = UITheme.make_label("DEPLOYING...", 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
	_interact_bar = ProgressBar.new()
	_interact_bar.max_value = 1.0
	_interact_bar.show_percentage = false
	_interact_bar.custom_minimum_size = Vector2(0, 12)
	ivb.add_child(_interact_lbl)
	ivb.add_child(_interact_bar)
	_interact_bg.add_child(ivb)

	# Context prompt (pick up weapon / buy hint)
	_prompt_lbl = UITheme.make_label("", 13, Color(1.0, 0.90, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	_prompt_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_prompt_lbl.offset_left = -220
	_prompt_lbl.offset_right = 220
	_prompt_lbl.offset_top = 142
	_prompt_lbl.offset_bottom = 166
	add_child(_prompt_lbl)

	# Announcement banner (Round Won, Match Point, Halftime)
	_banner_lbl = UITheme.make_label("", 30, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_lbl.offset_left = -320
	_banner_lbl.offset_right = 320
	_banner_lbl.offset_top = 98
	_banner_lbl.offset_bottom = 148
	_banner_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_banner_lbl.add_theme_constant_override("shadow_offset_y", 2)
	add_child(_banner_lbl)

	# Damage report (shown after death)
	_damage_report_panel = PanelContainer.new()
	_damage_report_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_damage_report_panel.offset_left = -260
	_damage_report_panel.offset_right = -14
	_damage_report_panel.offset_top = -120
	_damage_report_panel.offset_bottom = 80
	_damage_report_panel.visible = false
	_damage_report_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_DARK, UITheme.BORDER, 4, 1))
	add_child(_damage_report_panel)
	_damage_report_lbl = UITheme.make_label("", 12, UITheme.TEXT_MAIN)
	_damage_report_panel.add_child(_damage_report_lbl)

	# Spectator bar
	_spectator_panel = PanelContainer.new()
	_spectator_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectator_panel.offset_left = -220
	_spectator_panel.offset_right = 220
	_spectator_panel.offset_top = -132
	_spectator_panel.offset_bottom = -86
	_spectator_panel.visible = false
	_spectator_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_DARK, UITheme.ACCENT_BLUE, 4, 1))
	add_child(_spectator_panel)
	_spectator_lbl = UITheme.make_label("SPECTATING", 14, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
	_spectator_panel.add_child(_spectator_lbl)

	# Scoreboard (TAB)
	_scoreboard_panel = PanelContainer.new()
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.offset_left = -360
	_scoreboard_panel.offset_right = 360
	_scoreboard_panel.offset_top = -220
	_scoreboard_panel.offset_bottom = 220
	_scoreboard_panel.visible = false
	_scoreboard_panel.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.06, 0.08, 0.11, 0.94), UITheme.BORDER, 6, 1))
	add_child(_scoreboard_panel)
	var sb_vb: VBoxContainer = VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 6)
	sb_vb.add_child(UITheme.make_label("SCOREBOARD", 18, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER))
	_scoreboard_rows = VBoxContainer.new()
	_scoreboard_rows.add_theme_constant_override("separation", 3)
	sb_vb.add_child(_scoreboard_rows)
	_scoreboard_panel.add_child(sb_vb)

	# Match Results Screen
	_results_panel = PanelContainer.new()
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -280
	_results_panel.offset_right = 280
	_results_panel.offset_top = -170
	_results_panel.offset_bottom = 170
	_results_panel.visible = false
	_results_panel.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.ACCENT, 6, 2))
	add_child(_results_panel)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.add_theme_constant_override("separation", 12)
	_results_title = UITheme.make_label("MATCH COMPLETE", 28, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER)
	_results_body = UITheme.make_label("", 15, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	rv.add_child(_results_title)
	rv.add_child(_results_body)
	var rb_row: HBoxContainer = HBoxContainer.new()
	rb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rb_row.add_theme_constant_override("separation", 10)
	var rematch_b: Button = UITheme.make_button("PLAY AGAIN", true, 36)
	rematch_b.custom_minimum_size = Vector2(135, 36)
	rematch_b.pressed.connect(func() -> void: rematch_requested.emit())
	var lobby_b: Button = UITheme.make_button("LOBBY", false, 36)
	lobby_b.custom_minimum_size = Vector2(110, 36)
	lobby_b.pressed.connect(func() -> void: return_to_lobby_requested.emit())
	var menu_b: Button = UITheme.make_button("MAIN MENU", false, 36)
	menu_b.custom_minimum_size = Vector2(120, 36)
	menu_b.pressed.connect(func() -> void: quit_to_menu_requested.emit())
	rb_row.add_child(rematch_b)
	rb_row.add_child(lobby_b)
	rb_row.add_child(menu_b)
	rv.add_child(rb_row)
	_results_panel.add_child(rv)

	# Pause menu
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	var pdim: ColorRect = ColorRect.new()
	pdim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pdim.color = Color(0.02, 0.03, 0.05, 0.70)
	_pause_panel.add_child(pdim)
	var pc: CenterContainer = CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(pc)
	var pp: PanelContainer = PanelContainer.new()
	pp.custom_minimum_size = Vector2(300, 270)
	pp.add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.BG_PANEL, UITheme.BORDER, 6, 1))
	pc.add_child(pp)
	var pvb: VBoxContainer = VBoxContainer.new()
	pvb.alignment = BoxContainer.ALIGNMENT_CENTER
	pvb.add_theme_constant_override("separation", 10)
	pvb.add_child(UITheme.make_label("PAUSED", 22, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_CENTER))
	var res_b: Button = UITheme.make_button("RESUME", true, 36)
	res_b.pressed.connect(func() -> void: resume_requested.emit())
	var set_b: Button = UITheme.make_button("SETTINGS", false, 36)
	set_b.pressed.connect(func() -> void: settings_requested.emit())
	var lob_b: Button = UITheme.make_button("RETURN TO LOBBY", false, 36)
	lob_b.pressed.connect(func() -> void: return_to_lobby_requested.emit())
	var q_b: Button = UITheme.make_button("QUIT TO MENU", false, 36)
	q_b.pressed.connect(func() -> void: quit_to_menu_requested.emit())
	pvb.add_child(res_b)
	pvb.add_child(set_b)
	pvb.add_child(lob_b)
	pvb.add_child(q_b)
	pp.add_child(pvb)
	add_child(_pause_panel)

	purchase_menu = PurchaseMenu.new()
	add_child(purchase_menu)

	net_stats = NetStatsOverlay.new()
	add_child(net_stats)

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_lbl.text = ""
	# Prune kill feed entries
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
	var txt: String = "%s  [%s%s]  %s" % [killer, weapon, " HS" if is_headshot else "", victim]
	_feed_entries.append({"text": txt, "t": 5.5, "hs": is_headshot})
	while _feed_entries.size() > 5:
		_feed_entries.pop_front()
	_rebuild_kill_feed()

func _rebuild_kill_feed() -> void:
	for c: Node in _kill_feed.get_children():
		c.queue_free()
	for e: Dictionary in _feed_entries:
		var lbl: Label = UITheme.make_label(str(e["text"]), 12, Color(1.0, 0.78, 0.35) if bool(e["hs"]) else UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT)
		_kill_feed.add_child(lbl)

func update_vitals(hp: float, armor: float, credits: int, weapon_name: String, mag: int, reserve: int, inf: bool, u_smoke: int, u_flash: int, u_disrupt: int) -> void:
	_hp_lbl.text = "HP %d" % int(ceilf(hp))
	_hp_lbl.add_theme_color_override("font_color", Color(0.95, 0.32, 0.28) if hp <= 30.0 else UITheme.TEXT_MAIN)
	_armor_lbl.text = "AP %d" % int(ceilf(armor))
	_credits_lbl.text = "$%d" % credits if GameState.game_mode != GameEnums.GameModeType.DEATHMATCH and GameState.game_mode != GameEnums.GameModeType.PRACTICE else ""
	_weapon_lbl.text = weapon_name
	_ammo_lbl.text = "∞" if inf and mag >= 0 else ("%d / %d" % [mag, reserve])
	_util_lbl.text = ""
	_util_lbl.visible = false

func update_round_bar(att: int, def: int, timer_sec: float, phase_text: String, obj_text: String, callout: String) -> void:
	_att_score_lbl.text = "ATT %d" % att
	_def_score_lbl.text = "DEF %d" % def
	var s: int = maxi(0, int(ceilf(timer_sec)))
	_timer_lbl.text = "%d:%02d" % [s / 60, s % 60]
	_phase_lbl.text = phase_text
	_obj_status_lbl.text = obj_text
	_callout_lbl.text = callout

func update_interact(active: bool, label_txt: String, progress: float) -> void:
	_interact_bg.visible = active
	if active:
		_interact_lbl.text = label_txt
		_interact_bar.value = progress

func set_prompt(text: String) -> void:
	_prompt_lbl.text = text

func set_flash(amount: float) -> void:
	_flash_rect.color.a = clampf(amount, 0.0, 0.96)

func set_practice_info(text: String) -> void:
	_practice_lbl.text = text

func set_damage_report(show_it: bool, text: String) -> void:
	_damage_report_panel.visible = show_it
	_damage_report_lbl.text = text

func set_spectator(show_it: bool, target_text: String = "") -> void:
	_spectator_panel.visible = show_it
	_spectator_lbl.text = target_text

func set_pause_visible(show_it: bool) -> void:
	_pause_panel.visible = show_it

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
	var hdr: Label = UITheme.make_label("%-18s %-10s %4s %4s %4s %7s %5s" % ["PLAYER", "TEAM", "K", "D", "A", "CRED", "PING"], 12, UITheme.TEXT_MUTED)
	_scoreboard_rows.add_child(hdr)
	for r: Dictionary in rows:
		var line: String = "%-18s %-10s %4d %4d %4d %7s %4dms" % [
			str(r.get("name", "")).substr(0, 17),
			GameEnums.team_name(int(r.get("team", 0))).substr(0, 9),
			int(r.get("k", 0)),
			int(r.get("d", 0)),
			int(r.get("a", 0)),
			"$%d" % int(r.get("credits", 0)),
			int(r.get("ping", 0)),
		]
		var col: Color = GameEnums.team_color(int(r.get("team", 0)))
		_scoreboard_rows.add_child(UITheme.make_label(line, 13, col))
