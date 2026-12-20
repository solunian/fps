class_name ProceduralAudio
extends RefCounted

const SAMPLE_RATE: int = 22050

static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = samples.size()
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var data: PackedByteArray = PackedByteArray()
	data.resize(n * 2)
	var prev_x: float = 0.0
	var prev_y: float = 0.0
	var edge_fade: int = mini(20, n / 8)
	for i: int in range(n):
		var raw: float = samples[i]
		# Ultra-gentle high-pass DC blocker (~18 Hz) to eliminate low-end offset pops
		var y: float = raw - prev_x + 0.995 * prev_y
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

static func generate_gunshot(pitch_hz: float, decay: float, noise_mix: float, duration: float, punch_freq: float = 90.0) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(pitch_hz * 13.7 + decay * 97.1 + punch_freq * 3.1)
	var lp_body: float = 0.0
	var lp_tail: float = 0.0
	var lp_snap: float = 0.0
	var hp_prev: float = 0.0
	var is_silenced: bool = (noise_mix < 0.62 and decay >= 28.0)
	var is_heavy: bool = (pitch_hz <= 155.0)
	var mech_t: float = 0.024 if not is_heavy else 0.042
	var body_phase: float = 0.0
	var snap_phase: float = 0.0
	var dt: float = 1.0 / float(SAMPLE_RATE)
	for i: int in range(count):
		var t: float = float(i) * dt
		var attack: float = _smooth_attack(t, 0.0014 if not is_silenced else 0.0024)
		var env: float = exp(-t * decay)
		var sub_env: float = exp(-t * (decay * 1.45))
		var noise: float = rng.randf_range(-1.0, 1.0)

		# 1. Supersonic transient crack (band-shaped burst in first ~18ms)
		var snap_cut: float = clampf(0.45 + 0.42 * exp(-t * 48.0), 0.12, 0.90)
		lp_snap += snap_cut * (noise - lp_snap)
		var hp_snap: float = lp_snap - hp_prev
		hp_prev = hp_snap + 0.68 * (hp_prev - hp_snap)
		var snap_env: float = exp(-t * (72.0 if not is_silenced else 95.0))
		var snap_amp: float = 0.24 if is_silenced else (0.58 if is_heavy else 0.48)
		snap_phase += TAU * (pitch_hz * 2.6 * exp(-t * 22.0) + 420.0) * dt
		var crack: float = (hp_snap * snap_amp + sin(snap_phase) * 0.22) * snap_env

		# 2. Rich low-mid chest body (phase-continuous pitch drop prevents chirp buzz)
		var inst_freq: float = punch_freq + (pitch_hz * 1.05 - punch_freq) * exp(-t * (26.0 if not is_heavy else 16.0))
		body_phase += TAU * inst_freq * dt
		var body_tone: float = (sin(body_phase) * 0.78 + sin(body_phase * 2.0) * (0.14 if is_silenced else 0.24)) * sub_env

		# 3. Blast body noise + soft acoustic tail reflection
		var body_cut: float = clampf((0.12 if is_silenced else 0.18) + (0.48 if is_silenced else 0.68) * exp(-t * 24.0), 0.05, 0.92)
		lp_body += body_cut * (noise - lp_body)
		var tail_cut: float = 0.075 if is_silenced else (0.13 if is_heavy else 0.10)
		lp_tail += tail_cut * (noise - lp_tail)
		var tail_env: float = exp(-t * (decay * (0.95 if is_silenced else 0.56))) * (0.14 if is_silenced else (0.34 if is_heavy else 0.22))

		# 4. Subtle mechanical bolt/chamber tick for tactile machined feel
		var bolt_env: float = exp(-pow((t - mech_t) * 145.0, 2.0))
		var bolt: float = (sin(TAU * (1680.0 if not is_heavy else 1120.0) * t) * 0.14 + noise * 0.12) * bolt_env * (1.35 if is_silenced else 0.65)

		var blast: float = lp_body * noise_mix * (0.72 if is_silenced else 0.95)
		var body: float = body_tone * (1.0 - noise_mix * 0.42) * (0.85 if is_heavy else 0.78)
		var mix_s: float = (blast + body + crack + lp_tail * tail_env) * env + bolt
		samples[i] = mix_s * attack * (0.95 if is_silenced else 1.24)
	return _make_wav(samples)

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
	var dur: float = 0.32
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9001
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.38 * (n - lp)
		# 1. Crisp mag release latch click
		var rel: float = exp(-pow((t - 0.032) * 135.0, 2.0))
		# 2. Solid polymer mag seat thud
		var seat: float = exp(-pow((t - 0.135) * 68.0, 2.0))
		# 3. Dual-stage metallic bolt pull & snap forward
		var bolt1: float = exp(-pow((t - 0.215) * 120.0, 2.0))
		var bolt2: float = exp(-pow((t - 0.268) * 130.0, 2.0))
		var s_rel: float = (lp * 0.45 + sin(TAU * 780.0 * t) * 0.34) * rel
		var s_seat: float = (lp * 0.32 + sin(TAU * 210.0 * t) * 0.46) * seat
		var s_bolt: float = (lp * 0.48 + sin(TAU * 1320.0 * t) * 0.28) * bolt1 + (lp * 0.52 + sin(TAU * 1760.0 * t) * 0.36) * bolt2
		samples[i] = (s_rel * 0.72 + s_seat * 0.85 + s_bolt * 0.80) * 0.90
	return _make_wav(samples)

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
	var dur: float = 0.085
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = _smooth_attack(t, 0.001)
		var env: float = exp(-t * 54.0) * attack
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.48 * (n - lp)
		var chip: float = sin(TAU * 1340.0 * t) * exp(-t * 88.0) * 0.22 + sin(TAU * 285.0 * t) * exp(-t * 46.0) * 0.28
		samples[i] = (lp * 0.72 + chip) * env
	return _make_wav(samples)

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
	var dur: float = 0.105
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 515
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.28 * (n - lp)
		var brush: float = lp * exp(-t * 38.0) * 0.34
		var click1: float = (sin(TAU * 520.0 * t) * 0.30 + lp * 0.25) * exp(-pow((t - 0.014) * 140.0, 2.0))
		var click2: float = (sin(TAU * 1080.0 * t) * 0.26 + lp * 0.22) * exp(-pow((t - 0.048) * 160.0, 2.0))
		samples[i] = (brush + click1 + click2) * 0.88
	return _make_wav(samples)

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
