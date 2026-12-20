class_name CrosshairUI
extends Control

var movement_error_deg: float = 0.0
var firing_error_deg: float = 0.0
var dynamic_spread_deg: float = 0.0
var is_scoped: bool = false
var zoom_level: int = 0
var is_preview: bool = false
var _hitmarker_timer: float = 0.0
var _hitmarker_head: bool = false

func _ready() -> void:
	if not is_preview:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func trigger_hitmarker(is_headshot: bool) -> void:
	_hitmarker_timer = 0.14
	_hitmarker_head = is_headshot
	queue_redraw()

func refresh_preview() -> void:
	queue_redraw()

func set_state(spread_deg: float, scoped: bool) -> void:
	if absf(dynamic_spread_deg - spread_deg) < 0.01 and is_scoped == scoped:
		return
	dynamic_spread_deg = spread_deg
	is_scoped = scoped
	queue_redraw()

func set_error_state(move_err: float, fire_err: float, total_err: float, scoped: bool, z_level: int) -> void:
	if (absf(movement_error_deg - move_err) < 0.015
		and absf(firing_error_deg - fire_err) < 0.015
		and absf(dynamic_spread_deg - total_err) < 0.015
		and is_scoped == scoped
		and zoom_level == z_level):
		return
	movement_error_deg = move_err
	firing_error_deg = fire_err
	dynamic_spread_deg = total_err
	is_scoped = scoped
	zoom_level = z_level
	queue_redraw()

func _process(delta: float) -> void:
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
		queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * 0.5
	if is_scoped and not is_preview:
		# Crisp Valorant Operator/Marshal/Outlaw scope overlay
		var radius: float = minf(size.x, size.y) * (0.43 if zoom_level == 1 else 0.39)
		draw_rect(Rect2(0, 0, center.x - radius, size.y), Color(0, 0, 0, 0.97))
		draw_rect(Rect2(center.x + radius, 0, size.x - (center.x + radius), size.y), Color(0, 0, 0, 0.97))
		draw_rect(Rect2(center.x - radius, 0, radius * 2.0, center.y - radius), Color(0, 0, 0, 0.97))
		draw_rect(Rect2(center.x - radius, center.y + radius, radius * 2.0, size.y - (center.y + radius)), Color(0, 0, 0, 0.97))
		draw_arc(center, radius + 42.0, 0.0, TAU, 64, Color(0, 0, 0, 0.99), 88.0)
		draw_arc(center, radius, 0.0, TAU, 64, Color(0.08, 0.10, 0.12, 1.0), 3.0)
		# Crisp stadia reticle lines
		draw_line(Vector2(center.x - radius, center.y), Vector2(center.x + radius, center.y), Color(0.06, 0.06, 0.06, 0.92), 1.4)
		draw_line(Vector2(center.x, center.y - radius), Vector2(center.x, center.y + radius), Color(0.06, 0.06, 0.06, 0.92), 1.4)
		# Red/amber precision dot — bright when still, fades slightly while moving!
		var dot_col: Color = Color(1.0, 0.24, 0.22, 0.95) if movement_error_deg < 0.35 else Color(1.0, 0.65, 0.20, 0.55)
		draw_circle(center, 2.8 if movement_error_deg < 0.35 else 5.0, dot_col)
		if zoom_level == 2:
			draw_string(UITheme.get_font(UITheme.FontRole.UI_SEMI, 0), center + Vector2(14, -14), "5.0x", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.95, 0.95, 0.65))
	else:
		var base_col: Color = SettingsManager.crosshair_color
		var col: Color = Color(base_col.r, base_col.g, base_col.b, clampf(SettingsManager.crosshair_inner_opacity, 0.1, 1.0))
		var sz: float = SettingsManager.crosshair_size
		var thick: float = maxf(1.0, SettingsManager.crosshair_thickness)
		var gap: float = SettingsManager.crosshair_gap

		# Valorant-style separated Movement Error and Firing Error expansion
		if SettingsManager.crosshair_movement_error:
			gap += clampf(movement_error_deg * 4.8 * SettingsManager.crosshair_movement_error_mult, 0.0, 38.0)
		if SettingsManager.crosshair_firing_error:
			gap += clampf(firing_error_deg * 5.6 * SettingsManager.crosshair_firing_error_mult, 0.0, 28.0)

		var ox: float = floorf(center.x)
		var oy: float = floorf(center.y)
		var half_t: float = thick * 0.5
		var rects: Array[Rect2] = [
			Rect2(ox - gap - sz, oy - half_t, sz, thick),
			Rect2(ox + gap, oy - half_t, sz, thick),
			Rect2(ox - half_t, oy - gap - sz, thick, sz),
			Rect2(ox - half_t, oy + gap, thick, sz),
		]
		var outline_col: Color = Color(0.0, 0.0, 0.0, clampf(SettingsManager.crosshair_outline_opacity, 0.0, 1.0))
		if SettingsManager.crosshair_outline and outline_col.a > 0.01:
			for r: Rect2 in rects:
				draw_rect(r.grow(1.0), outline_col)
		if sz > 0.1:
			for r: Rect2 in rects:
				draw_rect(r, col)

		if SettingsManager.crosshair_center_dot:
			var ds: float = maxf(1.0, SettingsManager.crosshair_center_dot_size)
			var dot_r: Rect2 = Rect2(ox - ds * 0.5, oy - ds * 0.5, ds, ds)
			if SettingsManager.crosshair_outline and outline_col.a > 0.01:
				draw_rect(dot_r.grow(1.0), outline_col)
			draw_rect(dot_r, col)

	if _hitmarker_timer > 0.0 and not is_preview:
		var a: float = _hitmarker_timer / 0.14
		var hm_col: Color = Color(1.0, 0.28, 0.22, a) if _hitmarker_head else Color(1.0, 1.0, 1.0, a * 0.85)
		var d1: float = 5.0
		var d2: float = 12.0 if not _hitmarker_head else 15.0
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				draw_line(center + Vector2(sx * d1, sy * d1), center + Vector2(sx * d2, sy * d2), hm_col, 2.0 if not _hitmarker_head else 2.6)
