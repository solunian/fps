extends Node

var _streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _gun_variants: Dictionary = {}
var _gun_rr_idx: Dictionary = {}
var _gun_meta: Dictionary = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d_idx: int = 0
var _pool_2d_idx: int = 0
var _music_players: Array[AudioStreamPlayer] = []
var _music_active_idx: int = 0
var _music_track: String = ""
var _music_tween: Tween = null
var _noise_listeners: Array[Callable] = []
var _ui_sfx_built: bool = false
var _core_sfx_built: bool = false
var _gun_keys_pending: Array[String] = []

const POOL_3D_SIZE: int = 32
const POOL_2D_SIZE: int = 16
const GUN_VARIANTS: int = 3
const MUSIC_DEFAULT_DB: float = -12.0
const MUSIC_PREROUND_DB: float = -14.5

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_sfx_bus()
	_ensure_music_bus()
	_build_pools()
	_build_music_players()
	_gun_keys_pending.clear()
	for key: String in ProceduralAudio.get_gunshot_keys():
		if not LEGACY_GUN_ALIASES.has(key):
			_gun_keys_pending.append(key)

func _ensure_sfx_bus() -> void:
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx == -1:
		AudioServer.add_bus()
		sfx_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")
	if sfx_idx < 0:
		return
	# Subtle room/courtyard air reverb so footsteps, reloads, and shots sit naturally in space
	var has_reverb: bool = false
	var lim: AudioEffectHardLimiter = null
	for i: int in range(AudioServer.get_bus_effect_count(sfx_idx)):
		var eff: AudioEffect = AudioServer.get_bus_effect(sfx_idx, i)
		if eff is AudioEffectReverb:
			has_reverb = true
		elif eff is AudioEffectHardLimiter:
			lim = eff as AudioEffectHardLimiter
	if not has_reverb and ClassDB.class_exists("AudioEffectReverb"):
		var rev: AudioEffectReverb = AudioEffectReverb.new()
		rev.room_size = 0.28
		rev.damping = 0.68
		rev.spread = 0.72
		rev.dry = 1.0
		rev.wet = 0.08
		rev.hipass = 0.12
		AudioServer.add_bus_effect(sfx_idx, rev)
	# Gentle transparent hard limiter on SFX bus so stacked gunfire, blast & chimes never clip
	if lim == null and ClassDB.class_exists("AudioEffectHardLimiter"):
		lim = AudioEffectHardLimiter.new()
		AudioServer.add_bus_effect(sfx_idx, lim)
	if lim != null:
		lim.pre_gain_db = 0.0
		lim.ceiling_db = -1.0
		lim.release = 0.10

func _ensure_music_bus() -> void:
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx == -1:
		AudioServer.add_bus()
		music_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(music_idx, "Music")
		AudioServer.set_bus_send(music_idx, "Master")

func _build_music_players() -> void:
	for _i: int in range(2):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -80.0
		add_child(p)
		_music_players.append(p)

const LEGACY_GUN_ALIASES: Dictionary = {
	"shot_pistol": "shot_classic",
	"shot_heavy_pistol": "shot_sheriff",
	"shot_smg": "shot_stinger",
	"shot_shotgun": "shot_bucky",
	"shot_rifle": "shot_bulldog",
	"shot_silenced": "shot_phantom",
	"shot_heavy_rifle": "shot_vandal",
	"shot_sniper": "shot_operator",
}

func get_menu_music_keys() -> Array[String]:
	return [
		"lobby",
		"mode_competitive",
		"mode_quickplay",
		"mode_skirmish",
		"mode_deathmatch",
		"mode_practice",
	]

func get_gunshot_preload_keys() -> Array[String]:
	var keys: Array[String] = []
	for key: String in ProceduralAudio.get_gunshot_keys():
		if not LEGACY_GUN_ALIASES.has(key):
			keys.append(key)
	return keys

func preload_ui_sfx() -> void:
	if _ui_sfx_built or DisplayServer.get_name() == "headless":
		return
	_ui_sfx_built = true
	_streams["ui_click"] = ProceduralAudio.generate_ui_click()
	_streams["buy_open"] = ProceduralAudio.generate_buy_open()
	_streams["buy_close"] = ProceduralAudio.generate_buy_close()
	_streams["buy_hover"] = ProceduralAudio.generate_buy_hover()
	_streams["buy_weapon"] = ProceduralAudio.generate_buy_weapon()
	_streams["buy_armor"] = ProceduralAudio.generate_buy_armor()
	_streams["buy_utility"] = ProceduralAudio.generate_buy_utility()
	_streams["buy_refund"] = ProceduralAudio.generate_buy_refund()
	_streams["buy_error"] = ProceduralAudio.generate_buy_error()
	_streams["buy_request"] = ProceduralAudio.generate_buy_request()

func preload_music_track(track_key: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_music_stream(track_key)

func preload_gunshot_key(key: String) -> void:
	if DisplayServer.get_name() == "headless" or LEGACY_GUN_ALIASES.has(key) or _gun_variants.has(key):
		return
	var variants: Array[AudioStream] = []
	for v: int in range(GUN_VARIANTS):
		var st: AudioStreamWAV = ProceduralAudio.generate_gunshot_by_key(key, v)
		if st != null:
			variants.append(st)
	if not variants.is_empty():
		_gun_variants[key] = variants
		_gun_rr_idx[key] = 0
		_streams[key] = variants[0]
	_gun_meta[key] = ProceduralAudio.get_gunshot_mix_meta(key)
	for legacy_key: String in LEGACY_GUN_ALIASES.keys():
		if LEGACY_GUN_ALIASES[legacy_key] == key:
			if _gun_variants.has(key):
				_gun_variants[legacy_key] = _gun_variants[key]
				_gun_rr_idx[legacy_key] = 0
				_streams[legacy_key] = _streams[key]
			if _gun_meta.has(key):
				_gun_meta[legacy_key] = _gun_meta[key]

func preload_core_sfx() -> void:
	if _core_sfx_built or DisplayServer.get_name() == "headless":
		return
	_core_sfx_built = true
	preload_ui_sfx()
	_streams["melee"] = ProceduralAudio.generate_melee_swing()
	_streams["melee_heavy"] = ProceduralAudio.generate_melee_heavy()
	_streams["reload"] = ProceduralAudio.generate_reload()
	_streams["switch"] = ProceduralAudio.generate_switch()
	_streams["footstep_0"] = ProceduralAudio.generate_footstep(101)
	_streams["footstep_1"] = ProceduralAudio.generate_footstep(202)
	_streams["footstep_2"] = ProceduralAudio.generate_footstep(307)
	_streams["footstep_3"] = ProceduralAudio.generate_footstep(419)
	_streams["land"] = ProceduralAudio.generate_land()
	_streams["impact"] = ProceduralAudio.generate_impact()
	_streams["hit_body"] = ProceduralAudio.generate_hit_confirm(false)
	_streams["hit_head"] = ProceduralAudio.generate_hit_confirm(true)
	_streams["kill"] = ProceduralAudio.generate_kill_chime(1)
	_streams["kill_1"] = ProceduralAudio.generate_kill_chime(1)
	_streams["kill_2"] = ProceduralAudio.generate_kill_chime(2)
	_streams["kill_3"] = ProceduralAudio.generate_kill_chime(3)
	_streams["kill_4"] = ProceduralAudio.generate_kill_chime(4)
	_streams["kill_5"] = ProceduralAudio.generate_kill_chime(5)
	_streams["kill_6"] = ProceduralAudio.generate_kill_chime(6)
	_streams["obj_beep"] = ProceduralAudio.generate_obj_beep(1320.0, 0.09, 0.62)
	_streams["obj_tick"] = ProceduralAudio.generate_obj_beep(680.0, 0.065, 0.44)
	_streams["obj_plant_start"] = ProceduralAudio.generate_obj_plant_start()
	_streams["obj_planted"] = ProceduralAudio.generate_obj_planted()
	_streams["obj_defuse_start"] = ProceduralAudio.generate_obj_defuse_start()
	_streams["obj_half_defuse"] = ProceduralAudio.generate_obj_half_defuse()
	_streams["obj_defused"] = ProceduralAudio.generate_obj_defused()
	_streams["obj_explode"] = ProceduralAudio.generate_obj_explosion()
	_streams["smoke_pop"] = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.SMOKE)
	_streams["flash_pop"] = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.FLASH)
	_streams["disrupt_pop"] = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.DISRUPT)
	_streams["molly_pop"] = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.MOLLY)
	_streams["heal_cast"] = ProceduralAudio.generate_utility_pop(GameEnums.UtilityType.HEAL)
	_streams["round_start"] = ProceduralAudio.generate_round_start()
	_streams["round_win"] = ProceduralAudio.generate_round_banner(true)
	_streams["round_loss"] = ProceduralAudio.generate_round_banner(false)

func _build_streams() -> void:
	for key: String in get_gunshot_preload_keys():
		preload_gunshot_key(key)
	preload_core_sfx()
	preload_music_track("lobby")
	preload_music_track("preround")

func _build_pools() -> void:
	for _i: int in range(POOL_3D_SIZE):
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.max_distance = 65.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		p.unit_size = 4.5
		p.attenuation_filter_cutoff_hz = 4800.0
		p.attenuation_filter_db = -18.0
		add_child(p)
		_pool_3d.append(p)
	for _i: int in range(POOL_2D_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool_2d.append(p)

func _compute_occlusion_factor(world_pos: Vector3) -> float:
	# Returns 1.0 when unobstructed, ~0.35 when blocked by a solid world wall
	var vp: Viewport = get_viewport()
	if vp == null:
		return 1.0
	var cam: Camera3D = vp.get_camera_3d()
	if cam == null or not is_instance_valid(cam):
		return 1.0
	var from_pos: Vector3 = cam.global_position
	var dist_sq: float = from_pos.distance_squared_to(world_pos)
	if dist_sq < 2.25:
		return 1.0
	var w3d: World3D = cam.get_world_3d()
	if w3d == null:
		return 1.0
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
	if space == null:
		return 1.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pos, world_pos)
	q.collision_mask = GameEnums.LAYER_WORLD
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit: Dictionary = space.intersect_ray(q)
	return 0.42 if not hit.is_empty() else 1.0

func _apply_3d_spatial(p: AudioStreamPlayer3D, world_pos: Vector3, volume_db: float, max_dist: float, use_occlusion: bool = true) -> void:
	p.global_position = world_pos
	p.max_distance = maxf(4.0, max_dist)
	var occ: float = _compute_occlusion_factor(world_pos) if use_occlusion else 1.0
	if occ < 0.99:
		p.volume_db = clampf(volume_db - 6.5, -48.0, 6.0)
		p.attenuation_filter_cutoff_hz = 1350.0
		p.attenuation_filter_db = -24.0
	else:
		p.volume_db = clampf(volume_db, -48.0, 6.0)
		p.attenuation_filter_cutoff_hz = 5200.0
		p.attenuation_filter_db = -16.0

static func get_music_key_for_mode(mode_id: int) -> String:
	match mode_id:
		GameEnums.GameModeType.COMPETITIVE:
			return "mode_competitive"
		GameEnums.GameModeType.QUICK_PLAY:
			return "mode_quickplay"
		GameEnums.GameModeType.SKIRMISH:
			return "mode_skirmish"
		GameEnums.GameModeType.DEATHMATCH:
			return "mode_deathmatch"
		GameEnums.GameModeType.PRACTICE:
			return "mode_practice"
		_:
			return "lobby"

func _ensure_music_stream(track_key: String) -> AudioStream:
	if _music_streams.has(track_key):
		return _music_streams[track_key] as AudioStream
	var st: AudioStreamWAV = null
	if track_key == "lobby":
		st = ProceduralAudio.generate_lobby_music()
	elif track_key == "preround":
		st = ProceduralAudio.generate_preround_music()
	elif track_key.begins_with("mode_"):
		st = ProceduralAudio.generate_mode_music(track_key)
	if st != null:
		_music_streams[track_key] = st
	return st

func play_mode_music(mode_id: int, fade_s: float = 0.65) -> void:
	play_music(get_music_key_for_mode(mode_id), fade_s)

func play_music(track_key: String, fade_s: float = 0.8) -> void:
	if DisplayServer.get_name() == "headless" or _music_players.size() < 2:
		return
	if _music_track == track_key and _music_players[_music_active_idx].playing:
		return
	var st: AudioStream = _ensure_music_stream(track_key)
	if st == null:
		return
	var target_db: float = MUSIC_PREROUND_DB if track_key == "preround" else MUSIC_DEFAULT_DB
	var next_idx: int = 1 - _music_active_idx
	var cur_p: AudioStreamPlayer = _music_players[_music_active_idx]
	var next_p: AudioStreamPlayer = _music_players[next_idx]
	_music_track = track_key
	_music_active_idx = next_idx
	next_p.stream = st
	next_p.volume_db = -48.0
	next_p.play()
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	_music_tween.tween_property(next_p, "volume_db", target_db, maxf(0.05, fade_s))
	if cur_p.playing:
		_music_tween.tween_property(cur_p, "volume_db", -48.0, maxf(0.05, fade_s))
		_music_tween.chain().tween_callback(func() -> void:
			if cur_p != _music_players[_music_active_idx]:
				cur_p.stop()
		)

func stop_music(fade_s: float = 0.6) -> void:
	_music_track = ""
	if _music_players.is_empty():
		return
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_parallel(true)
	for p: AudioStreamPlayer in _music_players:
		if p.playing:
			_music_tween.tween_property(p, "volume_db", -48.0, maxf(0.05, fade_s))
	_music_tween.chain().tween_callback(func() -> void:
		if _music_track.is_empty():
			for p: AudioStreamPlayer in _music_players:
				p.stop()
	)

func register_noise_listener(cb: Callable) -> void:
	if not _noise_listeners.has(cb):
		_noise_listeners.append(cb)

func unregister_noise_listener(cb: Callable) -> void:
	_noise_listeners.erase(cb)

func emit_noise(source_pos: Vector3, radius: float, source_peer_id: int, source_team: int, kind: String) -> void:
	if _noise_listeners.is_empty():
		return
	for i: int in range(_noise_listeners.size() - 1, -1, -1):
		var cb: Callable = _noise_listeners[i]
		if cb.is_valid():
			cb.call(source_pos, radius, source_peer_id, source_team, kind)
		else:
			_noise_listeners.remove_at(i)

func _pick_gun_stream(key: String) -> AudioStream:
	if _gun_variants.has(key):
		var variants: Array = _gun_variants[key] as Array
		if not variants.is_empty():
			var idx: int = int(_gun_rr_idx.get(key, 0)) % variants.size()
			_gun_rr_idx[key] = (idx + 1) % variants.size()
			return variants[idx] as AudioStream
	return _streams.get(key, null) as AudioStream

func play_shot_2d(key: String, volume_offset_db: float = 0.0) -> void:
	if _pool_2d.is_empty():
		return
	if not _gun_meta.has(key) and not _gun_variants.has(key):
		play_2d(key, -2.0 + volume_offset_db, randf_range(0.95, 1.05))
		return
	var st: AudioStream = _pick_gun_stream(key)
	if st == null:
		return
	var meta: Dictionary = _gun_meta.get(key, {}) as Dictionary
	var gain_db: float = float(meta.get("gain_2d_db", -1.5)) + volume_offset_db
	var spread: float = maxf(0.0, float(meta.get("pitch_spread", 0.02)))
	var p: AudioStreamPlayer = _pool_2d[_pool_2d_idx]
	_pool_2d_idx = (_pool_2d_idx + 1) % _pool_2d.size()
	p.stream = st
	p.volume_db = clampf(gain_db, -48.0, 6.0)
	p.pitch_scale = clampf(randf_range(1.0 - spread, 1.0 + spread), 0.25, 3.0)
	p.play()

func play_shot_3d(key: String, world_pos: Vector3, volume_offset_db: float = 0.0) -> void:
	if _pool_3d.is_empty():
		return
	if not _gun_meta.has(key) and not _gun_variants.has(key):
		play_3d(key, world_pos, -3.0 + volume_offset_db, randf_range(0.95, 1.05), 65.0)
		return
	var st: AudioStream = _pick_gun_stream(key)
	if st == null:
		return
	var meta: Dictionary = _gun_meta.get(key, {}) as Dictionary
	var gain_db: float = float(meta.get("gain_3d_db", -2.5)) + volume_offset_db
	var max_dist: float = maxf(4.0, float(meta.get("max_dist", 75.0)))
	var spread: float = maxf(0.0, float(meta.get("pitch_spread", 0.025)))
	var p: AudioStreamPlayer3D = _pool_3d[_pool_3d_idx]
	_pool_3d_idx = (_pool_3d_idx + 1) % _pool_3d.size()
	p.stream = st
	p.unit_size = clampf(max_dist * 0.14, 5.0, 14.0)
	_apply_3d_spatial(p, world_pos, gain_db, max_dist, true)
	p.pitch_scale = clampf(randf_range(1.0 - spread, 1.0 + spread), 0.25, 3.0)
	p.play()

func play_2d(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool_2d.is_empty():
		return
	if not _ui_sfx_built and (key == "ui_click" or key.begins_with("buy_")):
		preload_ui_sfx()
	if not _streams.has(key) and not _gun_variants.has(key):
		return
	var st: AudioStream = _pick_gun_stream(key)
	if st == null:
		return
	var p: AudioStreamPlayer = _pool_2d[_pool_2d_idx]
	_pool_2d_idx = (_pool_2d_idx + 1) % _pool_2d.size()
	p.stream = st
	p.volume_db = clampf(volume_db, -48.0, 6.0)
	p.pitch_scale = clampf(pitch, 0.25, 3.0)
	p.play()

func play_kill_streak(streak: int) -> void:
	var s: int = clampi(streak, 1, 6)
	var key: String = "kill_%d" % s
	# Gentle restrained escalation matching the tamer skull indicator
	var gain_db: float = -3.8 + float(s - 1) * 0.25
	play_2d(key, gain_db, 1.0)

func play_3d(key: String, world_pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, max_dist: float = 70.0) -> void:
	if _pool_3d.is_empty() or (not _streams.has(key) and not _gun_variants.has(key)):
		return
	var st: AudioStream = _pick_gun_stream(key)
	if st == null:
		return
	var p: AudioStreamPlayer3D = _pool_3d[_pool_3d_idx]
	_pool_3d_idx = (_pool_3d_idx + 1) % _pool_3d.size()
	p.stream = st
	p.unit_size = clampf(max_dist * 0.12, 2.8, 10.0)
	_apply_3d_spatial(p, world_pos, volume_db, max_dist, true)
	p.pitch_scale = clampf(pitch, 0.25, 3.0)
	p.play()
