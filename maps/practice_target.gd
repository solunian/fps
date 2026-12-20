class_name PracticeTarget
extends Node3D

signal target_hit(damage: float, hit_zone: int, killed: bool)

var is_moving: bool = false
var move_speed: float = 2.6
var move_range: float = 4.0
var _origin: Vector3 = Vector3.ZERO
var _phase: float = 0.0
var _hp: float = 100.0
var _respawn_timer: float = 0.0
var _alive: bool = true
var _mesh_root: Node3D
var _head_area: Area3D
var _body_area: Area3D
var _hp_label: Label3D
var _anim_tw: Tween = null

static var _body_mat: StandardMaterial3D = null
static var _head_mat: StandardMaterial3D = null
static var _steel_mat: StandardMaterial3D = null
static var _ring_mat: StandardMaterial3D = null

func setup(pos: Vector3, moving: bool, m_range: float = 4.0, phase_offset: float = 0.0) -> void:
	_origin = pos
	global_position = pos
	is_moving = moving
	move_range = m_range
	_phase = phase_offset
	_build()

func _ensure_mats() -> void:
	if _body_mat != null:
		return
	_body_mat = MapBuilderHelper.make_mat(Color(0.86, 0.27, 0.23), 0.50, 0.12)
	_head_mat = MapBuilderHelper.make_mat(Color(0.98, 0.80, 0.22), 0.36, 0.22)
	_steel_mat = MapBuilderHelper.make_mat(Color(0.20, 0.24, 0.29), 0.42, 0.55)
	_ring_mat = MapBuilderHelper.make_mat(Color(0.95, 0.94, 0.90), 0.55, 0.05)

func _build() -> void:
	_ensure_mats()
	_mesh_root = Node3D.new()
	add_child(_mesh_root)

	var base: MeshInstance3D = MeshInstance3D.new()
	var base_m: BoxMesh = BoxMesh.new()
	base_m.size = Vector3(0.46, 0.08, 0.30)
	base.mesh = base_m
	base.position = Vector3(0.0, 0.04, 0.0)
	base.material_override = _steel_mat
	_mesh_root.add_child(base)

	var stand: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.055
	sm.bottom_radius = 0.075
	sm.height = 0.42
	sm.radial_segments = 8
	stand.mesh = sm
	stand.position = Vector3(0.0, 0.25, 0.0)
	stand.material_override = _steel_mat
	_mesh_root.add_child(stand)

	var body_mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.54, 0.98, 0.10)
	body_mi.mesh = bm
	body_mi.position = Vector3(0.0, 0.92, 0.0)
	body_mi.material_override = _body_mat
	_mesh_root.add_child(body_mi)

	var bull: MeshInstance3D = MeshInstance3D.new()
	var bull_m: CylinderMesh = CylinderMesh.new()
	bull_m.top_radius = 0.14
	bull_m.bottom_radius = 0.14
	bull_m.height = 0.115
	bull_m.radial_segments = 14
	bull.mesh = bull_m
	bull.rotation_degrees = Vector3(90, 0, 0)
	bull.position = Vector3(0.0, 1.02, 0.0)
	bull.material_override = _ring_mat
	bull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_root.add_child(bull)

	var core: MeshInstance3D = MeshInstance3D.new()
	var core_m: CylinderMesh = CylinderMesh.new()
	core_m.top_radius = 0.055
	core_m.bottom_radius = 0.055
	core_m.height = 0.125
	core_m.radial_segments = 10
	core.mesh = core_m
	core.rotation_degrees = Vector3(90, 0, 0)
	core.position = Vector3(0.0, 1.02, 0.0)
	core.material_override = _steel_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_root.add_child(core)

	var neck: MeshInstance3D = MeshInstance3D.new()
	var nm: CylinderMesh = CylinderMesh.new()
	nm.top_radius = 0.05
	nm.bottom_radius = 0.06
	nm.height = 0.16
	nm.radial_segments = 8
	neck.mesh = nm
	neck.position = Vector3(0.0, 1.44, 0.0)
	neck.material_override = _steel_mat
	_mesh_root.add_child(neck)

	var head_mi: MeshInstance3D = MeshInstance3D.new()
	var hm: SphereMesh = SphereMesh.new()
	hm.radius = 0.19
	hm.height = 0.38
	hm.radial_segments = 12
	hm.rings = 8
	head_mi.mesh = hm
	head_mi.position = Vector3(0.0, 1.62, 0.0)
	head_mi.scale = Vector3(0.92, 1.05, 0.85)
	head_mi.material_override = _head_mat
	_mesh_root.add_child(head_mi)

	_body_area = Area3D.new()
	_body_area.collision_layer = GameEnums.LAYER_HITBOX
	_body_area.collision_mask = 0
	_body_area.monitoring = false
	_body_area.set_meta("target_node", self)
	_body_area.set_meta("hit_zone", GameEnums.HitZone.BODY)
	var bcs: CollisionShape3D = CollisionShape3D.new()
	var bbs: BoxShape3D = BoxShape3D.new()
	bbs.size = Vector3(0.62, 1.20, 0.24)
	bcs.shape = bbs
	_body_area.add_child(bcs)
	_body_area.position = Vector3(0.0, 0.82, 0.0)
	add_child(_body_area)

	_head_area = Area3D.new()
	_head_area.collision_layer = GameEnums.LAYER_HITBOX
	_head_area.collision_mask = 0
	_head_area.monitoring = false
	_head_area.set_meta("target_node", self)
	_head_area.set_meta("hit_zone", GameEnums.HitZone.HEAD)
	var hcs: CollisionShape3D = CollisionShape3D.new()
	var hss: SphereShape3D = SphereShape3D.new()
	hss.radius = 0.23
	hcs.shape = hss
	_head_area.add_child(hcs)
	_head_area.position = Vector3(0.0, 1.62, 0.0)
	add_child(_head_area)

	if DisplayServer.get_name() != "headless":
		_hp_label = Label3D.new()
		_hp_label.position = Vector3(0.0, 2.05, 0.0)
		_hp_label.font_size = 38
		_hp_label.pixel_size = 0.01
		_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hp_label.text = "100"
		_hp_label.modulate = Color(0.95, 0.94, 0.91)
		_hp_label.outline_size = 6
		add_child(_hp_label)

func _kill_tw() -> void:
	if _anim_tw != null and _anim_tw.is_valid():
		_anim_tw.kill()
		_anim_tw = null

func apply_target_hit(amount: float, hit_zone: int) -> bool:
	if not _alive:
		return false
	_hp = maxf(0.0, _hp - amount)
	var killed: bool = _hp <= 0.0
	if _hp_label != null:
		_hp_label.text = "%d" % int(roundf(_hp)) if not killed else "DOWN"
		_hp_label.modulate = Color(1.0, 0.85, 0.25) if hit_zone == GameEnums.HitZone.HEAD else Color(1.0, 0.42, 0.34)
	_kill_tw()
	if killed:
		_alive = false
		_respawn_timer = 1.6
		_body_area.monitorable = false
		_head_area.monitorable = false
		_anim_tw = create_tween()
		_anim_tw.tween_property(_mesh_root, "rotation_degrees:x", -88.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		_mesh_root.rotation_degrees.x = -12.0 if hit_zone == GameEnums.HitZone.HEAD else -7.0
		_anim_tw = create_tween()
		_anim_tw.tween_property(_mesh_root, "rotation_degrees:x", 0.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target_hit.emit(amount, hit_zone, killed)
	return killed

func _physics_process(delta: float) -> void:
	if not _alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_alive = true
			_hp = 100.0
			_body_area.monitorable = true
			_head_area.monitorable = true
			_kill_tw()
			_anim_tw = create_tween()
			_anim_tw.tween_property(_mesh_root, "rotation_degrees:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if _hp_label != null:
				_hp_label.text = "100"
				_hp_label.modulate = Color(0.95, 0.94, 0.91)
		return
	if is_moving and GameState.practice_target_move:
		_phase += delta * move_speed
		global_position.x = _origin.x + sin(_phase * 0.7) * move_range
