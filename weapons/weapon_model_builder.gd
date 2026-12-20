class_name WeaponModelBuilder
extends RefCounted

# Builds sharp, iconic Valorant-inspired weapon silhouettes for all 19 weapons.
# Uses shared material/mesh caches and subtle procedural micro-textures tuned for
# maximum GL Compatibility PBR contrast and silhouette readability.
# Exposes animated sub-part metadata ("mag_node", "slide_node", "pump_node",
# "cylinder_node", "muzzle_pos", "grip_pos", "foregrip_pos", "is_blade").

static var _mat_cache: Dictionary = {}
static var _box_cache: Dictionary = {}
static var _cyl_cache: Dictionary = {}
static var _tex_polymer: ImageTexture = null
static var _tex_brushed: ImageTexture = null
static var _tex_wood: ImageTexture = null

static func prewarm_weapon(w: WeaponResource) -> void:
	if w == null or DisplayServer.get_name() == "headless":
		return
	var node: Node3D = build(w, true)
	node.free()

static func prewarm_all() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_textures()
	for w: WeaponResource in WeaponRegistry.get_all_weapons():
		prewarm_weapon(w)

static func get_sample_materials() -> Array[Material]:
	var out: Array[Material] = []
	out.append(_mat_dark_polymer())
	out.append(_mat_gunmetal())
	out.append(_mat_brushed_steel())
	out.append(_mat_matte_black())
	out.append(_mat_wood_grip())
	out.append(_mat_brass())
	out.append(_mat_bore())
	out.append(_mat_lens())
	out.append(_mat_glow(Color(0.32, 0.88, 0.84)))
	out.append(_mat_sight_dot(Color(0.76, 1.0, 0.88)))
	return out

static func _hash2(ix: int, iy: int) -> float:
	var n: int = ix * 374761393 + iy * 668265263
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7FFF) / 32767.0

static func _ensure_textures() -> void:
	if DisplayServer.get_name() == "headless" or _tex_polymer != null:
		return
	# Subtle stippled matte polymer texture (low-contrast tactical grip sheen)
	var pw: int = 48
	var pimg: Image = Image.create(pw, pw, false, Image.FORMAT_RGB8)
	for y: int in range(pw):
		for x: int in range(pw):
			var n: float = _hash2(x, y)
			var dimple: float = 0.04 if ((x + y * 2) % 3 == 0) else -0.025
			var v: float = clampf(0.95 + (n - 0.5) * 0.11 + dimple, 0.82, 1.0)
			pimg.set_pixel(x, y, Color(v, v, v))
	_tex_polymer = ImageTexture.create_from_image(pimg)

	# Subtle anisotropic brushed-steel/anodized metal micro-streaks
	var bw: int = 64
	var bh: int = 32
	var bimg: Image = Image.create(bw, bh, false, Image.FORMAT_RGB8)
	for y: int in range(bh):
		var row_base: float = 0.90 + (_hash2(3, y) - 0.5) * 0.14
		for x: int in range(bw):
			var streak: float = sin(float(x) * 0.19 + float(y) * 1.7) * 0.025
			var grain: float = (_hash2(x, y) - 0.5) * 0.05
			var v: float = clampf(row_base + streak + grain, 0.78, 1.0)
			bimg.set_pixel(x, y, Color(v, v, v))
	_tex_brushed = ImageTexture.create_from_image(bimg)

	# Subtle satin walnut wood grain
	var ww: int = 64
	var wh: int = 32
	var wimg: Image = Image.create(ww, wh, false, Image.FORMAT_RGB8)
	for y: int in range(wh):
		for x: int in range(ww):
			var wave: float = sin(float(y) * 0.85 + sin(float(x) * 0.15) * 1.4) * 0.5 + 0.5
			var grain: float = (_hash2(x >> 1, y) - 0.5) * 0.10
			var v: float = clampf(lerpf(0.76, 1.0, wave) + grain, 0.65, 1.0)
			wimg.set_pixel(x, y, Color(v, v * 0.94, v * 0.88))
	_tex_wood = ImageTexture.create_from_image(wimg)

static func _get_mat(col: Color, rough: float = 0.42, metal: float = 0.45, unshaded: bool = false, tex_tag: String = "", emit_energy: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f_%d_%s_%.2f" % [col.to_html(true), rough, metal, 1 if unshaded else 0, tex_tag, emit_energy]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	_ensure_textures()
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = rough
		m.metallic = metal
		if tex_tag == "poly" and _tex_polymer != null:
			m.albedo_texture = _tex_polymer
			m.uv1_scale = Vector3(2.4, 2.4, 2.4)
		elif tex_tag == "metal" and _tex_brushed != null:
			m.albedo_texture = _tex_brushed
			m.uv1_scale = Vector3(1.8, 1.8, 1.8)
		elif tex_tag == "wood" and _tex_wood != null:
			m.albedo_texture = _tex_wood
			m.uv1_scale = Vector3(1.5, 1.5, 1.5)
		if emit_energy > 0.0:
			m.emission_enabled = true
			m.emission = Color(col.r, col.g, col.b)
			m.emission_energy_multiplier = emit_energy
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m

static func _mat_dark_polymer() -> StandardMaterial3D:
	return _get_mat(Color(0.112, 0.122, 0.140), 0.82, 0.04, false, "poly")

static func _mat_matte_black() -> StandardMaterial3D:
	return _get_mat(Color(0.068, 0.076, 0.090), 0.46, 0.48, false, "metal")

static func _mat_gunmetal() -> StandardMaterial3D:
	return _get_mat(Color(0.225, 0.248, 0.285), 0.34, 0.72, false, "metal")

static func _mat_brushed_steel() -> StandardMaterial3D:
	return _get_mat(Color(0.57, 0.61, 0.66), 0.23, 0.88, false, "metal")

static func _mat_brass() -> StandardMaterial3D:
	return _get_mat(Color(0.76, 0.58, 0.26), 0.27, 0.86, false, "metal")

static func _mat_bore() -> StandardMaterial3D:
	return _get_mat(Color(0.015, 0.017, 0.022), 0.96, 0.0)

static func _mat_wood_grip() -> StandardMaterial3D:
	return _get_mat(Color(0.36, 0.22, 0.14), 0.64, 0.05, false, "wood")

static func _mat_lens(tint: Color = Color(0.20, 0.68, 0.92, 0.62)) -> StandardMaterial3D:
	return _get_mat(tint, 0.04, 0.90, false)

static func _mat_glow(col: Color) -> StandardMaterial3D:
	# Restrained satin-luminous inlay so weapon trims feel tactical, never garish neon
	return _get_mat(col, 0.26, 0.52, false, "", 0.52)

static func _mat_sight_dot(col: Color) -> StandardMaterial3D:
	return _get_mat(col, 0.2, 0.0, true)

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, no_shadow: bool = false) -> MeshInstance3D:
	var key: String = "%.3f_%.3f_%.3f" % [size.x, size.y, size.z]
	var bm: BoxMesh
	if _box_cache.has(key):
		bm = _box_cache[key] as BoxMesh
	else:
		bm = BoxMesh.new()
		bm.size = size
		_box_cache[key] = bm
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3(90, 0, 0), segs: int = 8, no_shadow: bool = false) -> MeshInstance3D:
	var key: String = "%.3f_%.3f_%.3f_%d" % [r_top, r_bot, h, segs]
	var cm: CylinderMesh
	if _cyl_cache.has(key):
		cm = _cyl_cache[key] as CylinderMesh
	else:
		cm = CylinderMesh.new()
		cm.top_radius = r_top
		cm.bottom_radius = r_bot
		cm.height = h
		cm.radial_segments = segs
		cm.rings = 1
		_cyl_cache[key] = cm
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _add_rail_teeth(root: Node3D, z_start: float, count: int, spacing: float, y_pos: float, width: float = 0.028) -> void:
	for i: int in range(count):
		_box(root, Vector3(width, 0.006, 0.011), Vector3(0.0, y_pos, z_start - float(i) * spacing), _mat_gunmetal())

static func _add_receiver_chamfers(root: Node3D, length: float, half_w: float, y_pos: float, z_pos: float, mat: Material, thick: float = 0.014) -> void:
	# Angled upper bevel planes catch directional sun highlights cleanly in gl_compatibility
	_box(root, Vector3(thick, thick * 0.72, length), Vector3(-half_w, y_pos, z_pos), mat, Vector3(0.0, 0.0, 38.0))
	_box(root, Vector3(thick, thick * 0.72, length), Vector3(half_w, y_pos, z_pos), mat, Vector3(0.0, 0.0, -38.0))

static func _add_rear_notch_sight(root: Node3D, pos: Vector3, dot_col: Color) -> void:
	# Open tactical notch sight (flanking ears + low bridge) instead of a solid block
	_box(root, Vector3(0.032, 0.008, 0.022), pos + Vector3(0.0, -0.005, 0.0), _mat_matte_black())
	_box(root, Vector3(0.009, 0.016, 0.022), pos + Vector3(-0.012, 0.004, 0.0), _mat_gunmetal())
	_box(root, Vector3(0.009, 0.016, 0.022), pos + Vector3(0.012, 0.004, 0.0), _mat_gunmetal())
	_box(root, Vector3(0.0035, 0.0045, 0.003), pos + Vector3(-0.012, 0.006, 0.0115), _mat_sight_dot(dot_col), Vector3.ZERO, true)
	_box(root, Vector3(0.0035, 0.0045, 0.003), pos + Vector3(0.012, 0.006, 0.0115), _mat_sight_dot(dot_col), Vector3.ZERO, true)

static func _add_slide_serrations(slide: Node3D, z_start: float, count: int, spacing: float, y_pos: float, width: float, height: float) -> void:
	for i: int in range(count):
		_box(slide, Vector3(width, height, 0.006), Vector3(0.0, y_pos, z_start + float(i) * spacing), _mat_matte_black())

static func build(w: WeaponResource, disable_shadows: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	# Anodized receiver body vs matte polymer grips vs bright brushed steel accents
	var body_m: StandardMaterial3D = _get_mat(w.model_color, 0.33, 0.64, false, "metal")
	var acc_m: StandardMaterial3D = _get_mat(w.accent_color, 0.28, 0.62, false, "metal")
	var glow_m: StandardMaterial3D = _mat_glow(w.accent_color.lightened(0.22))

	match w.id:
		"vandal":
			_build_vandal(root, body_m, acc_m, glow_m)
		"phantom":
			_build_phantom(root, body_m, acc_m, glow_m)
		"guardian":
			_build_guardian(root, body_m, acc_m, glow_m)
		"bulldog":
			_build_bulldog(root, body_m, acc_m, glow_m)
		"operator":
			_build_operator(root, body_m, acc_m, glow_m)
		"marshal":
			_build_marshal(root, body_m, acc_m, glow_m)
		"outlaw":
			_build_outlaw(root, body_m, acc_m, glow_m)
		"spectre":
			_build_spectre(root, body_m, acc_m, glow_m)
		"stinger":
			_build_stinger(root, body_m, acc_m, glow_m)
		"classic":
			_build_classic(root, body_m, acc_m, glow_m)
		"ghost":
			_build_ghost(root, body_m, acc_m, glow_m)
		"sheriff":
			_build_sheriff(root, body_m, acc_m, glow_m)
		"frenzy":
			_build_frenzy(root, body_m, acc_m, glow_m)
		"shorty":
			_build_shorty(root, body_m, acc_m, glow_m)
		"bucky":
			_build_bucky(root, body_m, acc_m, glow_m)
		"judge":
			_build_judge(root, body_m, acc_m, glow_m)
		"ares":
			_build_ares(root, body_m, acc_m, glow_m)
		"odin":
			_build_odin(root, body_m, acc_m, glow_m)
		"knife":
			_build_knife(root, body_m, acc_m, glow_m)
		_:
			_build_vandal(root, body_m, acc_m, glow_m)

	if disable_shadows:
		_disable_shadows_recursive(root)
	return root

static func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c: Node in n.get_children():
		_disable_shadows_recursive(c)

static func _add_reflex_optic(root: Node3D, pos: Vector3, acc_m: Material, lens_col: Color) -> void:
	# Sleek low-profile open-frame holo/reflex sight (matte gunmetal hood, hairline accent brow)
	_box(root, Vector3(0.038, 0.010, 0.072), pos, _mat_matte_black())
	_box(root, Vector3(0.040, 0.004, 0.018), pos + Vector3(0.0, 0.003, 0.022), _mat_brushed_steel())
	_box(root, Vector3(0.0045, 0.029, 0.038), pos + Vector3(-0.017, 0.018, -0.004), _mat_matte_black())
	_box(root, Vector3(0.0045, 0.029, 0.038), pos + Vector3(0.017, 0.018, -0.004), _mat_matte_black())
	_box(root, Vector3(0.039, 0.005, 0.040), pos + Vector3(0.0, 0.033, -0.004), _mat_gunmetal())
	_box(root, Vector3(0.040, 0.0028, 0.008), pos + Vector3(0.0, 0.0335, -0.021), acc_m)
	# Subtle bevel top cap so sky light breaks across the hood cleanly
	_box(root, Vector3(0.026, 0.0025, 0.034), pos + Vector3(0.0, 0.036, -0.004), _mat_matte_black())
	# Crisp coated optic glass + subtle warm-red reticle dot
	_box(root, Vector3(0.029, 0.025, 0.003), pos + Vector3(0.0, 0.018, -0.014), _mat_lens(lens_col), Vector3.ZERO, true)
	_box(root, Vector3(0.0035, 0.0035, 0.0035), pos + Vector3(0.0, 0.018, -0.010), _mat_sight_dot(Color(1.0, 0.34, 0.28)), Vector3.ZERO, true)

static func _add_scope(root: Node3D, pos: Vector3, length: float, r_bell: float, acc_m: Material, lens_tint: Color) -> void:
	# Dual machined mount rings with brushed clamp bolts
	_box(root, Vector3(0.036, 0.038, 0.024), pos + Vector3(0, -0.024, length * 0.22), _mat_matte_black())
	_box(root, Vector3(0.036, 0.038, 0.024), pos + Vector3(0, -0.024, -length * 0.20), _mat_matte_black())
	_box(root, Vector3(0.042, 0.008, 0.014), pos + Vector3(0, -0.020, length * 0.22), _mat_brushed_steel())
	_box(root, Vector3(0.042, 0.008, 0.014), pos + Vector3(0, -0.020, -length * 0.20), _mat_brushed_steel())
	# Main tube + stepped magnification collar
	_cyl(root, 0.020, 0.020, length * 0.65, pos, _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.0235, 0.0235, 0.030, pos + Vector3(0, 0, length * 0.16), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	# Front flared objective bell + anodized sunshade rim + brushed inner bezel
	_cyl(root, r_bell, 0.021, length * 0.28, pos + Vector3(0, 0, -length * 0.36), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, r_bell * 1.045, r_bell * 1.045, 0.018, pos + Vector3(0, 0, -length * 0.49), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, r_bell * 0.94, r_bell * 0.94, 0.006, pos + Vector3(0, 0, -length * 0.498), _mat_brushed_steel(), Vector3(90, 0, 0), 10)
	# Rear eyepiece bell + ocular ring
	_cyl(root, 0.021, 0.026, length * 0.24, pos + Vector3(0, 0, length * 0.34), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.0275, 0.0275, 0.012, pos + Vector3(0, 0, length * 0.45), _mat_dark_polymer(), Vector3(90, 0, 0), 10)
	# Turret dials with brushed top caps
	_cyl(root, 0.010, 0.010, 0.018, pos + Vector3(0, 0.026, 0.0), acc_m, Vector3.ZERO, 8)
	_cyl(root, 0.007, 0.007, 0.004, pos + Vector3(0, 0.036, 0.0), _mat_brushed_steel(), Vector3.ZERO, 8)
	_cyl(root, 0.010, 0.010, 0.018, pos + Vector3(0.026, 0.0, 0.0), acc_m, Vector3(0, 0, 90), 8)
	# Coated objective glass
	_cyl(root, r_bell * 0.85, r_bell * 0.85, 0.003, pos + Vector3(0, 0, -length * 0.502), _mat_lens(lens_tint), Vector3(90, 0, 0), 10, true)

static func _add_skeleton_stock(root: Node3D, start_z: float, length: float, acc_m: Material, body_m: Material) -> void:
	# Hinge block & steel pin joining stock cleanly to receiver
	_box(root, Vector3(0.044, 0.056, 0.028), Vector3(0, 0.008, start_z + 0.008), _mat_gunmetal())
	_cyl(root, 0.007, 0.007, 0.050, Vector3(0.0, 0.014, start_z + 0.008), _mat_brushed_steel(), Vector3(0, 0, 90), 6)
	# Upper comb bar
	_box(root, Vector3(0.036, 0.028, length), Vector3(0, 0.022, start_z + length * 0.5), body_m, Vector3(-2, 0, 0))
	# Angled lower strut
	_box(root, Vector3(0.030, 0.020, length * 0.92), Vector3(0, -0.026, start_z + length * 0.46), _mat_matte_black(), Vector3(14, 0, 0))
	# Rubber buttpad + raised anodized cheek plate
	_box(root, Vector3(0.044, 0.118, 0.028), Vector3(0, -0.018, start_z + length + 0.01), _mat_dark_polymer())
	_box(root, Vector3(0.040, 0.016, length * 0.52), Vector3(0, 0.038, start_z + length * 0.52), acc_m)

static func _add_pistol_grip(root: Node3D, pos: Vector3, mat: Material, h: float = 0.115, tilt: float = 16.0) -> void:
	_box(root, Vector3(0.036, h, 0.052), pos, mat, Vector3(tilt, 0, 0))
	# Subtle machined backstrap inlay for silhouette depth
	_box(root, Vector3(0.032, h * 0.72, 0.010), pos + Vector3(0, -h * 0.06, 0.024), _mat_gunmetal(), Vector3(tilt, 0, 0))
	# Trigger guard frame + brushed trigger shoe
	_box(root, Vector3(0.016, 0.008, 0.068), pos + Vector3(0, h * 0.34, -0.046), _mat_matte_black())
	_box(root, Vector3(0.016, 0.032, 0.009), pos + Vector3(0, h * 0.48, -0.076), _mat_matte_black())
	_box(root, Vector3(0.008, 0.024, 0.007), pos + Vector3(0, h * 0.48, -0.036), _mat_brushed_steel(), Vector3(-16, 0, 0))

# ==================== SIGNATURE RIFLES ====================

static func _build_vandal(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Angular AK-inspired chassis with chamfered anodized receiver, polymer grip & coral trim
	_box(root, Vector3(0.058, 0.064, 0.32), Vector3(0, 0.010, 0.0), body_m)
	# Lower machined receiver bevel step + rear sling cap
	_box(root, Vector3(0.050, 0.014, 0.30), Vector3(0, -0.024, 0.0), _mat_matte_black())
	# Sloped top dust cover, angled highlight chamfers & ribbed picatinny rail
	_box(root, Vector3(0.044, 0.024, 0.285), Vector3(0, 0.052, 0.01), _mat_gunmetal(), Vector3(1.5, 0, 0))
	_add_receiver_chamfers(root, 0.285, 0.024, 0.048, 0.01, _mat_brushed_steel(), 0.014)
	_box(root, Vector3(0.024, 0.009, 0.255), Vector3(0, 0.069, -0.02), _mat_matte_black())
	_add_rail_teeth(root, 0.04, 4, 0.052, 0.075, 0.024)
	# Crisp selector/pin rivet accent & framed angular side trim (no floating neon brick!)
	_box(root, Vector3(0.062, 0.018, 0.235), Vector3(0, 0.022, -0.035), _mat_matte_black())
	_box(root, Vector3(0.064, 0.010, 0.215), Vector3(0, 0.022, -0.038), acc_m)
	_box(root, Vector3(0.065, 0.004, 0.052), Vector3(0, 0.022, 0.042), glow_m, Vector3.ZERO, true)
	_box(root, Vector3(0.062, 0.008, 0.008), Vector3(0, 0.004, 0.095), _mat_brushed_steel())
	_box(root, Vector3(0.062, 0.008, 0.008), Vector3(0, 0.004, -0.075), _mat_brushed_steel())
	# Reciprocating bolt / brushed steel charging handle
	var slide: MeshInstance3D = _box(root, Vector3(0.024, 0.014, 0.075), Vector3(0.035, 0.032, -0.02), _mat_brushed_steel())
	# Long angular vented handguard with recessed slot contrast
	_box(root, Vector3(0.052, 0.058, 0.28), Vector3(0, 0.012, -0.29), _mat_matte_black())
	_add_receiver_chamfers(root, 0.26, 0.023, 0.040, -0.29, _mat_gunmetal(), 0.012)
	_box(root, Vector3(0.056, 0.012, 0.22), Vector3(0, 0.030, -0.28), body_m)
	for i: int in range(3):
		_box(root, Vector3(0.058, 0.012, 0.024), Vector3(0, 0.008, -0.22 - float(i) * 0.062), acc_m)
		_box(root, Vector3(0.056, 0.008, 0.018), Vector3(0, 0.008, -0.25 - float(i) * 0.062), _mat_bore())
	# Gas tube, ribbed barrel & dark bore cap
	_cyl(root, 0.011, 0.011, 0.26, Vector3(0, 0.046, -0.40), _mat_gunmetal())
	_cyl(root, 0.012, 0.014, 0.30, Vector3(0, 0.016, -0.52), _mat_matte_black())
	# Iconic angled AK muzzle brake with recessed bore & brushed collar
	_cyl(root, 0.018, 0.016, 0.068, Vector3(0, 0.016, -0.68), _mat_gunmetal())
	_cyl(root, 0.017, 0.017, 0.010, Vector3(0, 0.016, -0.648), _mat_brushed_steel())
	_box(root, Vector3(0.032, 0.038, 0.014), Vector3(0, 0.016, -0.69), acc_m)
	_cyl(root, 0.008, 0.008, 0.006, Vector3(0, 0.016, -0.715), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Distinct front sight tower with crisp warm tritium post + open rear notch sight
	_box(root, Vector3(0.016, 0.054, 0.022), Vector3(0, 0.054, -0.60), _mat_matte_black())
	_box(root, Vector3(0.005, 0.018, 0.005), Vector3(0, 0.070, -0.60), _mat_sight_dot(Color(1.0, 0.72, 0.42)), Vector3.ZERO, true)
	_add_rear_notch_sight(root, Vector3(0, 0.076, 0.098), Color(1.0, 0.88, 0.68))
	# Curved iconic 25-round waffle magazine (seamless 2-segment curve)
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.020, -0.14)
	_box(mag_pivot, Vector3(0.032, 0.095, 0.058), Vector3(0, -0.042, -0.008), _mat_dark_polymer(), Vector3(14, 0, 0))
	_box(mag_pivot, Vector3(0.030, 0.090, 0.054), Vector3(0, -0.114, -0.036), acc_m, Vector3(30, 0, 0))
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.065, 0.095), _mat_dark_polymer(), 0.118, 18.0)
	_add_skeleton_stock(root, 0.155, 0.25, acc_m, body_m)

	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.016, -0.74))
	root.set_meta("grip_pos", Vector3(0, -0.07, 0.09))
	root.set_meta("foregrip_pos", Vector3(0, -0.025, -0.29))

static func _build_phantom(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Sleek futuristic suppressed rifle (slate carbon + ice-cyan trim + reflex optic)
	_box(root, Vector3(0.054, 0.072, 0.34), Vector3(0, 0.014, 0.0), body_m)
	_add_receiver_chamfers(root, 0.33, 0.024, 0.046, 0.0, _mat_gunmetal(), 0.014)
	# Flat continuous tactical top rail + picatinny teeth
	_box(root, Vector3(0.030, 0.014, 0.56), Vector3(0, 0.058, -0.13), _mat_matte_black())
	_add_rail_teeth(root, -0.12, 4, 0.065, 0.067, 0.028)
	# Crisp cyan side trim accent line & restrained inlay
	_box(root, Vector3(0.060, 0.010, 0.30), Vector3(0, 0.028, -0.02), acc_m)
	_box(root, Vector3(0.061, 0.005, 0.085), Vector3(0, 0.028, 0.08), glow_m, Vector3.ZERO, true)
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.014, 0.065), Vector3(0.032, 0.036, 0.02), _mat_brushed_steel())
	# Angular shrouded fore-end
	_box(root, Vector3(0.050, 0.062, 0.25), Vector3(0, 0.018, -0.28), _mat_gunmetal())
	_box(root, Vector3(0.054, 0.012, 0.22), Vector3(0, 0.036, -0.28), acc_m)
	# Angled polymer foregrip
	_box(root, Vector3(0.030, 0.044, 0.090), Vector3(0, -0.026, -0.26), _mat_dark_polymer(), Vector3(-22, 0, 0))
	# Signature long fluted integrated suppressor with recessed bore
	_cyl(root, 0.021, 0.022, 0.36, Vector3(0, 0.020, -0.54), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.023, 0.023, 0.024, Vector3(0, 0.020, -0.44), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, 0.0225, 0.0225, 0.012, Vector3(0, 0.020, -0.56), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.023, 0.023, 0.018, Vector3(0, 0.020, -0.68), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, 0.010, 0.010, 0.006, Vector3(0, 0.020, -0.720), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Sleek compact reflex sight
	_add_reflex_optic(root, Vector3(0, 0.068, 0.02), acc_m, Color(0.24, 0.80, 1.0, 0.56))
	# Straight sleek 30-round mag with window stripe
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.022, -0.13)
	_box(mag_pivot, Vector3(0.030, 0.165, 0.058), Vector3(0, -0.075, 0.0), _mat_dark_polymer(), Vector3(-6, 0, 0))
	_box(mag_pivot, Vector3(0.033, 0.065, 0.016), Vector3(0, -0.072, -0.004), acc_m, Vector3(-6, 0, 0))
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.062, 0.10), _mat_dark_polymer(), 0.115, 16.0)
	# Telescoping crane stock
	_cyl(root, 0.015, 0.015, 0.22, Vector3(0, 0.022, 0.26), _mat_brushed_steel())
	_box(root, Vector3(0.044, 0.104, 0.095), Vector3(0, 0.002, 0.31), body_m)
	_box(root, Vector3(0.048, 0.110, 0.024), Vector3(0, 0.002, 0.36), _mat_dark_polymer())
	_box(root, Vector3(0.046, 0.014, 0.088), Vector3(0, 0.048, 0.31), acc_m)

	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -0.74))
	root.set_meta("grip_pos", Vector3(0, -0.065, 0.10))
	root.set_meta("foregrip_pos", Vector3(0, -0.030, -0.26))

static func _build_guardian(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.054, 0.068, 0.36), Vector3(0, 0.013, 0.0), body_m)
	_add_receiver_chamfers(root, 0.35, 0.024, 0.044, 0.0, _mat_gunmetal(), 0.014)
	_box(root, Vector3(0.059, 0.012, 0.34), Vector3(0, 0.028, -0.04), acc_m)
	_box(root, Vector3(0.028, 0.012, 0.50), Vector3(0, 0.055, -0.10), _mat_matte_black())
	_add_rail_teeth(root, -0.10, 4, 0.068, 0.063, 0.026)
	var slide: MeshInstance3D = _box(root, Vector3(0.022, 0.014, 0.07), Vector3(0.034, 0.032, 0.01), _mat_brushed_steel())
	# Long sleek DMR handguard & precision heavy barrel with cooling rings
	_box(root, Vector3(0.046, 0.052, 0.36), Vector3(0, 0.016, -0.34), _mat_matte_black())
	_box(root, Vector3(0.050, 0.010, 0.32), Vector3(0, 0.032, -0.34), acc_m)
	_cyl(root, 0.013, 0.014, 0.44, Vector3(0, 0.018, -0.60), _mat_brushed_steel())
	_cyl(root, 0.016, 0.016, 0.020, Vector3(0, 0.018, -0.58), _mat_gunmetal())
	_cyl(root, 0.016, 0.016, 0.020, Vector3(0, 0.018, -0.70), _mat_gunmetal())
	_box(root, Vector3(0.030, 0.030, 0.065), Vector3(0, 0.018, -0.82), acc_m) # Compensator
	_cyl(root, 0.008, 0.008, 0.006, Vector3(0, 0.018, -0.854), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_add_reflex_optic(root, Vector3(0, 0.064, 0.03), acc_m, Color(1.0, 0.86, 0.32, 0.52))
	_box(root, Vector3(0.005, 0.016, 0.005), Vector3(0, 0.052, -0.78), _mat_sight_dot(Color(1.0, 0.88, 0.52)), Vector3.ZERO, true)
	_box(root, Vector3(0.060, 0.006, 0.075), Vector3(0, 0.028, 0.06), glow_m, Vector3.ZERO, true)
	# Short 12-round precision mag
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.024, -0.13)
	_box(mag_pivot, Vector3(0.028, 0.112, 0.056), Vector3(0, -0.050, 0.0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.030, 0.016, 0.058), Vector3(0, -0.104, 0.0), acc_m)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.062, 0.105), _mat_dark_polymer(), 0.115, 17.0)
	_add_skeleton_stock(root, 0.175, 0.28, acc_m, body_m)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.018, -0.86))
	root.set_meta("grip_pos", Vector3(0, -0.065, 0.105))
	root.set_meta("foregrip_pos", Vector3(0, -0.015, -0.32))

static func _build_bulldog(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Iconic compact futuristic bullpup silhouette (magazine behind pistol grip)
	_box(root, Vector3(0.064, 0.088, 0.48), Vector3(0, 0.010, 0.06), body_m)
	_box(root, Vector3(0.068, 0.018, 0.42), Vector3(0, 0.036, 0.04), acc_m)
	# Ejection port accent behind grip
	_box(root, Vector3(0.008, 0.020, 0.058), Vector3(0.033, 0.024, 0.15), _mat_brushed_steel())
	# Elevated carry-rail bridge with reflex optic
	_box(root, Vector3(0.036, 0.026, 0.032), Vector3(0, 0.062, 0.06), _mat_matte_black())
	_box(root, Vector3(0.036, 0.026, 0.032), Vector3(0, 0.062, -0.12), _mat_matte_black())
	_box(root, Vector3(0.034, 0.016, 0.30), Vector3(0, 0.078, -0.03), _mat_gunmetal())
	_add_reflex_optic(root, Vector3(0, 0.088, -0.02), acc_m, Color(0.55, 0.96, 0.45, 0.52))
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.060), Vector3(0.036, 0.032, -0.04), _mat_brushed_steel())
	# Stubby barrel + compensator + bore + angled front grip
	_cyl(root, 0.014, 0.015, 0.24, Vector3(0, 0.018, -0.28), _mat_matte_black())
	_box(root, Vector3(0.032, 0.036, 0.055), Vector3(0, 0.018, -0.39), acc_m)
	_cyl(root, 0.008, 0.008, 0.006, Vector3(0, 0.018, -0.418), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_box(root, Vector3(0.032, 0.072, 0.040), Vector3(0, -0.052, -0.16), _mat_dark_polymer(), Vector3(-12, 0, 0))
	_box(root, Vector3(0.070, 0.006, 0.070), Vector3(0, 0.036, -0.08), glow_m, Vector3.ZERO, true)
	# Rear bullpup mag behind grip
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.032, 0.19)
	_box(mag_pivot, Vector3(0.034, 0.155, 0.062), Vector3(0, -0.068, 0.0), _mat_dark_polymer(), Vector3(-8, 0, 0))
	_box(mag_pivot, Vector3(0.036, 0.018, 0.064), Vector3(0, -0.145, -0.010), acc_m)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.062, 0.03), _mat_dark_polymer(), 0.11, 14.0)
	_box(root, Vector3(0.066, 0.112, 0.032), Vector3(0, 0.004, 0.31), _mat_dark_polymer())
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.018, -0.44))
	root.set_meta("grip_pos", Vector3(0, -0.065, 0.03))
	root.set_meta("foregrip_pos", Vector3(0, -0.052, -0.16))

# ==================== SNIPER RIFLES ====================

static func _build_operator(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Massive anti-materiel sniper (black chassis + gold trim + huge scope + giant brake)
	_box(root, Vector3(0.072, 0.095, 0.44), Vector3(0, 0.012, 0.0), body_m)
	_box(root, Vector3(0.076, 0.016, 0.38), Vector3(0, 0.032, -0.02), acc_m)
	_box(root, Vector3(0.078, 0.006, 0.11), Vector3(0, 0.032, 0.04), glow_m, Vector3.ZERO, true)
	var slide: MeshInstance3D = _box(root, Vector3(0.028, 0.018, 0.095), Vector3(0.044, 0.040, 0.04), _mat_brushed_steel())
	# Heavy vented fore-end & folded bipod
	_box(root, Vector3(0.064, 0.076, 0.34), Vector3(0, 0.016, -0.34), _mat_matte_black())
	_box(root, Vector3(0.068, 0.014, 0.28), Vector3(0, 0.038, -0.34), acc_m)
	_cyl(root, 0.009, 0.009, 0.26, Vector3(-0.036, -0.028, -0.44), _mat_brushed_steel())
	_cyl(root, 0.009, 0.009, 0.26, Vector3(0.036, -0.028, -0.44), _mat_brushed_steel())
	# Long heavy fluted barrel + reinforcing collar + massive 2-chamber brake + dark bore
	_cyl(root, 0.017, 0.021, 0.62, Vector3(0, 0.020, -0.68), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.022, 0.022, 0.024, Vector3(0, 0.020, -0.62), acc_m, Vector3(90, 0, 0), 10)
	_box(root, Vector3(0.056, 0.048, 0.13), Vector3(0, 0.020, -1.00), _mat_matte_black())
	_box(root, Vector3(0.060, 0.012, 0.025), Vector3(0, 0.020, -1.02), acc_m)
	_box(root, Vector3(0.060, 0.012, 0.025), Vector3(0, 0.020, -0.97), acc_m)
	_cyl(root, 0.012, 0.012, 0.006, Vector3(0, 0.020, -1.066), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Oversized dual-zoom scope
	_add_scope(root, Vector3(0, 0.104, -0.05), 0.44, 0.034, acc_m, Color(0.28, 0.72, 1.0, 0.68))
	# Heavy box mag with subtle gold ammo stripe
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.036, -0.14)
	_box(mag_pivot, Vector3(0.046, 0.135, 0.095), Vector3(0, -0.060, 0.0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.049, 0.030, 0.018), Vector3(0, -0.055, -0.018), _mat_brass())
	_box(mag_pivot, Vector3(0.048, 0.018, 0.098), Vector3(0, -0.124, 0.0), acc_m)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.072, 0.115), _mat_dark_polymer(), 0.12, 14.0)
	_add_skeleton_stock(root, 0.21, 0.30, acc_m, body_m)
	_box(root, Vector3(0.050, 0.028, 0.14), Vector3(0, 0.056, 0.35), _mat_dark_polymer())
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -1.08))
	root.set_meta("grip_pos", Vector3(0, -0.072, 0.115))
	root.set_meta("foregrip_pos", Vector3(0, -0.024, -0.32))

static func _build_marshal(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Sleek lever-action sniper (brushed steel + teal accent + walnut stock + trigger lever)
	_box(root, Vector3(0.052, 0.068, 0.34), Vector3(0, 0.012, 0.0), body_m)
	_box(root, Vector3(0.055, 0.012, 0.24), Vector3(0, 0.026, -0.02), acc_m)
	# Brass side loading gate
	_box(root, Vector3(0.006, 0.022, 0.052), Vector3(0.027, 0.004, -0.04), _mat_brass())
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.075), Vector3(0.032, 0.030, 0.02), _mat_brushed_steel())
	# Slim walnut forend & long slender brushed barrel + tube mag + bore
	_box(root, Vector3(0.044, 0.046, 0.28), Vector3(0, 0.010, -0.29), _mat_wood_grip())
	_box(root, Vector3(0.048, 0.050, 0.018), Vector3(0, 0.012, -0.42), acc_m) # Forend band
	_cyl(root, 0.011, 0.013, 0.56, Vector3(0, 0.022, -0.58), _mat_brushed_steel(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.007, 0.007, 0.006, Vector3(0, 0.022, -0.861), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_cyl(root, 0.010, 0.010, 0.42, Vector3(0, 0.002, -0.49), _mat_matte_black(), Vector3(90, 0, 0), 8) # Tube mag
	_add_scope(root, Vector3(0, 0.092, -0.03), 0.34, 0.028, acc_m, Color(0.24, 0.90, 0.72, 0.68))
	_box(root, Vector3(0.004, 0.012, 0.005), Vector3(0, 0.037, -0.82), _mat_sight_dot(Color(0.55, 1.0, 0.88)), Vector3.ZERO, true)
	# Iconic lever-action loop
	_box(root, Vector3(0.018, 0.010, 0.11), Vector3(0, -0.068, 0.06), _mat_brushed_steel(), Vector3(12, 0, 0))
	_box(root, Vector3(0.018, 0.042, 0.012), Vector3(0, -0.045, 0.01), _mat_brushed_steel())
	# Sleek walnut stock + dark rubber buttpad
	_box(root, Vector3(0.042, 0.072, 0.28), Vector3(0, -0.012, 0.30), _mat_wood_grip(), Vector3(9, 0, 0))
	_box(root, Vector3(0.046, 0.098, 0.024), Vector3(0, -0.026, 0.44), _mat_dark_polymer())
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.022, -0.88))
	root.set_meta("grip_pos", Vector3(0, -0.045, 0.14))
	root.set_meta("foregrip_pos", Vector3(0, -0.014, -0.28))

static func _build_outlaw(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Wide double-barrel break-action heavy sniper
	_box(root, Vector3(0.074, 0.082, 0.30), Vector3(0, 0.014, 0.02), body_m)
	_box(root, Vector3(0.078, 0.018, 0.26), Vector3(0, 0.028, 0.0), acc_m)
	# Brushed break-action release lever on top tang
	_box(root, Vector3(0.014, 0.010, 0.056), Vector3(0, 0.058, 0.13), _mat_brushed_steel())
	# Twin side-by-side heavy barrels + hollow dark bores
	_cyl(root, 0.017, 0.018, 0.68, Vector3(-0.019, 0.022, -0.44), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.017, 0.018, 0.68, Vector3(0.019, 0.022, -0.44), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.011, 0.011, 0.006, Vector3(-0.019, 0.022, -0.781), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_cyl(root, 0.011, 0.011, 0.006, Vector3(0.019, 0.022, -0.781), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Top barrel rib + muzzle band + walnut forend
	_box(root, Vector3(0.012, 0.008, 0.62), Vector3(0, 0.038, -0.42), _mat_matte_black())
	_box(root, Vector3(0.076, 0.044, 0.046), Vector3(0, 0.022, -0.74), acc_m)
	_box(root, Vector3(0.074, 0.056, 0.22), Vector3(0, -0.002, -0.24), _mat_wood_grip())
	_add_scope(root, Vector3(0, 0.100, -0.04), 0.36, 0.030, acc_m, Color(1.0, 0.56, 0.28, 0.66))
	_add_pistol_grip(root, Vector3(0, -0.068, 0.12), _mat_dark_polymer(), 0.115, 16.0)
	_add_skeleton_stock(root, 0.16, 0.28, acc_m, body_m)
	root.set_meta("muzzle_pos", Vector3(0, 0.022, -0.80))
	root.set_meta("grip_pos", Vector3(0, -0.068, 0.12))
	root.set_meta("foregrip_pos", Vector3(0, -0.026, -0.25))

# ==================== SMGs ====================

static func _build_spectre(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.056, 0.074, 0.28), Vector3(0, 0.013, 0.0), body_m)
	_add_receiver_chamfers(root, 0.27, 0.025, 0.047, 0.0, _mat_gunmetal(), 0.013)
	_box(root, Vector3(0.062, 0.014, 0.26), Vector3(0, 0.032, -0.02), acc_m)
	_box(root, Vector3(0.028, 0.010, 0.24), Vector3(0, 0.058, -0.02), _mat_matte_black())
	_add_rail_teeth(root, -0.07, 3, 0.045, 0.065, 0.026)
	_box(root, Vector3(0.063, 0.005, 0.06), Vector3(0, 0.032, 0.06), glow_m, Vector3.ZERO, true)
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.05), Vector3(0.032, 0.036, -0.08), _mat_brushed_steel())
	# Thick cylindrical ribbed SMG suppressor with recessed bore
	_cyl(root, 0.022, 0.022, 0.26, Vector3(0, 0.018, -0.26), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.0235, 0.0235, 0.014, Vector3(0, 0.018, -0.21), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.024, 0.024, 0.020, Vector3(0, 0.018, -0.34), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, 0.010, 0.010, 0.006, Vector3(0, 0.018, -0.391), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Vertical forward grip
	_box(root, Vector3(0.026, 0.080, 0.034), Vector3(0, -0.052, -0.14), _mat_dark_polymer())
	_add_reflex_optic(root, Vector3(0, 0.066, 0.02), acc_m, Color(0.28, 0.90, 1.0, 0.54))
	# Slim curved SMG mag
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.022, -0.06)
	_box(mag_pivot, Vector3(0.026, 0.165, 0.042), Vector3(0, -0.075, 0.0), _mat_dark_polymer(), Vector3(-10, 0, 0))
	_box(mag_pivot, Vector3(0.028, 0.018, 0.044), Vector3(0, -0.155, -0.014), acc_m, Vector3(-10, 0, 0))
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.060, 0.085), _mat_dark_polymer(), 0.11, 14.0)
	_add_skeleton_stock(root, 0.135, 0.20, acc_m, _mat_gunmetal())
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.018, -0.41))
	root.set_meta("grip_pos", Vector3(0, -0.060, 0.085))
	root.set_meta("foregrip_pos", Vector3(0, -0.052, -0.14))

static func _build_stinger(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.058, 0.082, 0.26), Vector3(0, 0.016, 0.0), body_m)
	_box(root, Vector3(0.062, 0.020, 0.20), Vector3(0, 0.030, -0.03), acc_m)
	# Subtle side cooling ribs
	_box(root, Vector3(0.061, 0.010, 0.016), Vector3(0, 0.008, -0.06), _mat_matte_black())
	_box(root, Vector3(0.061, 0.010, 0.016), Vector3(0, 0.008, -0.10), _mat_matte_black())
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.045), Vector3(0.033, 0.040, -0.07), _mat_brushed_steel())
	_cyl(root, 0.014, 0.016, 0.17, Vector3(0, 0.018, -0.21), _mat_matte_black())
	_cyl(root, 0.008, 0.008, 0.006, Vector3(0, 0.018, -0.296), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_box(root, Vector3(0.036, 0.032, 0.08), Vector3(0, -0.026, -0.11), _mat_dark_polymer(), Vector3(-16, 0, 0))
	_add_reflex_optic(root, Vector3(0, 0.064, 0.02), acc_m, Color(1.0, 0.56, 0.22, 0.54))
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.024, -0.05)
	_box(mag_pivot, Vector3(0.024, 0.15, 0.038), Vector3(0, -0.068, 0.0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.026, 0.016, 0.040), Vector3(0, -0.142, 0.0), acc_m)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.058, 0.08), _mat_dark_polymer(), 0.105, 13.0)
	_cyl(root, 0.011, 0.011, 0.030, Vector3(0.0, 0.022, 0.132), _mat_gunmetal())
	_cyl(root, 0.008, 0.008, 0.18, Vector3(0.0, 0.022, 0.21), _mat_brushed_steel())
	_box(root, Vector3(0.034, 0.072, 0.018), Vector3(0, 0.008, 0.30), _mat_dark_polymer())
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.018, -0.31))
	root.set_meta("grip_pos", Vector3(0, -0.060, 0.08))
	root.set_meta("foregrip_pos", Vector3(0, -0.030, -0.11))

# ==================== SHOTGUNS ====================

static func _build_bucky(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.064, 0.082, 0.30), Vector3(0, 0.012, 0.0), body_m)
	# Side shell saddle with twin gleaming brass shotgun shells
	_box(root, Vector3(0.068, 0.016, 0.12), Vector3(0.0, 0.020, -0.02), acc_m)
	_cyl(root, 0.008, 0.008, 0.050, Vector3(-0.038, 0.014, -0.04), _mat_brass(), Vector3(0, 0, 0), 8)
	_cyl(root, 0.008, 0.008, 0.050, Vector3(-0.038, 0.014, 0.00), _mat_brass(), Vector3(0, 0, 0), 8)
	# Heavy barrel + choke rim + dark bore + lower tube magazine + front brass bead sight
	_cyl(root, 0.019, 0.020, 0.56, Vector3(0, 0.028, -0.38), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.022, 0.022, 0.022, Vector3(0, 0.028, -0.65), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.013, 0.013, 0.006, Vector3(0, 0.028, -0.662), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_box(root, Vector3(0.006, 0.008, 0.006), Vector3(0, 0.051, -0.635), _mat_sight_dot(Color(1.0, 0.80, 0.36)), Vector3.ZERO, true)
	_cyl(root, 0.016, 0.016, 0.46, Vector3(0, -0.008, -0.34), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	# Animated ribbed walnut pump forend with steel action bar
	var pump: Node3D = Node3D.new()
	pump.position = Vector3(0, -0.012, -0.30)
	_box(pump, Vector3(0.056, 0.054, 0.16), Vector3(0, 0, 0), _mat_wood_grip())
	for i: int in range(3):
		_box(pump, Vector3(0.060, 0.056, 0.014), Vector3(0, 0, -0.045 + float(i) * 0.045), _mat_dark_polymer())
	_box(pump, Vector3(0.008, 0.010, 0.14), Vector3(0.029, 0.018, 0.08), _mat_brushed_steel())
	root.add_child(pump)

	_add_pistol_grip(root, Vector3(0, -0.064, 0.11), _mat_dark_polymer(), 0.112, 20.0)
	_box(root, Vector3(0.048, 0.080, 0.25), Vector3(0, -0.020, 0.26), _mat_wood_grip(), Vector3(11, 0, 0))
	_box(root, Vector3(0.052, 0.104, 0.026), Vector3(0, -0.036, 0.38), _mat_dark_polymer())
	root.set_meta("pump_node", pump)
	root.set_meta("muzzle_pos", Vector3(0, 0.028, -0.68))
	root.set_meta("grip_pos", Vector3(0, -0.064, 0.11))
	root.set_meta("foregrip_pos", Vector3(0, -0.020, -0.30))

static func _build_judge(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.072, 0.092, 0.36), Vector3(0, 0.014, 0.0), body_m)
	_box(root, Vector3(0.076, 0.018, 0.34), Vector3(0, 0.042, -0.04), acc_m)
	# Heavy vented shroud with cooling ribs + wide barrel + bore
	_box(root, Vector3(0.064, 0.074, 0.28), Vector3(0, 0.018, -0.30), _mat_matte_black())
	for i: int in range(3):
		_box(root, Vector3(0.068, 0.016, 0.022), Vector3(0, 0.022, -0.22 - float(i) * 0.072), _mat_gunmetal())
	_cyl(root, 0.024, 0.024, 0.34, Vector3(0, 0.020, -0.44), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.015, 0.015, 0.006, Vector3(0, 0.020, -0.611), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Crisp front bead
	_box(root, Vector3(0.007, 0.012, 0.008), Vector3(0, 0.056, -0.41), _mat_sight_dot(Color(1.0, 0.45, 0.32)), Vector3.ZERO, true)
	# Unmistakable rotating drum magazine with brushed center hub
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.058, -0.14)
	_cyl(mag_pivot, 0.068, 0.068, 0.088, Vector3(0, -0.020, 0), _mat_dark_polymer(), Vector3(90, 0, 0), 12)
	_cyl(mag_pivot, 0.042, 0.042, 0.094, Vector3(0, -0.020, 0), acc_m, Vector3(90, 0, 0), 10)
	_cyl(mag_pivot, 0.018, 0.018, 0.099, Vector3(0, -0.020, 0), _mat_brushed_steel(), Vector3(90, 0, 0), 8)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.066, 0.11), _mat_dark_polymer(), 0.115, 16.0)
	_add_skeleton_stock(root, 0.175, 0.23, acc_m, body_m)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -0.63))
	root.set_meta("grip_pos", Vector3(0, -0.066, 0.11))
	root.set_meta("foregrip_pos", Vector3(0, -0.028, -0.28))

# ==================== MACHINE GUNS ====================

static func _build_ares(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.080, 0.096, 0.40), Vector3(0, 0.014, 0.0), body_m)
	_box(root, Vector3(0.084, 0.016, 0.36), Vector3(0, 0.042, -0.04), acc_m)
	_add_rail_teeth(root, -0.06, 3, 0.062, 0.064, 0.030)
	# Subtle brass ammo belt peeking from feed tray
	_box(root, Vector3(0.022, 0.018, 0.068), Vector3(-0.044, -0.012, -0.10), _mat_brass(), Vector3(0, 0, 14))
	_box(root, Vector3(0.068, 0.072, 0.32), Vector3(0, 0.018, -0.34), _mat_matte_black())
	_cyl(root, 0.016, 0.018, 0.42, Vector3(0, 0.020, -0.58), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_box(root, Vector3(0.040, 0.040, 0.06), Vector3(0, 0.020, -0.78), acc_m)
	_cyl(root, 0.010, 0.010, 0.006, Vector3(0, 0.020, -0.812), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Heavy box mag underneath
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.042, -0.14)
	_box(mag_pivot, Vector3(0.092, 0.118, 0.115), Vector3(0, -0.056, 0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.096, 0.018, 0.118), Vector3(0, -0.088, 0), acc_m)
	root.add_child(mag_pivot)
	_add_reflex_optic(root, Vector3(0, 0.068, 0.04), acc_m, Color(0.55, 0.85, 1.0, 0.52))
	_add_pistol_grip(root, Vector3(0, -0.070, 0.12), _mat_dark_polymer(), 0.12, 16.0)
	_add_skeleton_stock(root, 0.195, 0.25, acc_m, body_m)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -0.83))
	root.set_meta("grip_pos", Vector3(0, -0.070, 0.12))
	root.set_meta("foregrip_pos", Vector3(0, -0.030, -0.32))

static func _build_odin(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.098, 0.112, 0.46), Vector3(0, 0.016, 0.0), body_m)
	_box(root, Vector3(0.104, 0.022, 0.40), Vector3(0, 0.048, -0.04), acc_m)
	_box(root, Vector3(0.106, 0.007, 0.13), Vector3(0, 0.048, -0.10), glow_m, Vector3.ZERO, true)
	# Twin brass ammo belt hint entering side receiver
	_box(root, Vector3(0.026, 0.022, 0.088), Vector3(-0.054, -0.016, -0.11), _mat_brass(), Vector3(0, 0, 12))
	# Twin-layered heavy armored barrel shroud + heat bands + bore
	_box(root, Vector3(0.082, 0.084, 0.36), Vector3(0, 0.020, -0.38), _mat_matte_black())
	_box(root, Vector3(0.088, 0.020, 0.028), Vector3(0, 0.024, -0.30), _mat_gunmetal())
	_box(root, Vector3(0.088, 0.020, 0.028), Vector3(0, 0.024, -0.44), _mat_gunmetal())
	_cyl(root, 0.024, 0.024, 0.44, Vector3(0, 0.022, -0.62), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.030, 0.028, 0.09, Vector3(0, 0.022, -0.86), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, 0.015, 0.015, 0.006, Vector3(0, 0.022, -0.906), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Oversized ammo drum box
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.048, -0.14)
	_box(mag_pivot, Vector3(0.118, 0.132, 0.145), Vector3(0, -0.062, 0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.122, 0.020, 0.148), Vector3(0, -0.095, 0), acc_m)
	root.add_child(mag_pivot)
	_add_reflex_optic(root, Vector3(0, 0.078, 0.03), acc_m, Color(1.0, 0.72, 0.24, 0.52))
	_add_pistol_grip(root, Vector3(0, -0.076, 0.14), _mat_dark_polymer(), 0.125, 16.0)
	_add_skeleton_stock(root, 0.225, 0.27, acc_m, body_m)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.022, -0.92))
	root.set_meta("grip_pos", Vector3(0, -0.076, 0.14))
	root.set_meta("foregrip_pos", Vector3(0, -0.036, -0.34))

# ==================== SIDEARMS ====================

static func _build_classic(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Lower matte polymer frame + rail slot
	_box(root, Vector3(0.034, 0.032, 0.20), Vector3(0, 0.002, -0.02), _mat_dark_polymer())
	# Two-tone chamfered reciprocating slide with crisp rear serrations
	var slide: MeshInstance3D = _box(root, Vector3(0.036, 0.034, 0.21), Vector3(0, 0.032, -0.02), body_m)
	_box(slide, Vector3(0.038, 0.010, 0.14), Vector3(0, 0.006, -0.02), acc_m)
	_add_slide_serrations(slide, 0.056, 3, 0.014, 0.0, 0.039, 0.026)
	# Crisp 3-dot tritium sights (front dot pops gently in soft mint)
	_box(root, Vector3(0.0055, 0.0075, 0.0055), Vector3(0, 0.052, -0.115), _mat_sight_dot(Color(0.66, 1.0, 0.84)), Vector3.ZERO, true)
	_box(root, Vector3(0.0045, 0.0065, 0.005), Vector3(-0.009, 0.052, 0.072), _mat_sight_dot(Color(0.92, 0.96, 0.94)), Vector3.ZERO, true)
	_box(root, Vector3(0.0045, 0.0065, 0.005), Vector3(0.009, 0.052, 0.072), _mat_sight_dot(Color(0.92, 0.96, 0.94)), Vector3.ZERO, true)
	_cyl(root, 0.009, 0.009, 0.06, Vector3(0, 0.028, -0.14), _mat_brushed_steel())
	_cyl(root, 0.006, 0.006, 0.005, Vector3(0, 0.028, -0.171), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_add_pistol_grip(root, Vector3(0, -0.052, 0.052), _mat_dark_polymer(), 0.105, 16.0)
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.095, 0.066)
	_box(mag_pivot, Vector3(0.030, 0.018, 0.044), Vector3(0, -0.005, 0), acc_m)
	root.add_child(mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.030, -0.19))
	root.set_meta("grip_pos", Vector3(0, -0.052, 0.052))

static func _build_ghost(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.032, 0.030, 0.22), Vector3(0, 0.002, -0.03), _mat_dark_polymer())
	var slide: MeshInstance3D = _box(root, Vector3(0.035, 0.034, 0.225), Vector3(0, 0.032, -0.03), body_m)
	_box(slide, Vector3(0.037, 0.008, 0.16), Vector3(0, 0.006, -0.02), acc_m)
	_add_slide_serrations(slide, 0.062, 3, 0.014, 0.0, 0.038, 0.026)
	# Long sleek integrated pistol suppressor with brushed collar & dark bore
	_cyl(root, 0.016, 0.016, 0.20, Vector3(0, 0.030, -0.24), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.0175, 0.0175, 0.014, Vector3(0, 0.030, -0.16), _mat_brushed_steel(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.018, 0.018, 0.016, Vector3(0, 0.030, -0.32), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, 0.008, 0.008, 0.005, Vector3(0, 0.030, -0.341), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# 3-dot soft ice-mint tritium sights
	_box(root, Vector3(0.005, 0.008, 0.005), Vector3(0, 0.052, -0.13), _mat_sight_dot(Color(0.62, 1.0, 0.90)), Vector3.ZERO, true)
	_box(root, Vector3(0.004, 0.006, 0.005), Vector3(-0.008, 0.052, 0.068), _mat_sight_dot(Color(0.86, 0.95, 0.98)), Vector3.ZERO, true)
	_box(root, Vector3(0.004, 0.006, 0.005), Vector3(0.008, 0.052, 0.068), _mat_sight_dot(Color(0.86, 0.95, 0.98)), Vector3.ZERO, true)
	_add_pistol_grip(root, Vector3(0, -0.054, 0.058), _mat_dark_polymer(), 0.11, 16.0)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.030, -0.36))
	root.set_meta("grip_pos", Vector3(0, -0.054, 0.058))

static func _build_sheriff(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Iconic chunky brushed-steel revolver with walnut grip inserts & rotating cylinder
	_box(root, Vector3(0.042, 0.068, 0.12), Vector3(0, 0.018, 0.02), body_m)
	# Chunky vented barrel + underlug + warm front blade sight + dark bore
	_box(root, Vector3(0.030, 0.056, 0.19), Vector3(0, 0.026, -0.13), body_m)
	_box(root, Vector3(0.034, 0.014, 0.18), Vector3(0, 0.054, -0.13), acc_m)
	_box(root, Vector3(0.006, 0.012, 0.010), Vector3(0, 0.064, -0.205), _mat_sight_dot(Color(1.0, 0.62, 0.28)), Vector3.ZERO, true)
	_cyl(root, 0.011, 0.011, 0.04, Vector3(0, 0.036, -0.235), _mat_matte_black())
	_cyl(root, 0.007, 0.007, 0.005, Vector3(0, 0.036, -0.256), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Exposed brushed hammer spur
	_box(root, Vector3(0.016, 0.032, 0.020), Vector3(0, 0.054, 0.08), _mat_brushed_steel(), Vector3(-28, 0, 0))
	# Rotating fluted 6-chamber cylinder with brass center pin
	var cyl_pivot: Node3D = Node3D.new()
	cyl_pivot.position = Vector3(0, 0.016, -0.008)
	_cyl(cyl_pivot, 0.032, 0.032, 0.066, Vector3.ZERO, _mat_gunmetal(), Vector3(90, 0, 0), 6)
	_cyl(cyl_pivot, 0.008, 0.008, 0.072, Vector3.ZERO, _mat_brass(), Vector3(90, 0, 0), 6)
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0
		_cyl(cyl_pivot, 0.007, 0.007, 0.068, Vector3(cos(a) * 0.019, sin(a) * 0.019, 0.0), _mat_matte_black(), Vector3(90, 0, 0), 6)
	root.add_child(cyl_pivot)
	_add_pistol_grip(root, Vector3(0, -0.044, 0.068), _mat_wood_grip(), 0.112, 20.0)
	root.set_meta("cylinder_node", cyl_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.036, -0.26))
	root.set_meta("grip_pos", Vector3(0, -0.044, 0.068))

static func _build_frenzy(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.044, 0.068, 0.22), Vector3(0, 0.018, -0.02), body_m)
	_box(root, Vector3(0.048, 0.016, 0.16), Vector3(0, 0.038, -0.03), acc_m)
	var slide: MeshInstance3D = _box(root, Vector3(0.040, 0.024, 0.14), Vector3(0, 0.050, -0.02), _mat_gunmetal())
	_add_slide_serrations(slide, 0.032, 3, 0.013, 0.0, 0.043, 0.018)
	_box(root, Vector3(0.005, 0.007, 0.005), Vector3(0, 0.065, -0.080), _mat_sight_dot(Color(1.0, 0.80, 0.34)), Vector3.ZERO, true)
	_cyl(root, 0.011, 0.011, 0.08, Vector3(0, 0.028, -0.15), _mat_matte_black())
	_cyl(root, 0.006, 0.006, 0.005, Vector3(0, 0.028, -0.191), _mat_bore(), Vector3(90, 0, 0), 8, true)
	# Extended fore-magazine
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.016, -0.07)
	_box(mag_pivot, Vector3(0.024, 0.118, 0.034), Vector3(0, -0.054, 0.0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.026, 0.016, 0.036), Vector3(0, -0.112, 0.0), acc_m)
	root.add_child(mag_pivot)
	_add_pistol_grip(root, Vector3(0, -0.056, 0.068), _mat_dark_polymer(), 0.11, 14.0)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.028, -0.21))
	root.set_meta("grip_pos", Vector3(0, -0.056, 0.068))

static func _build_shorty(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.058, 0.052, 0.12), Vector3(0, 0.016, 0.0), body_m)
	# Brushed break-action tang latch
	_box(root, Vector3(0.014, 0.009, 0.044), Vector3(0, 0.044, 0.035), _mat_brushed_steel())
	# Twin sawed-off barrels + hollow dark bores + front brass bead
	_cyl(root, 0.016, 0.017, 0.24, Vector3(-0.017, 0.024, -0.16), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.016, 0.017, 0.24, Vector3(0.017, 0.024, -0.16), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.011, 0.011, 0.005, Vector3(-0.017, 0.024, -0.281), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_cyl(root, 0.011, 0.011, 0.005, Vector3(0.017, 0.024, -0.281), _mat_bore(), Vector3(90, 0, 0), 8, true)
	_box(root, Vector3(0.062, 0.034, 0.030), Vector3(0, 0.024, -0.24), acc_m)
	_box(root, Vector3(0.005, 0.007, 0.005), Vector3(0, 0.044, -0.24), _mat_sight_dot(Color(1.0, 0.80, 0.36)), Vector3.ZERO, true)
	_box(root, Vector3(0.054, 0.038, 0.12), Vector3(0, -0.002, -0.11), _mat_wood_grip())
	_add_pistol_grip(root, Vector3(0, -0.044, 0.095), _mat_wood_grip(), 0.10, 32.0)
	root.set_meta("muzzle_pos", Vector3(0, 0.024, -0.30))
	root.set_meta("grip_pos", Vector3(0, -0.046, 0.095))

# ==================== TACTICAL KNIFE ====================

static func _build_knife(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Sleek forged angular tactical tanto blade
	_box(root, Vector3(0.026, 0.042, 0.13), Vector3(0, -0.008, 0.09), _mat_dark_polymer())
	# Tactical paracord wrap bands
	for i: int in range(3):
		_box(root, Vector3(0.030, 0.046, 0.014), Vector3(0, -0.008, 0.055 + float(i) * 0.036), acc_m)
	# Crossguard with brushed chamfer
	_box(root, Vector3(0.054, 0.064, 0.018), Vector3(0, -0.002, 0.02), _mat_gunmetal())
	_box(root, Vector3(0.056, 0.010, 0.020), Vector3(0, 0.028, 0.02), _mat_brushed_steel())
	# Ring pommel
	_cyl(root, 0.022, 0.022, 0.018, Vector3(0, -0.012, 0.175), _mat_brushed_steel(), Vector3(0, 0, 90), 10)
	# Forged blade spine + dark fuller groove + honed bright edge + tanto tip
	_box(root, Vector3(0.009, 0.044, 0.24), Vector3(0, 0.006, -0.105), body_m)
	_box(root, Vector3(0.012, 0.009, 0.17), Vector3(0, 0.009, -0.088), _mat_matte_black())
	_box(root, Vector3(0.0105, 0.008, 0.215), Vector3(0, -0.014, -0.10), _mat_brushed_steel())
	_box(root, Vector3(0.011, 0.005, 0.195), Vector3(0, -0.017, -0.10), glow_m, Vector3.ZERO, true)
	_box(root, Vector3(0.008, 0.036, 0.064), Vector3(0, 0.003, -0.225), _mat_brushed_steel(), Vector3(-28, 0, 0))
	root.set_meta("is_blade", true)
	root.set_meta("muzzle_pos", Vector3(0, 0.0, -0.28))
	root.set_meta("grip_pos", Vector3(0, -0.01, 0.09))
