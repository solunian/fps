class_name SettingsMenu
extends Control

signal closed

const LABEL_WIDTH: float = 224.0
const CROSSHAIR_PRESETS: Array[Dictionary] = [
	{"name": "Cyan Cross", "col": Color(0.0, 1.0, 0.72), "sz": 6.0, "th": 2.0, "gap": 3.0, "out": true, "dot": false, "ds": 2.0},
	{"name": "Dot Only", "col": Color(0.0, 1.0, 0.85), "sz": 0.0, "th": 2.0, "gap": 0.0, "out": true, "dot": true, "ds": 3.0},
	{"name": "Classic Green", "col": Color(0.18, 1.0, 0.28), "sz": 7.0, "th": 2.0, "gap": 4.0, "out": true, "dot": false, "ds": 2.0},
	{"name": "White Tight", "col": Color(0.98, 0.98, 0.98), "sz": 4.0, "th": 2.0, "gap": 2.0, "out": true, "dot": false, "ds": 2.0},
	{"name": "Amber", "col": Color(1.0, 0.76, 0.14), "sz": 5.0, "th": 2.0, "gap": 3.0, "out": true, "dot": true, "ds": 2.0},
]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1440, 900),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]

# Split tactical preview backing so any crosshair color & outline can be tested
# against both dark slate shadow and bright sunlit concrete/sky tones.
class CrosshairPreviewBackdrop extends Control:
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 2.0 or h <= 2.0:
			return
		var mid_x: float = w * 0.5
		# Left: cool shaded slate wall | Right: bright sunlit sky/plaster
		draw_rect(Rect2(0.0, 0.0, mid_x, h), Color(0.11, 0.15, 0.21, 1.0), true)
		draw_rect(Rect2(mid_x, 0.0, mid_x, h), Color(0.56, 0.62, 0.68, 1.0), true)
		# Subtle horizon ground band for realistic head-level peek contrast
		draw_rect(Rect2(0.0, h * 0.72, mid_x, h * 0.28), Color(0.085, 0.115, 0.16, 1.0), true)
		draw_rect(Rect2(mid_x, h * 0.72, mid_x, h * 0.28), Color(0.47, 0.51, 0.55, 1.0), true)
		draw_line(Vector2(0.0, h * 0.72), Vector2(mid_x, h * 0.72), Color(1.0, 1.0, 1.0, 0.08), 1.0)
		draw_line(Vector2(mid_x, h * 0.72), Vector2(w, h * 0.72), Color(0.0, 0.0, 0.0, 0.12), 1.0)
		# Crisp faint calibration grid
		var g_dark: Color = Color(1.0, 1.0, 1.0, 0.05)
		var g_light: Color = Color(0.0, 0.0, 0.0, 0.06)
		var step: float = 24.0
		var x: float = step
		while x < w:
			draw_line(Vector2(x, 0.0), Vector2(x, h), g_dark if x < mid_x else g_light, 1.0)
			x += step
		var y: float = step
		while y < h:
			draw_line(Vector2(0.0, y), Vector2(mid_x, y), g_dark, 1.0)
			draw_line(Vector2(mid_x, y), Vector2(w, y), g_light, 1.0)
			y += step
		# Subtle center seam & properly right-aligned corner labels (explicit box width!)
		draw_line(Vector2(mid_x, 0.0), Vector2(mid_x, h), Color(1.0, 1.0, 1.0, 0.24), 1.0)
		var f: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 1)
		if f != null:
			draw_string(f, Vector2(12.0, 17.0), "DARK", HORIZONTAL_ALIGNMENT_LEFT, 80.0, 9, Color(1.0, 1.0, 1.0, 0.48))
			draw_string(f, Vector2(w - 92.0, 17.0), "BRIGHT", HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 9, Color(0.08, 0.10, 0.14, 0.64))

var _rebinding_action: String = ""
var _rebind_buttons: Dictionary = {}
var _status_label: Label
var _pending_fs: bool = false
var _pending_res: Vector2i = Vector2i(1280, 720)
var _fs_changed: bool = false
var _res_changed: bool = false

var _snap_cfg: Dictionary = {}

var _ch_size_s: HSlider
var _ch_thick_s: HSlider
var _ch_gap_s: HSlider
var _ch_opacity_s: HSlider
var _ch_out_cb: CheckBox
var _ch_dot_cb: CheckBox
var _ch_dot_s: HSlider
var _ch_move_cb: CheckBox
var _ch_fire_cb: CheckBox
var _ch_picker: ColorPickerButton
var _preview_ch: CrosshairUI

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_app_theme()
	_pending_fs = SettingsManager.is_window_fullscreen()
	_pending_res = SettingsManager.resolution
	_capture_snapshot()
	_build_ui()

# ---------------------------------------------------------------------------
# Snapshot / Revert / Commit
# ---------------------------------------------------------------------------

func _capture_snapshot() -> void:
	_snap_cfg = {
		"mouse_sensitivity": SettingsManager.mouse_sensitivity,
		"ads_sensitivity_multiplier": SettingsManager.ads_sensitivity_multiplier,
		"player_name": SettingsManager.player_name,
		"show_net_stats": SettingsManager.show_net_stats,
		"crosshair_color": SettingsManager.crosshair_color,
		"crosshair_inner_opacity": SettingsManager.crosshair_inner_opacity,
		"crosshair_size": SettingsManager.crosshair_size,
		"crosshair_thickness": SettingsManager.crosshair_thickness,
		"crosshair_gap": SettingsManager.crosshair_gap,
		"crosshair_outline": SettingsManager.crosshair_outline,
		"crosshair_outline_opacity": SettingsManager.crosshair_outline_opacity,
		"crosshair_center_dot": SettingsManager.crosshair_center_dot,
		"crosshair_center_dot_size": SettingsManager.crosshair_center_dot_size,
		"crosshair_movement_error": SettingsManager.crosshair_movement_error,
		"crosshair_firing_error": SettingsManager.crosshair_firing_error,
		"crosshair_movement_error_mult": SettingsManager.crosshair_movement_error_mult,
		"crosshair_firing_error_mult": SettingsManager.crosshair_firing_error_mult,
		"master_volume": SettingsManager.master_volume,
		"sfx_volume": SettingsManager.sfx_volume,
		"vsync": SettingsManager.vsync,
		"max_fps": SettingsManager.max_fps,
		"graphics_quality": SettingsManager.graphics_quality,
		"keybinds": SettingsManager.keybinds.duplicate(),
	}

func _restore_snapshot() -> void:
	SettingsManager.mouse_sensitivity = float(_snap_cfg["mouse_sensitivity"])
	SettingsManager.ads_sensitivity_multiplier = float(_snap_cfg["ads_sensitivity_multiplier"])
	SettingsManager.player_name = str(_snap_cfg["player_name"])
	SettingsManager.show_net_stats = bool(_snap_cfg["show_net_stats"])
	SettingsManager.crosshair_color = _snap_cfg["crosshair_color"] as Color
	SettingsManager.crosshair_inner_opacity = float(_snap_cfg["crosshair_inner_opacity"])
	SettingsManager.crosshair_size = float(_snap_cfg["crosshair_size"])
	SettingsManager.crosshair_thickness = float(_snap_cfg["crosshair_thickness"])
	SettingsManager.crosshair_gap = float(_snap_cfg["crosshair_gap"])
	SettingsManager.crosshair_outline = bool(_snap_cfg["crosshair_outline"])
	SettingsManager.crosshair_outline_opacity = float(_snap_cfg["crosshair_outline_opacity"])
	SettingsManager.crosshair_center_dot = bool(_snap_cfg["crosshair_center_dot"])
	SettingsManager.crosshair_center_dot_size = float(_snap_cfg["crosshair_center_dot_size"])
	SettingsManager.crosshair_movement_error = bool(_snap_cfg["crosshair_movement_error"])
	SettingsManager.crosshair_firing_error = bool(_snap_cfg["crosshair_firing_error"])
	SettingsManager.crosshair_movement_error_mult = float(_snap_cfg["crosshair_movement_error_mult"])
	SettingsManager.crosshair_firing_error_mult = float(_snap_cfg["crosshair_firing_error_mult"])
	SettingsManager.master_volume = float(_snap_cfg["master_volume"])
	SettingsManager.sfx_volume = float(_snap_cfg["sfx_volume"])
	SettingsManager.vsync = bool(_snap_cfg["vsync"])
	SettingsManager.max_fps = int(_snap_cfg["max_fps"])
	SettingsManager.graphics_quality = int(_snap_cfg["graphics_quality"])
	if _snap_cfg.has("keybinds"):
		SettingsManager.keybinds = (_snap_cfg["keybinds"] as Dictionary).duplicate()
		SettingsManager.apply_keybinds()
	SettingsManager.apply_audio()
	SettingsManager.apply_graphics_quality()

func _commit_video_flags() -> void:
	if _fs_changed:
		SettingsManager.fullscreen = _pending_fs
	if _res_changed:
		SettingsManager.resolution = _pending_res

func _apply_settings() -> void:
	_commit_video_flags()
	SettingsManager.apply_all(_fs_changed or _res_changed)
	_fs_changed = false
	_res_changed = false
	_capture_snapshot()
	SettingsManager.save_settings()
	_set_status("Settings applied and saved.", UITheme.ACCENT_GREEN)

func _save_and_close() -> void:
	AudioManager.play_2d("ui_click", -8.0)
	_commit_video_flags()
	var touch_window_mode: bool = _fs_changed or _res_changed
	SettingsManager.apply_all(touch_window_mode)
	SettingsManager.save_settings()
	_close_panel()

func _cancel_and_close() -> void:
	AudioManager.play_2d("ui_click", -10.0)
	_restore_snapshot()
	_close_panel()

func _close_panel() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.gui_release_focus()
	closed.emit()
	queue_free()

func _set_status(msg: String, col: Color = UITheme.TEXT_MUTED) -> void:
	if _status_label != null:
		_status_label.text = msg
		_status_label.add_theme_color_override("font_color", col)

func _style_bind_button(btn: Button, listening: bool) -> void:
	if listening:
		var l_s: StyleBoxFlat = UITheme.panel_style(
			Color(0.24, 0.16, 0.05, 0.92),
			UITheme.ACCENT_AMBER,
			4, 1, 12, 4
		)
		l_s.border_width_left = 3
		btn.add_theme_stylebox_override("normal", l_s)
		btn.add_theme_stylebox_override("hover", l_s)
		btn.add_theme_stylebox_override("focus", l_s)
		btn.add_theme_color_override("font_color", UITheme.ACCENT_AMBER)
	else:
		var n_s: StyleBoxFlat = UITheme.panel_style(
			Color(0.11, 0.155, 0.212, 0.94),
			Color(0.32, 0.42, 0.54, 0.55),
			4, 1, 12, 4
		)
		var h_s: StyleBoxFlat = UITheme.panel_style(
			Color(0.16, 0.225, 0.305, 1.0),
			UITheme.ACCENT_TEAL,
			4, 1, 12, 4
		)
		var p_s: StyleBoxFlat = UITheme.panel_style(
			Color(0.08, 0.115, 0.162, 1.0),
			UITheme.ACCENT_TEAL,
			4, 1, 12, 4
		)
		btn.add_theme_stylebox_override("normal", n_s)
		btn.add_theme_stylebox_override("hover", h_s)
		btn.add_theme_stylebox_override("pressed", p_s)
		btn.add_theme_stylebox_override("focus", h_s)
		btn.add_theme_color_override("font_color", UITheme.TEXT_MAIN)

# ---------------------------------------------------------------------------
# Root Shell
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.018, 0.028, 0.046, 0.84)
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 600)
	var ps: StyleBoxFlat = UITheme.panel_style(Color(0.064, 0.090, 0.128, 0.96), Color(0.30, 0.40, 0.52, 0.55), 6, 1, 24, 18)
	ps.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	ps.shadow_size = 28
	ps.shadow_offset = Vector2(0, 10)
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)

	var accent_line: ColorRect = ColorRect.new()
	accent_line.custom_minimum_size = Vector2(0, 3)
	accent_line.color = UITheme.ACCENT
	root.add_child(accent_line)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var title_vb: VBoxContainer = VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.add_child(UITheme.make_label("//  PREFERENCES & CONTROLS", 10, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2))
	title_vb.add_child(UITheme.make_label("SETTINGS", 30, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2))
	header.add_child(title_vb)

	var cancel_btn: Button = UITheme.make_button("CANCEL", false, 36)
	cancel_btn.custom_minimum_size = Vector2(100, 36)
	cancel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_btn.pressed.connect(_cancel_and_close)
	header.add_child(cancel_btn)

	var save_btn: Button = UITheme.make_button("SAVE & CLOSE", true, 36)
	save_btn.custom_minimum_size = Vector2(146, 36)
	save_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	save_btn.pressed.connect(_save_and_close)
	header.add_child(save_btn)
	root.add_child(header)

	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	tabs.add_child(_build_gameplay_tab())
	tabs.add_child(_build_crosshair_tab())
	tabs.add_child(_build_video_tab())
	tabs.add_child(_build_audio_tab())
	tabs.add_child(_build_keybinds_tab())

	var bot_rule: ColorRect = ColorRect.new()
	bot_rule.custom_minimum_size = Vector2(0, 1)
	bot_rule.color = Color(0.75, 0.84, 0.94, 0.10)
	root.add_child(bot_rule)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	_status_label = UITheme.make_label("Saved to user://settings.cfg  •  ESC cancels", 12, UITheme.TEXT_MUTED)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_status_label)

	var apply_btn: Button = UITheme.make_button("APPLY", false, 32)
	apply_btn.custom_minimum_size = Vector2(96, 32)
	apply_btn.pressed.connect(_apply_settings)
	footer.add_child(apply_btn)
	root.add_child(footer)

# ---------------------------------------------------------------------------
# Tab 1: Gameplay
# ---------------------------------------------------------------------------

func _build_gameplay_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Gameplay", 10)
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(UITheme.make_section_header("Player Profile"))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = SettingsManager.player_name
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.max_length = 20
	name_edit.text_changed.connect(func(t: String) -> void: SettingsManager.player_name = t.strip_edges())
	vb.add_child(_row_card(_labeled_row("Display Name", name_edit)))

	vb.add_child(UITheme.make_section_header("Aim & Camera"))
	vb.add_child(_row_card(_slider_row("Mouse Sensitivity", 0.0005, 0.008, 0.0001, SettingsManager.mouse_sensitivity,
		func(v: float) -> void: SettingsManager.mouse_sensitivity = v,
		func(v: float) -> String: return "%.4f" % v)))
	vb.add_child(_row_card(_slider_row("ADS Sensitivity Mult", 0.2, 1.2, 0.05, SettingsManager.ads_sensitivity_multiplier,
		func(v: float) -> void: SettingsManager.ads_sensitivity_multiplier = v,
		func(v: float) -> String: return "%.2f×" % v)))

	var fov_val: Label = UITheme.make_label(
		"%d° (Locked 16:9)" % int(roundf(SettingsManager.LOCKED_HORIZONTAL_FOV)),
		13,
		UITheme.TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_LEFT,
		UITheme.FontRole.UI_SEMI
	)
	fov_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_row_card(_labeled_row("Field of View (H-FOV)", fov_val)))

	vb.add_child(UITheme.make_section_header("Diagnostics"))
	vb.add_child(_row_card(_checkbox_row(
		"Show Network Diagnostics Overlay (F3)",
		SettingsManager.show_net_stats,
		func(on: bool) -> void: SettingsManager.show_net_stats = on
	)))

	return tab["scroll"] as Control

# ---------------------------------------------------------------------------
# Tab 2: Crosshair
# ---------------------------------------------------------------------------

func _build_crosshair_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Crosshair", 10)
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(UITheme.make_section_header("Preview & Presets"))
	var preview_box: PanelContainer = PanelContainer.new()
	preview_box.custom_minimum_size = Vector2(0, 114)
	preview_box.clip_contents = true
	preview_box.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.10, 0.14, 0.19, 1.0), Color(0.32, 0.42, 0.54, 0.60), 5, 1, 0, 0))
	var preview_holder: Control = Control.new()
	preview_holder.custom_minimum_size = Vector2(0, 112)
	preview_holder.add_child(CrosshairPreviewBackdrop.new())
	_preview_ch = CrosshairUI.new()
	_preview_ch.is_preview = true
	_preview_ch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_holder.add_child(_preview_ch)
	preview_box.add_child(preview_holder)
	vb.add_child(preview_box)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	var plbl: Label = UITheme.make_label("Presets", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 1)
	plbl.custom_minimum_size = Vector2(62, 0)
	plbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preset_row.add_child(plbl)
	for p: Dictionary in CROSSHAIR_PRESETS:
		var pb: Button = UITheme.make_button(str(p["name"]), false, 30)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pcol: Color = p["col"] as Color
		var pn: StyleBoxFlat = UITheme.panel_style(Color(0.10, 0.14, 0.19, 0.90), Color(pcol.r, pcol.g, pcol.b, 0.55), 4, 1, 8, 4)
		pn.border_width_left = 3
		var ph: StyleBoxFlat = UITheme.panel_style(Color(0.15, 0.21, 0.28, 0.98), pcol, 4, 1, 8, 4)
		ph.border_width_left = 3
		pb.add_theme_stylebox_override("normal", pn)
		pb.add_theme_stylebox_override("hover", ph)
		pb.add_theme_stylebox_override("focus", ph)
		var pd: Dictionary = p
		pb.pressed.connect(func() -> void: _apply_crosshair_preset(pd))
		preset_row.add_child(pb)
	vb.add_child(preset_row)

	vb.add_child(UITheme.make_section_header("Inner Lines & Color"))
	var r_sz: Dictionary = _slider_row_ref("Line Length", 0.0, 20.0, 1.0, SettingsManager.crosshair_size,
		func(v: float) -> void:
			SettingsManager.crosshair_size = v
			_preview_ch.refresh_preview(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_size_s = r_sz["slider"] as HSlider
	vb.add_child(_row_card(r_sz["row"] as Control))

	var r_th: Dictionary = _slider_row_ref("Line Thickness", 1.0, 8.0, 1.0, SettingsManager.crosshair_thickness,
		func(v: float) -> void:
			SettingsManager.crosshair_thickness = v
			_preview_ch.refresh_preview(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_thick_s = r_th["slider"] as HSlider
	vb.add_child(_row_card(r_th["row"] as Control))

	var r_gap: Dictionary = _slider_row_ref("Center Gap", 0.0, 20.0, 1.0, SettingsManager.crosshair_gap,
		func(v: float) -> void:
			SettingsManager.crosshair_gap = v
			_preview_ch.refresh_preview(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_gap_s = r_gap["slider"] as HSlider
	vb.add_child(_row_card(r_gap["row"] as Control))

	var r_op: Dictionary = _slider_row_ref("Line Opacity", 0.1, 1.0, 0.05, SettingsManager.crosshair_inner_opacity,
		func(v: float) -> void:
			SettingsManager.crosshair_inner_opacity = v
			_preview_ch.refresh_preview(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))
	_ch_opacity_s = r_op["slider"] as HSlider
	vb.add_child(_row_card(r_op["row"] as Control))

	_ch_picker = ColorPickerButton.new()
	_ch_picker.color = SettingsManager.crosshair_color
	_ch_picker.custom_minimum_size = Vector2(108, 28)
	_ch_picker.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ch_picker.color_changed.connect(func(c: Color) -> void:
		SettingsManager.crosshair_color = c
		_preview_ch.refresh_preview()
	)
	vb.add_child(_row_card(_labeled_row("Crosshair Color", _ch_picker)))

	vb.add_child(UITheme.make_section_header("Outline & Center Dot"))
	var toggles_row: HBoxContainer = HBoxContainer.new()
	toggles_row.add_theme_constant_override("separation", 28)
	_ch_out_cb = _checkbox_row("Outlines", SettingsManager.crosshair_outline, func(on: bool) -> void:
		SettingsManager.crosshair_outline = on
		_preview_ch.refresh_preview()
	)
	toggles_row.add_child(_ch_out_cb)
	_ch_dot_cb = _checkbox_row("Center Dot", SettingsManager.crosshair_center_dot, func(on: bool) -> void:
		SettingsManager.crosshair_center_dot = on
		_preview_ch.refresh_preview()
	)
	toggles_row.add_child(_ch_dot_cb)
	vb.add_child(_row_card(toggles_row))

	vb.add_child(_row_card(_slider_row("Outline Opacity", 0.0, 1.0, 0.05, SettingsManager.crosshair_outline_opacity,
		func(v: float) -> void:
			SettingsManager.crosshair_outline_opacity = v
			_preview_ch.refresh_preview(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))))

	var r_ds: Dictionary = _slider_row_ref("Center Dot Size", 1.0, 6.0, 1.0, SettingsManager.crosshair_center_dot_size,
		func(v: float) -> void:
			SettingsManager.crosshair_center_dot_size = v
			_preview_ch.refresh_preview(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_dot_s = r_ds["slider"] as HSlider
	vb.add_child(_row_card(r_ds["row"] as Control))

	vb.add_child(UITheme.make_section_header("Dynamic Error Expansion"))
	_ch_move_cb = _checkbox_row("Movement Error", SettingsManager.crosshair_movement_error, func(on: bool) -> void:
		SettingsManager.crosshair_movement_error = on
		_preview_ch.refresh_preview()
	)
	vb.add_child(_row_card(_ch_move_cb))
	vb.add_child(_row_card(_slider_row("Movement Error Mult", 0.0, 2.5, 0.1, SettingsManager.crosshair_movement_error_mult,
		func(v: float) -> void: SettingsManager.crosshair_movement_error_mult = v,
		func(v: float) -> String: return "%.1f×" % v)))

	_ch_fire_cb = _checkbox_row("Firing Error", SettingsManager.crosshair_firing_error, func(on: bool) -> void:
		SettingsManager.crosshair_firing_error = on
		_preview_ch.refresh_preview()
	)
	vb.add_child(_row_card(_ch_fire_cb))
	vb.add_child(_row_card(_slider_row("Firing Error Mult", 0.0, 2.5, 0.1, SettingsManager.crosshair_firing_error_mult,
		func(v: float) -> void: SettingsManager.crosshair_firing_error_mult = v,
		func(v: float) -> String: return "%.1f×" % v)))

	return tab["scroll"] as Control

func _apply_crosshair_preset(p: Dictionary) -> void:
	SettingsManager.crosshair_color = p["col"] as Color
	SettingsManager.crosshair_size = float(p["sz"])
	SettingsManager.crosshair_thickness = float(p["th"])
	SettingsManager.crosshair_gap = float(p["gap"])
	SettingsManager.crosshair_outline = bool(p["out"])
	SettingsManager.crosshair_center_dot = bool(p["dot"])
	SettingsManager.crosshair_center_dot_size = float(p["ds"])
	if _ch_picker != null:
		_ch_picker.color = SettingsManager.crosshair_color
	if _ch_size_s != null:
		_ch_size_s.value = SettingsManager.crosshair_size
	if _ch_thick_s != null:
		_ch_thick_s.value = SettingsManager.crosshair_thickness
	if _ch_gap_s != null:
		_ch_gap_s.value = SettingsManager.crosshair_gap
	if _ch_out_cb != null:
		_ch_out_cb.button_pressed = SettingsManager.crosshair_outline
	if _ch_dot_cb != null:
		_ch_dot_cb.button_pressed = SettingsManager.crosshair_center_dot
	if _ch_dot_s != null:
		_ch_dot_s.value = SettingsManager.crosshair_center_dot_size
	if _preview_ch != null:
		_preview_ch.refresh_preview()
	_set_status("Preset applied: %s" % str(p["name"]), UITheme.ACCENT_TEAL)

# ---------------------------------------------------------------------------
# Tab 3: Video
# ---------------------------------------------------------------------------

func _build_video_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Video", 10)
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(UITheme.make_section_header("Display"))
	vb.add_child(_row_card(_checkbox_row("Windowed Fullscreen Mode", _pending_fs, func(on: bool) -> void:
		_pending_fs = on
		_fs_changed = true
	)))

	var res_opt: OptionButton = OptionButton.new()
	res_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i: int in range(RESOLUTIONS.size()):
		var r: Vector2i = RESOLUTIONS[i]
		res_opt.add_item("%d × %d" % [r.x, r.y], i)
		if r == SettingsManager.resolution:
			res_opt.select(i)
	res_opt.item_selected.connect(func(idx: int) -> void:
		_pending_res = RESOLUTIONS[idx]
		_res_changed = true
	)
	vb.add_child(_row_card(_labeled_row("Windowed Resolution", res_opt)))

	vb.add_child(UITheme.make_section_header("Quality & Performance"))
	var q_opt: OptionButton = OptionButton.new()
	q_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_opt.add_item("Low — Max FPS (No Sun Shadows)", 0)
	q_opt.add_item("Medium — Balanced (2K Soft Shadows)", 1)
	q_opt.add_item("High — Crisp (4K Shadows + MSAA 2×)", 2)
	q_opt.select(clampi(SettingsManager.graphics_quality, 0, 2))
	q_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.graphics_quality = idx
		SettingsManager.apply_graphics_quality()
		_set_status("Graphics quality preview updated.", UITheme.ACCENT_TEAL)
	)
	vb.add_child(_row_card(_labeled_row("Graphics & Shadow Quality", q_opt)))

	vb.add_child(_row_card(_checkbox_row(
		"VSync (reduces tearing)",
		SettingsManager.vsync,
		func(on: bool) -> void: SettingsManager.vsync = on
	)))

	vb.add_child(_row_card(_slider_row("Max FPS Limit", 0.0, 240.0, 30.0, float(SettingsManager.max_fps),
		func(v: float) -> void: SettingsManager.max_fps = int(v),
		func(v: float) -> String: return "Unlimited" if int(v) == 0 else "%d FPS" % int(v))))

	var tip_card: PanelContainer = PanelContainer.new()
	tip_card.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.06, 0.14, 0.15, 0.52), Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.35), 4, 1, 12, 8))
	var tip: Label = UITheme.make_label(
		"Tip: Medium gives sharp 2K directional shadows with minimal GPU cost. Changing resolution while fullscreen saves cleanly for windowed mode without exiting fullscreen.",
		11,
		UITheme.TEXT_MUTED
	)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_card.add_child(tip)
	vb.add_child(tip_card)

	return tab["scroll"] as Control

# ---------------------------------------------------------------------------
# Tab 4: Audio
# ---------------------------------------------------------------------------

func _build_audio_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Audio", 10)
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(UITheme.make_section_header("Volume Mixer"))
	vb.add_child(_row_card(_slider_row("Master Volume", 0.0, 1.0, 0.05, SettingsManager.master_volume,
		func(v: float) -> void:
			SettingsManager.master_volume = v
			SettingsManager.apply_audio(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))))
	vb.add_child(_row_card(_slider_row("SFX Volume", 0.0, 1.0, 0.05, SettingsManager.sfx_volume,
		func(v: float) -> void:
			SettingsManager.sfx_volume = v
			SettingsManager.apply_audio(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))))

	vb.add_child(UITheme.make_section_header("Sound Check"))
	var test_btn: Button = UITheme.make_button("PLAY TEST SOUND", false, 36)
	test_btn.custom_minimum_size = Vector2(188, 36)
	test_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	test_btn.pressed.connect(func() -> void: AudioManager.play_2d("hit_head", -4.0))
	vb.add_child(test_btn)

	return tab["scroll"] as Control

# ---------------------------------------------------------------------------
# Tab 5: Keybinds
# ---------------------------------------------------------------------------

func _build_keybinds_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Keybinds", 6)
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var hint: Label = UITheme.make_label("Click a bind pill, then press any key, mouse button, or scroll wheel. ESC cancels.", 12, UITheme.TEXT_MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(hint)

	var reset_btn: Button = UITheme.make_button("RESET DEFAULTS", false, 30)
	reset_btn.custom_minimum_size = Vector2(142, 30)
	reset_btn.pressed.connect(func() -> void:
		SettingsManager.reset_keybinds()
		_rebinding_action = ""
		_refresh_keybind_labels()
		_set_status("Keybinds reset to defaults.", UITheme.ACCENT_TEAL)
	)
	top.add_child(reset_btn)
	vb.add_child(top)

	for cat: Dictionary in SettingsManager.KEYBIND_CATEGORIES:
		vb.add_child(UITheme.make_section_header(str(cat["title"])))
		for action_v: Variant in cat["actions"]:
			var action: String = str(action_v)
			var card: PanelContainer = PanelContainer.new()
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.090, 0.126, 0.174, 0.72), Color(0.28, 0.37, 0.48, 0.34), 4, 1, 14, 6))

			var row: HBoxContainer = HBoxContainer.new()
			var lbl: Label = UITheme.make_label(SettingsManager.get_action_display_name(action), 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(lbl)

			var btn: Button = UITheme.make_button(SettingsManager.get_keybind_label(action), false, 28, UITheme.FontRole.UI_BOLD, 1)
			btn.custom_minimum_size = Vector2(160, 28)
			_style_bind_button(btn, false)
			var act_name: String = action
			btn.pressed.connect(func() -> void:
				_rebinding_action = act_name
				_refresh_keybind_labels()
				btn.text = "PRESS KEY..."
				_style_bind_button(btn, true)
				_set_status(
					"Press any key, mouse button, or scroll wheel for '%s' (ESC cancels)" % SettingsManager.get_action_display_name(act_name),
					UITheme.ACCENT_AMBER
				)
			)
			_rebind_buttons[action] = btn
			row.add_child(btn)
			card.add_child(row)
			vb.add_child(card)

	return tab["scroll"] as Control

func _refresh_keybind_labels() -> void:
	for action: String in _rebind_buttons.keys():
		var btn: Button = _rebind_buttons[action] as Button
		if btn != null:
			btn.text = SettingsManager.get_keybind_label(action)
			_style_bind_button(btn, action == _rebinding_action)

# ---------------------------------------------------------------------------
# Input / Rebinding
# ---------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if _rebinding_action.is_empty():
		if event is InputEventKey:
			var kev_idle: InputEventKey = event as InputEventKey
			if kev_idle.pressed and not kev_idle.echo and kev_idle.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_cancel_and_close()
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		get_viewport().set_input_as_handled()
		if kev.keycode == KEY_ESCAPE:
			_rebinding_action = ""
			_refresh_keybind_labels()
			_set_status("Rebind cancelled.", UITheme.TEXT_MUTED)
			return
		_apply_rebind_event(kev)
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		get_viewport().set_input_as_handled()
		_apply_rebind_event(mb)

func _apply_rebind_event(ev: InputEvent) -> void:
	var enc: String = SettingsManager.encode_input_event(ev)
	if enc == "none":
		return
	var conflict: String = ""
	for act: String in SettingsManager.REBINDABLE_ACTIONS:
		if act != _rebinding_action and SettingsManager.get_keybind_encoded(act) == enc:
			conflict = SettingsManager.get_action_display_name(act)
			break
	SettingsManager.set_keybind_encoded(_rebinding_action, enc)
	_rebinding_action = ""
	_refresh_keybind_labels()
	if not conflict.is_empty():
		_set_status("Bound to %s (also bound to %s)." % [SettingsManager.format_binding_label(enc), conflict], UITheme.ACCENT_AMBER)
	else:
		_set_status("Bound to %s." % SettingsManager.format_binding_label(enc), UITheme.ACCENT_GREEN)

# ---------------------------------------------------------------------------
# Row Builders
# ---------------------------------------------------------------------------

func _make_tab_scroll(tab_name: String, separation: int = 10) -> Dictionary:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 4)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(pad)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", separation)
	pad.add_child(vb)

	return {"scroll": scroll, "content": vb}

func _row_card(inner: Control) -> PanelContainer:
	var c: PanelContainer = PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.088, 0.122, 0.170, 0.60), Color(0.28, 0.37, 0.48, 0.26), 4, 1, 14, 8))
	c.add_child(inner)
	return c

func _labeled_row(label_txt: String, control: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l: Label = UITheme.make_label(label_txt, 13, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	l.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	row.add_child(control)
	return row

func _checkbox_row(text: String, pressed: bool, cb: Callable) -> CheckBox:
	var box: CheckBox = CheckBox.new()
	box.text = text
	box.button_pressed = pressed
	box.toggled.connect(cb)
	return box

func _slider_row(label_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, cb: Callable, fmt: Callable = Callable()) -> Control:
	return _slider_row_ref(label_txt, min_v, max_v, step_v, cur_v, cb, fmt)["row"] as Control

func _slider_row_ref(label_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, cb: Callable, fmt: Callable = Callable()) -> Dictionary:
	var s: HSlider = HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = cur_v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = _labeled_row(label_txt, s)
	var init_txt: String = str(fmt.call(cur_v)) if fmt.is_valid() else ("%.4f" % cur_v if step_v < 0.01 else "%.2f" % cur_v)
	var vl: Label = UITheme.make_label(init_txt, 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI)
	vl.custom_minimum_size = Vector2(78, 0)
	vl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(vl)

	s.value_changed.connect(func(v: float) -> void:
		vl.text = str(fmt.call(v)) if fmt.is_valid() else ("%.4f" % v if step_v < 0.01 else "%.2f" % v)
		cb.call(v)
	)
	return {"row": row, "slider": s, "label": vl}
