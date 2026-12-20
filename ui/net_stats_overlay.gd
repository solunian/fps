class_name NetStatsOverlay
extends PanelContainer

var _label: Label
var _accum: float = 0.25

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -268
	offset_right = -14
	offset_top = 12
	offset_bottom = 84
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s: StyleBoxFlat = UITheme.glass_panel_style(Color(0.042, 0.060, 0.088, 0.82), UITheme.BORDER_SUBTLE, 4, 1, 10, 7, 0.28, 6)
	s.border_width_left = 2
	s.border_color = Color(UITheme.ACCENT_TEAL.r, UITheme.ACCENT_TEAL.g, UITheme.ACCENT_TEAL.b, 0.72)
	add_theme_stylebox_override("panel", s)
	_label = UITheme.make_label("", 11, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UTILITY)
	UITheme.apply_text_shadow(_label, 0.72, 0, 1)
	_label.add_theme_constant_override("line_spacing", 2)
	add_child(_label)
	visible = SettingsManager.show_net_stats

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
