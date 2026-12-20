extends Node

var _streams: Dictionary = {}
var _gun_variants: Dictionary = {}
var _gun_rr_idx: Dictionary = {}
var _gun_meta: Dictionary = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d_idx: int = 0
var _pool_2d_idx: int = 0

const POOL_3D_SIZE: int = 32
const POOL_2D_SIZE: int = 16
const GUN_VARIANTS: int = 3

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_sfx_bus()
	_build_streams()
	_build_pools()

func _ensure_sfx_bus() -> void:
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx == -1:
		AudioServer.add_bus()
		sfx_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(sfx_idx, "SFX")
		AudioServer.set_bus_send(sfx_idx, "Master")
	if sfx_idx < 0:
		return
	# Gentle transparent hard limiter on SFX bus so stacked gunfire, blast & chimes never clip
	var lim: AudioEffectHardLimiter = null
	for i: int in range(AudioServer.get_bus_effect_count(sfx_idx)):
		var eff: AudioEffect = AudioServer.get_bus_effect(sfx_idx, i)
		if eff is AudioEffectHardLimiter:
			lim = eff as AudioEffectHardLimiter
			break
	if lim == null and ClassDB.class_exists("AudioEffectHardLimiter"):
		lim = AudioEffectHardLimiter.new()
		AudioServer.add_bus_effect(sfx_idx, lim)
	if lim != null:
		lim.pre_gain_db = 0.0
		lim.ceiling_db = -1.0
		lim.release = 0.10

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

func _build_streams() -> void:
	for key: String in ProceduralAudio.get_gunshot_keys():
		if LEGACY_GUN_ALIASES.has(key):
			continue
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
		var target_key: String = LEGACY_GUN_ALIASES[legacy_key]
		if _gun_variants.has(target_key):
			_gun_variants[legacy_key] = _gun_variants[target_key]
			_gun_rr_idx[legacy_key] = 0
			_streams[legacy_key] = _streams[target_key]
		if _gun_meta.has(target_key):
			_gun_meta[legacy_key] = _gun_meta[target_key]
	_streams["melee"] = ProceduralAudio.generate_melee_swing()
	_streams["melee_heavy"] = ProceduralAudio.generate_melee_heavy()
	_streams["reload"] = ProceduralAudio.generate_reload()
	_streams["switch"] = ProceduralAudio.generate_switch()
	_streams["footstep_0"] = ProceduralAudio.generate_footstep(101)
	_streams["footstep_1"] = ProceduralAudio.generate_footstep(202)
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
	_streams["obj_beep"] = ProceduralAudio.generate_beep(1320.0, 0.08, 0.58)
	_streams["obj_tick"] = ProceduralAudio.generate_beep(640.0, 0.06, 0.42)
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
	_streams["round_start"] = ProceduralAudio.generate_beep(523.25, 0.22, 0.42)
	_streams["round_win"] = ProceduralAudio.generate_round_banner(true)
	_streams["round_loss"] = ProceduralAudio.generate_round_banner(false)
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

func _build_pools() -> void:
	for _i: int in range(POOL_3D_SIZE):
		var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.max_distance = 70.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.unit_size = 9.0
		p.attenuation_filter_cutoff_hz = 7500.0
		p.attenuation_filter_db = -10.0
		add_child(p)
		_pool_3d.append(p)
	for _i: int in range(POOL_2D_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool_2d.append(p)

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
	p.global_position = world_pos
	p.volume_db = clampf(gain_db, -48.0, 6.0)
	p.pitch_scale = clampf(randf_range(1.0 - spread, 1.0 + spread), 0.25, 3.0)
	p.max_distance = max_dist
	p.play()

func play_2d(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool_2d.is_empty() or (not _streams.has(key) and not _gun_variants.has(key)):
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
	p.global_position = world_pos
	p.volume_db = clampf(volume_db, -48.0, 6.0)
	p.pitch_scale = clampf(pitch, 0.25, 3.0)
	p.max_distance = maxf(4.0, max_dist)
	p.play()
