class_name DisruptionField
extends Area3D

var radius: float = 4.5
var duration: float = 7.5
var slow_factor: float = 0.48
var thrower_id: int = -1
var thrower_team: int = GameEnums.Team.NONE
var _timer: float = 0.0
var _visual: MeshInstance3D
var _field_mat: ShaderMaterial
var _projector: MeshInstance3D

static var _plane_mesh: PlaneMesh = null
static var _proj_mesh: CylinderMesh = null
static var _proj_mat: StandardMaterial3D = null
static var _field_shader: Shader = null

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared()

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	_ensure_shared()
	var fm: ShaderMaterial = ShaderMaterial.new()
	fm.shader = _field_shader
	return [fm, _proj_mat]

static func _ensure_shared() -> void:
	if _plane_mesh != null:
		return
	_plane_mesh = PlaneMesh.new()
	_plane_mesh.size = Vector2(2.0, 2.0)
	_proj_mesh = CylinderMesh.new()
	_proj_mesh.top_radius = 0.14
	_proj_mesh.bottom_radius = 0.22
	_proj_mesh.height = 0.09
	_proj_mesh.radial_segments = 12
	_proj_mat = StandardMaterial3D.new()
	_proj_mat.albedo_color = Color(0.18, 0.28, 0.42)
	_proj_mat.metallic = 0.65
	_proj_mat.roughness = 0.32
	_proj_mat.emission_enabled = true
	_proj_mat.emission = Color(0.28, 0.72, 1.0)
	_proj_mat.emission_energy_multiplier = 1.4
	_field_shader = Shader.new()
	_field_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float fade = 1.0;
uniform float bloom = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p) / max(0.01, bloom);
	float ang = atan(p.y, p.x);

	float outer_rim = smoothstep(0.90, 0.935, r) * (1.0 - smoothstep(0.96, 0.995, r));
	float inner_rim = smoothstep(0.62, 0.64, r) * (1.0 - smoothstep(0.655, 0.675, r)) * 0.45;
	float scan_r = fract(TIME * 0.55);
	float scan = smoothstep(scan_r - 0.14, scan_r, r) * (1.0 - smoothstep(scan_r, scan_r + 0.03, r)) * (1.0 - r * 0.65);

	// Crisp subtle tactical grid / crystalline radial lines
	vec2 grid = abs(fract(p * 4.5) - 0.5);
	float grid_line = (1.0 - smoothstep(0.0, 0.045, min(grid.x, grid.y))) * 0.22;
	float spoke = (1.0 - smoothstep(0.0, 0.055, abs(sin(ang * 3.0)))) * 0.18;
	float fill_mask = 1.0 - smoothstep(0.88, 0.96, r);
	float edge_glow = smoothstep(0.55, 0.93, r) * fill_mask * 0.26;

	float body_alpha = fill_mask * (0.14 + grid_line + spoke * 0.6 + edge_glow);
	vec3 ice_core = vec3(0.24, 0.58, 0.96);
	vec3 bright_cyan = vec3(0.68, 0.92, 1.0);
	vec3 col = mix(ice_core, bright_cyan, clamp(outer_rim + scan * 0.75 + inner_rim * 0.5, 0.0, 1.0));
	float alpha = (body_alpha + outer_rim * 0.85 + inner_rim * 0.55 + scan * 0.40) * fade;
	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.88);
}
"""

func setup(pos: Vector3, field_radius: float = 4.5, field_duration: float = 7.5, p_thrower_id: int = -1, p_thrower_team: int = GameEnums.Team.NONE) -> void:
	global_position = Vector3(pos.x, pos.y + 0.05, pos.z)
	radius = field_radius
	duration = field_duration
	thrower_id = p_thrower_id
	thrower_team = p_thrower_team
	collision_layer = 0
	collision_mask = GameEnums.LAYER_PLAYER
	monitoring = true
	monitorable = false

	var cs: CollisionShape3D = CollisionShape3D.new()
	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = 2.6
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.2, 0.0)
	add_child(cs)

	if DisplayServer.get_name() != "headless":
		_ensure_shared()
		_visual = MeshInstance3D.new()
		_visual.mesh = _plane_mesh
		_visual.scale = Vector3(radius * 1.02, 1.0, radius * 1.02)
		_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_field_mat = ShaderMaterial.new()
		_field_mat.shader = _field_shader
		_field_mat.set_shader_parameter("bloom", 0.25)
		_field_mat.set_shader_parameter("fade", 1.0)
		_visual.material_override = _field_mat
		add_child(_visual)

		_projector = MeshInstance3D.new()
		_projector.mesh = _proj_mesh
		_projector.position = Vector3(0.0, 0.03, 0.0)
		_projector.material_override = _proj_mat
		_projector.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_projector)

		var tw: Tween = create_tween()
		tw.tween_method(func(v: float) -> void:
			if _field_mat != null:
				_field_mat.set_shader_parameter("bloom", v)
		, 0.25, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _physics_process(delta: float) -> void:
	_timer += delta
	if _field_mat != null and _timer > duration - 0.85:
		_field_mat.set_shader_parameter("fade", clampf((duration - _timer) / 0.85, 0.0, 1.0))
	for body: Node3D in get_overlapping_bodies():
		if body is PlayerController:
			var p: PlayerController = body as PlayerController
			if p.health_comp.is_alive and GameEnums.can_damage(thrower_team, p.team, thrower_id, p.peer_id):
				p.apply_disruption(slow_factor, 0.25)
	if _timer >= duration:
		queue_free()
