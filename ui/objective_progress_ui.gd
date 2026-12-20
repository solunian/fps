class_name ObjectiveProgressUI
extends Control

# Razor-sharp precision hairline radial plant / defuse progress ring.
# Carbon & Chalk edition: zero heavy drop shadows or neon bloom.
const COL_HALF: Color = Color(0.196, 0.831, 0.612)      # crisp mint-jade #32D49C
const COL_DEFUSE: Color = Color(0.56, 0.78, 0.90)      # restrained steel-ice
const COL_PLANT_START: Color = Color(0.910, 0.722, 0.294) # brass-amber #E8B84B
const COL_PLANT_END: Color = Color(1.0, 0.275, 0.333)  # signal coral-red #FF4655
const COL_CARBON: Color = Color(0.043, 0.051, 0.063)   # matte carbon #0B0D10
const COL_CHALK: Color = Color(0.941, 0.929, 0.902)    # warm chalk #F0EDE6

var _active: bool = false
var _kind: String = "" # "DEPLOYING" or "DISABLING"
var _progress: float = 0.0
var _half_reached: bool = false
var _prev_half_reached: bool = false
var _remaining_sec: float = -1.0
var _spin_angle: float = 0.0
var _half_flash_timer: float = 0.0
var _completion_timer: float = 0.0
var _completion_color: Color = COL_PLANT_START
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
			_half_flash_timer = 0.68
	_prev_half_reached = half_reached
	queue_redraw()

func trigger_half_checkpoint_flash() -> void:
	_half_flash_timer = 0.68
	queue_redraw()

func trigger_complete_burst(label_txt: String, col: Color) -> void:
	_completion_label = label_txt
	_completion_color = col
	_completion_timer = 0.55
	queue_redraw()

func _process(delta: float) -> void:
	var dirty: bool = false
	if _active:
		_spin_angle += delta * 1.6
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
	var radius: float = 44.0

	# Clean razor-thin completion pulse ring
	if _completion_timer > 0.0:
		var ct: float = 1.0 - (_completion_timer / 0.55)
		var ce: float = 1.0 - pow(1.0 - ct, 2.6)
		var ca: float = pow(1.0 - ct, 1.5)
		draw_arc(center, radius + ce * 24.0, 0.0, TAU, 64, Color(_completion_color.r, _completion_color.g, _completion_color.b, ca * 0.85), 1.6, true)
		if not _active:
			var font_c: Font = UITheme.get_font(UITheme.FontRole.DISPLAY, 2)
			if font_c == null:
				font_c = ThemeDB.fallback_font
			if font_c != null:
				draw_string_outline(font_c, Vector2(0.0, center.y + 5.0), _completion_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 2, Color(COL_CARBON.r, COL_CARBON.g, COL_CARBON.b, ca * 0.85))
				draw_string(font_c, Vector2(0.0, center.y + 5.0), _completion_label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(_completion_color.r, _completion_color.g, _completion_color.b, ca))

	if not _active:
		return

	var is_defuse: bool = (_kind == "DISABLING" or _kind == "DEFUSING")
	var start_ang: float = -PI * 0.5

	var base_col: Color = COL_DEFUSE if is_defuse else COL_PLANT_START.lerp(COL_PLANT_END, _progress)
	var active_col: Color = COL_HALF if (is_defuse and _half_reached) else base_col

	# Flat matte carbon backing disc + razor 1px hairline outer ring
	draw_circle(center, radius + 9.0, Color(COL_CARBON.r, COL_CARBON.g, COL_CARBON.b, 0.82))
	draw_arc(center, radius + 9.0, 0.0, TAU, 64, Color(COL_CHALK.r, COL_CHALK.g, COL_CHALK.b, 0.20), 1.0, true)

	# Minimal cardinal/minor precision ticks
	for i: int in range(12):
		var a: float = start_ang + float(i) * (TAU / 12.0)
		var dir: Vector2 = Vector2(cos(a), sin(a))
		var is_cardinal: bool = (i % 3 == 0)
		var inner_r: float = radius - 7.5 if is_cardinal else radius - 5.0
		var tick_a: float = 0.34 if is_cardinal else 0.14
		draw_line(center + dir * inner_r, center + dir * (radius - 2.5), Color(COL_CHALK.r, COL_CHALK.g, COL_CHALK.b, tick_a), 1.0, true)

	# Crisp thin circular track
	draw_arc(center, radius, 0.0, TAU, 64, Color(COL_CHALK.r, COL_CHALK.g, COL_CHALK.b, 0.16), 2.5, true)

	# Restrained hairline counter-rotating inner arc
	for s: int in range(3):
		var sa: float = -_spin_angle + float(s) * (TAU / 3.0)
		draw_arc(center, radius - 10.5, sa, sa + 0.82, 16, Color(active_col.r, active_col.g, active_col.b, 0.22), 1.0, true)

	# Locked 50% first half (defuse checkpoint saved)
	if is_defuse and _half_reached:
		draw_arc(center, radius, start_ang, start_ang + PI, 36, COL_HALF, 3.0, true)

	# Crisp sweeping precision progress arc + minimal leading tip dot
	if _progress > 0.002:
		var end_ang: float = start_ang + TAU * _progress
		var segs: int = maxi(16, int(absf(end_ang - start_ang) * 24.0))
		draw_arc(center, radius, start_ang, end_ang, segs, active_col, 3.0, true)
		var tip: Vector2 = center + Vector2(cos(end_ang), sin(end_ang)) * radius
		draw_circle(tip, 2.2, COL_CHALK)

	# Sharp 50% halfway checkpoint tick + diamond at 6 o'clock (defuse only)
	if is_defuse:
		var notch_p: Vector2 = center + Vector2(0.0, radius)
		draw_line(center + Vector2(0.0, radius - 7.0), center + Vector2(0.0, radius + 6.0), COL_HALF if _half_reached else Color(COL_CHALK.r, COL_CHALK.g, COL_CHALK.b, 0.72), 1.2)
		var ns: float = 4.2 if _half_reached else 3.4
		var npts: PackedVector2Array = PackedVector2Array([
			notch_p + Vector2(0.0, -ns),
			notch_p + Vector2(ns, 0.0),
			notch_p + Vector2(0.0, ns),
			notch_p + Vector2(-ns, 0.0),
		])
		draw_colored_polygon(npts, COL_CARBON)
		var ins: float = ns - 1.2
		draw_colored_polygon(PackedVector2Array([
			notch_p + Vector2(0.0, -ins),
			notch_p + Vector2(ins, 0.0),
			notch_p + Vector2(0.0, ins),
			notch_p + Vector2(-ins, 0.0),
		]), COL_HALF if _half_reached else COL_PLANT_START)

	# Clean pulse ring when 50% checkpoint locks in
	if _half_flash_timer > 0.0:
		var ht: float = 1.0 - (_half_flash_timer / 0.68)
		var he: float = 1.0 - pow(1.0 - ht, 2.6)
		var ha: float = pow(1.0 - ht, 1.5)
		draw_arc(center, radius + he * 20.0, 0.0, TAU, 56, Color(COL_HALF.r, COL_HALF.g, COL_HALF.b, ha * 0.78), 1.4, true)

	# Center crisp tabular countdown / status label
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
		draw_string(font_num, Vector2(0.0, center.y - 1.0), sub_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, COL_CHALK)
		draw_string(font_ui, Vector2(0.0, center.y + 13.0), main_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, active_col)

		if is_defuse and _half_reached and _half_flash_timer <= 0.22:
			var pill_w: float = 128.0
			var pill_h: float = 16.0
			var pill_rect: Rect2 = Rect2(center.x - pill_w * 0.5, center.y + radius + 12.0, pill_w, pill_h)
			draw_rect(pill_rect, Color(COL_CARBON.r, COL_CARBON.g, COL_CARBON.b, 0.88))
			draw_rect(pill_rect, Color(COL_HALF.r, COL_HALF.g, COL_HALF.b, 0.45), false, 1.0)
			draw_string(font_ui, Vector2(0.0, pill_rect.position.y + 11.5), "50% LOCKED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 9, COL_HALF)
