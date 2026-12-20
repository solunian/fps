class_name ObjectiveProgressUI
extends Control

# Circular radial plant / defuse progress indicator with 50% half-defuse checkpoint lock,
# rotating inner ring, leading edge spark, and shockwave burst (matches KillIndicatorUI style).
var _active: bool = false
var _kind: String = "" # "DEPLOYING" or "DISABLING"
var _progress: float = 0.0
var _half_reached: bool = false
var _prev_half_reached: bool = false
var _remaining_sec: float = -1.0
var _spin_angle: float = 0.0
var _half_flash_timer: float = 0.0
var _completion_timer: float = 0.0
var _completion_color: Color = Color(1.0, 0.72, 0.22)
var _completion_label: String = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -92
	offset_right = 92
	offset_top = 60
	offset_bottom = 244
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_state(active: bool, kind: String, progress: float, half_reached: bool = false, remaining_sec: float = -1.0) -> void:
	var was_active: bool = _active
	var prev_kind: String = _kind
	_active = active
	_kind = kind
	_progress = clampf(progress, 0.0, 1.0)
	_half_reached = half_reached
	_remaining_sec = remaining_sec

	if active and kind == "DISABLING" and half_reached and not _prev_half_reached and (not was_active or prev_kind == "DISABLING"):
		if _progress >= 0.49 and _progress < 0.62:
			_half_flash_timer = 0.85
	if not active:
		_prev_half_reached = half_reached
	else:
		_prev_half_reached = half_reached
	queue_redraw()

func trigger_half_checkpoint_flash() -> void:
	_half_flash_timer = 0.90
	queue_redraw()

func trigger_complete_burst(label_txt: String, col: Color) -> void:
	_completion_label = label_txt
	_completion_color = col
	_completion_timer = 0.70
	queue_redraw()

func _process(delta: float) -> void:
	var dirty: bool = false
	if _active:
		_spin_angle += delta * 2.8
		dirty = true
	if _half_flash_timer > 0.0:
		_half_flash_timer = maxf(0.0, _half_flash_timer - delta)
		dirty = true
	if _completion_timer > 0.0:
		_completion_timer = maxf(0.0, _completion_timer - delta)
		dirty = true
	if dirty:
		queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = 48.0

	# Brief completion shockwave circle even after bar hides
	if _completion_timer > 0.0:
		var ct: float = 1.0 - (_completion_timer / 0.70)
		var ce: float = 1.0 - pow(1.0 - ct, 2.5)
		var ca: float = pow(1.0 - ct, 1.3)
		draw_arc(center, radius + ce * 44.0, 0.0, TAU, 48, Color(_completion_color.r, _completion_color.g, _completion_color.b, ca * 0.90), 3.6)
		draw_arc(center, radius * 0.8 + ce * 24.0, 0.0, TAU, 40, Color(1.0, 1.0, 1.0, ca * 0.65), 1.8)
		if not _active:
			var font_c: Font = UITheme.get_font(UITheme.FontRole.DISPLAY, 2)
			if font_c != null:
				draw_string(font_c, Vector2(0.0, center.y + 5.0), _completion_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(_completion_color.r, _completion_color.g, _completion_color.b, ca))

	if not _active:
		return

	var is_defuse: bool = (_kind == "DISABLING" or _kind == "DEFUSING")
	var start_ang: float = -PI * 0.5 # 12 o'clock

	var base_col: Color = Color(0.24, 0.82, 1.0) if is_defuse else Color(1.0, 0.72, 0.22).lerp(Color(1.0, 0.32, 0.18), _progress)
	var half_col: Color = Color(0.18, 0.96, 0.72)
	var active_col: Color = half_col if (is_defuse and _half_reached) else base_col

	# Soft translucent dark backing disc
	draw_circle(center, radius + 12.0, Color(0.045, 0.062, 0.090, 0.78))
	draw_arc(center, radius + 12.0, 0.0, TAU, 48, Color(active_col.r, active_col.g, active_col.b, 0.35), 1.5)

	# 12 subtle radial clock ticks
	for i: int in range(12):
		var a: float = start_ang + float(i) * (TAU / 12.0)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		var inner_r: float = radius - 8.0 if (i % 3 == 0) else radius - 5.5
		draw_line(center + dir * inner_r, center + dir * (radius - 2.0), Color(0.85, 0.90, 0.96, 0.28), 1.5)

	# Background circular track
	draw_arc(center, radius, 0.0, TAU, 56, Color(0.20, 0.26, 0.34, 0.62), 6.5, true)

	# Counter-rotating inner segmented ring for crisp motion polish
	for s: int in range(3):
		var sa: float = -_spin_angle + float(s) * (TAU / 3.0)
		draw_arc(center, radius - 12.0, sa, sa + 1.05, 16, Color(active_col.r, active_col.g, active_col.b, 0.42), 2.0, true)

	# Locked 50% first half (when defusing with half-defuse checkpoint saved!)
	if is_defuse and _half_reached:
		draw_arc(center, radius, start_ang, start_ang + PI, 36, Color(half_col.r, half_col.g, half_col.b, 0.42), 11.0, true)
		draw_arc(center, radius, start_ang, start_ang + PI, 36, half_col, 6.5, true)

	# Active sweeping progress arc
	if _progress > 0.002:
		var end_ang: float = start_ang + TAU * _progress
		draw_arc(center, radius, start_ang, end_ang, 56, Color(active_col.r, active_col.g, active_col.b, 0.32), 12.0, true)
		draw_arc(center, radius, start_ang, end_ang, 56, active_col, 6.8, true)
		# Bright leading-edge glow spark dot
		var tip: Vector2 = center + Vector2(cos(end_ang), sin(end_ang)) * radius
		draw_circle(tip, 6.2, Color(active_col.r, active_col.g, active_col.b, 0.45))
		draw_circle(tip, 3.6, Color(1.0, 1.0, 1.0, 0.96))

	# Prominent 50% halfway checkpoint diamond at 6 o'clock (defuse only)
	if is_defuse:
		var notch_p: Vector2 = center + Vector2(0.0, radius)
		var ns: float = 6.5 if _half_reached else 5.2
		var npts: PackedVector2Array = PackedVector2Array([
			notch_p + Vector2(0.0, -ns),
			notch_p + Vector2(ns, 0.0),
			notch_p + Vector2(0.0, ns),
			notch_p + Vector2(-ns, 0.0),
		])
		draw_colored_polygon(npts, Color(0.05, 0.08, 0.12, 0.95))
		var inner_ns: float = ns - 1.8
		var inpts: PackedVector2Array = PackedVector2Array([
			notch_p + Vector2(0.0, -inner_ns),
			notch_p + Vector2(inner_ns, 0.0),
			notch_p + Vector2(0.0, inner_ns),
			notch_p + Vector2(-inner_ns, 0.0),
		])
		draw_colored_polygon(inpts, half_col if _half_reached else Color(1.0, 0.90, 0.56))

	# Shockwave burst ring on the instant 50% half-defuse checkpoint locks in!
	if _half_flash_timer > 0.0:
		var ht: float = 1.0 - (_half_flash_timer / 0.90)
		var he: float = 1.0 - pow(1.0 - ht, 2.5)
		var ha: float = pow(1.0 - ht, 1.4)
		draw_arc(center, radius + he * 36.0, 0.0, TAU, 48, Color(half_col.r, half_col.g, half_col.b, ha * 0.95), 3.4)

	# Center crisp text & remaining time
	var font_num: Font = UITheme.get_font(UITheme.FontRole.DISPLAY, 1)
	var font_ui: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 1)
	if font_num != null and font_ui != null:
		var pct_txt: String = "%d%%" % int(roundf(_progress * 100.0))
		var main_txt: String = "HALF SAVED" if (_half_flash_timer > 0.25 and is_defuse) else ("DEFUSING" if is_defuse else "PLANTING")
		var sub_txt: String = ("%.1fs" % maxf(0.0, _remaining_sec)) if _remaining_sec >= 0.0 else pct_txt
		draw_string(font_num, Vector2(0.0, center.y - 1.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, Color(1.0, 1.0, 1.0, 0.98))
		draw_string(font_ui, Vector2(0.0, center.y + 15.0), main_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color(active_col.r, active_col.g, active_col.b, 0.95))
		if is_defuse and _half_reached and _half_flash_timer <= 0.25:
			draw_string(font_ui, Vector2(0.0, center.y + radius + 24.0), "50% CHECKPOINT LOCKED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, half_col)
