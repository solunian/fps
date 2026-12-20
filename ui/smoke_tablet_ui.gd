class_name SmokeTabletUI
extends Control

# Brimstone-style tactical sky-smoke placement tablet.
# Click up to N (max 3) locations on the top-down map, then press LAUNCH (or RMB/Enter)
# to call in orbital smoke domes at those exact world coordinates.

signal launch_requested(positions: Array[Vector3])
signal cancelled

const MAX_DEPLOY_RANGE: float = 34.0
const SMOKE_RADIUS_M: float = 4.2

class TabletMapCanvas extends Control:
	var owner_tablet: SmokeTabletUI = null
	var _hover_world: Vector2 = Vector2.ZERO
	var _has_hover: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		resized.connect(queue_redraw)

	func _world_to_map(wx: float, wz: float) -> Vector2:
		if owner_tablet == null or owner_tablet.map_ref == null:
			return size * 0.5
		var b: Rect2 = owner_tablet.map_ref.world_bounds
		var pad: float = 16.0
		var uw: float = maxf(10.0, size.x - pad * 2.0)
		var uh: float = maxf(10.0, size.y - pad * 2.0)
		var nx: float = (wx - b.position.x) / maxf(1.0, b.size.x)
		var nz: float = (wz - b.position.y) / maxf(1.0, b.size.y)
		return Vector2(pad + nx * uw, pad + nz * uh)

	func _map_to_world(mp: Vector2) -> Vector2:
		if owner_tablet == null or owner_tablet.map_ref == null:
			return Vector2.ZERO
		var b: Rect2 = owner_tablet.map_ref.world_bounds
		var pad: float = 16.0
		var uw: float = maxf(10.0, size.x - pad * 2.0)
		var uh: float = maxf(10.0, size.y - pad * 2.0)
		var nx: float = clampf((mp.x - pad) / uw, 0.0, 1.0)
		var nz: float = clampf((mp.y - pad) / uh, 0.0, 1.0)
		return Vector2(b.position.x + nx * b.size.x, b.position.y + nz * b.size.y)

	func _gui_input(event: InputEvent) -> void:
		if owner_tablet == null:
			return
		if event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			_hover_world = _map_to_world(mm.position)
			_has_hover = true
			queue_redraw()
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed:
				accept_event()
				if mb.button_index == MOUSE_BUTTON_LEFT:
					var wp: Vector2 = _map_to_world(mb.position)
					owner_tablet._add_marker(wp)
				elif mb.button_index == MOUSE_BUTTON_RIGHT:
					if not owner_tablet.pending_points.is_empty():
						owner_tablet.launch_now()
					else:
						owner_tablet.cancel_tablet()

	func _draw() -> void:
		# Deep slate translucent tactical map backing
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.032, 0.046, 0.068, 0.90), true)
		var grid_col: Color = Color(1.0, 0.62, 0.28, 0.075)
		for gx: int in range(1, 8):
			var x: float = size.x * float(gx) / 8.0
			draw_line(Vector2(x, 0), Vector2(x, size.y), grid_col, 1.0)
		for gy: int in range(1, 8):
			var y: float = size.y * float(gy) / 8.0
			draw_line(Vector2(0, y), Vector2(size.x, y), grid_col, 1.0)

		if owner_tablet != null and owner_tablet.map_ref != null:
			var b: Rect2 = owner_tablet.map_ref.world_bounds
			var pad: float = 16.0
			var sx: float = (size.x - pad * 2.0) / maxf(1.0, b.size.x)
			var sz: float = (size.y - pad * 2.0) / maxf(1.0, b.size.y)
			var avg_scale: float = (sx + sz) * 0.5

			# Walls with subtle dark grounding border for crisp blueprint legibility
			for item: Dictionary in owner_tablet.map_ref.minimap_rects:
				var r: Rect2 = item["rect"] as Rect2
				var p: Vector2 = _world_to_map(r.position.x, r.position.y)
				var rw: float = maxf(2.0, r.size.x * sx)
				var rh: float = maxf(2.0, r.size.y * sz)
				draw_rect(Rect2(p + Vector2(-0.5, -0.5), Vector2(rw + 1.0, rh + 1.0)), Color(0.015, 0.022, 0.034, 0.55), true)
				draw_rect(Rect2(p, Vector2(rw, rh)), Color(0.28, 0.35, 0.44, 0.90), true)

			# Sites with clean centered badges
			var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
			for site: Dictionary in owner_tablet.map_ref.site_zones:
				var sp: Vector3 = site["pos"] as Vector3
				var ssz: Vector2 = site["size"] as Vector2
				var p: Vector2 = _world_to_map(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5)
				draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(1.0, 0.38, 0.22, 0.16), true)
				draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(1.0, 0.50, 0.30, 0.72), false, 1.3)
				if font != null:
					var cp: Vector2 = _world_to_map(sp.x, sp.z)
					var sname: String = str(site["name"])
					var tsz: Vector2 = font.get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
					draw_circle(cp, 11.0, Color(0.04, 0.06, 0.09, 0.78))
					draw_arc(cp, 11.0, 0.0, TAU, 24, Color(1.0, 0.54, 0.32, 0.70), 1.2, true)
					draw_string(font, cp + Vector2(-tsz.x * 0.5, tsz.y * 0.34), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.58))

			# Valid deploy range ring around player (subtle glow + compass ticks)
			var pl_map: Vector2 = _world_to_map(owner_tablet.player_pos.x, owner_tablet.player_pos.z)
			var rng_px: float = SmokeTabletUI.MAX_DEPLOY_RANGE * avg_scale
			draw_arc(pl_map, rng_px, 0.0, TAU, 64, Color(1.0, 0.62, 0.22, 0.14), 5.0, true)
			draw_arc(pl_map, rng_px, 0.0, TAU, 64, Color(1.0, 0.64, 0.24, 0.56), 1.3, true)
			for ti: int in range(16):
				var ang: float = TAU * float(ti) / 16.0
				var dir: Vector2 = Vector2(cos(ang), sin(ang))
				var tlen: float = 6.0 if ti % 4 == 0 else 3.0
				draw_line(pl_map + dir * (rng_px - tlen), pl_map + dir * (rng_px + 2.0), Color(1.0, 0.72, 0.34, 0.48), 1.1, true)

			# Active smokes already in world
			var smoke_px: float = SmokeTabletUI.SMOKE_RADIUS_M * avg_scale
			for sp_pos: Vector3 in owner_tablet.active_smokes:
				var mp: Vector2 = _world_to_map(sp_pos.x, sp_pos.z)
				draw_circle(mp, smoke_px, Color(0.56, 0.62, 0.70, 0.38))
				draw_arc(mp, smoke_px, 0.0, TAU, 28, Color(0.84, 0.88, 0.94, 0.66), 1.2, true)
				draw_arc(mp, smoke_px * 0.56, 0.0, TAU, 20, Color(0.84, 0.88, 0.94, 0.28), 1.0, true)

			# Pending smoke markers (crisp layered amber-orange orbital rings)
			for i: int in range(owner_tablet.pending_points.size()):
				var wp: Vector2 = owner_tablet.pending_points[i]
				var mp: Vector2 = _world_to_map(wp.x, wp.y)
				draw_circle(mp, smoke_px, Color(1.0, 0.50, 0.14, 0.28))
				draw_arc(mp, smoke_px, 0.0, TAU, 32, Color(1.0, 0.64, 0.20, 0.95), 2.0, true)
				draw_arc(mp, smoke_px * 0.60, 0.0, TAU, 24, Color(1.0, 0.80, 0.42, 0.50), 1.1, true)
				draw_circle(mp, 9.0, Color(0.05, 0.07, 0.10, 0.86))
				draw_arc(mp, 9.0, 0.0, TAU, 20, Color(1.0, 0.72, 0.28, 0.92), 1.2, true)
				if font != null:
					var num_s: String = str(i + 1)
					var ns: Vector2 = font.get_string_size(num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
					draw_string(font, mp + Vector2(-ns.x * 0.5, ns.y * 0.34), num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.96, 0.88))

			# Hover reticle preview (with subtle clamp tether when out of range)
			if _has_hover and owner_tablet.pending_points.size() < owner_tablet.max_charges:
				var clamped: Vector2 = owner_tablet._clamp_to_range(_hover_world)
				var hp: Vector2 = _world_to_map(clamped.x, clamped.y)
				var raw_hp: Vector2 = _world_to_map(_hover_world.x, _hover_world.y)
				if raw_hp.distance_to(hp) > 3.0:
					draw_line(hp, raw_hp, Color(1.0, 0.48, 0.30, 0.38), 1.0, true)
					draw_circle(raw_hp, 2.2, Color(1.0, 0.48, 0.30, 0.52))
				draw_circle(hp, smoke_px, Color(1.0, 0.76, 0.34, 0.10))
				draw_arc(hp, smoke_px, 0.0, TAU, 28, Color(1.0, 0.78, 0.38, 0.74), 1.3, true)
				draw_line(hp + Vector2(-8, 0), hp + Vector2(-3, 0), Color(1.0, 0.88, 0.60, 0.90), 1.2)
				draw_line(hp + Vector2(3, 0), hp + Vector2(8, 0), Color(1.0, 0.88, 0.60, 0.90), 1.2)
				draw_line(hp + Vector2(0, -8), hp + Vector2(0, -3), Color(1.0, 0.88, 0.60, 0.90), 1.2)
				draw_line(hp + Vector2(0, 3), hp + Vector2(0, 8), Color(1.0, 0.88, 0.60, 0.90), 1.2)

			# Teammates (outlined mint-teal dots)
			for m: Dictionary in owner_tablet.teammates:
				if not bool(m.get("alive", false)):
					continue
				var mp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
				draw_circle(mp, 5.8, Color(0.02, 0.08, 0.08, 0.86))
				draw_circle(mp, 4.2, UITheme.ACCENT_TEAL)

			# Player vertex-faded FOV cone + outlined chevron
			var fwd: Vector2 = Vector2(-sin(owner_tablet.player_yaw), -cos(owner_tablet.player_yaw)).normalized()
			var left: Vector2 = fwd.rotated(-0.48)
			var right: Vector2 = fwd.rotated(0.48)
			draw_polygon(
				PackedVector2Array([pl_map, pl_map + left * 24.0, pl_map + right * 24.0]),
				PackedColorArray([
					Color(1.0, 0.86, 0.52, 0.28),
					Color(1.0, 0.86, 0.52, 0.0),
					Color(1.0, 0.86, 0.52, 0.0),
				])
			)
			var perp: Vector2 = Vector2(-fwd.y, fwd.x)
			draw_colored_polygon(PackedVector2Array([
				pl_map + fwd * 9.2,
				pl_map - fwd * 5.6 + perp * 6.0,
				pl_map - fwd * 2.4,
				pl_map - fwd * 5.6 - perp * 6.0,
			]), Color(0.03, 0.04, 0.06, 0.92))
			draw_colored_polygon(PackedVector2Array([
				pl_map + fwd * 7.8,
				pl_map - fwd * 4.6 + perp * 4.7,
				pl_map - fwd * 1.9,
				pl_map - fwd * 4.6 - perp * 4.7,
			]), Color(1.0, 0.97, 0.90))

		# Outer crisp border + corner L-brackets
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1.0, 1.0)), Color(1.0, 0.56, 0.20, 0.55), false, 1.0)
		var bl: float = 12.0
		var bc: Color = Color(1.0, 0.72, 0.34, 0.88)
		draw_line(Vector2(0.5, 0.5), Vector2(bl, 0.5), bc, 2.0)
		draw_line(Vector2(0.5, 0.5), Vector2(0.5, bl), bc, 2.0)
		draw_line(Vector2(size.x - 0.5, 0.5), Vector2(size.x - bl, 0.5), bc, 2.0)
		draw_line(Vector2(size.x - 0.5, 0.5), Vector2(size.x - 0.5, bl), bc, 2.0)
		draw_line(Vector2(0.5, size.y - 0.5), Vector2(bl, size.y - 0.5), bc, 2.0)
		draw_line(Vector2(0.5, size.y - 0.5), Vector2(0.5, size.y - bl), bc, 2.0)
		draw_line(Vector2(size.x - 0.5, size.y - 0.5), Vector2(size.x - bl, size.y - 0.5), bc, 2.0)
		draw_line(Vector2(size.x - 0.5, size.y - 0.5), Vector2(size.x - 0.5, size.y - bl), bc, 2.0)

var map_ref: MapBase = null
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var teammates: Array[Dictionary] = []
var active_smokes: Array[Vector3] = []
var pending_points: Array[Vector2] = []
var max_charges: int = 3

var _canvas: TabletMapCanvas
var _count_lbl: Label
var _charge_pips: Array[PanelContainer] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			accept_event()
			if not pending_points.is_empty():
				launch_now()
			else:
				cancel_tablet()

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.042, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 514)
	var ps: StyleBoxFlat = UITheme.glass_panel_style(Color(0.042, 0.058, 0.084, 0.90), Color(1.0, 0.56, 0.22, 0.65), 6, 1, 16, 14, 0.46, 14)
	ps.border_width_top = 3
	ps.border_color = Color(1.0, 0.56, 0.20, 0.90)
	panel.add_theme_stylebox_override("panel", ps)
	cc.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	# Header with pip indicators
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	var title_box: HBoxContainer = HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 8)
	var pip_bar: ColorRect = ColorRect.new()
	pip_bar.custom_minimum_size = Vector2(3, 14)
	pip_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pip_bar.color = Color(1.0, 0.62, 0.24, 0.95)
	title_box.add_child(pip_bar)
	var title: Label = UITheme.make_label("SKY SMOKE", 15, Color(1.0, 0.78, 0.42), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 2)
	title_box.add_child(title)
	var sub_title: Label = UITheme.make_label("ORBITAL TARGETING", 11, UITheme.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 2)
	sub_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_box.add_child(sub_title)
	hdr.add_child(title_box)

	var pip_row: HBoxContainer = HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 5)
	pip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_charge_pips.clear()
	for _i: int in range(3):
		var cp: PanelContainer = PanelContainer.new()
		cp.custom_minimum_size = Vector2(14, 7)
		cp.add_theme_stylebox_override("panel", UITheme.panel_style(Color(1.0, 0.60, 0.22, 0.16), Color(1.0, 0.66, 0.28, 0.45), 2, 1, 0, 0))
		pip_row.add_child(cp)
		_charge_pips.append(cp)
	hdr.add_child(pip_row)

	_count_lbl = UITheme.make_label("0 / 3 MARKED", 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	_count_lbl.custom_minimum_size = Vector2(92, 0)
	hdr.add_child(_count_lbl)
	vb.add_child(hdr)

	# Map canvas
	_canvas = TabletMapCanvas.new()
	_canvas.owner_tablet = self
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(548, 396)
	vb.add_child(_canvas)

	# Footer keycap hints (strictly LMB / RMB)
	var ftr: HBoxContainer = HBoxContainer.new()
	ftr.alignment = BoxContainer.ALIGNMENT_CENTER
	ftr.add_theme_constant_override("separation", 10)
	ftr.add_child(UITheme.make_keycap("LMB", false, Color(1.0, 0.68, 0.28), true, 10))
	ftr.add_child(UITheme.make_label("Mark Smoke", 12, Color(0.95, 0.88, 0.72), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM))
	var dot: Label = UITheme.make_label("•", 12, UITheme.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY)
	ftr.add_child(dot)
	ftr.add_child(UITheme.make_keycap("RMB", true, Color(1.0, 0.62, 0.22), true, 10))
	ftr.add_child(UITheme.make_label("Launch  (or Cancel if 0 marked)", 12, Color(0.95, 0.88, 0.72), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.BODY_MEDIUM))
	vb.add_child(ftr)

func open_tablet(p_map: MapBase, available_charges: int, p_pos: Vector3, p_yaw: float, p_mates: Array[Dictionary], p_smokes: Array[Vector3]) -> void:
	map_ref = p_map
	max_charges = clampi(available_charges, 0, 3)
	player_pos = p_pos
	player_yaw = p_yaw
	teammates = p_mates
	active_smokes = p_smokes
	pending_points.clear()
	visible = true
	_refresh_ui()
	AudioManager.play_2d("buy_open", -10.0, 1.15)

func update_live_state(p_pos: Vector3, p_yaw: float, p_mates: Array[Dictionary], p_smokes: Array[Vector3]) -> void:
	if not visible:
		return
	player_pos = p_pos
	player_yaw = p_yaw
	teammates = p_mates
	active_smokes = p_smokes
	if _canvas != null:
		_canvas.queue_redraw()

func close_tablet() -> void:
	if not visible:
		return
	visible = false
	pending_points.clear()

func _clamp_to_range(wp: Vector2) -> Vector2:
	var origin: Vector2 = Vector2(player_pos.x, player_pos.z)
	var delta: Vector2 = wp - origin
	if delta.length() > MAX_DEPLOY_RANGE:
		return origin + delta.normalized() * MAX_DEPLOY_RANGE
	return wp

func _add_marker(wp: Vector2) -> void:
	if pending_points.size() >= max_charges:
		return
	pending_points.append(_clamp_to_range(wp))
	AudioManager.play_2d("ui_click", -7.0, 1.0 + float(pending_points.size()) * 0.12)
	_refresh_ui()

func _refresh_ui() -> void:
	if _count_lbl != null:
		_count_lbl.text = "%d / %d MARKED" % [pending_points.size(), max_charges]
	for i: int in range(_charge_pips.size()):
		var cp: PanelContainer = _charge_pips[i]
		cp.visible = (i < max_charges)
		if i < pending_points.size():
			cp.add_theme_stylebox_override("panel", UITheme.panel_style(Color(1.0, 0.62, 0.22, 0.96), Color(1.0, 0.86, 0.56, 1.0), 2, 1, 0, 0))
		else:
			cp.add_theme_stylebox_override("panel", UITheme.panel_style(Color(1.0, 0.60, 0.22, 0.14), Color(1.0, 0.68, 0.30, 0.45), 2, 1, 0, 0))
	if _canvas != null:
		_canvas.queue_redraw()

func launch_now() -> void:
	if pending_points.is_empty():
		return
	var out: Array[Vector3] = []
	for wp: Vector2 in pending_points:
		out.append(Vector3(wp.x, player_pos.y, wp.y))
	visible = false
	pending_points.clear()
	launch_requested.emit(out)

func cancel_tablet() -> void:
	visible = false
	pending_points.clear()
	cancelled.emit()
