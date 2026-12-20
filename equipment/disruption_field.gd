class_name DisruptionField
extends Area3D

var radius: float = 4.5
var duration: float = 7.5
var slow_factor: float = 0.48
var thrower_id: int = -1
var thrower_team: int = GameEnums.Team.NONE
var _timer: float = 0.0
var _visual: MeshInstance3D

static var _disk_mesh: CylinderMesh = null
static var _field_mat: StandardMaterial3D = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	return [_field_mat]

static func _ensure_shared() -> void:
	if _disk_mesh != null:
		return
	_disk_mesh = CylinderMesh.new()
	_disk_mesh.top_radius = 1.0
	_disk_mesh.bottom_radius = 1.0
	_disk_mesh.height = 0.14
	_disk_mesh.radial_segments = 20
	_field_mat = StandardMaterial3D.new()
	_field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.albedo_color = Color(0.28, 0.56, 1.0, 0.42)

func setup(pos: Vector3, field_radius: float = 4.5, field_duration: float = 7.5, p_thrower_id: int = -1, p_thrower_team: int = GameEnums.Team.NONE) -> void:
	global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	radius = field_radius
	duration = field_duration
	thrower_id = p_thrower_id
	thrower_team = p_thrower_team
	collision_layer = 0
	collision_mask = GameEnums.LAYER_PLAYER
	monitoring = true
	monitorable = false

	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 2.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.2, 0.0)
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		_ensure_shared()
		_visual = MeshInstance3D.new()
		_visual.mesh = _disk_mesh
		_visual.scale = Vector3(radius, 1.0, radius)
		_visual.material_override = _field_mat
		add_child(_visual)

func _physics_process(delta: float) -> void:
	_timer += delta
	for body: Node3D in get_overlapping_bodies():
		if body is PlayerController:
			var p: PlayerController = body as PlayerController
			if p.health_comp.is_alive and GameEnums.can_damage(thrower_team, p.team, thrower_id, p.peer_id):
				p.apply_disruption(slow_factor, 0.25)
	if _timer >= duration:
		queue_free()
