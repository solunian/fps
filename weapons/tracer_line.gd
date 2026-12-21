class_name TracerLine
extends Node3D

# Sleek, high-clarity camera-facing bullet tracer & sniper cordite smoke trail.
# Uses procedural ImageTextures + per-instance albedo_color.a (100% compatible with gl_compatibility;
# GeometryInstance3D.transparency is ignored by Godot's Compatibility renderer).
static var _quad_mesh: QuadMesh = null
static var _tracer_tex: ImageTexture = null
static var _op_tracer_tex: ImageTexture = null
static var _smoke_tex: ImageTexture = null
static var _mat_cache: Dictionary = {}

# Neutral HDR multipliers preserve exact texture hues while blazing through Filmic tonemapping
const DEFAULT_TRACER_COLOR: Color = Color(1.65, 1.65, 1.65)
const SILENCED_TRACER_COLOR: Color = Color(1.38, 1.38, 1.38)
const OP_TRACER_COLOR: Color = Color(1.85, 1.85, 1.85)

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_assets()
	_get_tracer_mat(DEFAULT_TRACER_COLOR, false)
	_get_tracer_mat(OP_TRACER_COLOR, true)
	_get_smoke_mat()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	prewarm()
	return [_get_tracer_mat(DEFAULT_TRACER_COLOR, false), _get_tracer_mat(OP_TRACER_COLOR, true), _get_smoke_mat()]

static func _hash2(ix: int, iy: int) -> float:
	var n: int = ix * 374761393 + iy * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7FFF) / 32767.0

static func _value_noise(x: float, y: float) -> float:
	var ix: int = floori(x)
	var iy: int = floori(y)
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash2(ix, iy)
	var b: float = _hash2(ix + 1, iy)
	var c: float = _hash2(ix, iy + 1)
	var d: float = _hash2(ix + 1, iy + 1)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy)

static func _ensure_assets() -> void:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.0, 1.0)
	if _tracer_tex == null:
		var w: int = 64
		var h: int = 128
		var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y: int in range(h):
			# QuadMesh UV.y = 0 at +Y (bullet head), UV.y = 1 at -Y (tail)
			var v: float = float(y) / float(h - 1)
			# Crisp rounded spear tip + long glowing streak before gentle tail fade
			var len_a: float = 1.0
			if v < 0.035:
				len_a = smoothstep(0.0, 0.035, v)
			elif v > 0.34:
				len_a = pow(clampf(1.0 - (v - 0.34) / 0.66, 0.0, 1.0), 1.30)
			# Slight taper from head to tail while keeping the full streak bold and legible
			var taper: float = lerpf(1.0, 0.68, smoothstep(0.12, 0.96, v))
			var tip_pinch: float = smoothstep(0.0, 0.035, v) if v < 0.035 else 1.0
			var half_span: float = maxf(0.28, taper * (0.64 + 0.36 * tip_pinch))
			for x: int in range(w):
				var u: float = float(x) / float(w - 1)
				var d: float = (absf(u - 0.5) * 2.0) / half_span
				if d >= 1.0:
					img.set_pixel(x, y, Color(1.0, 0.36, 0.0, 0.0))
					continue
				# Tight hot golden-yellow core inside a rich dark-yellow/amber-orange glow
				var core: float = clampf(1.0 - smoothstep(0.0, 0.28, d), 0.0, 1.0)
				var mid: float = clampf(1.0 - smoothstep(0.08, 0.64, d), 0.0, 1.0)
				var halo: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.85) * 0.82
				var a: float = clampf(maxf(core, maxf(mid * 0.94, halo)) * len_a, 0.0, 1.0)
				# Hue progression: deep orange edge -> rich dark yellow-orange body -> blazing gold core
				var r: float = 1.0
				var g: float = lerpf(0.36, 0.68, mid)
				g = lerpf(g, 0.90, core)
				var b: float = lerpf(0.0, 0.05, mid)
				b = lerpf(b, 0.22, core * core)
				img.set_pixel(x, y, Color(r, g, b, a))
		_tracer_tex = ImageTexture.create_from_image(img)
	if _op_tracer_tex == null:
		var ow: int = 64
		var oh: int = 128
		var oimg: Image = Image.create(ow, oh, false, Image.FORMAT_RGBA8)
		for y: int in range(oh):
			var v: float = float(y) / float(oh - 1)
			var len_a: float = 1.0
			if v < 0.03:
				len_a = smoothstep(0.0, 0.03, v)
			elif v > 0.42:
				len_a = pow(clampf(1.0 - (v - 0.42) / 0.58, 0.0, 1.0), 1.15)
			var taper: float = lerpf(1.0, 0.78, smoothstep(0.10, 0.96, v))
			var tip_pinch: float = smoothstep(0.0, 0.03, v) if v < 0.03 else 1.0
			var half_span: float = maxf(0.36, taper * (0.72 + 0.28 * tip_pinch))
			for x: int in range(ow):
				var u: float = float(x) / float(ow - 1)
				var d: float = (absf(u - 0.5) * 2.0) / half_span
				if d >= 1.0:
					oimg.set_pixel(x, y, Color(0.95, 0.04, 0.04, 0.0))
					continue
				# Valorant Operator beam: razor-hot yellow core blazing inside a fierce crimson-red halo
				var core: float = clampf(1.0 - smoothstep(0.0, 0.22, d), 0.0, 1.0)
				var inner: float = clampf(1.0 - smoothstep(0.06, 0.44, d), 0.0, 1.0)
				var red_glow: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.60) * 0.90
				var a: float = clampf(maxf(core, maxf(inner * 0.96, red_glow)) * len_a, 0.0, 1.0)
				var r: float = lerpf(0.96, 1.0, inner)
				var g: float = lerpf(0.04, 0.28, inner)
				g = lerpf(g, 0.88, core * core)
				var b: float = lerpf(0.03, 0.02, inner)
				b = lerpf(b, 0.16, core * core)
				oimg.set_pixel(x, y, Color(r, g, b, a))
		_op_tracer_tex = ImageTexture.create_from_image(oimg)
	if _smoke_tex == null:
		var sw: int = 48
		var sh: int = 128
		var simg: Image = Image.create(sw, sh, false, Image.FORMAT_RGBA8)
		for y: int in range(sh):
			var v: float = float(y) / float(sh - 1)
			var end_fade: float = smoothstep(0.0, 0.09, v) * smoothstep(1.0, 0.68, v)
			# Subtle airy ripple so sniper vapor reads natural instead of a flat ribbon
			var wisp_shift: float = (_value_noise(v * 7.5, 1.3) - 0.5) * 0.18
			var wisp_swell: float = lerpf(0.76, 1.08, _value_noise(v * 11.0, 4.7))
			for x: int in range(sw):
				var u: float = float(x) / float(sw - 1)
				var d: float = absf(u - 0.5 - wisp_shift * (0.4 + 0.6 * v)) * 2.0 / wisp_swell
				if d >= 1.0:
					simg.set_pixel(x, y, Color(0.92, 0.93, 0.96, 0.0))
					continue
				var side_fade: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.65)
				var puff: float = lerpf(0.78, 1.12, _value_noise(u * 4.5, v * 15.0 + 2.1))
				var dens: float = lerpf(1.0, 0.82, v)
				var a: float = clampf(side_fade * end_fade * puff * dens, 0.0, 1.0)
				var shade: float = lerpf(0.99, 0.90, v * 0.5 + d * 0.30)
				simg.set_pixel(x, y, Color(shade, shade * 1.005, clampf(shade * 1.02, 0.0, 1.0), a))
		_smoke_tex = ImageTexture.create_from_image(simg)

static func _get_tracer_mat(color: Color, is_op: bool = false) -> StandardMaterial3D:
	var key: String = "op_tracer" if is_op else "std_tracer"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	_ensure_assets()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 11 if is_op else 10
	mat.albedo_texture = _op_tracer_tex if is_op else _tracer_tex
	mat.albedo_color = Color(color.r, color.g, color.b, 1.0)
	_mat_cache[key] = mat
	return mat

static func _get_smoke_mat() -> StandardMaterial3D:
	var key: String = "smoke_trail"
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	_ensure_assets()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 8
	mat.albedo_texture = _smoke_tex
	mat.albedo_color = Color(1.06, 1.07, 1.10, 0.68)
	_mat_cache[key] = mat
	return mat

var _start: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.FORWARD
var _total_dist: float = 0.0
var _head_dist: float = 0.0
var _tail_dist: float = 0.0
var _head_speed: float = 260.0
var _smoke_speed: float = 340.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _is_smoke: bool = false
var _is_op: bool = false
var _age: float = 0.0
var _life: float = 0.34
var _fade_duration: float = 2.0
var _base_alpha: float = 0.68

static var _tracer_pool: Array[TracerLine] = []
static var _smoke_pool: Array[TracerLine] = []
const MAX_TRACER_POOL: int = 40
const MAX_SMOKE_POOL: int = 12

static func clear_pools() -> void:
	_tracer_pool.clear()
	_smoke_pool.clear()

static func _acquire_pooled(parent: Node, is_smoke: bool, color: Color, is_op: bool) -> TracerLine:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var pool: Array[TracerLine] = _smoke_pool if is_smoke else _tracer_pool
	while not pool.is_empty():
		var cand_v: Variant = pool.pop_back()
		if not is_instance_valid(cand_v):
			continue
		var cand: TracerLine = cand_v as TracerLine
		if cand == null or not cand.is_inside_tree():
			continue
		if cand.get_parent() != parent:
			cand.queue_free()
			continue
		if cand._is_op == is_op and cand._is_smoke == is_smoke:
			cand.visible = true
			cand.set_process(true)
			if cand._mat != null:
				cand._mat.albedo_color = Color(1.06, 1.07, 1.10, 0.68) if is_smoke else Color(color.r, color.g, color.b, 1.0)
			return cand
		cand.queue_free()
	var node: TracerLine = TracerLine.new()
	node._is_smoke = is_smoke
	node._is_op = is_op
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var base_mat: StandardMaterial3D = _get_smoke_mat() if is_smoke else _get_tracer_mat(color, is_op)
	var mat: StandardMaterial3D = base_mat.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(1.06, 1.07, 1.10, 0.68) if is_smoke else Color(color.r, color.g, color.b, 1.0)
	mi.material_override = mat
	node._mesh = mi
	node._mat = mat
	node.add_child(mi)
	parent.add_child(node)
	return node

func _recycle() -> void:
	visible = false
	set_process(false)
	var pool: Array[TracerLine] = _smoke_pool if _is_smoke else _tracer_pool
	var cap: int = MAX_SMOKE_POOL if _is_smoke else MAX_TRACER_POOL
	if pool.size() < cap and is_inside_tree():
		pool.append(self)
	else:
		queue_free()

static func spawn(parent: Node, start_pos: Vector3, end_pos: Vector3, color: Color = DEFAULT_TRACER_COLOR, is_op: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var dist: float = start_pos.distance_to(end_pos)
	if dist < 0.7:
		return
	_ensure_assets()
	var node: TracerLine = _acquire_pooled(parent, false, color, is_op)
	if node == null:
		return
	node._start = start_pos
	node._total_dist = dist
	node._dir = (end_pos - start_pos).normalized()
	# Operator blasts the whole lane instantly; normal guns extend boldly from muzzle on frame 0
	node._head_dist = dist if is_op else minf(dist, maxf(dist * 0.58, 7.5))
	node._tail_dist = 0.0
	node._age = 0.0
	node._life = clampf(0.48 + dist * 0.0040, 0.48, 0.74) if is_op else clampf(0.32 + dist * 0.0030, 0.32, 0.48)
	node._update_billboard(node._tail_dist, node._head_dist, 1.48 if is_op else 1.24)

static func spawn_smoke_trail(parent: Node, start_pos: Vector3, end_pos: Vector3, fade_duration: float = 2.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var dist: float = start_pos.distance_to(end_pos)
	if dist < 0.7:
		return
	_ensure_assets()
	var node: TracerLine = _acquire_pooled(parent, true, DEFAULT_TRACER_COLOR, false)
	if node == null:
		return
	node._start = start_pos
	node._total_dist = dist
	node._dir = (end_pos - start_pos).normalized()
	node._fade_duration = maxf(0.1, fade_duration)
	node._base_alpha = 0.68
	node._age = 0.0
	node._head_dist = minf(dist, 6.0)
	node._tail_dist = 0.0
	node._update_billboard(0.0, node._head_dist, 1.0)

func _update_billboard(tail_d: float, head_d: float, width_mult: float, drift_up: float = 0.0) -> void:
	var seg_len: float = maxf(0.22, head_d - tail_d)
	var mid_pos: Vector3 = _start + _dir * ((head_d + tail_d) * 0.5) + Vector3.UP * drift_up
	var vp: Viewport = get_viewport() if is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var to_cam: Vector3 = (cam.global_position - mid_pos) if cam != null else Vector3.BACK
	var cam_dist: float = to_cam.length()
	if cam_dist < 0.001:
		to_cam = Vector3.BACK
	else:
		to_cam /= cam_dist
	var side: Vector3 = _dir.cross(to_cam)
	if side.length_squared() < 0.0001:
		side = _dir.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = _dir.cross(Vector3.RIGHT)
	var axis_x: Vector3 = side.normalized()
	var axis_y: Vector3 = _dir
	var axis_z: Vector3 = axis_x.cross(axis_y).normalized()
	# Distance-compensated width so orange-gold streaks and red Operator beams read boldly across any lane
	var base_w: float
	if _is_smoke:
		base_w = clampf(0.056 + cam_dist * 0.0058, 0.068, 0.29)
	elif _is_op:
		base_w = clampf(0.066 + cam_dist * 0.0105, 0.080, 0.46)
	else:
		base_w = clampf(0.044 + cam_dist * 0.0068, 0.052, 0.30)
	var w: float = base_w * width_mult
	global_transform = Transform3D(Basis(axis_x * w, axis_y * seg_len, axis_z), mid_pos)

func _process(delta: float) -> void:
	_age += delta
	if _is_smoke:
		_head_dist = minf(_total_dist, _head_dist + _smoke_speed * delta)
		if _age >= _fade_duration:
			_recycle()
			return
		var t: float = clampf(_age / _fade_duration, 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var width_mult: float = lerpf(1.0, 3.25, ease_out)
		var drift_up: float = 0.28 * ease_out
		var fade_in: float = smoothstep(0.0, 0.03, t)
		var fade_out: float = pow(clampf(1.0 - t, 0.0, 1.0), 1.35)
		_update_billboard(0.0, _head_dist, width_mult, drift_up)
		if _mat != null:
			_mat.albedo_color.a = _base_alpha * fade_in * fade_out
		return

	if _age >= _life:
		_recycle()
		return
	_head_dist = minf(_total_dist, _head_dist + _head_speed * delta)
	var t_tr: float = clampf(_age / _life, 0.0, 1.0)
	if _is_op:
		# Operator laser holds full beam across the lane before snapping cleanly away
		var op_tail_t: float = clampf((t_tr - 0.38) / 0.62, 0.0, 1.0)
		_tail_dist = _total_dist * pow(op_tail_t, 1.45) * 0.72
		var op_alpha: float = 1.0 if t_tr < 0.45 else pow(clampf(1.0 - (t_tr - 0.45) / 0.55, 0.0, 1.0), 1.25)
		var op_w: float = lerpf(1.48, 0.72, t_tr)
		_update_billboard(_tail_dist, _head_dist, op_w)
		if _mat != null:
			_mat.albedo_color.a = op_alpha
		return
	# Punchy lingering dark-yellow/orange streak: holds bright and full, then whips cleanly toward impact
	var tail_t: float = clampf((t_tr - 0.28) / 0.72, 0.0, 1.0)
	_tail_dist = _total_dist * pow(tail_t, 1.38) * 0.88
	var alpha: float = 1.0 if t_tr < 0.42 else pow(clampf(1.0 - (t_tr - 0.42) / 0.58, 0.0, 1.0), 1.22)
	var w_mult: float = lerpf(1.24, 0.68, t_tr)
	_update_billboard(_tail_dist, _head_dist, w_mult)
	if _mat != null:
		_mat.albedo_color.a = alpha
