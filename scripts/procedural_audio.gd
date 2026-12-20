class_name ProceduralAudio
extends RefCounted

const SAMPLE_RATE: int = 22050

static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var s: float = clampf(samples[i], -1.0, 1.0)
		var val: int = int(s * 32767.0)
		if val < 0:
			val += 65536
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	wav.data = data
	return wav

static func generate_gunshot(pitch_hz: float, decay: float, noise_mix: float, duration: float, punch_freq: float = 90.0) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * duration)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(pitch_hz * 13.7 + decay * 97.1)
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * decay)
		var sub_env: float = exp(-t * (decay * 1.6))
		var noise: float = rng.randf_range(-1.0, 1.0)
		# Simple one-pole low-pass sweep for punchy crack
		var cutoff: float = clampf(0.18 + 0.72 * exp(-t * 28.0), 0.05, 0.95)
		lp = lp + cutoff * (noise - lp)
		var tone: float = sin(TAU * (pitch_hz * exp(-t * 6.0) + punch_freq) * t) * sub_env
		var crack: float = sin(TAU * pitch_hz * 2.1 * t) * exp(-t * 65.0) * 0.4
		samples[i] = clampf((lp * noise_mix + tone * (1.0 - noise_mix * 0.5) + crack) * env * 1.15, -1.0, 1.0)
	return _make_wav(samples)

static func generate_melee_swing() -> AudioStreamWAV:
	var dur: float = 0.16
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4421
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * (t / dur))
		var n: float = rng.randf_range(-1.0, 1.0)
		var cutoff: float = 0.08 + 0.25 * env
		lp += cutoff * (n - lp)
		samples[i] = lp * env * 0.75
	return _make_wav(samples)

static func generate_melee_heavy() -> AudioStreamWAV:
	var dur: float = 0.24
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7731
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = sin(PI * (t / dur))
		var n: float = rng.randf_range(-1.0, 1.0)
		var cutoff: float = 0.05 + 0.16 * env
		lp += cutoff * (n - lp)
		var thud: float = sin(TAU * 115.0 * t) * exp(-t * 18.0) * 0.28
		samples[i] = (lp * 0.90 + thud) * env * 0.95
	return _make_wav(samples)

static func generate_reload() -> AudioStreamWAV:
	var dur: float = 0.28
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9001
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var click1: float = exp(-pow((t - 0.04) * 90.0, 2.0))
		var click2: float = exp(-pow((t - 0.20) * 75.0, 2.0))
		var n: float = rng.randf_range(-1.0, 1.0)
		var tone: float = sin(TAU * 680.0 * t) * click1 * 0.5 + sin(TAU * 1120.0 * t) * click2 * 0.6
		samples[i] = (n * (click1 + click2) * 0.35 + tone) * 0.85
	return _make_wav(samples)

static func generate_footstep(seed_val: int) -> AudioStreamWAV:
	var dur: float = 0.11
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 36.0)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.15 * (n - lp)
		var thud: float = sin(TAU * 95.0 * t) * exp(-t * 48.0) * 0.6
		samples[i] = (lp * 0.8 + thud) * env * 0.8
	return _make_wav(samples)

static func generate_land() -> AudioStreamWAV:
	var dur: float = 0.18
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3133
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 22.0)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.12 * (n - lp)
		var thud: float = sin(TAU * 70.0 * t) * exp(-t * 26.0) * 0.85
		samples[i] = (lp * 0.6 + thud) * env
	return _make_wav(samples)

static func generate_impact() -> AudioStreamWAV:
	var dur: float = 0.08
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 58.0)
		samples[i] = (rng.randf_range(-1.0, 1.0) * 0.65 + sin(TAU * 1400.0 * t) * 0.2) * env
	return _make_wav(samples)

static func generate_hit_confirm(is_headshot: bool) -> AudioStreamWAV:
	var dur: float = 0.14 if is_headshot else 0.08
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		if is_headshot:
			var env: float = exp(-t * 24.0)
			samples[i] = (sin(TAU * 1920.0 * t) * 0.55 + sin(TAU * 2880.0 * t) * 0.35) * env
		else:
			var env: float = exp(-t * 45.0)
			samples[i] = sin(TAU * 920.0 * t) * env * 0.5
	return _make_wav(samples)

static func generate_kill_chime(streak: int = 1) -> AudioStreamWAV:
	var dur: float = 0.42
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var semis: PackedFloat32Array = PackedFloat32Array([0.0, 2.0, 4.0, 7.0, 12.0])
	var semi: float = semis[clampi(streak - 1, 0, semis.size() - 1)]
	var base_f: float = 523.25 * pow(2.0, semi / 12.0)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = minf(1.0, t / 0.008)
		var env: float = exp(-t * 7.8) * attack
		var harmonic: float = sin(TAU * base_f * t) * 0.55 + sin(TAU * base_f * 1.5 * t) * 0.25 + sin(TAU * base_f * 2.0 * t) * 0.14
		var punch: float = sin(TAU * 130.0 * exp(-t * 22.0) * t) * exp(-t * 18.0) * 0.45
		samples[i] = clampf((harmonic + punch) * env, -1.0, 1.0)
	return _make_wav(samples)

static func generate_beep(freq: float, dur: float, gain: float = 0.65) -> AudioStreamWAV:
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var fade_in: float = minf(1.0, t / 0.005)
		var fade_out: float = minf(1.0, (dur - t) / 0.015)
		samples[i] = sin(TAU * freq * t) * fade_in * fade_out * gain
	return _make_wav(samples)

static func generate_switch() -> AudioStreamWAV:
	var dur: float = 0.09
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 515
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 50.0)
		samples[i] = (sin(TAU * 420.0 * t) * 0.4 + rng.randf_range(-1.0, 1.0) * 0.25) * env
	return _make_wav(samples)

static func generate_utility_pop(kind: int) -> AudioStreamWAV:
	var dur: float = 0.45
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2000 + kind * 73
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		match kind:
			GameEnums.UtilityType.SMOKE:
				var env: float = exp(-t * 5.0) * minf(1.0, t * 40.0)
				lp += 0.14 * (n - lp)
				samples[i] = lp * env * 1.1
			GameEnums.UtilityType.FLASH:
				var env: float = exp(-t * 14.0)
				samples[i] = (n * env * 0.7 + sin(TAU * 2400.0 * t) * exp(-t * 5.5) * 0.35)
			GameEnums.UtilityType.MOLLY:
				var env: float = exp(-t * 4.2) * minf(1.0, t * 50.0)
				lp += 0.22 * (n - lp)
				var crackle: float = 1.0 if sin(TAU * 17.0 * t + n * 3.0) > 0.75 else 0.0
				samples[i] = clampf((lp * 0.9 + n * crackle * 0.55 + sin(TAU * (150.0 - 60.0 * t) * t) * 0.35) * env, -1.0, 1.0)
			GameEnums.UtilityType.HEAL:
				var env: float = exp(-t * 4.5) * minf(1.0, t * 28.0)
				var chime: float = sin(TAU * 523.25 * t) * 0.38 + sin(TAU * 659.25 * t) * 0.28 + sin(TAU * 783.99 * t) * 0.22
				samples[i] = clampf(chime * env, -1.0, 1.0)
			_:
				var env: float = exp(-t * 6.0)
				var wobble: float = sin(TAU * (180.0 - 90.0 * t) * t)
				samples[i] = (wobble * 0.5 + n * 0.3) * env
	return _make_wav(samples)

static func generate_round_banner(is_victory: bool) -> AudioStreamWAV:
	var dur: float = 0.55
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var notes: PackedFloat32Array
	if is_victory:
		notes = PackedFloat32Array([392.0, 523.25, 659.25])
	else:
		notes = PackedFloat32Array([311.13, 277.18, 220.0])
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var idx: int = mini(2, int(t / 0.14))
		var note_t: float = t - float(idx) * 0.14
		var env: float = exp(-note_t * 7.0) * minf(1.0, note_t * 60.0)
		var f: float = notes[idx]
		samples[i] = (sin(TAU * f * t) * 0.45 + sin(TAU * f * 2.0 * t) * 0.12) * env
	return _make_wav(samples)

static func generate_ui_click() -> AudioStreamWAV:
	return generate_beep(880.0, 0.045, 0.3)

static func generate_buy_open() -> AudioStreamWAV:
	var dur: float = 0.14
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4101
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = t / dur
		var env: float = sin(PI * u) * (1.0 - 0.35 * u)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (0.08 + 0.36 * u) * (n - lp)
		var sweep: float = sin(TAU * (320.0 + 520.0 * u * u) * t) * 0.22 * exp(-t * 14.0)
		var tick: float = sin(TAU * 1380.0 * t) * exp(-pow((t - 0.032) * 140.0, 2.0)) * 0.24
		samples[i] = clampf(lp * env * 0.45 + sweep + tick, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_close() -> AudioStreamWAV:
	var dur: float = 0.11
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4102
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = t / dur
		var env: float = sin(PI * u) * exp(-u * 1.4)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (0.34 - 0.26 * u) * (n - lp)
		var sweep: float = sin(TAU * (640.0 - 340.0 * u) * t) * 0.18 * exp(-t * 18.0)
		samples[i] = clampf(lp * env * 0.40 + sweep, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_hover() -> AudioStreamWAV:
	var dur: float = 0.028
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 155.0) * minf(1.0, t / 0.0018)
		samples[i] = clampf((sin(TAU * 1650.0 * t) * 0.45 + sin(TAU * 2480.0 * t) * 0.22) * env, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_weapon() -> AudioStreamWAV:
	# Crisp tactical chamber rack + radiant purchase confirm chime
	var dur: float = 0.26
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4201
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += 0.35 * (n - lp)
		# Solid mechanical magazine lock-in thump
		var thump_env: float = exp(-t * 42.0) * minf(1.0, t / 0.003)
		var thump: float = sin(TAU * (150.0 * exp(-t * 18.0) + 65.0) * t) * thump_env * 0.52
		# Crisp metallic bolt slide click ~45ms later
		var clack_env: float = exp(-pow((t - 0.052) * 115.0, 2.0))
		var clack: float = (lp * 0.65 + sin(TAU * 1950.0 * t) * 0.32) * clack_env * 0.55
		# Clean ascending two-note confirmation ping (valorant-style glassy click-chime)
		var chime1: float = sin(TAU * 784.0 * t) * exp(-pow((t - 0.012) * 18.0, 2.0)) * 0.24
		var chime2_t: float = maxf(0.0, t - 0.058)
		var chime2: float = 0.0
		if t >= 0.058:
			var c_env: float = exp(-chime2_t * 14.0) * minf(1.0, chime2_t / 0.004)
			chime2 = (sin(TAU * 1174.66 * chime2_t) * 0.28 + sin(TAU * 1760.0 * chime2_t) * 0.12) * c_env
		samples[i] = clampf(thump + clack + chime1 + chime2, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_armor() -> AudioStreamWAV:
	# Metallic shield snap + warm resonant energy charge
	var dur: float = 0.28
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4202
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var snap: float = (rng.randf_range(-1.0, 1.0) * 0.35 + sin(TAU * 540.0 * t) * 0.45) * exp(-t * 58.0)
		var swell_env: float = sin(PI * minf(1.0, t / dur)) * exp(-maxf(0.0, t - 0.06) * 8.5)
		var f: float = 330.0 + 330.0 * (1.0 - exp(-t * 10.0))
		var hum: float = (sin(TAU * f * t) * 0.30 + sin(TAU * f * 1.5 * t) * 0.20 + sin(TAU * f * 2.0 * t) * 0.10) * swell_env
		var lock_t: float = maxf(0.0, t - 0.075)
		var lock_chime: float = 0.0
		if t >= 0.075:
			lock_chime = sin(TAU * 987.77 * lock_t) * exp(-lock_t * 16.0) * minf(1.0, lock_t / 0.004) * 0.24
		samples[i] = clampf(snap * 0.65 + hum + lock_chime, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_utility() -> AudioStreamWAV:
	# Tactical canister latch + crisp high charge pip
	var dur: float = 0.19
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4203
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var click: float = (rng.randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 920.0 * t) * 0.35) * exp(-t * 72.0)
		var t2: float = maxf(0.0, t - 0.045)
		var pip: float = 0.0
		if t >= 0.045:
			pip = (sin(TAU * 1046.5 * t2) * 0.30 + sin(TAU * 1567.98 * t2) * 0.18) * exp(-t2 * 22.0) * minf(1.0, t2 / 0.003)
		samples[i] = clampf(click * 0.72 + pip, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_refund() -> AudioStreamWAV:
	# Clean descending two-tone credit return chime
	var dur: float = 0.20
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n1: float = sin(TAU * 932.33 * t) * exp(-t * 24.0) * minf(1.0, t / 0.004) * 0.32
		var t2: float = maxf(0.0, t - 0.068)
		var n2: float = 0.0
		if t >= 0.068:
			n2 = sin(TAU * 622.25 * t2) * exp(-t2 * 18.0) * minf(1.0, t2 / 0.004) * 0.34
		samples[i] = clampf(n1 + n2, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_error() -> AudioStreamWAV:
	# Short muted double low denial buzz
	var dur: float = 0.17
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p1: float = 1.0 if (t < 0.062) else 0.0
		var p2: float = 1.0 if (t >= 0.088 and t < 0.158) else 0.0
		var gate: float = p1 + p2
		var env: float = gate * exp(-fmod(t, 0.088) * 18.0)
		var raw: float = sin(TAU * 190.0 * t) * 0.42 + sin(TAU * 285.0 * t) * 0.18 + sin(TAU * 380.0 * t) * 0.10
		samples[i] = clampf(raw * env * 0.85, -1.0, 1.0)
	return _make_wav(samples)

static func generate_buy_request() -> AudioStreamWAV:
	# Crisp tactical team ping
	var dur: float = 0.22
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p1: float = sin(TAU * 880.0 * t) * exp(-t * 28.0) * minf(1.0, t / 0.003) * 0.28
		var t2: float = maxf(0.0, t - 0.075)
		var p2: float = 0.0
		if t >= 0.075:
			p2 = (sin(TAU * 1318.5 * t2) * 0.26 + sin(TAU * 1975.5 * t2) * 0.10) * exp(-t2 * 15.0) * minf(1.0, t2 / 0.003)
		samples[i] = clampf(p1 + p2, -1.0, 1.0)
	return _make_wav(samples)

static func generate_obj_plant_start() -> AudioStreamWAV:
	# Rising tactical charge chirp
	var dur: float = 0.24
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = t / dur
		var env: float = sin(PI * u) * 0.65
		var freq: float = lerpf(320.0, 740.0, u * u)
		samples[i] = clampf((sin(TAU * freq * t) * 0.7 + sin(TAU * freq * 2.0 * t) * 0.2) * env, -1.0, 1.0)
	return _make_wav(samples)

static func generate_obj_planted() -> AudioStreamWAV:
	# Bold Spike-inspired arming lock-in pulse
	var dur: float = 0.55
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env1: float = exp(-t * 6.5) * minf(1.0, t / 0.008)
		var sub: float = sin(TAU * (110.0 - 38.0 * minf(1.0, t * 2.5)) * t) * env1 * 0.60
		var chime1: float = sin(TAU * 660.0 * t) * exp(-pow((t - 0.03) * 18.0, 2.0)) * 0.35
		var t2: float = maxf(0.0, t - 0.14)
		var chime2: float = 0.0
		if t >= 0.14:
			chime2 = (sin(TAU * 880.0 * t2) * 0.38 + sin(TAU * 1320.0 * t2) * 0.20) * exp(-t2 * 9.0) * minf(1.0, t2 / 0.005)
		samples[i] = clampf(sub + chime1 + chime2, -1.0, 1.0)
	return _make_wav(samples)

static func generate_obj_defuse_start() -> AudioStreamWAV:
	# Sharp unmistakable defuse tap ping so attackers can react to fakes
	var dur: float = 0.22
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var p1: float = sin(TAU * 1180.0 * t) * exp(-t * 28.0) * minf(1.0, t / 0.003) * 0.45
		var t2: float = maxf(0.0, t - 0.06)
		var p2: float = 0.0
		if t >= 0.06:
			p2 = (sin(TAU * 1560.0 * t2) * 0.42 + sin(TAU * 2340.0 * t2) * 0.16) * exp(-t2 * 22.0) * minf(1.0, t2 / 0.003)
		samples[i] = clampf(p1 + p2, -1.0, 1.0)
	return _make_wav(samples)

static func generate_obj_half_defuse() -> AudioStreamWAV:
	# Clear satisfying 2-tone checkpoint lock-in chime at 50%
	var dur: float = 0.42
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var n1: float = (sin(TAU * 784.0 * t) * 0.36 + sin(TAU * 1568.0 * t) * 0.14) * exp(-t * 14.0) * minf(1.0, t / 0.004)
		var t2: float = maxf(0.0, t - 0.10)
		var n2: float = 0.0
		if t >= 0.10:
			n2 = (sin(TAU * 1174.66 * t2) * 0.42 + sin(TAU * 1760.0 * t2) * 0.18) * exp(-t2 * 9.5) * minf(1.0, t2 / 0.004)
		samples[i] = clampf(n1 + n2, -1.0, 1.0)
	return _make_wav(samples)

static func generate_obj_defused() -> AudioStreamWAV:
	# Cool resolving power-down harmonic chord
	var dur: float = 0.70
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 4.2) * minf(1.0, t / 0.01)
		var sweep: float = sin(TAU * lerpf(980.0, 220.0, minf(1.0, t * 1.8)) * t) * 0.28 * exp(-t * 6.5)
		var chord: float = (sin(TAU * 523.25 * t) * 0.30 + sin(TAU * 659.25 * t) * 0.25 + sin(TAU * 1046.5 * t) * 0.18) * env
		samples[i] = clampf(sweep + chord, -1.0, 1.0)
	return _make_wav(samples)

static func generate_obj_explosion() -> AudioStreamWAV:
	# Massive cinematic sub-bass shockwave boom + crackling roar
	var dur: float = 1.85
	var count: int = int(SAMPLE_RATE * dur)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8842
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = minf(1.0, t / 0.012)
		var boom_env: float = exp(-t * 2.15) * attack
		var sub_freq: float = 34.0 + 96.0 * exp(-t * 5.8)
		var sub: float = sin(TAU * sub_freq * t) * boom_env * 0.85
		var noise: float = rng.randf_range(-1.0, 1.0)
		var cutoff: float = clampf(0.06 + 0.52 * exp(-t * 4.2), 0.04, 0.70)
		lp += cutoff * (noise - lp)
		var crack: float = lp * exp(-t * 1.65) * 0.72 * attack
		var snap: float = sin(TAU * 190.0 * exp(-t * 24.0) * t) * exp(-t * 12.0) * 0.45
		samples[i] = clampf(tanh((sub + crack + snap) * 1.35), -1.0, 1.0)
	return _make_wav(samples)
