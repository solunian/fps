class_name ImpactFX
extends Node3D

var _lifetime: float = 6.0

static func spawn_decal(parent: Node, hit_pos: Vector3, hit_normal: Vector3, is_player: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var node: ImpactFX = ImpactFX.new()
	parent.add_child(node)
	node.global_position = hit_pos + hit_normal * 0.012
	var up: Vector3 = Vector3.UP if absf(hit_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	node.look_at(node.global_position + hit_normal, up)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	var sz: float = 0.09 if is_player else 0.11
	quad.size = Vector2(sz, sz)
	mi.mesh = quad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.95, 0.25, 0.20, 0.9) if is_player else Color(0.10, 0.10, 0.11, 0.82)
	mi.material_override = mat
	node.add_child(mi)
	if is_player:
		node._lifetime = 0.35

	# Tiny spark puff for world hits
	if not is_player:
		var spark: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = 0.045
		sm.height = 0.09
		sm.radial_segments = 6
		sm.rings = 3
		spark.mesh = sm
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(1.0, 0.82, 0.42, 0.95)
		spark.material_override = smat
		node.add_child(spark)
		var tw: Tween = node.create_tween()
		tw.tween_property(spark, "scale", Vector3.ZERO, 0.09)
		tw.tween_callback(spark.queue_free)

func _process(delta: float) -> void:
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
