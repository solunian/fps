class_name PlayerVisual
extends Node3D

var team_color: Color = Color(0.95, 0.30, 0.28)

var _body_root: Node3D
var _torso_pivot: Node3D
var _head_pivot: Node3D
var _left_arm: Node3D
var _left_elbow: Node3D
var _right_arm: Node3D
var _right_elbow: Node3D
var _left_leg: Node3D
var _left_knee: Node3D
var _right_leg: Node3D
var _right_knee: Node3D
var _weapon_anchor: Node3D
var _weapon_mesh: Node3D
var _weapon_cache: Dictionary = {} # weapon_id -> Node3D
var _muzzle_flash: Node3D
var _overhead_marker: MeshInstance3D
var _contact_shadow: MeshInstance3D

var _accent_mat: StandardMaterial3D
var _trim_glow_mat: StandardMaterial3D
var _team_id: int = GameEnums.Team.ATTACKERS
var _is_enemy_highlight: bool = false
var _highlight_meshes: Array[MeshInstance3D] = []

# Shared cached materials across all characters for minimal GPU state switches
static var _jacket_mat: StandardMaterial3D = null
static var _pants_mat: StandardMaterial3D = null
static var _gear_mat: StandardMaterial3D = null
static var _boot_mat: StandardMaterial3D = null
static var _skin_mat: StandardMaterial3D = null
static var _visor_mat: StandardMaterial3D = null
static var _metal_mat: StandardMaterial3D = null
static var _flash_mat: StandardMaterial3D = null
static var _shadow_mat: StandardMaterial3D = null
static var _enemy_accent_mat: StandardMaterial3D = null
static var _enemy_glow_mat: StandardMaterial3D = null
static var _enemy_overlay_mat: ShaderMaterial = null
static var _enemy_outline_core_mat: ShaderMaterial = null
static var _settings_connected: bool = false
static var _team_accent_cache: Dictionary = {}
static var _team_glow_cache: Dictionary = {}

# Pass 1: Inner luminous Fresnel rim along the character's edges
const ENEMY_RIM_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 rim_color : source_color = vec4(1.0, 0.24, 0.24, 1.0);
uniform float rim_power : hint_range(0.5, 6.0) = 1.65;
uniform float rim_strength : hint_range(0.0, 3.0) = 1.15;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, rim_power);
	// Slight boost on grazing silhouettes plus subtle overall edge warmth
	float edge = smoothstep(0.18, 0.92, fres);
	ALBEDO = rim_color.rgb * (edge * rim_strength);
	ALPHA = clamp(edge * rim_color.a, 0.0, 1.0);
}
"""

# Pass 2: Crisp glowing core silhouette outline (watertight inverted-hull extrusion)
# Pass 3: Softer wider additive bloom halo radiating outside the core outline
const ENEMY_OUTLINE_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;

uniform vec4 outline_color : source_color = vec4(1.0, 0.24, 0.24, 1.0);
uniform float outline_width : hint_range(0.0, 0.08) = 0.015;
uniform float glow_intensity : hint_range(0.5, 4.0) = 1.35;
uniform float alpha_strength : hint_range(0.0, 1.0) = 0.95;

void vertex() {
	vec3 radial = length(VERTEX) > 0.0001 ? normalize(VERTEX) : NORMAL;
	vec3 push_dir = normalize(mix(NORMAL, radial, 0.65));
	VERTEX += push_dir * outline_width;
}

void fragment() {
	ALBEDO = outline_color.rgb * glow_intensity;
	ALPHA = alpha_strength;
}
"""

const ENEMY_HALO_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, blend_add;

uniform vec4 outline_color : source_color = vec4(1.0, 0.24, 0.24, 1.0);
uniform float outline_width : hint_range(0.0, 0.12) = 0.036;
uniform float glow_intensity : hint_range(0.2, 4.0) = 0.95;
uniform float alpha_strength : hint_range(0.0, 1.0) = 0.42;

void vertex() {
	vec3 radial = length(VERTEX) > 0.0001 ? normalize(VERTEX) : NORMAL;
	vec3 push_dir = normalize(mix(NORMAL, radial, 0.65));
	VERTEX += push_dir * outline_width;
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float falloff = smoothstep(0.0, 0.65, ndv);
	ALBEDO = outline_color.rgb * glow_intensity;
	ALPHA = alpha_strength * (0.45 + 0.55 * falloff);
}
"""

static func prewarm() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_shared_mats()
	for t: int in [GameEnums.Team.ATTACKERS, GameEnums.Team.DEFENDERS, GameEnums.Team.FREE_FOR_ALL]:
		var col: Color = GameEnums.team_color(t)
		_get_team_accent(t, col)
		_get_team_glow(t, col)

static func get_warmup_materials() -> Array[Material]:
	if DisplayServer.get_name() == "headless":
		return []
	prewarm()
	var out: Array[Material] = [_jacket_mat, _pants_mat, _gear_mat, _boot_mat, _skin_mat, _visor_mat, _metal_mat, _flash_mat, _shadow_mat, _enemy_accent_mat, _enemy_glow_mat, _enemy_overlay_mat, _enemy_outline_core_mat]
	for v: Variant in _team_accent_cache.values():
		out.append(v as Material)
	for v: Variant in _team_glow_cache.values():
		out.append(v as Material)
	return out

# Animation state
var _walk_phase: float = 0.0
var _breath_phase: float = 0.0
var _recoil_anim: float = 0.0
var _heavy_melee_anim: bool = false
var _flash_timer: float = 0.0
var _flash_duration: float = 0.06
var _flash_base_scale: float = 1.0
var _flash_base_rot_z: float = 0.0
var _flash_inst_mat: StandardMaterial3D = null
var _crouch_blend: float = 0.0
var _air_blend: float = 0.0
var _was_grounded: bool = true
var _land_dip: float = 0.0
var _current_weapon_id: String = ""
var _weapon_is_blade: bool = false
var _weapon_is_pistol: bool = false
var _weapon_is_silenced: bool = false
var _is_dead: bool = false
var _last_pos: Vector3 = Vector3.ZERO
var _death_tween: Tween = null

# Tame, weighted momentum-driven death physics state (local space relative to PlayerVisual)
var _death_active: bool = false
var _death_vel: Vector3 = Vector3.ZERO
var _death_fall_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _death_fall_axis: Vector3 = Vector3.RIGHT
var _death_angle: float = 0.0
var _death_ang_vel: float = 0.0
var _death_target_angle: float = 1.51 # ~86.5 degrees flat on floor
var _death_yaw_twist: float = 0.0
var _death_time: float = 0.0
var _death_grounded: bool = true
var _death_floor_local_y: float = 0.0
var _death_rest_y: float = 0.14
var _death_limbs_tween: Tween = null

func _ready() -> void:
	_ensure_shared_mats()
	_build_model()
	_last_pos = global_position

static func _ensure_shared_mats() -> void:
	if _jacket_mat != null:
		return
	# Clear PBR contrast: matte woven fabrics vs semi-matte armor vs crisp reflective visor
	_jacket_mat = _mk(Color(0.175, 0.195, 0.235), 0.82, 0.04)
	_pants_mat = _mk(Color(0.135, 0.15, 0.18), 0.86, 0.02)
	_gear_mat = _mk(Color(0.095, 0.11, 0.135), 0.58, 0.18)
	_boot_mat = _mk(Color(0.075, 0.085, 0.10), 0.66, 0.12)
	_skin_mat = _mk(Color(0.78, 0.64, 0.53), 0.76, 0.02)
	_visor_mat = _mk(Color(0.05, 0.08, 0.12), 0.06, 0.84)
	_metal_mat = _mk(Color(0.45, 0.49, 0.55), 0.28, 0.80)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(1.0, 0.90, 0.54, 0.88)
	_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.albedo_texture = ProceduralTextures.get_contact_shadow_texture()
	_shadow_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var hl_col: Color = _get_configured_enemy_color()
	_enemy_accent_mat = _mk(hl_col, 0.40, 0.18)
	_enemy_glow_mat = StandardMaterial3D.new()
	_enemy_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_enemy_glow_mat.albedo_color = hl_col.lightened(0.28)

	var rim_sh: Shader = Shader.new()
	rim_sh.code = ENEMY_RIM_SHADER_CODE
	_enemy_overlay_mat = ShaderMaterial.new()
	_enemy_overlay_mat.shader = rim_sh
	_enemy_overlay_mat.set_shader_parameter("rim_color", hl_col)

	var outline_sh: Shader = Shader.new()
	outline_sh.code = ENEMY_OUTLINE_SHADER_CODE
	_enemy_outline_core_mat = ShaderMaterial.new()
	_enemy_outline_core_mat.shader = outline_sh
	_enemy_outline_core_mat.set_shader_parameter("outline_color", hl_col)
	_enemy_outline_core_mat.set_shader_parameter("outline_width", 0.018)
	_enemy_outline_core_mat.set_shader_parameter("glow_intensity", 1.42)
	_enemy_outline_core_mat.set_shader_parameter("alpha_strength", 0.92)

	# 2-pass silhouette highlight (Fresnel rim + crisp outer contour) applied to major body
	# silhouette parts only — slashes enemy overlay draw calls ~7x with cleaner edges.
	_enemy_overlay_mat.next_pass = _enemy_outline_core_mat
	_ensure_settings_listener()

static func _get_configured_enemy_color() -> Color:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_node("SettingsManager"):
		var sm: Node = tree.root.get_node("SettingsManager")
		if sm.has_method("get_enemy_highlight_color"):
			return sm.call("get_enemy_highlight_color") as Color
	return Color(1.0, 0.24, 0.24, 1.0)

static func _ensure_settings_listener() -> void:
	if _settings_connected:
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_node("SettingsManager"):
		var sm: Node = tree.root.get_node("SettingsManager")
		if sm.has_signal("settings_changed"):
			_settings_connected = true
			sm.connect("settings_changed", Callable(PlayerVisual, "refresh_enemy_highlight_color"))

static func refresh_enemy_highlight_color() -> void:
	if _enemy_accent_mat == null:
		return
	var hl_col: Color = _get_configured_enemy_color()
	_enemy_accent_mat.albedo_color = hl_col
	if _enemy_glow_mat != null:
		_enemy_glow_mat.albedo_color = hl_col.lightened(0.28)
	if _enemy_overlay_mat != null:
		_enemy_overlay_mat.set_shader_parameter("rim_color", hl_col)
	if _enemy_outline_core_mat != null:
		_enemy_outline_core_mat.set_shader_parameter("outline_color", hl_col)

static func _mk(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

static func _get_team_accent(team: int, col: Color) -> StandardMaterial3D:
	if _team_accent_cache.has(team):
		return _team_accent_cache[team] as StandardMaterial3D
	var m: StandardMaterial3D = _mk(col, 0.42, 0.20)
	_team_accent_cache[team] = m
	return m

static func _get_team_glow(team: int, col: Color) -> StandardMaterial3D:
	if _team_glow_cache.has(team):
		return _team_glow_cache[team] as StandardMaterial3D
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col.lightened(0.22)
	_team_glow_cache[team] = m
	return m

func _box_part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, no_shadow: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _cyl_part(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 10, no_shadow: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _disable_shadows_recursive(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c: Node in n.get_children():
		_disable_shadows_recursive(c)

func _build_model() -> void:
	_accent_mat = _get_team_accent(_team_id, team_color)
	_trim_glow_mat = _get_team_glow(_team_id, team_color)

	# Ground contact shadow disc (crisp grounding even on Low shadows)
	if DisplayServer.get_name() != "headless":
		_contact_shadow = MeshInstance3D.new()
		var qm: PlaneMesh = PlaneMesh.new()
		qm.size = Vector2(0.92, 0.92)
		_contact_shadow.mesh = qm
		_contact_shadow.position = Vector3(0.0, 0.016, 0.0)
		_contact_shadow.material_override = _shadow_mat
		_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_contact_shadow)

	_body_root = Node3D.new()
	add_child(_body_root)

	# === ARTICULATED LEGS (Hip -> Thigh -> Knee -> Shin + Boot) ===
	var leg_l: Dictionary = _build_leg(Vector3(-0.125, 0.84, 0.0), -1.0)
	_left_leg = leg_l["hip"] as Node3D
	_left_knee = leg_l["knee"] as Node3D
	_body_root.add_child(_left_leg)

	var leg_r: Dictionary = _build_leg(Vector3(0.125, 0.84, 0.0), 1.0)
	_right_leg = leg_r["hip"] as Node3D
	_right_knee = leg_r["knee"] as Node3D
	_body_root.add_child(_right_leg)

	# Pelvis / Tactical Belt & Pouches
	_box_part(_body_root, Vector3(0.36, 0.14, 0.225), Vector3(0.0, 0.85, 0.0), _pants_mat)
	_box_part(_body_root, Vector3(0.39, 0.06, 0.25), Vector3(0.0, 0.90, 0.0), _gear_mat, Vector3.ZERO, true)
	_box_part(_body_root, Vector3(0.075, 0.068, 0.028), Vector3(0.0, 0.90, -0.128), _metal_mat, Vector3.ZERO, true) # Buckle
	_box_part(_body_root, Vector3(0.08, 0.105, 0.07), Vector3(-0.195, 0.86, 0.015), _gear_mat, Vector3.ZERO, true)
	_box_part(_body_root, Vector3(0.08, 0.105, 0.07), Vector3(0.195, 0.86, 0.015), _gear_mat, Vector3.ZERO, true)

	# === TORSO PIVOT (Athletic V-taper Jacket + Plate Carrier + Collar) ===
	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0.0, 0.92, 0.0)
	_body_root.add_child(_torso_pivot)

	# Lower & upper athletic torso (crisp V-taper silhouette)
	_box_part(_torso_pivot, Vector3(0.34, 0.24, 0.215), Vector3(0.0, 0.12, 0.0), _jacket_mat)
	_box_part(_torso_pivot, Vector3(0.44, 0.30, 0.245), Vector3(0.0, 0.34, 0.0), _jacket_mat)

	# Team-colored armored plate carrier / tactical vest with sleek front bevel panel
	_box_part(_torso_pivot, Vector3(0.37, 0.29, 0.268), Vector3(0.0, 0.29, 0.0), _accent_mat)
	_box_part(_torso_pivot, Vector3(0.24, 0.10, 0.022), Vector3(0.0, 0.355, -0.136), _gear_mat, Vector3.ZERO, true) # Upper chest ID plate
	_box_part(_torso_pivot, Vector3(0.09, 0.024, 0.026), Vector3(0.0, 0.355, -0.140), _trim_glow_mat, Vector3.ZERO, true)
	_box_part(_torso_pivot, Vector3(0.29, 0.105, 0.052), Vector3(0.0, 0.215, -0.140), _gear_mat, Vector3.ZERO, true) # Front mag rig
	for px: float in [-0.09, 0.0, 0.09]:
		_box_part(_torso_pivot, Vector3(0.064, 0.095, 0.030), Vector3(px, 0.215, -0.162), _pants_mat, Vector3.ZERO, true)

	# Sculpted team shoulder pauldrons & refined thin piping strips
	_box_part(_torso_pivot, Vector3(0.14, 0.105, 0.215), Vector3(-0.242, 0.425, 0.0), _accent_mat, Vector3(0, 0, 14), true)
	_box_part(_torso_pivot, Vector3(0.14, 0.105, 0.215), Vector3(0.242, 0.425, 0.0), _accent_mat, Vector3(0, 0, -14), true)
	_box_part(_torso_pivot, Vector3(0.036, 0.018, 0.21), Vector3(-0.244, 0.478, 0.0), _trim_glow_mat, Vector3(0, 0, 14), true)
	_box_part(_torso_pivot, Vector3(0.036, 0.018, 0.21), Vector3(0.244, 0.478, 0.0), _trim_glow_mat, Vector3(0, 0, -14), true)
	# Vertical chest harness straps
	_box_part(_torso_pivot, Vector3(0.044, 0.24, 0.278), Vector3(-0.122, 0.375, 0.0), _gear_mat, Vector3.ZERO, true)
	_box_part(_torso_pivot, Vector3(0.044, 0.24, 0.278), Vector3(0.122, 0.375, 0.0), _gear_mat, Vector3.ZERO, true)

	# Low-profile tactical back pack & team ID bar
	_box_part(_torso_pivot, Vector3(0.26, 0.30, 0.10), Vector3(0.0, 0.30, 0.155), _gear_mat)
	_box_part(_torso_pivot, Vector3(0.20, 0.035, 0.11), Vector3(0.0, 0.405, 0.16), _accent_mat, Vector3.ZERO, true)
	_box_part(_torso_pivot, Vector3(0.14, 0.018, 0.016), Vector3(0.0, 0.405, 0.212), _trim_glow_mat, Vector3.ZERO, true)

	# High tactical collar / neck gaiter
	_cyl_part(_torso_pivot, 0.092, 0.122, 0.115, Vector3(0.0, 0.505, 0.0), _gear_mat, Vector3.ZERO, 10, true)

	# === HEAD PIVOT (Head + Balaclava + Helmet + Reflective Visor + Headset) ===
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.56, 0.0) # World Y = 1.48 (head center ~ 1.60 matches HeadHitbox)
	_torso_pivot.add_child(_head_pivot)

	var head_mi: MeshInstance3D = MeshInstance3D.new()
	var hs: SphereMesh = SphereMesh.new()
	hs.radius = 0.132
	hs.height = 0.275
	hs.radial_segments = 14
	hs.rings = 10
	head_mi.mesh = hs
	head_mi.scale = Vector3(0.92, 1.04, 0.98)
	head_mi.position = Vector3(0.0, 0.12, 0.0)
	head_mi.material_override = _skin_mat
	head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head_pivot.add_child(head_mi)

	# Lower tactical face mask / jaw cover
	_box_part(_head_pivot, Vector3(0.205, 0.105, 0.195), Vector3(0.0, 0.065, -0.024), _gear_mat, Vector3.ZERO, true)

	# Sculpted tactical helmet shell in team color
	var helm: MeshInstance3D = MeshInstance3D.new()
	var hm: SphereMesh = SphereMesh.new()
	hm.radius = 0.154
	hm.height = 0.20
	hm.radial_segments = 14
	hm.rings = 8
	helm.mesh = hm
	helm.scale = Vector3(0.96, 1.02, 1.04)
	helm.position = Vector3(0.0, 0.175, 0.008)
	helm.material_override = _accent_mat
	_head_pivot.add_child(helm)

	# Helmet brim + forehead NVG mount + subtle thin team crown strip
	_box_part(_head_pivot, Vector3(0.245, 0.022, 0.070), Vector3(0.0, 0.162, -0.105), _gear_mat, Vector3(-12, 0, 0), true)
	_box_part(_head_pivot, Vector3(0.055, 0.036, 0.024), Vector3(0.0, 0.202, -0.138), _metal_mat, Vector3.ZERO, true)
	_box_part(_head_pivot, Vector3(0.030, 0.018, 0.14), Vector3(0.0, 0.264, 0.0), _trim_glow_mat, Vector3.ZERO, true)

	# Glossy dark reflective tactical visor
	_box_part(_head_pivot, Vector3(0.215, 0.060, 0.044), Vector3(0.0, 0.128, -0.105), _visor_mat, Vector3.ZERO, true)
	# Headset earcups + side rails + boom mic
	_cyl_part(_head_pivot, 0.044, 0.044, 0.042, Vector3(-0.140, 0.12, 0.01), _gear_mat, Vector3(0, 0, 90), 10, true)
	_cyl_part(_head_pivot, 0.044, 0.044, 0.042, Vector3(0.140, 0.12, 0.01), _gear_mat, Vector3(0, 0, 90), 10, true)
	_box_part(_head_pivot, Vector3(0.010, 0.010, 0.115), Vector3(-0.11, 0.08, -0.068), _metal_mat, Vector3(-10, -28, 0), true)

	# === ARTICULATED ARMS ===
	var arm_l: Dictionary = _build_arm(Vector3(-0.265, 0.41, 0.0))
	_left_arm = arm_l["shoulder"] as Node3D
	_left_elbow = arm_l["elbow"] as Node3D
	_torso_pivot.add_child(_left_arm)

	var arm_r: Dictionary = _build_arm(Vector3(0.265, 0.41, 0.0))
	_right_arm = arm_r["shoulder"] as Node3D
	_right_elbow = arm_r["elbow"] as Node3D
	_torso_pivot.add_child(_right_arm)

	# === THIRD-PERSON WEAPON ANCHOR ===
	_weapon_anchor = Node3D.new()
	_weapon_anchor.position = Vector3(0.20, 0.30, -0.32)
	_torso_pivot.add_child(_weapon_anchor)

	# Tighter, cleaner warm-gold horizontal side-vent muzzle flash
	_muzzle_flash = Node3D.new()
	_muzzle_flash.visible = false
	_flash_inst_mat = _flash_mat.duplicate() as StandardMaterial3D
	for side_v: float in [-1.0, 1.0]:
		var jet_mi: MeshInstance3D = MeshInstance3D.new()
		var jet_mesh: CylinderMesh = CylinderMesh.new()
		jet_mesh.top_radius = 0.002
		jet_mesh.bottom_radius = 0.020
		jet_mesh.height = 0.22
		jet_mesh.radial_segments = 6
		jet_mi.mesh = jet_mesh
		jet_mi.rotation_degrees = Vector3(0.0, 0.0, -90.0 * side_v)
		jet_mi.position = Vector3(side_v * 0.125, 0.0, 0.0)
		jet_mi.material_override = _flash_inst_mat
		jet_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_muzzle_flash.add_child(jet_mi)
	_box_part(_muzzle_flash, Vector3(0.22, 0.020, 0.012), Vector3.ZERO, _flash_inst_mat, Vector3.ZERO, true)
	_weapon_anchor.add_child(_muzzle_flash)

	# Sleek overhead teammate indicator diamond
	_overhead_marker = MeshInstance3D.new()
	var om: PrismMesh = PrismMesh.new()
	om.size = Vector3(0.17, 0.19, 0.05)
	_overhead_marker.mesh = om
	_overhead_marker.rotation_degrees = Vector3(180, 0, 0)
	_overhead_marker.position = Vector3(0.0, 2.14, 0.0)
	var omat: StandardMaterial3D = StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.albedo_color = Color(0.24, 0.88, 0.72, 0.88)
	omat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_overhead_marker.material_override = omat
	_overhead_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overhead_marker.visible = false
	add_child(_overhead_marker)

	_highlight_meshes.clear()
	_collect_highlight_meshes(_body_root)
	_apply_team_or_enemy_materials()

func _build_leg(hip_pos: Vector3, side: float) -> Dictionary:
	var hip: Node3D = Node3D.new()
	hip.position = hip_pos
	_cyl_part(hip, 0.094, 0.076, 0.42, Vector3(0.0, -0.21, 0.0), _pants_mat, Vector3.ZERO, 10)
	if side > 0.0:
		_box_part(hip, Vector3(0.050, 0.135, 0.092), Vector3(0.086, -0.20, 0.0), _gear_mat, Vector3.ZERO, true)
		_box_part(hip, Vector3(0.168, 0.030, 0.168), Vector3(0.0, -0.18, 0.0), _gear_mat, Vector3.ZERO, true)

	var knee: Node3D = Node3D.new()
	knee.position = Vector3(0.0, -0.40, 0.0)
	hip.add_child(knee)

	_box_part(knee, Vector3(0.102, 0.112, 0.060), Vector3(0.0, 0.0, -0.066), _gear_mat, Vector3.ZERO, true)
	_cyl_part(knee, 0.074, 0.061, 0.36, Vector3(0.0, -0.19, 0.0), _pants_mat, Vector3.ZERO, 10)
	# Heavy tactical boot + sole + slim team ankle tab
	_box_part(knee, Vector3(0.128, 0.098, 0.235), Vector3(0.0, -0.39, -0.044), _boot_mat)
	_box_part(knee, Vector3(0.136, 0.030, 0.250), Vector3(0.0, -0.425, -0.044), _gear_mat, Vector3.ZERO, true)
	_box_part(knee, Vector3(0.130, 0.020, 0.092), Vector3(0.0, -0.34, 0.0), _accent_mat, Vector3.ZERO, true)

	return {"hip": hip, "knee": knee}

func _build_arm(shoulder_pos: Vector3) -> Dictionary:
	var shoulder: Node3D = Node3D.new()
	shoulder.position = shoulder_pos
	_cyl_part(shoulder, 0.070, 0.058, 0.29, Vector3(0.0, -0.14, 0.0), _jacket_mat, Vector3.ZERO, 10)

	var elbow: Node3D = Node3D.new()
	elbow.position = Vector3(0.0, -0.27, 0.0)
	shoulder.add_child(elbow)

	_box_part(elbow, Vector3(0.088, 0.068, 0.062), Vector3(0.0, 0.0, 0.044), _gear_mat, Vector3.ZERO, true)
	_cyl_part(elbow, 0.054, 0.045, 0.26, Vector3(0.0, -0.13, 0.0), _gear_mat, Vector3.ZERO, 10)
	_box_part(elbow, Vector3(0.066, 0.084, 0.078), Vector3(0.0, -0.28, -0.01), _boot_mat, Vector3.ZERO, true)
	return {"shoulder": shoulder, "elbow": elbow}

func _collect_highlight_meshes(n: Node) -> void:
	if n == null or n == _weapon_anchor or n == _muzzle_flash or n == _overhead_marker:
		return
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		# Only apply silhouette outline overlay to primary shadow-casting body chunks
		# (torso, pelvis, vest, pack, helmet, thighs, shins, boots, arms) — skips tiny
		# buckles/straps/pouches/visors to slash overlay draw calls ~7x and keep silhouettes crisp.
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_highlight_meshes.append(mi)
	for c: Node in n.get_children():
		_collect_highlight_meshes(c)

func _apply_team_or_enemy_materials() -> void:
	_ensure_shared_mats()
	var new_acc: StandardMaterial3D = _enemy_accent_mat if _is_enemy_highlight else _get_team_accent(_team_id, team_color)
	var new_glow: StandardMaterial3D = _enemy_glow_mat if _is_enemy_highlight else _get_team_glow(_team_id, team_color)
	if _accent_mat != null and _body_root != null and new_acc != _accent_mat:
		_swap_mat(_body_root, _accent_mat, new_acc)
	if _trim_glow_mat != null and _body_root != null and new_glow != _trim_glow_mat:
		_swap_mat(_body_root, _trim_glow_mat, new_glow)
	_accent_mat = new_acc
	_trim_glow_mat = new_glow
	var overlay: Material = _enemy_overlay_mat if (_is_enemy_highlight and not _is_dead) else null
	for mi: MeshInstance3D in _highlight_meshes:
		if is_instance_valid(mi):
			mi.material_overlay = overlay

func set_enemy_highlight(active: bool) -> void:
	if _is_enemy_highlight == active:
		return
	_is_enemy_highlight = active
	_apply_team_or_enemy_materials()

func set_team(team: int) -> void:
	_team_id = team
	team_color = GameEnums.team_color(team)
	_apply_team_or_enemy_materials()

func _swap_mat(n: Node, old_m: Material, new_m: Material) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.material_override == old_m:
			mi.material_override = new_m
	for c: Node in n.get_children():
		_swap_mat(c, old_m, new_m)

func set_show_overhead(show_it: bool, col: Color = Color(0.24, 0.88, 0.72, 0.88)) -> void:
	if _overhead_marker == null:
		return
	if _overhead_marker.visible != show_it:
		_overhead_marker.visible = show_it
	if not show_it:
		return
	var mat: StandardMaterial3D = _overhead_marker.material_override as StandardMaterial3D
	if mat != null:
		var target_c: Color = Color(col.r, col.g, col.b, minf(col.a, 0.90))
		if mat.albedo_color != target_c:
			mat.albedo_color = target_c

func set_weapon(weapon_id: String) -> void:
	if weapon_id == _current_weapon_id:
		return
	_current_weapon_id = weapon_id
	if _weapon_anchor == null:
		return
	if _weapon_mesh != null:
		_weapon_mesh.visible = false
		_weapon_mesh = null
	var w: WeaponResource = WeaponRegistry.get_weapon(weapon_id)
	if w == null:
		return
	_weapon_is_blade = w.is_blade
	_weapon_is_pistol = (w.category == GameEnums.WeaponCategory.SIDEARM)
	_weapon_is_silenced = w.is_silenced
	if _weapon_cache.has(weapon_id) and is_instance_valid(_weapon_cache[weapon_id]):
		_weapon_mesh = _weapon_cache[weapon_id] as Node3D
	else:
		_weapon_mesh = WeaponModelBuilder.build(w, false)
		_weapon_mesh.scale = Vector3.ONE * 1.12
		_disable_shadows_recursive(_weapon_mesh)
		_weapon_anchor.add_child(_weapon_mesh)
		_weapon_cache[weapon_id] = _weapon_mesh
	_weapon_mesh.visible = true
	if _muzzle_flash != null:
		var mpos: Vector3 = Vector3(0, 0.02, -0.5)
		if _weapon_mesh.has_meta("muzzle_pos"):
			mpos = _weapon_mesh.get_meta("muzzle_pos") as Vector3
		_muzzle_flash.position = mpos * 1.12

static func build_weapon_geometry(w: WeaponResource) -> Node3D:
	return WeaponModelBuilder.build(w, false)

func trigger_fire_anim(is_heavy_melee: bool = false) -> void:
	_recoil_anim = 1.0
	_heavy_melee_anim = is_heavy_melee and _weapon_is_blade
	if not _weapon_is_blade and not _weapon_is_silenced and _muzzle_flash != null:
		_muzzle_flash.visible = true
		_flash_base_rot_z = randf_range(-0.04, 0.04)
		_muzzle_flash.rotation.z = _flash_base_rot_z
		_flash_base_scale = randf_range(0.95, 1.18)
		_muzzle_flash.scale = Vector3(_flash_base_scale * 0.72, _flash_base_scale * 0.62, _flash_base_scale * 0.72)
		_flash_duration = 0.056
		_flash_timer = _flash_duration
		if _flash_inst_mat != null:
			_flash_inst_mat.albedo_color.a = 0.84

func set_dead(dead: bool, impulse_dir: Vector3 = Vector3.ZERO, move_vel: Vector3 = Vector3.ZERO, impulse_strength: float = 0.0, is_headshot: bool = false) -> void:
	_is_dead = dead
	if _body_root == null:
		return
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
		_death_tween = null
	if _death_limbs_tween != null and _death_limbs_tween.is_valid():
		_death_limbs_tween.kill()
		_death_limbs_tween = null
	if dead:
		if _overhead_marker != null:
			_overhead_marker.visible = false
		if _muzzle_flash != null:
			_muzzle_flash.visible = false
		for mi: MeshInstance3D in _highlight_meshes:
			if is_instance_valid(mi):
				mi.material_overlay = null
		_start_death_fall(impulse_dir, move_vel, impulse_strength, is_headshot)
	else:
		_apply_team_or_enemy_materials()
		_death_active = false
		_death_vel = Vector3.ZERO
		_death_angle = 0.0
		_death_ang_vel = 0.0
		_death_time = 0.0
		_body_root.basis = Basis.IDENTITY
		_body_root.position = Vector3.ZERO
		_torso_pivot.rotation = Vector3.ZERO
		_head_pivot.rotation = Vector3.ZERO
		_left_leg.rotation = Vector3.ZERO
		_right_leg.rotation = Vector3.ZERO
		_left_knee.rotation = Vector3.ZERO
		_right_knee.rotation = Vector3.ZERO
		_left_arm.rotation = Vector3.ZERO
		_right_arm.rotation = Vector3.ZERO
		_left_elbow.rotation = Vector3.ZERO
		_right_elbow.rotation = Vector3.ZERO
		if _contact_shadow != null:
			_contact_shadow.position = Vector3(0.0, 0.016, 0.0)
			_contact_shadow.scale = Vector3.ONE

func _start_death_fall(impulse_dir: Vector3, move_vel: Vector3, impulse_strength: float, is_headshot: bool) -> void:
	# Tame, grounded momentum fall: carries bullet + movement direction without hopping or flying
	var inv_basis: Basis = global_transform.basis.inverse() if is_inside_tree() else Basis.IDENTITY
	var horiz_move_w: Vector3 = Vector3(move_vel.x, 0.0, move_vel.z)
	var horiz_imp_w: Vector3 = Vector3(impulse_dir.x, 0.0, impulse_dir.z)
	var imp_mag: float = minf(impulse_strength, 5.2)
	if horiz_imp_w.length_squared() > 0.0001:
		horiz_imp_w = horiz_imp_w.normalized()
		if imp_mag <= 0.0:
			imp_mag = 3.4
	else:
		imp_mag = 0.0

	var combined_h_w: Vector3 = horiz_move_w * 0.72 + horiz_imp_w * imp_mag * 0.72
	if combined_h_w.length() > 5.6:
		combined_h_w = combined_h_w.normalized() * 5.6

	var local_h: Vector3 = inv_basis * combined_h_w
	local_h.y = 0.0
	if local_h.length_squared() > 0.04:
		_death_fall_dir = local_h.normalized()
	else:
		_death_fall_dir = Vector3(0.0, 0.0, 1.0)

	_death_fall_axis = Vector3.UP.cross(_death_fall_dir)
	if _death_fall_axis.length_squared() < 0.0001:
		_death_fall_axis = Vector3.RIGHT
	else:
		_death_fall_axis = _death_fall_axis.normalized()

	# No cartoon upward launch — grounded slump (preserves downward fall if killed mid-air)
	var lift_y: float = clampf(move_vel.y * 0.45, -4.0, 0.0)
	_death_vel = Vector3(local_h.x, lift_y, local_h.z)
	_death_angle = 0.0
	_death_ang_vel = clampf(2.4 + local_h.length() * 0.36 + (0.45 if is_headshot else 0.0), 2.4, 4.8)
	_death_target_angle = deg_to_rad(86.5)
	_death_yaw_twist = clampf(_death_fall_dir.x * 0.12, -0.12, 0.12)
	_death_time = 0.0
	_death_floor_local_y = 0.0
	_death_grounded = true
	_death_active = true

	# Relaxed, restrained slump poses (no splayed arms or exaggerated flail)
	if not is_inside_tree():
		return
	var falling_backward: bool = _death_fall_dir.z >= -0.2
	_death_limbs_tween = create_tween().set_parallel(true)
	if falling_backward:
		_death_limbs_tween.tween_property(_left_leg, "rotation:x", 0.12, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_right_leg, "rotation:x", 0.08, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_left_knee, "rotation:x", -0.28, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_right_knee, "rotation:x", -0.14, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_left_arm, "rotation", Vector3(0.14, 0.0, -0.34), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_right_arm, "rotation", Vector3(0.20, 0.0, 0.30), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_left_elbow, "rotation:x", -0.26, 0.34)
		_death_limbs_tween.tween_property(_right_elbow, "rotation:x", -0.20, 0.34)
		_death_limbs_tween.tween_property(_head_pivot, "rotation:x", -0.16 if is_headshot else 0.14, 0.30)
	else:
		_death_limbs_tween.tween_property(_left_leg, "rotation:x", -0.10, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_right_leg, "rotation:x", -0.16, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_left_knee, "rotation:x", -0.20, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_right_knee, "rotation:x", -0.34, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_left_arm, "rotation", Vector3(0.68, -0.14, -0.30), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_right_arm, "rotation", Vector3(0.58, 0.14, 0.28), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_death_limbs_tween.tween_property(_left_elbow, "rotation:x", 0.28, 0.34)
		_death_limbs_tween.tween_property(_right_elbow, "rotation:x", 0.32, 0.34)
		_death_limbs_tween.tween_property(_head_pivot, "rotation", Vector3(-0.12, 0.22, 0.0), 0.30)
	_death_limbs_tween.tween_property(_torso_pivot, "rotation", Vector3.ZERO, 0.28)
	if _contact_shadow != null:
		_death_limbs_tween.tween_property(_contact_shadow, "scale", Vector3(1.42, 1.0, 1.68), 0.38)

func is_death_anim_active() -> bool:
	return _is_dead and _death_active

func get_corpse_focus_world_pos() -> Vector3:
	if _body_root == null:
		return global_position + Vector3(0.0, 0.9, 0.0)
	if _torso_pivot != null and _torso_pivot.is_inside_tree():
		return _torso_pivot.global_position
	return _body_root.global_position + Vector3(0.0, 0.4, 0.0)

func _process(delta: float) -> void:
	if not _is_dead or not _death_active or _body_root == null:
		return
	_step_death_fall(clampf(delta, 0.001, 0.05))

func _step_death_fall(dt: float) -> void:
	_death_time += dt

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() and get_world_3d() != null else null
	if space != null:
		var probe_world: Vector3 = to_global(Vector3(_body_root.position.x, _body_root.position.y + 0.9, _body_root.position.z))
		var fq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			probe_world,
			probe_world + Vector3(0.0, -24.0, 0.0),
			GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER
		)
		var fhit: Dictionary = space.intersect_ray(fq)
		if not fhit.is_empty():
			var hit_y_local: float = to_local(fhit["position"] as Vector3).y
			_death_floor_local_y = hit_y_local

	# Clean grounded settling (no bounce!)
	var target_rest_y: float = _death_floor_local_y + _death_rest_y * clampf(_death_angle / maxf(0.01, _death_target_angle), 0.0, 1.0)
	_death_vel.y -= 19.5 * dt
	var next_y: float = _body_root.position.y + _death_vel.y * dt
	if next_y <= target_rest_y:
		next_y = target_rest_y
		_death_vel.y = 0.0
		_death_grounded = true
	else:
		_death_grounded = false
	_body_root.position.y = next_y

	# Weighted horizontal slide with crisp ground friction
	var horiz: Vector3 = Vector3(_death_vel.x, 0.0, _death_vel.z)
	var drag: float = 6.0 if _death_grounded else 0.85
	horiz *= exp(-drag * dt)
	if horiz.length() < 0.04:
		horiz = Vector3.ZERO
	_death_vel.x = horiz.x
	_death_vel.z = horiz.z

	var step_h: Vector3 = horiz * dt
	if step_h.length_squared() > 0.000001:
		var allowed_step: Vector3 = step_h
		if space != null:
			var from_w: Vector3 = to_global(Vector3(_body_root.position.x, _body_root.position.y + 0.35, _body_root.position.z))
			var dir_l: Vector3 = step_h.normalized()
			var to_w: Vector3 = to_global(Vector3(_body_root.position.x, _body_root.position.y + 0.35, _body_root.position.z) + step_h + dir_l * 0.38)
			var wq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				from_w,
				to_w,
				GameEnums.LAYER_WORLD | GameEnums.LAYER_BARRIER
			)
			var whit: Dictionary = space.intersect_ray(wq)
			if not whit.is_empty():
				var hit_l: Vector3 = to_local(whit["position"] as Vector3) - Vector3(_body_root.position.x, _body_root.position.y + 0.35, _body_root.position.z)
				hit_l.y = 0.0
				var avail: float = maxf(0.0, hit_l.length() - 0.38)
				allowed_step = dir_l * minf(step_h.length(), avail)
				if avail <= 0.02:
					_death_vel.x *= -0.05
					_death_vel.z *= -0.05
		_body_root.position.x += allowed_step.x
		_body_root.position.z += allowed_step.z

	# Monotonic weighted tip-over straight onto the floor (zero rebound wobble!)
	if _death_angle < _death_target_angle:
		var grav_torque: float = 16.5 * maxf(0.30, sin(_death_angle))
		_death_ang_vel += grav_torque * dt
		_death_angle += _death_ang_vel * dt
		if _death_angle >= _death_target_angle:
			_death_angle = _death_target_angle
			_death_ang_vel = 0.0
	else:
		_death_angle = _death_target_angle
		_death_ang_vel = 0.0

	var frac: float = clampf(_death_angle / maxf(0.01, _death_target_angle), 0.0, 1.0)
	var fall_q: Quaternion = Quaternion(_death_fall_axis, _death_angle)
	var twist_q: Quaternion = Quaternion(Vector3.UP, _death_yaw_twist * frac)
	_body_root.basis = Basis(twist_q * fall_q)

	if _contact_shadow != null:
		var torso_local: Vector3 = _body_root.position + (_body_root.basis * Vector3(0.0, 0.92, 0.0))
		_contact_shadow.position = Vector3(torso_local.x, _death_floor_local_y + 0.018, torso_local.z)

	if _death_grounded and _death_angle >= _death_target_angle - 0.002 and horiz.length_squared() < 0.002 and absf(_death_vel.y) < 0.02 and _death_time > 0.35:
		_death_active = false

func update_anim(delta: float, horiz_speed: float, grounded: bool, crouched: bool, aim_pitch: float) -> void:
	if _body_root == null or _is_dead:
		return
	var dt: float = clampf(delta, 0.001, 0.1)

	var world_vel: Vector3 = (global_position - _last_pos) / dt
	_last_pos = global_position
	var local_vel: Vector3 = global_transform.basis.inverse() * Vector3(world_vel.x, 0.0, world_vel.z)
	var lat_speed: float = clampf(local_vel.x / 5.7, -1.0, 1.0)
	var fwd_speed: float = clampf(-local_vel.z / 5.7, -1.0, 1.0)

	if not _was_grounded and grounded:
		_land_dip = 0.085
	_was_grounded = grounded
	_land_dip = lerpf(_land_dip, 0.0, clampf(dt * 12.0, 0.0, 1.0))

	_crouch_blend = lerpf(_crouch_blend, 1.0 if crouched else 0.0, clampf(dt * 14.0, 0.0, 1.0))
	_air_blend = lerpf(_air_blend, 0.0 if grounded else 1.0, clampf(dt * 10.5, 0.0, 1.0))
	_breath_phase += dt * 2.0

	# Crisp muzzle flash decay
	if _flash_timer > 0.0:
		_flash_timer -= dt
		if _flash_timer <= 0.0:
			_flash_timer = 0.0
			if _muzzle_flash != null:
				_muzzle_flash.visible = false
		elif _muzzle_flash != null:
			var t_f: float = 1.0 - clampf(_flash_timer / maxf(0.01, _flash_duration), 0.0, 1.0)
			var x_f: float = _flash_base_scale * (lerpf(0.75, 1.22, t_f / 0.22) if t_f < 0.22 else lerpf(1.22, 0.22, (t_f - 0.22) / 0.78))
			var y_f: float = _flash_base_scale * lerpf(0.62, 0.20, t_f)
			_muzzle_flash.scale = Vector3(x_f, y_f, _flash_base_scale * lerpf(0.72, 0.42, t_f))
			_muzzle_flash.rotation.z = _flash_base_rot_z
			if _flash_inst_mat != null:
				_flash_inst_mat.albedo_color.a = 0.84 * pow(1.0 - t_f, 1.6)

	var move_amt: float = clampf(horiz_speed / 5.4, 0.0, 1.0)
	var leg_l_hip: float = 0.0
	var leg_r_hip: float = 0.0
	var leg_l_knee: float = 0.0
	var leg_r_knee: float = 0.0
	var pelvis_bob: float = 0.0
	var torso_twist: float = 0.0

	if grounded and horiz_speed > 0.30:
		_walk_phase += dt * maxf(3.2, horiz_speed * 2.15)
		var s: float = sin(_walk_phase)
		var c: float = cos(_walk_phase)
		var stride_amp: float = (0.58 if not crouched else 0.36) * move_amt
		leg_l_hip = s * stride_amp
		leg_r_hip = -s * stride_amp
		leg_l_knee = -maxf(0.0, -c) * 0.72 * move_amt
		leg_r_knee = -maxf(0.0, c) * 0.72 * move_amt
		pelvis_bob = absf(s) * 0.040 * move_amt
		torso_twist = -s * 0.068 * move_amt

	var crouch_hip: float = 0.80 * _crouch_blend
	var crouch_knee: float = -1.44 * _crouch_blend
	var air_l_hip: float = 0.38 * _air_blend
	var air_r_hip: float = -0.24 * _air_blend
	var air_l_knee: float = -0.62 * _air_blend
	var air_r_knee: float = -0.34 * _air_blend

	_left_leg.rotation.x = lerpf(_left_leg.rotation.x, leg_l_hip + crouch_hip + air_l_hip, clampf(dt * 15.0, 0.0, 1.0))
	_right_leg.rotation.x = lerpf(_right_leg.rotation.x, leg_r_hip + crouch_hip + air_r_hip, clampf(dt * 15.0, 0.0, 1.0))
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, leg_l_knee + crouch_knee + air_l_knee, clampf(dt * 15.0, 0.0, 1.0))
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, leg_r_knee + crouch_knee + air_r_knee, clampf(dt * 15.0, 0.0, 1.0))

	var target_pelvis_y: float = -0.34 * _crouch_blend - _land_dip + pelvis_bob
	_body_root.position.y = lerpf(_body_root.position.y, target_pelvis_y, clampf(dt * 16.0, 0.0, 1.0))
	_body_root.rotation.z = lerpf(_body_root.rotation.z, -lat_speed * 0.048, clampf(dt * 10.0, 0.0, 1.0))

	var breath: float = sin(_breath_phase) * 0.010
	_recoil_anim = maxf(0.0, _recoil_anim - dt * (4.2 if _heavy_melee_anim else 10.0))
	if _recoil_anim <= 0.001:
		_heavy_melee_anim = false
	var clamped_pitch: float = clampf(aim_pitch, -0.85, 0.85)
	_torso_pivot.rotation.x = lerpf(_torso_pivot.rotation.x, -fwd_speed * 0.07 - _crouch_blend * 0.15 + _recoil_anim * 0.045 + breath, clampf(dt * 14.0, 0.0, 1.0))
	_torso_pivot.rotation.y = lerpf(_torso_pivot.rotation.y, torso_twist, clampf(dt * 12.0, 0.0, 1.0))

	_head_pivot.rotation.x = clamped_pitch * 0.72 + _crouch_blend * 0.11

	var recoil_pitch: float = _recoil_anim * (0.14 if _weapon_is_blade else 0.16)
	if _weapon_is_blade:
		if _heavy_melee_anim:
			var lunge: float = sin((1.0 - _recoil_anim) * PI)
			_right_arm.rotation = Vector3(clamped_pitch * 0.6 + 1.08 + lunge * 0.44, -0.06, -0.04)
			_right_elbow.rotation = Vector3(0.28 - lunge * 0.20, 0.0, 0.0)
			_left_arm.rotation = Vector3(0.35 + sin(_walk_phase) * 0.22 * move_amt, 0.15, 0.12)
			_left_elbow.rotation = Vector3(0.45, 0.0, 0.0)
			_weapon_anchor.position = Vector3(0.20, 0.30, -0.32 - lunge * 0.16)
			_weapon_anchor.rotation = Vector3(clamped_pitch * 0.6 - lunge * 0.24, 0.08, -0.18)
		else:
			_right_arm.rotation = Vector3(clamped_pitch * 0.6 + 0.92 - _recoil_anim * 0.62, -0.18, -0.12)
			_right_elbow.rotation = Vector3(0.55, 0.0, 0.0)
			_left_arm.rotation = Vector3(0.35 + sin(_walk_phase) * 0.22 * move_amt, 0.15, 0.12)
			_left_elbow.rotation = Vector3(0.45, 0.0, 0.0)
			_weapon_anchor.position = Vector3(0.24, 0.28, -0.26)
			_weapon_anchor.rotation = Vector3(clamped_pitch * 0.6 - _recoil_anim * 0.80, 0.22, -0.35)
	elif _weapon_is_pistol:
		_right_arm.rotation = Vector3(clamped_pitch + 1.38 + recoil_pitch, 0.14, 0.0)
		_right_elbow.rotation = Vector3(0.16, 0.0, 0.0)
		_left_arm.rotation = Vector3(clamped_pitch + 1.32 + recoil_pitch * 0.8, -0.46, 0.08)
		_left_elbow.rotation = Vector3(0.18, 0.0, 0.0)
		_weapon_anchor.position = Vector3(0.12, 0.36 + breath * 0.25, -0.42 + _recoil_anim * 0.048)
		_weapon_anchor.rotation = Vector3(clamped_pitch + recoil_pitch, 0.0, 0.0)
	else:
		_right_arm.rotation = Vector3(clamped_pitch + 1.24 + recoil_pitch, 0.22, -0.05)
		_right_elbow.rotation = Vector3(0.26, 0.0, 0.0)
		_left_arm.rotation = Vector3(clamped_pitch + 1.22 + recoil_pitch * 0.7, -0.62, 0.08)
		_left_elbow.rotation = Vector3(0.22, 0.0, 0.0)
		_weapon_anchor.position = Vector3(0.13, 0.32 + breath * 0.25, -0.36 + _recoil_anim * 0.058)
		_weapon_anchor.rotation = Vector3(clamped_pitch + recoil_pitch * 0.88, 0.0, 0.0)
