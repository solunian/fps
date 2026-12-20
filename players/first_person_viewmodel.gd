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
var _ability_orb: MeshInstance3D = null
var _ability_orb_mat: StandardMaterial3D = null
var _ability_utype: int = GameEnums.UtilityType.NONE
var _hand_right: Node3D
var _hand_left: Node3D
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

# Animation state
var _flash_timer: float = 0.0
var _flash_duration: float = 0.075
var _flash_base_scale: float = 1.0
var _flash_base_rot_z: float = 0.0
var _flash_core_inst_mat: StandardMaterial3D = null
var _flash_outer_inst_mat: StandardMaterial3D = null
var _recoil_kick: float = 0.0
var _recoil_roll: float = 0.0
var _slide_kick: float = 0.0
var _pump_timer: float = 0.0
var _slash_timer: float = 0.0
var _stab_timer: float = 0.0
var _sway_time: float = 0.0
var _idle_time: float = 0.0
var _equip_dip: float = 0.0
var _reload_phase: float = 0.0
var _reload_duration: float = 1.8
var _is_reloading_anim: bool = false
var _land_spring: float = 0.0
var _land_vel: float = 0.0
var _was_grounded: bool = true

# Mouse inertia sway
var _last_yaw: float = 0.0
var _last_pitch: float = 0.0
var _sway_offset: Vector2 = Vector2.ZERO
var _sway_initialized: bool = false

# Weapon config
var _current_weapon_id: String = ""
var _weapon_is_blade: bool = false
var _weapon_is_silenced: bool = false
var _weapon_is_pistol: bool = false
var _base_pos: Vector3 = Vector3(0.24, -0.20, -0.45)
var _ads_pos: Vector3 = Vector3(0.0, -0.165, -0.34)
var _base_rot: Vector3 = Vector3(0.0, 0.06, 0.0)

static var _glove_mat: StandardMaterial3D = null
static var _cuff_mat: StandardMaterial3D = null
static var _flash_core_mat: StandardMaterial3D = null
static var _flash_outer_mat: StandardMaterial3D = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_mats()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_mats()
	return [_glove_mat, _cuff_mat, _flash_core_mat, _flash_outer_mat]

func _ready() -> void:
	_ensure_mats()
	_build_overlay_viewport()
	visibility_changed.connect(_sync_overlay_visibility)
	_gun_holder = Node3D.new()
	_gun_holder.position = _base_pos
	add_child(_gun_holder)

	_build_muzzle_flash()
	_build_ability_orb()
	_build_hands()
	_set_render_layer_recursive(_gun_holder)
	_sync_overlay_visibility()

func _build_overlay_viewport() -> void:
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
	sm.radial_segments = 12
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
	_glove_mat = StandardMaterial3D.new()
	_glove_mat.albedo_color = Color(0.11, 0.125, 0.15)
	_glove_mat.roughness = 0.62
	_glove_mat.metallic = 0.18

	_cuff_mat = StandardMaterial3D.new()
	_cuff_mat.albedo_color = Color(0.20, 0.23, 0.28)
	_cuff_mat.roughness = 0.72
	_cuff_mat.metallic = 0.08

	_flash_core_mat = StandardMaterial3D.new()
	_flash_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_core_mat.albedo_color = Color(1.0, 0.96, 0.78, 0.96)
	_flash_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_flash_outer_mat = StandardMaterial3D.new()
	_flash_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_outer_mat.albedo_color = Color(1.0, 0.68, 0.24, 0.85)
	_flash_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

func _build_muzzle_flash() -> void:
	_muzzle_flash = Node3D.new()
	_muzzle_flash.visible = false
	_flash_core_inst_mat = _flash_core_mat.duplicate() as StandardMaterial3D
	_flash_outer_inst_mat = _flash_outer_mat.duplicate() as StandardMaterial3D
	# Clean Valorant-style horizontal side-vent flash (stays flat off the sight line)
	for side: float in [-1.0, 1.0]:
		var jet: MeshInstance3D = MeshInstance3D.new()
		var jm: CylinderMesh = CylinderMesh.new()
		jm.top_radius = 0.002
		jm.bottom_radius = 0.024
		jm.height = 0.30
		jm.radial_segments = 5
		jm.rings = 1
		jet.mesh = jm
		jet.rotation_degrees = Vector3(0.0, 0.0, -90.0 * side)
		jet.position = Vector3(side * 0.17, -0.004, 0.0)
		jet.material_override = _flash_outer_inst_mat
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_muzzle_flash.add_child(jet)
	# Subtle thin horizontal base streak spanning the brake
	var bar: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.32, 0.022, 0.014)
	bar.mesh = bm
	bar.position = Vector3(0.0, -0.004, 0.0)
	bar.material_override = _flash_outer_inst_mat
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.add_child(bar)
	# Compact hot core right at the muzzle tip
	var core: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.032
	sm.height = 0.044
	sm.radial_segments = 6
	sm.rings = 3
	core.mesh = sm
	core.material_override = _flash_core_inst_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash.add_child(core)
	_gun_holder.add_child(_muzzle_flash)

func _build_hands() -> void:
	_sleeve_mat_r = StandardMaterial3D.new()
	_sleeve_mat_r.albedo_color = Color(0.95, 0.30, 0.28)
	_sleeve_mat_r.roughness = 0.50
	_sleeve_mat_r.metallic = 0.16
	_sleeve_mat_l = _sleeve_mat_r

	_hand_right = _make_hand_arm(true)
	_hand_left = _make_hand_arm(false)
	_gun_holder.add_child(_hand_right)
	_gun_holder.add_child(_hand_left)

func _make_hand_arm(is_right: bool) -> Node3D:
	var root: Node3D = Node3D.new()
	var sgn: float = 1.0 if is_right else -1.0

	# Tactical gloved hand gripping cleanly
	var palm: MeshInstance3D = MeshInstance3D.new()
	var pm: BoxMesh = BoxMesh.new()
	pm.size = Vector3(0.056, 0.052, 0.078)
	palm.mesh = pm
	palm.position = Vector3(sgn * 0.008, -0.012, 0.0)
	palm.material_override = _glove_mat
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(palm)

	# Subtle armored knuckle guard accent
	var kn: MeshInstance3D = MeshInstance3D.new()
	var km: BoxMesh = BoxMesh.new()
	km.size = Vector3(0.058, 0.014, 0.044)
	kn.mesh = km
	kn.position = Vector3(sgn * 0.010, 0.014, -0.010)
	kn.material_override = _sleeve_mat_r
	kn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(kn)

	# Sleek angled forearm cuff molded tightly to palm, angling downward off the bottom edge
	var arm_pivot: Node3D = Node3D.new()
	arm_pivot.position = Vector3(sgn * 0.006, -0.016, 0.018)
	arm_pivot.rotation_degrees = Vector3(32.0, 12.0, 0.0) if is_right else Vector3(34.0, -24.0, 0.0)
	root.add_child(arm_pivot)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var am: BoxMesh = BoxMesh.new()
	am.size = Vector3(0.056, 0.052, 0.30)
	arm.mesh = am
	arm.position = Vector3(0.0, 0.0, 0.15)
	arm.material_override = _cuff_mat
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_pivot.add_child(arm)

	# Clean team-colored tactical sleeve band
	var stripe: MeshInstance3D = MeshInstance3D.new()
	var stm: BoxMesh = BoxMesh.new()
	stm.size = Vector3(0.060, 0.014, 0.16)
	stripe.mesh = stm
	stripe.position = Vector3(0.0, 0.022, 0.14)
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

	# Cache moving part references (guard with explicit has_meta blocks to avoid Godot 4.7 missing-meta error spam)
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

	var muz: Vector3 = Vector3(0, 0.02, -0.5)
	if _gun_mesh.has_meta("muzzle_pos"):
		muz = _gun_mesh.get_meta("muzzle_pos") as Vector3
	_muzzle_flash.position = muz
	_muzzle_flash.visible = false

	# Position tactical gloved hands cleanly on the gun's grip & handguard
	var gpos: Vector3 = Vector3(0, -0.06, 0.09)
	if _gun_mesh.has_meta("grip_pos"):
		gpos = _gun_mesh.get_meta("grip_pos") as Vector3
	_hand_right.position = gpos + Vector3(0.012, 0.008, 0.008)
	_hand_right.rotation_degrees = Vector3(6, 0, -4)
	if _weapon_is_blade:
		_hand_left.visible = false
		_base_pos = Vector3(0.24, -0.22, -0.37)
		_base_rot = Vector3(0.08, 0.22, -0.10)
	elif _gun_mesh.has_meta("foregrip_pos"):
		_hand_left.visible = true
		var fpos: Vector3 = _gun_mesh.get_meta("foregrip_pos") as Vector3
		_hand_left.position = fpos + Vector3(-0.020, -0.008, 0.018)
		_hand_left.rotation_degrees = Vector3(0, 0, 12)
		_base_pos = Vector3(0.24, -0.20, -0.45)
		_base_rot = Vector3(0.0, 0.065, 0.0)
	else:
		# Pistol two-hand tactical support cup
		_hand_left.visible = true
		_hand_left.position = gpos + Vector3(-0.032, -0.010, -0.012)
		_hand_left.rotation_degrees = Vector3(4, 10, 16)
		_base_pos = Vector3(0.21, -0.19, -0.40)
		_base_rot = Vector3(0.0, 0.045, 0.0)

	_reload_duration = maxf(0.8, w.reload_time)
	_is_reloading_anim = false
	_reload_phase = 0.0
	_equip_dip = 1.0
	_slash_timer = 0.0
	_stab_timer = 0.0
	_pump_timer = 0.0

func set_scoped_hidden(hidden_for_scope: bool) -> void:
	visible = not hidden_for_scope

func trigger_fire(is_melee: bool = false, is_heavy_melee: bool = false) -> void:
	if is_melee or _weapon_is_blade:
		if is_heavy_melee:
			_stab_timer = 1.0
			_slash_timer = 0.0
			_recoil_kick = 0.55
		else:
			_slash_timer = 1.0
			_stab_timer = 0.0
			_recoil_kick = 0.35
		return
	_recoil_kick = 1.0
	_slide_kick = 1.0
	_recoil_roll = randf_range(-1.0, 1.0)
	if _pump_node != null:
		_pump_timer = 1.0
	if _cylinder_node != null:
		_cyl_target_rot += TAU / 6.0
	if _muzzle_flash != null:
		_muzzle_flash.visible = true
		_flash_base_rot_z = randf_range(-0.04, 0.04)
		_muzzle_flash.rotation.z = _flash_base_rot_z
		_flash_base_scale = randf_range(0.45, 0.60) if _weapon_is_silenced else randf_range(1.08, 1.38)
		_muzzle_flash.scale = Vector3(_flash_base_scale * 0.78, _flash_base_scale * 0.68, _flash_base_scale * 0.78)
		_flash_duration = 0.045 if _weapon_is_silenced else 0.075
		_flash_timer = _flash_duration
		if _flash_core_inst_mat != null:
			_flash_core_inst_mat.albedo_color.a = 0.92
		if _flash_outer_inst_mat != null:
			_flash_outer_inst_mat.albedo_color.a = 0.84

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

	# Mouse look inertia sway
	if not _sway_initialized:
		_last_yaw = aim_yaw
		_last_pitch = aim_pitch
		_sway_initialized = true
	var dyaw: float = wrapf(aim_yaw - _last_yaw, -PI, PI)
	var dpitch: float = aim_pitch - _last_pitch
	_last_yaw = aim_yaw
	_last_pitch = aim_pitch
	var sway_scale: float = 0.015 if is_ads else 0.048
	var target_sway: Vector2 = Vector2(clampf(dyaw * 2.2, -1.0, 1.0), clampf(-dpitch * 2.2, -1.0, 1.0)) * sway_scale
	_sway_offset = _sway_offset.lerp(target_sway, clampf(dt * 14.0, 0.0, 1.0))

	# Landing spring compression & recovery
	if not _was_grounded and grounded and vert_vel < -2.5:
		_land_vel -= clampf(absf(vert_vel) * 0.09, 0.18, 0.55)
	_was_grounded = grounded
	_land_vel += (-_land_spring * 120.0 - _land_vel * 14.0) * dt
	_land_spring += _land_vel * dt

	# Decay recoil & flash
	_recoil_kick = maxf(0.0, _recoil_kick - dt * 11.5)
	_recoil_roll = lerpf(_recoil_roll, 0.0, clampf(dt * 12.0, 0.0, 1.0))
	_slide_kick = maxf(0.0, _slide_kick - dt * 16.0)
	_slash_timer = maxf(0.0, _slash_timer - dt * 3.6)
	_stab_timer = maxf(0.0, _stab_timer - dt * 1.45)
	_equip_dip = lerpf(_equip_dip, 1.0 if equipping else 0.0, clampf(dt * 11.0, 0.0, 1.0))

	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _flash_timer <= 0.0:
			_flash_timer = 0.0
			if _muzzle_flash != null:
				_muzzle_flash.visible = false
		elif _muzzle_flash != null:
			var t: float = 1.0 - clampf(_flash_timer / maxf(0.01, _flash_duration), 0.0, 1.0)
			# Expand sideways along X, keep Y flat so sight picture stays unobstructed
			var x_sc: float = _flash_base_scale * (lerpf(0.78, 1.36, t / 0.22) if t < 0.22 else lerpf(1.36, 0.25, (t - 0.22) / 0.78))
			var y_sc: float = _flash_base_scale * lerpf(0.68, 0.20, t)
			_muzzle_flash.scale = Vector3(x_sc, y_sc, _flash_base_scale * lerpf(0.78, 0.45, t))
			_muzzle_flash.rotation.z = _flash_base_rot_z
			var fade: float = pow(1.0 - t, 1.5)
			if _flash_core_inst_mat != null:
				_flash_core_inst_mat.albedo_color.a = 0.92 * fade
			if _flash_outer_inst_mat != null:
				_flash_outer_inst_mat.albedo_color.a = 0.84 * fade

	# Multi-stage reload sequence
	var reload_pos: Vector3 = Vector3.ZERO
	var reload_rot: Vector3 = Vector3.ZERO
	if reloading:
		if not _is_reloading_anim:
			_is_reloading_anim = true
			_reload_phase = 0.0
		_reload_phase = clampf(_reload_phase + dt / _reload_duration, 0.0, 1.0)
		var rp: float = _reload_phase
		var cant: float = sin(clampf(rp / 0.85, 0.0, 1.0) * PI)
		reload_pos = Vector3(-0.045 * cant, -0.075 * cant, 0.03 * cant)
		reload_rot = Vector3(-0.22 * cant, 0.18 * cant, 0.52 * cant)
		# Animate magazine drop out & snap back in!
		if _mag_node != null:
			var mag_drop: float = 0.0
			if rp > 0.15 and rp < 0.72:
				mag_drop = sin(((rp - 0.15) / 0.57) * PI)
			_mag_node.position = _mag_base_pos + Vector3(0.0, -0.18 * mag_drop, 0.02 * mag_drop)
		# Rack charging handle / slide at end of reload
		if rp > 0.78 and rp < 0.94:
			var rack: float = sin(((rp - 0.78) / 0.16) * PI)
			reload_pos.z += 0.032 * rack
			reload_rot.x += 0.06 * rack
			if _slide_node != null:
				_slide_node.position = _slide_base_pos + Vector3(0.0, 0.0, 0.055 * rack)
	else:
		_is_reloading_anim = false
		_reload_phase = 0.0
		if _mag_node != null:
			_mag_node.position = _mag_node.position.lerp(_mag_base_pos, clampf(dt * 18.0, 0.0, 1.0))

	# Moving sub-parts: reciprocating slide/bolt, Bucky pump action, Sheriff cylinder spin
	if _slide_node != null and not reloading:
		_slide_node.position = _slide_base_pos + Vector3(0.0, 0.0, _slide_kick * 0.052)
	if _pump_node != null:
		if _pump_timer > 0.0:
			_pump_timer = maxf(0.0, _pump_timer - dt * 2.2)
			var pump_curve: float = sin(_pump_timer * PI)
			_pump_node.position = _pump_base_pos + Vector3(0.0, 0.0, pump_curve * 0.095)
		else:
			_pump_node.position = _pump_base_pos
	if _cylinder_node != null:
		_cylinder_node.rotation.z = lerpf(_cylinder_node.rotation.z, _cyl_target_rot, clampf(dt * 16.0, 0.0, 1.0))

	# Walk/Run figure-8 bob + subtle idle breathing
	var bob_amp: float = 0.0
	if grounded and horiz_speed > 0.35:
		_sway_time += dt * horiz_speed * 1.95
		bob_amp = clampf(horiz_speed / 5.7, 0.0, 1.0) * (0.003 if is_ads else 0.011)
	var bob_off: Vector3 = Vector3(cos(_sway_time * 0.5) * bob_amp, sin(_sway_time) * -bob_amp * 0.8, 0.0)
	var breath_amp: float = 0.0008 if is_ads else 0.0028
	var breath_off: Vector3 = Vector3(cos(_idle_time * 1.2) * breath_amp * 0.5, sin(_idle_time * 2.1) * breath_amp, 0.0)

	# Airborne subtle dip/lift
	var air_y: float = 0.0 if grounded else clampf(-vert_vel * 0.004, -0.025, 0.025)

	# Melee diagonal slash sweep or heavy right-click forward stab
	var slash_pos: Vector3 = Vector3.ZERO
	var slash_rot: Vector3 = Vector3.ZERO
	if _weapon_is_blade and _slash_timer > 0.0:
		var t: float = 1.0 - _slash_timer
		var s_arc: float = sin(t * PI)
		slash_pos = Vector3(-0.24 * s_arc, 0.04 * s_arc, -0.10 * s_arc)
		slash_rot = Vector3(-0.42 * s_arc, 1.15 * s_arc, -0.78 * s_arc)
	elif _weapon_is_blade and _stab_timer > 0.0:
		var st: float = 1.0 - _stab_timer
		var thrust: float = 0.0
		if st < 0.16:
			thrust = -0.35 * sin((st / 0.16) * PI * 0.5)
		elif st < 0.38:
			var u: float = (st - 0.16) / 0.22
			thrust = lerpf(-0.35, 1.0, sin(u * PI * 0.5))
		else:
			var r: float = (st - 0.38) / 0.62
			thrust = 1.0 - (r * r * (3.0 - 2.0 * r))
		slash_pos = Vector3(-0.14 * maxf(0.0, thrust), 0.02 * thrust, -0.26 * thrust)
		slash_rot = Vector3(-0.22 * thrust, 0.35 * maxf(0.0, thrust), -0.58 * maxf(0.0, thrust))

	if _ability_orb != null and _ability_orb.visible:
		var pulse: float = 1.0 + sin(_idle_time * 7.5) * 0.12
		_ability_orb.scale = Vector3.ONE * pulse
		_ability_orb.position.y = 0.03 + sin(_idle_time * 4.5) * 0.012
	var target_base: Vector3 = _ads_pos if is_ads else _base_pos
	var kick_amt: float = 0.55 if is_ads else 1.0
	var kick_pos: Vector3 = Vector3(0.0, _recoil_kick * 0.014 * kick_amt, _recoil_kick * 0.058 * kick_amt)
	var equip_pos: Vector3 = Vector3(0.04 * _equip_dip, -0.22 * _equip_dip, 0.06 * _equip_dip)
	var strafe_off: Vector3 = Vector3(-strafe_ratio * (0.003 if is_ads else 0.014), 0.0, 0.0)

	var target_pos: Vector3 = target_base + bob_off + breath_off + kick_pos + equip_pos + reload_pos + slash_pos + strafe_off + Vector3(_sway_offset.x, _sway_offset.y + _land_spring + air_y, 0.0)
	_gun_holder.position = _gun_holder.position.lerp(target_pos, clampf(dt * 20.0, 0.0, 1.0))

	var strafe_tilt: float = -strafe_ratio * (0.015 if is_ads else 0.052)
	var knife_equip_spin: float = _equip_dip * 0.95 if _weapon_is_blade else 0.0
	var target_rot: Vector3 = (Vector3.ZERO if is_ads else _base_rot) + Vector3(
		_recoil_kick * 0.095 * kick_amt - _equip_dip * 0.52 + _sway_offset.y * 0.9,
		_sway_offset.x * 1.4 - _equip_dip * 0.25,
		strafe_tilt + _recoil_roll * 0.022 * kick_amt + knife_equip_spin
	) + reload_rot + slash_rot
	_gun_holder.rotation = _gun_holder.rotation.lerp(target_rot, clampf(dt * 20.0, 0.0, 1.0))
	_sync_vm_camera()

func get_muzzle_world_pos() -> Vector3:
	if _muzzle_flash != null and is_inside_tree():
		return _muzzle_flash.global_position
	return global_position
