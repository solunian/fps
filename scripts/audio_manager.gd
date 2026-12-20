extends Node

var _streams: Dictionary = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d_idx: int = 0
var _pool_2d_idx: int = 0

const POOL_3D_SIZE: int = 24
const POOL_2D_SIZE: int = 12

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_build_streams()
	_build_pools()

func _build_streams() -> void:
	_streams["shot_pistol"] = ProceduralAudio.generate_gunshot(280.0, 26.0, 0.72, 0.18, 120.0)
	_streams["shot_heavy_pistol"] = ProceduralAudio.generate_gunshot(195.0, 17.0, 0.78, 0.28, 85.0)
	_streams["shot_smg"] = ProceduralAudio.generate_gunshot(340.0, 32.0, 0.70, 0.13, 140.0)
	_streams["shot_shotgun"] = ProceduralAudio.generate_gunshot(130.0, 11.5, 0.90, 0.38, 60.0)
	_streams["shot_rifle"] = ProceduralAudio.generate_gunshot(210.0, 20.0, 0.80, 0.22, 95.0)
	_streams["shot_silenced"] = ProceduralAudio.generate_gunshot(320.0, 34.0, 0.58, 0.14, 105.0)
	_streams["shot_heavy_rifle"] = ProceduralAudio.generate_gunshot(170.0, 16.5, 0.84, 0.27, 78.0)
	_streams["shot_sniper"] = ProceduralAudio.generate_gunshot(120.0, 9.0, 0.85, 0.48, 55.0)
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
	_streams["obj_beep"] = ProceduralAudio.generate_beep(1320.0, 0.08, 0.65)
	_streams["obj_tick"] = ProceduralAudio.generate_beep(640.0, 0.06, 0.45)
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
	_streams["round_start"] = ProceduralAudio.generate_beep(523.25, 0.22, 0.45)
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
		p.unit_size = 6.0
		add_child(p)
		_pool_3d.append(p)
	for _i: int in range(POOL_2D_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool_2d.append(p)

func play_2d(key: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if _pool_2d.is_empty() or not _streams.has(key):
		return
	var p: AudioStreamPlayer = _pool_2d[_pool_2d_idx]
	_pool_2d_idx = (_pool_2d_idx + 1) % _pool_2d.size()
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

func play_kill_streak(streak: int) -> void:
	var key: String = "kill_%d" % clampi(streak, 1, 5)
	play_2d(key, -2.5, 1.0)

func play_3d(key: String, world_pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, max_dist: float = 70.0) -> void:
	if _pool_3d.is_empty() or not _streams.has(key):
		return
	var p: AudioStreamPlayer3D = _pool_3d[_pool_3d_idx]
	_pool_3d_idx = (_pool_3d_idx + 1) % _pool_3d.size()
	p.stream = _streams[key]
	p.global_position = world_pos
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.max_distance = max_dist
	p.play()
