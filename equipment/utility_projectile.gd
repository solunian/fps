class_name UtilityProjectile
extends CharacterBody3D

signal detonated(kind: int, pos: Vector3, thrower_id: int)

var kind: int = GameEnums.UtilityType.SMOKE
var thrower_id: int = 1
var fuse_timer: float = 1.25
var max_flight_time: float = 1.15
var _age: float = 0.0
var _bounced: bool = false
var _done: bool = false

static var _can_mesh: CylinderMesh = null
static var _mat_by_kind: Dictionary = {}

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	var out: Array[Material] = []
	for v: Variant in _mat_by_kind.values():
		out.append(v as Material)
	return out

static func _ensure_shared() -> void:
	if _can_mesh != null:
		return
	_can_mesh = CylinderMesh.new()
	_can_mesh.top_radius = 0.065
	_can_mesh.bottom_radius = 0.065
	_can_mesh.height = 0.18
	_mat_by_kind[GameEnums.UtilityType.SMOKE] = MapBuilderHelper.make_mat(Color(0.75, 0.78, 0.82), 0.35, 0.4)
	_mat_by_kind[GameEnums.UtilityType.FLASH] = MapBuilderHelper.make_mat(Color(0.98, 0.92, 0.35), 0.35, 0.4)
	_mat_by_kind[GameEnums.UtilityType.DISRUPT] = MapBuilderHelper.make_mat(Color(0.32, 0.58, 1.0), 0.35, 0.4)
	var molly_mat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(1.0, 0.38, 0.08), 0.35, 0.4)
	molly_mat.emission_enabled = true
	molly_mat.emission = Color(1.0, 0.42, 0.08)
	molly_mat.emission_energy_multiplier = 2.4
	_mat_by_kind[GameEnums.UtilityType.MOLLY] = molly_mat

func setup(u_kind: int, p_thrower: int, origin: Vector3, dir: Vector3, is_lob: bool = false) -> void:
	kind = u_kind
	thrower_id = p_thrower
	global_position = origin
	collision_layer = GameEnums.LAYER_PROJECTILE
	collision_mask = GameEnums.LAYER_WORLD
	var speed: float = 16.0 if (u_kind == GameEnums.UtilityType.FLASH or u_kind == GameEnums.UtilityType.MOLLY) else 14.0
	var up_boost: float = 3.2 if u_kind == GameEnums.UtilityType.MOLLY else 3.0
	if is_lob and u_kind == GameEnums.UtilityType.MOLLY:
		speed = 7.5
		up_boost = 2.0
	velocity = dir.normalized() * speed + Vector3.UP * up_boost
	fuse_timer = 0.95 if u_kind == GameEnums.UtilityType.FLASH else (2.4 if u_kind == GameEnums.UtilityType.MOLLY else 1.5)
	max_flight_time = (0.42 if is_lob else 0.85) if u_kind == GameEnums.UtilityType.MOLLY else 99.0

	var cs: CollisionShape3D = CollisionShape3D.new()
	var ss: SphereShape3D = SphereShape3D.new()
	ss.radius = 0.10
	cs.shape = ss
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		_ensure_shared()
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = _can_mesh
		mi.material_override = _mat_by_kind.get(kind, _mat_by_kind[GameEnums.UtilityType.SMOKE]) as Material
		add_child(mi)

func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta
	# Phoenix-style Hot Hands molly drops sharply after short hang time!
	if kind == GameEnums.UtilityType.MOLLY and _age >= max_flight_time:
		velocity.x *= 0.25
		velocity.z *= 0.25
		velocity.y = minf(velocity.y - 34.0 * delta, -10.0)
	else:
		velocity.y -= 15.0 * delta
	var col: KinematicCollision3D = move_and_collide(velocity * delta)
	if col != null:
		if kind == GameEnums.UtilityType.MOLLY:
			if col.get_normal().y > 0.58:
				_trigger()
				return
			# Bounce slightly off walls and drop straight down onto floor
			velocity = velocity.bounce(col.get_normal()) * 0.25
			velocity.y = minf(velocity.y, -4.0)
			_age = maxf(_age, max_flight_time)
			_bounced = true
		else:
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
