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
			crack_fc = 3450.0
			crack_gain = 0.84
			crack_decay = 90.0
			air_edge_gain = 0.28
			bark_fc = 1520.0
			bark_gain = 0.88
			bark_decay = 35.0
			bark_q_damp = 0.90
			blast_fc_hi = 3800.0
			blast_fc_lo = 380.0
			blast_fc_decay = 28.0
			blast_drive = 2.45
			blast_bias = 0.28
			blast_gain = 0.88
			blast_decay = 23.0
			sub_hi = 126.0
			sub_lo = 58.0
			sub_gain = 0.36
			sub_decay = 34.0
			rumble_fc = 170.0
			rumble_gain = 0.22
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
			crack_fc = 2850.0
			crack_gain = 1.08
			crack_decay = 58.0
			air_edge_gain = 0.44
			bark_fc = 1040.0
			bark_gain = 1.12
			bark_decay = 19.0
			bark_q_damp = 0.90
			blast_fc_hi = 3300.0
			blast_fc_lo = 220.0
			blast_fc_decay = 15.0
			blast_drive = 3.6
			blast_bias = 0.42
			blast_gain = 1.15
			blast_decay = 11.5
			sub_hi = 114.0
			sub_lo = 42.0
			sub_gain = 0.78
			sub_decay = 20.0
			rumble_fc = 145.0
			rumble_gain = 0.58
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
			crack_fc = 4500.0
			crack_gain = 0.86
			crack_decay = 110.0
			air_edge_gain = 0.40
			bark_fc = 1920.0
			bark_gain = 0.76
			bark_decay = 44.0
			bark_q_damp = 0.88
			blast_fc_hi = 4100.0
			blast_fc_lo = 460.0
			blast_fc_decay = 34.0
			blast_drive = 2.35
			blast_bias = 0.26
			blast_gain = 0.82
			blast_decay = 29.0
			sub_hi = 130.0
			sub_lo = 62.0
			sub_gain = 0.26
			sub_decay = 40.0
			rumble_fc = 185.0
			rumble_gain = 0.16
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
			crack_fc = 2650.0
			crack_gain = 0.36
			crack_decay = 98.0
			air_edge_gain = 0.14
			bark_fc = 1320.0
			bark_gain = 0.46
			bark_decay = 42.0
			bark_q_damp = 1.05
			blast_fc_hi = 2200.0
			blast_fc_lo = 310.0
			blast_fc_decay = 32.0
			blast_drive = 1.55
			blast_bias = 0.18
			blast_gain = 0.56
			blast_decay = 30.0
			sub_hi = 118.0
			sub_lo = 54.0
			sub_gain = 0.32
			sub_decay = 36.0
			rumble_fc = 155.0
			rumble_gain = 0.16
			rumble_decay = 28.0
			is_silenced = true
			vent_fc = 4150.0
			vent_gain = 0.54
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
			crack_fc = 3850.0
			crack_gain = 1.24
			crack_decay = 62.0
			air_edge_gain = 0.52
			bark_fc = 1340.0
			bark_gain = 1.22
			bark_decay = 17.5
			bark_q_damp = 0.78
			blast_fc_hi = 4200.0
			blast_fc_lo = 260.0
			blast_fc_decay = 16.5
			blast_drive = 3.45
			blast_bias = 0.39
			blast_gain = 1.16
			blast_decay = 12.2
			sub_hi = 128.0
			sub_lo = 46.0
			sub_gain = 0.74
			sub_decay = 21.0
			rumble_fc = 155.0
			rumble_gain = 0.50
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
			crack_fc = 4950.0
			crack_gain = 0.88
			crack_decay = 118.0
			air_edge_gain = 0.44
			bark_fc = 2150.0
			bark_gain = 0.80
			bark_decay = 48.0
			bark_q_damp = 0.86
			blast_fc_hi = 4400.0
			blast_fc_lo = 520.0
			blast_fc_decay = 38.0
			blast_drive = 2.4
			blast_bias = 0.25
			blast_gain = 0.80
			blast_decay = 32.0
			sub_hi = 132.0
			sub_lo = 65.0
			sub_gain = 0.24
			sub_decay = 42.0
			rumble_fc = 195.0
			rumble_gain = 0.15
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
			crack_fc = 2350.0
			crack_gain = 0.34
			crack_decay = 104.0
			air_edge_gain = 0.12
			bark_fc = 1120.0
			bark_gain = 0.44
			bark_decay = 44.0
			bark_q_damp = 1.08
			blast_fc_hi = 2100.0
			blast_fc_lo = 300.0
			blast_fc_decay = 34.0
			blast_drive = 1.62
			blast_bias = 0.19
			blast_gain = 0.58
			blast_decay = 32.0
			sub_hi = 112.0
			sub_lo = 52.0
			sub_gain = 0.42
			sub_decay = 38.0
			rumble_fc = 150.0
			rumble_gain = 0.22
			rumble_decay = 30.0
			is_silenced = true
			vent_fc = 4050.0
			vent_gain = 0.58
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
			crack_fc = 2550.0
			crack_gain = 1.06
			crack_decay = 52.0
			air_edge_gain = 0.42
			bark_fc = 840.0
			bark_gain = 1.10
			bark_decay = 16.0
			bark_q_damp = 0.90
			blast_fc_hi = 3100.0
			blast_fc_lo = 210.0
			blast_fc_decay = 14.0
			blast_drive = 3.55
			blast_bias = 0.40
			blast_gain = 1.18
			blast_decay = 10.5
			sub_hi = 108.0
			sub_lo = 38.0
			sub_gain = 0.92
			sub_decay = 18.0
			rumble_fc = 135.0
			rumble_gain = 0.68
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
			crack_fc = 2650.0
			crack_gain = 0.94
			crack_decay = 68.0
			air_edge_gain = 0.36
			bark_fc = 960.0
			bark_gain = 1.04
			bark_decay = 24.0
			bark_q_damp = 0.92
			blast_fc_hi = 2850.0
			blast_fc_lo = 225.0
			blast_fc_decay = 20.0
			blast_drive = 3.15
			blast_bias = 0.36
			blast_gain = 1.08
			blast_decay = 16.0
			sub_hi = 106.0
			sub_lo = 42.0
			sub_gain = 0.72
			sub_decay = 24.0
			rumble_fc = 140.0
			rumble_gain = 0.52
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
			crack_fc = 3500.0
			crack_gain = 0.96
			crack_decay = 78.0
			air_edge_gain = 0.38
			bark_fc = 1280.0
			bark_gain = 0.94
			bark_decay = 28.0
			bark_q_damp = 0.84
			blast_fc_hi = 3950.0
			blast_fc_lo = 340.0
			blast_fc_decay = 22.0
			blast_drive = 2.75
			blast_bias = 0.32
			blast_gain = 0.96
			blast_decay = 18.5
			sub_hi = 122.0
			sub_lo = 52.0
			sub_gain = 0.52
			sub_decay = 28.0
			rumble_fc = 165.0
			rumble_gain = 0.36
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
			crack_fc = 4550.0
			crack_gain = 1.26
			crack_decay = 65.0
			air_edge_gain = 0.54
			bark_fc = 1680.0
			bark_gain = 1.14
			bark_decay = 20.0
			bark_q_damp = 0.76
			blast_fc_hi = 4450.0
			blast_fc_lo = 275.0
			blast_fc_decay = 18.0
			blast_drive = 3.35
			blast_bias = 0.37
			blast_gain = 1.10
			blast_decay = 14.0
			sub_hi = 118.0
			sub_lo = 46.0
			sub_gain = 0.68
			sub_decay = 22.0
			rumble_fc = 152.0
			rumble_gain = 0.44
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
			crack_fc = 2150.0
			crack_gain = 0.36
			crack_decay = 86.0
			air_edge_gain = 0.14
			bark_fc = 920.0
			bark_gain = 0.56
			bark_decay = 34.0
			bark_q_damp = 1.06
			blast_fc_hi = 2350.0
			blast_fc_lo = 275.0
			blast_fc_decay = 27.0
			blast_drive = 1.78
			blast_bias = 0.20
			blast_gain = 0.68
			blast_decay = 24.0
			sub_hi = 116.0
			sub_lo = 48.0
			sub_gain = 0.56
			sub_decay = 30.0
			rumble_fc = 148.0
			rumble_gain = 0.30
			rumble_decay = 23.0
			is_silenced = true
			vent_fc = 3250.0
			vent_gain = 0.66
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
			crack_fc = 3300.0
			crack_gain = 1.14
			crack_decay = 66.0
			air_edge_gain = 0.48
			bark_fc = 1640.0
			bark_gain = 1.42
			bark_decay = 21.0
			bark_q_damp = 0.74
			blast_fc_hi = 4150.0
			blast_fc_lo = 255.0
			blast_fc_decay = 18.0
			blast_drive = 3.45
			blast_bias = 0.42
			blast_gain = 1.18
			blast_decay = 14.5
			sub_hi = 124.0
			sub_lo = 46.0
			sub_gain = 0.88
			sub_decay = 23.0
			rumble_fc = 155.0
			rumble_gain = 0.48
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
			crack_fc = 4750.0
			crack_gain = 1.28
			crack_decay = 60.0
			air_edge_gain = 0.60
			bark_fc = 1650.0
			bark_gain = 1.04
			bark_decay = 19.0
			bark_q_damp = 0.80
			blast_fc_hi = 4550.0
			blast_fc_lo = 295.0
			blast_fc_decay = 16.0
			blast_drive = 3.25
			blast_bias = 0.35
			blast_gain = 1.08
			blast_decay = 13.0
			sub_hi = 126.0
			sub_lo = 48.0
			sub_gain = 0.62
			sub_decay = 23.0
			rumble_fc = 158.0
			rumble_gain = 0.42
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
			crack_fc = 3200.0
			crack_gain = 1.16
			crack_decay = 52.0
			air_edge_gain = 0.50
			bark_fc = 980.0
			bark_gain = 1.22
			bark_decay = 14.0
			bark_q_damp = 0.82
			blast_fc_hi = 3900.0
			blast_fc_lo = 200.0
			blast_fc_decay = 12.5
			blast_drive = 3.75
			blast_bias = 0.42
			blast_gain = 1.24
			blast_decay = 9.5
			sub_hi = 112.0
			sub_lo = 38.0
			sub_gain = 0.94
			sub_decay = 18.0
			rumble_fc = 136.0
			rumble_gain = 0.68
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
			crack_fc = 3750.0
			crack_gain = 1.36
			crack_decay = 44.0
			air_edge_gain = 0.62
			bark_fc = 1140.0
			bark_gain = 1.30
			bark_decay = 11.2
			bark_q_damp = 0.80
			blast_fc_hi = 4450.0
			blast_fc_lo = 170.0
			blast_fc_decay = 10.5
			blast_drive = 4.05
			blast_bias = 0.45
			blast_gain = 1.32
			blast_decay = 7.4
			sub_hi = 116.0
			sub_lo = 34.0
			sub_gain = 1.24
			sub_decay = 14.5
			rumble_fc = 128.0
			rumble_gain = 0.84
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
			crack_fc = 3150.0
			crack_gain = 0.88
			crack_decay = 72.0
			air_edge_gain = 0.34
			bark_fc = 1220.0
			bark_gain = 1.02
			bark_decay = 25.0
			bark_q_damp = 0.86
			blast_fc_hi = 3350.0
			blast_fc_lo = 250.0
			blast_fc_decay = 20.0
			blast_drive = 2.95
			blast_bias = 0.35
			blast_gain = 1.02
			blast_decay = 17.0
			sub_hi = 114.0
			sub_lo = 46.0
			sub_gain = 0.60
			sub_decay = 26.0
			rumble_fc = 148.0
			rumble_gain = 0.44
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
			crack_fc = 2850.0
			crack_gain = 1.02
			crack_decay = 60.0
			air_edge_gain = 0.40
			bark_fc = 1020.0
			bark_gain = 1.22
			bark_decay = 20.0
			bark_q_damp = 0.82
			blast_fc_hi = 3650.0
			blast_fc_lo = 210.0
			blast_fc_decay = 16.0
			blast_drive = 3.55
			blast_bias = 0.42
			blast_gain = 1.16
			blast_decay = 13.5
			sub_hi = 110.0
			sub_lo = 40.0
			sub_gain = 0.84
			sub_decay = 20.0
			rumble_fc = 138.0
			rumble_gain = 0.62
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

	# Clean, Valorant-inspired tactical tuning: tight low end, crisp transients, distinct mid-band bark
	var eff_crack_gain: float = crack_gain * 1.12
	var eff_air_edge_gain: float = air_edge_gain * 1.05
	var eff_bark_gain: float = bark_gain * 1.08
	var eff_blast_fc_lo: float = maxf(240.0, blast_fc_lo * 1.12)
	var eff_blast_gain: float = blast_gain * 0.90
	var eff_sub_gain: float = sub_gain * (0.28 if is_silenced else 0.40)
	var eff_sub_decay: float = maxf(18.0, sub_decay * 1.25)
	var eff_rumble_fc: float = minf(rumble_fc, 145.0)
	var eff_rumble_gain: float = rumble_gain * (0.26 if is_silenced else 0.36)
	var eff_rumble_decay: float = maxf(13.0, rumble_decay * 1.22)
	var thonk_fc: float = clampf(sub_hi * 1.85, 175.0, 260.0)
	var thonk_gain: float = (0.14 if is_silenced else 0.22) * (0.65 + clampf(sub_gain, 0.35, 1.4) * 0.28)
	var thonk_decay: float = maxf(24.0, eff_sub_decay * 1.38)
	var eff_target_rms: float = target_rms * (0.94 if is_silenced else 0.96)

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
	# Gentle high-pass cutoff scaled by weapon weight so light guns stay crisp & heavy guns stay tight
	var hp_fc: float = clampf(118.0 - sub_gain * 36.0, 62.0, 110.0)
	var f_hp: float = clampf(exp(-TAU * hp_fc * dt), 0.95, 0.996)
	var f_mech1: float = clampf(2.0 * sin(PI * mech1_fc * dt), 0.02, 0.65)
	var f_mech2: float = clampf(2.0 * sin(PI * mech2_fc * dt), 0.02, 0.65)
	var f_mech3: float = clampf(2.0 * sin(PI * mech3_fc * dt), 0.02, 0.65)
	var bias_offset: float = tanh(blast_bias)
	var sub_bias_offset: float = tanh(0.10)
	var nwave_dur_s: float = nwave_ms * 0.001
	var inv_attack: float = 1.0 / maxf(attack_s, 0.0001)
	var sub_hi_clamped: float = minf(sub_hi * 1.06, 145.0)
	var sub_lo_clamped: float = maxf(40.0, minf(sub_lo * 0.94, sub_hi_clamped))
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
	var hp_prev_x: float = 0.0
	var hp_prev_y: float = 0.0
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

		# 3. Tight Sub Punch — controlled low-end tap, no muddy drone
		rumble_lp += f_rumble * (pink - rumble_lp)
		rumble_lp2 += f_rumble * (rumble_lp - rumble_lp2)
		var rumble: float = rumble_lp2 * 1.35 * eff_rumble_gain * env_rumble
		sub_mod_lp += 0.035 * (w - sub_mod_lp)
		var inst_sub_f: float = sub_lo_clamped + sub_span * env_sub_f
		sub_phase += TAU * inst_sub_f * (1.0 + sub_mod_lp * 0.22) * dt
		var sub_kick: float = (tanh(sin(sub_phase) * 1.35 + 0.10) - sub_bias_offset) * env_sub * eff_sub_gain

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
		# Clean 1-pole high-pass to strip gross sub-bass mud and keep every gun tight
		var hp_y: float = f_hp * (hp_prev_y + out - hp_prev_x)
		hp_prev_x = out
		hp_prev_y = hp_y
		out = hp_y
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

	# Mastering: preserve crisp transient snap feeding _make_wav's gentle soft limiter
	var rms: float = sqrt(sum_sq / float(count))
	var rms_scale: float = (eff_target_rms * 1.25) / maxf(rms, 0.001)
	var peak_scale: float = 1.45 / peak
	var gain: float = minf(rms_scale, peak_scale)
	var post_trim: float = 0.94 if is_silenced else 1.04
	var eff_drive: float = 0.92 + (drive_out - 1.0) * 0.45
	for i: int in range(count):
		samples[i] = tanh(samples[i] * gain * eff_drive) * post_trim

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
	var dur: float = 0.13
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp_scuff: float = 0.0
	var lp_low: float = 0.0
	var lp_air: float = 0.0
	var phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	var f_var: float = 1.0 + float((seed_val % 17) - 8) * 0.018
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.0035)
		var env: float = exp(-t * 32.0) * attack
		var n: float = rng.randf_range(-1.0, 1.0)
		lp_scuff += 0.24 * (n - lp_scuff)
		lp_low += 0.055 * (n - lp_low)
		lp_air += 0.48 * (n - lp_air)
		var grit: float = (lp_scuff - lp_low) * 0.78
		var crisp: float = (lp_air - lp_scuff) * 0.22 * exp(-t * 68.0)
		phase += TAU * (108.0 * f_var - 40.0 * minf(1.0, t * 14.0)) * dt
		var heel: float = sin(phase) * exp(-t * 40.0) * 0.68
		var toe_env: float = exp(-pow((t - 0.042) * 68.0, 2.0)) * 0.30
		var toe: float = (lp_scuff * 0.85 + lp_low * 0.45) * toe_env
		samples[i] = (grit + crisp + heel) * env + toe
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
	var dur: float = 0.185 if is_headshot else 0.075
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5511 if is_headshot else 5512
	var phase: float = 0.0
	var phase_m1: float = 0.0
	var phase_m2: float = 0.0
	var sizzle_hp: float = 0.0
	var prev_noise: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		if is_headshot:
			# Crisp metallic spark-ricochet crack + subtle high spark sizzle tail
			var attack: float = _smooth_attack(t, 0.0009)
			var n: float = rng.randf_range(-1.0, 1.0)
			# High-pass noise for metallic crack and spark fizz
			var hp_n: float = n - prev_noise * 0.92
			prev_noise = n
			sizzle_hp = lerpf(sizzle_hp, hp_n, 0.55)

			var snap_env: float = exp(-t * 145.0) * attack
			var crack: float = hp_n * snap_env * 0.48

			# Inharmonic metallic ping with fast downward deflection bend
			var pitch_bend: float = 1.0 + 0.20 * exp(-t * 95.0)
			phase_m1 += TAU * (1860.0 * pitch_bend) * dt
			phase_m2 += TAU * (3040.0 * pitch_bend) * dt
			var ring_env: float = exp(-t * 30.0) * attack
			var ring: float = (
				sin(phase_m1) * 0.34
				+ sin(phase_m2) * 0.22 * exp(-t * 22.0)
				+ sin(TAU * 4620.0 * t) * 0.11 * exp(-t * 54.0)
			) * ring_env

			# Fine crackling spark sizzle tail
			var crackle_gate: float = 1.0 if rng.randf() > 0.72 else 0.18
			var sizzle_env: float = exp(-t * 16.0) * _smooth_attack(t, 0.004)
			var sizzle: float = sizzle_hp * sizzle_env * crackle_gate * 0.32

			# Tight low-mid impact punch
			var punch: float = sin(TAU * 260.0 * exp(-t * 24.0) * t) * exp(-t * 48.0) * 0.20
			samples[i] = tanh((crack + ring + sizzle + punch) * 1.18) * 0.88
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
	# E minor kill banner progression: 1K=E4, 2K=F#4, 3K=G4, 4K=A4
	# 5K+/Ace motif: E4 (grace) -> E4 (normal) [rest] E4 (grace) -> G4 (held)
	var s: int = clampi(streak, 1, 6)
	var is_ace: bool = s >= 5
	var dur: float = 1.05 if not is_ace else (3.40 if s == 5 else 3.65)
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var dt: float = 1.0 / float(SAMPLE_RATE)
	# E4=329.63, F#4=369.99, G4=392.00, A4=440.00
	var scale_freqs: PackedFloat32Array = PackedFloat32Array([329.6276, 369.9944, 391.9954, 440.0])
	var phase_sub: float = 0.0
	if not is_ace:
		var base_f: float = scale_freqs[s - 1]
		var octave_f: float = base_f * 2.0
		var third_h_f: float = base_f * 3.0
		for i: int in range(count):
			var t: float = float(i) * dt
			var attack: float = _smooth_attack(t, 0.0032)
			var env: float = exp(-t * 2.9) * attack
			# Grounded low tactile thump
			phase_sub += TAU * (104.0 * exp(-t * 16.0) + 52.0) * dt
			var sub: float = sin(phase_sub) * exp(-t * 11.5) * 0.36
			# Focused, dark metallic-glass tone with sustained ring
			var transient: float = sin(TAU * octave_f * t) * exp(-t * 28.0) * 0.14
			var tone: float = (
				sin(TAU * base_f * t) * 0.56
				+ sin(TAU * octave_f * t) * 0.16 * exp(-t * 2.2)
				+ sin(TAU * third_h_f * t) * 0.05 * exp(-t * 5.0)
			) * env
			samples[i] = (tone + transient + sub) * 0.90
	else:
		# Valorant-style Ace motif: E4 (grace) -> E4 (normal) [~0.5s rest] E4 (grace) -> G4 (quicker fade)
		var note_starts: PackedFloat32Array = PackedFloat32Array([0.0, 0.110, 0.610, 0.720])
		var note_freqs: PackedFloat32Array = PackedFloat32Array([329.6276, 329.6276, 329.6276, 391.9954])
		var note_decays: PackedFloat32Array = PackedFloat32Array([9.0, 3.2, 9.0, 1.85 if s == 5 else 1.70])
		var note_gains: PackedFloat32Array = PackedFloat32Array([0.74, 0.94, 0.78, 1.04])
		var note_is_grace: Array[bool] = [true, false, true, false]
		for i: int in range(count):
			var t: float = float(i) * dt
			var acc: float = 0.0
			for n_idx: int in range(4):
				var ns: float = note_starts[n_idx]
				if t < ns:
					continue
				var tn: float = t - ns
				var nf: float = note_freqs[n_idx]
				var is_grace: bool = note_is_grace[n_idx]
				var is_final: bool = n_idx == 3
				var att: float = _smooth_attack(tn, 0.0025 if is_grace else 0.0032)
				var n_env: float = exp(-tn * note_decays[n_idx]) * att
				var ng: float = note_gains[n_idx]
				# Subtle sub anchor (analytic phase integral), lighter on grace notes, deeper on final G4
				var sub_f0: float = 112.0 if is_final else 98.0
				var sub_end: float = 55.0 if is_final else 49.0
				var sub_phase: float = TAU * (sub_end * tn + (sub_f0 / 17.0) * (1.0 - exp(-tn * 17.0)))
				var sub_amp: float = 0.14 if is_grace else (0.36 if is_final else 0.25)
				var sub_dec: float = 14.0 if is_grace else (4.2 if is_final else 7.5)
				var n_sub: float = sin(sub_phase) * exp(-tn * sub_dec) * sub_amp
				var n_trans: float = sin(TAU * nf * 2.0 * tn) * exp(-tn * (28.0 if is_grace else 20.0)) * (0.10 if is_grace else 0.14)
				var n_tone: float = (
					sin(TAU * nf * tn) * 0.56
					+ sin(TAU * nf * 2.0 * tn) * 0.16 * exp(-tn * (4.0 if is_grace else 1.2))
					+ sin(TAU * nf * 3.0 * tn) * 0.048 * exp(-tn * (7.0 if is_grace else 2.8))
				) * n_env
				# Subtle dark G3 undertone on the final G4 payoff
				if is_final:
					n_tone += sin(TAU * 196.0 * tn) * 0.15 * exp(-tn * 1.95) * att
				acc += (n_tone + n_trans + n_sub) * ng
			samples[i] = acc * 0.88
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
	var dur: float = 0.048
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6103
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 105.0) * _smooth_attack(t, 0.0022)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.35 * (n - lp)
		var tone: float = sin(TAU * 820.0 * t) * 0.26 + sin(TAU * 1640.0 * t) * 0.07
		var tactile: float = lp * exp(-t * 210.0) * 0.16
		samples[i] = (tone + tactile) * env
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

static func generate_round_start() -> AudioStreamWAV:
	# Crisp authoritative tactical match-live horn & warm sub anchor
	var dur: float = 0.72
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var dt: float = 1.0 / float(SAMPLE_RATE)
	var phase_sub: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9411
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.008)
		var env: float = exp(-t * 3.8) * attack
		phase_sub += TAU * (65.41 + 48.0 * exp(-t * 14.0)) * dt
		var sub: float = tanh(sin(phase_sub) * 1.35) * exp(-t * 5.2) * 0.44
		# Warm fifth power chord with soft detuned shimmer
		var f1: float = 261.63 # C4
		var f2: float = 392.00 # G4
		var f3: float = 523.25 # C5
		var chord: float = (
			sin(TAU * f1 * t) * 0.26
			+ sin(TAU * (f1 * 1.004) * t) * 0.14
			+ sin(TAU * f2 * t) * 0.22
			+ sin(TAU * f3 * t) * 0.14 * exp(-t * 2.2)
		) * env
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.18 * (n - lp)
		var hit: float = lp * exp(-t * 38.0) * attack * 0.26
		samples[i] = (sub + chord + hit) * 0.90
	return _make_wav(samples)

static func generate_obj_beep(freq: float = 1320.0, dur: float = 0.09, gain: float = 0.62) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = _smooth_attack(t, 0.0025)
		var env: float = exp(-t * 34.0) * attack
		var fade_out: float = minf(1.0, (dur - t) / 0.012)
		var body: float = (
			sin(TAU * freq * t) * 0.56
			+ sin(TAU * freq * 1.5 * t) * 0.16 * exp(-t * 22.0)
			+ sin(TAU * freq * 2.0 * t) * 0.12 * exp(-t * 42.0)
		)
		var transient: float = sin(TAU * freq * 0.5 * t) * exp(-t * 68.0) * 0.18
		samples[i] = (body + transient) * env * fade_out * gain
	return _make_wav(samples)

static func _make_wav_stereo_loop(left: PackedFloat32Array, right: PackedFloat32Array, sample_rate: int = SAMPLE_RATE) -> AudioStreamWAV:
	var n: int = mini(left.size(), right.size())
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = true
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 4)
	# Crossfade tail into head for a click-free seamless loop
	var xfade: int = mini(int(float(sample_rate) * 0.25), n / 8)
	var inv_xf: float = 1.0 / maxf(1.0, float(xfade))
	for i: int in range(n):
		var sl: float = left[i]
		var sr: float = right[i]
		if i < xfade:
			var w: float = float(i) * inv_xf
			var tail_i: int = n - xfade + i
			sl = lerpf(left[tail_i], sl, w)
			sr = lerpf(right[tail_i], sr, w)
		sl = clampf(tanh(sl * 1.02) * 0.90, -1.0, 1.0)
		sr = clampf(tanh(sr * 1.02) * 0.90, -1.0, 1.0)
		var vl: int = int(sl * 32767.0)
		if vl < 0:
			vl += 65536
		var vr: int = int(sr * 32767.0)
		if vr < 0:
			vr += 65536
		var o: int = i * 4
		data[o] = vl & 0xFF
		data[o + 1] = (vl >> 8) & 0xFF
		data[o + 2] = vr & 0xFF
		data[o + 3] = (vr >> 8) & 0xFF
	wav.data = data
	return wav

static func generate_lobby_music() -> AudioStreamWAV:
	return _synth_street_theme("lobby")

static func generate_mode_music(variant: String) -> AudioStreamWAV:
	return _synth_street_theme(variant)

static func generate_preround_music() -> AudioStreamWAV:
	return _synth_street_theme("preround")

static func _synth_street_theme(variant: String) -> AudioStreamWAV:
	# Unified dark, courageous, bass-heavy street-level electronic/hip-hop/pop/global motif engine.
	# Shared key: F minor / F Phrygian (understated heroic tension) at 94 BPM (4 bars = 10.21s loop).
	var sr: int = SAMPLE_RATE
	var dt: float = 1.0 / float(sr)
	var bpm: float = 94.0
	var is_preround: bool = (variant == "preround")
	var seed_val: int = 8801
	var bass_drive: float = 1.85
	var pad_cut_base: float = 0.085
	var pad_cut_sway: float = 0.075
	var kick_gain: float = 0.44
	var snare_gain: float = 0.24
	var hat_gain: float = 0.095
	var perc_gain: float = 0.16
	var lead_gain: float = 0.20
	var lead_decay: float = 7.2
	var lead_mode: int = 0 # 0=koto/pluck, 1=brass-stab, 2=pop-synth, 3=kalimba, 4=gritty-lead, 5=rhodes-bell, 6=preround-tick

	# Per-mode rhythmic DNA & heroic motif (16 steps per bar, 4 bars = 64 steps; 0 = rest, >0 = Hz)
	var kick_pat: PackedInt32Array = PackedInt32Array([1,0,0,0, 0,0,1,0, 1,0,0,1, 0,0,0,0])
	var snare_pat: PackedInt32Array = PackedInt32Array([0,0,0,0, 1,0,0,0, 0,0,0,0, 1,0,0,0])
	var hat_pat: PackedInt32Array = PackedInt32Array([1,0,1,0, 1,0,1,1, 1,0,1,0, 1,1,1,1])
	var perc_pat: PackedInt32Array = PackedInt32Array([0,0,1,0, 0,1,0,0, 0,0,1,0, 0,0,1,0]) # global dembow/afro pocket
	var bass_pat: PackedInt32Array = PackedInt32Array([1,0,0,1, 0,0,1,0, 1,0,0,0, 0,0,1,0])

	# F minor / Phrygian heroic roots (F1, Db1, Eb1, C1)
	var bar_roots: PackedFloat32Array = PackedFloat32Array([43.65, 34.65, 38.89, 32.70])
	var bar_chords: Array = [
		[174.61, 207.65, 261.63, 311.13], # Fm7
		[138.59, 174.61, 207.65, 261.63], # Dbmaj7
		[155.56, 196.00, 233.08, 277.18], # Eb7
		[130.81, 155.56, 196.00, 246.94], # Cm7 (courageous pull back to Fm)
	]

	# F4=349.23, Gb4=369.99, Ab4=415.30, Bb4=466.16, C5=523.25, Db5=554.37, Eb5=622.25, F5=698.46
	var motif_notes: PackedFloat32Array = PackedFloat32Array([
		349.23, 0.0, 0.0, 415.30, 523.25, 0.0, 415.30, 0.0,
		0.0, 0.0, 369.99, 0.0, 349.23, 0.0, 0.0, 0.0,
	])

	match variant:
		"mode_competitive":
			# High-stakes DEFUSE hero theme: bold understated brass-stab motif + driving double-kick
			seed_val = 8813
			bpm = 96.0
			bass_drive = 2.05
			pad_cut_base = 0.095
			kick_pat = PackedInt32Array([1,0,0,1, 0,0,1,0, 1,0,1,0, 0,0,1,0])
			hat_pat = PackedInt32Array([1,1,1,0, 1,0,1,1, 1,1,1,0, 1,1,1,1])
			perc_pat = PackedInt32Array([0,0,1,0, 0,1,0,1, 0,0,1,0, 0,1,0,0])
			lead_mode = 1
			lead_gain = 0.24
			lead_decay = 4.6
			motif_notes = PackedFloat32Array([
				349.23, 0.0, 0.0, 0.0, 523.25, 0.0, 554.37, 0.0,
				523.25, 0.0, 415.30, 0.0, 369.99, 0.0, 349.23, 0.0,
			])
		"mode_quickplay":
			# Sleek futuristic pop-synth arpeggio + bouncy afrobeats groove
			seed_val = 8821
			bpm = 100.0
			bass_drive = 1.75
			pad_cut_base = 0.11
			kick_pat = PackedInt32Array([1,0,0,0, 0,0,1,0, 1,0,0,0, 0,0,1,0])
			perc_pat = PackedInt32Array([0,0,1,0, 0,0,1,0, 0,1,0,0, 1,0,1,0])
			hat_pat = PackedInt32Array([1,0,1,1, 1,0,1,0, 1,0,1,1, 1,1,1,0])
			lead_mode = 2
			lead_gain = 0.18
			lead_decay = 8.5
			motif_notes = PackedFloat32Array([
				523.25, 0.0, 622.25, 0.0, 698.46, 0.0, 523.25, 0.0,
				466.16, 0.0, 523.25, 415.30, 0.0, 349.23, 415.30, 0.0,
			])
		"mode_skirmish":
			# Close-quarters gritty kalimba/percussive riff + tight swung snare ghosts
			seed_val = 8837
			bpm = 92.0
			bass_drive = 2.15
			pad_cut_base = 0.075
			snare_pat = PackedInt32Array([0,0,0,0, 1,0,0,1, 0,0,0,0, 1,0,1,0])
			perc_pat = PackedInt32Array([0,1,0,0, 0,0,1,0, 0,1,0,1, 0,0,1,0])
			bass_pat = PackedInt32Array([1,0,1,0, 0,0,1,0, 1,0,0,1, 0,1,0,0])
			lead_mode = 3
			lead_gain = 0.22
			lead_decay = 9.5
			motif_notes = PackedFloat32Array([
				349.23, 0.0, 415.30, 349.23, 0.0, 466.16, 0.0, 415.30,
				349.23, 0.0, 369.99, 0.0, 311.13, 0.0, 349.23, 0.0,
			])
		"mode_deathmatch":
			# Urgent street-fight energy: heavy distorted bass + driving 16th hats + stabbing lead
			seed_val = 8849
			bpm = 104.0
			bass_drive = 2.65
			pad_cut_base = 0.09
			kick_pat = PackedInt32Array([1,0,0,1, 0,0,1,0, 1,0,1,0, 0,1,0,0])
			hat_pat = PackedInt32Array([1,1,1,1, 1,1,1,1, 1,1,1,1, 1,1,1,1])
			hat_gain = 0.08
			perc_pat = PackedInt32Array([0,0,1,0, 0,1,0,0, 0,0,1,1, 0,1,0,0])
			bass_pat = PackedInt32Array([1,0,1,0, 1,0,1,0, 1,0,1,1, 0,1,0,0])
			lead_mode = 4
			lead_gain = 0.21
			lead_decay = 6.2
			motif_notes = PackedFloat32Array([
				349.23, 369.99, 0.0, 349.23, 0.0, 523.25, 0.0, 369.99,
				349.23, 0.0, 369.99, 0.0, 415.30, 0.0, 349.23, 0.0,
			])
		"mode_practice":
			# Focused late-night studio beat: understated half-time pocket + warm bell chords
			seed_val = 8861
			bpm = 86.0
			bass_drive = 1.45
			pad_cut_base = 0.072
			kick_pat = PackedInt32Array([1,0,0,0, 0,0,0,0, 0,0,1,0, 0,0,0,0])
			snare_pat = PackedInt32Array([0,0,0,0, 0,0,0,0, 1,0,0,0, 0,0,0,0])
			hat_pat = PackedInt32Array([1,0,0,0, 1,0,1,0, 1,0,0,0, 1,0,1,0])
			perc_pat = PackedInt32Array([0,0,0,0, 0,0,1,0, 0,0,0,0, 0,0,1,0])
			bass_pat = PackedInt32Array([1,0,0,0, 0,0,0,0, 1,0,0,0, 0,0,0,0])
			snare_gain = 0.16
			perc_gain = 0.11
			lead_mode = 5
			lead_gain = 0.19
			lead_decay = 3.8
			motif_notes = PackedFloat32Array([
				523.25, 0.0, 0.0, 0.0, 415.30, 0.0, 0.0, 0.0,
				466.16, 0.0, 0.0, 0.0, 349.23, 0.0, 0.0, 0.0,
			])
		"preround":
			# Buy-phase tension: sparser locked-in 808 pulse + crisp clock-tick hats
			seed_val = 8893
			bpm = 108.0
			bass_drive = 2.0
			pad_cut_base = 0.068
			pad_cut_sway = 0.085
			kick_pat = PackedInt32Array([1,0,0,0, 0,0,0,0, 1,0,0,0, 0,0,0,0])
			snare_pat = PackedInt32Array([0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,1,0])
			snare_gain = 0.10
			hat_pat = PackedInt32Array([1,0,1,0, 1,0,1,0, 1,0,1,0, 1,0,1,1])
			hat_gain = 0.075
			perc_pat = PackedInt32Array([0,0,0,0, 1,0,0,0, 0,0,0,0, 1,0,0,0])
			perc_gain = 0.12
			bass_pat = PackedInt32Array([1,0,1,0, 1,0,1,0, 1,0,1,0, 1,0,1,0])
			lead_mode = 6
			lead_gain = 0.12
			lead_decay = 16.0
			motif_notes = PackedFloat32Array([
				349.23, 0.0, 0.0, 0.0, 523.25, 0.0, 0.0, 0.0,
				349.23, 0.0, 0.0, 0.0, 369.99, 0.0, 0.0, 0.0,
			])

	var beat_s: float = 60.0 / bpm
	var step_s: float = beat_s * 0.25 # 16th note
	var bar_s: float = beat_s * 4.0
	var total_s: float = bar_s * 4.0
	var n: int = int(float(sr) * total_s)
	var step_samples: int = maxi(1, int(float(sr) * step_s))
	var left: PackedFloat32Array = PackedFloat32Array()
	var right: PackedFloat32Array = PackedFloat32Array()
	left.resize(n)
	right.resize(n)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var ph_kick: float = 0.0
	var ph_808: float = 0.0
	var ph_perc: float = 0.0
	var ph_p0: float = 0.0
	var ph_p1: float = 0.0
	var ph_p2: float = 0.0
	var ph_p3: float = 0.0
	var ph_lead: float = 0.0
	var ph_lead2: float = 0.0
	var sn_lp: float = 0.0
	var hat_lp: float = 0.0
	var pad_lp_l: float = 0.0
	var pad_lp_r: float = 0.0
	var master_lp_l: float = 0.0
	var master_lp_r: float = 0.0

	var last_step: int = -1
	var step_t: float = 0.0
	var kick_t: float = 10.0
	var snare_t: float = 10.0
	var hat_t: float = 10.0
	var perc_t: float = 10.0
	var bass_t: float = 10.0
	var lead_t: float = 10.0
	var lead_freq: float = 349.23
	var bass_freq: float = 43.65
	var perc_freq: float = 185.0
	var sidechain: float = 1.0
	var bar_idx: int = 0
	var bar_t: float = 0.0
	var hat_vel: float = 1.0

	for i: int in range(n):
		var t: float = float(i) * dt
		var step_global: int = i / step_samples
		if step_global != last_step:
			last_step = step_global
			step_t = 0.0
			var step_in_bar: int = step_global % 16
			bar_idx = mini(3, (step_global / 16) % 4)
			var root: float = bar_roots[bar_idx]
			if kick_pat[step_in_bar] == 1:
				kick_t = 0.0
				ph_kick = 0.0
				sidechain = 0.28 # tight hip-hop ducking pump
			if snare_pat[step_in_bar] == 1:
				snare_t = 0.0
			if hat_pat[step_in_bar] == 1:
				hat_t = 0.0
				hat_vel = 1.0 if (step_in_bar % 4 == 0) else (0.58 if (step_in_bar % 2 == 0) else 0.78)
			if perc_pat[step_in_bar] == 1:
				perc_t = 0.0
				ph_perc = 0.0
				# Alternate global pitched hand-drum rim/tom notes
				perc_freq = 233.08 if (step_in_bar % 8 < 4) else 174.61
			if bass_pat[step_in_bar] == 1:
				bass_t = 0.0
				bass_freq = root
			var m_f: float = motif_notes[step_in_bar]
			if m_f > 0.0:
				# Slight heroic octave lift on bar 2/3 for understated narrative progression
				var oct: float = 1.0 if (bar_idx == 0 or bar_idx == 3) else (1.0 if variant == "mode_competitive" else 1.0)
				lead_freq = m_f * oct
				if bar_idx == 2 and variant != "preround":
					lead_freq *= 1.12246 # subtle courageous lift in bar 3
				lead_t = 0.0
		else:
			step_t += dt

		bar_t = fmod(t, bar_s)
		kick_t += dt
		snare_t += dt
		hat_t += dt
		perc_t += dt
		bass_t += dt
		lead_t += dt
		sidechain = minf(1.0, sidechain + dt * 3.8)

		var w: float = rng.randf_range(-1.0, 1.0)

		# 1. Punchy street-level kick
		var kick_sig: float = 0.0
		if kick_t < 0.24:
			var kf: float = 46.0 + 135.0 * exp(-kick_t * 32.0)
			ph_kick += TAU * kf * dt
			kick_sig = tanh(sin(ph_kick) * 1.55) * exp(-kick_t * 15.0) * _smooth_attack(kick_t, 0.002) * kick_gain

		# 2. Heavy dark saturated 808 sub-bass
		var b_sig: float = 0.0
		if bass_t < 0.9:
			var b_pitch: float = bass_freq * (1.0 + 0.45 * exp(-bass_t * 28.0))
			ph_808 += TAU * b_pitch * dt
			var b_env: float = _smooth_attack(bass_t, 0.008) * exp(-bass_t * (3.6 if is_preround else 2.6))
			b_sig = tanh((sin(ph_808) * 0.85 + sin(ph_808 * 2.0) * 0.18) * bass_drive) * b_env * 0.34

		# 3. Tight dry hip-hop snare / clap
		var sn_l: float = 0.0
		var sn_r: float = 0.0
		if snare_t < 0.22:
			sn_lp += 0.38 * (w - sn_lp)
			var sn_body: float = sin(TAU * (182.0 - 52.0 * minf(1.0, snare_t * 20.0)) * snare_t) * exp(-snare_t * 28.0) * 0.55
			var sn_snap: float = (w - sn_lp * 0.5) * exp(-snare_t * 24.0) * 0.72
			var clap_echo: float = (w - sn_lp * 0.4) * exp(-pow((snare_t - 0.011) * 130.0, 2.0)) * 0.38
			sn_l = (sn_body + sn_snap + clap_echo * 0.85) * snare_gain
			sn_r = (sn_body + sn_snap + clap_echo * 1.15) * snare_gain

		# 4. Crisp trap/hip-hop hi-hats
		var hat_sig: float = 0.0
		if hat_t < 0.09:
			hat_lp += 0.58 * (w - hat_lp)
			hat_sig = (w - hat_lp) * exp(-hat_t * 64.0) * hat_vel * hat_gain

		# 5. Global pitched hand-drum / rim accent (tabla/dembow pocket)
		var perc_sig: float = 0.0
		if perc_t < 0.14:
			var pf: float = perc_freq * (1.0 + 0.55 * exp(-perc_t * 48.0))
			ph_perc += TAU * pf * dt
			perc_sig = (sin(ph_perc) * 0.72 + (w - hat_lp) * 0.28) * exp(-perc_t * 26.0) * _smooth_attack(perc_t, 0.002) * perc_gain

		# 6. Dark understated courageous brass-pad chords
		var chord: Array = bar_chords[bar_idx]
		ph_p0 += TAU * float(chord[0]) * dt
		ph_p1 += TAU * float(chord[1]) * dt
		ph_p2 += TAU * float(chord[2]) * dt
		ph_p3 += TAU * float(chord[3]) * dt
		var pad_env: float = _smooth_attack(bar_t, 0.16) * (0.78 + 0.22 * sin(TAU * t / total_s)) * sidechain
		var raw_pl: float = (sin(ph_p0 * 0.996) * 0.28 + sin(ph_p1) * 0.20 + sin(ph_p2 * 1.004) * 0.18 + sin(ph_p3 * 0.998) * 0.12) * pad_env
		var raw_pr: float = (sin(ph_p0 * 1.004) * 0.28 + sin(ph_p1 * 0.997) * 0.20 + sin(ph_p2) * 0.18 + sin(ph_p3 * 1.003) * 0.12) * pad_env
		var lfo: float = 0.5 + 0.5 * sin(TAU * t / total_s)
		var p_cut: float = pad_cut_base + pad_cut_sway * lfo
		pad_lp_l += p_cut * (raw_pl - pad_lp_l)
		pad_lp_r += p_cut * (raw_pr - pad_lp_r)

		# 7. Mode-specific heroic motif voice
		var ld_l: float = 0.0
		var ld_r: float = 0.0
		if lead_t < 0.95:
			ph_lead += TAU * lead_freq * dt
			ph_lead2 += TAU * (lead_freq * 1.005) * dt
			var le: float = _smooth_attack(lead_t, 0.005 if lead_mode != 1 else 0.022) * exp(-lead_t * lead_decay)
			var l_raw: float = 0.0
			match lead_mode:
				1: # Heroic understated brass-stab
					l_raw = tanh((sin(ph_lead) * 0.55 + sin(ph_lead2) * 0.45 + sin(ph_lead * 2.0) * 0.25) * 1.65) * le * 0.85
				2: # Sleek futuristic pop-synth pluck
					l_raw = (sin(ph_lead) * 0.62 + sin(ph_lead * 2.0) * 0.28 * exp(-lead_t * 11.0) + sin(ph_lead * 3.0) * 0.10 * exp(-lead_t * 18.0)) * le
				3: # Global kalimba / wood-synth riff
					l_raw = (sin(ph_lead) * 0.72 + sin(ph_lead * 2.0) * 0.22 * exp(-lead_t * 22.0)) * le
				4: # Gritty urgent street-fight lead
					l_raw = tanh((sin(ph_lead) * 0.6 + sin(ph_lead * 1.5) * 0.35 + sin(ph_lead * 2.0) * 0.35) * 2.1) * le * 0.72
				5: # Warm studio Rhodes/bell chordal tone
					l_raw = (sin(ph_lead) * 0.58 + sin(ph_lead * 1.498) * 0.26 + sin(ph_lead * 2.0) * 0.14) * le * 0.88
				6: # Subtle preround clock-pulse ping
					l_raw = (sin(ph_lead * 2.0) * 0.65 + sin(ph_lead * 3.0) * 0.20) * le
				_: # Lobby koto/plucked global string anthem
					l_raw = (sin(ph_lead) * 0.60 + sin(ph_lead * 2.0) * 0.30 * exp(-lead_t * 14.0) + sin(ph_lead2 * 0.5) * 0.20) * le
			l_raw *= lead_gain * (0.65 + 0.35 * sidechain)
			var pan: float = 0.5 + 0.24 * sin(t * 1.7)
			ld_l = l_raw * (1.0 - pan * 0.35)
			ld_r = l_raw * (0.65 + pan * 0.35)

		# Mix with warm master glue
		var mix_l: float = kick_sig + b_sig + sn_l + hat_sig * 0.82 + perc_sig * 1.05 + pad_lp_l * 0.62 + ld_l
		var mix_r: float = kick_sig + b_sig + sn_r + hat_sig * 1.08 + perc_sig * 0.78 + pad_lp_r * 0.62 + ld_r
		master_lp_l += 0.42 * (mix_l - master_lp_l)
		master_lp_r += 0.42 * (mix_r - master_lp_r)
		left[i] = master_lp_l
		right[i] = master_lp_r

	return _make_wav_stereo_loop(left, right, sr)
