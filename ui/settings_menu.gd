class_name SettingsMenu
extends Control

signal closed

# Carbon & Chalk minimalist palette
const COL_BACKDROP: Color = Color(0.024, 0.027, 0.035, 0.84)
const COL_SURFACE: Color = Color(0.043, 0.051, 0.063, 0.98) # #0B0D10
const COL_ELEVATED: Color = Color(0.067, 0.078, 0.098, 1.0) # #111419
const COL_HOVER: Color = Color(0.090, 0.106, 0.133, 1.0) # #171B22
const COL_PRESSED: Color = Color(0.052, 0.062, 0.076, 1.0)
const COL_HAIRLINE: Color = Color(0.941, 0.929, 0.902, 0.09)
const COL_BORDER: Color = Color(0.941, 0.929, 0.902, 0.18)
const COL_BORDER_STRONG: Color = Color(0.941, 0.929, 0.902, 0.34)
const COL_INK: Color = Color(0.941, 0.929, 0.902, 1.0) # #F0EDE6
const COL_ASH: Color = Color(0.557, 0.588, 0.627, 1.0) # #8E96A0
const COL_DIM: Color = Color(0.329, 0.361, 0.400, 1.0) # #545C66
const COL_CORAL: Color = Color(1.0, 0.275, 0.333, 1.0) # #FF4655
const COL_CORAL_HOVER: Color = Color(1.0, 0.365, 0.415, 1.0)
const COL_JADE: Color = Color(0.196, 0.831, 0.612, 1.0) # #32D49C
const COL_AMBER: Color = Color(0.910, 0.722, 0.294, 1.0) # #E8B84B

const LABEL_WIDTH: float = 248.0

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

# Clean split Dark / Bright preview surface with zero calibration grid noise.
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
		# Left: matte obsidian shadow | Right: sunlit neutral plaster
		draw_rect(Rect2(0.0, 0.0, mid_x, h), Color(0.090, 0.102, 0.122, 1.0), true)
		draw_rect(Rect2(mid_x, 0.0, w - mid_x, h), Color(0.600, 0.616, 0.632, 1.0), true)
		# Subtle horizon floor contrast band
		draw_rect(Rect2(0.0, h * 0.74, mid_x, h * 0.26), Color(0.068, 0.078, 0.094, 1.0), true)
		draw_rect(Rect2(mid_x, h * 0.74, w - mid_x, h * 0.26), Color(0.505, 0.518, 0.532, 1.0), true)
		draw_line(Vector2(0.0, h * 0.74), Vector2(mid_x, h * 0.74), Color(0.94, 0.93, 0.90, 0.08), 1.0)
		draw_line(Vector2(mid_x, h * 0.74), Vector2(w, h * 0.74), Color(0.0, 0.0, 0.0, 0.10), 1.0)
		# Razor center seam
		draw_line(Vector2(mid_x, 0.0), Vector2(mid_x, h), Color(0.94, 0.93, 0.90, 0.22), 1.0)
		var f: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 1)
		if f != null:
			draw_string(f, Vector2(12.0, 18.0), "DARK", HORIZONTAL_ALIGNMENT_LEFT, 80.0, 9, Color(0.94, 0.93, 0.90, 0.44))
			draw_string(f, Vector2(w - 92.0, 18.0), "BRIGHT", HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 9, Color(0.08, 0.09, 0.11, 0.62))

var _rebinding_action: String = ""
var _rebind_buttons: Dictionary = {}
var _status_label: Label
var _pending_fs: bool = false
var _pending_res: Vector2i = Vector2i(1280, 720)
var _fs_changed: bool = false
var _res_changed: bool = false

var _snap_cfg: Dictionary = {}
var _syncing_crosshair: bool = false

var _ch_size_s: HSlider
var _ch_thick_s: HSlider
var _ch_gap_s: HSlider
var _ch_opacity_s: HSlider
var _ch_out_cb: CheckBox
var _ch_out_op_s: HSlider
var _ch_dot_cb: CheckBox
var _ch_dot_s: HSlider
var _ch_move_cb: CheckBox
var _ch_move_mult_s: HSlider
var _ch_fire_cb: CheckBox
var _ch_fire_mult_s: HSlider
var _ch_picker: ColorPickerButton
var _ch_code_edit: LineEdit
var _ch_copy_btn: Button
var _copy_reset_timer: Timer
var _preview_ch: CrosshairUI
var _enemy_hl_buttons: Dictionary = {}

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
		"enemy_highlight_color": SettingsManager.enemy_highlight_color,
		"minimap_rotate": SettingsManager.minimap_rotate,
		"minimap_size": SettingsManager.minimap_size,
		"show_fps_counter": SettingsManager.show_fps_counter,
		"minimal_hud": SettingsManager.minimal_hud,
		"auto_equip_best_weapon": SettingsManager.auto_equip_best_weapon,
		"aimbot_enabled": SettingsManager.aimbot_enabled,
		"mute_when_unfocused": SettingsManager.mute_when_unfocused,
		"show_net_stats": SettingsManager.show_net_stats,
		"online_registry_url": SettingsManager.online_registry_url,
		"online_prefer_relay": SettingsManager.online_prefer_relay,
		"crosshair_color": SettingsManager.crosshair_color,
		"crosshair_inner_opacity": SettingsManager.crosshair_inner_opacity,
		"crosshair_size": SettingsManager.crosshair_size,
		"crosshair_thickness": SettingsManager.crosshair_thickness,
		"crosshair_gap": SettingsManager.crosshair_gap,
		"crosshair_outline": SettingsManager.crosshair_outline,
		"crosshair_outline_opacity": SettingsManager.crosshair_outline_opacity,
		"crosshair_center_dot": SettingsManager.crosshair_center_dot,
		"crosshair_center_dot_size": SettingsManager.crosshair_center_dot_size,
		"crosshair_dynamic": SettingsManager.crosshair_dynamic,
		"crosshair_movement_error": SettingsManager.crosshair_movement_error,
		"crosshair_firing_error": SettingsManager.crosshair_firing_error,
		"crosshair_movement_error_mult": SettingsManager.crosshair_movement_error_mult,
		"crosshair_firing_error_mult": SettingsManager.crosshair_firing_error_mult,
		"master_volume": SettingsManager.master_volume,
		"sfx_volume": SettingsManager.sfx_volume,
		"music_volume": SettingsManager.music_volume,
		"vsync": SettingsManager.vsync,
		"max_fps": SettingsManager.max_fps,
		"graphics_quality": SettingsManager.graphics_quality,
		"keybinds": SettingsManager.keybinds.duplicate(),
	}

func _restore_snapshot() -> void:
	SettingsManager.mouse_sensitivity = float(_snap_cfg["mouse_sensitivity"])
	SettingsManager.ads_sensitivity_multiplier = float(_snap_cfg["ads_sensitivity_multiplier"])
	SettingsManager.player_name = str(_snap_cfg["player_name"])
	SettingsManager.enemy_highlight_color = SettingsManager.normalize_enemy_highlight_color(str(_snap_cfg["enemy_highlight_color"]))
	SettingsManager.minimap_rotate = bool(_snap_cfg["minimap_rotate"])
	SettingsManager.minimap_size = clampf(float(_snap_cfg["minimap_size"]), 0.8, 1.25)
	SettingsManager.show_fps_counter = bool(_snap_cfg["show_fps_counter"])
	SettingsManager.minimal_hud = bool(_snap_cfg["minimal_hud"])
	SettingsManager.auto_equip_best_weapon = bool(_snap_cfg["auto_equip_best_weapon"])
	SettingsManager.aimbot_enabled = bool(_snap_cfg["aimbot_enabled"])
	SettingsManager.mute_when_unfocused = bool(_snap_cfg["mute_when_unfocused"])
	SettingsManager.show_net_stats = bool(_snap_cfg["show_net_stats"])
	SettingsManager.online_registry_url = str(_snap_cfg["online_registry_url"])
	SettingsManager.online_prefer_relay = bool(_snap_cfg["online_prefer_relay"])
	SettingsManager.crosshair_color = _snap_cfg["crosshair_color"] as Color
	SettingsManager.crosshair_inner_opacity = float(_snap_cfg["crosshair_inner_opacity"])
	SettingsManager.crosshair_size = float(_snap_cfg["crosshair_size"])
	SettingsManager.crosshair_thickness = float(_snap_cfg["crosshair_thickness"])
	SettingsManager.crosshair_gap = float(_snap_cfg["crosshair_gap"])
	SettingsManager.crosshair_outline = bool(_snap_cfg["crosshair_outline"])
	SettingsManager.crosshair_outline_opacity = float(_snap_cfg["crosshair_outline_opacity"])
	SettingsManager.crosshair_center_dot = bool(_snap_cfg["crosshair_center_dot"])
	SettingsManager.crosshair_center_dot_size = float(_snap_cfg["crosshair_center_dot_size"])
	SettingsManager.crosshair_dynamic = bool(_snap_cfg["crosshair_dynamic"])
	SettingsManager.crosshair_movement_error = bool(_snap_cfg["crosshair_movement_error"])
	SettingsManager.crosshair_firing_error = bool(_snap_cfg["crosshair_firing_error"])
	SettingsManager.crosshair_movement_error_mult = float(_snap_cfg["crosshair_movement_error_mult"])
	SettingsManager.crosshair_firing_error_mult = float(_snap_cfg["crosshair_firing_error_mult"])
	SettingsManager.master_volume = float(_snap_cfg["master_volume"])
	SettingsManager.sfx_volume = float(_snap_cfg["sfx_volume"])
	SettingsManager.music_volume = float(_snap_cfg.get("music_volume", SettingsManager.music_volume))
	SettingsManager.vsync = bool(_snap_cfg["vsync"])
	SettingsManager.max_fps = int(_snap_cfg["max_fps"])
	SettingsManager.graphics_quality = int(_snap_cfg["graphics_quality"])
	if _snap_cfg.has("keybinds"):
		SettingsManager.keybinds = (_snap_cfg["keybinds"] as Dictionary).duplicate()
		SettingsManager.apply_keybinds()
	SettingsManager.apply_audio()
	SettingsManager.apply_graphics_quality()
	SettingsManager.settings_changed.emit()

func _commit_video_flags() -> void:
	if _fs_changed:
		SettingsManager.fullscreen = _pending_fs
	if _res_changed:
		SettingsManager.resolution = _pending_res

func _apply_settings() -> void:
	AudioManager.play_2d("ui_click", -8.0)
	_commit_video_flags()
	SettingsManager.apply_all(_fs_changed or _res_changed)
	_fs_changed = false
	_res_changed = false
	_capture_snapshot()
	SettingsManager.save_settings()
	_set_status("Applied and saved.", COL_JADE)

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

func _set_status(msg: String, col: Color = COL_ASH) -> void:
	if _status_label != null:
		_status_label.text = msg
		_status_label.add_theme_color_override("font_color", col)

# ---------------------------------------------------------------------------
# Carbon & Chalk Local Style Factories
# ---------------------------------------------------------------------------

func _flat_box(bg: Color, border: Color, border_w: int = 1, pad_h: int = 12, pad_v: int = 6) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = 0
	sb.corner_radius_top_right = 0
	sb.corner_radius_bottom_right = 0
	sb.corner_radius_bottom_left = 0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_size = 0
	return sb

func _underline_box(bg: Color, line_col: Color, line_h: int = 2, pad_h: int = 14, pad_v: int = 8) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = line_col
	sb.border_width_left = 0
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = line_h
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_size = 0
	return sb

func _make_action_btn(label_txt: String, primary: bool = false, min_h: int = 34, min_w: int = 0) -> Button:
	var btn: Button = Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(min_w, min_h)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", UITheme.get_font(UITheme.FontRole.UI_BOLD, 1))
	btn.add_theme_font_size_override("font_size", 11)
	if primary:
		btn.add_theme_stylebox_override("normal", _flat_box(COL_CORAL, COL_CORAL, 1, 16, 4))
		btn.add_theme_stylebox_override("hover", _flat_box(COL_CORAL_HOVER, COL_CORAL_HOVER, 1, 16, 4))
		btn.add_theme_stylebox_override("pressed", _flat_box(Color(0.86, 0.21, 0.27, 1.0), COL_CORAL, 1, 16, 4))
		btn.add_theme_stylebox_override("focus", _flat_box(COL_CORAL_HOVER, COL_INK, 1, 16, 4))
		btn.add_theme_color_override("font_color", COL_INK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", COL_INK)
	else:
		btn.add_theme_stylebox_override("normal", _flat_box(COL_ELEVATED, COL_BORDER, 1, 14, 4))
		btn.add_theme_stylebox_override("hover", _flat_box(COL_HOVER, COL_BORDER_STRONG, 1, 14, 4))
		btn.add_theme_stylebox_override("pressed", _flat_box(COL_PRESSED, COL_CORAL, 1, 14, 4))
		btn.add_theme_stylebox_override("focus", _flat_box(COL_HOVER, COL_BORDER_STRONG, 1, 14, 4))
		btn.add_theme_color_override("font_color", COL_INK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", COL_INK)
	return btn

func _style_line_edit(le: LineEdit) -> void:
	le.add_theme_font_override("font", UITheme.get_font(UITheme.FontRole.BODY_MEDIUM))
	le.add_theme_font_size_override("font_size", 12)
	le.add_theme_color_override("font_color", COL_INK)
	le.add_theme_color_override("font_placeholder_color", COL_DIM)
	le.add_theme_color_override("caret_color", COL_CORAL)
	le.add_theme_stylebox_override("normal", _flat_box(COL_ELEVATED, COL_BORDER, 1, 10, 6))
	le.add_theme_stylebox_override("focus", _flat_box(COL_ELEVATED, COL_CORAL, 1, 10, 6))

func _style_option_btn(ob: OptionButton) -> void:
	ob.add_theme_font_override("font", UITheme.get_font(UITheme.FontRole.UI_SEMI))
	ob.add_theme_font_size_override("font_size", 12)
	ob.add_theme_color_override("font_color", COL_INK)
	ob.add_theme_color_override("font_hover_color", Color.WHITE)
	ob.add_theme_stylebox_override("normal", _flat_box(COL_ELEVATED, COL_BORDER, 1, 10, 6))
	ob.add_theme_stylebox_override("hover", _flat_box(COL_HOVER, COL_BORDER_STRONG, 1, 10, 6))
	ob.add_theme_stylebox_override("pressed", _flat_box(COL_PRESSED, COL_CORAL, 1, 10, 6))
	ob.add_theme_stylebox_override("focus", _flat_box(COL_HOVER, COL_BORDER_STRONG, 1, 10, 6))

func _style_tab_container(tabs: TabContainer) -> void:
	var transparent: StyleBoxEmpty = StyleBoxEmpty.new()
	tabs.add_theme_font_override("font", UITheme.get_font(UITheme.FontRole.UI_BOLD, 1))
	tabs.add_theme_font_size_override("font_size", 11)
	tabs.add_theme_color_override("font_selected_color", COL_INK)
	tabs.add_theme_color_override("font_unselected_color", COL_ASH)
	tabs.add_theme_color_override("font_hovered_color", COL_INK)
	tabs.add_theme_stylebox_override("panel", transparent)
	tabs.add_theme_stylebox_override("tabbar_background", _underline_box(Color(0.0, 0.0, 0.0, 0.0), COL_HAIRLINE, 1, 0, 0))
	tabs.add_theme_stylebox_override("tab_selected", _underline_box(Color(0.0, 0.0, 0.0, 0.0), COL_CORAL, 2, 16, 10))
	tabs.add_theme_stylebox_override("tab_unselected", _underline_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 2, 16, 10))
	tabs.add_theme_stylebox_override("tab_hovered", _underline_box(Color(1.0, 1.0, 1.0, 0.03), Color(0.94, 0.93, 0.90, 0.25), 2, 16, 10))
	tabs.add_theme_stylebox_override("tab_focus", _underline_box(Color(0.0, 0.0, 0.0, 0.0), COL_CORAL, 2, 16, 10))

func _make_section_title(text: String) -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	vb.add_child(spacer)
	var lbl: Label = UITheme.make_label(text.to_upper(), 10, COL_ASH, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_BOLD, 2)
	vb.add_child(lbl)
	var rule: ColorRect = ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = COL_BORDER
	vb.add_child(rule)
	return vb

func _style_bind_button(btn: Button, listening: bool) -> void:
	if listening:
		var l_s: StyleBoxFlat = _flat_box(
			Color(COL_AMBER.r, COL_AMBER.g, COL_AMBER.b, 0.14),
			COL_AMBER,
			1, 12, 4
		)
		btn.add_theme_stylebox_override("normal", l_s)
		btn.add_theme_stylebox_override("hover", l_s)
		btn.add_theme_stylebox_override("pressed", l_s)
		btn.add_theme_stylebox_override("focus", l_s)
		btn.add_theme_color_override("font_color", COL_AMBER)
		btn.add_theme_color_override("font_hover_color", COL_AMBER)
	else:
		var n_s: StyleBoxFlat = _flat_box(COL_ELEVATED, COL_BORDER, 1, 12, 4)
		var h_s: StyleBoxFlat = _flat_box(COL_HOVER, COL_CORAL, 1, 12, 4)
		var p_s: StyleBoxFlat = _flat_box(COL_PRESSED, COL_CORAL, 1, 12, 4)
		btn.add_theme_stylebox_override("normal", n_s)
		btn.add_theme_stylebox_override("hover", h_s)
		btn.add_theme_stylebox_override("pressed", p_s)
		btn.add_theme_stylebox_override("focus", h_s)
		btn.add_theme_color_override("font_color", COL_INK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)

# ---------------------------------------------------------------------------
# Root Shell
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = COL_BACKDROP
	add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(880, 620)
	panel.add_theme_stylebox_override("panel", _flat_box(COL_SURFACE, COL_BORDER, 1, 0, 0))
	center.add_child(panel)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 0)
	panel.add_child(outer_vb)

	var top_bar: ColorRect = ColorRect.new()
	top_bar.custom_minimum_size = Vector2(0, 2)
	top_bar.color = COL_CORAL
	outer_vb.add_child(top_bar)

	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 28)
	pad.add_theme_constant_override("margin_right", 28)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 18)
	outer_vb.add_child(pad)

	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	pad.add_child(root)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	var title: Label = UITheme.make_label("SETTINGS", 28, COL_INK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.DISPLAY, 2)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)

	var cancel_btn: Button = _make_action_btn("CANCEL", false, 34, 96)
	cancel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_btn.pressed.connect(_cancel_and_close)
	header.add_child(cancel_btn)

	var save_btn: Button = _make_action_btn("SAVE & CLOSE", true, 34, 136)
	save_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	save_btn.pressed.connect(_save_and_close)
	header.add_child(save_btn)
	root.add_child(header)

	# Underline Tabs
	var tabs: TabContainer = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_style_tab_container(tabs)
	root.add_child(tabs)

	tabs.add_child(_build_gameplay_tab())
	tabs.add_child(_build_crosshair_tab())
	tabs.add_child(_build_video_tab())
	tabs.add_child(_build_audio_tab())
	tabs.add_child(_build_keybinds_tab())

	# Footer
	var bot_rule: ColorRect = ColorRect.new()
	bot_rule.custom_minimum_size = Vector2(0, 1)
	bot_rule.color = COL_HAIRLINE
	root.add_child(bot_rule)

	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	_status_label = UITheme.make_label("user://settings.cfg  ·  ESC cancels", 11, COL_ASH)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(_status_label)

	var apply_btn: Button = _make_action_btn("APPLY", false, 30, 92)
	apply_btn.pressed.connect(_apply_settings)
	footer.add_child(apply_btn)
	root.add_child(footer)

# ---------------------------------------------------------------------------
# Tab 1: Gameplay
# ---------------------------------------------------------------------------

func _build_gameplay_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Gameplay")
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(_make_section_title("Player Profile"))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = SettingsManager.player_name
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.max_length = 20
	_style_line_edit(name_edit)
	name_edit.text_changed.connect(func(t: String) -> void: SettingsManager.player_name = t.strip_edges())
	vb.add_child(_setting_row(_labeled_row("Display Name", name_edit)))

	vb.add_child(_make_section_title("Aim & Camera"))
	vb.add_child(_setting_row(_sensitivity_row("Mouse Sensitivity", SettingsManager.VALORANT_SENS_MIN, SettingsManager.VALORANT_SENS_MAX, SettingsManager.VALORANT_SENS_STEP, SettingsManager.mouse_sensitivity,
		func(v: float) -> void: SettingsManager.mouse_sensitivity = v)))
	vb.add_child(_setting_row(_slider_row("ADS Sensitivity Mult", 0.2, 1.2, 0.05, SettingsManager.ads_sensitivity_multiplier,
		func(v: float) -> void: SettingsManager.ads_sensitivity_multiplier = v,
		func(v: float) -> String: return "%.2f×" % v)))

	var fov_val: Label = UITheme.make_label(
		"%d° (Locked 16:9)" % int(roundf(SettingsManager.LOCKED_HORIZONTAL_FOV)),
		12,
		COL_ASH,
		HORIZONTAL_ALIGNMENT_LEFT,
		UITheme.FontRole.UI_SEMI
	)
	fov_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(_setting_row(_labeled_row("Field of View (H-FOV)", fov_val)))

	vb.add_child(_make_section_title("Visuals & HUD"))
	var hl_row: HBoxContainer = HBoxContainer.new()
	hl_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hl_row.add_theme_constant_override("separation", 8)
	_enemy_hl_buttons.clear()
	for opt: Dictionary in SettingsManager.ENEMY_HIGHLIGHT_OPTIONS:
		var opt_id: String = str(opt["id"])
		var opt_name: String = str(opt["name"])
		var opt_col: Color = opt["color"] as Color
		var btn: Button = _make_action_btn(opt_name.to_upper(), false, 30)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.set_meta("hl_color", opt_col)
		btn.pressed.connect(func() -> void:
			SettingsManager.set_enemy_highlight_color(opt_id)
			_refresh_enemy_highlight_buttons()
			_set_status("Enemy highlight set to %s." % opt_name, opt_col)
		)
		_enemy_hl_buttons[opt_id] = btn
		hl_row.add_child(btn)
	_refresh_enemy_highlight_buttons()
	vb.add_child(_setting_row(_labeled_row("Enemy Highlight Color", hl_row)))

	vb.add_child(_setting_row(_toggle_row(
		"Rotating Minimap",
		SettingsManager.minimap_rotate,
		func(on: bool) -> void: SettingsManager.minimap_rotate = on
	)))
	vb.add_child(_setting_row(_slider_row("Minimap Scale", 0.8, 1.25, 0.05, SettingsManager.minimap_size,
		func(v: float) -> void: SettingsManager.minimap_size = clampf(v, 0.8, 1.25),
		func(v: float) -> String: return "%.2f×" % v)))
	vb.add_child(_setting_row(_toggle_row(
		"Show FPS & Ping Counter",
		SettingsManager.show_fps_counter,
		func(on: bool) -> void: SettingsManager.show_fps_counter = on
	)))
	vb.add_child(_setting_row(_toggle_row(
		"Minimal HUD (Hide Extra Hints)",
		SettingsManager.minimal_hud,
		func(on: bool) -> void: SettingsManager.minimal_hud = on
	)))

	vb.add_child(_make_section_title("Quality of Life"))
	vb.add_child(_setting_row(_toggle_row(
		"Auto-Equip Better Weapon",
		SettingsManager.auto_equip_best_weapon,
		func(on: bool) -> void: SettingsManager.auto_equip_best_weapon = on
	)))
	vb.add_child(_setting_row(_toggle_row(
		"Aimbot (Toggle: %s)" % SettingsManager.get_keybind_label("toggle_aimbot"),
		SettingsManager.aimbot_enabled,
		func(on: bool) -> void: SettingsManager.aimbot_enabled = on
	)))
	vb.add_child(_setting_row(_toggle_row(
		"Mute Audio When Unfocused",
		SettingsManager.mute_when_unfocused,
		func(on: bool) -> void:
			SettingsManager.mute_when_unfocused = on
			SettingsManager.apply_audio()
	)))

	vb.add_child(_make_section_title("Online & Diagnostics"))
	var reg_edit: LineEdit = LineEdit.new()
	reg_edit.text = SettingsManager.online_registry_url
	reg_edit.placeholder_text = "https://fps-online-lobby.<subdomain>.workers.dev"
	reg_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_line_edit(reg_edit)
	reg_edit.text_changed.connect(func(txt: String) -> void:
		SettingsManager.online_registry_url = txt.strip_edges()
	)
	vb.add_child(_setting_row(_labeled_row("Online Registry URL", reg_edit)))
	vb.add_child(_setting_row(_toggle_row(
		"Prefer Cloud Relay (Zero Port Forward)",
		SettingsManager.online_prefer_relay,
		func(on: bool) -> void: SettingsManager.online_prefer_relay = on
	)))
	vb.add_child(_setting_row(_toggle_row(
		"Show Network Diagnostics Overlay (F3)",
		SettingsManager.show_net_stats,
		func(on: bool) -> void: SettingsManager.show_net_stats = on
	)))

	return tab["scroll"] as Control

# ---------------------------------------------------------------------------
# Tab 2: Crosshair
# ---------------------------------------------------------------------------

func _build_crosshair_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Crosshair")
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(_make_section_title("Preview & Presets"))

	var preview_spacer: Control = Control.new()
	preview_spacer.custom_minimum_size = Vector2(0, 6)
	vb.add_child(preview_spacer)

	var preview_box: PanelContainer = PanelContainer.new()
	preview_box.custom_minimum_size = Vector2(0, 114)
	preview_box.clip_contents = true
	preview_box.add_theme_stylebox_override("panel", _flat_box(COL_ELEVATED, COL_BORDER, 1, 0, 0))
	var preview_holder: Control = Control.new()
	preview_holder.custom_minimum_size = Vector2(0, 112)
	preview_holder.add_child(CrosshairPreviewBackdrop.new())
	_preview_ch = CrosshairUI.new()
	_preview_ch.is_preview = true
	_preview_ch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_holder.add_child(_preview_ch)
	preview_box.add_child(preview_holder)
	vb.add_child(preview_box)

	var preset_gap: Control = Control.new()
	preset_gap.custom_minimum_size = Vector2(0, 8)
	vb.add_child(preset_gap)

	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 6)
	for p: Dictionary in CROSSHAIR_PRESETS:
		var pb: Button = _make_action_btn(str(p["name"]).to_upper(), false, 30)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pcol: Color = p["col"] as Color
		var pn: StyleBoxFlat = _flat_box(COL_ELEVATED, COL_BORDER, 1, 8, 4)
		pn.border_width_bottom = 2
		pn.border_color = Color(pcol.r, pcol.g, pcol.b, 0.72)
		var ph: StyleBoxFlat = _flat_box(COL_HOVER, pcol, 1, 8, 4)
		ph.border_width_bottom = 2
		pb.add_theme_stylebox_override("normal", pn)
		pb.add_theme_stylebox_override("hover", ph)
		pb.add_theme_stylebox_override("focus", ph)
		pb.add_theme_font_size_override("font_size", 10)
		var pd: Dictionary = p
		pb.pressed.connect(func() -> void: _apply_crosshair_preset(pd))
		preset_row.add_child(pb)
	vb.add_child(preset_row)

	# Share Code row
	var share_gap: Control = Control.new()
	share_gap.custom_minimum_size = Vector2(0, 6)
	vb.add_child(share_gap)

	var share_row: HBoxContainer = HBoxContainer.new()
	share_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	share_row.add_theme_constant_override("separation", 6)
	_ch_code_edit = LineEdit.new()
	_ch_code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ch_code_edit.placeholder_text = "CH1|00FFB8|6|2|3|1|0|2|1|1|95"
	_ch_code_edit.text = SettingsManager.export_crosshair_code()
	_style_line_edit(_ch_code_edit)
	share_row.add_child(_ch_code_edit)

	_ch_copy_btn = _make_action_btn("COPY CODE", false, 30, 94)
	_ch_copy_btn.pressed.connect(_on_copy_crosshair_code)
	share_row.add_child(_ch_copy_btn)

	var import_btn: Button = _make_action_btn("IMPORT CODE", false, 30, 102)
	import_btn.pressed.connect(_on_import_crosshair_code)
	share_row.add_child(import_btn)

	var ch_reset_btn: Button = _make_action_btn("RESET", false, 30, 64)
	ch_reset_btn.pressed.connect(_reset_crosshair_defaults)
	share_row.add_child(ch_reset_btn)
	vb.add_child(_setting_row(_labeled_row("Share Code", share_row)))

	vb.add_child(_make_section_title("Inner Lines & Color"))
	var r_sz: Dictionary = _slider_row_ref("Line Length", 0.0, 20.0, 1.0, SettingsManager.crosshair_size,
		func(v: float) -> void:
			SettingsManager.crosshair_size = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_size_s = r_sz["slider"] as HSlider
	vb.add_child(_setting_row(r_sz["row"] as Control))

	var r_th: Dictionary = _slider_row_ref("Line Thickness", 1.0, 8.0, 1.0, SettingsManager.crosshair_thickness,
		func(v: float) -> void:
			SettingsManager.crosshair_thickness = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_thick_s = r_th["slider"] as HSlider
	vb.add_child(_setting_row(r_th["row"] as Control))

	var r_gap: Dictionary = _slider_row_ref("Center Gap", 0.0, 20.0, 1.0, SettingsManager.crosshair_gap,
		func(v: float) -> void:
			SettingsManager.crosshair_gap = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_gap_s = r_gap["slider"] as HSlider
	vb.add_child(_setting_row(r_gap["row"] as Control))

	var r_op: Dictionary = _slider_row_ref("Line Opacity", 0.1, 1.0, 0.05, SettingsManager.crosshair_inner_opacity,
		func(v: float) -> void:
			SettingsManager.crosshair_inner_opacity = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))
	_ch_opacity_s = r_op["slider"] as HSlider
	vb.add_child(_setting_row(r_op["row"] as Control))

	_ch_picker = ColorPickerButton.new()
	_ch_picker.color = SettingsManager.crosshair_color
	_ch_picker.custom_minimum_size = Vector2(96, 26)
	_ch_picker.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ch_picker.color_changed.connect(func(c: Color) -> void:
		SettingsManager.crosshair_color = c
		_on_crosshair_edited()
	)
	vb.add_child(_setting_row(_labeled_row("Crosshair Color", _ch_picker)))

	vb.add_child(_make_section_title("Outline & Center Dot"))
	_ch_out_cb = CheckBox.new()
	_ch_out_cb.button_pressed = SettingsManager.crosshair_outline
	_ch_out_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_outline = on
		_on_crosshair_edited()
	)
	vb.add_child(_setting_row(_labeled_row("Outlines", _ch_out_cb)))

	var r_out_op: Dictionary = _slider_row_ref("Outline Opacity", 0.0, 1.0, 0.05, SettingsManager.crosshair_outline_opacity,
		func(v: float) -> void:
			SettingsManager.crosshair_outline_opacity = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))
	_ch_out_op_s = r_out_op["slider"] as HSlider
	vb.add_child(_setting_row(r_out_op["row"] as Control))

	_ch_dot_cb = CheckBox.new()
	_ch_dot_cb.button_pressed = SettingsManager.crosshair_center_dot
	_ch_dot_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_center_dot = on
		_on_crosshair_edited()
	)
	vb.add_child(_setting_row(_labeled_row("Center Dot", _ch_dot_cb)))

	var r_ds: Dictionary = _slider_row_ref("Center Dot Size", 1.0, 6.0, 1.0, SettingsManager.crosshair_center_dot_size,
		func(v: float) -> void:
			SettingsManager.crosshair_center_dot_size = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%d px" % int(roundf(v)))
	_ch_dot_s = r_ds["slider"] as HSlider
	vb.add_child(_setting_row(r_ds["row"] as Control))

	vb.add_child(_make_section_title("Dynamic Error"))
	_ch_move_cb = CheckBox.new()
	_ch_move_cb.button_pressed = SettingsManager.crosshair_movement_error
	_ch_move_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_movement_error = on
		_on_crosshair_edited()
	)
	vb.add_child(_setting_row(_labeled_row("Movement Error", _ch_move_cb)))

	var r_mv: Dictionary = _slider_row_ref("Movement Error Mult", 0.0, 2.5, 0.1, SettingsManager.crosshair_movement_error_mult,
		func(v: float) -> void:
			SettingsManager.crosshair_movement_error_mult = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%.1f×" % v)
	_ch_move_mult_s = r_mv["slider"] as HSlider
	vb.add_child(_setting_row(r_mv["row"] as Control))

	_ch_fire_cb = CheckBox.new()
	_ch_fire_cb.button_pressed = SettingsManager.crosshair_firing_error
	_ch_fire_cb.toggled.connect(func(on: bool) -> void:
		SettingsManager.crosshair_firing_error = on
		_on_crosshair_edited()
	)
	vb.add_child(_setting_row(_labeled_row("Firing Error", _ch_fire_cb)))

	var r_fr: Dictionary = _slider_row_ref("Firing Error Mult", 0.0, 2.5, 0.1, SettingsManager.crosshair_firing_error_mult,
		func(v: float) -> void:
			SettingsManager.crosshair_firing_error_mult = v
			_on_crosshair_edited(),
		func(v: float) -> String: return "%.1f×" % v)
	_ch_fire_mult_s = r_fr["slider"] as HSlider
	vb.add_child(_setting_row(r_fr["row"] as Control))

	return tab["scroll"] as Control

func _on_crosshair_edited() -> void:
	if _syncing_crosshair:
		return
	if _preview_ch != null:
		_preview_ch.refresh_preview()
	if _ch_code_edit != null:
		_ch_code_edit.text = SettingsManager.export_crosshair_code()

func _sync_crosshair_controls_from_settings() -> void:
	_syncing_crosshair = true
	if _ch_picker != null:
		_ch_picker.color = SettingsManager.crosshair_color
	if _ch_size_s != null:
		_ch_size_s.value = SettingsManager.crosshair_size
	if _ch_thick_s != null:
		_ch_thick_s.value = SettingsManager.crosshair_thickness
	if _ch_gap_s != null:
		_ch_gap_s.value = SettingsManager.crosshair_gap
	if _ch_opacity_s != null:
		_ch_opacity_s.value = SettingsManager.crosshair_inner_opacity
	if _ch_out_cb != null:
		_ch_out_cb.button_pressed = SettingsManager.crosshair_outline
	if _ch_out_op_s != null:
		_ch_out_op_s.value = SettingsManager.crosshair_outline_opacity
	if _ch_dot_cb != null:
		_ch_dot_cb.button_pressed = SettingsManager.crosshair_center_dot
	if _ch_dot_s != null:
		_ch_dot_s.value = SettingsManager.crosshair_center_dot_size
	if _ch_move_cb != null:
		_ch_move_cb.button_pressed = SettingsManager.crosshair_movement_error
	if _ch_move_mult_s != null:
		_ch_move_mult_s.value = SettingsManager.crosshair_movement_error_mult
	if _ch_fire_cb != null:
		_ch_fire_cb.button_pressed = SettingsManager.crosshair_firing_error
	if _ch_fire_mult_s != null:
		_ch_fire_mult_s.value = SettingsManager.crosshair_firing_error_mult
	if _ch_code_edit != null:
		_ch_code_edit.text = SettingsManager.export_crosshair_code()
	_syncing_crosshair = false
	if _preview_ch != null:
		_preview_ch.refresh_preview()

func _apply_crosshair_preset(p: Dictionary) -> void:
	SettingsManager.crosshair_color = p["col"] as Color
	SettingsManager.crosshair_size = float(p["sz"])
	SettingsManager.crosshair_thickness = float(p["th"])
	SettingsManager.crosshair_gap = float(p["gap"])
	SettingsManager.crosshair_outline = bool(p["out"])
	SettingsManager.crosshair_center_dot = bool(p["dot"])
	SettingsManager.crosshair_center_dot_size = float(p["ds"])
	_sync_crosshair_controls_from_settings()
	SettingsManager.settings_changed.emit()
	_set_status("Preset applied: %s" % str(p["name"]), COL_JADE)

func _reset_crosshair_defaults() -> void:
	SettingsManager.crosshair_color = Color(0.0, 1.0, 0.72, 1.0)
	SettingsManager.crosshair_inner_opacity = 0.95
	SettingsManager.crosshair_size = 6.0
	SettingsManager.crosshair_thickness = 2.0
	SettingsManager.crosshair_gap = 3.0
	SettingsManager.crosshair_outline = true
	SettingsManager.crosshair_outline_opacity = 0.65
	SettingsManager.crosshair_center_dot = false
	SettingsManager.crosshair_center_dot_size = 2.0
	SettingsManager.crosshair_dynamic = true
	SettingsManager.crosshair_movement_error = true
	SettingsManager.crosshair_firing_error = true
	SettingsManager.crosshair_movement_error_mult = 1.0
	SettingsManager.crosshair_firing_error_mult = 1.0
	_sync_crosshair_controls_from_settings()
	SettingsManager.settings_changed.emit()
	_set_status("Crosshair reset to defaults.", COL_JADE)

func _on_copy_crosshair_code() -> void:
	var code: String = SettingsManager.export_crosshair_code()
	DisplayServer.clipboard_set(code)
	if _ch_code_edit != null:
		_ch_code_edit.text = code
	AudioManager.play_2d("ui_click", -8.0)
	_set_status("Copied crosshair code: %s" % code, COL_JADE)
	if _ch_copy_btn != null:
		_ch_copy_btn.text = "COPIED"
		if _copy_reset_timer == null:
			_copy_reset_timer = Timer.new()
			_copy_reset_timer.one_shot = true
			_copy_reset_timer.wait_time = 1.4
			_copy_reset_timer.timeout.connect(func() -> void:
				if is_instance_valid(_ch_copy_btn):
					_ch_copy_btn.text = "COPY CODE"
			)
			add_child(_copy_reset_timer)
		_copy_reset_timer.start()

func _on_import_crosshair_code() -> void:
	var raw: String = _ch_code_edit.text.strip_edges() if _ch_code_edit != null else ""
	if raw.is_empty():
		raw = DisplayServer.clipboard_get().strip_edges()
	if SettingsManager.import_crosshair_code(raw):
		_sync_crosshair_controls_from_settings()
		AudioManager.play_2d("ui_click", -8.0)
		_set_status("Crosshair code imported.", COL_JADE)
	else:
		_set_status("Invalid crosshair code (expected CH1|...).", COL_CORAL)

# ---------------------------------------------------------------------------
# Tab 3: Video
# ---------------------------------------------------------------------------

func _build_video_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Video")
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(_make_section_title("Display"))
	vb.add_child(_setting_row(_toggle_row(
		"Windowed Fullscreen Mode",
		_pending_fs,
		func(on: bool) -> void:
			_pending_fs = on
			_fs_changed = true
	)))

	var res_opt: OptionButton = OptionButton.new()
	res_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_option_btn(res_opt)
	for i: int in range(RESOLUTIONS.size()):
		var r: Vector2i = RESOLUTIONS[i]
		res_opt.add_item("%d × %d" % [r.x, r.y], i)
		if r == SettingsManager.resolution:
			res_opt.select(i)
	res_opt.item_selected.connect(func(idx: int) -> void:
		_pending_res = RESOLUTIONS[idx]
		_res_changed = true
	)
	vb.add_child(_setting_row(_labeled_row("Windowed Resolution", res_opt)))

	vb.add_child(_make_section_title("Quality & Performance"))
	var q_opt: OptionButton = OptionButton.new()
	q_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_option_btn(q_opt)
	q_opt.add_item("Low — Max FPS (No Sun Shadows)", 0)
	q_opt.add_item("Medium — Balanced (2K Soft Shadows)", 1)
	q_opt.add_item("High — Crisp (4K Shadows + MSAA 2×)", 2)
	q_opt.select(clampi(SettingsManager.graphics_quality, 0, 2))
	q_opt.item_selected.connect(func(idx: int) -> void:
		SettingsManager.graphics_quality = idx
		SettingsManager.apply_graphics_quality()
		_set_status("Graphics quality preview updated.", COL_JADE)
	)
	vb.add_child(_setting_row(_labeled_row("Graphics & Shadow Quality", q_opt)))

	vb.add_child(_setting_row(_toggle_row(
		"VSync (Reduces Tearing)",
		SettingsManager.vsync,
		func(on: bool) -> void: SettingsManager.vsync = on
	)))

	vb.add_child(_setting_row(_slider_row("Max FPS Limit", 0.0, 240.0, 30.0, float(SettingsManager.max_fps),
		func(v: float) -> void: SettingsManager.max_fps = int(v),
		func(v: float) -> String: return "Unlimited" if int(v) == 0 else "%d FPS" % int(v))))

	var note_pad: MarginContainer = MarginContainer.new()
	note_pad.add_theme_constant_override("margin_top", 10)
	var note: Label = UITheme.make_label(
		"Medium uses 2K directional shadows with minimal GPU cost. Changing resolution while fullscreen saves for windowed mode without exiting fullscreen.",
		11,
		COL_DIM
	)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_pad.add_child(note)
	vb.add_child(note_pad)

	return tab["scroll"] as Control

# ---------------------------------------------------------------------------
# Tab 4: Audio
# ---------------------------------------------------------------------------

func _build_audio_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Audio")
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	vb.add_child(_make_section_title("Volume Mixer"))
	vb.add_child(_setting_row(_slider_row("Master Volume", 0.0, 1.0, 0.05, SettingsManager.master_volume,
		func(v: float) -> void:
			SettingsManager.master_volume = v
			SettingsManager.apply_audio(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))))
	vb.add_child(_setting_row(_slider_row("SFX Volume", 0.0, 1.0, 0.05, SettingsManager.sfx_volume,
		func(v: float) -> void:
			SettingsManager.sfx_volume = v
			SettingsManager.apply_audio(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))))
	vb.add_child(_setting_row(_slider_row("Music Volume", 0.0, 1.0, 0.05, SettingsManager.music_volume,
		func(v: float) -> void:
			SettingsManager.music_volume = v
			SettingsManager.apply_audio(),
		func(v: float) -> String: return "%d%%" % int(roundf(v * 100.0)))))

	vb.add_child(_make_section_title("Sound Check"))
	var test_btn: Button = _make_action_btn("TEST SOUND", false, 32, 136)
	test_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	test_btn.pressed.connect(func() -> void: AudioManager.play_2d("ui_click", -4.0))
	vb.add_child(_setting_row(_labeled_row("SFX Preview", test_btn)))

	return tab["scroll"] as Control

# ---------------------------------------------------------------------------
# Tab 5: Keybinds
# ---------------------------------------------------------------------------

func _build_keybinds_tab() -> Control:
	var tab: Dictionary = _make_tab_scroll("Keybinds")
	var vb: VBoxContainer = tab["content"] as VBoxContainer

	var top_pad: MarginContainer = MarginContainer.new()
	top_pad.add_theme_constant_override("margin_top", 6)
	top_pad.add_theme_constant_override("margin_bottom", 4)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	var hint: Label = UITheme.make_label("Click a binding, then press any key, mouse button, or scroll wheel. ESC cancels.", 11, COL_ASH)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(hint)

	var reset_btn: Button = _make_action_btn("RESET DEFAULTS", false, 30, 132)
	reset_btn.pressed.connect(func() -> void:
		SettingsManager.reset_keybinds()
		_rebinding_action = ""
		_refresh_keybind_labels()
		_set_status("Keybinds reset to defaults.", COL_JADE)
	)
	top.add_child(reset_btn)
	top_pad.add_child(top)
	vb.add_child(top_pad)

	for cat: Dictionary in SettingsManager.KEYBIND_CATEGORIES:
		vb.add_child(_make_section_title(str(cat["title"])))
		for action_v: Variant in cat["actions"]:
			var action: String = str(action_v)
			var row: HBoxContainer = HBoxContainer.new()
			var lbl: Label = UITheme.make_label(SettingsManager.get_action_display_name(action), 13, COL_INK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(lbl)

			var btn: Button = Button.new()
			btn.text = SettingsManager.get_keybind_label(action)
			btn.custom_minimum_size = Vector2(156, 28)
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.add_theme_font_override("font", UITheme.get_font(UITheme.FontRole.UI_BOLD, 1))
			btn.add_theme_font_size_override("font_size", 11)
			_style_bind_button(btn, false)
			var act_name: String = action
			btn.pressed.connect(func() -> void:
				_rebinding_action = act_name
				_refresh_keybind_labels()
				btn.text = "PRESS KEY..."
				_style_bind_button(btn, true)
				_set_status(
					"Press key, mouse button, or scroll wheel for '%s' (ESC cancels)" % SettingsManager.get_action_display_name(act_name),
					COL_AMBER
				)
			)
			_rebind_buttons[action] = btn
			row.add_child(btn)
			vb.add_child(_setting_row(row, 6))

	return tab["scroll"] as Control

func _refresh_enemy_highlight_buttons() -> void:
	var active_id: String = SettingsManager.normalize_enemy_highlight_color(SettingsManager.enemy_highlight_color)
	for opt_id_v: Variant in _enemy_hl_buttons.keys():
		var opt_id: String = str(opt_id_v)
		var btn: Button = _enemy_hl_buttons[opt_id] as Button
		if btn == null:
			continue
		var col: Color = btn.get_meta("hl_color") as Color
		var selected: bool = (opt_id == active_id)
		var bg: Color = Color(col.r, col.g, col.b, 0.16) if selected else COL_ELEVATED
		var border: Color = col if selected else Color(col.r, col.g, col.b, 0.35)
		var n_s: StyleBoxFlat = _flat_box(bg, border, 1, 10, 4)
		var h_s: StyleBoxFlat = _flat_box(Color(col.r, col.g, col.b, 0.24), col, 1, 10, 4)
		btn.add_theme_stylebox_override("normal", n_s)
		btn.add_theme_stylebox_override("hover", h_s)
		btn.add_theme_stylebox_override("pressed", h_s)
		btn.add_theme_stylebox_override("focus", h_s)
		btn.add_theme_color_override("font_color", COL_INK if selected else COL_ASH)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)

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
			_set_status("Rebind cancelled.", COL_ASH)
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
		_set_status("Bound to %s (also bound to %s)." % [SettingsManager.format_binding_label(enc), conflict], COL_AMBER)
	else:
		_set_status("Bound to %s." % SettingsManager.format_binding_label(enc), COL_JADE)

# ---------------------------------------------------------------------------
# Row Builders
# ---------------------------------------------------------------------------

func _make_tab_scroll(tab_name: String) -> Dictionary:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED

	var pad: MarginContainer = MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 2)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(pad)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 0)
	pad.add_child(vb)

	return {"scroll": scroll, "content": vb}

func _setting_row(inner: Control, pad_v: int = 9) -> PanelContainer:
	var c: PanelContainer = PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_stylebox_override("panel", _underline_box(Color(0.0, 0.0, 0.0, 0.0), COL_HAIRLINE, 1, 2, pad_v))
	c.add_child(inner)
	return c

func _labeled_row(label_txt: String, control: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var l: Label = UITheme.make_label(label_txt, 13, COL_INK, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM)
	l.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	row.add_child(control)
	return row

func _toggle_row(label_txt: String, pressed: bool, cb: Callable) -> HBoxContainer:
	var box: CheckBox = CheckBox.new()
	box.button_pressed = pressed
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.toggled.connect(cb)
	return _labeled_row(label_txt, box)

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
	var vl: Label = UITheme.make_label(init_txt, 12, COL_INK, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_SEMI)
	vl.custom_minimum_size = Vector2(72, 0)
	vl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(vl)

	s.value_changed.connect(func(v: float) -> void:
		vl.text = str(fmt.call(v)) if fmt.is_valid() else ("%.4f" % v if step_v < 0.01 else "%.2f" % v)
		cb.call(v)
	)
	return {"row": row, "slider": s, "label": vl}

func _sensitivity_row(label_txt: String, min_v: float, max_v: float, step_v: float, cur_v: float, cb: Callable) -> Control:
	var norm_cur: float = SettingsManager.normalize_mouse_sensitivity(cur_v)
	var s: HSlider = HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = norm_cur
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = _labeled_row(label_txt, s)
	var le: LineEdit = LineEdit.new()
	le.text = "%.3f" % norm_cur
	le.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	le.custom_minimum_size = Vector2(78, 0)
	le.max_length = 6
	le.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_line_edit(le)
	row.add_child(le)

	var apply_text: Callable = func(txt: String) -> void:
		var cleaned: String = txt.strip_edges()
		if cleaned.is_valid_float():
			var norm_v: float = SettingsManager.normalize_mouse_sensitivity(float(cleaned))
			s.set_value_no_signal(norm_v)
			le.text = "%.3f" % norm_v
			cb.call(norm_v)
		else:
			le.text = "%.3f" % SettingsManager.normalize_mouse_sensitivity(s.value)

	s.value_changed.connect(func(v: float) -> void:
		var norm_v: float = SettingsManager.normalize_mouse_sensitivity(v)
		if not le.has_focus():
			le.text = "%.3f" % norm_v
		cb.call(norm_v)
	)
	le.text_submitted.connect(func(txt: String) -> void:
		apply_text.call(txt)
		le.release_focus()
	)
	le.focus_exited.connect(func() -> void:
		apply_text.call(le.text)
	)
	return row
