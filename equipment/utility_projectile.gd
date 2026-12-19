class_name UtilityProjectile
extends CharacterBody3D

signal detonated(kind: int, pos: Vector3, thrower_id: int)

var kind: int = GameEnums.UtilityType.SMOKE
var thrower_id: int = 1
var fuse_timer: float = 1.25
var _bounced: bool = false
var _done: bool = false

func setup(u_kind: int, p_thrower: int, origin: Vector3, dir: Vector3) -> void:
	kind = u_kind
	thrower_id = p_thrower
	global_position = origin
	collision_layer = GameEnums.LAYER_PROJECTILE
	collision_mask = GameEnums.LAYER_WORLD
	var speed: float = 16.0 if u_kind == GameEnums.UtilityType.FLASH else 14.0
	velocity = dir.normalized() * speed + Vector3.UP * 3.0
	fuse_timer = 0.95 if u_kind == GameEnums.UtilityType.FLASH else 1.5

	var cs: CollisionShape3D = CollisionShape3D.new()
	var ss: SphereShape3D = SphereShape3D.new()
	ss.radius = 0.10
	cs.shape = ss
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		var mi: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.065
		cm.bottom_radius = 0.065
		cm.height = 0.18
		mi.mesh = cm
		var col: Color = Color(0.75, 0.78, 0.82)
		if kind == GameEnums.UtilityType.FLASH:
			col = Color(0.98, 0.92, 0.35)
		elif kind == GameEnums.UtilityType.DISRUPT:
			col = Color(0.32, 0.58, 1.0)
		mi.material_override = MapBuilderHelper.make_mat(col, 0.35, 0.4)
		add_child(mi)

func _physics_process(delta: float) -> void:
	if _done:
		return
	velocity.y -= 15.0 * delta
	var col: KinematicCollision3D = move_and_collide(velocity * delta)
	if col != null:
		velocity = velocity.bounce(col.get_normal()) * 0.45
		_bounced = true
		if kind == GameEnums.UtilityType.DISRUPT and col.get_normal().y > 0.65:
			_trigger()
			return
	fuse_timer -= delta
	if fuse_timer <= 0.0:
		_trigger()

func _trigger() -> void:
	if _done:
		return
	_done = true
	detonated.emit(kind, global_position, thrower_id)
	queue_free()
