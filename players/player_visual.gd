class_name PlayerVisual
extends Node3D

var team_color: Color = Color(0.85, 0.35, 0.25)
var _body_root: Node3D
var _head_mesh: MeshInstance3D
var _torso_mesh: MeshInstance3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _weapon_anchor: Node3D
var _weapon_mesh: Node3D
var _overhead_marker: MeshInstance3D
var _accent_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D
var _skin_mat: StandardMaterial3D

var _walk_phase: float = 0.0
var _recoil_anim: float = 0.0
var _current_weapon_id: String = ""
var _is_dead: bool = false

func _ready() -> void:
	_build_model()

func _build_model() -> void:
	_body_root = Node3D.new()
	add_child(_body_root)

	_accent_mat = StandardMaterial3D.new()
	_accent_mat.albedo_color = team_color
	_accent_mat.roughness = 0.55

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = Color(0.24, 0.26, 0.30)
	_body_mat.roughness = 0.72

	_skin_mat = StandardMaterial3D.new()
	_skin_mat.albedo_color = Color(0.76, 0.64, 0.55)
	_skin_mat.roughness = 0.78

	# Legs
	_left_leg = _make_limb(Vector3(-0.14, 0.80, 0.0), Vector3(0.18, 0.80, 0.19), _body_mat, -0.40)
	_right_leg = _make_limb(Vector3(0.14, 0.80, 0.0), Vector3(0.18, 0.80, 0.19), _body_mat, -0.40)
	_body_root.add_child(_left_leg)
	_body_root.add_child(_right_leg)

	# Torso (with team chest accent band)
	_torso_mesh = MeshInstance3D.new()
	var tbox: BoxMesh = BoxMesh.new()
	tbox.size = Vector3(0.46, 0.60, 0.26)
	_torso_mesh.mesh = tbox
	_torso_mesh.position = Vector3(0.0, 1.12, 0.0)
	_torso_mesh.material_override = _body_mat
	_body_root.add_child(_torso_mesh)

	var vest: MeshInstance3D = MeshInstance3D.new()
	var vbox: BoxMesh = BoxMesh.new()
	vbox.size = Vector3(0.48, 0.28, 0.29)
	vest.mesh = vbox
	vest.position = Vector3(0.0, 1.18, 0.0)
	vest.material_override = _accent_mat
	_body_root.add_child(vest)

	# Head + helmet visor
	_head_mesh = MeshInstance3D.new()
	var hmesh: BoxMesh = BoxMesh.new()
	hmesh.size = Vector3(0.28, 0.30, 0.28)
	_head_mesh.mesh = hmesh
	_head_mesh.position = Vector3(0.0, 1.60, 0.0)
	_head_mesh.material_override = _skin_mat
	_body_root.add_child(_head_mesh)

	var helmet: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(0.31, 0.14, 0.31)
	helmet.mesh = hm
	helmet.position = Vector3(0.0, 0.10, 0.0)
	helmet.material_override = _accent_mat
	_head_mesh.add_child(helmet)

	var visor: MeshInstance3D = MeshInstance3D.new()
	var vm: BoxMesh = BoxMesh.new()
	vm.size = Vector3(0.24, 0.06, 0.04)
	visor.mesh = vm
	visor.position = Vector3(0.0, 0.01, -0.145)
	var vmat: StandardMaterial3D = StandardMaterial3D.new()
	vmat.albedo_color = Color(0.09, 0.12, 0.16)
	vmat.roughness = 0.2
	visor.material_override = vmat
	_head_mesh.add_child(visor)

	# Arms
	_left_arm = _make_limb(Vector3(-0.32, 1.36, 0.0), Vector3(0.14, 0.56, 0.14), _body_mat, -0.22)
	_right_arm = _make_limb(Vector3(0.32, 1.36, 0.0), Vector3(0.14, 0.56, 0.14), _body_mat, -0.22)
	_body_root.add_child(_left_arm)
	_body_root.add_child(_right_arm)

	# Third-person weapon anchor
	_weapon_anchor = Node3D.new()
	_weapon_anchor.position = Vector3(0.24, 1.24, -0.32)
	_body_root.add_child(_weapon_anchor)

	# Overhead teammate indicator diamond (toggled externally)
	_overhead_marker = MeshInstance3D.new()
	var om: PrismMesh = PrismMesh.new()
	om.size = Vector3(0.22, 0.22, 0.08)
	_overhead_marker.mesh = om
	_overhead_marker.rotation_degrees = Vector3(180, 0, 0)
	_overhead_marker.position = Vector3(0.0, 2.18, 0.0)
	var omat: StandardMaterial3D = StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(0.32, 0.85, 1.0, 0.92)
	omat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_overhead_marker.material_override = omat
	_overhead_marker.visible = false
	add_child(_overhead_marker)

func _make_limb(pivot_pos: Vector3, size: Vector3, mat: Material, mesh_y_offset: float) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = pivot_pos
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = Vector3(0.0, mesh_y_offset, 0.0)
	mi.material_override = mat
	pivot.add_child(mi)
	return pivot

func set_team(team: int) -> void:
	team_color = GameEnums.team_color(team)
	if _accent_mat != null:
		_accent_mat.albedo_color = team_color

func set_show_overhead(show_it: bool, col: Color = Color(0.30, 0.90, 0.65)) -> void:
	if _overhead_marker == null:
		return
	_overhead_marker.visible = show_it
	var mat: StandardMaterial3D = _overhead_marker.material_override as StandardMaterial3D
	if mat != null:
		mat.albedo_color = col

func set_weapon(weapon_id: String) -> void:
	if weapon_id == _current_weapon_id:
		return
	_current_weapon_id = weapon_id
	if _weapon_anchor == null:
		return
	if _weapon_mesh != null:
		_weapon_mesh.queue_free()
		_weapon_mesh = null
	var w: WeaponResource = WeaponRegistry.get_weapon(weapon_id)
	if w == null:
		return
	_weapon_mesh = build_weapon_geometry(w)
	_weapon_mesh.scale = Vector3.ONE * 1.15
	_weapon_anchor.add_child(_weapon_mesh)

static func build_weapon_geometry(w: WeaponResource) -> Node3D:
	var root: Node3D = Node3D.new()
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = w.model_color
	body_mat.roughness = 0.45
	body_mat.metallic = 0.35

	var accent_mat: StandardMaterial3D = StandardMaterial3D.new()
	accent_mat.albedo_color = w.accent_color
	accent_mat.roughness = 0.4
	accent_mat.metallic = 0.45

	var body: MeshInstance3D = MeshInstance3D.new()
	var bmesh: BoxMesh = BoxMesh.new()
	bmesh.size = w.body_size
	body.mesh = bmesh
	body.material_override = body_mat
	root.add_child(body)

	if w.is_blade:
		var handle: MeshInstance3D = MeshInstance3D.new()
		var hm: BoxMesh = BoxMesh.new()
		hm.size = Vector3(0.036, 0.055, 0.12)
		handle.mesh = hm
		handle.position = Vector3(0.0, -0.01, 0.14)
		handle.material_override = accent_mat
		root.add_child(handle)
		return root

	# Grip
	var grip: MeshInstance3D = MeshInstance3D.new()
	var gm: BoxMesh = BoxMesh.new()
	gm.size = Vector3(w.body_size.x * 0.72, 0.11, 0.055)
	grip.mesh = gm
	grip.position = Vector3(0.0, -w.body_size.y * 0.68, w.body_size.z * 0.22)
	grip.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	grip.material_override = accent_mat
	root.add_child(grip)

	# Barrel
	if w.barrel_length > 0.01:
		var barrel: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.015
		cm.bottom_radius = 0.018
		cm.height = w.barrel_length
		cm.radial_segments = 8
		barrel.mesh = cm
		barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		barrel.position = Vector3(0.0, w.barrel_height, -w.body_size.z * 0.5 - w.barrel_length * 0.45)
		barrel.material_override = accent_mat
		root.add_child(barrel)

	if w.has_stock:
		var stock: MeshInstance3D = MeshInstance3D.new()
		var sm: BoxMesh = BoxMesh.new()
		sm.size = Vector3(w.body_size.x * 0.78, w.body_size.y * 0.65, 0.22)
		stock.mesh = sm
		stock.position = Vector3(0.0, -0.015, w.body_size.z * 0.5 + 0.10)
		stock.material_override = accent_mat
		root.add_child(stock)

	if w.has_mag_box:
		var mag: MeshInstance3D = MeshInstance3D.new()
		var mm: BoxMesh = BoxMesh.new()
		mm.size = Vector3(w.body_size.x * 0.58, 0.15, 0.075)
		mag.mesh = mm
		mag.position = Vector3(0.0, -w.body_size.y * 0.85, -w.body_size.z * 0.12)
		mag.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		mag.material_override = body_mat
		root.add_child(mag)

	if w.has_scope_mesh:
		var scope: MeshInstance3D = MeshInstance3D.new()
		var scm: CylinderMesh = CylinderMesh.new()
		scm.top_radius = 0.028
		scm.bottom_radius = 0.024
		scm.height = 0.26
		scm.radial_segments = 10
		scope.mesh = scm
		scope.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		scope.position = Vector3(0.0, w.body_size.y * 0.66, 0.02)
		scope.material_override = accent_mat
		root.add_child(scope)

	return root

func trigger_fire_anim() -> void:
	_recoil_anim = 1.0

func set_dead(dead: bool) -> void:
	_is_dead = dead
	if _body_root == null:
		return
	if dead:
		var tw: Tween = create_tween()
		tw.tween_property(_body_root, "rotation_degrees:x", -88.0, 0.24)
		tw.parallel().tween_property(_body_root, "position:y", 0.16, 0.24)
		if _overhead_marker != null:
			_overhead_marker.visible = false
	else:
		_body_root.rotation_degrees = Vector3.ZERO
		_body_root.position = Vector3.ZERO

func update_anim(delta: float, horiz_speed: float, grounded: bool, crouched: bool, aim_pitch: float) -> void:
	if _body_root == null or _is_dead:
		return
	var target_scale_y: float = 0.72 if crouched else 1.0
	_body_root.scale.y = lerpf(_body_root.scale.y, target_scale_y, clampf(delta * 14.0, 0.0, 1.0))

	if grounded and horiz_speed > 0.35:
		_walk_phase += delta * horiz_speed * 2.1
		var swing: float = sin(_walk_phase) * clampf(horiz_speed / 5.5, 0.0, 1.0) * 0.55
		_left_leg.rotation.x = swing
		_right_leg.rotation.x = -swing
	elif not grounded:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.35, delta * 10.0)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, -0.25, delta * 10.0)
	else:
		_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, delta * 12.0)
		_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, delta * 12.0)

	_recoil_anim = maxf(0.0, _recoil_anim - delta * 8.0)
	var arm_pitch: float = clampf(aim_pitch, -0.8, 0.8) + _recoil_anim * 0.18 + 1.25
	_right_arm.rotation.x = arm_pitch
	_left_arm.rotation.x = arm_pitch - 0.1
	_head_mesh.rotation.x = clampf(aim_pitch * 0.7, -0.65, 0.65)
	_weapon_anchor.rotation.x = clampf(aim_pitch, -0.8, 0.8) + _recoil_anim * 0.22
	_weapon_anchor.position.z = -0.32 + _recoil_anim * 0.06
