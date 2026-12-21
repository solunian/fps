extends SceneTree

func _make_w(
	id: String, dname: String, cat: int, slot: int, mode: int, cost: int,
	mag: int, res: int, rps: float, reload_t: float, equip_t: float, move_mult: float
) -> WeaponResource:
	var w: WeaponResource = WeaponResource.new()
	w.id = id
	w.display_name = dname
	w.category = cat
	w.slot = slot
	w.fire_mode = mode
	w.cost = cost
	w.magazine_size = mag
	w.reserve_ammo = res
	w.fire_rate_rpm = rps * 60.0
	w.reload_time = reload_t
	w.equip_time = equip_t
	w.move_speed_multiplier = move_mult
	return w

func _dmg(w: WeaponResource, r1: float, h1: float, b1: float, l1: float, r2: float, h2: float, b2: float, l2: float, h3: float = -1.0, b3: float = -1.0, l3: float = -1.0) -> void:
	w.range_mid_m = r1
	w.range_far_m = r2
	w.head_dmg_near = h1
	w.body_dmg_near = b1
	w.leg_dmg_near = l1
	w.head_dmg_mid = h2
	w.body_dmg_mid = b2
	w.leg_dmg_mid = l2
	w.head_dmg_far = h3 if h3 >= 0.0 else h2
	w.body_dmg_far = b3 if b3 >= 0.0 else b2
	w.leg_dmg_far = l3 if l3 >= 0.0 else l2
	w.damage = b1
	w.headshot_multiplier = h1 / maxf(1.0, b1)
	w.limb_multiplier = l1 / maxf(1.0, b1)
	w.falloff_start = r1
	w.falloff_end = r2
	w.min_damage_ratio = (b3 if b3 >= 0.0 else b2) / maxf(1.0, b1)

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://resources/weapons")
	var weapons: Array[WeaponResource] = []

	# === SIDEARMS ===
	var classic: WeaponResource = _make_w("classic", "Classic", GameEnums.WeaponCategory.SIDEARM, GameEnums.WeaponSlot.SECONDARY, GameEnums.FireMode.SEMI, 0, 12, 36, 6.75, 1.75, 0.75, 0.85)
	classic.is_starter = true
	_dmg(classic, 30.0, 78.0, 26.0, 22.0, 50.0, 66.0, 22.0, 18.0)
	classic.alt_burst_count = 3 # Classic right-click shotgun burst
	classic.recoil_pattern = PackedVector2Array([
		Vector2(0.45, 0.0), Vector2(0.58, 0.08), Vector2(0.66, -0.10), Vector2(0.68, 0.12),
		Vector2(0.0, -0.22), Vector2(0.0, 0.22), Vector2(0.0, 0.22), Vector2(0.0, -0.22)
	])
	classic.recoil_loop_start = 4
	classic.first_shot_spread = 0.40
	classic.base_spread = 0.45
	classic.walk_spread = 0.90
	classic.run_spread = 2.60
	classic.air_spread = 5.50
	classic.spread_per_shot = 0.45
	classic.max_fire_spread = 3.20
	classic.recoil_recovery_speed = 11.5
	classic.sound_key = "shot_classic"
	classic.model_color = Color(0.22, 0.24, 0.27)
	classic.accent_color = Color(0.62, 0.65, 0.70)
	classic.body_size = Vector3(0.055, 0.09, 0.21)
	classic.barrel_length = 0.10
	weapons.append(classic)

	var shorty: WeaponResource = _make_w("shorty", "Shorty", GameEnums.WeaponCategory.SIDEARM, GameEnums.WeaponSlot.SECONDARY, GameEnums.FireMode.SEMI, 300, 2, 6, 3.33, 1.75, 0.75, 0.86)
	_dmg(shorty, 7.0, 22.0, 11.0, 9.0, 15.0, 12.0, 6.0, 5.0, 6.0, 3.0, 2.0)
	shorty.pellets = 15
	shorty.max_range = 28.0
	shorty.recoil_pattern = PackedVector2Array([Vector2(2.5, 0.0), Vector2(2.7, 0.20)])
	shorty.first_shot_spread = 4.2
	shorty.base_spread = 4.4
	shorty.walk_spread = 1.0
	shorty.run_spread = 2.4
	shorty.air_spread = 5.0
	shorty.sound_key = "shot_shorty"
	shorty.model_color = Color(0.24, 0.22, 0.20)
	shorty.accent_color = Color(0.62, 0.40, 0.24)
	shorty.body_size = Vector3(0.074, 0.10, 0.27)
	shorty.barrel_length = 0.14
	weapons.append(shorty)

	var frenzy: WeaponResource = _make_w("frenzy", "Frenzy", GameEnums.WeaponCategory.SIDEARM, GameEnums.WeaponSlot.SECONDARY, GameEnums.FireMode.AUTO, 450, 13, 39, 10.0, 1.50, 1.00, 0.85)
	_dmg(frenzy, 20.0, 78.0, 26.0, 22.0, 50.0, 63.0, 21.0, 17.0)
	frenzy.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.58, 0.0), Vector2(0.64, 0.10), Vector2(0.68, -0.12),
		Vector2(0.64, 0.16), Vector2(0.58, -0.18), Vector2(0.54, 0.04),
		Vector2(0.48, 0.0), Vector2(0.42, 0.0), Vector2(0.34, 0.0), Vector2(0.25, 0.0),
		# Maxed out (~5.15 deg) after 12 shots: side-to-side sway
		Vector2(0.0, -0.40), Vector2(0.0, -0.35), Vector2(0.0, 0.35), Vector2(0.0, 0.40),
		Vector2(0.0, 0.40), Vector2(0.0, 0.35), Vector2(0.0, -0.35), Vector2(0.0, -0.40)
	])
	frenzy.recoil_loop_start = 11
	frenzy.first_shot_spread = 0.45
	frenzy.base_spread = 0.55
	frenzy.walk_spread = 0.95
	frenzy.run_spread = 2.40
	frenzy.air_spread = 5.20
	frenzy.spread_per_shot = 0.36
	frenzy.max_fire_spread = 4.20
	frenzy.sound_key = "shot_frenzy"
	frenzy.model_color = Color(0.27, 0.29, 0.27)
	frenzy.accent_color = Color(0.88, 0.68, 0.22)
	frenzy.body_size = Vector3(0.06, 0.10, 0.23)
	frenzy.barrel_length = 0.12
	frenzy.has_mag_box = true
	weapons.append(frenzy)

	var ghost: WeaponResource = _make_w("ghost", "Ghost", GameEnums.WeaponCategory.SIDEARM, GameEnums.WeaponSlot.SECONDARY, GameEnums.FireMode.SEMI, 500, 15, 45, 6.75, 1.50, 0.75, 0.85)
	ghost.is_silenced = true
	_dmg(ghost, 30.0, 105.0, 30.0, 25.0, 50.0, 87.0, 25.0, 21.0)
	ghost.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.48, 0.0), Vector2(0.58, 0.06), Vector2(0.64, -0.08),
		Vector2(0.66, 0.02),
		Vector2(0.0, -0.20), Vector2(0.0, 0.20), Vector2(0.0, 0.20), Vector2(0.0, -0.20)
	])
	ghost.recoil_loop_start = 5
	ghost.first_shot_spread = 0.30
	ghost.base_spread = 0.34
	ghost.walk_spread = 0.85
	ghost.run_spread = 2.50
	ghost.air_spread = 5.40
	ghost.spread_per_shot = 0.38
	ghost.max_fire_spread = 2.80
	ghost.recoil_recovery_speed = 11.0
	ghost.sound_key = "shot_ghost"
	ghost.model_color = Color(0.18, 0.20, 0.24)
	ghost.accent_color = Color(0.55, 0.60, 0.66)
	ghost.body_size = Vector3(0.055, 0.095, 0.25)
	ghost.barrel_length = 0.20
	weapons.append(ghost)

	var sheriff: WeaponResource = _make_w("sheriff", "Sheriff", GameEnums.WeaponCategory.SIDEARM, GameEnums.WeaponSlot.SECONDARY, GameEnums.FireMode.SEMI, 800, 6, 24, 4.0, 2.25, 1.00, 0.80)
	_dmg(sheriff, 30.0, 159.0, 55.0, 46.0, 50.0, 145.0, 50.0, 42.0)
	sheriff.recoil_pattern = PackedVector2Array([
		Vector2(2.1, 0.0), Vector2(2.3, 0.18), Vector2(2.4, -0.18),
		Vector2(0.0, -0.28), Vector2(0.0, 0.28), Vector2(0.0, 0.28), Vector2(0.0, -0.28)
	])
	sheriff.recoil_loop_start = 3
	sheriff.recoil_recovery_speed = 7.4
	sheriff.recoil_reset_delay = 0.24
	sheriff.first_shot_spread = 0.25
	sheriff.base_spread = 0.28
	sheriff.walk_spread = 1.65
	sheriff.run_spread = 4.90
	sheriff.air_spread = 8.40
	sheriff.spread_per_shot = 1.25
	sheriff.max_fire_spread = 5.60
	sheriff.spread_recovery_speed = 5.8
	sheriff.sound_key = "shot_sheriff"
	sheriff.model_color = Color(0.52, 0.56, 0.60)
	sheriff.accent_color = Color(0.18, 0.20, 0.22)
	sheriff.body_size = Vector3(0.07, 0.115, 0.28)
	sheriff.barrel_length = 0.19
	weapons.append(sheriff)

	# === SMGs ===
	var stinger: WeaponResource = _make_w("stinger", "Stinger", GameEnums.WeaponCategory.SMG, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 1100, 20, 60, 16.0, 2.25, 0.75, 0.85)
	_dmg(stinger, 15.0, 67.0, 27.0, 23.0, 50.0, 62.0, 25.0, 21.0)
	stinger.can_ads = true
	stinger.ads_fov = 78.0 # 1.15x zoom
	stinger.ads_burst_count = 4 # 4-round ADS burst
	stinger.ads_burst_interval = 0.068
	stinger.ads_fire_rate_mult = 0.52
	stinger.ads_spread_multiplier = 0.60
	stinger.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.58, 0.0), Vector2(0.68, 0.14), Vector2(0.70, 0.18),
		Vector2(0.68, -0.16), Vector2(0.64, -0.16), Vector2(0.58, 0.0),
		Vector2(0.54, 0.0), Vector2(0.45, 0.0), Vector2(0.40, 0.0), Vector2(0.30, 0.0),
		# Maxed out (~5.55 deg) after 12 shots: side-to-side sway
		Vector2(0.0, -0.45), Vector2(0.0, -0.40), Vector2(0.0, 0.40), Vector2(0.0, 0.45),
		Vector2(0.0, 0.45), Vector2(0.0, 0.40), Vector2(0.0, -0.40), Vector2(0.0, -0.45)
	])
	stinger.recoil_loop_start = 11
	stinger.first_shot_spread = 0.65
	stinger.base_spread = 0.72
	stinger.walk_spread = 1.00
	stinger.run_spread = 2.40
	stinger.air_spread = 5.20
	stinger.spread_per_shot = 0.26
	stinger.max_fire_spread = 3.90
	stinger.sound_key = "shot_stinger"
	stinger.model_color = Color(0.22, 0.23, 0.26)
	stinger.accent_color = Color(0.92, 0.45, 0.22)
	stinger.body_size = Vector3(0.072, 0.125, 0.36)
	stinger.barrel_length = 0.20
	stinger.has_mag_box = true
	weapons.append(stinger)

	var spectre: WeaponResource = _make_w("spectre", "Spectre", GameEnums.WeaponCategory.SMG, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 1600, 30, 90, 13.33, 2.25, 0.75, 0.85)
	spectre.is_silenced = true
	_dmg(spectre, 15.0, 78.0, 26.0, 22.0, 30.0, 66.0, 22.0, 18.0, 60.0, 20.0, 17.0)
	spectre.can_ads = true
	spectre.ads_fov = 78.0 # 1.15x zoom
	spectre.ads_fire_rate_mult = 0.90
	spectre.ads_spread_multiplier = 0.62
	spectre.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.0, 0.0),
		Vector2(0.54, 0.0), Vector2(0.62, 0.08), Vector2(0.66, -0.10),
		Vector2(0.62, 0.14), Vector2(0.56, -0.12), Vector2(0.50, 0.0),
		Vector2(0.46, 0.0), Vector2(0.38, 0.0), Vector2(0.31, 0.0),
		# Maxed out (~4.65 deg) after 12 shots: side-to-side sway
		Vector2(0.0, 0.36), Vector2(0.0, 0.32), Vector2(0.0, -0.32), Vector2(0.0, -0.36),
		Vector2(0.0, -0.36), Vector2(0.0, -0.32), Vector2(0.0, 0.32), Vector2(0.0, 0.36)
	])
	spectre.recoil_loop_start = 11
	spectre.first_shot_spread = 0.40
	spectre.base_spread = 0.45
	spectre.walk_spread = 0.90
	spectre.run_spread = 2.30
	spectre.air_spread = 5.00
	spectre.spread_per_shot = 0.22
	spectre.max_fire_spread = 3.20
	spectre.sound_key = "shot_spectre"
	spectre.model_color = Color(0.24, 0.27, 0.32)
	spectre.accent_color = Color(0.32, 0.72, 0.88)
	spectre.body_size = Vector3(0.075, 0.13, 0.42)
	spectre.barrel_length = 0.30
	spectre.has_stock = true
	spectre.has_mag_box = true
	weapons.append(spectre)

	# === SHOTGUNS ===
	var bucky: WeaponResource = _make_w("bucky", "Bucky", GameEnums.WeaponCategory.SHOTGUN, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.SEMI, 850, 5, 10, 1.1, 2.50, 1.00, 0.75)
	_dmg(bucky, 8.0, 40.0, 20.0, 17.0, 12.0, 26.0, 13.0, 11.0, 18.0, 9.0, 7.0)
	bucky.pellets = 15
	bucky.max_range = 32.0
	bucky.recoil_pattern = PackedVector2Array([Vector2(2.8, 0.0), Vector2(3.0, 0.16)])
	bucky.first_shot_spread = 2.60
	bucky.base_spread = 2.80
	bucky.walk_spread = 0.90
	bucky.run_spread = 2.40
	bucky.air_spread = 5.40
	bucky.sound_key = "shot_bucky"
	bucky.model_color = Color(0.24, 0.23, 0.21)
	bucky.accent_color = Color(0.58, 0.38, 0.22)
	bucky.body_size = Vector3(0.082, 0.12, 0.48)
	bucky.barrel_length = 0.38
	bucky.has_stock = true
	weapons.append(bucky)

	var judge: WeaponResource = _make_w("judge", "Judge", GameEnums.WeaponCategory.SHOTGUN, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 1850, 5, 15, 3.5, 2.20, 1.00, 0.75)
	_dmg(judge, 10.0, 34.0, 17.0, 14.0, 15.0, 20.0, 10.0, 8.0, 14.0, 7.0, 6.0)
	judge.pellets = 12
	judge.max_range = 32.0
	judge.recoil_pattern = PackedVector2Array([
		Vector2(1.9, 0.0), Vector2(2.2, 0.20), Vector2(2.2, -0.20),
		Vector2(0.0, -0.25), Vector2(0.0, 0.25)
	])
	judge.recoil_loop_start = 3
	judge.first_shot_spread = 2.25
	judge.base_spread = 2.45
	judge.walk_spread = 1.00
	judge.run_spread = 2.80
	judge.air_spread = 5.80
	judge.sound_key = "shot_judge"
	judge.model_color = Color(0.26, 0.26, 0.29)
	judge.accent_color = Color(0.75, 0.30, 0.22)
	judge.body_size = Vector3(0.088, 0.135, 0.50)
	judge.barrel_length = 0.36
	judge.has_stock = true
	judge.has_mag_box = true
	weapons.append(judge)

	# === RIFLES ===
	var bulldog: WeaponResource = _make_w("bulldog", "Bulldog", GameEnums.WeaponCategory.RIFLE, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.BURST, 2050, 24, 72, 4.2, 2.50, 1.00, 0.80)
	_dmg(bulldog, 50.0, 115.0, 35.0, 29.0, 120.0, 115.0, 35.0, 29.0)
	bulldog.burst_count = 3 # Always 3-round burst
	bulldog.burst_interval = 0.068
	bulldog.can_ads = true
	bulldog.ads_fov = 72.0 # 1.25x zoom
	bulldog.ads_burst_count = 3 # 3-round ADS burst
	bulldog.ads_burst_interval = 0.068
	bulldog.ads_fire_rate_mult = 1.0
	bulldog.ads_spread_multiplier = 0.42
	bulldog.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.0, 0.0),
		Vector2(0.66, 0.0), Vector2(0.74, 0.10), Vector2(0.78, -0.12),
		Vector2(0.78, 0.18), Vector2(0.72, -0.16), Vector2(0.62, 0.0),
		Vector2(0.56, 0.0), Vector2(0.52, 0.0), Vector2(0.42, 0.0),
		# Maxed out (~5.80 deg) after 12 shots: side-to-side sway
		Vector2(0.0, -0.42), Vector2(0.0, -0.36), Vector2(0.0, 0.36), Vector2(0.0, 0.42),
		Vector2(0.0, 0.42), Vector2(0.0, 0.36), Vector2(0.0, -0.36), Vector2(0.0, -0.42)
	])
	bulldog.recoil_loop_start = 11
	bulldog.first_shot_spread = 0.30
	bulldog.base_spread = 0.34
	bulldog.walk_spread = 1.65
	bulldog.run_spread = 4.60
	bulldog.air_spread = 8.40
	bulldog.spread_per_shot = 0.26
	bulldog.max_fire_spread = 3.40
	bulldog.sound_key = "shot_bulldog"
	bulldog.model_color = Color(0.24, 0.27, 0.25)
	bulldog.accent_color = Color(0.58, 0.65, 0.52)
	bulldog.body_size = Vector3(0.075, 0.135, 0.48)
	bulldog.barrel_length = 0.34
	bulldog.has_stock = true
	bulldog.has_mag_box = true
	weapons.append(bulldog)

	var guardian: WeaponResource = _make_w("guardian", "Guardian", GameEnums.WeaponCategory.RIFLE, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.SEMI, 2250, 12, 36, 5.25, 2.50, 1.00, 0.80)
	_dmg(guardian, 50.0, 195.0, 65.0, 49.0, 120.0, 195.0, 65.0, 49.0)
	guardian.can_ads = true
	guardian.ads_fov = 60.0 # 1.5x zoom
	guardian.ads_fire_rate_mult = 0.85
	guardian.ads_spread_multiplier = 0.08
	guardian.recoil_pattern = PackedVector2Array([
		Vector2(1.35, 0.0), Vector2(1.55, 0.10), Vector2(1.60, -0.10),
		Vector2(0.0, -0.24), Vector2(0.0, 0.24), Vector2(0.0, 0.24), Vector2(0.0, -0.24)
	])
	guardian.recoil_loop_start = 3
	guardian.first_shot_spread = 0.10
	guardian.base_spread = 0.14
	guardian.walk_spread = 1.90
	guardian.run_spread = 5.40
	guardian.air_spread = 9.00
	guardian.spread_per_shot = 0.55
	guardian.max_fire_spread = 3.40
	guardian.sound_key = "shot_guardian"
	guardian.model_color = Color(0.26, 0.28, 0.24)
	guardian.accent_color = Color(0.84, 0.72, 0.34)
	guardian.body_size = Vector3(0.076, 0.138, 0.56)
	guardian.barrel_length = 0.44
	guardian.has_stock = true
	guardian.has_mag_box = true
	weapons.append(guardian)

	var phantom: WeaponResource = _make_w("phantom", "Phantom", GameEnums.WeaponCategory.RIFLE, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 2900, 30, 90, 11.0, 2.50, 1.00, 0.80)
	phantom.is_silenced = true
	_dmg(phantom, 15.0, 156.0, 39.0, 33.0, 30.0, 140.0, 35.0, 30.0, 124.0, 31.0, 26.0)
	phantom.can_ads = true
	phantom.ads_fov = 72.0 # 1.25x zoom
	phantom.ads_fire_rate_mult = 0.90
	phantom.ads_spread_multiplier = 0.45
	phantom.recoil_pattern = PackedVector2Array([
		# Light first-shot kick (0.25 deg), then flat through shot 5
		Vector2(0.25, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0),
		# Shots 6..12 climb smoothly to ~5.65 deg max
		Vector2(0.70, 0.0), Vector2(0.84, 0.08), Vector2(0.90, 0.16), Vector2(0.88, -0.14),
		Vector2(0.80, -0.10), Vector2(0.70, 0.0), Vector2(0.58, 0.0),
		# Maxed out after 12 shots: pure side-to-side sway (zero net drift)
		Vector2(0.0, 0.36), Vector2(0.0, 0.36), Vector2(0.0, 0.28),
		Vector2(0.0, -0.28), Vector2(0.0, -0.36), Vector2(0.0, -0.36),
		Vector2(0.0, -0.36), Vector2(0.0, -0.36), Vector2(0.0, -0.28),
		Vector2(0.0, 0.28), Vector2(0.0, 0.36), Vector2(0.0, 0.36)
	])
	phantom.recoil_loop_start = 11
	phantom.recoil_recovery_speed = 9.0
	phantom.recoil_reset_delay = 0.16
	phantom.first_shot_spread = 0.20
	phantom.base_spread = 0.22
	phantom.walk_spread = 1.65
	phantom.run_spread = 5.00
	phantom.air_spread = 8.80
	phantom.spread_per_shot = 0.22
	phantom.max_fire_spread = 3.00
	phantom.spread_recovery_speed = 8.0
	phantom.sound_key = "shot_phantom"
	phantom.model_color = Color(0.18, 0.21, 0.26)
	phantom.accent_color = Color(0.42, 0.64, 0.90)
	phantom.body_size = Vector3(0.075, 0.14, 0.54)
	phantom.barrel_length = 0.44
	phantom.has_stock = true
	phantom.has_mag_box = true
	weapons.append(phantom)

	var vandal: WeaponResource = _make_w("vandal", "Vandal", GameEnums.WeaponCategory.RIFLE, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 2900, 25, 75, 9.75, 2.50, 1.00, 0.80)
	_dmg(vandal, 50.0, 160.0, 40.0, 34.0, 120.0, 160.0, 40.0, 34.0)
	vandal.can_ads = true
	vandal.ads_fov = 72.0 # 1.25x zoom
	vandal.ads_fire_rate_mult = 0.90
	vandal.ads_spread_multiplier = 0.45
	vandal.recoil_pattern = PackedVector2Array([
		# Light first-shot kick (0.35 deg), then flat through shot 3
		Vector2(0.35, 0.0), Vector2(0.0, 0.0),
		# Shots 4..12 climb smoothly to ~7.85 deg max
		Vector2(0.84, 0.0), Vector2(0.98, -0.08), Vector2(1.06, 0.12), Vector2(1.06, 0.22),
		Vector2(0.98, 0.24), Vector2(0.84, -0.22), Vector2(0.68, -0.28), Vector2(0.56, 0.0),
		Vector2(0.50, 0.0),
		# Maxed out after 12 shots: pure side-to-side sway (zero net drift)
		Vector2(0.0, -0.45), Vector2(0.0, -0.45), Vector2(0.0, -0.35),
		Vector2(0.0, 0.35), Vector2(0.0, 0.45), Vector2(0.0, 0.45),
		Vector2(0.0, 0.45), Vector2(0.0, 0.45), Vector2(0.0, 0.35),
		Vector2(0.0, -0.35), Vector2(0.0, -0.45), Vector2(0.0, -0.45)
	])
	vandal.recoil_loop_start = 11
	vandal.recoil_recovery_speed = 7.6
	vandal.recoil_reset_delay = 0.19
	vandal.first_shot_spread = 0.25
	vandal.base_spread = 0.28
	vandal.walk_spread = 1.90
	vandal.run_spread = 5.40
	vandal.air_spread = 9.20
	vandal.spread_per_shot = 0.29
	vandal.max_fire_spread = 3.80
	vandal.spread_recovery_speed = 7.0
	vandal.sound_key = "shot_vandal"
	vandal.model_color = Color(0.22, 0.20, 0.19)
	vandal.accent_color = Color(0.90, 0.42, 0.24)
	vandal.body_size = Vector3(0.08, 0.145, 0.54)
	vandal.barrel_length = 0.40
	vandal.has_stock = true
	vandal.has_mag_box = true
	weapons.append(vandal)

	# === SNIPER RIFLES ===
	var marshal: WeaponResource = _make_w("marshal", "Marshal", GameEnums.WeaponCategory.SNIPER, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.SEMI, 950, 5, 15, 1.5, 2.50, 1.25, 0.80)
	_dmg(marshal, 50.0, 202.0, 101.0, 85.0, 120.0, 202.0, 101.0, 85.0)
	marshal.can_ads = true
	marshal.has_scope = true
	marshal.ads_fov = 26.0 # 3.5x zoom
	marshal.ads_fire_rate_mult = 0.80
	marshal.ads_spread_multiplier = 0.02
	marshal.recoil_pattern = PackedVector2Array([Vector2(2.4, 0.0)])
	marshal.first_shot_spread = 1.20 # Accurate quick hipfire feel
	marshal.base_spread = 1.40
	marshal.walk_spread = 2.40
	marshal.run_spread = 6.20
	marshal.air_spread = 9.80
	marshal.sound_key = "shot_marshal"
	marshal.model_color = Color(0.25, 0.27, 0.30)
	marshal.accent_color = Color(0.38, 0.78, 0.68)
	marshal.body_size = Vector3(0.072, 0.13, 0.62)
	marshal.barrel_length = 0.56
	marshal.has_stock = true
	marshal.has_scope_mesh = true
	weapons.append(marshal)

	var outlaw: WeaponResource = _make_w("outlaw", "Outlaw", GameEnums.WeaponCategory.SNIPER, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.SEMI, 2400, 2, 10, 2.75, 2.30, 1.25, 0.78)
	_dmg(outlaw, 50.0, 238.0, 140.0, 119.0, 120.0, 238.0, 140.0, 119.0)
	outlaw.can_ads = true
	outlaw.has_scope = true
	outlaw.ads_fov = 26.0 # 3.5x zoom
	outlaw.ads_spread_multiplier = 0.02
	outlaw.recoil_pattern = PackedVector2Array([Vector2(3.0, 0.0), Vector2(3.2, 0.14)])
	outlaw.first_shot_spread = 2.80
	outlaw.base_spread = 3.20
	outlaw.walk_spread = 3.00
	outlaw.run_spread = 7.20
	outlaw.air_spread = 10.60
	outlaw.sound_key = "shot_outlaw"
	outlaw.model_color = Color(0.22, 0.21, 0.23)
	outlaw.accent_color = Color(0.84, 0.44, 0.28)
	outlaw.body_size = Vector3(0.088, 0.145, 0.66)
	outlaw.barrel_length = 0.58
	outlaw.has_stock = true
	outlaw.has_scope_mesh = true
	weapons.append(outlaw)

	var operator: WeaponResource = _make_w("operator", "Operator", GameEnums.WeaponCategory.SNIPER, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.SEMI, 4700, 5, 10, 0.60, 3.70, 1.50, 0.74)
	_dmg(operator, 50.0, 255.0, 150.0, 120.0, 120.0, 255.0, 150.0, 120.0)
	operator.can_ads = true
	operator.has_scope = true
	operator.ads_fov = 36.0 # 2.5x zoom
	operator.secondary_zoom_fov = 18.0 # 5.0x dual zoom!
	operator.ads_fire_rate_mult = 1.0
	operator.ads_spread_multiplier = 0.01
	operator.recoil_pattern = PackedVector2Array([Vector2(4.2, 0.0)])
	operator.recoil_recovery_speed = 4.6
	operator.first_shot_spread = 4.50
	operator.base_spread = 4.80
	operator.walk_spread = 3.80
	operator.run_spread = 8.40
	operator.air_spread = 12.00
	operator.sound_key = "shot_operator"
	operator.model_color = Color(0.17, 0.19, 0.22)
	operator.accent_color = Color(0.92, 0.74, 0.24)
	operator.body_size = Vector3(0.092, 0.155, 0.74)
	operator.barrel_length = 0.68
	operator.has_stock = true
	operator.has_mag_box = true
	operator.has_scope_mesh = true
	weapons.append(operator)

	# === HEAVY (MACHINE GUNS) ===
	var ares: WeaponResource = _make_w("ares", "Ares", GameEnums.WeaponCategory.HEAVY, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 1600, 50, 100, 13.0, 3.25, 1.25, 0.75)
	_dmg(ares, 30.0, 72.0, 30.0, 25.0, 50.0, 67.0, 28.0, 23.0)
	ares.can_ads = true
	ares.ads_fov = 78.0
	ares.ads_spread_multiplier = 0.55
	ares.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.0, 0.0),
		Vector2(0.64, 0.0), Vector2(0.72, 0.14), Vector2(0.76, -0.16),
		Vector2(0.70, 0.18), Vector2(0.64, -0.16), Vector2(0.58, 0.0),
		Vector2(0.54, 0.0), Vector2(0.48, 0.0), Vector2(0.39, 0.0),
		# Maxed out (~5.45 deg) after 12 shots: side-to-side sway
		Vector2(0.0, 0.42), Vector2(0.0, 0.40), Vector2(0.0, -0.40), Vector2(0.0, -0.42),
		Vector2(0.0, -0.42), Vector2(0.0, -0.40), Vector2(0.0, 0.40), Vector2(0.0, 0.42)
	])
	ares.recoil_loop_start = 11
	ares.first_shot_spread = 0.70
	ares.base_spread = 0.75
	ares.walk_spread = 1.60
	ares.run_spread = 4.80
	ares.air_spread = 8.80
	ares.spread_per_shot = 0.18
	ares.max_fire_spread = 3.20
	ares.sound_key = "shot_ares"
	ares.model_color = Color(0.26, 0.28, 0.32)
	ares.accent_color = Color(0.58, 0.66, 0.74)
	ares.body_size = Vector3(0.095, 0.15, 0.58)
	ares.barrel_length = 0.44
	ares.has_stock = true
	ares.has_mag_box = true
	weapons.append(ares)

	var odin: WeaponResource = _make_w("odin", "Odin", GameEnums.WeaponCategory.HEAVY, GameEnums.WeaponSlot.PRIMARY, GameEnums.FireMode.AUTO, 3200, 100, 200, 15.6, 5.00, 1.25, 0.72)
	_dmg(odin, 30.0, 95.0, 38.0, 32.0, 50.0, 77.0, 31.0, 26.0)
	odin.can_ads = true
	odin.ads_fov = 78.0
	odin.ads_spread_multiplier = 0.50
	odin.recoil_pattern = PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.0, 0.0),
		Vector2(0.66, 0.0), Vector2(0.75, -0.16), Vector2(0.78, 0.18),
		Vector2(0.72, -0.20), Vector2(0.66, 0.18), Vector2(0.62, 0.0),
		Vector2(0.56, 0.0), Vector2(0.48, 0.0), Vector2(0.42, 0.0),
		# Maxed out (~5.65 deg) after 12 shots: side-to-side sway
		Vector2(0.0, -0.46), Vector2(0.0, -0.42), Vector2(0.0, 0.42), Vector2(0.0, 0.46),
		Vector2(0.0, 0.46), Vector2(0.0, 0.42), Vector2(0.0, -0.42), Vector2(0.0, -0.46)
	])
	odin.recoil_loop_start = 11
	odin.first_shot_spread = 0.78
	odin.base_spread = 0.80
	odin.walk_spread = 1.75
	odin.run_spread = 5.20
	odin.air_spread = 9.20
	odin.spread_per_shot = 0.15
	odin.max_fire_spread = 3.40
	odin.sound_key = "shot_odin"
	odin.model_color = Color(0.20, 0.21, 0.25)
	odin.accent_color = Color(0.88, 0.54, 0.22)
	odin.body_size = Vector3(0.11, 0.17, 0.66)
	odin.barrel_length = 0.48
	odin.has_stock = true
	odin.has_mag_box = true
	weapons.append(odin)

	# === MELEE ===
	var knife: WeaponResource = _make_w("knife", "Tactical Knife", GameEnums.WeaponCategory.MELEE, GameEnums.WeaponSlot.MELEE, GameEnums.FireMode.MELEE, 0, 0, 0, 2.0, 0.0, 0.45, 1.0)
	_dmg(knife, 50.0, 75.0, 50.0, 50.0, 50.0, 75.0, 50.0, 50.0)
	knife.max_range = 2.4
	knife.alt_melee_damage = 75.0
	knife.alt_melee_backstab_damage = 150.0
	knife.alt_melee_cooldown = 1.0
	knife.recoil_pattern = PackedVector2Array([Vector2(0.0, 0.0)])
	knife.first_shot_spread = 0.0
	knife.base_spread = 0.0
	knife.walk_spread = 0.0
	knife.run_spread = 0.0
	knife.air_spread = 0.0
	knife.spread_per_shot = 0.0
	knife.sound_key = "melee"
	knife.model_color = Color(0.72, 0.76, 0.80)
	knife.accent_color = Color(0.18, 0.20, 0.22)
	knife.body_size = Vector3(0.025, 0.045, 0.26)
	knife.barrel_length = 0.0
	knife.is_blade = true
	weapons.append(knife)

	for w: WeaponResource in weapons:
		var path: String = "res://resources/weapons/%s.tres" % w.id
		var err: Error = ResourceSaver.save(w, path)
		if err != OK:
			push_error("Failed to save %s (%d)" % [path, err])
		else:
			print("Saved %s" % path)
	quit(0)
