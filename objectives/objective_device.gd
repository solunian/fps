class_name ObjectiveDevice
extends Node3D

var _body_mesh: MeshInstance3D
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _pulse_timer: float = 0.0
var is_deployed: bool = false

func _ready() -> void:
	_build()

func _build() -> void:
	var case_mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.36, 0.16, 0.44)
	case_mi.mesh = bm
	case_mi.position = Vector3(0.0, 0.08, 0.0)
	var cmat: StandardMaterial3D = MapBuilderHelper.make_mat(Color(0.18, 0.20, 0.24), 0.45, 0.4)
	case_mi.material_override = cmat
	_body_mesh = case_mi
	add_child(case_mi)

	var handle: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(0.24, 0.04, 0.08)
	handle.mesh = hm
	handle.position = Vector3(0.0, 0.18, 0.0)
	handle.material_override = MapBuilderHelper.make_mat(Color(0.92, 0.62, 0.18), 0.4)
	add_child(handle)

	_beacon = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	_beacon.mesh = sm
	_beacon.position = Vector3(0.0, 0.22, 0.0)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.albedo_color = Color(0.95, 0.75, 0.22)
	_beacon.material_override = _beacon_mat
	add_child(_beacon)

func set_deployed(deployed: bool, pulse_active: bool = false) -> void:
	is_deployed = deployed
	if _beacon_mat != null:
		if deployed:
			_beacon_mat.albedo_color = Color(1.0, 0.22, 0.18) if pulse_active else Color(0.6, 0.1, 0.1)
		else:
			_beacon_mat.albedo_color = Color(0.95, 0.75, 0.22)

func trigger_beep_flash() -> void:
	_pulse_timer = 0.16
	if _beacon_mat != null:
		_beacon_mat.albedo_color = Color(1.0, 0.25, 0.18)

func _process(delta: float) -> void:
	if _pulse_timer > 0.0:
		_pulse_timer -= delta
		if _pulse_timer <= 0.0 and is_deployed and _beacon_mat != null:
			_beacon_mat.albedo_color = Color(0.45, 0.08, 0.08)
