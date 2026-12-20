class_name TracerLine
extends Node3D

# Sleek, high-clarity camera-facing bullet tracer & sniper cordite smoke trail.
# Uses procedural ImageTextures + per-instance albedo_color.a (100% compatible with gl_compatibility;
# GeometryInstance3D.transparency is ignored by Godot's Compatibility renderer).
static var _quad_mesh: QuadMesh = null
static var _tracer_tex: ImageTexture = null
static var _smoke_tex: ImageTexture = null
static var _mat_cache: Dictionary = {}

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_assets()
	_get_tracer_mat(Color(1.0, 0.94, 0.68))
	_get_smoke_mat()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	prewarm()
	return [_get_tracer_mat(Color(1.0, 0.94, 0.68)), _get_smoke_mat()]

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
		var w: int = 48
		var h: int = 128
		var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y: int in range(h):
			# QuadMesh UV.y = 0 at +Y (bullet head), UV.y = 1 at -Y (tail)
			var v: float = float(y) / float(h - 1)
			# Crisp rounded spear tip + silky exponential tail taper (zero blocky edges)
			var len_a: float = 1.0
			if v < 0.055:
				len_a = smoothstep(0.0, 0.055, v)
			elif v > 0.16:
				len_a = pow(clampf(1.0 - (v - 0.16) / 0.84, 0.0, 1.0), 1.65)
			# Width tapers subtly from needle-bright head down to hairline tail
			var taper: float = lerpf(1.0, 0.36, smoothstep(0.08, 0.96, v))
			var tip_pinch: float = smoothstep(0.0, 0.045, v) if v < 0.045 else 1.0
			var half_span: float = maxf(0.08, taper * (0.45 + 0.55 * tip_pinch))
			for x: int in range(w):
				var u: float = float(x) / float(w - 1)
				var d: float = (absf(u - 0.5) * 2.0) / half_span
				if d >= 1.0:
					img.set_pixel(x, y, Color(1.0, 0.72, 0.24, 0.0))
					continue
				# Razor-hot white-gold core + tight warm amber halo
				var core: float = clampf(1.0 - smoothstep(0.0, 0.28, d), 0.0, 1.0)
				core = core * core
				var inner: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.1)
				var halo: float = pow(clampf(1.0 - d, 0.0, 1.0), 3.4) * 0.55
				var head_boost: float = 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.18, v))
				var a: float = clampf(maxf(core, maxf(inner * 0.72, halo)) * len_a, 0.0, 1.0)
				var r: float = 1.0
				var g: float = clampf(lerpf(0.66, 1.0, core * 0.85 + inner * 0.20) * head_boost, 0.0, 1.0)
				var b: float = clampf(lerpf(0.22, 0.96, core * 0.95) * (0.9 + 0.15 * head_boost), 0.0, 1.0)
				img.set_pixel(x, y, Color(r, g, b, a))
		_tracer_tex = ImageTexture.create_from_image(img)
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
				var side_fade: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.15)
				var puff: float = lerpf(0.68, 1.05, _value_noise(u * 4.5, v * 15.0 + 2.1))
				var dens: float = lerpf(1.0, 0.72, v)
				var a: float = clampf(side_fade * end_fade * puff * dens, 0.0, 1.0)
				var shade: float = lerpf(0.96, 0.85, v * 0.6 + d * 0.35)
				simg.set_pixel(x, y, Color(shade, shade * 1.01, clampf(shade * 1.03, 0.0, 1.0), a))
		_smoke_tex = ImageTexture.create_from_image(simg)

static func _get_tracer_mat(color: Color) -> StandardMaterial3D:
	var key: String = "t_%s" % color.to_html(false)
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	_ensure_assets()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 10
	mat.albedo_texture = _tracer_tex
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
	mat.albedo_color = Color(0.93, 0.94, 0.96, 0.42)
	_mat_cache[key] = mat
	return mat

var _start: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.FORWARD
var _total_dist: float = 0.0
var _head_dist: float = 0.0
var _tail_dist: float = 0.0
var _head_speed: float = 340.0
var _smoke_speed: float = 270.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _is_smoke: bool = false
var _age: float = 0.0
var _life: float = 0.18
var _fade_duration: float = 1.0
var _base_alpha: float = 0.42

static func spawn(parent: Node, start_pos: Vector3, end_pos: Vector3, color: Color = Color(1.0, 0.94, 0.68)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dist: float = start_pos.distance_to(end_pos)
	if dist < 0.7:
		return
	_ensure_assets()
	var node: TracerLine = TracerLine.new()
	parent.add_child(node)
	node._start = start_pos
	node._total_dist = dist
	node._dir = (end_pos - start_pos).normalized()
	# Start visibly extended from muzzle on frame 0 so even short-range taps read crisply
	node._head_dist = minf(dist, maxf(dist * 0.38, 4.4))
	node._tail_dist = 0.0
	node._age = 0.0
	node._life = clampf(0.14 + dist * 0.0014, 0.14, 0.21)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _get_tracer_mat(color).duplicate() as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.96)
	mi.material_override = mat
	node._mesh = mi
	node._mat = mat
	node.add_child(mi)
	node._update_billboard(node._tail_dist, node._head_dist, 1.0)

static func spawn_smoke_trail(parent: Node, start_pos: Vector3, end_pos: Vector3, fade_duration: float = 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dist: float = start_pos.distance_to(end_pos)
	if dist < 0.7:
		return
	_ensure_assets()
	var node: TracerLine = TracerLine.new()
	parent.add_child(node)
	node._is_smoke = true
	node._start = start_pos
	node._total_dist = dist
	node._dir = (end_pos - start_pos).normalized()
	node._fade_duration = maxf(0.1, fade_duration)
	node._base_alpha = 0.42
	node._age = 0.0
	node._head_dist = minf(dist, 3.2)
	node._tail_dist = 0.0

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _get_smoke_mat().duplicate() as StandardMaterial3D
	mat.albedo_color = Color(0.93, 0.94, 0.96, node._base_alpha)
	mi.material_override = mat
	node._mesh = mi
	node._mat = mat
	node.add_child(mi)
	node._update_billboard(0.0, node._head_dist, 0.85)

func _update_billboard(tail_d: float, head_d: float, width_mult: float, drift_up: float = 0.0) -> void:
	var seg_len: float = maxf(0.22, head_d - tail_d)
	var mid_pos: Vector3 = _start + _dir * ((head_d + tail_d) * 0.5) + Vector3.UP * drift_up
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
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
	# Tight distance-compensated width so streaks stay razor-clean without turning into thick ribbons
	var base_w: float = clampf(0.018 + cam_dist * 0.0034, 0.022, 0.145) if not _is_smoke else clampf(0.036 + cam_dist * 0.0038, 0.044, 0.185)
	var w: float = base_w * width_mult
	global_transform = Transform3D(Basis(axis_x * w, axis_y * seg_len, axis_z), mid_pos)

func _process(delta: float) -> void:
	_age += delta
	if _is_smoke:
		_head_dist = minf(_total_dist, _head_dist + _smoke_speed * delta)
		if _age >= _fade_duration:
			queue_free()
			return
		var t: float = clampf(_age / _fade_duration, 0.0, 1.0)
		var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
		var width_mult: float = lerpf(0.85, 2.75, ease_out)
		var drift_up: float = 0.18 * ease_out
		var fade_in: float = smoothstep(0.0, 0.05, t)
		var fade_out: float = pow(clampf(1.0 - t, 0.0, 1.0), 1.55)
		_update_billboard(0.0, _head_dist, width_mult, drift_up)
		if _mat != null:
			_mat.albedo_color.a = _base_alpha * fade_in * fade_out
		return

	if _age >= _life:
		queue_free()
		return
	_head_dist = minf(_total_dist, _head_dist + _head_speed * delta)
	var t_tr: float = clampf(_age / _life, 0.0, 1.0)
	# Crisp fast whip: brief full streak, then tail glides cleanly toward impact
	var tail_t: float = clampf((t_tr - 0.12) / 0.88, 0.0, 1.0)
	_tail_dist = _total_dist * pow(tail_t, 1.32) * 0.90
	var alpha: float = 0.96 if t_tr < 0.22 else 0.96 * pow(clampf(1.0 - (t_tr - 0.22) / 0.78, 0.0, 1.0), 1.45)
	var w_mult: float = lerpf(1.05, 0.42, t_tr)
	_update_billboard(_tail_dist, _head_dist, w_mult)
	if _mat != null:
		_mat.albedo_color.a = alpha
