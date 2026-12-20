class_name WeaponModelBuilder
extends RefCounted

# Builds sharp, iconic Valorant-inspired weapon silhouettes for all 19 weapons.
# Uses shared material/mesh caches for maximum GL Compatibility performance.
# Exposes animated sub-part metadata ("mag_node", "slide_node", "pump_node",
# "cylinder_node", "muzzle_pos", "grip_pos", "foregrip_pos", "is_blade").

static var _mat_cache: Dictionary = {}
static var _box_cache: Dictionary = {}
static var _cyl_cache: Dictionary = {}

static func prewarm_weapon(w: WeaponResource) -> void:
	if w == null or DisplayServer.get_name() == "headless":
		return
	var node: Node3D = build(w, true)
	node.free()

static func prewarm_all() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for w: WeaponResource in WeaponRegistry.get_all_weapons():
		prewarm_weapon(w)

static func get_sample_materials() -> Array[Material]:
	var out: Array[Material] = []
	out.append(_mat_dark_polymer())
	out.append(_mat_gunmetal())
	out.append(_mat_brushed_steel())
	out.append(_mat_lens())
	out.append(_mat_glow(Color(0.28, 0.88, 0.96)))
	return out

static func _get_mat(col: Color, rough: float = 0.42, metal: float = 0.45, unshaded: bool = false) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f_%d" % [col.to_html(true), rough, metal, 1 if unshaded else 0]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = rough
		m.metallic = metal
	if col.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m

static func _mat_dark_polymer() -> StandardMaterial3D:
	return _get_mat(Color(0.115, 0.125, 0.145), 0.62, 0.15)

static func _mat_gunmetal() -> StandardMaterial3D:
	return _get_mat(Color(0.20, 0.22, 0.25), 0.38, 0.62)

static func _mat_brushed_steel() -> StandardMaterial3D:
	return _get_mat(Color(0.46, 0.50, 0.55), 0.28, 0.80)

static func _mat_matte_black() -> StandardMaterial3D:
	return _get_mat(Color(0.085, 0.095, 0.11), 0.50, 0.35)

static func _mat_wood_grip() -> StandardMaterial3D:
	return _get_mat(Color(0.32, 0.20, 0.13), 0.72, 0.04)

static func _mat_lens(tint: Color = Color(0.20, 0.68, 0.92, 0.78)) -> StandardMaterial3D:
	return _get_mat(tint, 0.06, 0.75, false)

static func _mat_glow(col: Color) -> StandardMaterial3D:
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

static func build(w: WeaponResource, disable_shadows: bool = false) -> Node3D:
	var root: Node3D = Node3D.new()
	var body_m: StandardMaterial3D = _get_mat(w.model_color, 0.36, 0.56)
	var acc_m: StandardMaterial3D = _get_mat(w.accent_color, 0.30, 0.58)
	var glow_m: StandardMaterial3D = _mat_glow(w.accent_color.lightened(0.28))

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
	_box(root, Vector3(0.042, 0.012, 0.088), pos, _mat_matte_black())
	_box(root, Vector3(0.006, 0.036, 0.060), pos + Vector3(-0.019, 0.020, 0.0), _mat_gunmetal())
	_box(root, Vector3(0.006, 0.036, 0.060), pos + Vector3(0.019, 0.020, 0.0), _mat_gunmetal())
	_box(root, Vector3(0.044, 0.006, 0.062), pos + Vector3(0.0, 0.039, 0.0), acc_m)
	# Tinted glass + bright center red/cyan reticle dot
	_box(root, Vector3(0.032, 0.030, 0.004), pos + Vector3(0.0, 0.020, -0.022), _mat_lens(lens_col), Vector3.ZERO, true)
	_box(root, Vector3(0.004, 0.004, 0.004), pos + Vector3(0.0, 0.020, -0.020), _mat_glow(Color(1.0, 0.25, 0.22)), Vector3.ZERO, true)

static func _add_scope(root: Node3D, pos: Vector3, length: float, r_bell: float, acc_m: Material, lens_tint: Color) -> void:
	# Dual mount rings
	_box(root, Vector3(0.036, 0.038, 0.024), pos + Vector3(0, -0.024, length * 0.22), _mat_matte_black())
	_box(root, Vector3(0.036, 0.038, 0.024), pos + Vector3(0, -0.024, -length * 0.20), _mat_matte_black())
	# Main tube
	_cyl(root, 0.020, 0.020, length * 0.65, pos, _mat_matte_black(), Vector3(90, 0, 0), 10)
	# Front flared objective bell + sunshade rim
	_cyl(root, r_bell, 0.021, length * 0.28, pos + Vector3(0, 0, -length * 0.36), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, r_bell * 1.04, r_bell * 1.04, 0.018, pos + Vector3(0, 0, -length * 0.49), acc_m, Vector3(90, 0, 0), 10)
	# Rear eyepiece bell
	_cyl(root, 0.021, 0.026, length * 0.24, pos + Vector3(0, 0, length * 0.34), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	# Turret dials
	_cyl(root, 0.010, 0.010, 0.018, pos + Vector3(0, 0.026, 0.0), acc_m, Vector3.ZERO, 8)
	_cyl(root, 0.010, 0.010, 0.018, pos + Vector3(0.026, 0.0, 0.0), acc_m, Vector3(0, 0, 90), 8)
	# Reflective lens cap
	_cyl(root, r_bell * 0.86, r_bell * 0.86, 0.004, pos + Vector3(0, 0, -length * 0.50), _mat_lens(lens_tint), Vector3(90, 0, 0), 10, true)

static func _add_skeleton_stock(root: Node3D, start_z: float, length: float, acc_m: Material, body_m: Material) -> void:
	# Upper comb bar
	_box(root, Vector3(0.036, 0.028, length), Vector3(0, 0.022, start_z + length * 0.5), body_m, Vector3(-2, 0, 0))
	# Angled lower strut
	_box(root, Vector3(0.030, 0.020, length * 0.92), Vector3(0, -0.026, start_z + length * 0.46), _mat_matte_black(), Vector3(14, 0, 0))
	# Rubber buttpad + accent cheek plate
	_box(root, Vector3(0.044, 0.118, 0.028), Vector3(0, -0.018, start_z + length + 0.01), _mat_dark_polymer())
	_box(root, Vector3(0.040, 0.016, length * 0.52), Vector3(0, 0.038, start_z + length * 0.52), acc_m)

static func _add_pistol_grip(root: Node3D, pos: Vector3, mat: Material, h: float = 0.115, tilt: float = 16.0) -> void:
	_box(root, Vector3(0.036, h, 0.052), pos, mat, Vector3(tilt, 0, 0))
	# Trigger guard frame
	_box(root, Vector3(0.016, 0.008, 0.068), pos + Vector3(0, h * 0.34, -0.046), _mat_matte_black())
	_box(root, Vector3(0.016, 0.032, 0.009), pos + Vector3(0, h * 0.48, -0.076), _mat_matte_black())

# ==================== SIGNATURE RIFLES ====================

static func _build_vandal(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Angular AK-inspired chassis with signature warm coral-orange trim
	_box(root, Vector3(0.058, 0.068, 0.32), Vector3(0, 0.012, 0.0), body_m)
	# Sloped top dust cover & continuous rail
	_box(root, Vector3(0.052, 0.026, 0.28), Vector3(0, 0.054, 0.01), _mat_gunmetal(), Vector3(1.5, 0, 0))
	_box(root, Vector3(0.026, 0.010, 0.26), Vector3(0, 0.071, -0.02), _mat_matte_black())
	# Sharp angular side accent panels
	_box(root, Vector3(0.063, 0.016, 0.24), Vector3(0, 0.026, -0.04), acc_m)
	_box(root, Vector3(0.062, 0.010, 0.10), Vector3(0, 0.026, 0.05), glow_m, Vector3.ZERO, true)
	# Reciprocating bolt / charging handle
	var slide: MeshInstance3D = _box(root, Vector3(0.024, 0.014, 0.075), Vector3(0.035, 0.032, -0.02), _mat_brushed_steel())
	# Long angular vented handguard
	_box(root, Vector3(0.054, 0.062, 0.28), Vector3(0, 0.012, -0.29), _mat_matte_black())
	_box(root, Vector3(0.058, 0.014, 0.20), Vector3(0, 0.032, -0.28), body_m)
	for i: int in range(3):
		_box(root, Vector3(0.059, 0.018, 0.026), Vector3(0, 0.008, -0.22 - float(i) * 0.062), acc_m)
	# Gas tube & ribbed barrel
	_cyl(root, 0.011, 0.011, 0.26, Vector3(0, 0.046, -0.40), _mat_gunmetal())
	_cyl(root, 0.012, 0.014, 0.30, Vector3(0, 0.016, -0.52), _mat_matte_black())
	# Iconic angled AK muzzle brake
	_cyl(root, 0.018, 0.016, 0.068, Vector3(0, 0.016, -0.68), _mat_gunmetal())
	_box(root, Vector3(0.032, 0.040, 0.014), Vector3(0, 0.016, -0.69), acc_m)
	# Distinct front sight tower & rear notch
	_box(root, Vector3(0.016, 0.056, 0.022), Vector3(0, 0.056, -0.60), _mat_matte_black())
	_box(root, Vector3(0.006, 0.022, 0.006), Vector3(0, 0.072, -0.60), glow_m, Vector3.ZERO, true)
	_box(root, Vector3(0.034, 0.020, 0.022), Vector3(0, 0.074, 0.09), _mat_matte_black())
	# Curved iconic 25-round waffle magazine (seamless 2-segment curve!)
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
	_box(root, Vector3(0.056, 0.074, 0.34), Vector3(0, 0.015, 0.0), body_m)
	# Flat continuous tactical top rail
	_box(root, Vector3(0.030, 0.014, 0.56), Vector3(0, 0.058, -0.13), _mat_matte_black())
	# Crisp cyan side trim accent line
	_box(root, Vector3(0.060, 0.010, 0.30), Vector3(0, 0.028, -0.02), acc_m)
	_box(root, Vector3(0.059, 0.006, 0.09), Vector3(0, 0.028, 0.08), glow_m, Vector3.ZERO, true)
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.014, 0.065), Vector3(0.032, 0.036, 0.02), _mat_brushed_steel())
	# Angular shrouded fore-end
	_box(root, Vector3(0.050, 0.062, 0.25), Vector3(0, 0.018, -0.28), _mat_gunmetal())
	_box(root, Vector3(0.054, 0.012, 0.22), Vector3(0, 0.036, -0.28), acc_m)
	# Angled foregrip
	_box(root, Vector3(0.030, 0.044, 0.090), Vector3(0, -0.026, -0.26), _mat_dark_polymer(), Vector3(-22, 0, 0))
	# Signature long fluted integrated suppressor
	_cyl(root, 0.021, 0.022, 0.36, Vector3(0, 0.020, -0.54), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.023, 0.023, 0.024, Vector3(0, 0.020, -0.44), acc_m, Vector3(90, 0, 0), 10)
	_cyl(root, 0.023, 0.023, 0.018, Vector3(0, 0.020, -0.68), acc_m, Vector3(90, 0, 0), 10)
	# Sleek compact reflex sight
	_add_reflex_optic(root, Vector3(0, 0.068, 0.02), acc_m, Color(0.24, 0.80, 1.0, 0.60))
	# Straight sleek 30-round mag with window stripe
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.022, -0.13)
	_box(mag_pivot, Vector3(0.030, 0.165, 0.058), Vector3(0, -0.075, 0.0), _mat_dark_polymer(), Vector3(-6, 0, 0))
	_box(mag_pivot, Vector3(0.033, 0.065, 0.016), Vector3(0, -0.072, -0.004), acc_m, Vector3(-6, 0, 0))
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.062, 0.10), _mat_dark_polymer(), 0.115, 16.0)
	# Telescoping crane stock (seamless connection to receiver)
	_cyl(root, 0.015, 0.015, 0.22, Vector3(0, 0.022, 0.26), _mat_gunmetal())
	_box(root, Vector3(0.044, 0.104, 0.095), Vector3(0, 0.002, 0.31), body_m)
	_box(root, Vector3(0.048, 0.110, 0.024), Vector3(0, 0.002, 0.36), _mat_dark_polymer())
	_box(root, Vector3(0.046, 0.014, 0.088), Vector3(0, 0.048, 0.31), acc_m)

	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -0.74))
	root.set_meta("grip_pos", Vector3(0, -0.065, 0.10))
	root.set_meta("foregrip_pos", Vector3(0, -0.030, -0.26))

static func _build_guardian(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.056, 0.070, 0.36), Vector3(0, 0.014, 0.0), body_m)
	_box(root, Vector3(0.059, 0.012, 0.34), Vector3(0, 0.028, -0.04), acc_m)
	_box(root, Vector3(0.028, 0.012, 0.50), Vector3(0, 0.055, -0.10), _mat_matte_black())
	var slide: MeshInstance3D = _box(root, Vector3(0.022, 0.014, 0.07), Vector3(0.034, 0.032, 0.01), _mat_brushed_steel())
	# Long sleek DMR handguard & precision heavy barrel
	_box(root, Vector3(0.046, 0.052, 0.36), Vector3(0, 0.016, -0.34), _mat_matte_black())
	_box(root, Vector3(0.050, 0.010, 0.32), Vector3(0, 0.032, -0.34), acc_m)
	_cyl(root, 0.013, 0.014, 0.44, Vector3(0, 0.018, -0.60), _mat_gunmetal())
	_box(root, Vector3(0.030, 0.030, 0.065), Vector3(0, 0.018, -0.82), acc_m) # Compensator
	_add_reflex_optic(root, Vector3(0, 0.064, 0.03), acc_m, Color(1.0, 0.86, 0.32, 0.55))
	_box(root, Vector3(0.006, 0.018, 0.006), Vector3(0, 0.055, -0.78), glow_m, Vector3.ZERO, true)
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
	# Iconic compact futuristic bullpup silhouette (magazine behind pistol grip!)
	_box(root, Vector3(0.064, 0.088, 0.48), Vector3(0, 0.010, 0.06), body_m)
	_box(root, Vector3(0.068, 0.018, 0.42), Vector3(0, 0.036, 0.04), acc_m)
	# Elevated carry-rail bridge with reflex optic
	_box(root, Vector3(0.036, 0.026, 0.032), Vector3(0, 0.062, 0.06), _mat_matte_black())
	_box(root, Vector3(0.036, 0.026, 0.032), Vector3(0, 0.062, -0.12), _mat_matte_black())
	_box(root, Vector3(0.034, 0.016, 0.30), Vector3(0, 0.078, -0.03), _mat_gunmetal())
	_add_reflex_optic(root, Vector3(0, 0.088, -0.02), acc_m, Color(0.55, 0.96, 0.45, 0.55))
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.060), Vector3(0.036, 0.032, -0.04), _mat_brushed_steel())
	# Stubby barrel + compensator + angled front grip
	_cyl(root, 0.014, 0.015, 0.24, Vector3(0, 0.018, -0.28), _mat_matte_black())
	_box(root, Vector3(0.032, 0.036, 0.055), Vector3(0, 0.018, -0.39), acc_m)
	_box(root, Vector3(0.032, 0.072, 0.040), Vector3(0, -0.052, -0.16), _mat_dark_polymer(), Vector3(-12, 0, 0))
	_box(root, Vector3(0.068, 0.008, 0.08), Vector3(0, 0.036, -0.08), glow_m, Vector3.ZERO, true)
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
	# Iconic massive anti-materiel sniper (black chassis + gold trim + huge scope + giant brake)
	_box(root, Vector3(0.072, 0.095, 0.44), Vector3(0, 0.012, 0.0), body_m)
	_box(root, Vector3(0.076, 0.016, 0.38), Vector3(0, 0.032, -0.02), acc_m)
	_box(root, Vector3(0.078, 0.008, 0.14), Vector3(0, 0.032, 0.04), glow_m, Vector3.ZERO, true)
	var slide: MeshInstance3D = _box(root, Vector3(0.028, 0.018, 0.095), Vector3(0.044, 0.040, 0.04), _mat_brushed_steel())
	# Heavy vented fore-end & folded bipod
	_box(root, Vector3(0.064, 0.076, 0.34), Vector3(0, 0.016, -0.34), _mat_matte_black())
	_box(root, Vector3(0.068, 0.014, 0.28), Vector3(0, 0.038, -0.34), acc_m)
	_cyl(root, 0.009, 0.009, 0.26, Vector3(-0.036, -0.028, -0.44), _mat_gunmetal())
	_cyl(root, 0.009, 0.009, 0.26, Vector3(0.036, -0.028, -0.44), _mat_gunmetal())
	# Long heavy fluted barrel + massive 2-chamber brake
	_cyl(root, 0.017, 0.021, 0.62, Vector3(0, 0.020, -0.68), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_box(root, Vector3(0.056, 0.048, 0.13), Vector3(0, 0.020, -1.00), _mat_matte_black())
	_box(root, Vector3(0.060, 0.012, 0.025), Vector3(0, 0.020, -1.02), acc_m)
	_box(root, Vector3(0.060, 0.012, 0.025), Vector3(0, 0.020, -0.97), acc_m)
	# Oversized dual-zoom scope
	_add_scope(root, Vector3(0, 0.104, -0.05), 0.44, 0.034, acc_m, Color(0.28, 0.72, 1.0, 0.75))
	# Heavy box mag
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.036, -0.14)
	_box(mag_pivot, Vector3(0.046, 0.135, 0.095), Vector3(0, -0.060, 0.0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.048, 0.018, 0.098), Vector3(0, -0.124, 0.0), acc_m)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.072, 0.115), _mat_dark_polymer(), 0.12, 14.0)
	# Heavy sniper skeleton stock with raised cheek piece
	_add_skeleton_stock(root, 0.21, 0.30, acc_m, body_m)
	_box(root, Vector3(0.050, 0.028, 0.14), Vector3(0, 0.056, 0.35), _mat_dark_polymer())
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -1.08))
	root.set_meta("grip_pos", Vector3(0, -0.072, 0.115))
	root.set_meta("foregrip_pos", Vector3(0, -0.024, -0.32))

static func _build_marshal(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Sleek lever-action sniper (brushed steel + teal accent + distinctive trigger loop lever)
	_box(root, Vector3(0.052, 0.068, 0.34), Vector3(0, 0.012, 0.0), body_m)
	_box(root, Vector3(0.055, 0.012, 0.24), Vector3(0, 0.026, -0.02), acc_m)
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.075), Vector3(0.032, 0.030, 0.02), _mat_brushed_steel())
	# Slim forend & long slender barrel
	_box(root, Vector3(0.044, 0.046, 0.28), Vector3(0, 0.010, -0.29), _mat_wood_grip())
	_cyl(root, 0.011, 0.013, 0.56, Vector3(0, 0.022, -0.58), _mat_brushed_steel(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.010, 0.010, 0.42, Vector3(0, 0.002, -0.49), _mat_matte_black(), Vector3(90, 0, 0), 8) # Tube mag
	_add_scope(root, Vector3(0, 0.092, -0.03), 0.34, 0.028, acc_m, Color(0.24, 0.90, 0.72, 0.75))
	# Iconic lever-action loop
	_box(root, Vector3(0.018, 0.010, 0.11), Vector3(0, -0.068, 0.06), _mat_brushed_steel(), Vector3(12, 0, 0))
	_box(root, Vector3(0.018, 0.042, 0.012), Vector3(0, -0.045, 0.01), _mat_brushed_steel())
	# Sleek wood/composite stock
	_box(root, Vector3(0.042, 0.072, 0.28), Vector3(0, -0.012, 0.30), _mat_wood_grip(), Vector3(9, 0, 0))
	_box(root, Vector3(0.046, 0.098, 0.024), Vector3(0, -0.026, 0.44), _mat_dark_polymer())
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.022, -0.88))
	root.set_meta("grip_pos", Vector3(0, -0.045, 0.14))
	root.set_meta("foregrip_pos", Vector3(0, -0.014, -0.28))

static func _build_outlaw(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Wide double-barrel break-action heavy sniper!
	_box(root, Vector3(0.074, 0.082, 0.30), Vector3(0, 0.014, 0.02), body_m)
	_box(root, Vector3(0.078, 0.018, 0.26), Vector3(0, 0.028, 0.0), acc_m)
	# Twin side-by-side heavy barrels
	_cyl(root, 0.017, 0.018, 0.68, Vector3(-0.019, 0.022, -0.44), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.017, 0.018, 0.68, Vector3(0.019, 0.022, -0.44), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	# Barrel muzzle band & hinge block
	_box(root, Vector3(0.076, 0.044, 0.046), Vector3(0, 0.022, -0.74), acc_m)
	_box(root, Vector3(0.074, 0.056, 0.22), Vector3(0, -0.002, -0.24), _mat_wood_grip())
	_add_scope(root, Vector3(0, 0.100, -0.04), 0.36, 0.030, acc_m, Color(1.0, 0.56, 0.28, 0.72))
	_add_pistol_grip(root, Vector3(0, -0.068, 0.12), _mat_dark_polymer(), 0.115, 16.0)
	_add_skeleton_stock(root, 0.16, 0.28, acc_m, body_m)
	root.set_meta("muzzle_pos", Vector3(0, 0.022, -0.80))
	root.set_meta("grip_pos", Vector3(0, -0.068, 0.12))
	root.set_meta("foregrip_pos", Vector3(0, -0.026, -0.25))

# ==================== SMGs ====================

static func _build_spectre(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.058, 0.076, 0.28), Vector3(0, 0.014, 0.0), body_m)
	_box(root, Vector3(0.062, 0.014, 0.26), Vector3(0, 0.032, -0.02), acc_m)
	_box(root, Vector3(0.028, 0.010, 0.24), Vector3(0, 0.058, -0.02), _mat_matte_black())
	_box(root, Vector3(0.061, 0.006, 0.06), Vector3(0, 0.032, 0.06), glow_m, Vector3.ZERO, true)
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.05), Vector3(0.032, 0.036, -0.08), _mat_brushed_steel())
	# Thick cylindrical SMG suppressor
	_cyl(root, 0.022, 0.022, 0.26, Vector3(0, 0.018, -0.26), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.024, 0.024, 0.020, Vector3(0, 0.018, -0.34), acc_m, Vector3(90, 0, 0), 10)
	# Vertical forward grip
	_box(root, Vector3(0.026, 0.080, 0.034), Vector3(0, -0.052, -0.14), _mat_dark_polymer())
	_add_reflex_optic(root, Vector3(0, 0.066, 0.02), acc_m, Color(0.28, 0.90, 1.0, 0.58))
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
	var slide: MeshInstance3D = _box(root, Vector3(0.020, 0.012, 0.045), Vector3(0.033, 0.040, -0.07), _mat_brushed_steel())
	_cyl(root, 0.014, 0.016, 0.17, Vector3(0, 0.018, -0.21), _mat_matte_black())
	_box(root, Vector3(0.036, 0.032, 0.08), Vector3(0, -0.026, -0.11), _mat_dark_polymer(), Vector3(-16, 0, 0))
	_add_reflex_optic(root, Vector3(0, 0.064, 0.02), acc_m, Color(1.0, 0.56, 0.22, 0.58))
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.024, -0.05)
	_box(mag_pivot, Vector3(0.024, 0.15, 0.038), Vector3(0, -0.068, 0.0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.026, 0.016, 0.040), Vector3(0, -0.142, 0.0), acc_m)
	root.add_child(mag_pivot)

	_add_pistol_grip(root, Vector3(0, -0.058, 0.08), _mat_dark_polymer(), 0.105, 13.0)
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
	_box(root, Vector3(0.068, 0.016, 0.12), Vector3(0.0, 0.020, -0.02), acc_m) # Brass shell saddle
	# Heavy barrel + lower tube magazine
	_cyl(root, 0.019, 0.020, 0.56, Vector3(0, 0.028, -0.38), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.016, 0.016, 0.46, Vector3(0, -0.008, -0.34), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	# Animated ribbed pump forend!
	var pump: Node3D = Node3D.new()
	pump.position = Vector3(0, -0.012, -0.30)
	_box(pump, Vector3(0.056, 0.054, 0.16), Vector3(0, 0, 0), _mat_wood_grip())
	for i: int in range(3):
		_box(pump, Vector3(0.060, 0.056, 0.014), Vector3(0, 0, -0.045 + float(i) * 0.045), _mat_dark_polymer())
	root.add_child(pump)

	_add_pistol_grip(root, Vector3(0, -0.064, 0.11), _mat_dark_polymer(), 0.112, 20.0)
	_box(root, Vector3(0.048, 0.080, 0.25), Vector3(0, -0.020, 0.26), body_m, Vector3(11, 0, 0))
	_box(root, Vector3(0.052, 0.104, 0.026), Vector3(0, -0.036, 0.38), _mat_dark_polymer())
	root.set_meta("pump_node", pump)
	root.set_meta("muzzle_pos", Vector3(0, 0.028, -0.68))
	root.set_meta("grip_pos", Vector3(0, -0.064, 0.11))
	root.set_meta("foregrip_pos", Vector3(0, -0.020, -0.30))

static func _build_judge(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.072, 0.092, 0.36), Vector3(0, 0.014, 0.0), body_m)
	_box(root, Vector3(0.076, 0.018, 0.34), Vector3(0, 0.042, -0.04), acc_m)
	# Heavy vented shroud + wide barrel
	_box(root, Vector3(0.064, 0.074, 0.28), Vector3(0, 0.018, -0.30), _mat_matte_black())
	_cyl(root, 0.024, 0.024, 0.34, Vector3(0, 0.020, -0.44), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	# Unmistakable rotating drum magazine!
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.058, -0.14)
	_cyl(mag_pivot, 0.068, 0.068, 0.088, Vector3(0, -0.020, 0), _mat_dark_polymer(), Vector3(90, 0, 0), 12)
	_cyl(mag_pivot, 0.042, 0.042, 0.094, Vector3(0, -0.020, 0), acc_m, Vector3(90, 0, 0), 10)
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
	_box(root, Vector3(0.068, 0.072, 0.32), Vector3(0, 0.018, -0.34), _mat_matte_black())
	_cyl(root, 0.016, 0.018, 0.42, Vector3(0, 0.020, -0.58), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_box(root, Vector3(0.040, 0.040, 0.06), Vector3(0, 0.020, -0.78), acc_m)
	# Heavy box mag underneath
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.042, -0.14)
	_box(mag_pivot, Vector3(0.092, 0.118, 0.115), Vector3(0, -0.056, 0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.096, 0.018, 0.118), Vector3(0, -0.088, 0), acc_m)
	root.add_child(mag_pivot)
	_add_reflex_optic(root, Vector3(0, 0.068, 0.04), acc_m, Color(0.55, 0.85, 1.0, 0.55))
	_add_pistol_grip(root, Vector3(0, -0.070, 0.12), _mat_dark_polymer(), 0.12, 16.0)
	_add_skeleton_stock(root, 0.195, 0.25, acc_m, body_m)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.020, -0.83))
	root.set_meta("grip_pos", Vector3(0, -0.070, 0.12))
	root.set_meta("foregrip_pos", Vector3(0, -0.030, -0.32))

static func _build_odin(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.098, 0.112, 0.46), Vector3(0, 0.016, 0.0), body_m)
	_box(root, Vector3(0.104, 0.022, 0.40), Vector3(0, 0.048, -0.04), acc_m)
	_box(root, Vector3(0.106, 0.010, 0.16), Vector3(0, 0.048, -0.10), glow_m, Vector3.ZERO, true)
	# Twin-layered heavy armored barrel shroud
	_box(root, Vector3(0.082, 0.084, 0.36), Vector3(0, 0.020, -0.38), _mat_matte_black())
	_cyl(root, 0.024, 0.024, 0.44, Vector3(0, 0.022, -0.62), _mat_gunmetal(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.030, 0.028, 0.09, Vector3(0, 0.022, -0.86), acc_m, Vector3(90, 0, 0), 10)
	# Oversized ammo drum box
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.048, -0.14)
	_box(mag_pivot, Vector3(0.118, 0.132, 0.145), Vector3(0, -0.062, 0), _mat_dark_polymer())
	_box(mag_pivot, Vector3(0.122, 0.020, 0.148), Vector3(0, -0.095, 0), acc_m)
	root.add_child(mag_pivot)
	_add_reflex_optic(root, Vector3(0, 0.078, 0.03), acc_m, Color(1.0, 0.72, 0.24, 0.55))
	_add_pistol_grip(root, Vector3(0, -0.076, 0.14), _mat_dark_polymer(), 0.125, 16.0)
	_add_skeleton_stock(root, 0.225, 0.27, acc_m, body_m)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.022, -0.92))
	root.set_meta("grip_pos", Vector3(0, -0.076, 0.14))
	root.set_meta("foregrip_pos", Vector3(0, -0.036, -0.34))

# ==================== SIDEARMS ====================

static func _build_classic(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Lower polymer frame
	_box(root, Vector3(0.034, 0.032, 0.20), Vector3(0, 0.002, -0.02), _mat_dark_polymer())
	# Two-tone chamfered reciprocating slide
	var slide: MeshInstance3D = _box(root, Vector3(0.036, 0.034, 0.21), Vector3(0, 0.032, -0.02), body_m)
	_box(slide, Vector3(0.038, 0.010, 0.14), Vector3(0, 0.006, -0.02), acc_m)
	# Tritium glow sights
	_box(root, Vector3(0.006, 0.008, 0.006), Vector3(0, 0.052, -0.115), glow_m, Vector3.ZERO, true)
	_box(root, Vector3(0.005, 0.007, 0.006), Vector3(-0.009, 0.052, 0.072), glow_m, Vector3.ZERO, true)
	_box(root, Vector3(0.005, 0.007, 0.006), Vector3(0.009, 0.052, 0.072), glow_m, Vector3.ZERO, true)
	_cyl(root, 0.009, 0.009, 0.06, Vector3(0, 0.028, -0.14), _mat_gunmetal())
	_add_pistol_grip(root, Vector3(0, -0.052, 0.052), _mat_dark_polymer(), 0.105, 16.0)
	var mag_pivot: Node3D = Node3D.new()
	mag_pivot.position = Vector3(0, -0.095, 0.066)
	_box(mag_pivot, Vector3(0.030, 0.018, 0.044), Vector3(0, -0.005, 0), acc_m)
	root.add_child(mag_pivot)
	root.set_meta("slide_node", slide)
	root.set_meta("mag_node", mag_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.030, -0.19))
	root.set_meta("grip_pos", Vector3(0, -0.052, 0.052))

static func _build_ghost(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	_box(root, Vector3(0.032, 0.030, 0.22), Vector3(0, 0.002, -0.03), _mat_dark_polymer())
	var slide: MeshInstance3D = _box(root, Vector3(0.035, 0.034, 0.225), Vector3(0, 0.032, -0.03), body_m)
	_box(slide, Vector3(0.037, 0.008, 0.16), Vector3(0, 0.006, -0.02), acc_m)
	# Long sleek integrated pistol suppressor
	_cyl(root, 0.016, 0.016, 0.20, Vector3(0, 0.030, -0.24), _mat_matte_black(), Vector3(90, 0, 0), 10)
	_cyl(root, 0.018, 0.018, 0.016, Vector3(0, 0.030, -0.32), acc_m, Vector3(90, 0, 0), 10)
	_box(root, Vector3(0.005, 0.008, 0.005), Vector3(0, 0.052, -0.13), glow_m, Vector3.ZERO, true)
	_add_pistol_grip(root, Vector3(0, -0.054, 0.058), _mat_dark_polymer(), 0.11, 16.0)
	root.set_meta("slide_node", slide)
	root.set_meta("muzzle_pos", Vector3(0, 0.030, -0.36))
	root.set_meta("grip_pos", Vector3(0, -0.054, 0.058))

static func _build_sheriff(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	# Iconic chunky brushed-steel revolver with rotating 6-chamber cylinder!
	_box(root, Vector3(0.042, 0.068, 0.12), Vector3(0, 0.018, 0.02), body_m)
	# Chunky vented barrel + underlug
	_box(root, Vector3(0.030, 0.056, 0.19), Vector3(0, 0.026, -0.13), body_m)
	_box(root, Vector3(0.034, 0.014, 0.18), Vector3(0, 0.054, -0.13), acc_m)
	_cyl(root, 0.011, 0.011, 0.04, Vector3(0, 0.036, -0.235), _mat_matte_black())
	# Exposed hammer spur
	_box(root, Vector3(0.016, 0.032, 0.020), Vector3(0, 0.054, 0.08), _mat_brushed_steel(), Vector3(-28, 0, 0))
	# Rotating fluted cylinder
	var cyl_pivot: Node3D = Node3D.new()
	cyl_pivot.position = Vector3(0, 0.016, -0.008)
	_cyl(cyl_pivot, 0.032, 0.032, 0.066, Vector3.ZERO, _mat_gunmetal(), Vector3(90, 0, 0), 6)
	for i: int in range(6):
		var a: float = float(i) * TAU / 6.0
		_cyl(cyl_pivot, 0.007, 0.007, 0.068, Vector3(cos(a) * 0.019, sin(a) * 0.019, 0.0), _mat_matte_black(), Vector3(90, 0, 0), 6)
	root.add_child(cyl_pivot)
	_add_pistol_grip(root, Vector3(0, -0.044, 0.068), _mat_dark_polymer(), 0.112, 20.0)
	root.set_meta("cylinder_node", cyl_pivot)
	root.set_meta("muzzle_pos", Vector3(0, 0.036, -0.26))
	root.set_meta("grip_pos", Vector3(0, -0.044, 0.068))

static func _build_frenzy(root: Node3D, body_m: Material, acc_m: Material, _glow_m: Material) -> void:
	_box(root, Vector3(0.044, 0.068, 0.22), Vector3(0, 0.018, -0.02), body_m)
	_box(root, Vector3(0.048, 0.016, 0.16), Vector3(0, 0.038, -0.03), acc_m)
	var slide: MeshInstance3D = _box(root, Vector3(0.040, 0.024, 0.14), Vector3(0, 0.050, -0.02), _mat_gunmetal())
	_cyl(root, 0.011, 0.011, 0.08, Vector3(0, 0.028, -0.15), _mat_matte_black())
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
	# Twin sawed-off barrels
	_cyl(root, 0.016, 0.017, 0.24, Vector3(-0.017, 0.024, -0.16), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_cyl(root, 0.016, 0.017, 0.24, Vector3(0.017, 0.024, -0.16), _mat_gunmetal(), Vector3(90, 0, 0), 8)
	_box(root, Vector3(0.062, 0.034, 0.030), Vector3(0, 0.024, -0.24), acc_m)
	_box(root, Vector3(0.054, 0.038, 0.12), Vector3(0, -0.002, -0.11), _mat_wood_grip())
	_add_pistol_grip(root, Vector3(0, -0.044, 0.095), _mat_wood_grip(), 0.10, 32.0)
	root.set_meta("muzzle_pos", Vector3(0, 0.024, -0.30))
	root.set_meta("grip_pos", Vector3(0, -0.046, 0.095))

# ==================== TACTICAL KNIFE ====================

static func _build_knife(root: Node3D, body_m: Material, acc_m: Material, glow_m: Material) -> void:
	# Sleek angular Valorant tanto / tactical blade!
	_box(root, Vector3(0.026, 0.042, 0.13), Vector3(0, -0.008, 0.09), _mat_dark_polymer())
	_box(root, Vector3(0.030, 0.014, 0.10), Vector3(0, -0.008, 0.09), acc_m)
	# Crossguard
	_box(root, Vector3(0.054, 0.064, 0.018), Vector3(0, -0.002, 0.02), _mat_gunmetal())
	# Ring pommel
	_cyl(root, 0.022, 0.022, 0.018, Vector3(0, -0.012, 0.175), acc_m, Vector3(0, 0, 90), 10)
	# Faceted brushed blade spine + glowing/bright sharpened edge + seamless tanto tip
	_box(root, Vector3(0.009, 0.044, 0.24), Vector3(0, 0.006, -0.105), body_m)
	_box(root, Vector3(0.011, 0.012, 0.22), Vector3(0, -0.016, -0.10), glow_m, Vector3.ZERO, true)
	_box(root, Vector3(0.008, 0.036, 0.064), Vector3(0, 0.003, -0.225), _mat_brushed_steel(), Vector3(-28, 0, 0))
	root.set_meta("is_blade", true)
	root.set_meta("muzzle_pos", Vector3(0, 0.0, -0.28))
	root.set_meta("grip_pos", Vector3(0, -0.01, 0.09))
