class_name DroppedWeapon
extends RigidBody3D

var drop_id: int = 0
var weapon_id: String = ""
var mag: int = 0
var reserve: int = 0
var _pickup_lock: float = 0.45

func setup(id: int, wid: String, p_mag: int, p_res: int, pos: Vector3, impulse: Vector3) -> void:
	drop_id = id
	weapon_id = wid
	mag = p_mag
	reserve = p_res
	name = "Drop_%d" % id
	collision_layer = GameEnums.LAYER_INTERACTABLE
	collision_mask = GameEnums.LAYER_WORLD
	mass = 2.0
	linear_damp = 1.6
	angular_damp = 3.0
	global_position = pos

	var cs: CollisionShape3D = CollisionShape3D.new()
	var bs: BoxShape3D = BoxShape3D.new()
	bs.size = Vector3(0.22, 0.22, 0.56)
	cs.shape = bs
	add_child(cs)

	var w: WeaponResource = WeaponRegistry.get_weapon(wid)
	if w != null and DisplayServer.get_name() != "headless":
		var mesh: Node3D = PlayerVisual.build_weapon_geometry(w)
		mesh.scale = Vector3.ONE * 1.15
		add_child(mesh)

	apply_central_impulse(impulse)

func can_pickup() -> bool:
	return _pickup_lock <= 0.0

func _physics_process(delta: float) -> void:
	if _pickup_lock > 0.0:
		_pickup_lock -= delta
