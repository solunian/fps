class_name NetStatsOverlay
extends PanelContainer

var _label: Label
var _accum: float = 0.25

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -280
	offset_right = -12
	offset_top = 12
	offset_bottom = 86
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.04, 0.06, 0.09, 0.80), UITheme.BORDER_SUBTLE, 4, 1, 10, 8))
	_label = UITheme.make_label("", 11, UITheme.ACCENT_TEAL, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UTILITY)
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
