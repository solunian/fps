class_name WeaponResource
extends Resource

@export var id: String = "classic"
@export var display_name: String = "Classic"
@export var category: int = GameEnums.WeaponCategory.SIDEARM
@export var slot: int = GameEnums.WeaponSlot.SECONDARY
@export var fire_mode: int = GameEnums.FireMode.SEMI
@export var cost: int = 0
@export var is_starter: bool = false
@export var is_silenced: bool = false

# Exact Valorant damage bands (0..range1, range1..range2, range2+)
@export var damage: float = 26.0
@export var headshot_multiplier: float = 3.0
@export var limb_multiplier: float = 0.85
@export var head_dmg_near: float = 78.0
@export var body_dmg_near: float = 26.0
@export var leg_dmg_near: float = 22.0
@export var head_dmg_mid: float = 66.0
@export var body_dmg_mid: float = 22.0
@export var leg_dmg_mid: float = 18.0
@export var head_dmg_far: float = 66.0
@export var body_dmg_far: float = 22.0
@export var leg_dmg_far: float = 18.0
@export var range_mid_m: float = 30.0
@export var range_far_m: float = 50.0
@export var falloff_start: float = 30.0
@export var falloff_end: float = 50.0
@export var min_damage_ratio: float = 0.85
@export var pellets: int = 1
@export var max_range: float = 120.0
@export var armor_penetration: float = 1.0

# Fire cadence & ammo
@export var fire_rate_rpm: float = 405.0
@export var ads_fire_rate_mult: float = 1.0
@export var burst_count: int = 1
@export var burst_interval: float = 0.065
@export var alt_burst_count: int = 0 # e.g. Classic right-click 3-round burst
@export var alt_melee_damage: float = 0.0 # e.g. Knife right-click heavy stab
@export var alt_melee_backstab_damage: float = 0.0 # e.g. Knife right-click behind-enemy insta-kill
@export var alt_melee_cooldown: float = 0.0 # Slower recovery time for melee right-click
@export var ads_burst_count: int = 0 # e.g. Bulldog/Stinger ADS burst
@export var ads_burst_interval: float = 0.065
@export var magazine_size: int = 12
@export var reserve_ammo: int = 36
@export var reload_time: float = 1.75
@export var equip_time: float = 0.75

# Movement & ADS / Dual-zoom Scope
@export var move_speed_multiplier: float = 0.86
@export var can_ads: bool = false
@export var has_scope: bool = false
@export var ads_fov: float = 72.0 # Primary ADS/zoom FOV (base 90 -> 1.25x = 72, 1.5x = 60, 2.5x = 36, 3.5x = 26)
@export var secondary_zoom_fov: float = 0.0 # Optional second scope level (Operator 5x = 18)
@export var ads_spread_multiplier: float = 0.55

# Recoil (aim kick in degrees)
@export var recoil_pattern: PackedVector2Array = PackedVector2Array()
@export var recoil_loop_start: int = -1 # Index where max-recoil side-to-side loop starts (-1 = clamp to last)
@export var recoil_vertical_scale: float = 1.0
@export var recoil_horizontal_scale: float = 1.0
@export var recoil_camera_ratio: float = 0.78
@export var recoil_recovery_speed: float = 9.5
@export var recoil_reset_delay: float = 0.14

# Spread (Valorant-style separated Movement Error vs Firing Error in degrees)
@export var base_spread: float = 0.25
@export var first_shot_spread: float = 0.25
@export var walk_spread: float = 0.90
@export var run_spread: float = 4.60
@export var air_spread: float = 8.50
@export var crouch_spread_multiplier: float = 0.78
@export var spread_per_shot: float = 0.35
@export var max_fire_spread: float = 3.8
@export var spread_recovery_speed: float = 8.5

# Presentation
@export var sound_key: String = "shot_pistol"
@export var model_color: Color = Color(0.24, 0.26, 0.30)
@export var accent_color: Color = Color(0.75, 0.78, 0.82)
@export var body_size: Vector3 = Vector3(0.06, 0.11, 0.24)
@export var barrel_length: float = 0.14
@export var barrel_height: float = 0.03
@export var has_stock: bool = false
@export var has_mag_box: bool = false
@export var has_scope_mesh: bool = false
@export var is_blade: bool = false

func get_fire_interval(in_ads: bool = false) -> float:
	var rpm: float = fire_rate_rpm * (ads_fire_rate_mult if in_ads else 1.0)
	if rpm <= 0.0:
		return 0.5
	return 60.0 / rpm

func get_recoil_kick(shot_index: int) -> Vector2:
	if recoil_pattern.is_empty():
		return Vector2(1.0 * recoil_vertical_scale, 0.0)
	var idx: int = maxi(0, shot_index)
	if idx >= recoil_pattern.size():
		if recoil_loop_start >= 0 and recoil_loop_start < recoil_pattern.size():
			var loop_len: int = recoil_pattern.size() - recoil_loop_start
			idx = recoil_loop_start + ((idx - recoil_loop_start) % loop_len)
		else:
			idx = recoil_pattern.size() - 1
	var p: Vector2 = recoil_pattern[idx]
	return Vector2(p.x * recoil_vertical_scale, p.y * recoil_horizontal_scale)

static func is_backstab(attacker_pos: Vector3, attacker_dir: Vector3, victim_pos: Vector3, victim_yaw: float) -> bool:
	var victim_fwd: Vector3 = -Basis(Vector3.UP, victim_yaw).z
	victim_fwd.y = 0.0
	if victim_fwd.length_squared() < 0.0001:
		return false
	victim_fwd = victim_fwd.normalized()

	var to_victim: Vector3 = victim_pos - attacker_pos
	to_victim.y = 0.0
	var ref_dir: Vector3 = to_victim
	if ref_dir.length_squared() < 0.0001:
		ref_dir = Vector3(attacker_dir.x, 0.0, attacker_dir.z)
	if ref_dir.length_squared() < 0.0001:
		return false
	ref_dir = ref_dir.normalized()
	return ref_dir.dot(victim_fwd) > 0.35

func compute_damage(distance: float, hit_zone: int, is_alt: bool = false, backstab: bool = false) -> float:
	if fire_mode == GameEnums.FireMode.MELEE and is_alt and alt_melee_damage > 0.0:
		if backstab and alt_melee_backstab_damage > 0.0:
			return alt_melee_backstab_damage
		return alt_melee_damage
	# Use exact Valorant range-band damage table when populated
	if body_dmg_near > 0.0:
		if distance < range_mid_m:
			match hit_zone:
				GameEnums.HitZone.HEAD:
					return head_dmg_near
				GameEnums.HitZone.LIMBS:
					return leg_dmg_near
				_:
					return body_dmg_near
		elif distance < range_far_m:
			match hit_zone:
				GameEnums.HitZone.HEAD:
					return head_dmg_mid
				GameEnums.HitZone.LIMBS:
					return leg_dmg_mid
				_:
					return body_dmg_mid
		else:
			match hit_zone:
				GameEnums.HitZone.HEAD:
					return head_dmg_far
				GameEnums.HitZone.LIMBS:
					return leg_dmg_far
				_:
					return body_dmg_far
	# Fallback smooth falloff
	var ratio: float = 1.0
	if distance > falloff_start and falloff_end > falloff_start:
		var t: float = clampf((distance - falloff_start) / (falloff_end - falloff_start), 0.0, 1.0)
		ratio = lerpf(1.0, min_damage_ratio, t)
	var mult: float = 1.0
	match hit_zone:
		GameEnums.HitZone.HEAD:
			mult = headshot_multiplier
		GameEnums.HitZone.LIMBS:
			mult = limb_multiplier
	return damage * ratio * mult
