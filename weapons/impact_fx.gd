class_name ImpactFX
extends Node3D

# Pooled/capped bullet impact decals, restrained dust puffs & arcing hot sparks.
# 100% compatible with gl_compatibility (procedural ImageTextures + albedo_color.a).
const MAX_WORLD_DECALS: int = 48
const SPARK_DURATION: float = 0.24
const DUST_DURATION: float = 0.36
const HIT_DURATION: float = 0.20
const SPARK_GRAVITY: float = 11.5

static var _active_decals: Array[WeakRef] = []
static var _quad_mesh: QuadMesh = null
static var _dust_mesh: QuadMesh = null
static var _spark_mesh: QuadMesh = null
static var _decal_wall_mat: StandardMaterial3D = null
static var _decal_hit_mat: StandardMaterial3D = null
static var _dust_mat: StandardMaterial3D = null
static var _spark_mat: StandardMaterial3D = null
static var _decal_pool: Array[ImpactFX] = []
static var _hit_pool: Array[ImpactFX] = []
const MAX_HIT_POOL: int = 16
const SPARK_COUNT: int = 3

var _lifetime: float = 6.5
var _decal_node: MeshInstance3D = null
var _spark_nodes: Array[MeshInstance3D] = []
var _spark_vels: Array[Vector3] = []
var _spark_ages: Array[float] = []
var _spark_lives: Array[float] = []
var _spark_mat_inst: StandardMaterial3D = null
var _dust_node: MeshInstance3D = null
var _dust_mat_inst: StandardMaterial3D = null
var _dust_timer: float = 0.0
var _dust_duration: float = DUST_DURATION
var _is_player_hit: bool = false
var _in_pool: bool = false
var _in_active: bool = false
var _hit_decal_node: MeshInstance3D = null
var _hit_decal_mat_inst: StandardMaterial3D = null
var _hit_age: float = 0.0

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	return [_decal_wall_mat, _decal_hit_mat, _dust_mat, _spark_mat]

static func _hash2(ix: int, iy: int) -> float:
	var n: int = ix * 374761393 + iy * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7FFF) / 32767.0

static func _ensure_shared() -> void:
	if _quad_mesh != null:
		return
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(0.125, 0.125)

	_dust_mesh = QuadMesh.new()
	_dust_mesh.size = Vector2(0.24, 0.24)

	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.018, 0.13)

	# 1. Crisp radial bullet crater + inner bevel + subtle cracks + soft dusty rim
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (float(sz) - 1.0) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - c) / c
			var dy: float = (float(y) - c) / c
			var d: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var grain: float = _hash2(x, y) - 0.5
			# Subtle 5-lobe irregular crater wobble (kept clean & tight)
			var wobble: float = sin(ang * 5.0 + 0.7) * 0.045 + cos(ang * 9.0 - 1.2) * 0.025
			var dr: float = d + wobble
			# Hairline radial fractures extending slightly from crater edge
			var crack_band: float = absf(sin(ang * 3.0 + 0.45)) * absf(sin(ang * 2.0 - 0.9))
			var crack_mask: float = (1.0 - smoothstep(0.0, 0.045, crack_band)) * smoothstep(0.18, 0.28, dr) * (1.0 - smoothstep(0.32, 0.68, dr))
			if dr < 0.24:
				# Deep dark puncture core
				var core_shade: float = lerpf(0.025, 0.075, smoothstep(0.0, 0.24, dr))
				img.set_pixel(x, y, Color(core_shade, core_shade, core_shade * 1.08, 0.96))
			elif dr < 0.34:
				# Subtle chipped bevel edge catching light
				var bevel: float = sin(((dr - 0.24) / 0.10) * PI)
				var lum: float = lerpf(0.12, 0.42, bevel) + grain * 0.06
				var a_bev: float = lerpf(0.92, 0.76, (dr - 0.24) / 0.10)
				img.set_pixel(x, y, Color(lum * 1.04, lum * 1.00, lum * 0.93, clampf(a_bev, 0.0, 1.0)))
			else:
				# Soft scorched powder + pale dusty rim
				var scorch: float = pow(clampf(1.0 - (dr - 0.30) / 0.50, 0.0, 1.0), 1.9) * 0.56
				var dust_rim: float = exp(-pow((dr - 0.56) / 0.19, 2.0)) * 0.30
				var edge_fade: float = 1.0 - smoothstep(0.76, 0.98, d)
				var a_out: float = clampf((scorch + dust_rim + crack_mask * 0.35) * edge_fade, 0.0, 1.0)
				var dust_mix: float = clampf(dust_rim / maxf(0.001, scorch + dust_rim), 0.0, 1.0)
				var r: float = lerpf(0.10, 0.56, dust_mix) + grain * 0.05
				var g: float = lerpf(0.095, 0.52, dust_mix) + grain * 0.05
				var b: float = lerpf(0.09, 0.46, dust_mix) + grain * 0.05
				if crack_mask > 0.2:
					r *= 0.42
					g *= 0.42
					b *= 0.42
				img.set_pixel(x, y, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), a_out))
	var wall_tex: ImageTexture = ImageTexture.create_from_image(img)

	# 2. Clean crisp player hit-flash puff (bright white-gold center -> coral-red halo)
	var hsz: int = 48
	var himg: Image = Image.create(hsz, hsz, false, Image.FORMAT_RGBA8)
	var hc: float = (float(hsz) - 1.0) * 0.5
	for y: int in range(hsz):
		for x: int in range(hsz):
			var dx: float = (float(x) - hc) / hc
			var dy: float = (float(y) - hc) / hc
			var d: float = sqrt(dx * dx + dy * dy)
			var core: float = 1.0 - smoothstep(0.0, 0.34, d)
			var ring: float = exp(-pow((d - 0.52) / 0.16, 2.0)) * 0.85
			var soft: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.4) * 0.52
			var a: float = clampf(maxf(core, maxf(ring, soft)), 0.0, 1.0)
			var r: float = 1.0
			var g: float = lerpf(0.32, 0.96, core * core)
			var b: float = lerpf(0.24, 0.84, core * core)
			himg.set_pixel(x, y, Color(r, g, b, a))
	var hit_tex: ImageTexture = ImageTexture.create_from_image(himg)

	# 3. Soft airy dust puff billboard texture
	var dsz: int = 48
	var dimg: Image = Image.create(dsz, dsz, false, Image.FORMAT_RGBA8)
	var dc: float = (float(dsz) - 1.0) * 0.5
	for y: int in range(dsz):
		for x: int in range(dsz):
			var dx: float = (float(x) - dc) / dc
			var dy: float = (float(y) - dc) / dc
			var d: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var lobe: float = 0.86 + 0.14 * sin(ang * 4.0 + 0.6) * cos(ang * 3.0 - 0.8)
			var fall: float = pow(clampf(1.0 - d / lobe, 0.0, 1.0), 1.85)
			var n: float = 0.86 + 0.14 * _hash2(x >> 1, y >> 1)
			dimg.set_pixel(x, y, Color(0.84, 0.80, 0.74, clampf(fall * n * 0.62, 0.0, 1.0)))
	var dust_tex: ImageTexture = ImageTexture.create_from_image(dimg)

	# 4. Sleek tapered hot spark streak texture
	var ssz_w: int = 16
	var ssz_h: int = 48
	var simg: Image = Image.create(ssz_w, ssz_h, false, Image.FORMAT_RGBA8)
	for y: int in range(ssz_h):
		var v: float = float(y) / float(ssz_h - 1)
		var len_f: float = smoothstep(0.0, 0.12, v) * pow(clampf(1.0 - v, 0.0, 1.0), 1.15)
		for x: int in range(ssz_w):
			var u: float = float(x) / float(ssz_w - 1)
			var d: float = absf(u - 0.5) * 2.0
			var core: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.1)
			var a: float = clampf(core * len_f, 0.0, 1.0)
			var r: float = 1.0
			var g: float = lerpf(0.62, 0.98, core * (1.0 - v * 0.5))
			var b: float = lerpf(0.18, 0.82, core * core * (1.0 - v * 0.65))
			simg.set_pixel(x, y, Color(r, g, b, a))
	var spark_tex: ImageTexture = ImageTexture.create_from_image(simg)

	_decal_wall_mat = StandardMaterial3D.new()
	_decal_wall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_wall_mat.albedo_texture = wall_tex

	_decal_hit_mat = StandardMaterial3D.new()
	_decal_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_hit_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_decal_hit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_decal_hit_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_decal_hit_mat.render_priority = 6
	_decal_hit_mat.albedo_color = Color(1.0, 0.92, 0.88, 0.95)
	_decal_hit_mat.albedo_texture = hit_tex

	_dust_mat = StandardMaterial3D.new()
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_dust_mat.render_priority = 4
	_dust_mat.albedo_texture = dust_tex
	_dust_mat.albedo_color = Color(0.88, 0.84, 0.78, 0.50)

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_spark_mat.render_priority = 7
	_spark_mat.albedo_texture = spark_tex
	_spark_mat.albedo_color = Color(1.0, 0.92, 0.70, 0.96)

static func clear_pools() -> void:
	_decal_pool.clear()
	_hit_pool.clear()
	_active_decals.clear()

static func _remove_active_decal(target: ImpactFX) -> void:
	for i: int in range(_active_decals.size() - 1, -1, -1):
		var r: WeakRef = _active_decals[i]
		var obj: Object = r.get_ref() if r != null else null
		if obj == null or not is_instance_valid(obj) or obj == target:
			_active_decals.remove_at(i)

static func _acquire_wall_fx(parent: Node) -> ImpactFX:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	# First reuse an expired/inactive pooled node belonging to this parent
	while not _decal_pool.is_empty():
		var cand_v: Variant = _decal_pool.pop_back()
		if not is_instance_valid(cand_v):
			continue
		var cand: ImpactFX = cand_v as ImpactFX
		if cand == null or not cand.is_inside_tree() or not cand._in_pool:
			continue
		if cand.get_parent() != parent:
			cand._in_pool = false
			cand.queue_free()
			continue
		cand._in_pool = false
		cand.visible = true
		cand.set_process(true)
		return cand
	# If at decal cap, recycle the oldest active decal directly (zero node churn!)
	while _active_decals.size() >= MAX_WORLD_DECALS:
		var old_ref: WeakRef = _active_decals.pop_front() as WeakRef
		var old_obj: Object = old_ref.get_ref() if old_ref != null else null
		if old_obj == null or not is_instance_valid(old_obj):
			continue
		var old_node: ImpactFX = old_obj as ImpactFX
		if old_node == null:
			continue
		old_node._in_active = false
		if old_node._in_pool:
			continue
		if old_node.is_inside_tree() and old_node.get_parent() == parent:
			old_node.visible = true
			old_node.set_process(true)
			return old_node
		old_node.queue_free()
	var node: ImpactFX = ImpactFX.new()
	node._is_player_hit = false
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _decal_wall_mat
	node._decal_node = mi
	node.add_child(mi)

	var dust: MeshInstance3D = MeshInstance3D.new()
	dust.mesh = _dust_mesh
	dust.material_override = _dust_mat.duplicate() as StandardMaterial3D
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node._dust_node = dust
	node._dust_mat_inst = dust.material_override as StandardMaterial3D
	node.add_child(dust)

	# Single shared material instance for all sparks in this impact burst
	node._spark_mat_inst = _spark_mat.duplicate() as StandardMaterial3D
	for _i: int in range(SPARK_COUNT):
		var sp: MeshInstance3D = MeshInstance3D.new()
		sp.mesh = _spark_mesh
		sp.material_override = node._spark_mat_inst
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(sp)
		node._spark_nodes.append(sp)
		node._spark_vels.append(Vector3.ZERO)
		node._spark_ages.append(0.0)
		node._spark_lives.append(SPARK_DURATION)
	parent.add_child(node)
	return node

static func _acquire_hit_fx(parent: Node) -> ImpactFX:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	while not _hit_pool.is_empty():
		var cand_v: Variant = _hit_pool.pop_back()
		if not is_instance_valid(cand_v):
			continue
		var cand: ImpactFX = cand_v as ImpactFX
		if cand == null or not cand.is_inside_tree() or not cand._in_pool:
			continue
		if cand.get_parent() != parent:
			cand._in_pool = false
			cand.queue_free()
			continue
		cand._in_pool = false
		cand.visible = true
		cand.set_process(true)
		return cand
	var node: ImpactFX = ImpactFX.new()
	node._is_player_hit = true
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hmat: StandardMaterial3D = _decal_hit_mat.duplicate() as StandardMaterial3D
	mi.material_override = hmat
	node._hit_decal_node = mi
	node._hit_decal_mat_inst = hmat
	node.add_child(mi)
	parent.add_child(node)
	return node

func _recycle() -> void:
	if _in_pool:
		return
	visible = false
	set_process(false)
	if _is_player_hit:
		if _hit_pool.size() < MAX_HIT_POOL and is_inside_tree():
			_in_pool = true
			_hit_pool.append(self)
		else:
			queue_free()
	else:
		if _in_active:
			_in_active = false
			_remove_active_decal(self)
		if _decal_pool.size() < MAX_WORLD_DECALS and is_inside_tree():
			_in_pool = true
			_decal_pool.append(self)
		else:
			queue_free()

static func spawn_decal(parent: Node, hit_pos: Vector3, hit_normal: Vector3, is_player: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	_ensure_shared()

	var nrm: Vector3 = hit_normal.normalized() if hit_normal.length_squared() > 0.0001 else Vector3.UP
	var up: Vector3 = Vector3.UP if absf(nrm.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	if is_player:
		var hnode: ImpactFX = _acquire_hit_fx(parent)
		if hnode == null:
			return
		hnode.global_position = hit_pos + nrm * 0.013
		hnode.look_at(hnode.global_position - nrm, up)
		hnode._lifetime = HIT_DURATION
		hnode._hit_age = 0.0
		if hnode._hit_decal_node != null:
			hnode._hit_decal_node.scale = Vector3.ONE * 0.95
		if hnode._hit_decal_mat_inst != null:
			hnode._hit_decal_mat_inst.albedo_color.a = 0.95
		return

	var node: ImpactFX = _acquire_wall_fx(parent)
	if node == null:
		return
	node.global_position = hit_pos + nrm * 0.013
	# QuadMesh front face is +Z, and look_at aligns -Z toward target -> point -Z into the surface so +Z faces outward!
	node.look_at(node.global_position - nrm, up)
	node._lifetime = 6.5

	if node._decal_node != null:
		node._decal_node.rotation.z = randf() * TAU
		var sc: float = randf_range(0.88, 1.16)
		node._decal_node.scale = Vector3(sc, sc, 1.0)
	if not node._in_active:
		node._in_active = true
		_active_decals.append(weakref(node))

	if node._dust_node != null:
		node._dust_node.visible = true
		node._dust_node.position = Vector3(0.0, 0.0, 0.045)
		node._dust_node.rotation.z = randf() * TAU
		node._dust_node.scale = Vector3.ONE * 0.36
		if node._dust_mat_inst != null:
			node._dust_mat_inst.albedo_color.a = 0.50
		node._dust_timer = DUST_DURATION
		node._dust_duration = DUST_DURATION

	if node._spark_mat_inst != null:
		node._spark_mat_inst.albedo_color.a = 0.96
	for i: int in range(node._spark_nodes.size()):
		var sp: MeshInstance3D = node._spark_nodes[i]
		sp.visible = true
		sp.position = Vector3(0.0, 0.0, 0.025)
		var out_speed: float = randf_range(2.4, 4.6)
		var cone: Vector3 = Vector3(randf_range(-0.92, 0.92), randf_range(-0.72, 1.08), randf_range(0.55, 1.15)).normalized()
		node._spark_vels[i] = cone * out_speed
		node._spark_ages[i] = 0.0
		node._spark_lives[i] = randf_range(0.14, SPARK_DURATION)

func _process(delta: float) -> void:
	if _is_player_hit:
		_hit_age += delta
		var u: float = clampf(_hit_age / HIT_DURATION, 0.0, 1.0)
		if _hit_decal_node != null:
			var pop: float = lerpf(0.70, 2.05, 1.0 - (1.0 - u) * (1.0 - u))
			_hit_decal_node.scale = Vector3(pop, pop, 1.0)
		if _hit_decal_mat_inst != null:
			_hit_decal_mat_inst.albedo_color.a = 0.95 * pow(1.0 - u, 1.6)
		_lifetime -= delta
		if _lifetime <= 0.0:
			_recycle()
		return

	# Dust puff expand + soft drift + fade
	if _dust_timer > 0.0:
		_dust_timer = maxf(0.0, _dust_timer - delta)
		if _dust_node != null:
			if _dust_timer <= 0.0:
				_dust_node.visible = false
			else:
				var du: float = 1.0 - (_dust_timer / _dust_duration)
				var d_ease: float = 1.0 - pow(1.0 - du, 2.4)
				var sc: float = lerpf(0.36, 1.48, d_ease)
				_dust_node.scale = Vector3(sc, sc, 1.0)
				_dust_node.position = Vector3(0.0, 0.0, lerpf(0.045, 0.24, d_ease))
				if _dust_mat_inst != null:
					_dust_mat_inst.albedo_color.a = 0.50 * pow(1.0 - du, 1.55)

	# Gravity-arcing velocity-aligned hot sparks
	var any_spark: bool = false
	if not _spark_nodes.is_empty():
		var local_grav: Vector3 = global_transform.basis.inverse() * Vector3(0.0, -SPARK_GRAVITY, 0.0)
		var max_alpha: float = 0.0
		for i: int in range(_spark_nodes.size()):
			var sp: MeshInstance3D = _spark_nodes[i]
			if not sp.visible:
				continue
			var age: float = _spark_ages[i] + delta
			var life: float = _spark_lives[i]
			if age >= life:
				sp.visible = false
				continue
			any_spark = true
			_spark_ages[i] = age
			var vel: Vector3 = _spark_vels[i] + local_grav * delta
			vel *= maxf(0.0, 1.0 - delta * 2.8)
			_spark_vels[i] = vel
			sp.position += vel * delta
			# Orient streak Y axis along travel direction in local space
			var spd: float = vel.length()
			if spd > 0.05:
				var vdir: Vector3 = vel / spd
				var sx: Vector3 = vdir.cross(Vector3.BACK)
				if sx.length_squared() < 0.0001:
					sx = vdir.cross(Vector3.RIGHT)
				sx = sx.normalized()
				var sz: Vector3 = sx.cross(vdir).normalized()
				var t: float = age / life
				var len_sc: float = lerpf(1.15, 0.30, t) * clampf(spd / 3.4, 0.35, 1.25)
				var w_sc: float = lerpf(1.0, 0.45, t)
				sp.transform.basis = Basis(sx * w_sc, vdir * len_sc, sz)
				max_alpha = maxf(max_alpha, 0.96 * pow(1.0 - t, 1.35))
		if any_spark and _spark_mat_inst != null:
			_spark_mat_inst.albedo_color.a = max_alpha

	_lifetime -= delta
	if _lifetime <= 0.0:
		_recycle()
