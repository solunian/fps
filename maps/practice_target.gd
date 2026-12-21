class_name PracticeTarget
extends Node3D

signal target_hit(damage: float, hit_zone: int, killed: bool)

var is_moving: bool = false
var move_speed: float = 2.6
var move_range: float = 4.0
var _origin: Vector3 = Vector3.ZERO
var _phase: float = 0.0
var _hp: float = 100.0
var _respawn_timer: float = 0.0
var _alive: bool = true
var _mesh_root: Node3D
var _body_mi: MeshInstance3D
var _head_mi: MeshInstance3D
var _head_area: Area3D
var _body_area: Area3D
var _solid_body: AnimatableBody3D
var _solid_shape: CollisionShape3D
var _hp_label: Label3D
var _anim_tw: Tween = null
var _flash_tw: Tween = null
var _body_inst_mat: StandardMaterial3D = null
var _head_inst_mat: StandardMaterial3D = null

static var _body_tex: ImageTexture = null
static var _steel_mat: StandardMaterial3D = null
static var _dark_metal_mat: StandardMaterial3D = null
static var _base_body_col: Color = Color(0.84, 0.25, 0.22)
static var _base_head_col: Color = Color(0.95, 0.78, 0.22)

func setup(pos: Vector3, moving: bool, m_range: float = 4.0, phase_offset: float = 0.0) -> void:
	_origin = pos
	global_position = pos
	is_moving = moving
	move_range = m_range
	_phase = phase_offset
	_build()

static func _ensure_shared_assets() -> void:
	if _steel_mat != null:
		return
	_steel_mat = MapBuilderHelper.make_mat(Color(0.20, 0.24, 0.30), 0.38, 0.62)
	_dark_metal_mat = MapBuilderHelper.make_mat(Color(0.11, 0.13, 0.17), 0.48, 0.45)

	if DisplayServer.get_name() == "headless":
		return
	# Crisp procedural concentric tactical scoring target texture
	var w: int = 128
	var h: int = 224
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(w * h * 4)
	var cx: float = (float(w) - 1.0) * 0.5
	var cy: float = float(h) * 0.42
	var idx: int = 0
	for y: int in range(h):
		for x: int in range(w):
			var dx: float = (float(x) - cx) / (float(w) * 0.5)
			var dy: float = (float(y) - cy) / (float(w) * 0.5)
			var r: float = sqrt(dx * dx + dy * dy)
			var edge_x: int = mini(x, w - 1 - x)
			var edge_y: int = mini(y, h - 1 - y)
			var border: bool = edge_x < 6 or edge_y < 6
			var inner_border: bool = (edge_x == 10 or edge_x == 11 or edge_y == 10 or edge_y == 11) and edge_x >= 10 and edge_y >= 10
			var col: Color = Color(0.84, 0.26, 0.22)
			if border:
				col = Color(0.15, 0.18, 0.22)
			elif inner_border:
				col = Color(0.92, 0.90, 0.85)
			elif r < 0.17:
				col = Color(0.14, 0.17, 0.21)
			elif r < 0.34:
				col = Color(0.95, 0.94, 0.90)
			elif r < 0.44:
				col = Color(0.18, 0.22, 0.27)
			elif r < 0.62:
				col = Color(0.95, 0.94, 0.90)
			elif r < 0.68:
				col = Color(0.60, 0.17, 0.15)
			# Crisp crosshair scoring ticks
			if not border and ((absf(float(x) - cx) < 1.5 and r > 0.20 and r < 0.78) or (absf(float(y) - cy) < 1.5 and r > 0.20 and r < 0.78)):
				col = col.lerp(Color(0.12, 0.15, 0.19), 0.38)
			bytes[idx] = int(col.r * 255.0)
			bytes[idx + 1] = int(col.g * 255.0)
			bytes[idx + 2] = int(col.b * 255.0)
			bytes[idx + 3] = 255
			idx += 4
	var img: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	img.generate_mipmaps()
	_body_tex = ImageTexture.create_from_image(img)

func _build() -> void:
	_ensure_shared_assets()
	_mesh_root = Node3D.new()
	add_child(_mesh_root)

	# Per-target lightweight materials so hit flash never flashes neighboring targets
	_body_inst_mat = StandardMaterial3D.new()
	_body_inst_mat.roughness = 0.56
	_body_inst_mat.metallic = 0.08
	if _body_tex != null:
		_body_inst_mat.albedo_texture = _body_tex
		_body_inst_mat.albedo_color = Color.WHITE
		_body_inst_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		_body_inst_mat.albedo_color = _base_body_col

	_head_inst_mat = StandardMaterial3D.new()
	_head_inst_mat.albedo_color = _base_head_col
	_head_inst_mat.roughness = 0.34
	_head_inst_mat.metallic = 0.24

	# Weighted base plate + side gussets + optional rail sled for moving targets
	var base: MeshInstance3D = MeshInstance3D.new()
	var base_m: BoxMesh = BoxMesh.new()
	base_m.size = Vector3(0.50, 0.075, 0.34)
	base.mesh = base_m
	base.position = Vector3(0.0, 0.038, 0.0)
	base.material_override = _dark_metal_mat
	_mesh_root.add_child(base)

	var flange: MeshInstance3D = MeshInstance3D.new()
	var fm: BoxMesh = BoxMesh.new()
	fm.size = Vector3(0.24, 0.055, 0.20)
	flange.mesh = fm
	flange.position = Vector3(0.0, 0.09, 0.0)
	flange.material_override = _steel_mat
	_mesh_root.add_child(flange)

	if is_moving:
		for sx: float in [-0.18, 0.18]:
			var roller: MeshInstance3D = MeshInstance3D.new()
			var rm: CylinderMesh = CylinderMesh.new()
			rm.top_radius = 0.042
			rm.bottom_radius = 0.042
			rm.height = 0.36
			rm.radial_segments = 8
			roller.mesh = rm
			roller.rotation_degrees = Vector3(90, 0, 0)
			roller.position = Vector3(sx, 0.045, 0.0)
			roller.material_override = _steel_mat
			roller.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mesh_root.add_child(roller)

	var stand: MeshInstance3D = MeshInstance3D.new()
	var sm: CylinderMesh = CylinderMesh.new()
	sm.top_radius = 0.048
	sm.bottom_radius = 0.068
	sm.height = 0.40
	sm.radial_segments = 10
	stand.mesh = sm
	stand.position = Vector3(0.0, 0.28, 0.0)
	stand.material_override = _steel_mat
	_mesh_root.add_child(stand)

	# Dark-steel torso housing frame + exact [0,1] UV front/back scoring faceplates
	_body_mi = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.55, 0.99, 0.092)
	_body_mi.mesh = bm
	_body_mi.position = Vector3(0.0, 0.92, 0.0)
	_body_mi.material_override = _dark_metal_mat
	_mesh_root.add_child(_body_mi)

	for face_z: float in [0.050, -0.050]:
		var plate: MeshInstance3D = MeshInstance3D.new()
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(0.50, 0.94)
		plate.mesh = qm
		plate.position = Vector3(0.0, 0.92, face_z)
		if face_z < 0.0:
			plate.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		plate.material_override = _body_inst_mat
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh_root.add_child(plate)

	# Neck bracket collar
	var neck: MeshInstance3D = MeshInstance3D.new()
	var nm: CylinderMesh = CylinderMesh.new()
	nm.top_radius = 0.046
	nm.bottom_radius = 0.058
	nm.height = 0.16
	nm.radial_segments = 10
	neck.mesh = nm
	neck.position = Vector3(0.0, 1.44, 0.0)
	neck.material_override = _steel_mat
	_mesh_root.add_child(neck)

	# Sculpted high-vis head target + crisp dark visor aiming band
	_head_mi = MeshInstance3D.new()
	var hm: SphereMesh = SphereMesh.new()
	hm.radius = 0.19
	hm.height = 0.38
	hm.radial_segments = 14
	hm.rings = 10
	_head_mi.mesh = hm
	_head_mi.position = Vector3(0.0, 1.62, 0.0)
	_head_mi.scale = Vector3(0.92, 1.05, 0.85)
	_head_mi.material_override = _head_inst_mat
	_mesh_root.add_child(_head_mi)

	var visor_band: MeshInstance3D = MeshInstance3D.new()
	var vbm: BoxMesh = BoxMesh.new()
	vbm.size = Vector3(0.27, 0.045, 0.34)
	visor_band.mesh = vbm
	visor_band.position = Vector3(0.0, 1.63, 0.0)
	visor_band.material_override = _dark_metal_mat
	visor_band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_root.add_child(visor_band)

	# Hitboxes — EXACT invariant sizes & positions preserved!
	_body_area = Area3D.new()
	_body_area.collision_layer = GameEnums.LAYER_HITBOX
	_body_area.collision_mask = 0
	_body_area.monitoring = false
	_body_area.set_meta("target_node", self)
	_body_area.set_meta("hit_zone", GameEnums.HitZone.BODY)
	var bcs: CollisionShape3D = CollisionShape3D.new()
	var bbs: BoxShape3D = BoxShape3D.new()
	bbs.size = Vector3(0.62, 1.20, 0.24)
	bcs.shape = bbs
	_body_area.add_child(bcs)
	_body_area.position = Vector3(0.0, 0.82, 0.0)
	add_child(_body_area)

	_head_area = Area3D.new()
	_head_area.collision_layer = GameEnums.LAYER_HITBOX
	_head_area.collision_mask = 0
	_head_area.monitoring = false
	_head_area.set_meta("target_node", self)
	_head_area.set_meta("hit_zone", GameEnums.HitZone.HEAD)
	var hcs: CollisionShape3D = CollisionShape3D.new()
	var hss: SphereShape3D = SphereShape3D.new()
	hss.radius = 0.23
	hcs.shape = hss
	_head_area.add_child(hcs)
	_head_area.position = Vector3(0.0, 1.62, 0.0)
	add_child(_head_area)

	# Solid player-blocking body on LAYER_PLAYER so players cannot clip through
	# training dummies while bullet raycasts still hit the exact LAYER_HITBOX areas.
	_solid_body = AnimatableBody3D.new()
	_solid_body.name = "SolidCollider"
	_solid_body.collision_layer = GameEnums.LAYER_PLAYER
	_solid_body.collision_mask = 0
	_solid_body.sync_to_physics = false
	_solid_shape = CollisionShape3D.new()
	var sbs: BoxShape3D = BoxShape3D.new()
	sbs.size = Vector3(0.58, 1.82, 0.36)
	_solid_shape.shape = sbs
	_solid_shape.position = Vector3(0.0, 0.91, 0.0)
	_solid_body.add_child(_solid_shape)
	add_child(_solid_body)

	if DisplayServer.get_name() != "headless":
		_hp_label = Label3D.new()
		_hp_label.position = Vector3(0.0, 1.98, 0.0)
		_hp_label.font_size = 28
		_hp_label.pixel_size = 0.0085
		_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_hp_label.text = "100"
		_hp_label.modulate = Color(0.95, 0.94, 0.90)
		_hp_label.outline_size = 7
		_hp_label.outline_modulate = Color(0.05, 0.07, 0.10, 0.92)
		add_child(_hp_label)

func _kill_tw() -> void:
	if _anim_tw != null and _anim_tw.is_valid():
		_anim_tw.kill()
		_anim_tw = null

func _trigger_hit_flash(is_head: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
		_flash_tw = null
	var target_mat: StandardMaterial3D = _head_inst_mat if is_head else _body_inst_mat
	var rest_col: Color = _base_head_col if is_head else (Color.WHITE if _body_tex != null else _base_body_col)
	if target_mat == null:
		return
	target_mat.emission_enabled = true
	target_mat.emission = Color(1.0, 0.90, 0.55) if is_head else Color(1.0, 0.58, 0.44)
	target_mat.emission_energy_multiplier = 0.85 if is_head else 0.55
	target_mat.albedo_color = rest_col.lightened(0.28)
	_flash_tw = create_tween().set_parallel(true)
	_flash_tw.tween_property(target_mat, "emission_energy_multiplier", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tw.tween_property(target_mat, "albedo_color", rest_col, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tw.chain().tween_callback(func() -> void:
		if target_mat != null:
			target_mat.emission_enabled = false
	)

func is_alive() -> bool:
	return _alive

func get_head_position() -> Vector3:
	if _head_area != null:
		return _head_area.global_position
	return global_position + Vector3(0.0, 1.62, 0.0)

func apply_target_hit(amount: float, hit_zone: int) -> bool:
	if not _alive:
		return false
	_hp = maxf(0.0, _hp - amount)
	var killed: bool = _hp <= 0.0
	var is_head: bool = (hit_zone == GameEnums.HitZone.HEAD)
	if _hp_label != null:
		_hp_label.text = "%d" % int(roundf(_hp)) if not killed else "DOWN"
		_hp_label.modulate = Color(1.0, 0.86, 0.30) if is_head else Color(1.0, 0.46, 0.36)
	_trigger_hit_flash(is_head)
	_kill_tw()
	if killed:
		_alive = false
		_respawn_timer = 1.6
		_body_area.monitorable = false
		_head_area.monitorable = false
		if _solid_shape != null:
			_solid_shape.disabled = true
		_anim_tw = create_tween()
		_anim_tw.tween_property(_mesh_root, "rotation_degrees:x", -88.0, 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	else:
		_mesh_root.rotation_degrees.x = -11.0 if is_head else -6.5
		_anim_tw = create_tween()
		_anim_tw.tween_property(_mesh_root, "rotation_degrees:x", 0.0, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	target_hit.emit(amount, hit_zone, killed)
	return killed

func _physics_process(delta: float) -> void:
	if not _alive:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_alive = true
			_hp = 100.0
			_body_area.monitorable = true
			_head_area.monitorable = true
			if _solid_shape != null:
				_solid_shape.disabled = false
			_kill_tw()
			_anim_tw = create_tween()
			_anim_tw.tween_property(_mesh_root, "rotation_degrees:x", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if _hp_label != null:
				_hp_label.text = "100"
				_hp_label.modulate = Color(0.95, 0.94, 0.90)
		return
	if is_moving and GameState.practice_target_move:
		_phase += delta * move_speed
		global_position.x = _origin.x + sin(_phase * 0.7) * move_range
