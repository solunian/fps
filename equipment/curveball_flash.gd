class_name CurveballFlash
extends Node3D

signal detonated(pos: Vector3, thrower_id: int)

# Phoenix-style corner-curving flash flare:
# Travels straight briefly (0.08s), then curves sharply left (-1.0) or right (+1.0)
# along a tight horizontal arc to pop cleanly around a corner!

var thrower_id: int = 1
var curve_dir: float = -1.0 # -1.0 = left (LMB), +1.0 = right (RMB)
var _fwd: Vector3 = Vector3.FORWARD
var _right: Vector3 = Vector3.RIGHT
var _elapsed: float = 0.0
var _straight_time: float = 0.085
var _total_time: float = 0.42
var _speed: float = 20.5
var _turn_rate: float = 4.6 # rad/s curve rate around corners
var _cur_angle: float = 0.0
var _done: bool = false
var _orb: MeshInstance3D = null
var _trail_timer: float = 0.0

static var _orb_mesh: SphereMesh = null
static var _trail_mesh: SphereMesh = null
static var _burst_mesh: SphereMesh = null
static var _orb_mat: StandardMaterial3D = null
static var _trail_mat: StandardMaterial3D = null
static var _burst_mat: StandardMaterial3D = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	return [_orb_mat, _trail_mat, _burst_mat]

static func _ensure_shared() -> void:
	if _orb_mesh != null:
		return
	_orb_mesh = SphereMesh.new()
	_orb_mesh.radius = 0.14
	_orb_mesh.height = 0.28
	_orb_mesh.radial_segments = 10
	_orb_mesh.rings = 6
	_trail_mesh = SphereMesh.new()
	_trail_mesh.radius = 0.08
	_trail_mesh.height = 0.16
	_trail_mesh.radial_segments = 6
	_trail_mesh.rings = 4
	_burst_mesh = SphereMesh.new()
	_burst_mesh.radius = 0.35
	_burst_mesh.height = 0.70
	_burst_mesh.radial_segments = 12
	_burst_mesh.rings = 8
	_orb_mat = StandardMaterial3D.new()
	_orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_orb_mat.albedo_color = Color(1.0, 0.78, 0.24)
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.albedo_color = Color(1.0, 0.56, 0.14, 0.85)
	_burst_mat = StandardMaterial3D.new()
	_burst_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_burst_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_burst_mat.albedo_color = Color(1.0, 0.96, 0.72, 0.95)

func setup(p_thrower_id: int, origin: Vector3, dir: Vector3, p_curve_dir: float) -> void:
	thrower_id = p_thrower_id
	global_position = origin
	_fwd = dir.normalized()
	var flat_right: Vector3 = _fwd.cross(Vector3.UP)
	if flat_right.length_squared() < 0.001:
		flat_right = Vector3.RIGHT
	_right = flat_right.normalized()
	curve_dir = -1.0 if p_curve_dir < 0.0 else 1.0

	if DisplayServer.get_name() != "headless":
		_ensure_shared()
		_orb = MeshInstance3D.new()
		_orb.mesh = _orb_mesh
		_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_orb.material_override = _orb_mat
		add_child(_orb)

func _physics_process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta

	# Curve smoothly left or right after short straight lead-in
	var move_dir: Vector3 = _fwd
	if _elapsed > _straight_time:
		_cur_angle += curve_dir * _turn_rate * delta
		# Rotate forward direction around UP axis (negative angle curves right in right-handed coords)
		var b: Basis = Basis(Vector3.UP, -_cur_angle)
		move_dir = (b * _fwd).normalized()
		# Gently keep horizontal near eye level so it whips cleanly around corner walls
		move_dir.y = lerpf(move_dir.y, 0.0, 0.65)
		move_dir = move_dir.normalized()

	var step: Vector3 = move_dir * _speed * delta
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(global_position, global_position + step, GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		var n: Vector3 = hit["normal"] as Vector3
		global_position = hit_pos + n * 0.28
		_trigger()
		return

	global_position += step

	# Lightweight fiery ember streak particles while curving
	if DisplayServer.get_name() != "headless":
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_trail_timer = 0.032
			_spawn_trail_dot(global_position)

	if _elapsed >= _total_time:
		_trigger()

func _spawn_trail_dot(pos: Vector3) -> void:
	var p: Node = get_parent()
	if p == null:
		return
	_ensure_shared()
	var dot: MeshInstance3D = MeshInstance3D.new()
	dot.mesh = _trail_mesh
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot.material_override = _trail_mat
	dot.transparency = 0.0
	p.add_child(dot)
	dot.global_position = pos
	var tw: Tween = dot.create_tween()
	tw.tween_property(dot, "scale", Vector3.ONE * 0.1, 0.22)
	tw.parallel().tween_property(dot, "transparency", 1.0, 0.22)
	tw.tween_callback(dot.queue_free)

func _trigger() -> void:
	if _done:
		return
	_done = true
	if DisplayServer.get_name() != "headless":
		_spawn_pop_burst()
	detonated.emit(global_position, thrower_id)
	queue_free()

func _spawn_pop_burst() -> void:
	var p: Node = get_parent()
	if p == null:
		return
	_ensure_shared()
	var burst: MeshInstance3D = MeshInstance3D.new()
	burst.mesh = _burst_mesh
	burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst.material_override = _burst_mat
	burst.transparency = 0.0
	p.add_child(burst)
	burst.global_position = global_position
	var tw: Tween = burst.create_tween()
	tw.tween_property(burst, "scale", Vector3.ONE * 8.5, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(burst, "transparency", 1.0, 0.24)
	tw.tween_callback(burst.queue_free)
