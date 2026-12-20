class_name ImpactFX
extends Node3D

# Pooled/capped bullet impact decals & sparks with zero per-shot mesh/material churn.
const MAX_WORLD_DECALS: int = 48

static var _active_decals: Array[WeakRef] = []
static var _quad_mesh: QuadMesh = null
static var _spark_mesh: BoxMesh = null
static var _decal_wall_mat: StandardMaterial3D = null
static var _decal_hit_mat: StandardMaterial3D = null
static var _spark_mat: StandardMaterial3D = null

var _lifetime: float = 6.5
var _spark_nodes: Array[MeshInstance3D] = []
var _spark_targets: Array[Vector3] = []
var _spark_timer: float = 0.0
const SPARK_DURATION: float = 0.11

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	return [_decal_wall_mat, _decal_hit_mat, _spark_mat]

static func _ensure_shared() -> void:
	if _quad_mesh != null:
		return
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(0.11, 0.11)

	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.018, 0.018, 0.11)

	# Crisp soft radial scorch mark texture
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (float(sz) - 1.0) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - c) / c
			var dy: float = (float(y) - c) / c
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf((1.0 - d) * 1.4, 0.0, 1.0)
			var core: float = 1.0 if d < 0.38 else 0.0
			var col: Color = Color(0.04, 0.04, 0.05, a * 0.92) if core > 0.5 else Color(0.16, 0.15, 0.14, a * a * 0.65)
			img.set_pixel(x, y, col)
	var tex: ImageTexture = ImageTexture.create_from_image(img)

	_decal_wall_mat = StandardMaterial3D.new()
	_decal_wall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_wall_mat.albedo_texture = tex

	_decal_hit_mat = StandardMaterial3D.new()
	_decal_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_decal_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_decal_hit_mat.albedo_color = Color(1.0, 0.28, 0.22, 0.92)
	_decal_hit_mat.albedo_texture = tex

	_spark_mat = StandardMaterial3D.new()
	_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_mat.albedo_color = Color(1.0, 0.85, 0.42, 0.96)

static func spawn_decal(parent: Node, hit_pos: Vector3, hit_normal: Vector3, is_player: bool = false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

	# Cap active world decals for rock-solid FPS during extended firefights
	if not is_player:
		while _active_decals.size() >= MAX_WORLD_DECALS:
			var old_ref: WeakRef = _active_decals.pop_front() as WeakRef
			var old_node: Node = old_ref.get_ref() as Node
			if old_node != null and is_instance_valid(old_node):
				old_node.queue_free()

	var node: ImpactFX = ImpactFX.new()
	parent.add_child(node)
	node.global_position = hit_pos + hit_normal * 0.014
	var up: Vector3 = Vector3.UP if absf(hit_normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	# QuadMesh front face is +Z, and look_at aligns -Z toward target -> point -Z into the wall so +Z faces outward!
	node.look_at(node.global_position - hit_normal, up)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _quad_mesh
	mi.material_override = _decal_hit_mat if is_player else _decal_wall_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_player:
		mi.scale = Vector3.ONE * 1.15
		node._lifetime = 0.28
	else:
		_active_decals.append(weakref(node))
		mi.rotation.z = randf() * TAU
	node.add_child(mi)

	# Crisp directional spark streaks bursting outward (+Z) for world hits
	if not is_player:
		node._spark_timer = SPARK_DURATION
		for i: int in range(2):
			var sp: MeshInstance3D = MeshInstance3D.new()
			sp.mesh = _spark_mesh
			sp.material_override = _spark_mat
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var spread: Vector3 = Vector3(randf_range(-0.42, 0.42), randf_range(-0.42, 0.42), randf_range(0.18, 0.42))
			sp.position = Vector3(0, 0, 0.02)
			sp.rotation = Vector3(randf_range(-0.7, 0.7), randf_range(-0.7, 0.7), 0.0)
			node.add_child(sp)
			node._spark_nodes.append(sp)
			node._spark_targets.append(spread)

func _process(delta: float) -> void:
	if _spark_timer > 0.0:
		_spark_timer = maxf(0.0, _spark_timer - delta)
		var u: float = 1.0 - (_spark_timer / SPARK_DURATION)
		var ease_out: float = 1.0 - (1.0 - u) * (1.0 - u)
		var s: float = maxf(0.0, 1.0 - u)
		var start_p: Vector3 = Vector3(0.0, 0.0, 0.02)
		for i: int in range(_spark_nodes.size()):
			var sp: MeshInstance3D = _spark_nodes[i]
			if sp != null and is_instance_valid(sp):
				if _spark_timer <= 0.0:
					sp.queue_free()
				else:
					sp.position = start_p.lerp(_spark_targets[i], ease_out)
					sp.scale = Vector3(s, s, s)
		if _spark_timer <= 0.0:
			_spark_nodes.clear()
			_spark_targets.clear()
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
