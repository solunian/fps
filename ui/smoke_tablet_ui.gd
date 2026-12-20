class_name SmokeTabletUI
extends Control

# Brimstone-style tactical sky-smoke placement tablet.
# Click up to N (max 3) locations on the top-down map, then press RMB
# to call in orbital smoke domes at those exact world coordinates.

signal launch_requested(positions: Array[Vector3])
signal cancelled

const MAX_DEPLOY_RANGE: float = 34.0
const SMOKE_RADIUS_M: float = 4.2

# Carbon & Chalk palette
const COL_DIM: Color = Color(0.016, 0.020, 0.026, 0.52)
const COL_PANEL: Color = Color(0.044, 0.052, 0.062, 0.94)
const COL_MAP_BG: Color = Color(0.032, 0.038, 0.046, 0.96)
const COL_GRID: Color = Color(0.561, 0.639, 0.722, 0.09)
const COL_WALL: Color = Color(0.185, 0.212, 0.248, 0.92)
const COL_WALL_EDGE: Color = Color(0.561, 0.639, 0.722, 0.28)
const COL_BORDER: Color = Color(0.941, 0.929, 0.902, 0.18)
const COL_IVORY: Color = Color(0.941, 0.929, 0.902)
const COL_MUTED: Color = Color(0.557, 0.588, 0.627)
const COL_DIM_TEXT: Color = Color(0.329, 0.361, 0.400)
const COL_STEEL: Color = Color(0.561, 0.639, 0.722)
const COL_CORAL: Color = Color(1.0, 0.275, 0.333)
const COL_JADE: Color = Color(0.196, 0.831, 0.612)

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
		var pad: float = 18.0
		var uw: float = maxf(10.0, size.x - pad * 2.0)
		var uh: float = maxf(10.0, size.y - pad * 2.0)
		var nx: float = (wx - b.position.x) / maxf(1.0, b.size.x)
		var nz: float = (wz - b.position.y) / maxf(1.0, b.size.y)
		return Vector2(pad + nx * uw, pad + nz * uh)

	func _map_to_world(mp: Vector2) -> Vector2:
		if owner_tablet == null or owner_tablet.map_ref == null:
			return Vector2.ZERO
		var b: Rect2 = owner_tablet.map_ref.world_bounds
		var pad: float = 18.0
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
		# Matte obsidian architectural blueprint backing
		draw_rect(Rect2(Vector2.ZERO, size), COL_MAP_BG, true)
		for gx: int in range(1, 8):
			var x: float = size.x * float(gx) / 8.0
			draw_line(Vector2(x, 0), Vector2(x, size.y), COL_GRID, 1.0)
		for gy: int in range(1, 8):
			var y: float = size.y * float(gy) / 8.0
			draw_line(Vector2(0, y), Vector2(size.x, y), COL_GRID, 1.0)

		if owner_tablet != null and owner_tablet.map_ref != null:
			var b: Rect2 = owner_tablet.map_ref.world_bounds
			var pad: float = 18.0
			var sx: float = (size.x - pad * 2.0) / maxf(1.0, b.size.x)
			var sz: float = (size.y - pad * 2.0) / maxf(1.0, b.size.y)
			var avg_scale: float = (sx + sz) * 0.5

			# Crisp architectural map walls
			for item: Dictionary in owner_tablet.map_ref.minimap_rects:
				var r: Rect2 = item["rect"] as Rect2
				var p: Vector2 = _world_to_map(r.position.x, r.position.y)
				var rw: float = maxf(2.0, r.size.x * sx)
				var rh: float = maxf(2.0, r.size.y * sz)
				draw_rect(Rect2(p, Vector2(rw, rh)), COL_WALL, true)
				draw_rect(Rect2(p, Vector2(rw, rh)), COL_WALL_EDGE, false, 1.0)

			# Sites with clean flat zone borders & unboxed site letters
			var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
			for site: Dictionary in owner_tablet.map_ref.site_zones:
				var sp: Vector3 = site["pos"] as Vector3
				var ssz: Vector2 = site["size"] as Vector2
				var p: Vector2 = _world_to_map(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5)
				var rect_sz: Vector2 = Vector2(ssz.x * sx, ssz.y * sz)
				draw_rect(Rect2(p, rect_sz), Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.09), true)
				draw_rect(Rect2(p, rect_sz), Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.48), false, 1.0)
				if font != null:
					var cp: Vector2 = _world_to_map(sp.x, sp.z)
					var sname: String = str(site["name"])
					var tsz: Vector2 = font.get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
					draw_string(font, cp + Vector2(-tsz.x * 0.5, tsz.y * 0.34), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.88))

			# Valid deploy range ring (crisp 1.2px chalk hairline + 4 cardinal ticks)
			var pl_map: Vector2 = _world_to_map(owner_tablet.player_pos.x, owner_tablet.player_pos.z)
			var rng_px: float = SmokeTabletUI.MAX_DEPLOY_RANGE * avg_scale
			draw_arc(pl_map, rng_px, 0.0, TAU, 72, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.36), 1.2, true)
			for ti: int in range(4):
				var ang: float = TAU * float(ti) / 4.0
				var dir: Vector2 = Vector2(cos(ang), sin(ang))
				draw_line(pl_map + dir * (rng_px - 5.0), pl_map + dir * (rng_px + 2.0), Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.56), 1.0, true)

			# Active smokes already in world
			var smoke_px: float = SmokeTabletUI.SMOKE_RADIUS_M * avg_scale
			for sp_pos: Vector3 in owner_tablet.active_smokes:
				var mp: Vector2 = _world_to_map(sp_pos.x, sp_pos.z)
				draw_circle(mp, smoke_px, Color(COL_STEEL.r, COL_STEEL.g, COL_STEEL.b, 0.24))
				draw_arc(mp, smoke_px, 0.0, TAU, 32, Color(COL_STEEL.r, COL_STEEL.g, COL_STEEL.b, 0.58), 1.0, true)

			# Pending smoke markers (crisp numbered placement rings)
			for i: int in range(owner_tablet.pending_points.size()):
				var wp: Vector2 = owner_tablet.pending_points[i]
				var mp: Vector2 = _world_to_map(wp.x, wp.y)
				draw_circle(mp, smoke_px, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.14))
				draw_arc(mp, smoke_px, 0.0, TAU, 36, Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.90), 1.5, true)
				draw_arc(mp, smoke_px * 0.62, 0.0, TAU, 24, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.30), 1.0, true)
				draw_circle(mp, 8.5, COL_MAP_BG)
				draw_arc(mp, 8.5, 0.0, TAU, 20, COL_CORAL, 1.2, true)
				if font != null:
					var num_s: String = str(i + 1)
					var ns: Vector2 = font.get_string_size(num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
					draw_string(font, mp + Vector2(-ns.x * 0.5, ns.y * 0.35), num_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, COL_IVORY)

			# Hover reticle preview (clean hairline + coral clamp tether when out of range)
			if _has_hover and owner_tablet.pending_points.size() < owner_tablet.max_charges:
				var clamped: Vector2 = owner_tablet._clamp_to_range(_hover_world)
				var hp: Vector2 = _world_to_map(clamped.x, clamped.y)
				var raw_hp: Vector2 = _world_to_map(_hover_world.x, _hover_world.y)
				if raw_hp.distance_to(hp) > 3.0:
					draw_line(hp, raw_hp, Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.45), 1.0, true)
					draw_circle(raw_hp, 2.0, Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.65))
				draw_circle(hp, smoke_px, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.06))
				draw_arc(hp, smoke_px, 0.0, TAU, 32, Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.62), 1.0, true)
				draw_line(hp + Vector2(-7, 0), hp + Vector2(-2.5, 0), COL_IVORY, 1.0)
				draw_line(hp + Vector2(2.5, 0), hp + Vector2(7, 0), COL_IVORY, 1.0)
				draw_line(hp + Vector2(0, -7), hp + Vector2(0, -2.5), COL_IVORY, 1.0)
				draw_line(hp + Vector2(0, 2.5), hp + Vector2(0, 7), COL_IVORY, 1.0)

			# Teammates (crisp mint-jade dots with dark contrast rim)
			for m: Dictionary in owner_tablet.teammates:
				if not bool(m.get("alive", false)):
					continue
				var mp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
				draw_circle(mp, 5.2, Color(0.02, 0.03, 0.04, 0.92))
				draw_circle(mp, 3.8, COL_JADE)

			# Player subtle FOV wedge + sharp chalk chevron
			var fwd: Vector2 = Vector2(-sin(owner_tablet.player_yaw), -cos(owner_tablet.player_yaw)).normalized()
			var left: Vector2 = fwd.rotated(-0.46)
			var right: Vector2 = fwd.rotated(0.46)
			draw_polygon(
				PackedVector2Array([pl_map, pl_map + left * 22.0, pl_map + right * 22.0]),
				PackedColorArray([
					Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.16),
					Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.0),
					Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.0),
				])
			)
			var perp: Vector2 = Vector2(-fwd.y, fwd.x)
			draw_colored_polygon(PackedVector2Array([
				pl_map + fwd * 8.6,
				pl_map - fwd * 5.2 + perp * 5.5,
				pl_map - fwd * 2.2,
				pl_map - fwd * 5.2 - perp * 5.5,
			]), Color(0.02, 0.03, 0.04, 0.94))
			draw_colored_polygon(PackedVector2Array([
				pl_map + fwd * 7.2,
				pl_map - fwd * 4.2 + perp * 4.3,
				pl_map - fwd * 1.7,
				pl_map - fwd * 4.2 - perp * 4.3,
			]), COL_IVORY)

		# Single razor 1px blueprint frame
		draw_rect(Rect2(Vector2(0.5, 0.5), size - Vector2(1.0, 1.0)), COL_BORDER, false, 1.0)

var map_ref: MapBase = null
var player_pos: Vector3 = Vector3.ZERO
var player_yaw: float = 0.0
var teammates: Array[Dictionary] = []
var active_smokes: Array[Vector3] = []
var pending_points: Array[Vector2] = []
var max_charges: int = 3

var _canvas: TabletMapCanvas
var _count_lbl: Label
var _charge_pips: Array[ColorRect] = []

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

func _panel_box(bg: Color, border_col: Color, top_w: int = 1, side_w: int = 1, pad_h: int = 16, pad_v: int = 14) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.border_width_top = top_w
	s.border_width_bottom = side_w
	s.border_width_left = side_w
	s.border_width_right = side_w
	s.set_corner_radius_all(0)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	return s

func _build_ui() -> void:
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = COL_DIM
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cc)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 506)
	var ps: StyleBoxFlat = _panel_box(COL_PANEL, COL_BORDER, 1, 1, 16, 14)
	ps.border_color = COL_BORDER
	panel.add_theme_stylebox_override("panel", ps)
	cc.add_child(panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	# Minimal coral top edge hairline inside panel header area
	var top_rule: ColorRect = ColorRect.new()
	top_rule.custom_minimum_size = Vector2(0, 2)
	top_rule.color = Color(COL_CORAL.r, COL_CORAL.g, COL_CORAL.b, 0.88)
	vb.add_child(top_rule)

	# Header: clean title + range spec + minimal charge pips & count
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)

	var title_box: HBoxContainer = HBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 10)
	var title: Label = UITheme.make_label("SKY SMOKE", 14, COL_IVORY, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.HEADING_BOLD, 2)
	title_box.add_child(title)
	var range_lbl: Label = UITheme.make_label("RANGE %dM" % int(MAX_DEPLOY_RANGE), 10, COL_MUTED, HORIZONTAL_ALIGNMENT_LEFT, UITheme.FontRole.UI_SEMI, 2)
	range_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_box.add_child(range_lbl)
	hdr.add_child(title_box)

	var pip_row: HBoxContainer = HBoxContainer.new()
	pip_row.add_theme_constant_override("separation", 4)
	pip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_charge_pips.clear()
	for _i: int in range(3):
		var cp: ColorRect = ColorRect.new()
		cp.custom_minimum_size = Vector2(16, 4)
		cp.color = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.18)
		pip_row.add_child(cp)
		_charge_pips.append(cp)
	hdr.add_child(pip_row)

	_count_lbl = UITheme.make_label("0 / 3", 11, COL_IVORY, HORIZONTAL_ALIGNMENT_RIGHT, UITheme.FontRole.UI_BOLD, 1)
	_count_lbl.custom_minimum_size = Vector2(44, 0)
	hdr.add_child(_count_lbl)
	vb.add_child(hdr)

	# Blueprint map canvas
	_canvas = TabletMapCanvas.new()
	_canvas.owner_tablet = self
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.custom_minimum_size = Vector2(548, 396)
	vb.add_child(_canvas)

	# Minimal flat footer hint (no keycap boxes)
	var ftr: HBoxContainer = HBoxContainer.new()
	ftr.alignment = BoxContainer.ALIGNMENT_CENTER
	var hint_lbl: Label = UITheme.make_label("LMB Place   ·   RMB Launch   ·   ESC Cancel", 10, COL_MUTED, HORIZONTAL_ALIGNMENT_CENTER, UITheme.FontRole.UI_SEMI, 1)
	ftr.add_child(hint_lbl)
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
		_count_lbl.text = "%d / %d" % [pending_points.size(), max_charges]
	for i: int in range(_charge_pips.size()):
		var cp: ColorRect = _charge_pips[i]
		cp.visible = (i < max_charges)
		if i < pending_points.size():
			cp.color = COL_CORAL
		else:
			cp.color = Color(COL_IVORY.r, COL_IVORY.g, COL_IVORY.b, 0.20)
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
