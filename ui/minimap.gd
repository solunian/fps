class_name MinimapUI
extends Control

const BASE_SIZE: Vector2 = Vector2(194.0, 174.0)
const C_CARBON: Color = Color(0.043, 0.051, 0.063, 0.86)
const C_CHALK: Color = Color(0.941, 0.929, 0.902, 1.0)
const C_CORAL: Color = Color(1.0, 0.275, 0.333, 1.0)
const C_JADE: Color = Color(0.196, 0.831, 0.612, 1.0)
const C_AMBER: Color = Color(0.910, 0.722, 0.294, 1.0)
const C_RIM_DARK: Color = Color(0.03, 0.036, 0.045, 0.94)

var map_ref: MapBase = null
var local_pos: Vector3 = Vector3.ZERO
var local_yaw: float = 0.0
var local_team: int = GameEnums.Team.ATTACKERS
var teammates: Array[Dictionary] = []
var revealed_enemies: Array[Vector3] = []
var pings: Array[Vector3] = []
var objective_pos: Vector3 = Vector3.ZERO
var objective_visible: bool = false

var _current_scale: float = 1.0
var _rotate_mode: bool = false
var _redraw_accum: float = 0.0
var _last_drawn_pos: Vector3 = Vector3(99999.0, 0.0, 0.0)
var _last_drawn_yaw: float = 99999.0
var _last_drawn_mates: int = -1
var _last_drawn_enemies: int = -1
var _last_drawn_pings: int = -1
var _last_drawn_obj_vis: bool = false
var _last_drawn_obj_pos: Vector3 = Vector3.ZERO

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply_settings()

func apply_settings() -> void:
	var sz_v: Variant = SettingsManager.get("minimap_size")
	var sc: float = clampf(float(sz_v) if sz_v != null else 1.0, 0.8, 1.25)
	var rot_v: Variant = SettingsManager.get("minimap_rotate")
	var rot: bool = bool(rot_v) if rot_v != null else false
	var changed: bool = absf(sc - _current_scale) > 0.001 or rot != _rotate_mode
	_current_scale = sc
	_rotate_mode = rot
	var target_sz: Vector2 = (BASE_SIZE * sc).round()
	if size != target_sz or custom_minimum_size != target_sz:
		custom_minimum_size = target_sz
		size = target_sz
		changed = true
	if changed:
		queue_redraw()

func get_scaled_size() -> Vector2:
	return size

func set_map(m: MapBase) -> void:
	map_ref = m
	queue_redraw()

func update_data(p_pos: Vector3, p_yaw: float, p_team: int, mates: Array[Dictionary], enemies: Array[Vector3], obj_pos: Vector3, obj_vis: bool, active_pings: Array[Vector3] = []) -> void:
	var dirty: bool = (
		p_pos.distance_squared_to(_last_drawn_pos) > 0.04
		or absf(angle_difference(p_yaw, _last_drawn_yaw)) > 0.015
		or local_team != p_team
		or mates.size() != _last_drawn_mates
		or enemies.size() != _last_drawn_enemies
		or active_pings.size() != _last_drawn_pings
		or obj_vis != _last_drawn_obj_vis
		or obj_pos.distance_squared_to(_last_drawn_obj_pos) > 0.04
	)
	local_pos = p_pos
	local_yaw = p_yaw
	local_team = p_team
	teammates = mates
	revealed_enemies = enemies
	objective_pos = obj_pos
	objective_visible = obj_vis
	pings = active_pings
	_redraw_accum += get_process_delta_time()
	if _redraw_accum >= 0.05 or (dirty and _redraw_accum >= 0.033):
		_redraw_accum = 0.0
		_last_drawn_pos = p_pos
		_last_drawn_yaw = p_yaw
		_last_drawn_mates = mates.size()
		_last_drawn_enemies = enemies.size()
		_last_drawn_pings = active_pings.size()
		_last_drawn_obj_vis = obj_vis
		_last_drawn_obj_pos = obj_pos
		queue_redraw()

func _world_to_map(wx: float, wz: float) -> Vector2:
	var b: Rect2 = map_ref.world_bounds if map_ref != null else Rect2(-32, -28, 64, 56)
	var pad: float = 12.0 * _current_scale
	var uw: float = maxf(1.0, size.x - pad * 2.0)
	var uh: float = maxf(1.0, size.y - pad * 2.0)
	if _rotate_mode:
		# Uniform scale keeps walls orthogonal when rotated around player
		var ppm: float = minf(uw / maxf(1.0, b.size.x), uh / maxf(1.0, b.size.y)) * 1.18
		var d: Vector2 = Vector2(wx - local_pos.x, wz - local_pos.z) * ppm
		return size * 0.5 + d.rotated(local_yaw)
	var nx: float = (wx - b.position.x) / maxf(1.0, b.size.x)
	var nz: float = (wz - b.position.y) / maxf(1.0, b.size.y)
	return Vector2(pad + nx * uw, pad + nz * uh)

func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		_world_to_map(r.position.x, r.position.y),
		_world_to_map(r.position.x + r.size.x, r.position.y),
		_world_to_map(r.position.x + r.size.x, r.position.y + r.size.y),
		_world_to_map(r.position.x, r.position.y + r.size.y),
	])

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var center: Vector2 = size * 0.5
	var sc: float = _current_scale

	# Flat matte carbon architectural backdrop
	draw_rect(Rect2(Vector2.ZERO, size), C_CARBON, true)

	# Ultra-subtle architectural crosshairs (no distracting radar rings)
	var grid_col: Color = Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.055)
	draw_line(Vector2(center.x, 1.0), Vector2(center.x, h - 1.0), grid_col, 1.0)
	draw_line(Vector2(1.0, center.y), Vector2(w - 1.0, center.y), grid_col, 1.0)

	if map_ref != null:
		# Map geometry: crisp flat architectural fills
		for item: Dictionary in map_ref.minimap_rects:
			var r: Rect2 = item["rect"] as Rect2
			var col: Color = item["color"] as Color
			var fill_c: Color = Color(col.r, col.g, col.b, minf(1.0, col.a * 0.94))
			if _rotate_mode:
				draw_colored_polygon(_rect_poly(r), fill_c)
			else:
				var p: Vector2 = _world_to_map(r.position.x, r.position.y)
				var b: Rect2 = map_ref.world_bounds
				var pad: float = 12.0 * sc
				var sx: float = (w - pad * 2.0) / maxf(1.0, b.size.x)
				var sz: float = (h - pad * 2.0) / maxf(1.0, b.size.y)
				var rw: float = maxf(2.0, r.size.x * sx)
				var rh: float = maxf(2.0, r.size.y * sz)
				draw_rect(Rect2(p, Vector2(rw, rh)), fill_c, true)

		# Site zones: crisp flat rectangle + bare uppercase letter (no circular badge)
		var font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
		var site_fsize: int = maxi(10, int(roundf(12.0 * sc)))
		for site: Dictionary in map_ref.site_zones:
			var sp: Vector3 = site["pos"] as Vector3
			var ssz: Vector2 = site["size"] as Vector2
			var sr: Rect2 = Rect2(sp.x - ssz.x * 0.5, sp.z - ssz.y * 0.5, ssz.x, ssz.y)
			var s_fill: Color = Color(C_CORAL.r, C_CORAL.g, C_CORAL.b, 0.14)
			var s_line: Color = Color(C_CORAL.r, C_CORAL.g, C_CORAL.b, 0.62)
			if _rotate_mode:
				var poly: PackedVector2Array = _rect_poly(sr)
				draw_colored_polygon(poly, s_fill)
				poly.append(poly[0])
				draw_polyline(poly, s_line, 1.0, true)
			else:
				var b: Rect2 = map_ref.world_bounds
				var pad: float = 12.0 * sc
				var sx: float = (w - pad * 2.0) / maxf(1.0, b.size.x)
				var sz: float = (h - pad * 2.0) / maxf(1.0, b.size.y)
				var p: Vector2 = _world_to_map(sr.position.x, sr.position.y)
				var srect: Rect2 = Rect2(p, Vector2(ssz.x * sx, ssz.y * sz))
				draw_rect(srect, s_fill, true)
				draw_rect(srect, s_line, false, 1.0)
			if font != null:
				var cp: Vector2 = _world_to_map(sp.x, sp.z)
				var sname: String = str(site["name"])
				var tsz: Vector2 = font.get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, site_fsize)
				var tpos: Vector2 = cp + Vector2(-tsz.x * 0.5, tsz.y * 0.34)
				draw_string(font, tpos + Vector2(0.0, 1.0), sname, HORIZONTAL_ALIGNMENT_LEFT, -1, site_fsize, C_RIM_DARK)
				draw_string(font, tpos, sname, HORIZONTAL_ALIGNMENT_LEFT, -1, site_fsize, C_CHALK)

	# Objective marker (sharp geometric brass-amber diamond, no halo glow)
	if objective_visible:
		var op: Vector2 = _world_to_map(objective_pos.x, objective_pos.z)
		var d_out: float = 6.2 * sc
		var d_in: float = 4.5 * sc
		draw_colored_polygon(PackedVector2Array([
			op + Vector2(0, -d_out), op + Vector2(d_out * 0.9, 0), op + Vector2(0, d_out), op + Vector2(-d_out * 0.9, 0)
		]), C_RIM_DARK)
		draw_colored_polygon(PackedVector2Array([
			op + Vector2(0, -d_in), op + Vector2(d_in * 0.9, 0), op + Vector2(0, d_in), op + Vector2(-d_in * 0.9, 0)
		]), C_AMBER)

	# Revealed enemies (crisp dot with dark contrast rim)
	var enemy_col: Color = SettingsManager.get_enemy_highlight_color()
	for ep: Vector3 in revealed_enemies:
		var mp: Vector2 = _world_to_map(ep.x, ep.z)
		draw_circle(mp, 4.6 * sc, C_RIM_DARK)
		draw_circle(mp, 3.2 * sc, enemy_col)

	# Teammates (crisp mint-jade dot with dark contrast rim)
	for m: Dictionary in teammates:
		if not bool(m.get("alive", false)):
			continue
		var tp: Vector2 = _world_to_map((m["pos"] as Vector3).x, (m["pos"] as Vector3).z)
		draw_circle(tp, 4.4 * sc, C_RIM_DARK)
		draw_circle(tp, 3.0 * sc, C_JADE)

	# Tactical pings (sharp minimal diamond outline)
	for pg: Vector3 in pings:
		var pp: Vector2 = _world_to_map(pg.x, pg.z)
		var pr: float = 5.4 * sc
		var p_pts: PackedVector2Array = PackedVector2Array([
			pp + Vector2(0, -pr), pp + Vector2(pr, 0), pp + Vector2(0, pr), pp + Vector2(-pr, 0), pp + Vector2(0, -pr)
		])
		draw_polyline(p_pts, C_RIM_DARK, 2.4, true)
		draw_polyline(p_pts, C_CHALK, 1.2, true)
		draw_circle(pp, 1.6 * sc, C_JADE)

	# Local player soft chalk FOV cone + sharp chevron (faces UP when rotating)
	var lp: Vector2 = center if _rotate_mode else _world_to_map(local_pos.x, local_pos.z)
	var fwd: Vector2 = Vector2(0.0, -1.0) if _rotate_mode else Vector2(-sin(local_yaw), -cos(local_yaw)).normalized()
	var left: Vector2 = fwd.rotated(-0.50)
	var right: Vector2 = fwd.rotated(0.50)
	var cone_len: float = 22.0 * sc
	draw_polygon(
		PackedVector2Array([lp, lp + left * cone_len, lp + right * cone_len]),
		PackedColorArray([
			Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.20),
			Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.0),
			Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.0),
		])
	)
	var perp: Vector2 = Vector2(-fwd.y, fwd.x)
	var arrow_outline: PackedVector2Array = PackedVector2Array([
		lp + fwd * (7.8 * sc),
		lp - fwd * (4.6 * sc) + perp * (5.2 * sc),
		lp - fwd * (2.0 * sc),
		lp - fwd * (4.6 * sc) - perp * (5.2 * sc),
	])
	var arrow: PackedVector2Array = PackedVector2Array([
		lp + fwd * (6.4 * sc),
		lp - fwd * (3.7 * sc) + perp * (4.0 * sc),
		lp - fwd * (1.5 * sc),
		lp - fwd * (3.7 * sc) - perp * (4.0 * sc),
	])
	draw_colored_polygon(arrow_outline, C_RIM_DARK)
	draw_colored_polygon(arrow, C_CHALK)

	# Razor-sharp 1px hairline frame (no corner L-brackets, no split neon top stripe)
	draw_rect(Rect2(Vector2(0.5, 0.5), Vector2(w - 1.0, h - 1.0)), Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.22), false, 1.0)

	# Subtle minimal 'N' compass tick (no bulky bordered badge box)
	var n_font: Font = UITheme.get_font(UITheme.FontRole.UI_BOLD, 0)
	if n_font != null:
		var np: Vector2 = Vector2(center.x, 8.5)
		if _rotate_mode:
			var ndir: Vector2 = Vector2(0.0, -1.0).rotated(local_yaw)
			var hx: float = w * 0.5 - 9.0
			var hy: float = h * 0.5 - 9.0
			var tx: float = hx / maxf(0.0001, absf(ndir.x))
			var ty: float = hy / maxf(0.0001, absf(ndir.y))
			np = center + ndir * minf(tx, ty)
		var ns: Vector2 = n_font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
		draw_rect(Rect2(np.x - 5.0, np.y - 5.0, 10.0, 10.0), Color(C_CARBON.r, C_CARBON.g, C_CARBON.b, 0.85), true)
		draw_string(n_font, Vector2(np.x - ns.x * 0.5, np.y + 3.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(C_CHALK.r, C_CHALK.g, C_CHALK.b, 0.72))
