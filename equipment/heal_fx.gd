class_name HealFX
extends Node3D

# Sage-style Healing Orb aura that follows the healed player for the duration of the heal.

var target: Node3D = null
var duration: float = 4.0
var _timer: float = 0.0
var _ring1: MeshInstance3D = null
var _ring2: MeshInstance3D = null
var _orb: MeshInstance3D = null

static var _jade_mat: StandardMaterial3D = null
static var _ring1_mesh: TorusMesh = null
static var _ring2_mesh: TorusMesh = null
static var _orb_mesh: SphereMesh = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	return [_jade_mat]

static func _ensure_shared() -> void:
	if _jade_mat != null:
		return
	_jade_mat = StandardMaterial3D.new()
	_jade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_jade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_jade_mat.albedo_color = Color(0.24, 0.98, 0.64, 0.72)

	_ring1_mesh = TorusMesh.new()
	_ring1_mesh.inner_radius = 0.56
	_ring1_mesh.outer_radius = 0.64
	_ring1_mesh.rings = 18
	_ring1_mesh.ring_segments = 6

	_ring2_mesh = TorusMesh.new()
	_ring2_mesh.inner_radius = 0.44
	_ring2_mesh.outer_radius = 0.50
	_ring2_mesh.rings = 18
	_ring2_mesh.ring_segments = 6

	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.14
	_orb_mesh.height = 0.28
	_orb_mesh.radial_segments = 10
	_orb_mesh.rings = 6

func setup(p_target: Node3D, p_duration: float = 4.0) -> void:
	target = p_target
	duration = p_duration
	if target != null and is_instance_valid(target):
		global_position = target.global_position
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

	_ring1 = MeshInstance3D.new()
	_ring1.mesh = _ring1_mesh
	_ring1.position = Vector3(0.0, 0.95, 0.0)
	_ring1.material_override = _jade_mat
	_ring1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring1)

	_ring2 = MeshInstance3D.new()
	_ring2.mesh = _ring2_mesh
	_ring2.position = Vector3(0.0, 0.45, 0.0)
	_ring2.material_override = _jade_mat
	_ring2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring2)

	_orb = MeshInstance3D.new()
	_orb.mesh = _orb_mesh
	_orb.material_override = _jade_mat
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_orb)

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= duration or target == null or not is_instance_valid(target):
		queue_free()
		return
	global_position = target.global_position
	if _ring1 != null:
		_ring1.position.y = 0.4 + fmod(_timer * 1.15, 1.35)
		_ring1.rotation.y += delta * 2.8
	if _ring2 != null:
		_ring2.position.y = 0.2 + fmod(_timer * 1.15 + 0.65, 1.35)
		_ring2.rotation.y -= delta * 3.2
	if _orb != null:
		_orb.position = Vector3(cos(_timer * 4.5) * 0.62, 1.05 + sin(_timer * 6.0) * 0.16, sin(_timer * 4.5) * 0.62)
