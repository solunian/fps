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
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.048, 0.068, 0.86), true)
		var grid_col: Color = Color(1.0, 0.56, 0.22, 0.09)
		for gx: int in range(1, 8):
			var x: float = size.x * float(gx) / 8.0
			draw_line(Vector2(x, 0), Vector2(x, size.y), grid_col, 1.0)
		for gy: int in range(1, 8):
			var y: float = size.y * float(gy) / 8.0
			draw_line(Vector2(0, y), Vector2(size.x, y), grid_col, 1.0)

		if owner_tablet == null or owner_tablet.map_ref == null:
			return
		var b: Rect2 = owner_tablet.map_ref.world_bounds
		var pad: float = 16.0
		var sx: float = (size.x - pad * 2.0) / maxf(1.0, b.size.x)
		var sz: float = (size.y - pad * 2.0) / maxf(1.0, b.size.y)
		var avg_scale: float = (sx + sz) * 0.5

		# Walls
		for item: Dictionary in owner_tablet.map_ref.minimap_rects:
			var r: Rect2 = item["rect"] as Rect2
			var p: Vector2 = _world_to_map(r.position.x, r.position.y)
			draw_rect(Rect2(p, Vector2(maxf(2.0, r.size.x * sx), maxf(2.0, r.size.y * sz))), Color(0.30, 0.36, 0.44, 0.88), true)

		# Sites
		var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
		for site: Dictionary in owner_tablet.map_ref.site_zones:
			var sp: Vector3 = site["pos"] as Vector3
			var ssz: Vector2 = site["size"] as Vector2
			var p: Vector2 = _world_to_map(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5)
			draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(1.0, 0.38, 0.22, 0.20), true)
			draw_rect(Rect2(p, Vector2(ssz.x * sx, ssz.y * sz)), Color(1.0, 0.48, 0.28, 0.72), false, 1.4)
			if font != null:
				draw_string(font, _world_to_map(sp.x, sp.z) + Vector2(-5, 5), str(site["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.84, 0.56))

		# Valid deploy range ring around player
		var pl_map: Vector2 = _world_to_map(owner_tablet.player_pos.x, owner_tablet.player_pos.z)
		var rng_px: float = SmokeTabletUI.MAX_DEPLOY_RANGE * avg_scale
		draw_arc(pl_map, rng_px, 0.0, TAU, 48, Color(1.0, 0.62, 0.22, 0.48), 1.5, true)

		# Active smokes already in world
		var smoke_px: float = SmokeTabletUI.SMOKE_RADIUS_M * avg_scale
		for sp_pos: Vector3 in owner_tablet.active_smokes:
			var mp: Vector2 = _world_to_map(sp_pos.x, sp_pos.z)
			draw_circle(mp, smoke_px, Color(0.55, 0.60, 0.68, 0.46))
			draw_arc(mp, smoke_px, 0.0, TAU, 24, Color(0.82, 0.86, 0.92, 0.70), 1.2, true)

		# Pending smoke markers (amber-orange!)
		for i: int in range(owner_tablet.pending_points.size()):
			var wp: Vector2 = owner_tablet.pending_points[i]
			var mp: Vector2 = _world_to_map(wp.x, wp.y)
			draw_circle(mp, smoke_px, Color(1.0, 0.50, 0.14, 0.34))
			draw_arc(mp, smoke_px, 0.0, TAU, 28, Color(1.0, 0.62, 0.18, 0.95), 2.2, true)
			draw_arc(mp, smoke_px * 0.45, 0.0, TAU, 16, Color(1.0, 0.82, 0.45, 0.75), 1.2, true)
			if font != null:
				draw_string(font, mp + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

		# Hover reticle preview
		if _has_hover and owner_tablet.pending_points.size() < owner_tablet.max_charges:
			var clamped: Vector2 = owner_tablet._clamp_to_range(_hover_world)
			var hp: Vector2 = _world_to_map(clamped.x, clamped.y)
			draw_arc(hp, smoke_px, 0.0, TAU, 24, Color(1.0, 0.78, 0.38, 0.65), 1.4, true)
			draw_line(hp + Vector2(-6, 0), hp + Vector2(6, 0), Color(1.0, 0.85, 0.55, 0.8), 1.2)
			draw_line(hp + Vector2(0, -6), hp + Vector2(0, 6), Color(1.0, 0.85, 0.55, 0.8), 1.2)

		# Teammates
		for m: Dictionary in owner_tablet.teammates:
			if not bool(m.get("alive", false)):
				continue
			var mp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
			draw_circle(mp, 4.5, Color(0.18, 0.92, 0.74))

		# Player chevron + FOV
		var fwd: Vector2 = Vector2(-sin(owner_tablet.player_yaw), -cos(owner_tablet.player_yaw)).normalized()
		var left: Vector2 = fwd.rotated(-0.48)
		var right: Vector2 = fwd.rotated(0.48)
		draw_colored_polygon(PackedVector2Array([pl_map, pl_map + left * 18.0, pl_map + right * 18.0]), Color(1.0, 0.85, 0.50, 0.22))
		var perp: Vector2 = Vector2(-fwd.y, fwd.x)
		draw_colored_polygon(PackedVector2Array([
			pl_map + fwd * 8.0,
			pl_map - fwd * 5.0 + perp * 5.0,
			pl_map - fwd * 2.0,
			pl_map - fwd * 5.0 - perp * 5.0,
		]), Color.WHITE)

		# Outer border
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.54, 0.18, 0.78), false, 1.8)

var map_ref: MapBase = null
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var teammates: Array[Dictionary] = []
var active_smokes: Array[Vector3] = []
var pending_points: Array[Vector2] = []
var max_charges: int = 3

var _canvas: TabletMapCanvas
var _count_lbl: Label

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
	dim.color = Color(0.02, 0.03, 0.05, 0.36)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 500)
	var ps: StyleBoxFlat = StyleBoxFlat.new()
	ps.bg_color = Color(0.045, 0.062, 0.088, 0.84)
	ps.border_color = Color(1.0, 0.52, 0.16, 0.82)
	ps.border_width_top = 3
	ps.border_width_bottom = 1
	ps.border_width_left = 1
	ps.border_width_right = 1
	ps.set_corner_radius_all(3)
	ps.content_margin_left = 14
	ps.content_margin_right = 14
	ps.content_margin_top = 12
	ps.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", ps)
	cc.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	# Header
	var hdr: HBoxContainer = HBoxContainer.new()
	var title: Label = UITheme.make_label("SKY SMOKE  —  ORBITAL TARGETING", 15, Color(1.0, 0.72, 0.34), HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 1)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	_count_lbl = UITheme.make_label("0 / 3 MARKED", 12, UITheme.TEXT_MAIN, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	hdr.add_child(_count_lbl)
	vb.add_child(hdr)

	# Map canvas
	_canvas = TabletMapCanvas.new()
	_canvas.owner_tablet = self
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(532, 392)
	vb.add_child(_canvas)

	# Footer key hint (strictly LMB / RMB)
	var ftr: HBoxContainer = HBoxContainer.new()
	ftr.alignment = BoxContainer.ALIGNMENT_CENTER
	var hint: Label = UITheme.make_label("LMB: Mark Smoke   •   RMB: Launch  (or Cancel if 0 marked)", 12, Color(1.0, 0.86, 0.58), HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.BODY_MEDIUM)
	ftr.add_child(hint)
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
