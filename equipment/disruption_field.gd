class_name DisruptionField
extends Area3D

var radius: float = 4.5
var duration: float = 7.5
var slow_factor: float = 0.48
var _timer: float = 0.0
var _visual: MeshInstance3D

func setup(pos: Vector3, field_radius: float = 4.5, field_duration: float = 7.5) -> void:
	global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	radius = field_radius
	duration = field_duration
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
		_visual = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.14
		cm.radial_segments = 20
		_visual.mesh = cm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.28, 0.56, 1.0, 0.42)
		_visual.material_override = mat
		add_child(_visual)

func _physics_process(delta: float) -> void:
	_timer += delta
	for body: Node3D in get_overlapping_bodies():
		if body is PlayerController:
			var p: PlayerController = body as PlayerController
			if p.health_comp.is_alive:
				p.apply_disruption(slow_factor, 0.25)
	if _timer >= duration:
		queue_free()
