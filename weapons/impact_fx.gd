class_name ImpactFX
extends Node3D

# Pooled/capped bullet & melee slash impact decals, restrained dust puffs & arcing hot sparks.
# 100% compatible with gl_compatibility (procedural ImageTextures + albedo_color.a).
const MAX_WORLD_DECALS: int = 48
const SPARK_DURATION: float = 0.24
const HEADSHOT_SPARK_DURATION: float = 0.48
const HEADSHOT_FLASH_DURATION: float = 0.28
const DUST_DURATION: float = 0.36
const HIT_DURATION: float = 0.20
const SPARK_GRAVITY: float = 11.5

static var _active_decals: Array[WeakRef] = []
static var _quad_mesh: QuadMesh = null
static var _slash_quad_mesh: QuadMesh = null
static var _dust_mesh: QuadMesh = null
static var _spark_mesh: QuadMesh = null
static var _hs_spark_mesh: QuadMesh = null
static var _decal_wall_mat: StandardMaterial3D = null
static var _decal_slash_wall_mat: StandardMaterial3D = null
static var _decal_hit_mat: StandardMaterial3D = null
static var _decal_slash_hit_mat: StandardMaterial3D = null
static var _hit_tex: ImageTexture = null
static var _slash_hit_tex: ImageTexture = null
static var _dust_mat: StandardMaterial3D = null
static var _spark_mat: StandardMaterial3D = null
static var _hs_spark_mat: StandardMaterial3D = null
static var _decal_pool: Array[ImpactFX] = []
static var _hit_pool: Array[ImpactFX] = []
static var _next_slash_sign: float = 1.0
const MAX_HIT_POOL: int = 16
const SPARK_COUNT: int = 3
const HEADSHOT_SPARK_COUNT: int = 18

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
var _is_headshot_hit: bool = false
var _is_melee_hit: bool = false
var _is_alt_hit: bool = false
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
	return [_decal_wall_mat, _decal_slash_wall_mat, _decal_hit_mat, _decal_slash_hit_mat, _dust_mat, _spark_mat, _hs_spark_mat]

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

	_slash_quad_mesh = QuadMesh.new()
	_slash_quad_mesh.size = Vector2(0.42, 0.16)

	_dust_mesh = QuadMesh.new()
	_dust_mesh.size = Vector2(0.24, 0.24)

	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.018, 0.13)

	_hs_spark_mesh = QuadMesh.new()
	_hs_spark_mesh.size = Vector2(0.058, 0.36)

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
	_hit_tex = ImageTexture.create_from_image(himg)

	# 2b. Crisp tapered knife slash gouge for walls/floors (no circular bullet crater)
	var sl_w: int = 96
	var sl_h: int = 40
	var sl_img: Image = Image.create(sl_w, sl_h, false, Image.FORMAT_RGBA8)
	for y: int in range(sl_h):
		var v: float = (float(y) / float(sl_h - 1)) * 2.0 - 1.0
		for x: int in range(sl_w):
			var u: float = (float(x) / float(sl_w - 1)) * 2.0 - 1.0
			# Subtle curved arc along the blade sweep
			var arc_y: float = 0.14 * (1.0 - u * u) - 0.05 * u
			var w_noise: float = (_hash2(x, y) - 0.5) * 0.05
			var dy_cut: float = absf(v - arc_y + sin(u * 6.0) * 0.025)
			var u_abs: float = absf(u)
			# Pointed taper toward both ends of the slash
			var len_taper: float = pow(clampf(1.0 - u_abs, 0.0, 1.0), 0.72)
			var cut_half_w: float = 0.17 * len_taper + 0.008
			var bevel_half_w: float = 0.34 * len_taper + 0.02
			var scuff_half_w: float = 0.62 * len_taper + 0.03
			var end_fade: float = 1.0 - smoothstep(0.84, 0.99, u_abs)
			if dy_cut < cut_half_w and u_abs < 0.97:
				# Deep dark scored groove
				var core_t: float = dy_cut / maxf(0.001, cut_half_w)
				var lum_c: float = lerpf(0.02, 0.09, core_t * core_t) + w_noise * 0.3
				var a_c: float = clampf(0.95 * end_fade, 0.0, 1.0)
				sl_img.set_pixel(x, y, Color(clampf(lum_c, 0.0, 1.0), clampf(lum_c, 0.0, 1.0), clampf(lum_c * 1.08, 0.0, 1.0), a_c))
			elif dy_cut < bevel_half_w and u_abs < 0.97:
				# Scraped light-catching edge bevel
				var bt: float = (dy_cut - cut_half_w) / maxf(0.001, bevel_half_w - cut_half_w)
				var bevel_hi: float = sin(bt * PI)
				var lum_b: float = lerpf(0.22, 0.56, bevel_hi) + w_noise
				var a_b: float = clampf(lerpf(0.84, 0.32, bt) * end_fade, 0.0, 1.0)
				sl_img.set_pixel(x, y, Color(clampf(lum_b * 1.03, 0.0, 1.0), clampf(lum_b, 0.0, 1.0), clampf(lum_b * 0.94, 0.0, 1.0), a_b))
			elif dy_cut < scuff_half_w:
				# Subtle powdery scrape halo along the gash
				var st: float = (dy_cut - bevel_half_w) / maxf(0.001, scuff_half_w - bevel_half_w)
				var a_s: float = clampf(pow(1.0 - st, 1.8) * 0.28 * end_fade, 0.0, 1.0)
				var lum_s: float = lerpf(0.32, 0.52, st) + w_noise
				sl_img.set_pixel(x, y, Color(clampf(lum_s, 0.0, 1.0), clampf(lum_s * 0.96, 0.0, 1.0), clampf(lum_s * 0.90, 0.0, 1.0), a_s))
			else:
				sl_img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	var slash_wall_tex: ImageTexture = ImageTexture.create_from_image(sl_img)

	# 2c. Crisp additive slash flash for player melee hits (tapered bright arc)
	var sh_w: int = 96
	var sh_h: int = 40
	var sh_img: Image = Image.create(sh_w, sh_h, false, Image.FORMAT_RGBA8)
	for y: int in range(sh_h):
		var v: float = (float(y) / float(sh_h - 1)) * 2.0 - 1.0
		for x: int in range(sh_w):
			var u: float = (float(x) / float(sh_w - 1)) * 2.0 - 1.0
			var arc_y: float = 0.16 * (1.0 - u * u)
			var dy_sh: float = absf(v - arc_y)
			var len_f: float = pow(clampf(1.0 - absf(u), 0.0, 1.0), 0.65)
			var core: float = pow(clampf(1.0 - dy_sh / maxf(0.05, 0.22 * len_f), 0.0, 1.0), 2.2) * len_f
			var glow: float = pow(clampf(1.0 - dy_sh / maxf(0.10, 0.72 * len_f), 0.0, 1.0), 1.8) * len_f * 0.65
			var a_sh: float = clampf(maxf(core, glow), 0.0, 1.0)
			var r_sh: float = 1.0
			var g_sh: float = lerpf(0.32, 0.98, core)
			var b_sh: float = lerpf(0.24, 0.90, core * core)
			sh_img.set_pixel(x, y, Color(r_sh, g_sh, b_sh, a_sh))
	_slash_hit_tex = ImageTexture.create_from_image(sh_img)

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

	_decal_slash_wall_mat = StandardMaterial3D.new()
	_decal_slash_wall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_slash_wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_slash_wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_decal_slash_wall_mat.albedo_texture = slash_wall_tex

	_decal_hit_mat = StandardMaterial3D.new()
	_decal_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_hit_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_decal_hit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_decal_hit_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_decal_hit_mat.render_priority = 6
	_decal_hit_mat.albedo_color = Color(1.0, 0.92, 0.88, 0.95)
	_decal_hit_mat.albedo_texture = _hit_tex

	_decal_slash_hit_mat = StandardMaterial3D.new()
	_decal_slash_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_slash_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_slash_hit_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_decal_slash_hit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_decal_slash_hit_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_decal_slash_hit_mat.render_priority = 6
	_decal_slash_hit_mat.albedo_color = Color(1.0, 0.94, 0.88, 0.98)
	_decal_slash_hit_mat.albedo_texture = _slash_hit_tex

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

	# 4b. Bold orange-yellow headshot spark streak texture (hot yellow core -> saturated orange tail/edges)
	var hs_w: int = 24
	var hs_h: int = 64
	var hs_img: Image = Image.create(hs_w, hs_h, false, Image.FORMAT_RGBA8)
	for y: int in range(hs_h):
		var v: float = float(y) / float(hs_h - 1)
		var len_f: float = smoothstep(0.0, 0.08, v) * pow(clampf(1.0 - v, 0.0, 1.0), 0.78)
		for x: int in range(hs_w):
			var u: float = float(x) / float(hs_w - 1)
			var d: float = absf(u - 0.5) * 2.0
			var core: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.4)
			var hot: float = pow(clampf(1.0 - d, 0.0, 1.0), 3.0) * (1.0 - v * 0.55)
			var a: float = clampf(pow(core, 0.85) * len_f, 0.0, 1.0)
			var r: float = 1.0
			var g: float = lerpf(0.38, 0.92, clampf(core * 0.65 + hot * 0.55, 0.0, 1.0))
			var b: float = lerpf(0.02, 0.42, hot * hot)
			hs_img.set_pixel(x, y, Color(r, g, b, a))
	var hs_spark_tex: ImageTexture = ImageTexture.create_from_image(hs_img)

	_hs_spark_mat = StandardMaterial3D.new()
	_hs_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hs_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hs_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	_hs_spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hs_spark_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_hs_spark_mat.render_priority = 8
	_hs_spark_mat.albedo_texture = hs_spark_tex
	_hs_spark_mat.albedo_color = Color(1.0, 0.96, 0.85, 1.0)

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

	node._spark_mat_inst = _hs_spark_mat.duplicate() as StandardMaterial3D
	for _i: int in range(HEADSHOT_SPARK_COUNT):
		var sp: MeshInstance3D = MeshInstance3D.new()
		sp.mesh = _hs_spark_mesh
		sp.material_override = node._spark_mat_inst
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.visible = false
		var sp_cross: MeshInstance3D = MeshInstance3D.new()
		sp_cross.mesh = _hs_spark_mesh
		sp_cross.material_override = node._spark_mat_inst
		sp_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_cross.rotation.y = PI * 0.5
		sp.add_child(sp_cross)
		node.add_child(sp)
		node._spark_nodes.append(sp)
		node._spark_vels.append(Vector3.ZERO)
		node._spark_ages.append(0.0)
		node._spark_lives.append(HEADSHOT_SPARK_DURATION)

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

static func spawn_decal(parent: Node, hit_pos: Vector3, hit_normal: Vector3, is_player: bool = false, is_melee: bool = false, is_alt: bool = false, is_headshot: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	_ensure_shared()

	var nrm: Vector3 = hit_normal.normalized() if hit_normal.length_squared() > 0.0001 else Vector3.UP
	var up: Vector3 = Vector3.UP if absf(nrm.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var slash_sign: float = 1.0
	if is_melee and not is_alt:
		slash_sign = _next_slash_sign
		_next_slash_sign = -_next_slash_sign
	if is_player:
		var hnode: ImpactFX = _acquire_hit_fx(parent)
		if hnode == null:
			return
		hnode._is_melee_hit = is_melee
		hnode._is_alt_hit = is_alt
		hnode._is_headshot_hit = is_headshot
		hnode.global_position = hit_pos + nrm * 0.013
		hnode.look_at(hnode.global_position - nrm, up)
		hnode._lifetime = HEADSHOT_SPARK_DURATION if is_headshot else HIT_DURATION
		hnode._hit_age = 0.0
		if hnode._hit_decal_node != null:
			hnode._hit_decal_node.visible = true
			hnode._hit_decal_node.mesh = _slash_quad_mesh if is_melee else _quad_mesh
			if is_melee:
				var hit_angle: float = deg_to_rad(-82.0 + randf_range(-6.0, 6.0)) if is_alt else deg_to_rad(34.0 * slash_sign + randf_range(-6.0, 6.0))
				hnode._hit_decal_node.rotation.z = hit_angle
				var hsc: float = 1.25 if is_alt else 1.0
				hnode._hit_decal_node.scale = Vector3(hsc, hsc, 1.0)
			else:
				hnode._hit_decal_node.rotation.z = 0.0
				hnode._hit_decal_node.scale = Vector3.ONE * (1.25 if is_headshot else 0.95)
		if hnode._hit_decal_mat_inst != null:
			hnode._hit_decal_mat_inst.albedo_texture = _slash_hit_tex if is_melee else _hit_tex
			if is_headshot:
				hnode._hit_decal_mat_inst.albedo_color = Color(1.0, 0.56, 0.10, 1.0)
			else:
				hnode._hit_decal_mat_inst.albedo_color = Color(1.0, 0.94, 0.88, 0.98) if is_melee else Color(1.0, 0.92, 0.88, 0.95)
		if hnode._spark_mat_inst != null:
			hnode._spark_mat_inst.albedo_color.a = 1.0
		for i: int in range(hnode._spark_nodes.size()):
			var sp: MeshInstance3D = hnode._spark_nodes[i]
			if is_headshot:
				sp.visible = true
				sp.position = Vector3(0.0, 0.0, 0.04)
				var out_speed: float = randf_range(4.2, 8.2)
				var cone: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(-0.35, 1.15), randf_range(0.15, 1.05)).normalized()
				hnode._spark_vels[i] = cone * out_speed
				hnode._spark_ages[i] = 0.0
				hnode._spark_lives[i] = randf_range(0.24, HEADSHOT_SPARK_DURATION)
			else:
				sp.visible = false
		return

	var node: ImpactFX = _acquire_wall_fx(parent)
	if node == null:
		return
	node._is_melee_hit = is_melee
	node._is_alt_hit = is_alt
	node.global_position = hit_pos + nrm * 0.013
	# QuadMesh front face is +Z, and look_at aligns -Z toward target -> point -Z into the surface so +Z faces outward!
	node.look_at(node.global_position - nrm, up)
	node._lifetime = 6.5

	if node._decal_node != null:
		if is_melee:
			node._decal_node.mesh = _slash_quad_mesh
			node._decal_node.material_override = _decal_slash_wall_mat
			# Heavy right-click stab cuts nearly vertical & deeper; light slash alternates diagonally.
			node._decal_node.rotation.z = deg_to_rad(-82.0 + randf_range(-7.0, 7.0)) if is_alt else deg_to_rad(32.0 * slash_sign + randf_range(-7.0, 7.0))
			var sx: float = randf_range(1.10, 1.32) if is_alt else randf_range(0.92, 1.12)
			var sy: float = randf_range(1.15, 1.35) if is_alt else randf_range(0.88, 1.08)
			node._decal_node.scale = Vector3(sx, sy, 1.0)
		else:
			node._decal_node.mesh = _quad_mesh
			node._decal_node.material_override = _decal_wall_mat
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
		node._dust_node.scale = Vector3.ONE * (0.28 if is_melee else 0.36)
		if node._dust_mat_inst != null:
			node._dust_mat_inst.albedo_color.a = 0.36 if is_melee else 0.50
		node._dust_timer = DUST_DURATION * (0.8 if is_melee else 1.0)
		node._dust_duration = node._dust_timer

	if node._spark_mat_inst != null:
		node._spark_mat_inst.albedo_color.a = 0.96
	for i: int in range(node._spark_nodes.size()):
		var sp: MeshInstance3D = node._spark_nodes[i]
		sp.visible = true
		sp.position = Vector3(0.0, 0.0, 0.025)
		var out_speed: float = randf_range(2.0, 3.8) if is_melee else randf_range(2.4, 4.6)
		var cone: Vector3 = Vector3(randf_range(-0.92, 0.92), randf_range(-0.72, 1.08), randf_range(0.55, 1.15)).normalized()
		node._spark_vels[i] = cone * out_speed
		node._spark_ages[i] = 0.0
		node._spark_lives[i] = randf_range(0.14, SPARK_DURATION)

func _process(delta: float) -> void:
	if _is_player_hit:
		_hit_age += delta
		var flash_dur: float = HEADSHOT_FLASH_DURATION if _is_headshot_hit else HIT_DURATION
		var u: float = clampf(_hit_age / flash_dur, 0.0, 1.0)
		if _hit_decal_node != null:
			if u >= 1.0:
				_hit_decal_node.visible = false
			elif _is_melee_hit:
				var sx_pop: float = lerpf(0.85, 1.95 if _is_alt_hit else 1.70, 1.0 - (1.0 - u) * (1.0 - u))
				var sy_pop: float = lerpf(0.90, 1.30 if _is_alt_hit else 1.15, 1.0 - (1.0 - u) * (1.0 - u))
				_hit_decal_node.scale = Vector3(sx_pop, sy_pop, 1.0)
			else:
				var max_sc: float = 3.85 if _is_headshot_hit else 2.05
				var pop: float = lerpf(1.05 if _is_headshot_hit else 0.70, max_sc, 1.0 - (1.0 - u) * (1.0 - u))
				_hit_decal_node.scale = Vector3(pop, pop, 1.0)
		if _hit_decal_mat_inst != null:
			_hit_decal_mat_inst.albedo_color.a = (1.0 if _is_headshot_hit else (0.98 if _is_melee_hit else 0.95)) * pow(1.0 - u, 1.25 if _is_headshot_hit else 1.6)
		if _is_headshot_hit and not _spark_nodes.is_empty():
			var local_grav_h: Vector3 = global_transform.basis.inverse() * Vector3(0.0, -SPARK_GRAVITY, 0.0)
			var max_hs_alpha: float = 0.0
			var any_hs_spark: bool = false
			for i: int in range(_spark_nodes.size()):
				var sp: MeshInstance3D = _spark_nodes[i]
				if not sp.visible:
					continue
				var age: float = _spark_ages[i] + delta
				var life: float = _spark_lives[i]
				if age >= life:
					sp.visible = false
					continue
				any_hs_spark = true
				_spark_ages[i] = age
				var vel: Vector3 = _spark_vels[i] + local_grav_h * delta
				vel *= maxf(0.0, 1.0 - delta * 2.0)
				_spark_vels[i] = vel
				sp.position += vel * delta
				var spd: float = vel.length()
				if spd > 0.05:
					var vdir: Vector3 = vel / spd
					var sx: Vector3 = vdir.cross(Vector3.BACK)
					if sx.length_squared() < 0.0001:
						sx = vdir.cross(Vector3.RIGHT)
					sx = sx.normalized()
					var sz: Vector3 = sx.cross(vdir).normalized()
					var t: float = age / life
					var len_sc: float = lerpf(1.45, 0.42, t) * clampf(spd / 4.2, 0.45, 1.45)
					var w_sc: float = lerpf(1.25, 0.45, t)
					sp.transform.basis = Basis(sx * w_sc, vdir * len_sc, sz * w_sc)
					max_hs_alpha = maxf(max_hs_alpha, pow(1.0 - t, 0.85))
			if any_hs_spark and _spark_mat_inst != null:
				_spark_mat_inst.albedo_color.a = max_hs_alpha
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
