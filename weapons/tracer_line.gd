class_name TracerLine
extends Node3D

# High-visibility Valorant-style camera-facing glowing bullet tracer & sniper smoke trail.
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
	_get_tracer_mat(Color(1.0, 0.95, 0.62))
	_get_smoke_mat()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	prewarm()
	return [_get_tracer_mat(Color(1.0, 0.95, 0.62)), _get_smoke_mat()]

static func _ensure_assets() -> void:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(1.0, 1.0)
	if _tracer_tex == null:
		var w: int = 32
		var h: int = 64
		var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y: int in range(h):
			# QuadMesh UV.y = 0 at +Y (bullet head), UV.y = 1 at -Y (tail)
			var v: float = float(y) / float(h - 1)
			var len_a: float = 1.0
			if v < 0.08:
				len_a = smoothstep(0.0, 0.08, v)
			elif v > 0.30:
				len_a = pow(clampf(1.0 - (v - 0.30) / 0.70, 0.0, 1.0), 1.35)
			for x: int in range(w):
				var u: float = float(x) / float(w - 1)
				var d: float = absf(u - 0.5) * 2.0
				# Bright white-yellow core fading into a warm orange-gold outer glow
				var core: float = clampf(1.0 - smoothstep(0.0, 0.34, d), 0.0, 1.0)
				var halo: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
				var a: float = clampf(maxf(core, halo * 0.85) * len_a, 0.0, 1.0)
				var r: float = 1.0
				var g: float = lerpf(0.68, 1.0, core)
				var b: float = lerpf(0.18, 0.88, core * core)
				img.set_pixel(x, y, Color(r, g, b, a))
		_tracer_tex = ImageTexture.create_from_image(img)
	if _smoke_tex == null:
		var sw: int = 32
		var sh: int = 32
		var simg: Image = Image.create(sw, sh, false, Image.FORMAT_RGBA8)
		for y: int in range(sh):
			var v: float = float(y) / float(sh - 1)
			var end_fade: float = smoothstep(0.0, 0.10, v) * smoothstep(1.0, 0.78, v)
			for x: int in range(sw):
				var u: float = float(x) / float(sw - 1)
				var d: float = absf(u - 0.5) * 2.0
				var side_fade: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.6)
				var a: float = clampf(side_fade * end_fade, 0.0, 1.0)
				simg.set_pixel(x, y, Color(0.90, 0.92, 0.95, a))
		_smoke_tex = ImageTexture.create_from_image(simg)

static func _get_tracer_mat(color: Color) -> StandardMaterial3D:
	var key: String = "t_%s" % color.to_html(false)
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	_ensure_assets()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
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
	mat.albedo_color = Color(0.92, 0.94, 0.97, 0.50)
	_mat_cache[key] = mat
	return mat

var _start: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.FORWARD
var _total_dist: float = 0.0
var _head_dist: float = 0.0
var _tail_dist: float = 0.0
var _head_speed: float = 240.0
var _smoke_speed: float = 190.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _is_smoke: bool = false
var _age: float = 0.0
var _life: float = 0.24
var _fade_duration: float = 1.0
var _base_alpha: float = 0.50

static func spawn(parent: Node, start_pos: Vector3, end_pos: Vector3, color: Color = Color(1.0, 0.95, 0.62)) -> void:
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
	# Start visibly extended from muzzle on frame 0 so even short-range taps read immediately
	node._head_dist = minf(dist, maxf(dist * 0.40, 5.0))
	node._tail_dist = 0.0
	node._age = 0.0
	node._life = 0.24

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _get_tracer_mat(color).duplicate() as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 1.0)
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
	node._base_alpha = 0.50
	node._age = 0.0
	node._head_dist = minf(dist, 2.5)
	node._tail_dist = 0.0

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.layers = 1
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: StandardMaterial3D = _get_smoke_mat().duplicate() as StandardMaterial3D
	mat.albedo_color = Color(0.92, 0.94, 0.97, node._base_alpha)
	mi.material_override = mat
	node._mesh = mi
	node._mat = mat
	node.add_child(mi)
	node._update_billboard(0.0, node._head_dist, 1.0)

func _update_billboard(tail_d: float, head_d: float, width_mult: float) -> void:
	var seg_len: float = maxf(0.25, head_d - tail_d)
	var mid_pos: Vector3 = _start + _dir * ((head_d + tail_d) * 0.5)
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
	# Distance-compensated width so the streak stays crisp (~3-5 px) even at long range or end-on angles
	var base_w: float = clampf(0.032 + cam_dist * 0.0055, 0.038, 0.26) if not _is_smoke else clampf(0.060 + cam_dist * 0.006, 0.070, 0.32)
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
		var width_mult: float = lerpf(0.85, 2.5, t)
		_update_billboard(0.0, _head_dist, width_mult)
		if _mat != null:
			_mat.albedo_color.a = _base_alpha * (1.0 - t)
		return

	if _age >= _life:
		queue_free()
		return
	_head_dist = minf(_total_dist, _head_dist + _head_speed * delta)
	var t_tr: float = clampf(_age / _life, 0.0, 1.0)
	# Keep full streak briefly, then glide the tail toward impact while fading out smoothly
	var tail_t: float = clampf((t_tr - 0.18) / 0.82, 0.0, 1.0)
	_tail_dist = _total_dist * pow(tail_t, 1.45) * 0.88
	var alpha: float = 1.0 if t_tr < 0.30 else pow(clampf(1.0 - (t_tr - 0.30) / 0.70, 0.0, 1.0), 1.3)
	var w_mult: float = lerpf(1.15, 0.65, t_tr)
	_update_billboard(_tail_dist, _head_dist, w_mult)
	if _mat != null:
		_mat.albedo_color.a = alpha
