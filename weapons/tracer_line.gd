class_name TracerLine
extends Node3D

var _start: Vector3 = Vector3.ZERO
var _end: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.FORWARD
var _total_dist: float = 0.0
var _progress: float = 0.0
var _speed: float = 210.0 # Fast crisp Valorant-style streak
var _length: float = 3.2
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D

static func spawn(parent: Node, start_pos: Vector3, end_pos: Vector3, color: Color = Color(1.0, 0.92, 0.62)) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var dist: float = start_pos.distance_to(end_pos)
	if dist < 0.8:
		return
	var node: TracerLine = TracerLine.new()
	parent.add_child(node)
	node._start = start_pos
	node._end = end_pos
	node._total_dist = dist
	node._dir = (end_pos - start_pos).normalized()
	node._length = clampf(dist * 0.28, 1.8, 5.2)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.008 # Bright tapered tip
	cyl.bottom_radius = 0.020 # Subtle glowing tail
	cyl.height = node._length
	cyl.radial_segments = 5
	mi.mesh = cyl
	mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(color.r, color.g, color.b, 0.92)
	mi.material_override = mat
	node._mesh = mi
	node._mat = mat
	node.add_child(mi)
	node.global_position = start_pos + node._dir * minf(node._length * 0.5, dist * 0.5)
	node.look_at(end_pos, Vector3.UP)

func _process(delta: float) -> void:
	_progress += _speed * delta
	if _progress >= _total_dist + _length * 0.4:
		queue_free()
		return
	var head_d: float = minf(_progress, _total_dist)
	var tail_d: float = maxf(0.0, _progress - _length)
	var seg_len: float = maxf(0.15, head_d - tail_d)
	var mid_p: Vector3 = _start + _dir * ((head_d + tail_d) * 0.5)
	global_position = mid_p
	if _mesh != null:
		_mesh.scale.y = seg_len / _length
	if _mat != null:
		var remain: float = 1.0 - clampf((_progress - _total_dist * 0.65) / maxf(1.0, _total_dist * 0.35 + _length * 0.4), 0.0, 1.0)
		_mat.albedo_color.a = remain * 0.92
