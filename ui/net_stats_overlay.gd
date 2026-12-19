class_name NetStatsOverlay
extends PanelContainer

var _label: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	position = Vector2(-280, 12)
	offset_left = -280
	offset_right = -12
	offset_top = 12
	offset_bottom = 86
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UITheme.panel_style(Color(0.04, 0.06, 0.08, 0.78), UITheme.BORDER, 3, 1))
	_label = UITheme.make_label("", 11, UITheme.ACCENT_GREEN)
	add_child(_label)
	visible = SettingsManager.show_net_stats

func _process(_delta: float) -> void:
	visible = SettingsManager.show_net_stats
	if visible and _label != null:
		_label.text = NetworkManager.diagnostics.get_summary()
