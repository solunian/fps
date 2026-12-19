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

func setup(pos: Vector3, moving: bool, m_range: float = 4.0, phase_offset: float = 0.0) -> void:
	_origin = pos
	global_position = pos
	is_moving = moving
	move_range = m_range
	_phase = phase_offset
	_build()

func _build() -> void:
	_mesh_root = Node3D.new()
	add_child(_mesh_root)

	var body_mat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.88, 0.36, 0.24), 0.55)
	var head_mat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.95, 0.82, 0.24), 0.45)

	var body_mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.55, 1.15, 0.14)
	body_mi.mesh = bm
	body_mi.position = Vector3(0.0, 0.82, 0.0)
	body_mi.material_override = body_mat
	_mesh_root.add_child(body_mi)

	var head_mi: MeshInstance3D = MeshInstance3D.new()
	var hm: SphereMesh = SphereMesh.new()
	hm.radius = 0.20
	hm.height = 0.40
	head_mi.mesh = hm
	head_mi.position = Vector3(0.0, 1.62, 0.0)
	head_mi.material_override = head_mat
	_mesh_root.add_child(head_mi)

	var stand: MeshInstance3D = MeshInstance3D.new()
	var sm: BoxMesh = BoxMesh.new()
	sm.size = Vector3(0.18, 0.30, 0.18)
	stand.mesh = sm
	stand.position = Vector3(0.0, 0.15, 0.0)
	stand.material_override = MapBuilderHelper.make_mat(Color(0.25, 0.27, 0.30))
	_mesh_root.add_child(stand)

	_body_area = Area3D.new()
	_body_area.collision_layer = GameEnums.LAYER_HITBOX
	_body_area.collision_mask = 0
	_body_area.monitoring = false
	_body_area.set_meta("target_node", self)
	_body_area.set_meta("hit_zone", GameEnums.HitZone.BODY)
	var bcs: CollisionShape3D = CollisionShape3D.new()
	var bbs: BoxShape3D = BoxShape3D.new()
	bbs.size = Vector3(0.58, 1.18, 0.22)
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
	hss.radius = 0.22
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
		_hp_label.modulate = Color(0.95, 0.95, 0.98)
		add_child(_hp_label)

func apply_target_hit(amount: float, hit_zone: int) -> bool:
	if not _alive:
		return false
	_hp = maxf(0.0, _hp - amount)
	var killed: bool = _hp <= 0.0
	if _hp_label != null:
		_hp_label.text = "%d" % int(roundf(_hp)) if not killed else "DOWN"
		_hp_label.modulate = Color(1.0, 0.85, 0.25) if hit_zone == GameEnums.HitZone.HEAD else Color(0.95, 0.45, 0.35)
	if killed:
		_alive = false
		_respawn_timer = 1.6
		_mesh_root.rotation_degrees.x = -88.0
		_body_area.monitorable = false
		_head_area.monitorable = false
	target_hit.emit(amount, hit_zone, killed)
	return killed

func _physics_process(delta: float) -> void:
	if not _alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_alive = true
			_hp = 100.0
			_mesh_root.rotation_degrees.x = 0.0
			_body_area.monitorable = true
			_head_area.monitorable = true
			if _hp_label != null:
				_hp_label.text = "100"
				_hp_label.modulate = Color(0.95, 0.95, 0.98)
		return
	if is_moving and GameState.practice_target_move:
		_phase += delta * move_speed
		global_position.x = _origin.x + sin(_phase * 0.7) * move_range
