class_name FirstPersonViewmodel
extends Node3D

var _gun_holder: Node3D
var _gun_mesh: Node3D
var _muzzle_flash: MeshInstance3D
var _flash_timer: float = 0.0
var _recoil_kick: float = 0.0
var _sway_time: float = 0.0
var _equip_dip: float = 0.0
var _reload_dip: float = 0.0
var _current_weapon_id: String = ""
var _base_pos: Vector3 = Vector3(0.24, -0.21, -0.40)

func _ready() -> void:
	_gun_holder = Node3D.new()
	_gun_holder.position = _base_pos
	add_child(_gun_holder)

	_muzzle_flash = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.15
	sm.radial_segments = 6
	sm.rings = 3
	_muzzle_flash.mesh = sm
	var fmat: StandardMaterial3D = StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.88, 0.45, 0.95)
	_muzzle_flash.material_override = fmat
	_muzzle_flash.visible = false
	_gun_holder.add_child(_muzzle_flash)

func set_weapon(w: WeaponResource) -> void:
	if w == null:
		if _gun_mesh != null:
			_gun_mesh.queue_free()
			_gun_mesh = null
		_current_weapon_id = ""
		return
	if w.id == _current_weapon_id:
		return
	_current_weapon_id = w.id
	if _gun_mesh != null:
		_gun_mesh.queue_free()
	_gun_mesh = PlayerVisual.build_weapon_geometry(w)
	_gun_holder.add_child(_gun_mesh)
	_muzzle_flash.position = Vector3(0.0, w.barrel_height, -w.body_size.z * 0.5 - w.barrel_length - 0.06)
	_equip_dip = 1.0

func set_scoped_hidden(hidden_for_scope: bool) -> void:
	visible = not hidden_for_scope

func trigger_fire(is_melee: bool = false) -> void:
	_recoil_kick = 1.0
	if not is_melee and _muzzle_flash != null:
		_muzzle_flash.visible = true
		_muzzle_flash.rotation.z = randf() * TAU
		_flash_timer = 0.045

func trigger_reload() -> void:
	_reload_dip = 1.0

func update_viewmodel(delta: float, horiz_speed: float, grounded: bool, is_ads: bool, reloading: bool, equipping: bool) -> void:
	if _gun_holder == null:
		return
	_recoil_kick = maxf(0.0, _recoil_kick - delta * 11.0)
	_equip_dip = lerpf(_equip_dip, 1.0 if equipping else 0.0, delta * 12.0)
	_reload_dip = lerpf(_reload_dip, 1.0 if reloading else 0.0, delta * 10.0)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _muzzle_flash != null:
			_muzzle_flash.visible = false

	# Subtle tactical bob
	var bob_amp: float = 0.0
	if grounded and horiz_speed > 0.4:
		_sway_time += delta * horiz_speed * 1.9
		bob_amp = clampf(horiz_speed / 6.0, 0.0, 1.0) * (0.004 if is_ads else 0.011)
	var bob_offset: Vector3 = Vector3(cos(_sway_time * 0.5) * bob_amp, absf(sin(_sway_time)) * -bob_amp, 0.0)

	var target_base: Vector3 = Vector3(0.0, -0.145, -0.34) if is_ads else _base_pos
	var kick_offset: Vector3 = Vector3(0.0, _recoil_kick * 0.015, _recoil_kick * 0.065)
	var dip_y: float = -0.22 * _equip_dip - 0.16 * _reload_dip
	var target_pos: Vector3 = target_base + bob_offset + kick_offset + Vector3(0.0, dip_y, 0.0)
	_gun_holder.position = _gun_holder.position.lerp(target_pos, clampf(delta * 18.0, 0.0, 1.0))

	var target_rot: Vector3 = Vector3(
		_recoil_kick * 0.10 - _equip_dip * 0.45 - _reload_dip * 0.35,
		0.0,
		_reload_dip * 0.42
	)
	_gun_holder.rotation = _gun_holder.rotation.lerp(target_rot, clampf(delta * 18.0, 0.0, 1.0))

func get_muzzle_world_pos() -> Vector3:
	if _muzzle_flash != null and is_inside_tree():
		return _muzzle_flash.global_position
	return global_position
