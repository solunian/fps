class_name KillIndicatorUI
extends Control

var _timer: float = 0.0
var _max_time: float = 2.0
var _streak: int = 0
var _is_headshot: bool = false
var _victim_name: String = ""

func _ready() -> void:
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -130
	offset_right = 130
	offset_top = -230
	offset_bottom = -95
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func trigger_kill(streak: int, is_headshot: bool, victim_name: String = "") -> void:
	_streak = clampi(streak, 1, 5)
	_is_headshot = is_headshot
	_victim_name = victim_name
	_timer = _max_time
	queue_redraw()

func _process(delta: float) -> void:
	if _timer > 0.0:
		_timer = maxf(0.0, _timer - delta)
		queue_redraw()

func _draw() -> void:
	if _timer <= 0.0:
		return
	var elapsed: float = _max_time - _timer
	var alpha: float = clampf(_timer / 0.55, 0.0, 1.0)
	var pop: float = 1.0 + exp(-elapsed * 18.0) * 0.32
	var center: Vector2 = Vector2(size.x * 0.5, size.y * 0.55)

	# Color escalates by streak (clean Valorant-inspired crimson -> amber -> radiant gold)
	var main_col: Color = Color(0.95, 0.28, 0.32, alpha)
	if _streak == 2:
		main_col = Color(0.98, 0.48, 0.24, alpha)
	elif _streak == 3:
		main_col = Color(0.98, 0.72, 0.22, alpha)
	elif _streak >= 4:
		main_col = Color(1.0, 0.88, 0.32, alpha)

	# Expanding shockwave ring
	if elapsed < 0.42:
		var rt: float = elapsed / 0.42
		draw_arc(center, 26.0 + rt * 44.0, 0.0, TAU, 36, Color(main_col.r, main_col.g, main_col.b, (1.0 - rt) * 0.75), 2.5)

	# Outer emblem circle + dark disc
	var r: float = 28.0 * pop
	draw_circle(center, r + 3.0, Color(0.05, 0.06, 0.09, alpha * 0.82))
	draw_arc(center, r + 1.0, 0.0, TAU, 36, main_col, 2.8)

	# Headshot sharp crown rays
	if _is_headshot:
		for ang: float in [-PI * 0.5, -PI * 0.75, -PI * 0.25]:
			var p1: Vector2 = center + Vector2(cos(ang), sin(ang)) * (r + 5.0)
			var p2: Vector2 = center + Vector2(cos(ang), sin(ang)) * (r + 14.0)
			draw_line(p1, p2, Color(1.0, 0.94, 0.65, alpha), 2.4)

	# Crisp stylized X / skull emblem inside
	var d: float = 11.0 * pop
	draw_line(center + Vector2(-d, -d * 0.8), center + Vector2(d, d * 0.8), Color(1, 1, 1, alpha), 3.0)
	draw_line(center + Vector2(d, -d * 0.8), center + Vector2(-d, d * 0.8), Color(1, 1, 1, alpha), 3.0)
	draw_circle(center, 4.2 * pop, main_col)

	# Streak ticks along bottom arc (1..5 kills)
	var pip_gap: float = 14.0
	var start_x: float = center.x - float(_streak - 1) * pip_gap * 0.5
	var pip_y: float = center.y + r + 14.0
	for i: int in range(_streak):
		var px: float = start_x + float(i) * pip_gap
		var pts: PackedVector2Array = PackedVector2Array([
			Vector2(px, pip_y - 5.0), Vector2(px + 4.5, pip_y), Vector2(px, pip_y + 5.0), Vector2(px - 4.5, pip_y)
		])
		draw_colored_polygon(pts, main_col)

	# Kill text label ("KILL" / "2K" / "ACE")
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var lbl: String = "ACE!" if _streak >= 5 else ("HEADSHOT" if _is_headshot else ("%dK" % _streak if _streak > 1 else "ELIMINATED"))
		draw_string(font, Vector2(0, pip_y + 20.0), lbl, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(1.0, 0.96, 0.92, alpha))
