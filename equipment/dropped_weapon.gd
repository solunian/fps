class_name DroppedWeapon
extends RigidBody3D

var drop_id: int = 0
var weapon_id: String = ""
var mag: int = 0
var reserve: int = 0
var dropped_by_peer: int = -1
var block_auto_for_dropper: bool = false
var _pickup_lock: float = 0.45
var _halo: MeshInstance3D = null
var _halo_mat: ShaderMaterial = null
var _last_halo_pos: Vector3 = Vector3(99999.0, 99999.0, 99999.0)
var _halo_floor_y: float = 0.03

static var _halo_mesh: PlaneMesh = null
static var _halo_shader: Shader = null
static var _halo_mat_primary: ShaderMaterial = null
static var _halo_mat_secondary: ShaderMaterial = null

static func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c: Node in n.get_children():
		_disable_shadows_recursive(c)

static func _ensure_halo_resources() -> void:
	if _halo_mesh != null:
		return
	_halo_mesh = PlaneMesh.new()
	_halo_mesh.size = Vector2(1.05, 1.05)
	_halo_shader = Shader.new()
	_halo_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform vec4 ring_color : source_color = vec4(0.92, 0.84, 0.62, 0.52);
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float pulse = 0.82 + 0.18 * sin(TIME * 2.6);
	float thin_ring = smoothstep(0.76, 0.80, r) * (1.0 - smoothstep(0.83, 0.87, r));
	float inner_sheen = (1.0 - smoothstep(0.0, 0.80, r)) * 0.10;
	float sheen_band = exp(-pow((r - fract(TIME * 0.35) * 0.82) * 14.0, 2.0)) * (1.0 - smoothstep(0.68, 0.82, r)) * 0.14;
	float a = (thin_ring * 0.72 + inner_sheen + sheen_band) * ring_color.a * pulse;
	ALBEDO = mix(ring_color.rgb, vec3(1.0, 0.98, 0.92), thin_ring * 0.35 + sheen_band * 1.4);
	ALPHA = clamp(a, 0.0, 0.65);
}
"""

func setup(id: int, wid: String, p_mag: int, p_res: int, pos: Vector3, impulse: Vector3, dropper_id: int = -1) -> void:
	drop_id = id
	weapon_id = wid
	mag = p_mag
	reserve = p_res
	dropped_by_peer = dropper_id
	block_auto_for_dropper = (dropper_id >= 0)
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
		var mesh: Node3D = WeaponModelBuilder.build(w, false)
		mesh.scale = Vector3.ONE * 1.15
		_disable_shadows_recursive(mesh)
		add_child(mesh)

		# Subtle understated ground halo ring so dropped weapons read cleanly on the floor
		_ensure_halo_resources()
		_halo = MeshInstance3D.new()
		_halo.mesh = _halo_mesh
		_halo.top_level = true
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var is_primary: bool = (w.slot == GameEnums.WeaponSlot.PRIMARY)
		_halo.scale = Vector3.ONE * (1.05 if is_primary else 0.78)
		if _halo_mat_primary == null:
			_halo_mat_primary = ShaderMaterial.new()
			_halo_mat_primary.shader = _halo_shader
			_halo_mat_primary.set_shader_parameter("ring_color", Color(0.95, 0.84, 0.56, 0.54))
			_halo_mat_secondary = ShaderMaterial.new()
			_halo_mat_secondary.shader = _halo_shader
			_halo_mat_secondary.set_shader_parameter("ring_color", Color(0.84, 0.88, 0.92, 0.42))
		_halo_mat = _halo_mat_primary if is_primary else _halo_mat_secondary
		_halo.material_override = _halo_mat
		add_child(_halo)
		_halo.global_position = Vector3(pos.x, maxf(0.03, pos.y - 0.10), pos.z)

	apply_central_impulse(impulse)

func can_pickup() -> bool:
	return _pickup_lock <= 0.0

func can_auto_pickup_for(peer_id: int) -> bool:
	if _pickup_lock > 0.0:
		return false
	if block_auto_for_dropper and dropped_by_peer == peer_id:
		return false
	return true

func update_dropper_distance(peer_id: int, dist: float) -> void:
	if block_auto_for_dropper and dropped_by_peer == peer_id and dist > 2.65:
		block_auto_for_dropper = false

func _physics_process(delta: float) -> void:
	if _pickup_lock > 0.0:
		_pickup_lock -= delta
	if _halo != null and is_instance_valid(_halo):
		if global_position.distance_squared_to(_last_halo_pos) > 0.0004:
			_last_halo_pos = global_position
			_halo_floor_y = maxf(0.03, global_position.y - 0.11)
			if is_inside_tree():
				var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
				var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					global_position + Vector3(0.0, 0.15, 0.0),
					global_position - Vector3(0.0, 1.8, 0.0),
					GameEnums.LAYER_WORLD
				)
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty():
					_halo_floor_y = (hit["position"] as Vector3).y + 0.032
			_halo.global_position = Vector3(global_position.x, _halo_floor_y, global_position.z)
			_halo.global_rotation = Vector3.ZERO
			_halo.visible = (absf(global_position.y - _halo_floor_y) < 0.75)
