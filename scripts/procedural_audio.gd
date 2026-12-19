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
