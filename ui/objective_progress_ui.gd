class_name ObjectiveProgressUI
extends Control

# Circular radial plant / defuse progress indicator with 50% half-defuse checkpoint lock,
# subtle counter-rotating inner arc, crisp leading spark, and restrained completion pulse.
const COL_HALF: Color = Color(0.18, 0.92, 0.74)
const COL_DEFUSE: Color = Color(0.26, 0.80, 0.98)
const COL_PLANT_START: Color = Color(1.0, 0.74, 0.24)
const COL_PLANT_END: Color = Color(1.0, 0.34, 0.22)
const COL_SHADOW: Color = Color(0.025, 0.040, 0.062)
const COL_BACKING: Color = Color(0.042, 0.058, 0.084)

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
	offset_left = -104
	offset_right = 104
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
			_half_flash_timer = 0.72
	_prev_half_reached = half_reached
	queue_redraw()

func trigger_half_checkpoint_flash() -> void:
	_half_flash_timer = 0.72
	queue_redraw()

func trigger_complete_burst(label_txt: String, col: Color) -> void:
	_completion_label = label_txt
	_completion_color = col
	_completion_timer = 0.60
	queue_redraw()

func _process(delta: float) -> void:
	var dirty: bool = false
	if _active:
		_spin_angle += delta * 1.9
		dirty = true
	if _half_flash_timer > 0.0:
		_half_flash_timer = maxf(0.0, _half_flash_timer - delta)
		dirty = true
	if _completion_timer > 0.0:
		_completion_timer = maxf(0.0, _completion_timer - delta)
		dirty = true
	if dirty:
		queue_redraw()

func _draw_rounded_arc(center: Vector2, radius: float, a0: float, a1: float, col: Color, width: float) -> void:
	if col.a <= 0.004 or absf(a1 - a0) <= 0.001:
		return
	var segs: int = maxi(12, int(absf(a1 - a0) * 20.0))
	draw_arc(center, radius, a0, a1, segs, col, width, true)
	var p0: Vector2 = center + Vector2(cos(a0), sin(a0)) * radius
	var p1: Vector2 = center + Vector2(cos(a1), sin(a1)) * radius
	draw_circle(p0, width * 0.5, col)
	draw_circle(p1, width * 0.5, col)

func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = 46.0

	# Clean restrained completion ring pulse even after main ring hides
	if _completion_timer > 0.0:
		var ct: float = 1.0 - (_completion_timer / 0.60)
		var ce: float = 1.0 - pow(1.0 - ct, 2.6)
		var ca: float = pow(1.0 - ct, 1.4)
		draw_arc(center, radius + ce * 28.0, 0.0, TAU, 56, Color(_completion_color.r, _completion_color.g, _completion_color.b, ca * 0.80), 2.6, true)
		draw_arc(center, radius * 0.84 + ce * 16.0, 0.0, TAU, 48, Color(0.96, 0.98, 0.99, ca * 0.42), 1.2, true)
		if not _active:
			var font_c: Font = UITheme.get_font(UITheme.FontRole.DISPLAY, 2)
			if font_c == null:
				font_c = ThemeDB.fallback_font
			if font_c != null:
				draw_string_outline(font_c, Vector2(0.0, center.y + 5.0), _completion_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 2, Color(COL_SHADOW.r, COL_SHADOW.g, COL_SHADOW.b, ca * 0.82))
				draw_string(font_c, Vector2(0.0, center.y + 5.0), _completion_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(_completion_color.r, _completion_color.g, _completion_color.b, ca))

	if not _active:
		return

	var is_defuse: bool = (_kind == "DISABLING" or _kind == "DEFUSING")
	var start_ang: float = -PI * 0.5

	var base_col: Color = COL_DEFUSE if is_defuse else COL_PLANT_START.lerp(COL_PLANT_END, _progress)
	var active_col: Color = COL_HALF if (is_defuse and _half_reached) else base_col

	# Clean translucent dark slate-navy backing disc + subtle outer rim
	draw_circle(center, radius + 12.5, Color(COL_SHADOW.r, COL_SHADOW.g, COL_SHADOW.b, 0.24))
	draw_circle(center, radius + 10.5, Color(COL_BACKING.r, COL_BACKING.g, COL_BACKING.b, 0.72))
	draw_arc(center, radius + 10.5, 0.0, TAU, 56, Color(active_col.r, active_col.g, active_col.b, 0.30), 1.1, true)
	draw_arc(center, radius - 9.0, 0.0, TAU, 48, Color(0.86, 0.90, 0.95, 0.08), 1.0, true)

	# 12 refined radial clock ticks (stronger cardinals, delicate minors)
	for i: int in range(12):
		var a: float = start_ang + float(i) * (TAU / 12.0)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		var is_cardinal: bool = (i % 3 == 0)
		var inner_r: float = radius - 8.5 if is_cardinal else radius - 6.0
		var tick_a: float = 0.40 if is_cardinal else 0.18
		draw_line(center + dir * inner_r, center + dir * (radius - 3.0), Color(0.90, 0.93, 0.96, tick_a), 1.4 if is_cardinal else 1.0, true)

	# Sleek circular track with subtle dark bevel groove
	draw_arc(center, radius, 0.0, TAU, 64, Color(COL_SHADOW.r, COL_SHADOW.g, COL_SHADOW.b, 0.48), 6.4, true)
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.22, 0.28, 0.36, 0.54), 4.6, true)

	# Calm counter-rotating inner precision arcs
	for s: int in range(3):
		var sa: float = -_spin_angle + float(s) * (TAU / 3.0)
		draw_arc(center, radius - 11.5, sa, sa + 0.92, 16, Color(active_col.r, active_col.g, active_col.b, 0.28), 1.4, true)

	# Locked 50% first half (defuse checkpoint saved)
	if is_defuse and _half_reached:
		_draw_rounded_arc(center, radius, start_ang, start_ang + PI, Color(COL_HALF.r, COL_HALF.g, COL_HALF.b, 0.20), 8.2)
		_draw_rounded_arc(center, radius, start_ang, start_ang + PI, COL_HALF, 4.8)

	# Crisp sweeping progress arc with tight hugging glow
	if _progress > 0.002:
		var end_ang: float = start_ang + TAU * _progress
		_draw_rounded_arc(center, radius, start_ang, end_ang, Color(active_col.r, active_col.g, active_col.b, 0.18), 8.8)
		_draw_rounded_arc(center, radius, start_ang, end_ang, active_col, 4.8)
		# Crisp leading-edge spark
		var tip: Vector2 = center + Vector2(cos(end_ang), sin(end_ang)) * radius
		draw_circle(tip, 4.8, Color(active_col.r, active_col.g, active_col.b, 0.36))
		draw_circle(tip, 2.5, Color(0.98, 0.99, 1.0, 0.96))

	# Clean 50% halfway checkpoint diamond at 6 o'clock (defuse only)
	if is_defuse:
		var notch_p: Vector2 = center + Vector2(0.0, radius)
		var ns: float = 5.8 if _half_reached else 4.8
		var npts: PackedVector2Array = PackedVector2Array([
			notch_p + Vector2(0.0, -ns),
			notch_p + Vector2(ns, 0.0),
			notch_p + Vector2(0.0, ns),
			notch_p + Vector2(-ns, 0.0),
		])
		draw_colored_polygon(npts, Color(COL_SHADOW.r, COL_SHADOW.g, COL_SHADOW.b, 0.94))
		var inner_ns: float = ns - 1.6
		var inpts: PackedVector2Array = PackedVector2Array([
			notch_p + Vector2(0.0, -inner_ns),
			notch_p + Vector2(inner_ns, 0.0),
			notch_p + Vector2(0.0, inner_ns),
			notch_p + Vector2(-inner_ns, 0.0),
		])
		draw_colored_polygon(inpts, COL_HALF if _half_reached else Color(0.98, 0.88, 0.56))

	# Tasteful pulse ring when 50% half-defuse checkpoint locks in
	if _half_flash_timer > 0.0:
		var ht: float = 1.0 - (_half_flash_timer / 0.72)
		var he: float = 1.0 - pow(1.0 - ht, 2.6)
		var ha: float = pow(1.0 - ht, 1.5)
		draw_arc(center, radius + he * 22.0, 0.0, TAU, 56, Color(COL_HALF.r, COL_HALF.g, COL_HALF.b, ha * 0.78), 2.2, true)

	# Center crisp countdown / status typography
	var font_num: Font = UITheme.get_font(UITheme.FontRole.DISPLAY, 1)
	var font_ui: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 1)
	if font_num == null:
		font_num = ThemeDB.fallback_font
	if font_ui == null:
		font_ui = ThemeDB.fallback_font
	if font_num != null and font_ui != null:
		var pct_txt: String = "%d%%" % int(roundf(_progress * 100.0))
		var main_txt: String = "HALF SAVED" if (_half_flash_timer > 0.22 and is_defuse) else ("DEFUSING" if is_defuse else "PLANTING")
		var sub_txt: String = ("%.1fs" % maxf(0.0, _remaining_sec)) if _remaining_sec >= 0.0 else pct_txt
		draw_string_outline(font_num, Vector2(0.0, center.y - 1.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, 2, Color(COL_SHADOW.r, COL_SHADOW.g, COL_SHADOW.b, 0.78))
		draw_string(font_num, Vector2(0.0, center.y - 1.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Color(0.97, 0.975, 0.98, 0.98))
		draw_string_outline(font_ui, Vector2(0.0, center.y + 14.0), main_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, 2, Color(COL_SHADOW.r, COL_SHADOW.g, COL_SHADOW.b, 0.74))
		draw_string(font_ui, Vector2(0.0, center.y + 14.0), main_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 10, Color(active_col.r, active_col.g, active_col.b, 0.95))

		if is_defuse and _half_reached and _half_flash_timer <= 0.22:
			var pill_w: float = 154.0
			var pill_h: float = 17.0
			var pill_rect: Rect2 = Rect2(center.x - pill_w * 0.5, center.y + radius + 11.0, pill_w, pill_h)
			draw_rect(pill_rect, Color(COL_BACKING.r, COL_BACKING.g, COL_BACKING.b, 0.78))
			draw_rect(pill_rect, Color(COL_HALF.r, COL_HALF.g, COL_HALF.b, 0.36), false, 1.0)
			draw_string(font_ui, Vector2(0.0, pill_rect.position.y + 12.0), "50% CHECKPOINT LOCKED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, COL_HALF)
