class_name NetStatsOverlay
extends PanelContainer

const C_CARBON: Color = Color(0.043, 0.051, 0.063, 0.80)
const C_HAIRLINE: Color = Color(0.941, 0.929, 0.902, 0.16)
const C_TEXT: Color = Color(0.84, 0.85, 0.86, 0.92)

var _label: Label
var _accum: float = 0.25
var _last_fps_offset: bool = false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -318
	offset_right = -14
	offset_top = 12
	offset_bottom = 66
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = C_CARBON
	s.border_color = C_HAIRLINE
	s.set_border_width_all(1)
	s.set_corner_radius_all(0)
	s.shadow_size = 0
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	add_theme_stylebox_override("panel", s)
	_label = UITheme.make_label("", 10, C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UTILITY)
	UITheme.apply_text_shadow(_label, 0.55, 0, 1)
	_label.add_theme_constant_override("line_spacing", 2)
	add_child(_label)
	_sync_position()
	visible = SettingsManager.show_net_stats
	if not SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.connect(_on_settings_changed)

func _exit_tree() -> void:
	if SettingsManager != null and SettingsManager.settings_changed.is_connected(_on_settings_changed):
		SettingsManager.settings_changed.disconnect(_on_settings_changed)

func _on_settings_changed() -> void:
	_sync_position()

func _sync_position() -> void:
	var fps_val: Variant = SettingsManager.get("show_fps_counter")
	var show_fps: bool = bool(fps_val) if fps_val != null else false
	if show_fps != _last_fps_offset or (show_fps and offset_top < 30.0) or (not show_fps and offset_top > 20.0):
		_last_fps_offset = show_fps
		offset_top = 34 if show_fps else 12
		offset_bottom = offset_top + 54

func _process(delta: float) -> void:
	var show_it: bool = SettingsManager.show_net_stats
	if visible != show_it:
		visible = show_it
		_accum = 0.25
	if not show_it or _label == null:
		return
	_accum += delta
	if _accum >= 0.25:
		_accum = 0.0
		_label.text = NetworkManager.diagnostics.get_summary()
