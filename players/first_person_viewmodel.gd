class_name FirstPersonViewmodel
extends Node3D

const VIEWMODEL_LAYER_BIT: int = 1 << 1

var _vm_layer: CanvasLayer = null
var _vm_container: SubViewportContainer = null
var _vm_viewport: SubViewport = null
var _vm_camera: Camera3D = null

var _gun_holder: Node3D
var _gun_mesh: Node3D
var _weapon_cache: Dictionary = {} # weapon_id -> Node3D
var _muzzle_flash: Node3D
var _muzzle_light: OmniLight3D = null
var _ability_orb: MeshInstance3D = null
var _ability_orb_mat: StandardMaterial3D = null
var _ability_utype: int = GameEnums.UtilityType.NONE
var _hand_right: Node3D
var _hand_left: Node3D
var _hand_left_base_pos: Vector3 = Vector3.ZERO
var _hand_left_base_rot: Vector3 = Vector3.ZERO
var _sleeve_mat_r: StandardMaterial3D
var _sleeve_mat_l: StandardMaterial3D

# Moving sub-parts of current weapon
var _mag_node: Node3D = null
var _mag_base_pos: Vector3 = Vector3.ZERO
var _slide_node: Node3D = null
var _slide_base_pos: Vector3 = Vector3.ZERO
var _pump_node: Node3D = null
var _pump_base_pos: Vector3 = Vector3.ZERO
var _cylinder_node: Node3D = null
var _cyl_target_rot: float = 0.0
var _cyl_current_rot: float = 0.0
var _cyl_vel: float = 0.0

# Animation & spring state
var _flash_timer: float = 0.0
var _flash_duration: float = 0.056
var _light_timer: float = 0.0
var _light_duration: float = 0.052
var _light_peak: float = 2.2
var _flash_base_scale: float = 1.0
var _flash_base_rot_z: float = 0.0
var _flash_core_inst_mat: StandardMaterial3D = null
var _flash_outer_inst_mat: StandardMaterial3D = null

var _recoil_z: float = 0.0
var _recoil_z_vel: float = 0.0
var _recoil_pitch: float = 0.0
var _recoil_pitch_vel: float = 0.0
var _recoil_roll: float = 0.0
var _recoil_roll_vel: float = 0.0
var _slide_kick: float = 0.0
var _pump_timer: float = 0.0

var _slash_timer: float = 0.0
var _slash_alt: float = 1.0
var _stab_timer: float = 0.0
var _sway_time: float = 0.0
var _bob_weight: float = 0.0
var _idle_time: float = 0.0
var _equip_progress: float = 1.0
var _equip_was_active: bool = false
var _ads_blend: float = 0.0

var _reload_phase: float = 0.0
var _reload_duration: float = 1.8
var _is_reloading_anim: bool = false
var _land_spring: float = 0.0
var _land_vel: float = 0.0
var _air_lag_y: float = 0.0
var _was_grounded: bool = true

# Spring-damped mouse inertia sway
var _last_yaw: float = 0.0
var _last_pitch: float = 0.0
var _sway_pos: Vector2 = Vector2.ZERO
var _sway_vel: Vector2 = Vector2.ZERO
var _sway_roll: float = 0.0
var _sway_initialized: bool = false

# Weapon config
var _current_weapon_id: String = ""
var _weapon_is_blade: bool = false
var _weapon_is_silenced: bool = false
var _weapon_is_pistol: bool = false
var _weapon_is_heavy: bool = false
var _weapon_is_sniper: bool = false
var _base_pos: Vector3 = Vector3(0.24, -0.20, -0.45)
var _ads_pos: Vector3 = Vector3(0.0, -0.162, -0.335)
var _base_rot: Vector3 = Vector3(0.0, 0.06, 0.0)

static var _glove_mat: StandardMaterial3D = null
static var _glove_trim_mat: StandardMaterial3D = null
static var _cuff_mat: StandardMaterial3D = null
static var _flash_core_mat: StandardMaterial3D = null
static var _flash_outer_mat: StandardMaterial3D = null
static var _flash_star_tex: ImageTexture = null
static var _flash_jet_tex: ImageTexture = null
static var _glove_tex: ImageTexture = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_mats()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_mats()
	return [_glove_mat, _glove_trim_mat, _cuff_mat, _flash_core_mat, _flash_outer_mat]

func _ready() -> void:
	_ensure_mats()
	visibility_changed.connect(_sync_overlay_visibility)
	_gun_holder = Node3D.new()
	_gun_holder.position = _base_pos
	add_child(_gun_holder)

	_build_muzzle_flash()
	_build_ability_orb()
	_build_hands()
	_set_render_layer_recursive(_gun_holder)
	_sync_overlay_visibility()

func _ensure_overlay_viewport() -> void:
	if _vm_layer != null:
		return
	_vm_layer = CanvasLayer.new()
	_vm_layer.layer = -1

	_vm_container = SubViewportContainer.new()
	_vm_container.stretch = true
	_vm_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vm_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_vm_viewport = SubViewport.new()
	_vm_viewport.transparent_bg = true
	_vm_viewport.handle_input_locally = false
	_vm_viewport.size = Vector2i(1280, 720)
	_vm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	_vm_camera = Camera3D.new()
	_vm_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_vm_camera.fov = SettingsManager.LOCKED_HORIZONTAL_FOV
	_vm_camera.cull_mask = VIEWMODEL_LAYER_BIT
	_vm_camera.near = 0.02
	_vm_camera.far = 10.0
	_vm_camera.current = true

	_vm_viewport.add_child(_vm_camera)
	_vm_container.add_child(_vm_viewport)
	_vm_layer.add_child(_vm_container)
	add_child(_vm_layer)

static func _set_render_layer_recursive(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = VIEWMODEL_LAYER_BIT
	for child: Node in node.get_children():
		_set_render_layer_recursive(child)

func _sync_overlay_visibility() -> void:
	var show_vm: bool = visible and is_inside_tree()
	if show_vm and _vm_layer == null:
		_ensure_overlay_viewport()
	if _vm_layer != null:
		_vm_layer.visible = show_vm
	if _vm_viewport != null:
		_vm_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_vm else SubViewport.UPDATE_DISABLED
	if show_vm:
		_sync_vm_camera()

func _sync_vm_camera() -> void:
	if _vm_camera == null or not is_inside_tree():
		return
	var parent_cam: Camera3D = get_parent() as Camera3D
	if parent_cam != null:
		_vm_camera.global_transform = parent_cam.global_transform
		_vm_camera.keep_aspect = parent_cam.keep_aspect
		_vm_camera.fov = parent_cam.fov

func _build_ability_orb() -> void:
	_ability_orb = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.17
	sm.radial_segments = 14
	sm.rings = 8
	_ability_orb.mesh = sm
	_ability_orb.position = Vector3(-0.08, 0.03, -0.02)
	_ability_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ability_orb_mat = StandardMaterial3D.new()
	_ability_orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ability_orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ability_orb_mat.albedo_color = Color(1.0, 0.65, 0.18, 0.92)
	_ability_orb.material_override = _ability_orb_mat
	_ability_orb.visible = false
	_gun_holder.add_child(_ability_orb)

func set_ability_preview(utype: int) -> void:
	_ability_utype = utype
	var show_orb: bool = (utype != GameEnums.UtilityType.NONE)
	if _gun_mesh != null:
		_gun_mesh.visible = not show_orb
	if _ability_orb != null:
		_ability_orb.visible = show_orb
		if show_orb and _ability_orb_mat != null:
			match utype:
				GameEnums.UtilityType.FLASH:
					_ability_orb_mat.albedo_color = Color(1.0, 0.84, 0.24, 0.95)
				GameEnums.UtilityType.MOLLY:
					_ability_orb_mat.albedo_color = Color(1.0, 0.34, 0.08, 0.95)
				GameEnums.UtilityType.HEAL:
					_ability_orb_mat.albedo_color = Color(0.22, 0.98, 0.64, 0.94)
				GameEnums.UtilityType.SMOKE:
					_ability_orb_mat.albedo_color = Color(1.0, 0.54, 0.16, 0.92)
				_:
					_ability_orb_mat.albedo_color = Color(0.32, 0.60, 1.0, 0.92)

static func _ensure_mats() -> void:
	if _glove_mat != null:
		return
	var is_headless: bool = DisplayServer.get_name() == "headless"

	if not is_headless:
		# Subtle tactical carbon-weave glove grain
		var gw: int = 32
		var gimg: Image = Image.create(gw, gw, false, Image.FORMAT_RGB8)
		for y: int in range(gw):
			for x: int in range(gw):
				var checker: float = 0.06 if ((x + y) % 2 == 0) else -0.05
				var band: float = 0.04 if ((x % 4 == 0) or (y % 4 == 0)) else 0.0
				var v: float = clampf(0.92 + checker + band, 0.78, 1.0)
				gimg.set_pixel(x, y, Color(v, v, v))
		_glove_tex = ImageTexture.create_from_image(gimg)

		# Crisp 4-point star warm-white muzzle core with soft amber outer glow
		var fs: int = 64
		var simg: Image = Image.create(fs, fs, false, Image.FORMAT_RGBA8)
		var fc: float = (float(fs) - 1.0) * 0.5
		for y: int in range(fs):
			for x: int in range(fs):
				var nx: float = (float(x) - fc) / fc
				var ny: float = (float(y) - fc) / fc
				var r: float = sqrt(nx * nx + ny * ny)
				# Long flat horizontal side vents, restrained vertical spike so sightline stays clean
				var h_spike: float = exp(-absf(ny) * 10.5) * pow(clampf(1.0 - absf(nx), 0.0, 1.0), 1.35)
				var v_spike: float = exp(-absf(nx) * 11.5) * pow(clampf(1.0 - absf(ny) * 1.65, 0.0, 1.0), 1.45) * 0.68
				var diag_a: float = exp(-absf(nx * 0.707 + ny * 0.707) * 13.5) * pow(clampf(1.0 - r * 1.35, 0.0, 1.0), 1.6) * 0.45
				var diag_b: float = exp(-absf(nx * 0.707 - ny * 0.707) * 13.5) * pow(clampf(1.0 - r * 1.35, 0.0, 1.0), 1.6) * 0.45
				var core: float = exp(-r * r * 13.0)
				var halo: float = exp(-r * r * 4.0) * 0.46
				var energy: float = clampf(core + maxf(maxf(h_spike, v_spike), maxf(diag_a, diag_b)) * 0.92 + halo, 0.0, 1.0)
				var edge: float = 1.0 - smoothstep(0.84, 1.0, r)
				var a: float = clampf(energy * edge, 0.0, 1.0)
				var hot: float = clampf(core * 1.15 + maxf(h_spike, v_spike) * 0.55, 0.0, 1.0)
				var col_r: float = 1.0
				var col_g: float = lerpf(0.60, 0.99, hot)
				var col_b: float = lerpf(0.18, 0.90, hot * hot)
				simg.set_pixel(x, y, Color(col_r, col_g, col_b, a))
		_flash_star_tex = ImageTexture.create_from_image(simg)

		# Sleek tapered forward/side flame jet texture for oblique 3D flash planes
		var jw: int = 48
		var jh: int = 64
		var jimg: Image = Image.create(jw, jh, false, Image.FORMAT_RGBA8)
		for y: int in range(jh):
			var v: float = float(y) / float(jh - 1) # 0 = muzzle tip, 1 = forward tip
			var len_f: float = smoothstep(0.0, 0.14, v) * pow(clampf(1.0 - v, 0.0, 1.0), 1.45)
			var w_taper: float = lerpf(0.45, 1.0, sin(clampf(v * 1.35, 0.0, 1.0) * PI * 0.5)) * lerpf(1.0, 0.25, v)
			for x: int in range(jw):
				var u: float = float(x) / float(jw - 1)
				var d: float = absf(u - 0.5) * 2.0 / maxf(0.10, w_taper)
				if d >= 1.0:
					jimg.set_pixel(x, y, Color(1.0, 0.65, 0.22, 0.0))
					continue
				var core_j: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.3)
				var a_j: float = clampf(core_j * len_f, 0.0, 1.0)
				jimg.set_pixel(x, y, Color(1.0, lerpf(0.58, 0.96, core_j), lerpf(0.18, 0.80, core_j * core_j), a_j))
		_flash_jet_tex = ImageTexture.create_from_image(jimg)

	_glove_mat = StandardMaterial3D.new()
	_glove_mat.albedo_color = Color(0.105, 0.118, 0.138)
	_glove_mat.roughness = 0.80
	_glove_mat.metallic = 0.04
	if _glove_tex != null:
		_glove_mat.albedo_texture = _glove_tex
		_glove_mat.uv1_scale = Vector3(2.2, 2.2, 2.2)

	_glove_trim_mat = StandardMaterial3D.new()
	_glove_trim_mat.albedo_color = Color(0.062, 0.070, 0.084)
	_glove_trim_mat.roughness = 0.58
	_glove_trim_mat.metallic = 0.28

	_cuff_mat = StandardMaterial3D.new()
	_cuff_mat.albedo_color = Color(0.185, 0.212, 0.258)
	_cuff_mat.roughness = 0.84
	_cuff_mat.metallic = 0.06

	_flash_core_mat = StandardMaterial3D.new()
	_flash_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_core_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_flash_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flash_core_mat.albedo_color = Color(1.0, 0.95, 0.84, 0.96)
	if _flash_star_tex != null:
		_flash_core_mat.albedo_texture = _flash_star_tex

	_flash_outer_mat = StandardMaterial3D.new()
	_flash_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flash_outer_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_flash_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flash_outer_mat.albedo_color = Color(1.0, 0.72, 0.34, 0.82)
	if _flash_jet_tex != null:
		_flash_outer_mat.albedo_texture = _flash_jet_tex

func _build_muzzle_flash() -> void:
	_muzzle_flash = Node3D.new()
	_muzzle_flash.visible = false
	_flash_core_inst_mat = _flash_core_mat.duplicate() as StandardMaterial3D
	_flash_outer_inst_mat = _flash_outer_mat.duplicate() as StandardMaterial3D

	# 1. Crisp multi-point star plane facing down the barrel (low vertical profile keeps sight picture clear)
	var star_mi: MeshInstance3D = MeshInstance3D.new()
	var q_star: QuadMesh = QuadMesh.new()
	q_star.size = Vector2(0.36, 0.22)
	star_mi.mesh = q_star
	star_mi.position = Vector3(0.0, 0.0, -0.022)
	star_mi.material_override = _flash_core_inst_mat
	star_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.add_child(star_mi)

	# 2. Horizontal forward flame plume (XZ plane, UV.y=0 at muzzle, UV.y=1 forward along -Z)
	var plume_h: MeshInstance3D = MeshInstance3D.new()
	var q_jet_h: QuadMesh = QuadMesh.new()
	q_jet_h.size = Vector2(0.18, 0.28)
	plume_h.mesh = q_jet_h
	plume_h.position = Vector3(0.0, 0.0, -0.14)
	plume_h.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	plume_h.material_override = _flash_outer_inst_mat
	plume_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.add_child(plume_h)

	# 3. Slim vertical micro-plume in YZ plane for oblique 3D volume (Basis avoids Euler ambiguity)
	var plume_v: MeshInstance3D = MeshInstance3D.new()
	var q_jet_v: QuadMesh = QuadMesh.new()
	q_jet_v.size = Vector2(0.10, 0.24)
	plume_v.mesh = q_jet_v
	plume_v.position = Vector3(0.0, 0.0, -0.12)
	plume_v.transform.basis = Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)
	plume_v.material_override = _flash_outer_inst_mat
	plume_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.add_child(plume_v)

	# 4. Brief warm OmniLight3D pulse illuminating barrel & gloves only (no world re-light stutter or shadows!)
	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = Vector3(0.0, 0.03, -0.07)
	_muzzle_light.light_color = Color(1.0, 0.80, 0.48)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 2.4
	_muzzle_light.omni_attenuation = 1.65
	_muzzle_light.shadow_enabled = false
	_muzzle_light.light_cull_mask = VIEWMODEL_LAYER_BIT
	_muzzle_light.visible = false
	_muzzle_flash.add_child(_muzzle_light)

	_gun_holder.add_child(_muzzle_flash)

func _build_hands() -> void:
	_sleeve_mat_r = StandardMaterial3D.new()
	_sleeve_mat_r.albedo_color = Color(0.92, 0.30, 0.28)
	_sleeve_mat_r.roughness = 0.62
	_sleeve_mat_r.metallic = 0.08
	_sleeve_mat_l = _sleeve_mat_r

	_hand_right = _make_hand_arm(true)
	_hand_left = _make_hand_arm(false)
	_gun_holder.add_child(_hand_right)
	_gun_holder.add_child(_hand_left)

func _make_hand_arm(is_right: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	var sgn: float = 1.0 if is_right else -1.0

	# Tactical carbon-weave gloved palm
	var palm: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(0.056, 0.050, 0.078)
	palm.mesh = pm
	palm.position = Vector3(sgn * 0.008, -0.012, 0.0)
	palm.material_override = _glove_mat
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(palm)

	# Dark armored knuckle housing + subtle team accent bar
	var kn_base: MeshInstance3D = MeshInstance3D.new()
	var kbm: BoxMesh = BoxMesh.new()
	kbm.size = Vector3(0.060, 0.014, 0.048)
	kn_base.mesh = kbm
	kn_base.position = Vector3(sgn * 0.010, 0.014, -0.010)
	kn_base.material_override = _glove_trim_mat
	kn_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(kn_base)

	var kn: MeshInstance3D = MeshInstance3D.new()
	var km: BoxMesh = BoxMesh.new()
	km.size = Vector3(0.058, 0.007, 0.022)
	kn.mesh = km
	kn.position = Vector3(sgn * 0.010, 0.021, -0.012)
	kn.material_override = _sleeve_mat_r
	kn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(kn)

	# Wrist strap separating matte glove from tactical cuff sleeve
	var strap: MeshInstance3D = MeshInstance3D.new()
	var srm: BoxMesh = BoxMesh.new()
	srm.size = Vector3(0.060, 0.054, 0.022)
	strap.mesh = srm
	strap.position = Vector3(sgn * 0.007, -0.013, 0.036)
	strap.material_override = _glove_trim_mat
	strap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strap)

	# Sleek angled forearm cuff sweeping naturally toward the lower frame edge
	var arm_pivot: Node3D = Node3D.new()
	arm_pivot.position = Vector3(sgn * 0.006, -0.016, 0.022)
	arm_pivot.rotation_degrees = Vector3(26.0, 22.0, 6.0) if is_right else Vector3(28.0, -40.0, -8.0)
	root.add_child(arm_pivot)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var am: BoxMesh = BoxMesh.new()
	am.size = Vector3(0.062, 0.056, 0.34)
	arm.mesh = am
	arm.position = Vector3(0.0, 0.0, 0.17)
	arm.material_override = _cuff_mat
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_pivot.add_child(arm)

	# Clean team-colored tactical sleeve band wrapping near wrist (sleek, never blocky!)
	var stripe: MeshInstance3D = MeshInstance3D.new()
	var stm: BoxMesh = BoxMesh.new()
	stm.size = Vector3(0.066, 0.060, 0.036)
	stripe.mesh = stm
	stripe.position = Vector3(0.0, 0.0, 0.088)
	stripe.material_override = _sleeve_mat_r
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_pivot.add_child(stripe)

	return root

func set_team_color(col: Color) -> void:
	if _sleeve_mat_r != null:
		_sleeve_mat_r.albedo_color = col

func prebuild_weapon_cache() -> void:
	if _gun_holder == null or DisplayServer.get_name() == "headless":
		return
	for w: WeaponResource in WeaponRegistry.get_all_weapons():
		if w != null and not _weapon_cache.has(w.id):
			var node: Node3D = WeaponModelBuilder.build(w, true)
			node.visible = (w.id == _current_weapon_id and _ability_utype == GameEnums.UtilityType.NONE)
			_gun_holder.add_child(node)
			_set_render_layer_recursive(node)
			_weapon_cache[w.id] = node

func set_warmup_show_all(show_all: bool) -> void:
	for wid_v: Variant in _weapon_cache.keys():
		var node: Node3D = _weapon_cache[wid_v] as Node3D
		if node != null and is_instance_valid(node):
			if show_all:
				node.visible = true
			else:
				node.visible = (str(wid_v) == _current_weapon_id and _ability_utype == GameEnums.UtilityType.NONE)
	if _muzzle_flash != null:
		_muzzle_flash.visible = show_all
	if _muzzle_light != null:
		_muzzle_light.visible = show_all
		_muzzle_light.light_energy = 1.0 if show_all else 0.0

func set_weapon(w: WeaponResource) -> void:
	if w == null:
		if _gun_mesh != null:
			_gun_mesh.visible = false
			_gun_mesh = null
		_current_weapon_id = ""
		_mag_node = null
		_slide_node = null
		_pump_node = null
		_cylinder_node = null
		return
	if w.id == _current_weapon_id:
		return
	_current_weapon_id = w.id
	_weapon_is_blade = w.is_blade
	_weapon_is_silenced = w.is_silenced
	_weapon_is_pistol = (w.category == GameEnums.WeaponCategory.SIDEARM)
	_weapon_is_sniper = (w.category == GameEnums.WeaponCategory.SNIPER)
	_weapon_is_heavy = (w.category == GameEnums.WeaponCategory.SHOTGUN or w.category == GameEnums.WeaponCategory.HEAVY)

	if _gun_mesh != null:
		if _mag_node != null:
			_mag_node.position = _mag_base_pos
		if _slide_node != null:
			_slide_node.position = _slide_base_pos
		if _pump_node != null:
			_pump_node.position = _pump_base_pos
		if _cylinder_node != null:
			_cylinder_node.rotation.z = 0.0
		_gun_mesh.visible = false
	if _weapon_cache.has(w.id) and is_instance_valid(_weapon_cache[w.id]):
		_gun_mesh = _weapon_cache[w.id] as Node3D
	else:
		_gun_mesh = WeaponModelBuilder.build(w, true)
		_gun_holder.add_child(_gun_mesh)
		_set_render_layer_recursive(_gun_mesh)
		_weapon_cache[w.id] = _gun_mesh
	_gun_mesh.visible = (_ability_utype == GameEnums.UtilityType.NONE)

	# Cache moving part references (explicit has_meta checks avoid Godot 4.7/4.8 missing-meta spam)
	_mag_node = null
	if _gun_mesh.has_meta("mag_node"):
		_mag_node = _gun_mesh.get_meta("mag_node") as Node3D
	_mag_base_pos = _mag_node.position if _mag_node != null else Vector3.ZERO
	_slide_node = null
	if _gun_mesh.has_meta("slide_node"):
		_slide_node = _gun_mesh.get_meta("slide_node") as Node3D
	_slide_base_pos = _slide_node.position if _slide_node != null else Vector3.ZERO
	_pump_node = null
	if _gun_mesh.has_meta("pump_node"):
		_pump_node = _gun_mesh.get_meta("pump_node") as Node3D
	_pump_base_pos = _pump_node.position if _pump_node != null else Vector3.ZERO
	_cylinder_node = null
	if _gun_mesh.has_meta("cylinder_node"):
		_cylinder_node = _gun_mesh.get_meta("cylinder_node") as Node3D
	_cyl_target_rot = 0.0
	_cyl_current_rot = 0.0
	_cyl_vel = 0.0

	var muz: Vector3 = Vector3(0, 0.02, -0.5)
	if _gun_mesh.has_meta("muzzle_pos"):
		muz = _gun_mesh.get_meta("muzzle_pos") as Vector3
	_muzzle_flash.position = muz
	_muzzle_flash.visible = false
	if _muzzle_light != null:
		_muzzle_light.visible = false
		_muzzle_light.light_energy = 0.0
	_light_timer = 0.0

	# Position tactical gloved hands cleanly on the gun's grip & handguard
	var gpos: Vector3 = Vector3(0, -0.06, 0.09)
	if _gun_mesh.has_meta("grip_pos"):
		gpos = _gun_mesh.get_meta("grip_pos") as Vector3
	_hand_right.position = gpos + Vector3(0.012, 0.008, 0.008)
	_hand_right.rotation_degrees = Vector3(6, 0, -4)
	if _weapon_is_blade:
		_hand_left.visible = false
		_base_pos = Vector3(0.24, -0.22, -0.37)
		_ads_pos = _base_pos
		_base_rot = Vector3(0.08, 0.22, -0.10)
	elif _gun_mesh.has_meta("foregrip_pos"):
		_hand_left.visible = true
		var fpos: Vector3 = _gun_mesh.get_meta("foregrip_pos") as Vector3
		_hand_left_base_pos = fpos + Vector3(-0.020, -0.008, 0.018)
		_hand_left_base_rot = Vector3(0, 0, 12)
		_hand_left.position = _hand_left_base_pos
		_hand_left.rotation_degrees = _hand_left_base_rot
		_base_pos = Vector3(0.23, -0.195, -0.43)
		_ads_pos = Vector3(0.0, -0.158, -0.330)
		_base_rot = Vector3(0.012, 0.072, -0.020)
	else:
		# Pistol two-hand tactical support cup
		_hand_left.visible = true
		_hand_left_base_pos = gpos + Vector3(-0.032, -0.010, -0.012)
		_hand_left_base_rot = Vector3(4, 10, 16)
		_hand_left.position = _hand_left_base_pos
		_hand_left.rotation_degrees = _hand_left_base_rot
		_base_pos = Vector3(0.21, -0.19, -0.40)
		_ads_pos = Vector3(0.0, -0.148, -0.31)
		_base_rot = Vector3(0.0, 0.045, 0.0)

	_reload_duration = maxf(0.8, w.reload_time)
	_is_reloading_anim = false
	_reload_phase = 0.0
	_equip_progress = 0.0
	_equip_was_active = true
	_slash_timer = 0.0
	_stab_timer = 0.0
	_pump_timer = 0.0
	_recoil_z = 0.0
	_recoil_z_vel = 0.0
	_recoil_pitch = 0.0
	_recoil_pitch_vel = 0.0
	_recoil_roll = 0.0
	_recoil_roll_vel = 0.0

func set_scoped_hidden(hidden_for_scope: bool) -> void:
	visible = not hidden_for_scope

func trigger_fire(is_melee: bool = false, is_heavy_melee: bool = false) -> void:
	if is_melee or _weapon_is_blade:
		if is_heavy_melee:
			_stab_timer = 1.0
			_slash_timer = 0.0
			_recoil_z_vel += 0.35
			_recoil_pitch_vel -= 0.85
		else:
			_slash_timer = 1.0
			_slash_alt = -_slash_alt
			_stab_timer = 0.0
			_recoil_z_vel += 0.20
			_recoil_roll_vel += 0.55 * _slash_alt
		return

	# Archetype-tuned spring recoil impulse (restrained muzzle flip since camera tracks full recoil)
	var z_imp: float = 1.25
	var p_imp: float = 0.75
	var r_imp: float = 0.72
	if _weapon_is_sniper:
		z_imp = 2.05
		p_imp = 1.15
		r_imp = 1.15
	elif _weapon_is_heavy:
		z_imp = 1.65
		p_imp = 0.90
		r_imp = 0.95
	elif _weapon_is_pistol:
		z_imp = 1.02
		p_imp = 0.95
		r_imp = 0.65
	elif _weapon_is_silenced:
		z_imp = 0.96
		p_imp = 0.58
		r_imp = 0.48
	_recoil_z_vel = clampf(_recoil_z_vel + z_imp, -1.0, 2.5)
	_recoil_pitch_vel = clampf(_recoil_pitch_vel + p_imp, -1.5, 3.2)
	_recoil_roll_vel = clampf(_recoil_roll_vel + randf_range(-r_imp, r_imp), -1.8, 1.8)
	_slide_kick = 1.0
	if _pump_node != null:
		_pump_timer = 1.0
	if _cylinder_node != null:
		_cyl_target_rot += TAU / 6.0

	if _muzzle_flash != null:
		_muzzle_flash.visible = true
		_flash_base_rot_z = randf_range(-0.18, 0.18)
		_muzzle_flash.rotation.z = _flash_base_rot_z
		_flash_base_scale = randf_range(0.42, 0.56) if _weapon_is_silenced else randf_range(0.95, 1.28)
		_muzzle_flash.scale = Vector3(_flash_base_scale * 0.85, _flash_base_scale * 0.75, _flash_base_scale * 0.85)
		_flash_duration = 0.036 if _weapon_is_silenced else 0.056
		_flash_timer = _flash_duration
		if _flash_core_inst_mat != null:
			_flash_core_inst_mat.albedo_color.a = 0.78 if _weapon_is_silenced else 0.96
		if _flash_outer_inst_mat != null:
			_flash_outer_inst_mat.albedo_color.a = 0.42 if _weapon_is_silenced else 0.82
		if _muzzle_light != null:
			_light_duration = 0.036 if _weapon_is_silenced else 0.052
			_light_timer = _light_duration
			_light_peak = 0.55 if _weapon_is_silenced else 2.15
			_muzzle_light.light_energy = _light_peak
			_muzzle_light.visible = true

func trigger_reload() -> void:
	_is_reloading_anim = true
	_reload_phase = 0.0

func update_viewmodel(
	delta: float,
	horiz_speed: float,
	grounded: bool,
	is_ads: bool,
	reloading: bool,
	equipping: bool,
	aim_yaw: float = 0.0,
	aim_pitch: float = 0.0,
	strafe_ratio: float = 0.0,
	vert_vel: float = 0.0
) -> void:
	if _gun_holder == null:
		return
	var dt: float = clampf(delta, 0.001, 0.08)
	_idle_time += dt

	# Smooth ADS interpolation curve
	var ads_target: float = 1.0 if (is_ads and not _weapon_is_blade) else 0.0
	var ads_speed: float = 15.0 if ads_target > _ads_blend else 18.0
	_ads_blend = lerpf(_ads_blend, ads_target, clampf(dt * ads_speed, 0.0, 1.0))
	var ads_ease: float = _ads_blend * _ads_blend * (3.0 - 2.0 * _ads_blend)

	# Spring-damped mouse look counter-inertia sway
	if not _sway_initialized:
		_last_yaw = aim_yaw
		_last_pitch = aim_pitch
		_sway_initialized = true
	var dyaw: float = wrapf(aim_yaw - _last_yaw, -PI, PI)
	var dpitch: float = aim_pitch - _last_pitch
	_last_yaw = aim_yaw
	_last_pitch = aim_pitch
	var sway_scale: float = lerpf(0.050, 0.013, ads_ease)
	var sway_target: Vector2 = Vector2(
		clampf(dyaw * 2.5, -1.0, 1.0),
		clampf(-dpitch * 2.5, -1.0, 1.0)
	) * sway_scale
	var sway_stiff: float = lerpf(165.0, 220.0, ads_ease)
	var sway_damp: float = lerpf(19.0, 25.0, ads_ease)
	var sway_force: Vector2 = (sway_target - _sway_pos) * sway_stiff - _sway_vel * sway_damp
	_sway_vel += sway_force * dt
	_sway_pos += _sway_vel * dt
	var target_sway_roll: float = clampf(dyaw * 2.2, -1.0, 1.0) * lerpf(0.042, 0.010, ads_ease)
	_sway_roll = lerpf(_sway_roll, target_sway_roll, clampf(dt * 12.0, 0.0, 1.0))

	# Landing spring compression & airborne vertical inertia lag
	if not _was_grounded and grounded and vert_vel < -2.4:
		_land_vel -= clampf(absf(vert_vel) * 0.085, 0.16, 0.52)
	_was_grounded = grounded
	_land_vel += (-_land_spring * 135.0 - _land_vel * 16.5) * dt
	_land_spring += _land_vel * dt
	var air_target_y: float = 0.0 if grounded else clampf(-vert_vel * 0.0042, -0.022, 0.022)
	_air_lag_y = lerpf(_air_lag_y, air_target_y, clampf(dt * 11.0, 0.0, 1.0))

	# Recoil pitch/kick/roll damped recovery springs (snappy impulse, controlled settle!)
	var r_stiff: float = 280.0 if _weapon_is_pistol else (195.0 if _weapon_is_sniper else 240.0)
	var r_damp: float = 22.0 if _weapon_is_pistol else (17.5 if _weapon_is_sniper else 20.5)
	_recoil_z_vel += (-_recoil_z * r_stiff - _recoil_z_vel * r_damp) * dt
	_recoil_z = clampf(_recoil_z + _recoil_z_vel * dt, -0.02, 0.16)
	_recoil_pitch_vel += (-_recoil_pitch * (r_stiff * 0.92) - _recoil_pitch_vel * (r_damp * 0.92)) * dt
	_recoil_pitch = clampf(_recoil_pitch + _recoil_pitch_vel * dt, -0.04, 0.22)
	_recoil_roll_vel += (-_recoil_roll * 200.0 - _recoil_roll_vel * 18.0) * dt
	_recoil_roll = clampf(_recoil_roll + _recoil_roll_vel * dt, -0.10, 0.10)

	_slide_kick = _slide_kick * exp(-dt * 24.0)
	if _slide_kick < 0.003:
		_slide_kick = 0.0
	_slash_timer = maxf(0.0, _slash_timer - dt * 3.45)
	_stab_timer = maxf(0.0, _stab_timer - dt * 1.48)

	# Smooth equip / deploy raise arc
	if equipping:
		if not _equip_was_active:
			_equip_progress = 0.0
			_equip_was_active = true
		_equip_progress = minf(1.0, _equip_progress + dt * 2.2)
	else:
		_equip_was_active = false
		_equip_progress = minf(1.0, _equip_progress + dt * 4.4)
	var eq_inv: float = 1.0 - _equip_progress
	var equip_arc: float = eq_inv * eq_inv * (1.0 + 0.35 * _equip_progress)

	# Crisp muzzle flash decay & brief OmniLight3D pulse
	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _flash_timer <= 0.0:
			_flash_timer = 0.0
			if _muzzle_flash != null:
				_muzzle_flash.visible = false
		elif _muzzle_flash != null:
			var t: float = 1.0 - clampf(_flash_timer / maxf(0.008, _flash_duration), 0.0, 1.0)
			var pop: float = lerpf(0.84, 1.24, t / 0.24) if t < 0.24 else lerpf(1.24, 0.35, (t - 0.24) / 0.76)
			_muzzle_flash.scale = Vector3(
				_flash_base_scale * pop,
				_flash_base_scale * lerpf(0.82, 0.28, t),
				_flash_base_scale * lerpf(0.88, 1.18, t)
			)
			_muzzle_flash.rotation.z = _flash_base_rot_z
			var fade: float = pow(1.0 - t, 1.65)
			if _flash_core_inst_mat != null:
				_flash_core_inst_mat.albedo_color.a = (0.78 if _weapon_is_silenced else 0.96) * fade
			if _flash_outer_inst_mat != null:
				_flash_outer_inst_mat.albedo_color.a = (0.42 if _weapon_is_silenced else 0.82) * fade

	if _light_timer > 0.0 and _muzzle_light != null:
		_light_timer -= dt
		if _light_timer <= 0.0:
			_light_timer = 0.0
			_muzzle_light.light_energy = 0.0
			_muzzle_light.visible = false
		else:
			var lt: float = clampf(_light_timer / maxf(0.008, _light_duration), 0.0, 1.0)
			_muzzle_light.light_energy = _light_peak * lt * lt

	# Crisp multi-stage reload choreography (with left hand following mag!)
	var reload_pos: Vector3 = Vector3.ZERO
	var reload_rot: Vector3 = Vector3.ZERO
	var lh_off_pos: Vector3 = Vector3.ZERO
	var lh_off_rot: Vector3 = Vector3.ZERO
	if reloading:
		if not _is_reloading_anim:
			_is_reloading_anim = true
			_reload_phase = 0.0
		_reload_phase = clampf(_reload_phase + dt / _reload_duration, 0.0, 1.0)
		var rp: float = _reload_phase
		var cant: float = sin(smoothstep(0.0, 0.88, rp) * PI)
		var seat_tap: float = 0.0
		if rp > 0.63 and rp < 0.75:
			seat_tap = sin(((rp - 0.63) / 0.12) * PI)
		reload_pos = Vector3(-0.042 * cant, -0.068 * cant + 0.016 * seat_tap, 0.028 * cant)
		reload_rot = Vector3(-0.20 * cant + 0.055 * seat_tap, 0.16 * cant, 0.54 * cant - 0.05 * seat_tap)
		# Magazine release, drop & crisp lock-in
		if _mag_node != null:
			var mag_drop: float = 0.0
			if rp > 0.14 and rp < 0.42:
				mag_drop = smoothstep(0.14, 0.34, rp)
			elif rp >= 0.42 and rp < 0.70:
				mag_drop = 1.0 - smoothstep(0.46, 0.68, rp)
			_mag_node.position = _mag_base_pos + Vector3(0.0, -0.19 * mag_drop, 0.022 * mag_drop)
			lh_off_pos = Vector3(0.025 * mag_drop, -0.16 * mag_drop, 0.06 * mag_drop)
			lh_off_rot = Vector3(-18.0 * mag_drop, 0.0, 8.0 * mag_drop)
		elif _cylinder_node != null:
			# Revolver side-cant spin reload
			var spin_c: float = smoothstep(0.18, 0.78, rp)
			_cyl_target_rot = maxf(_cyl_target_rot, spin_c * TAU)
			reload_rot.z += 0.36 * cant
		# Rack charging handle / slide cleanly at end of reload
		if rp > 0.76 and rp < 0.94:
			var rack: float = sin(((rp - 0.76) / 0.18) * PI)
			reload_pos.z += 0.030 * rack
			reload_rot.x += 0.065 * rack
			if _slide_node != null:
				_slide_node.position = _slide_base_pos + Vector3(0.0, 0.0, 0.058 * rack)
	else:
		_is_reloading_anim = false
		_reload_phase = 0.0
		if _mag_node != null:
			_mag_node.position = _mag_node.position.lerp(_mag_base_pos, clampf(dt * 20.0, 0.0, 1.0))

	if _hand_left != null and _hand_left.visible:
		_hand_left.position = _hand_left.position.lerp(_hand_left_base_pos + lh_off_pos, clampf(dt * 18.0, 0.0, 1.0))
		_hand_left.rotation_degrees = _hand_left.rotation_degrees.lerp(_hand_left_base_rot + lh_off_rot, clampf(dt * 18.0, 0.0, 1.0))

	# Moving sub-parts: reciprocating slide/bolt, Bucky pump action, Sheriff indexed cylinder spring
	if _slide_node != null and not reloading:
		_slide_node.position = _slide_base_pos + Vector3(0.0, 0.0, _slide_kick * 0.054)
	var pump_rot_x: float = 0.0
	if _pump_node != null:
		if _pump_timer > 0.0:
			_pump_timer = maxf(0.0, _pump_timer - dt * 2.1)
			var pump_curve: float = sin(_pump_timer * PI)
			_pump_node.position = _pump_base_pos + Vector3(0.0, 0.0, pump_curve * 0.095)
			pump_rot_x = pump_curve * 0.055
		else:
			_pump_node.position = _pump_base_pos
	if _cylinder_node != null:
		_cyl_vel += ((_cyl_target_rot - _cyl_current_rot) * 240.0 - _cyl_vel * 20.0) * dt
		_cyl_current_rot += _cyl_vel * dt
		_cylinder_node.rotation.z = _cyl_current_rot

	# Natural subtle figure-8 walk/run bob (calmer when ADS/walking/crouching via pow curve)
	var move_ratio: float = clampf(horiz_speed / 5.7, 0.0, 1.1) if (grounded and horiz_speed > 0.30) else 0.0
	_bob_weight = lerpf(_bob_weight, move_ratio, clampf(dt * 10.0, 0.0, 1.0))
	if grounded and horiz_speed > 0.30:
		_sway_time += dt * lerpf(4.6, 10.8, clampf(horiz_speed / 6.2, 0.0, 1.0))
	var bob_amp: float = pow(clampf(_bob_weight, 0.0, 1.0), 1.45) * lerpf(0.0105, 0.0022, ads_ease)
	var bob_x: float = sin(_sway_time * 0.5) * bob_amp * 0.95
	var bob_y: float = (sin(_sway_time) * 0.65 - absf(sin(_sway_time * 0.5)) * 0.35) * bob_amp
	var bob_roll: float = cos(_sway_time * 0.5) * bob_amp * 1.15
	var bob_off: Vector3 = Vector3(bob_x, bob_y, 0.0)

	# Gentle layered breathing idle settle
	var breath_amp: float = lerpf(0.0022, 0.0005, ads_ease)
	var breath_wave: float = sin(_idle_time * 1.85) * 0.72 + sin(_idle_time * 0.92 + 0.8) * 0.28
	var breath_off: Vector3 = Vector3(cos(_idle_time * 0.95) * breath_amp * 0.45, breath_wave * breath_amp, 0.0)
	var breath_pitch: float = breath_wave * lerpf(0.0045, 0.0010, ads_ease)

	# Tactile alternating melee slash sweep & coiled heavy forward stab
	var slash_pos: Vector3 = Vector3.ZERO
	var slash_rot: Vector3 = Vector3.ZERO
	if _weapon_is_blade and _slash_timer > 0.0:
		var t: float = 1.0 - _slash_timer
		var s_arc: float = sin(pow(t, 0.78) * PI)
		slash_pos = Vector3(-0.22 * s_arc * _slash_alt - (0.04 if _slash_alt < 0.0 else 0.0), 0.045 * s_arc, -0.11 * s_arc)
		slash_rot = Vector3(-0.40 * s_arc, 1.18 * s_arc * _slash_alt, -0.82 * s_arc * _slash_alt)
	elif _weapon_is_blade and _stab_timer > 0.0:
		var st: float = 1.0 - _stab_timer
		var thrust: float = 0.0
		if st < 0.16:
			thrust = -0.38 * sin((st / 0.16) * PI * 0.5)
		elif st < 0.36:
			var u: float = (st - 0.16) / 0.20
			thrust = lerpf(-0.38, 1.0, sin(u * PI * 0.5))
		else:
			var r: float = (st - 0.36) / 0.64
			thrust = 1.0 - (r * r * (3.0 - 2.0 * r))
		slash_pos = Vector3(-0.13 * maxf(0.0, thrust), 0.025 * thrust, -0.28 * thrust)
		slash_rot = Vector3(-0.20 * thrust, 0.36 * maxf(0.0, thrust), -0.68 * maxf(0.0, thrust))

	if _ability_orb != null and _ability_orb.visible:
		var pulse: float = 1.0 + sin(_idle_time * 7.2) * 0.10
		_ability_orb.scale = Vector3.ONE * pulse
		_ability_orb.position.y = 0.03 + sin(_idle_time * 4.2) * 0.011

	var target_base: Vector3 = _base_pos.lerp(_ads_pos, ads_ease)
	var kick_amt: float = lerpf(1.0, 0.48, ads_ease)
	var kick_pos: Vector3 = Vector3(0.0, _recoil_z * 0.18 * kick_amt, _recoil_z * 0.85 * kick_amt)
	var equip_pos: Vector3 = Vector3(0.048 * equip_arc, -0.22 * equip_arc, 0.055 * equip_arc)
	var strafe_off: Vector3 = Vector3(-strafe_ratio * lerpf(0.013, 0.0025, ads_ease), 0.0, 0.0)

	var target_pos: Vector3 = (
		target_base + bob_off + breath_off + kick_pos + equip_pos + reload_pos + slash_pos + strafe_off
		+ Vector3(_sway_pos.x, _sway_pos.y + _land_spring + _air_lag_y, 0.0)
	)
	_gun_holder.position = _gun_holder.position.lerp(target_pos, clampf(dt * 24.0, 0.0, 1.0))

	var strafe_tilt: float = -strafe_ratio * lerpf(0.048, 0.012, ads_ease)
	var knife_equip_spin: float = equip_arc * 1.05 if _weapon_is_blade else 0.0
	var base_r: Vector3 = _base_rot.lerp(Vector3.ZERO, ads_ease)
	var target_rot: Vector3 = base_r + Vector3(
		_recoil_pitch * 0.88 * kick_amt - equip_arc * 0.56 + _sway_pos.y * 0.85 + breath_pitch + pump_rot_x,
		_sway_pos.x * 1.35 - equip_arc * 0.24,
		strafe_tilt + _sway_roll + bob_roll + _recoil_roll * 0.45 * kick_amt + knife_equip_spin
	) + reload_rot + slash_rot
	_gun_holder.rotation = _gun_holder.rotation.lerp(target_rot, clampf(dt * 24.0, 0.0, 1.0))
	_sync_vm_camera()

func get_muzzle_world_pos() -> Vector3:
	if _muzzle_flash != null and is_inside_tree():
		return _muzzle_flash.global_position
	return global_position
