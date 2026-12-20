class_name ProceduralAudio
extends RefCounted

const SAMPLE_RATE: int = 22050
const GUNSHOT_SAMPLE_RATE: int = 44100

static func _make_wav(samples: PackedFloat32Array, sample_rate: int = SAMPLE_RATE) -> AudioStreamWAV:
	var n: int = samples.size()
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 2)
	var prev_x: float = 0.0
	var prev_y: float = 0.0
	# ~22 Hz DC blocker scaled cleanly to sample rate
	var dc_r: float = exp(-TAU * 22.0 / float(sample_rate))
	var edge_fade: int = mini(maxi(12, int(float(sample_rate) * 0.0007)), n / 8)
	for i: int in range(n):
		var raw: float = samples[i]
		var y: float = raw - prev_x + dc_r * prev_y
		prev_x = raw
		prev_y = y
		# Soft tape-style saturation headroom so transients feel punchy, never clipped
		var s: float = tanh(y * 1.04) * 0.94
		if edge_fade > 0:
			if i < edge_fade:
				s *= float(i) / float(edge_fade)
			elif i >= n - edge_fade:
				s *= float(n - 1 - i) / float(edge_fade)
		s = clampf(s, -1.0, 1.0)
		var val: int = int(s * 32767.0)
		if val < 0:
			val += 65536
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	wav.data = data
	return wav

static func _smooth_attack(t: float, attack_s: float) -> float:
	if attack_s <= 0.0001:
		return 1.0
	var u: float = clampf(t / attack_s, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)

static func get_gunshot_keys() -> Array[String]:
	return [
		# Per-weapon (18)
		"shot_classic", "shot_shorty", "shot_frenzy", "shot_ghost", "shot_sheriff",
		"shot_stinger", "shot_spectre", "shot_bucky", "shot_judge",
		"shot_bulldog", "shot_guardian", "shot_phantom", "shot_vandal",
		"shot_marshal", "shot_outlaw", "shot_operator",
		"shot_ares", "shot_odin",
		# Legacy fallbacks (8)
		"shot_pistol", "shot_heavy_pistol", "shot_smg", "shot_shotgun",
		"shot_rifle", "shot_silenced", "shot_heavy_rifle", "shot_sniper",
	]

static func _resolve_gunshot_key(key: String) -> String:
	match key:
		"shot_pistol":
			return "shot_classic"
		"shot_heavy_pistol":
			return "shot_sheriff"
		"shot_smg":
			return "shot_stinger"
		"shot_shotgun":
			return "shot_bucky"
		"shot_rifle":
			return "shot_bulldog"
		"shot_silenced":
			return "shot_phantom"
		"shot_heavy_rifle":
			return "shot_vandal"
		"shot_sniper":
			return "shot_operator"
		_:
			return key

static func get_gunshot_mix_meta(key: String) -> Dictionary:
	var k: String = _resolve_gunshot_key(key)
	match k:
		# Silenced (tighter distance, crisp close punch, quieter 3D)
		"shot_ghost":
			return { "gain_2d_db": -1.8, "gain_3d_db": -5.0, "max_dist": 34.0, "pitch_spread": 0.025 }
		"shot_spectre":
			return { "gain_2d_db": -1.5, "gain_3d_db": -4.2, "max_dist": 38.0, "pitch_spread": 0.025 }
		"shot_phantom":
			return { "gain_2d_db": -1.0, "gain_3d_db": -3.5, "max_dist": 42.0, "pitch_spread": 0.025 }
		# Snipers (huge carry, authoritative punch, tight pitch spread)
		"shot_operator":
			return { "gain_2d_db": 2.8, "gain_3d_db": 2.0, "max_dist": 110.0, "pitch_spread": 0.018 }
		"shot_outlaw":
			return { "gain_2d_db": 2.1, "gain_3d_db": 1.2, "max_dist": 96.0, "pitch_spread": 0.018 }
		"shot_marshal":
			return { "gain_2d_db": 1.5, "gain_3d_db": 0.5, "max_dist": 85.0, "pitch_spread": 0.018 }
		# Shotguns
		"shot_bucky":
			return { "gain_2d_db": 1.8, "gain_3d_db": 0.5, "max_dist": 80.0, "pitch_spread": 0.028 }
		"shot_shorty":
			return { "gain_2d_db": 1.2, "gain_3d_db": 0.0, "max_dist": 72.0, "pitch_spread": 0.028 }
		"shot_judge":
			return { "gain_2d_db": 0.5, "gain_3d_db": -0.5, "max_dist": 68.0, "pitch_spread": 0.028 }
		# Rifles & Heavy
		"shot_guardian":
			return { "gain_2d_db": 1.2, "gain_3d_db": 0.0, "max_dist": 85.0, "pitch_spread": 0.025 }
		"shot_vandal":
			return { "gain_2d_db": 1.0, "gain_3d_db": -0.2, "max_dist": 82.0, "pitch_spread": 0.025 }
		"shot_odin":
			return { "gain_2d_db": 0.8, "gain_3d_db": -0.4, "max_dist": 80.0, "pitch_spread": 0.025 }
		"shot_ares":
			return { "gain_2d_db": -0.2, "gain_3d_db": -1.2, "max_dist": 74.0, "pitch_spread": 0.025 }
		"shot_bulldog":
			return { "gain_2d_db": -0.5, "gain_3d_db": -1.5, "max_dist": 72.0, "pitch_spread": 0.025 }
		# Pistols & SMGs
		"shot_sheriff":
			return { "gain_2d_db": 1.5, "gain_3d_db": 0.4, "max_dist": 82.0, "pitch_spread": 0.024 }
		"shot_classic":
			return { "gain_2d_db": -0.8, "gain_3d_db": -2.0, "max_dist": 60.0, "pitch_spread": 0.032 }
		"shot_stinger":
			return { "gain_2d_db": -1.2, "gain_3d_db": -2.2, "max_dist": 58.0, "pitch_spread": 0.032 }
		"shot_frenzy":
			return { "gain_2d_db": -1.5, "gain_3d_db": -2.6, "max_dist": 55.0, "pitch_spread": 0.032 }
		_:
			return { "gain_2d_db": 0.0, "gain_3d_db": -1.0, "max_dist": 70.0, "pitch_spread": 0.026 }

static func generate_gunshot_by_key(key: String, seed_offset: int = 0) -> AudioStreamWAV:
	var k: String = _resolve_gunshot_key(key)
	var base_seed: int = 1001
	# Default profile (Bulldog-like tactical carbine)
	var dur: float = 0.36
	var attack_s: float = 0.00045
	var nwave_ms: float = 1.25
	var nwave_gain: float = 0.55
	var crack_fc: float = 3500.0
	var crack_gain: float = 0.94
	var crack_decay: float = 78.0
	var air_edge_gain: float = 0.36
	var bark_fc: float = 1420.0
	var bark_gain: float = 0.88
	var bark_decay: float = 28.0
	var bark_q_damp: float = 0.92
	var blast_fc_hi: float = 3900.0
	var blast_fc_lo: float = 340.0
	var blast_fc_decay: float = 22.0
	var blast_drive: float = 2.7
	var blast_bias: float = 0.32
	var blast_gain: float = 0.96
	var blast_decay: float = 18.5
	var sub_hi: float = 122.0
	var sub_lo: float = 52.0
	var sub_gain: float = 0.72
	var sub_decay: float = 28.0
	var rumble_fc: float = 165.0
	var rumble_gain: float = 0.58
	var rumble_decay: float = 16.0
	var is_silenced: bool = false
	var vent_fc: float = 3800.0
	var vent_gain: float = 0.0
	var vent_decay: float = 36.0
	var scatter_amt: float = 0.0
	var tail_mix: float = 0.30
	var tail_decay: float = 8.5
	var target_rms: float = 0.24
	var drive_out: float = 1.32
	# Mechanical noise action cues (time_s, fc_hz, gain, width_inv_s)
	var mech1_t: float = 0.024
	var mech1_fc: float = 2400.0
	var mech1_gain: float = 0.26
	var mech1_w: float = 155.0
	var mech2_t: float = -1.0
	var mech2_fc: float = 2900.0
	var mech2_gain: float = 0.0
	var mech2_w: float = 135.0
	var mech3_t: float = -1.0
	var mech3_fc: float = 2200.0
	var mech3_gain: float = 0.0
	var mech3_w: float = 120.0

	match k:
		"shot_classic":
			base_seed = 1103
			dur = 0.24
			attack_s = 0.0005
			nwave_ms = 1.05
			nwave_gain = 0.48
			crack_fc = 3650.0
			crack_gain = 0.88
			crack_decay = 90.0
			air_edge_gain = 0.34
			bark_fc = 1380.0
			bark_gain = 0.74
			bark_decay = 35.0
			bark_q_damp = 0.96
			blast_fc_hi = 3800.0
			blast_fc_lo = 380.0
			blast_fc_decay = 28.0
			blast_drive = 2.45
			blast_bias = 0.28
			blast_gain = 0.88
			blast_decay = 23.0
			sub_hi = 126.0
			sub_lo = 58.0
			sub_gain = 0.56
			sub_decay = 34.0
			rumble_fc = 170.0
			rumble_gain = 0.40
			rumble_decay = 22.0
			tail_mix = 0.21
			tail_decay = 11.5
			target_rms = 0.21
			drive_out = 1.25
			mech1_t = 0.022
			mech1_fc = 2650.0
			mech1_gain = 0.28
			mech1_w = 175.0
		"shot_shorty":
			base_seed = 1217
			dur = 0.48
			attack_s = 0.0004
			nwave_ms = 1.70
			nwave_gain = 0.72
			crack_fc = 2750.0
			crack_gain = 1.06
			crack_decay = 58.0
			air_edge_gain = 0.42
			bark_fc = 960.0
			bark_gain = 1.08
			bark_decay = 19.0
			bark_q_damp = 0.95
			blast_fc_hi = 3300.0
			blast_fc_lo = 220.0
			blast_fc_decay = 15.0
			blast_drive = 3.6
			blast_bias = 0.42
			blast_gain = 1.15
			blast_decay = 11.5
			sub_hi = 114.0
			sub_lo = 42.0
			sub_gain = 1.12
			sub_decay = 20.0
			rumble_fc = 145.0
			rumble_gain = 0.88
			rumble_decay = 10.5
			scatter_amt = 0.44
			tail_mix = 0.40
			tail_decay = 7.2
			target_rms = 0.27
			drive_out = 1.48
			mech1_t = 0.030
			mech1_fc = 1900.0
			mech1_gain = 0.22
			mech1_w = 130.0
			mech2_t = 0.205
			mech2_fc = 2500.0
			mech2_gain = 0.20
			mech2_w = 115.0
		"shot_frenzy":
			base_seed = 1307
			dur = 0.18
			attack_s = 0.0005
			nwave_ms = 0.95
			nwave_gain = 0.44
			crack_fc = 3950.0
			crack_gain = 0.82
			crack_decay = 110.0
			air_edge_gain = 0.36
			bark_fc = 1540.0
			bark_gain = 0.72
			bark_decay = 44.0
			bark_q_damp = 0.95
			blast_fc_hi = 4100.0
			blast_fc_lo = 460.0
			blast_fc_decay = 34.0
			blast_drive = 2.35
			blast_bias = 0.26
			blast_gain = 0.82
			blast_decay = 29.0
			sub_hi = 130.0
			sub_lo = 62.0
			sub_gain = 0.48
			sub_decay = 40.0
			rumble_fc = 185.0
			rumble_gain = 0.34
			rumble_decay = 28.0
			tail_mix = 0.15
			tail_decay = 14.0
			target_rms = 0.20
			drive_out = 1.24
			mech1_t = 0.017
			mech1_fc = 2950.0
			mech1_gain = 0.26
			mech1_w = 190.0
		"shot_ghost":
			base_seed = 1429
			dur = 0.20
			attack_s = 0.0012
			nwave_ms = 0.95
			nwave_gain = 0.22
			crack_fc = 2350.0
			crack_gain = 0.34
			crack_decay = 98.0
			air_edge_gain = 0.10
			bark_fc = 1120.0
			bark_gain = 0.42
			bark_decay = 42.0
			bark_q_damp = 1.15
			blast_fc_hi = 2200.0
			blast_fc_lo = 310.0
			blast_fc_decay = 32.0
			blast_drive = 1.55
			blast_bias = 0.18
			blast_gain = 0.56
			blast_decay = 30.0
			sub_hi = 118.0
			sub_lo = 54.0
			sub_gain = 0.58
			sub_decay = 36.0
			rumble_fc = 155.0
			rumble_gain = 0.30
			rumble_decay = 28.0
			is_silenced = true
			vent_fc = 4200.0
			vent_gain = 0.52
			vent_decay = 46.0
			tail_mix = 0.11
			tail_decay = 15.0
			target_rms = 0.175
			drive_out = 1.14
			mech1_t = 0.020
			mech1_fc = 2800.0
			mech1_gain = 0.34
			mech1_w = 195.0
		"shot_sheriff":
			base_seed = 1543
			dur = 0.64
			attack_s = 0.00035
			nwave_ms = 1.55
			nwave_gain = 0.72
			crack_fc = 3450.0
			crack_gain = 1.18
			crack_decay = 62.0
			air_edge_gain = 0.48
			bark_fc = 1180.0
			bark_gain = 1.16
			bark_decay = 17.5
			bark_q_damp = 0.88
			blast_fc_hi = 4200.0
			blast_fc_lo = 260.0
			blast_fc_decay = 16.5
			blast_drive = 3.45
			blast_bias = 0.39
			blast_gain = 1.16
			blast_decay = 12.2
			sub_hi = 128.0
			sub_lo = 46.0
			sub_gain = 1.00
			sub_decay = 21.0
			rumble_fc = 155.0
			rumble_gain = 0.78
			rumble_decay = 11.5
			tail_mix = 0.52
			tail_decay = 6.2
			target_rms = 0.255
			drive_out = 1.46
			mech1_t = 0.036
			mech1_fc = 2300.0
			mech1_gain = 0.24
			mech1_w = 140.0
		"shot_stinger":
			base_seed = 1663
			dur = 0.16
			attack_s = 0.00045
			nwave_ms = 0.85
			nwave_gain = 0.42
			crack_fc = 4350.0
			crack_gain = 0.84
			crack_decay = 118.0
			air_edge_gain = 0.40
			bark_fc = 1720.0
			bark_gain = 0.76
			bark_decay = 48.0
			bark_q_damp = 0.94
			blast_fc_hi = 4400.0
			blast_fc_lo = 520.0
			blast_fc_decay = 38.0
			blast_drive = 2.4
			blast_bias = 0.25
			blast_gain = 0.80
			blast_decay = 32.0
			sub_hi = 132.0
			sub_lo = 65.0
			sub_gain = 0.45
			sub_decay = 42.0
			rumble_fc = 195.0
			rumble_gain = 0.30
			rumble_decay = 32.0
			tail_mix = 0.13
			tail_decay = 16.0
			target_rms = 0.205
			drive_out = 1.24
			mech1_t = 0.015
			mech1_fc = 3150.0
			mech1_gain = 0.24
			mech1_w = 210.0
		"shot_spectre":
			base_seed = 1789
			dur = 0.19
			attack_s = 0.0012
			nwave_ms = 0.95
			nwave_gain = 0.22
			crack_fc = 2300.0
			crack_gain = 0.32
			crack_decay = 104.0
			air_edge_gain = 0.10
			bark_fc = 1020.0
			bark_gain = 0.42
			bark_decay = 44.0
			bark_q_damp = 1.15
			blast_fc_hi = 2100.0
			blast_fc_lo = 300.0
			blast_fc_decay = 34.0
			blast_drive = 1.62
			blast_bias = 0.19
			blast_gain = 0.58
			blast_decay = 32.0
			sub_hi = 112.0
			sub_lo = 52.0
			sub_gain = 0.62
			sub_decay = 38.0
			rumble_fc = 150.0
			rumble_gain = 0.32
			rumble_decay = 30.0
			is_silenced = true
			vent_fc = 3800.0
			vent_gain = 0.48
			vent_decay = 48.0
			tail_mix = 0.11
			tail_decay = 15.5
			target_rms = 0.18
			drive_out = 1.15
			mech1_t = 0.019
			mech1_fc = 2600.0
			mech1_gain = 0.32
			mech1_w = 185.0
		"shot_bucky":
			base_seed = 1901
			dur = 0.68
			attack_s = 0.0004
			nwave_ms = 1.85
			nwave_gain = 0.78
			crack_fc = 2600.0
			crack_gain = 1.06
			crack_decay = 52.0
			air_edge_gain = 0.42
			bark_fc = 880.0
			bark_gain = 1.08
			bark_decay = 16.0
			bark_q_damp = 0.94
			blast_fc_hi = 3100.0
			blast_fc_lo = 210.0
			blast_fc_decay = 14.0
			blast_drive = 3.55
			blast_bias = 0.40
			blast_gain = 1.18
			blast_decay = 10.5
			sub_hi = 108.0
			sub_lo = 38.0
			sub_gain = 1.18
			sub_decay = 18.0
			rumble_fc = 135.0
			rumble_gain = 0.92
			rumble_decay = 9.5
			scatter_amt = 0.48
			tail_mix = 0.46
			tail_decay = 6.2
			target_rms = 0.27
			drive_out = 1.50
			mech1_t = 0.038
			mech1_fc = 1800.0
			mech1_gain = 0.22
			mech1_w = 130.0
			# Authentic heavy pump rack (back + forward)
			mech2_t = 0.285
			mech2_fc = 1650.0
			mech2_gain = 0.30
			mech2_w = 72.0
			mech3_t = 0.395
			mech3_fc = 2150.0
			mech3_gain = 0.34
			mech3_w = 88.0
		"shot_judge":
			base_seed = 2027
			dur = 0.38
			attack_s = 0.00045
			nwave_ms = 1.55
			nwave_gain = 0.66
			crack_fc = 2500.0
			crack_gain = 0.92
			crack_decay = 68.0
			air_edge_gain = 0.34
			bark_fc = 850.0
			bark_gain = 1.02
			bark_decay = 24.0
			bark_q_damp = 0.98
			blast_fc_hi = 2850.0
			blast_fc_lo = 225.0
			blast_fc_decay = 20.0
			blast_drive = 3.15
			blast_bias = 0.36
			blast_gain = 1.08
			blast_decay = 16.0
			sub_hi = 106.0
			sub_lo = 42.0
			sub_gain = 1.05
			sub_decay = 24.0
			rumble_fc = 140.0
			rumble_gain = 0.80
			rumble_decay = 15.0
			scatter_amt = 0.34
			tail_mix = 0.28
			tail_decay = 9.0
			target_rms = 0.255
			drive_out = 1.42
			mech1_t = 0.028
			mech1_fc = 1950.0
			mech1_gain = 0.26
			mech1_w = 140.0
		"shot_bulldog":
			base_seed = 2143
			dur = 0.36
			attack_s = 0.0004
			nwave_ms = 1.25
			nwave_gain = 0.56
			crack_fc = 3550.0
			crack_gain = 0.96
			crack_decay = 78.0
			air_edge_gain = 0.38
			bark_fc = 1420.0
			bark_gain = 0.90
			bark_decay = 28.0
			bark_q_damp = 0.92
			blast_fc_hi = 3950.0
			blast_fc_lo = 340.0
			blast_fc_decay = 22.0
			blast_drive = 2.75
			blast_bias = 0.32
			blast_gain = 0.96
			blast_decay = 18.5
			sub_hi = 122.0
			sub_lo = 52.0
			sub_gain = 0.72
			sub_decay = 28.0
			rumble_fc = 165.0
			rumble_gain = 0.58
			rumble_decay = 16.0
			tail_mix = 0.30
			tail_decay = 8.8
			target_rms = 0.235
			drive_out = 1.34
			mech1_t = 0.024
			mech1_fc = 2450.0
			mech1_gain = 0.26
			mech1_w = 160.0
		"shot_guardian":
			base_seed = 2267
			dur = 0.52
			attack_s = 0.00032
			nwave_ms = 1.45
			nwave_gain = 0.70
			crack_fc = 3850.0
			crack_gain = 1.20
			crack_decay = 65.0
			air_edge_gain = 0.50
			bark_fc = 1320.0
			bark_gain = 1.10
			bark_decay = 20.0
			bark_q_damp = 0.88
			blast_fc_hi = 4450.0
			blast_fc_lo = 275.0
			blast_fc_decay = 18.0
			blast_drive = 3.35
			blast_bias = 0.37
			blast_gain = 1.10
			blast_decay = 14.0
			sub_hi = 118.0
			sub_lo = 46.0
			sub_gain = 0.94
			sub_decay = 22.0
			rumble_fc = 152.0
			rumble_gain = 0.74
			rumble_decay = 12.5
			tail_mix = 0.44
			tail_decay = 7.0
			target_rms = 0.255
			drive_out = 1.44
			mech1_t = 0.028
			mech1_fc = 2400.0
			mech1_gain = 0.26
			mech1_w = 150.0
		"shot_phantom":
			base_seed = 2381
			dur = 0.26
			attack_s = 0.0011
			nwave_ms = 1.10
			nwave_gain = 0.28
			crack_fc = 2450.0
			crack_gain = 0.38
			crack_decay = 86.0
			air_edge_gain = 0.14
			bark_fc = 980.0
			bark_gain = 0.52
			bark_decay = 34.0
			bark_q_damp = 1.12
			blast_fc_hi = 2350.0
			blast_fc_lo = 275.0
			blast_fc_decay = 27.0
			blast_drive = 1.78
			blast_bias = 0.20
			blast_gain = 0.68
			blast_decay = 24.0
			sub_hi = 116.0
			sub_lo = 48.0
			sub_gain = 0.76
			sub_decay = 30.0
			rumble_fc = 148.0
			rumble_gain = 0.42
			rumble_decay = 23.0
			is_silenced = true
			vent_fc = 3600.0
			vent_gain = 0.58
			vent_decay = 38.0
			tail_mix = 0.15
			tail_decay = 12.5
			target_rms = 0.195
			drive_out = 1.18
			mech1_t = 0.024
			mech1_fc = 2550.0
			mech1_gain = 0.34
			mech1_w = 175.0
		"shot_vandal":
			base_seed = 2503
			dur = 0.48
			attack_s = 0.00035
			nwave_ms = 1.48
			nwave_gain = 0.72
			crack_fc = 3350.0
			crack_gain = 1.12
			crack_decay = 66.0
			air_edge_gain = 0.46
			bark_fc = 1580.0
			bark_gain = 1.20
			bark_decay = 22.0
			bark_q_damp = 0.86
			blast_fc_hi = 4150.0
			blast_fc_lo = 255.0
			blast_fc_decay = 18.0
			blast_drive = 3.45
			blast_bias = 0.42
			blast_gain = 1.14
			blast_decay = 14.5
			sub_hi = 124.0
			sub_lo = 46.0
			sub_gain = 0.96
			sub_decay = 23.0
			rumble_fc = 155.0
			rumble_gain = 0.76
			rumble_decay = 13.0
			tail_mix = 0.42
			tail_decay = 7.4
			target_rms = 0.258
			drive_out = 1.46
			mech1_t = 0.026
			mech1_fc = 2350.0
			mech1_gain = 0.26
			mech1_w = 155.0
		"shot_marshal":
			base_seed = 2633
			dur = 0.62
			attack_s = 0.0003
			nwave_ms = 1.38
			nwave_gain = 0.72
			crack_fc = 4200.0
			crack_gain = 1.22
			crack_decay = 60.0
			air_edge_gain = 0.56
			bark_fc = 1480.0
			bark_gain = 0.98
			bark_decay = 19.0
			bark_q_damp = 0.88
			blast_fc_hi = 4550.0
			blast_fc_lo = 295.0
			blast_fc_decay = 16.0
			blast_drive = 3.25
			blast_bias = 0.35
			blast_gain = 1.08
			blast_decay = 13.0
			sub_hi = 126.0
			sub_lo = 48.0
			sub_gain = 0.84
			sub_decay = 23.0
			rumble_fc = 158.0
			rumble_gain = 0.66
			rumble_decay = 12.0
			tail_mix = 0.50
			tail_decay = 6.2
			target_rms = 0.252
			drive_out = 1.42
			mech1_t = 0.032
			mech1_fc = 2650.0
			mech1_gain = 0.22
			mech1_w = 155.0
			# Quick lever-action flick
			mech2_t = 0.240
			mech2_fc = 2900.0
			mech2_gain = 0.26
			mech2_w = 115.0
			mech3_t = 0.340
			mech3_fc = 2350.0
			mech3_gain = 0.28
			mech3_w = 120.0
		"shot_outlaw":
			base_seed = 2753
			dur = 0.78
			attack_s = 0.0003
			nwave_ms = 1.75
			nwave_gain = 0.82
			crack_fc = 3150.0
			crack_gain = 1.14
			crack_decay = 52.0
			air_edge_gain = 0.48
			bark_fc = 1020.0
			bark_gain = 1.18
			bark_decay = 14.0
			bark_q_damp = 0.88
			blast_fc_hi = 3900.0
			blast_fc_lo = 200.0
			blast_fc_decay = 12.5
			blast_drive = 3.75
			blast_bias = 0.42
			blast_gain = 1.24
			blast_decay = 9.5
			sub_hi = 112.0
			sub_lo = 38.0
			sub_gain = 1.20
			sub_decay = 18.0
			rumble_fc = 136.0
			rumble_gain = 0.96
			rumble_decay = 8.6
			tail_mix = 0.56
			tail_decay = 5.0
			target_rms = 0.275
			drive_out = 1.52
			mech1_t = 0.038
			mech1_fc = 2050.0
			mech1_gain = 0.22
			mech1_w = 130.0
			# Crisp break-action metallic latch
			mech2_t = 0.305
			mech2_fc = 2750.0
			mech2_gain = 0.25
			mech2_w = 125.0
		"shot_operator":
			base_seed = 2887
			dur = 1.05
			attack_s = 0.00028
			nwave_ms = 2.00
			nwave_gain = 0.92
			crack_fc = 3550.0
			crack_gain = 1.32
			crack_decay = 44.0
			air_edge_gain = 0.58
			bark_fc = 1100.0
			bark_gain = 1.26
			bark_decay = 11.2
			bark_q_damp = 0.86
			blast_fc_hi = 4450.0
			blast_fc_lo = 170.0
			blast_fc_decay = 10.5
			blast_drive = 4.05
			blast_bias = 0.45
			blast_gain = 1.32
			blast_decay = 7.4
			sub_hi = 116.0
			sub_lo = 34.0
			sub_gain = 1.36
			sub_decay = 14.5
			rumble_fc = 128.0
			rumble_gain = 1.08
			rumble_decay = 6.8
			tail_mix = 0.66
			tail_decay = 4.0
			target_rms = 0.29
			drive_out = 1.58
			mech1_t = 0.044
			mech1_fc = 1950.0
			mech1_gain = 0.22
			mech1_w = 120.0
			# Heavy bolt-cycle pull & push/lock
			mech2_t = 0.480
			mech2_fc = 1900.0
			mech2_gain = 0.30
			mech2_w = 82.0
			mech3_t = 0.625
			mech3_fc = 2450.0
			mech3_gain = 0.34
			mech3_w = 96.0
		"shot_ares":
			base_seed = 3011
			dur = 0.34
			attack_s = 0.00045
			nwave_ms = 1.35
			nwave_gain = 0.56
			crack_fc = 2900.0
			crack_gain = 0.86
			crack_decay = 72.0
			air_edge_gain = 0.32
			bark_fc = 1060.0
			bark_gain = 0.98
			bark_decay = 25.0
			bark_q_damp = 0.94
			blast_fc_hi = 3350.0
			blast_fc_lo = 250.0
			blast_fc_decay = 20.0
			blast_drive = 2.95
			blast_bias = 0.35
			blast_gain = 1.02
			blast_decay = 17.0
			sub_hi = 114.0
			sub_lo = 46.0
			sub_gain = 0.86
			sub_decay = 26.0
			rumble_fc = 148.0
			rumble_gain = 0.68
			rumble_decay = 15.0
			tail_mix = 0.30
			tail_decay = 9.0
			target_rms = 0.242
			drive_out = 1.38
			mech1_t = 0.025
			mech1_fc = 2250.0
			mech1_gain = 0.25
			mech1_w = 145.0
		"shot_odin":
			base_seed = 3137
			dur = 0.40
			attack_s = 0.0004
			nwave_ms = 1.55
			nwave_gain = 0.68
			crack_fc = 3000.0
			crack_gain = 1.00
			crack_decay = 60.0
			air_edge_gain = 0.40
			bark_fc = 1180.0
			bark_gain = 1.18
			bark_decay = 20.0
			bark_q_damp = 0.88
			blast_fc_hi = 3650.0
			blast_fc_lo = 210.0
			blast_fc_decay = 16.0
			blast_drive = 3.55
			blast_bias = 0.42
			blast_gain = 1.16
			blast_decay = 13.5
			sub_hi = 110.0
			sub_lo = 40.0
			sub_gain = 1.10
			sub_decay = 20.0
			rumble_fc = 138.0
			rumble_gain = 0.88
			rumble_decay = 12.0
			tail_mix = 0.36
			tail_decay = 7.6
			target_rms = 0.268
			drive_out = 1.48
			mech1_t = 0.028
			mech1_fc = 2100.0
			mech1_gain = 0.28
			mech1_w = 135.0

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = base_seed + seed_offset * 7919
	# Subtle organic per-variant timbre drift (no pitch whine)
	if seed_offset != 0:
		crack_fc *= rng.randf_range(0.95, 1.05)
		bark_fc *= rng.randf_range(0.96, 1.04)
		sub_hi = minf(144.0, sub_hi * rng.randf_range(0.97, 1.03))
		blast_bias = clampf(blast_bias + rng.randf_range(-0.04, 0.04), 0.10, 0.52)

	return _synth_ballistic_shot(
		rng.seed, dur, attack_s, nwave_ms, nwave_gain,
		crack_fc, crack_gain, crack_decay, air_edge_gain,
		bark_fc, bark_gain, bark_decay, bark_q_damp,
		blast_fc_hi, blast_fc_lo, blast_fc_decay, blast_drive, blast_bias, blast_gain, blast_decay,
		sub_hi, sub_lo, sub_gain, sub_decay, rumble_fc, rumble_gain, rumble_decay,
		is_silenced, vent_fc, vent_gain, vent_decay, scatter_amt,
		tail_mix, tail_decay, target_rms, drive_out,
		mech1_t, mech1_fc, mech1_gain, mech1_w,
		mech2_t, mech2_fc, mech2_gain, mech2_w,
		mech3_t, mech3_fc, mech3_gain, mech3_w
	)

static func generate_gunshot(pitch_hz: float, decay: float, noise_mix: float, duration: float, punch_freq: float = 90.0) -> AudioStreamWAV:
	# Route legacy signature through the ping-free 44100 Hz ballistic engine
	var is_silenced: bool = (noise_mix < 0.62 and decay >= 28.0)
	var is_heavy: bool = (pitch_hz <= 155.0)
	var seed_val: int = int(pitch_hz * 13.7 + decay * 97.1 + punch_freq * 3.1)
	var sub_hi: float = clampf(maxf(punch_freq * 1.15, minf(pitch_hz * 0.72, 138.0)), 62.0, 140.0)
	var sub_lo: float = clampf(punch_freq * 0.52, 34.0, 68.0)
	var dur: float = clampf(duration, 0.14, 1.25)
	var blast_dec: float = clampf(decay * 0.72, 7.0, 34.0)
	var bark_fc: float = 1080.0 if is_silenced else (1120.0 if is_heavy else 1420.0)
	var crack_fc: float = 2400.0 if is_silenced else (3200.0 if is_heavy else 3700.0)
	return _synth_ballistic_shot(
		seed_val, dur,
		0.0012 if is_silenced else 0.0004,
		1.0 if is_silenced else (1.6 if is_heavy else 1.2),
		0.24 if is_silenced else (0.72 if is_heavy else 0.52),
		crack_fc, 0.36 if is_silenced else (1.12 if is_heavy else 0.90), clampf(decay * 2.8, 45.0, 120.0),
		0.12 if is_silenced else (0.46 if is_heavy else 0.36),
		bark_fc, 0.44 if is_silenced else (1.12 if is_heavy else 0.84), clampf(decay * 1.05, 11.0, 48.0),
		1.12 if is_silenced else 0.90,
		2250.0 if is_silenced else (4100.0 if is_heavy else 3900.0),
		290.0 if is_silenced else (220.0 if is_heavy else 360.0),
		26.0 if is_silenced else 16.0,
		1.7 if is_silenced else (3.5 if is_heavy else 2.6),
		0.20 if is_silenced else (0.40 if is_heavy else 0.30),
		0.62 if is_silenced else (1.14 if is_heavy else 0.92),
		blast_dec,
		sub_hi, sub_lo, 0.65 if is_silenced else (1.06 if is_heavy else 0.68), clampf(decay * 1.15, 14.0, 42.0),
		148.0, 0.38 if is_silenced else (0.82 if is_heavy else 0.52), clampf(blast_dec * 0.9, 7.0, 30.0),
		is_silenced, 3800.0, 0.52 if is_silenced else 0.0, 42.0,
		0.0,
		0.14 if is_silenced else (0.44 if is_heavy else 0.24), clampf(blast_dec * 0.52, 4.2, 15.0),
		0.185 if is_silenced else (0.26 if is_heavy else 0.225),
		1.16 if is_silenced else (1.46 if is_heavy else 1.30),
		0.024 if not is_heavy else 0.036, 2400.0, 0.26, 155.0,
		-1.0, 2200.0, 0.0, 120.0,
		-1.0, 2200.0, 0.0, 120.0
	)

static func _synth_ballistic_shot(
	seed_val: int, dur: float, attack_s: float, nwave_ms: float, nwave_gain: float,
	crack_fc: float, crack_gain: float, crack_decay: float, air_edge_gain: float,
	bark_fc: float, bark_gain: float, bark_decay: float, bark_q_damp: float,
	blast_fc_hi: float, blast_fc_lo: float, blast_fc_decay: float, blast_drive: float, blast_bias: float, blast_gain: float, blast_decay: float,
	sub_hi: float, sub_lo: float, sub_gain: float, sub_decay: float, rumble_fc: float, rumble_gain: float, rumble_decay: float,
	is_silenced: bool, vent_fc: float, vent_gain: float, vent_decay: float, scatter_amt: float,
	tail_mix: float, tail_decay: float, target_rms: float, drive_out: float,
	mech1_t: float, mech1_fc: float, mech1_gain: float, mech1_w: float,
	mech2_t: float, mech2_fc: float, mech2_gain: float, mech2_w: float,
	mech3_t: float, mech3_fc: float, mech3_gain: float, mech3_w: float
) -> AudioStreamWAV:
	var sr: float = float(GUNSHOT_SAMPLE_RATE)
	var dt: float = 1.0 / sr
	var count: int = maxi(256, int(sr * dur))
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	# Bass-forward "thonk" tuning applied across all ballistic gunshots (zero pitch whine)
	var eff_crack_gain: float = crack_gain * 0.96
	var eff_air_edge_gain: float = air_edge_gain * 0.85
	var eff_bark_gain: float = bark_gain * 0.96
	var eff_blast_fc_lo: float = maxf(145.0, blast_fc_lo * 0.78)
	var eff_blast_gain: float = blast_gain * 1.04
	var eff_sub_gain: float = maxf(sub_gain * 1.28, 0.78 if is_silenced else 0.92)
	var eff_sub_decay: float = maxf(11.0, sub_decay * 0.78)
	var eff_rumble_fc: float = minf(rumble_fc * 1.05, 175.0)
	var eff_rumble_gain: float = rumble_gain * 1.22
	var eff_rumble_decay: float = maxf(7.2, rumble_decay * 0.82)
	var thonk_fc: float = clampf(sub_hi * 1.42, 130.0, 188.0)
	var thonk_gain: float = (0.48 if is_silenced else 0.62) * (0.85 + clampf(sub_gain, 0.45, 1.4) * 0.30)
	var thonk_decay: float = maxf(16.0, eff_sub_decay * 1.30)
	var eff_target_rms: float = target_rms * (1.12 if is_silenced else 1.06)

	# Precompute Chamberlin 2-pole SVF coefficients (safely clamped f <= 0.65)
	var f_crack: float = clampf(2.0 * sin(PI * crack_fc * dt), 0.02, 0.65)
	var d_crack: float = 1.15 if not is_silenced else 1.35
	var f_bark: float = clampf(2.0 * sin(PI * bark_fc * dt), 0.02, 0.65)
	var d_bark: float = clampf(bark_q_damp, 0.72, 1.8)
	var f_thonk: float = clampf(2.0 * sin(PI * thonk_fc * dt), 0.012, 0.45)
	var d_thonk: float = 0.96 if not is_silenced else 1.06
	var f_vent: float = clampf(2.0 * sin(PI * vent_fc * dt), 0.02, 0.65)
	var d_vent: float = 1.35
	var f_blast_hi: float = clampf(2.0 * sin(PI * blast_fc_hi * dt), 0.02, 0.65)
	var f_blast_lo: float = clampf(2.0 * sin(PI * eff_blast_fc_lo * dt), 0.012, 0.45)
	var f_rumble: float = clampf(1.0 - exp(-TAU * eff_rumble_fc * dt), 0.005, 0.25)
	var f_shelf: float = clampf(1.0 - exp(-TAU * 165.0 * dt), 0.005, 0.25)
	var f_mech1: float = clampf(2.0 * sin(PI * mech1_fc * dt), 0.02, 0.65)
	var f_mech2: float = clampf(2.0 * sin(PI * mech2_fc * dt), 0.02, 0.65)
	var f_mech3: float = clampf(2.0 * sin(PI * mech3_fc * dt), 0.02, 0.65)
	var bias_offset: float = tanh(blast_bias)
	var sub_bias_offset: float = tanh(0.14)
	var nwave_dur_s: float = nwave_ms * 0.001
	var inv_attack: float = 1.0 / maxf(attack_s, 0.0001)
	var sub_hi_clamped: float = minf(sub_hi * 1.06, 145.0)
	var sub_lo_clamped: float = maxf(32.0, minf(sub_lo * 0.90, sub_hi_clamped))
	var sub_span: float = sub_hi_clamped - sub_lo_clamped
	var sub_freq_k: float = maxf(eff_sub_decay * 1.05, 16.0)

	# Exponential envelope multipliers (fast per-sample recurrence instead of exp() calls!)
	var k_crack: float = exp(-crack_decay * dt)
	var k_bark: float = exp(-bark_decay * dt)
	var k_blast: float = exp(-blast_decay * dt)
	var k_blast_fc: float = exp(-blast_fc_decay * dt)
	var k_sub: float = exp(-eff_sub_decay * dt)
	var k_sub_f: float = exp(-sub_freq_k * dt)
	var k_rumble: float = exp(-eff_rumble_decay * dt)
	var k_thonk: float = exp(-thonk_decay * dt)
	var k_vent: float = exp(-vent_decay * dt)
	var k_tail: float = exp(-tail_decay * dt)
	var k_scatter: float = exp(-42.0 * dt)

	var env_crack: float = 1.0
	var env_bark: float = 1.0
	var env_blast: float = 1.0
	var env_blast_fc: float = 1.0
	var env_sub: float = 1.0
	var env_sub_f: float = 1.0
	var env_rumble: float = 1.0
	var env_thonk: float = 1.0
	var env_vent: float = 1.0
	var env_tail: float = 1.0
	var env_scatter: float = 1.0

	# SVF states
	var c_lp: float = 0.0
	var c_bp: float = 0.0
	var b_lp: float = 0.0
	var b_bp: float = 0.0
	var th_lp: float = 0.0
	var th_bp: float = 0.0
	var bl_lp: float = 0.0
	var bl_bp: float = 0.0
	var v_lp: float = 0.0
	var v_bp: float = 0.0
	var m1_lp: float = 0.0
	var m1_bp: float = 0.0
	var m2_lp: float = 0.0
	var m2_bp: float = 0.0
	var m3_lp: float = 0.0
	var m3_bp: float = 0.0

	# Pink/brown noise + one-pole HP/LP states
	var pink0: float = 0.0
	var pink1: float = 0.0
	var pink2: float = 0.0
	var prev_w: float = 0.0
	var rumble_lp: float = 0.0
	var rumble_lp2: float = 0.0
	var shelf_lp1: float = 0.0
	var shelf_lp2: float = 0.0
	var sub_mod_lp: float = 0.0
	var sub_phase: float = 0.0
	var scatter_hold: float = 0.0

	# Courtyard early reflections ring buffer (prime delays: 23, 39, 61, 89, 131 ms)
	var d_size: int = 6144
	var d_buf: PackedFloat32Array = PackedFloat32Array()
	d_buf.resize(d_size)
	var d_idx: int = 0
	var tap0: int = 1014  # ~23 ms
	var tap1: int = 1720  # ~39 ms
	var tap2: int = 2690  # ~61 ms
	var tap3: int = 3925  # ~89 ms
	var tap4: int = 5777  # ~131 ms
	var er_lp1: float = 0.0
	var er_lp2: float = 0.0
	var er_lp3: float = 0.0
	var has_tail: bool = tail_mix > 0.01

	# Precompute mechanical sample windows
	var m1_start: int = int((mech1_t - 0.025) * sr) if mech1_t >= 0.0 else count + 1
	var m1_end: int = int((mech1_t + 0.025) * sr) if mech1_t >= 0.0 else -1
	var m2_start: int = int((mech2_t - 0.032) * sr) if mech2_t >= 0.0 else count + 1
	var m2_end: int = int((mech2_t + 0.032) * sr) if mech2_t >= 0.0 else -1
	var m3_start: int = int((mech3_t - 0.032) * sr) if mech3_t >= 0.0 else count + 1
	var m3_end: int = int((mech3_t + 0.032) * sr) if mech3_t >= 0.0 else -1
	var scatter_end: int = int(0.085 * sr) if scatter_amt > 0.01 else -1

	var sum_sq: float = 0.0
	var peak: float = 0.0001

	for i: int in range(count):
		var t: float = float(i) * dt
		var w: float = rng.randf_range(-1.0, 1.0)
		# Fast 3-pole Paul-Kellet-style pink blend for rich gunpowder body
		pink0 = 0.997 * pink0 + w * 0.055
		pink1 = 0.960 * pink1 + w * 0.145
		pink2 = 0.780 * pink2 + w * 0.300
		var pink: float = (pink0 + pink1 + pink2 + w * 0.42) * 0.72
		var sat_noise: float = tanh(w * 2.2)

		var attack: float = 1.0
		if t < attack_s:
			var u: float = t * inv_attack
			attack = u * u * (3.0 - 2.0 * u)

		# 1. Instant Shockwave / Muzzle Crack (0-18ms, zero sine tones!)
		var c_hp: float = sat_noise - c_lp - d_crack * c_bp
		c_bp += f_crack * c_hp
		c_lp += f_crack * c_bp
		var air_edge: float = (w - prev_w) * 0.5
		prev_w = w
		var nwave: float = 0.0
		if t < nwave_dur_s:
			var nu: float = t / nwave_dur_s
			# Single-cycle asymmetric ballistic N-wave pressure spike (zero repetition!)
			nwave = (1.0 - 2.0 * nu) * (1.0 - nu) * (nu * 7.2 if nu < 0.14 else 1.0) * nwave_gain
		var crack: float = (c_bp * eff_crack_gain + air_edge * eff_air_edge_gain) * env_crack + nwave

		# 2. Propellant Blast / Midrange Roar ("BANG") with asymmetric saturation
		var raw_blast: float = w * 0.44 + pink * 0.56
		var blast_sat: float = tanh(raw_blast * blast_drive + blast_bias) - bias_offset
		var f_bl: float = f_blast_lo + (f_blast_hi - f_blast_lo) * env_blast_fc
		var bl_hp: float = blast_sat - bl_lp - 1.08 * bl_bp
		bl_bp += f_bl * bl_hp
		bl_lp += f_bl * bl_bp
		var blast: float = (bl_lp * 0.84 + bl_bp * 0.22) * eff_blast_gain * env_blast

		# Aggressive mid-band bark / snarl so Vandal, Sheriff, Guardian bite!
		var b_hp: float = blast_sat - b_lp - d_bark * b_bp
		b_bp += f_bark * b_hp
		b_lp += f_bark * b_bp
		var bark: float = b_bp * eff_bark_gain * env_bark

		# Damped low-mid chest-punch resonator ("THONK" body, noise-excited, zero ping)
		var th_in: float = blast_sat * 0.72 + pink * 0.45
		var th_hp: float = th_in - th_lp - d_thonk * th_bp
		th_bp += f_thonk * th_hp
		th_lp += f_thonk * th_bp
		var thonk: float = tanh((th_bp * 1.15 + th_lp * 0.55) * 1.45) * thonk_gain * env_thonk

		# Optional gritty shotgun multi-pellet scatter bursts in early tail
		var scatter: float = 0.0
		if i < scatter_end:
			if absf(w) > 0.88:
				scatter_hold = w * 1.4
			else:
				scatter_hold *= 0.82
			scatter = scatter_hold * scatter_amt * env_scatter

		# 3. Sub Chest Punch ("BOOM") — noise-modulated, 2-pole rumble + warm harmonic sub
		rumble_lp += f_rumble * (pink - rumble_lp)
		rumble_lp2 += f_rumble * (rumble_lp - rumble_lp2)
		var rumble: float = rumble_lp2 * 3.2 * eff_rumble_gain * env_rumble
		sub_mod_lp += 0.035 * (w - sub_mod_lp)
		var inst_sub_f: float = sub_lo_clamped + sub_span * env_sub_f
		sub_phase += TAU * inst_sub_f * (1.0 + sub_mod_lp * 0.22) * dt
		var sub_kick: float = (tanh(sin(sub_phase) * 1.75 + 0.14) - sub_bias_offset) * env_sub * eff_sub_gain

		# 4. Suppressor Air Vent (Ghost / Spectre / Phantom only)
		var vent: float = 0.0
		if is_silenced:
			var v_hp: float = w - v_lp - d_vent * v_bp
			v_bp += f_vent * v_hp
			v_lp += f_vent * v_bp
			vent = v_bp * vent_gain * env_vent

		var dry_core: float = (crack + blast + bark + thonk + scatter + rumble + sub_kick + vent) * attack

		# 5. Courtyard Early Reflections & Outdoor Slapback (prime ms taps, darkened)
		var wet: float = 0.0
		if has_tail:
			var d_src: float = (crack * 0.42 + blast * 0.82 + bark * 0.70 + thonk * 0.58 + rumble * 0.72) * attack
			d_buf[d_idx] = d_src
			var i0: int = d_idx - tap0
			if i0 < 0: i0 += d_size
			var i1: int = d_idx - tap1
			if i1 < 0: i1 += d_size
			var i2: int = d_idx - tap2
			if i2 < 0: i2 += d_size
			var i3: int = d_idx - tap3
			if i3 < 0: i3 += d_size
			var i4: int = d_idx - tap4
			if i4 < 0: i4 += d_size
			var early_hi: float = d_buf[i0] * 0.44 + d_buf[i1] * 0.30
			var mid_slap: float = d_buf[i2] * 0.28 + d_buf[i3] * 0.22
			var far_slap: float = d_buf[i4] * 0.18
			er_lp1 += 0.30 * (early_hi - er_lp1)
			er_lp2 += 0.16 * (mid_slap - er_lp2)
			er_lp3 += 0.095 * (far_slap - er_lp3)
			wet = (er_lp1 + er_lp2 + er_lp3) * tail_mix * env_tail
			d_idx += 1
			if d_idx >= d_size:
				d_idx = 0

		# 6. Pure filtered-noise mechanical action (ZERO sine tones!)
		var mech: float = 0.0
		if i >= m1_start and i <= m1_end:
			var dt1: float = (t - mech1_t) * mech1_w
			var me1: float = exp(-dt1 * dt1)
			var m1_hp: float = w - m1_lp - 1.05 * m1_bp
			m1_bp += f_mech1 * m1_hp
			m1_lp += f_mech1 * m1_bp
			mech += (m1_bp * 1.45 + air_edge * 0.22) * me1 * mech1_gain
		if i >= m2_start and i <= m2_end:
			var dt2: float = (t - mech2_t) * mech2_w
			var me2: float = exp(-dt2 * dt2)
			var m2_hp: float = w - m2_lp - 0.98 * m2_bp
			m2_bp += f_mech2 * m2_hp
			m2_lp += f_mech2 * m2_bp
			mech += (m2_bp * 1.55 + air_edge * 0.26) * me2 * mech2_gain
		if i >= m3_start and i <= m3_end:
			var dt3: float = (t - mech3_t) * mech3_w
			var me3: float = exp(-dt3 * dt3)
			var m3_hp: float = w - m3_lp - 0.95 * m3_bp
			m3_bp += f_mech3 * m3_hp
			m3_lp += f_mech3 * m3_bp
			mech += (m3_bp * 1.60 + air_edge * 0.28) * me3 * mech3_gain

		var out: float = dry_core + wet + mech
		# Warm 2-pole low-shelf boost (~165 Hz) for thick chest-slamming bass across all guns
		shelf_lp1 += f_shelf * (out - shelf_lp1)
		shelf_lp2 += f_shelf * (shelf_lp1 - shelf_lp2)
		out += shelf_lp2 * 0.42
		samples[i] = out
		sum_sq += out * out
		var ax: float = absf(out)
		if ax > peak:
			peak = ax

		# Step decay envelopes
		env_crack *= k_crack
		env_bark *= k_bark
		env_blast *= k_blast
		env_blast_fc *= k_blast_fc
		env_sub *= k_sub
		env_sub_f *= k_sub_f
		env_rumble *= k_rumble
		env_thonk *= k_thonk
		env_vent *= k_vent
		env_tail *= k_tail
		env_scatter *= k_scatter

	# Mastering: blend RMS target with generous transient headroom feeding _make_wav's soft limiter
	var rms: float = sqrt(sum_sq / float(count))
	var rms_scale: float = (eff_target_rms * 1.35) / maxf(rms, 0.001)
	var peak_scale: float = 1.95 / peak
	var gain: float = minf(rms_scale, peak_scale)
	var post_trim: float = 1.24 if is_silenced else 1.48
	for i: int in range(count):
		samples[i] = tanh(samples[i] * gain * drive_out) * post_trim

	return _make_wav(samples, GUNSHOT_SAMPLE_RATE)

static func generate_melee_swing() -> AudioStreamWAV:
	var dur: float = 0.16
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4421
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = t / dur
		var env: float = sin(PI * pow(u, 0.72))
		var n: float = rng.randf_range(-1.0, 1.0)
		var c_hi: float = 0.14 + 0.34 * env
		var c_lo: float = 0.04 + 0.09 * env
		lp1 += c_hi * (n - lp1)
		lp2 += c_lo * (n - lp2)
		var whoosh: float = (lp1 - lp2) * 1.15
		var glint: float = sin(TAU * (1980.0 - 520.0 * u) * t) * exp(-pow((u - 0.34) * 5.0, 2.0)) * 0.08
		samples[i] = (whoosh + glint) * env * 0.88
	return _make_wav(samples)

static func generate_melee_heavy() -> AudioStreamWAV:
	var dur: float = 0.26
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7731
	var lp1: float = 0.0
	var lp2: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var u: float = t / dur
		var env: float = sin(PI * pow(u, 0.65))
		var n: float = rng.randf_range(-1.0, 1.0)
		lp1 += (0.09 + 0.22 * env) * (n - lp1)
		lp2 += (0.025 + 0.055 * env) * (n - lp2)
		phase += TAU * (135.0 - 62.0 * u) * dt
		var thud: float = sin(phase) * exp(-t * 14.0) * 0.40
		var glint: float = sin(TAU * (1420.0 - 460.0 * u) * t) * exp(-pow((u - 0.30) * 4.5, 2.0)) * 0.10
		samples[i] = ((lp1 - lp2) * 1.25 + thud + glint) * env * 0.96
	return _make_wav(samples)

static func generate_reload() -> AudioStreamWAV:
	# 44100 Hz pure filtered-noise mechanical action + muffled low thump (<160 Hz), ZERO sine pings
	var sr: float = float(GUNSHOT_SAMPLE_RATE)
	var dt: float = 1.0 / sr
	var dur: float = 0.32
	var count: int = int(sr * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9001
	var f_rel: float = clampf(2.0 * sin(PI * 2250.0 * dt), 0.02, 0.65)
	var f_seat_n: float = clampf(2.0 * sin(PI * 820.0 * dt), 0.02, 0.65)
	var f_bolt1: float = clampf(2.0 * sin(PI * 1950.0 * dt), 0.02, 0.65)
	var f_bolt2: float = clampf(2.0 * sin(PI * 2850.0 * dt), 0.02, 0.65)
	var r_lp: float = 0.0
	var r_bp: float = 0.0
	var s_lp: float = 0.0
	var s_bp: float = 0.0
	var b1_lp: float = 0.0
	var b1_bp: float = 0.0
	var b2_lp: float = 0.0
	var b2_bp: float = 0.0
	var prev_w: float = 0.0
	var seat_phase: float = 0.0
	var mod_lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) * dt
		var w: float = rng.randf_range(-1.0, 1.0)
		var edge: float = (w - prev_w) * 0.5
		prev_w = w
		mod_lp += 0.04 * (w - mod_lp)
		# 1. Crisp polymer mag release latch click
		var dr: float = (t - 0.032) * 145.0
		var rel_env: float = exp(-dr * dr)
		var r_hp: float = w - r_lp - 1.05 * r_bp
		r_bp += f_rel * r_hp
		r_lp += f_rel * r_bp
		var s_rel: float = (r_bp * 1.45 + edge * 0.48) * rel_env
		# 2. Solid polymer mag seat thud (<150 Hz noise-modulated + dull knock noise)
		var ds: float = (t - 0.135) * 76.0
		var seat_env: float = exp(-ds * ds)
		var s_hp: float = w - s_lp - 1.12 * s_bp
		s_bp += f_seat_n * s_hp
		s_lp += f_seat_n * s_bp
		if t >= 0.112 and t <= 0.165:
			var st: float = t - 0.112
			seat_phase += TAU * (138.0 - 52.0 * minf(1.0, st * 18.0)) * (1.0 + mod_lp * 0.22) * dt
		var seat_thump: float = tanh(sin(seat_phase) * 1.2) * seat_env * 0.55
		var s_seat: float = s_bp * 1.20 * seat_env + seat_thump
		# 3. Dual-stage dry metallic bolt pull & snap forward (pure bandpass noise)
		var db1: float = (t - 0.215) * 120.0
		var bolt1_env: float = exp(-db1 * db1)
		var b1_hp: float = w - b1_lp - 0.96 * b1_bp
		b1_bp += f_bolt1 * b1_hp
		b1_lp += f_bolt1 * b1_bp
		var db2: float = (t - 0.268) * 140.0
		var bolt2_env: float = exp(-db2 * db2)
		var b2_hp: float = w - b2_lp - 0.92 * b2_bp
		b2_bp += f_bolt2 * b2_hp
		b2_lp += f_bolt2 * b2_bp
		var s_bolt: float = (b1_bp * 1.48 + edge * 0.36) * bolt1_env + (b2_bp * 1.62 + edge * 0.52) * bolt2_env
		samples[i] = (s_rel * 0.85 + s_seat * 0.92 + s_bolt * 0.95) * 0.92
	return _make_wav(samples, GUNSHOT_SAMPLE_RATE)

static func generate_footstep(seed_val: int) -> AudioStreamWAV:
	var dur: float = 0.115
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp_scuff: float = 0.0
	var lp_low: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	var f_var: float = 1.0 + float((seed_val % 13) - 6) * 0.015
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.004)
		var env: float = exp(-t * 34.0) * attack
		var n: float = rng.randf_range(-1.0, 1.0)
		lp_scuff += 0.22 * (n - lp_scuff)
		lp_low += 0.06 * (n - lp_low)
		var grit: float = (lp_scuff - lp_low) * 0.72
		phase += TAU * (112.0 * f_var - 38.0 * minf(1.0, t * 14.0)) * dt
		var heel: float = sin(phase) * exp(-t * 44.0) * 0.62
		var toe_env: float = exp(-pow((t - 0.036) * 72.0, 2.0)) * 0.26
		samples[i] = (grit + heel) * env + lp_scuff * toe_env
	return _make_wav(samples)

static func generate_land() -> AudioStreamWAV:
	var dur: float = 0.20
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3133
	var lp_scuff: float = 0.0
	var lp_low: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.003)
		var env: float = exp(-t * 21.0) * attack
		var n: float = rng.randf_range(-1.0, 1.0)
		lp_scuff += 0.19 * (n - lp_scuff)
		lp_low += 0.045 * (n - lp_low)
		phase += TAU * (88.0 - 34.0 * minf(1.0, t * 9.0)) * dt
		var thud: float = sin(phase) * exp(-t * 24.0) * 0.78
		var gear: float = (lp_scuff - lp_low) * exp(-pow((t - 0.028) * 52.0, 2.0)) * 0.34
		samples[i] = (lp_scuff * 0.45 + thud) * env + gear
	return _make_wav(samples)

static func generate_impact() -> AudioStreamWAV:
	# 44100 Hz sharp stone/concrete transient crack + dusty grit + low masonry thud (<155 Hz)
	var sr: float = float(GUNSHOT_SAMPLE_RATE)
	var dt: float = 1.0 / sr
	var dur: float = 0.090
	var count: int = int(sr * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var f_crack: float = clampf(2.0 * sin(PI * 2650.0 * dt), 0.02, 0.65)
	var f_grit: float = clampf(2.0 * sin(PI * 1150.0 * dt), 0.02, 0.65)
	var c_lp: float = 0.0
	var c_bp: float = 0.0
	var g_lp: float = 0.0
	var g_bp: float = 0.0
	var thud_lp: float = 0.0
	var prev_w: float = 0.0
	var sub_phase: float = 0.0
	var k_crack: float = exp(-125.0 * dt)
	var k_grit: float = exp(-54.0 * dt)
	var k_thud: float = exp(-62.0 * dt)
	var env_crack: float = 1.0
	var env_grit: float = 1.0
	var env_thud: float = 1.0
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.0005)
		var w: float = rng.randf_range(-1.0, 1.0)
		var edge: float = (w - prev_w) * 0.5
		prev_w = w
		var sat_w: float = tanh(w * 2.5)
		var c_hp: float = sat_w - c_lp - 1.05 * c_bp
		c_bp += f_crack * c_hp
		c_lp += f_crack * c_bp
		var g_hp: float = w - g_lp - 1.15 * g_bp
		g_bp += f_grit * g_hp
		g_lp += f_grit * g_bp
		thud_lp += 0.022 * (w - thud_lp)
		sub_phase += TAU * (142.0 - 74.0 * minf(1.0, t * 28.0)) * (1.0 + thud_lp * 0.25) * dt
		var crack: float = (c_bp * 1.15 + edge * 0.58) * env_crack
		var grit: float = g_bp * 0.90 * env_grit
		var thud: float = (tanh(sin(sub_phase) * 1.2) * 0.42 + thud_lp * 2.2) * env_thud
		samples[i] = tanh((crack + grit + thud) * attack * 1.22) * 0.92
		env_crack *= k_crack
		env_grit *= k_grit
		env_thud *= k_thud
	return _make_wav(samples, GUNSHOT_SAMPLE_RATE)

static func generate_hit_confirm(is_headshot: bool) -> AudioStreamWAV:
	var dur: float = 0.145 if is_headshot else 0.075
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5511 if is_headshot else 5512
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		if is_headshot:
			# Crisp warm tactical helmet "dink" — cuts clearly without piercing ears
			var attack: float = _smooth_attack(t, 0.0018)
			var env: float = exp(-t * 25.0) * attack
			var click: float = rng.randf_range(-1.0, 1.0) * exp(-t * 170.0) * 0.24
			var tone: float = (
				sin(TAU * 1480.0 * t) * 0.48
				+ sin(TAU * 2220.0 * t) * 0.24 * exp(-t * 32.0)
				+ sin(TAU * 3330.0 * t) * 0.10 * exp(-t * 58.0)
			)
			var punch: float = sin(TAU * 240.0 * exp(-t * 18.0) * t) * exp(-t * 36.0) * 0.18
			samples[i] = (tone * env + click + punch) * 0.88
		else:
			# Punchy muted body tick
			var attack: float = _smooth_attack(t, 0.0016)
			var env: float = exp(-t * 48.0) * attack
			phase += TAU * (680.0 - 210.0 * minf(1.0, t * 18.0)) * dt
			var tick: float = (sin(phase) * 0.52 + sin(phase * 2.0) * 0.14) * env
			var snap: float = rng.randf_range(-1.0, 1.0) * exp(-t * 190.0) * 0.16
			samples[i] = (tick + snap) * 0.82
	return _make_wav(samples)

static func generate_kill_chime(streak: int = 1) -> AudioStreamWAV:
	# Restrained, musical, deeply satisfying kill confirmation across 1K–6K/ACE
	var s: int = clampi(streak, 1, 6)
	var dur: float = 0.46 if s < 5 else (0.58 if s == 5 else 0.66)
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var semis: PackedFloat32Array = PackedFloat32Array([0.0, 2.0, 4.0, 7.0, 9.0, 12.0])
	var semi: float = semis[s - 1]
	var base_f: float = 440.0 * pow(2.0, semi / 12.0)
	var fifth_f: float = base_f * 1.4983 # near-just fifth for velvet resonance
	var octave_f: float = base_f * 2.0
	var phase_sub: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.0045)
		var env: float = exp(-t * (6.8 if s < 5 else 5.2)) * attack
		# Soft tactile sub anchor
		phase_sub += TAU * (112.0 * exp(-t * 16.0) + 58.0) * dt
		var sub: float = sin(phase_sub) * exp(-t * 15.0) * 0.34
		# Velvet glass-bell harmonic chord (warm, restrained, never shrill)
		var pluck: float = sin(TAU * octave_f * t) * exp(-t * 28.0) * 0.14
		var bell: float = (
			sin(TAU * base_f * t) * 0.46
			+ sin(TAU * fifth_f * t) * (0.20 if s < 4 else 0.25) * exp(-t * 1.8)
			+ sin(TAU * octave_f * t) * 0.10 * exp(-t * 3.5)
		) * env
		# Subtle ascending harmonic tail exclusively for 5K/6K ACE
		var ace_bloom: float = 0.0
		if s >= 5 and t >= 0.065:
			var t2: float = t - 0.065
			var e2: float = exp(-t2 * 4.8) * _smooth_attack(t2, 0.008)
			var ace_f: float = base_f * (1.25 if s == 5 else 1.5)
			ace_bloom = (sin(TAU * ace_f * t2) * 0.20 + sin(TAU * ace_f * 2.0 * t2) * 0.07) * e2
		samples[i] = (bell + pluck + sub + ace_bloom) * 0.90
	return _make_wav(samples)

static func generate_beep(freq: float, dur: float, gain: float = 0.65) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var fade_in: float = _smooth_attack(t, 0.005)
		var fade_out: float = minf(1.0, (dur - t) / 0.016)
		var tone: float = sin(TAU * freq * t) * 0.88 + sin(TAU * freq * 2.0 * t) * 0.12
		samples[i] = tone * fade_in * fade_out * gain
	return _make_wav(samples)

static func generate_switch() -> AudioStreamWAV:
	# 44100 Hz tactical fabric brush + two crisp dry filtered-noise clicks (ZERO sine pings)
	var sr: float = float(GUNSHOT_SAMPLE_RATE)
	var dt: float = 1.0 / sr
	var dur: float = 0.105
	var count: int = int(sr * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 515
	var f_brush: float = clampf(2.0 * sin(PI * 920.0 * dt), 0.02, 0.65)
	var f_c1: float = clampf(2.0 * sin(PI * 1750.0 * dt), 0.02, 0.65)
	var f_c2: float = clampf(2.0 * sin(PI * 2650.0 * dt), 0.02, 0.65)
	var br_lp: float = 0.0
	var br_bp: float = 0.0
	var c1_lp: float = 0.0
	var c1_bp: float = 0.0
	var c2_lp: float = 0.0
	var c2_bp: float = 0.0
	var prev_w: float = 0.0
	var k_br: float = exp(-36.0 * dt)
	var env_br: float = 1.0
	for i: int in range(count):
		var t: float = float(i) * dt
		var w: float = rng.randf_range(-1.0, 1.0)
		var edge: float = (w - prev_w) * 0.5
		prev_w = w
		var br_hp: float = w - br_lp - 1.35 * br_bp
		br_bp += f_brush * br_hp
		br_lp += f_brush * br_bp
		var brush: float = br_bp * 0.62 * env_br * _smooth_attack(t, 0.004)
		var d1: float = (t - 0.014) * 165.0
		var c1_env: float = exp(-d1 * d1)
		var c1_hp: float = w - c1_lp - 1.02 * c1_bp
		c1_bp += f_c1 * c1_hp
		c1_lp += f_c1 * c1_bp
		var click1: float = (c1_bp * 1.40 + edge * 0.38) * c1_env
		var d2: float = (t - 0.048) * 185.0
		var c2_env: float = exp(-d2 * d2)
		var c2_hp: float = w - c2_lp - 0.96 * c2_bp
		c2_bp += f_c2 * c2_hp
		c2_lp += f_c2 * c2_bp
		var click2: float = (c2_bp * 1.52 + edge * 0.44) * c2_env
		samples[i] = (brush + click1 * 0.88 + click2 * 0.95) * 0.90
		env_br *= k_br
	return _make_wav(samples, GUNSHOT_SAMPLE_RATE)

static func generate_utility_pop(kind: int) -> AudioStreamWAV:
	var dur: float = 0.50 if kind == GameEnums.UtilityType.HEAL else 0.45
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2000 + kind * 73
	var lp: float = 0.0
	var lp2: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var n: float = rng.randf_range(-1.0, 1.0)
		match kind:
			GameEnums.UtilityType.SMOKE:
				var env: float = exp(-t * 4.8) * _smooth_attack(t, 0.018)
				lp += (0.10 + 0.14 * exp(-t * 4.0)) * (n - lp)
				var puff: float = sin(TAU * (165.0 - 75.0 * minf(1.0, t * 2.5)) * t) * exp(-t * 14.0) * 0.28
				samples[i] = (lp * 0.92 + puff) * env
			GameEnums.UtilityType.FLASH:
				var env: float = exp(-t * 13.0) * _smooth_attack(t, 0.002)
				lp += 0.55 * (n - lp)
				# Restrained crystalline ring (no ear-splitting 2400Hz pure whistle)
				var ring: float = (sin(TAU * 1680.0 * t) * 0.20 + sin(TAU * 2520.0 * t) * 0.09) * exp(-t * 7.5)
				samples[i] = lp * env * 0.68 + ring
			GameEnums.UtilityType.MOLLY:
				var env: float = exp(-t * 4.0) * _smooth_attack(t, 0.010)
				lp += 0.20 * (n - lp)
				var glass: float = (sin(TAU * 2140.0 * t) * 0.18 + sin(TAU * 3190.0 * t) * 0.10 + n * 0.25) * exp(-t * 36.0)
				var crackle: float = 1.0 if sin(TAU * 19.0 * t + n * 2.8) > 0.78 else 0.0
				phase += TAU * (145.0 - 55.0 * minf(1.0, t * 2.0)) * dt
				samples[i] = (lp * 0.78 + n * crackle * 0.36 + sin(phase) * 0.32) * env + glass
			GameEnums.UtilityType.HEAL:
				# Calming serene jade major-9th arpeggiated bloom
				var env: float = exp(-t * 3.8) * _smooth_attack(t, 0.025)
				var n1: float = sin(TAU * 523.25 * t) * 0.30
				var n2: float = sin(TAU * 659.25 * maxf(0.0, t - 0.035)) * 0.24 * _smooth_attack(t - 0.035, 0.02)
				var n3: float = sin(TAU * 783.99 * maxf(0.0, t - 0.075)) * 0.20 * _smooth_attack(t - 0.075, 0.02)
				var n4: float = sin(TAU * 1174.66 * maxf(0.0, t - 0.115)) * 0.10 * _smooth_attack(t - 0.115, 0.025)
				samples[i] = (n1 + n2 + n3 + n4) * env
			_:
				# Sleek cryo-EMP pulse
				var env: float = exp(-t * 5.6) * _smooth_attack(t, 0.008)
				lp += 0.32 * (n - lp)
				lp2 += 0.07 * (n - lp2)
				phase += TAU * (220.0 - 115.0 * minf(1.0, t * 2.5)) * dt
				var frost: float = sin(TAU * 1840.0 * t) * exp(-t * 16.0) * 0.14
				samples[i] = (sin(phase) * 0.44 + (lp - lp2) * 0.42 + frost) * env
	return _make_wav(samples)

static func generate_round_banner(is_victory: bool) -> AudioStreamWAV:
	var dur: float = 0.62
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var notes: PackedFloat32Array
	if is_victory:
		notes = PackedFloat32Array([392.0, 523.25, 659.25])
	else:
		notes = PackedFloat32Array([311.13, 277.18, 220.0])
	var offsets: PackedFloat32Array = PackedFloat32Array([0.0, 0.115, 0.23])
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var out: float = 0.0
		# Smoothly overlapping warm chordal notes (no harsh discontinuous jumps)
		for k: int in range(3):
			var nt: float = t - offsets[k]
			if nt >= 0.0:
				var f: float = notes[k]
				var ne: float = exp(-nt * 5.8) * _smooth_attack(nt, 0.012)
				out += (sin(TAU * f * nt) * 0.26 + sin(TAU * f * 2.0 * nt) * 0.065) * ne
		samples[i] = out * 0.90
	return _make_wav(samples)

static func generate_ui_click() -> AudioStreamWAV:
	var dur: float = 0.042
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 115.0) * _smooth_attack(t, 0.0018)
		samples[i] = (sin(TAU * 980.0 * t) * 0.28 + sin(TAU * 1960.0 * t) * 0.09) * env
	return _make_wav(samples)

static func generate_buy_open() -> AudioStreamWAV:
	var dur: float = 0.14
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4101
	var lp: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var u: float = t / dur
		var env: float = sin(PI * u) * (1.0 - 0.30 * u)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (0.08 + 0.32 * u) * (n - lp)
		phase += TAU * (340.0 + 480.0 * u * u) * dt
		var sweep: float = sin(phase) * 0.18 * exp(-t * 15.0)
		var tick: float = sin(TAU * 1320.0 * t) * exp(-pow((t - 0.032) * 145.0, 2.0)) * 0.20
		samples[i] = lp * env * 0.34 + sweep + tick
	return _make_wav(samples)

static func generate_buy_close() -> AudioStreamWAV:
	var dur: float = 0.11
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4102
	var lp: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var u: float = t / dur
		var env: float = sin(PI * u) * exp(-u * 1.4)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (0.30 - 0.24 * u) * (n - lp)
		phase += TAU * (620.0 - 300.0 * u) * dt
		var sweep: float = sin(phase) * 0.16 * exp(-t * 18.0)
		samples[i] = lp * env * 0.30 + sweep
	return _make_wav(samples)

static func generate_buy_hover() -> AudioStreamWAV:
	var dur: float = 0.026
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 170.0) * _smooth_attack(t, 0.0018)
		samples[i] = (sin(TAU * 1480.0 * t) * 0.30 + sin(TAU * 2220.0 * t) * 0.12) * env
	return _make_wav(samples)

static func generate_buy_weapon() -> AudioStreamWAV:
	var dur: float = 0.27
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4201
	var lp: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.34 * (n - lp)
		phase += TAU * (145.0 * exp(-t * 18.0) + 64.0) * dt
		var thump: float = sin(phase) * exp(-t * 42.0) * _smooth_attack(t, 0.003) * 0.44
		var clack_env: float = exp(-pow((t - 0.052) * 125.0, 2.0))
		var clack: float = (lp * 0.56 + sin(TAU * 1760.0 * t) * 0.26) * clack_env * 0.48
		var chime1: float = sin(TAU * 784.0 * t) * exp(-pow((t - 0.012) * 18.0, 2.0)) * 0.20
		var chime2: float = 0.0
		if t >= 0.058:
			var t2: float = t - 0.058
			chime2 = (sin(TAU * 1174.66 * t2) * 0.24 + sin(TAU * 1760.0 * t2) * 0.09) * exp(-t2 * 14.0) * _smooth_attack(t2, 0.004)
		samples[i] = (thump + clack + chime1 + chime2) * 0.90
	return _make_wav(samples)

static func generate_buy_armor() -> AudioStreamWAV:
	var dur: float = 0.28
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4202
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var snap: float = (rng.randf_range(-1.0, 1.0) * 0.28 + sin(TAU * 520.0 * t) * 0.38) * exp(-t * 58.0) * _smooth_attack(t, 0.002)
		var swell_env: float = sin(PI * minf(1.0, t / dur)) * exp(-maxf(0.0, t - 0.06) * 8.5)
		phase += TAU * (330.0 + 310.0 * (1.0 - exp(-t * 10.0))) * dt
		var hum: float = (sin(phase) * 0.26 + sin(phase * 1.5) * 0.16 + sin(phase * 2.0) * 0.08) * swell_env
		var lock_chime: float = 0.0
		if t >= 0.075:
			var lt: float = t - 0.075
			lock_chime = sin(TAU * 987.77 * lt) * exp(-lt * 16.0) * _smooth_attack(lt, 0.004) * 0.22
		samples[i] = (snap * 0.62 + hum + lock_chime) * 0.90
	return _make_wav(samples)

static func generate_buy_utility() -> AudioStreamWAV:
	var dur: float = 0.19
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4203
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var click: float = (rng.randf_range(-1.0, 1.0) * 0.32 + sin(TAU * 880.0 * t) * 0.30) * exp(-t * 72.0) * _smooth_attack(t, 0.002)
		var pip: float = 0.0
		if t >= 0.045:
			var t2: float = t - 0.045
			pip = (sin(TAU * 1046.5 * t2) * 0.26 + sin(TAU * 1567.98 * t2) * 0.14) * exp(-t2 * 22.0) * _smooth_attack(t2, 0.003)
		samples[i] = (click * 0.68 + pip) * 0.88
	return _make_wav(samples)

static func generate_buy_refund() -> AudioStreamWAV:
	var dur: float = 0.20
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n1: float = sin(TAU * 880.0 * t) * exp(-t * 24.0) * _smooth_attack(t, 0.004) * 0.26
		var n2: float = 0.0
		if t >= 0.065:
			var t2: float = t - 0.065
			n2 = sin(TAU * 587.33 * t2) * exp(-t2 * 18.0) * _smooth_attack(t2, 0.004) * 0.28
		samples[i] = (n1 + n2) * 0.90
	return _make_wav(samples)

static func generate_buy_error() -> AudioStreamWAV:
	# Clean muted double low denial thud (no harsh square-ish buzz)
	var dur: float = 0.17
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var e1: float = exp(-pow((t - 0.030) * 44.0, 2.0))
		var e2: float = exp(-pow((t - 0.118) * 42.0, 2.0))
		var raw: float = sin(TAU * 185.0 * t) * 0.44 + sin(TAU * 277.0 * t) * 0.16
		samples[i] = raw * (e1 + e2 * 0.85) * 0.78
	return _make_wav(samples)

static func generate_buy_request() -> AudioStreamWAV:
	var dur: float = 0.22
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p1: float = sin(TAU * 880.0 * t) * exp(-t * 28.0) * _smooth_attack(t, 0.003) * 0.24
		var p2: float = 0.0
		if t >= 0.072:
			var t2: float = t - 0.072
			p2 = (sin(TAU * 1318.5 * t2) * 0.22 + sin(TAU * 1975.5 * t2) * 0.08) * exp(-t2 * 16.0) * _smooth_attack(t2, 0.003)
		samples[i] = (p1 + p2) * 0.88
	return _make_wav(samples)

static func generate_obj_plant_start() -> AudioStreamWAV:
	var dur: float = 0.25
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var u: float = t / dur
		var env: float = sin(PI * u) * 0.62
		phase += TAU * lerpf(310.0, 760.0, u * u) * dt
		samples[i] = (sin(phase) * 0.68 + sin(phase * 2.0) * 0.16) * env
	return _make_wav(samples)

static func generate_obj_planted() -> AudioStreamWAV:
	var dur: float = 0.58
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var env1: float = exp(-t * 6.0) * _smooth_attack(t, 0.007)
		phase += TAU * (118.0 - 46.0 * minf(1.0, t * 2.4)) * dt
		var sub: float = sin(phase) * env1 * 0.56
		var chime1: float = sin(TAU * 660.0 * t) * exp(-pow((t - 0.032) * 18.0, 2.0)) * 0.30
		var chime2: float = 0.0
		if t >= 0.135:
			var t2: float = t - 0.135
			chime2 = (sin(TAU * 880.0 * t2) * 0.34 + sin(TAU * 1320.0 * t2) * 0.16) * exp(-t2 * 8.5) * _smooth_attack(t2, 0.005)
		samples[i] = (sub + chime1 + chime2) * 0.90
	return _make_wav(samples)

static func generate_obj_defuse_start() -> AudioStreamWAV:
	var dur: float = 0.22
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p1: float = sin(TAU * 1160.0 * t) * exp(-t * 28.0) * _smooth_attack(t, 0.003) * 0.40
		var p2: float = 0.0
		if t >= 0.058:
			var t2: float = t - 0.058
			p2 = (sin(TAU * 1540.0 * t2) * 0.36 + sin(TAU * 2310.0 * t2) * 0.12) * exp(-t2 * 22.0) * _smooth_attack(t2, 0.003)
		samples[i] = (p1 + p2) * 0.90
	return _make_wav(samples)

static func generate_obj_half_defuse() -> AudioStreamWAV:
	var dur: float = 0.44
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n1: float = (sin(TAU * 784.0 * t) * 0.32 + sin(TAU * 1568.0 * t) * 0.10) * exp(-t * 14.0) * _smooth_attack(t, 0.004)
		var n2: float = 0.0
		if t >= 0.10:
			var t2: float = t - 0.10
			n2 = (sin(TAU * 1174.66 * t2) * 0.38 + sin(TAU * 1760.0 * t2) * 0.14) * exp(-t2 * 9.0) * _smooth_attack(t2, 0.004)
		samples[i] = (n1 + n2) * 0.90
	return _make_wav(samples)

static func generate_obj_defused() -> AudioStreamWAV:
	var dur: float = 0.72
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var env: float = exp(-t * 4.0) * _smooth_attack(t, 0.012)
		phase += TAU * lerpf(920.0, 210.0, minf(1.0, t * 1.7)) * dt
		var sweep: float = sin(phase) * 0.22 * exp(-t * 6.5)
		var chord: float = (sin(TAU * 523.25 * t) * 0.28 + sin(TAU * 659.25 * t) * 0.22 + sin(TAU * 783.99 * t) * 0.14 + sin(TAU * 1046.5 * t) * 0.12) * env
		samples[i] = (sweep + chord) * 0.90
	return _make_wav(samples)

static func generate_obj_explosion() -> AudioStreamWAV:
	var dur: float = 1.95
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8842
	var lp: float = 0.0
	var phase_sub: float = 0.0
	var phase_snap: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.010)
		var boom_env: float = exp(-t * 2.05) * attack
		phase_sub += TAU * (32.0 + 98.0 * exp(-t * 5.6)) * dt
		var sub: float = sin(phase_sub) * boom_env * 0.78
		var noise: float = rng.randf_range(-1.0, 1.0)
		var cutoff: float = clampf(0.055 + 0.54 * exp(-t * 4.0), 0.04, 0.68)
		lp += cutoff * (noise - lp)
		var roar: float = lp * exp(-t * 1.55) * 0.66 * attack
		phase_snap += TAU * (210.0 * exp(-t * 22.0) + 55.0) * dt
		var snap: float = sin(phase_snap) * exp(-t * 11.5) * 0.36
		samples[i] = tanh((sub + roar + snap) * 1.18) * 0.94
	return _make_wav(samples)
