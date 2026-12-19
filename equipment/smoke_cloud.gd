class_name SmokeCloud
extends Area3D

var radius: float = 3.9
var duration: float = 12.0
var _timer: float = 0.0
var _visual: MeshInstance3D

func setup(pos: Vector3, cloud_radius: float = 3.9, cloud_duration: float = 12.0) -> void:
	global_position = pos + Vector3(0.0, 1.8, 0.0)
	radius = cloud_radius
	duration = cloud_duration
	collision_layer = GameEnums.LAYER_SMOKE
	collision_mask = 0
	monitoring = false
	monitorable = true

	var cs: CollisionShape3D = CollisionShape3D.new()
	var ss: SphereShape3D = SphereShape3D.new()
	ss.radius = radius
	cs.shape = ss
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		_visual = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = radius
		sm.height = radius * 1.9
		sm.radial_segments = 14
		sm.rings = 10
		_visual.mesh = sm
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.76, 0.79, 0.82, 0.90)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 1.0
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		_visual.material_override = mat
		_visual.scale = Vector3.ONE * 0.2
		add_child(_visual)
		var tw: Tween = create_tween()
		tw.tween_property(_visual, "scale", Vector3.ONE, 0.45)

func _physics_process(delta: float) -> void:
	_timer += delta
	if _visual != null and _timer > duration - 1.5:
		var mat: StandardMaterial3D = _visual.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = clampf((duration - _timer) / 1.5, 0.0, 1.0) * 0.90
	if _timer >= duration:
		queue_free()
