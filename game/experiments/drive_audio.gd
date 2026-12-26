# Experiment #203: one player car's independent mechanical sound layers.
# Original procedural SFX placeholders, generated once per car only when opted in.
# Not music, real vehicle recordings, a source separation of car.ogg, or NPC audio.
extends Node3D

const RATE := 24000
const SECONDS := 4
const FRAMES := RATE * SECONDS
const BASE_RPM := 1800.0  # four-cylinder-like two firing events/revolution
const NAMES := ["engine", "asphalt", "gravel", "wind"]
const POSITIONS := [Vector3(0, .6, 1.4), Vector3(0, .15, .1),
	Vector3(0, .15, -.4), Vector3(0, 1.05, .2)]
const PEAK := .70
const FLOOR_DB := -80.0
const MIX_TAU := .18

static var cached: Array[AudioStreamWAV] = []  # reuse PCM on later place loads
var players: Array[AudioStreamPlayer3D] = []
var started := false
var gain := Vector4.ZERO
var pitches := Vector4.ONE
var reporting := false
var report_t := 0.0


func _init(enable_report := false) -> void:
	reporting = enable_report


func _ready() -> void:
	if cached.is_empty():
		for i in NAMES.size(): cached.append(make_stream(i))
	for i in NAMES.size():
		var p := AudioStreamPlayer3D.new()
		p.name = NAMES[i]
		p.stream = cached[i]
		p.position = POSITIONS[i]
		p.unit_size = 1.5
		p.max_distance = 35.0
		p.max_db = 0.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
		p.volume_db = FLOOR_DB
		add_child(p)
		players.append(p)


# Pure mix targets: normalized amplitude, not real SPL; no dependence of
# road or wind noise on RPM. Use signed speed magnitude, including reverse.
static func target(rpm: float, speed: float, load: float, surface: String) -> Dictionary:
	var v := clampf(absf(speed), 0.0, 36.0)
	var rev := clampf(rpm, 850.0, 5800.0)
	var l := clampf(load, 0.0, 1.0)
	var engine := .09 + .13 * l + .035 * smoothstep(1000.0, 4800.0, rev)
	var tire := .17 * smoothstep(.25, 6.0, v) * pow(clampf(v / 25.0, 0.0, 1.0), .65)
	var gravel := surface == "gravel"
	var field := surface == "grass"
	var asphalt_gain := tire * (.12 if field else 0.0 if gravel else 1.0)
	var gravel_gain := tire * (.55 if field else 1.22 if gravel else 0.0)
	var air := .13 * smoothstep(4.0, 33.0, v)
	return {
		gains = Vector4(engine, asphalt_gain, gravel_gain, air),
		pitches = Vector4(rev / BASE_RPM, lerpf(.65, 1.35, minf(v / 30.0, 1.0)),
			lerpf(.72, 1.45, minf(v / 30.0, 1.0)), 1.0)
	}


func reset() -> void:
	gain = Vector4.ZERO
	pitches = Vector4.ONE
	report_t = 0.0
	for p in players:
		p.volume_db = FLOOR_DB
		if started: p.stop()
	started = false


func tick(dt: float, rpm: float, speed: float, load: float, surface: String, muted: bool, parked: bool, muffle: float) -> void:
	if parked:
		reset()
		return
	if muted:
		# Silence even if a play request is pending on the audio thread.
		for p in players:
			p.volume_db = FLOOR_DB
			if started: p.stream_paused = true
		return
	if dt <= 0.0: return
	var desired := target(rpm, speed, load, surface)
	gain = gain.lerp(desired.gains, 1.0 - exp(-dt / MIX_TAU))
	# Existing drivetrain already smooths RPM; do not introduce a second
	# long smoothing delay in gear-change pitch. Tire speed tracks wheel speed.
	pitches = desired.pitches
	for i in players.size():
		players[i].volume_db = linear_to_db(maxf(gain[i], .0001)) - maxf(muffle, 0.0)
		players[i].pitch_scale = pitches[i]
		if started: players[i].stream_paused = false
		else: players[i].play()
	started = true
	if reporting:
		report_t += dt
		if report_t >= 1.0:
			print("DRIVE_AUDIO ", JSON.stringify({rpm = rpm, kmh = absf(speed) * 3.6, surface = surface,
				gains = [gain.x, gain.y, gain.z, gain.w], pitches = [pitches.x, pitches.y, pitches.z, pitches.w]}))
			report_t = 0.0


# A seeded broadband noise table plus circular-filter warmup. Start with
# the tail of the same sequence so filter state at both ends agrees.
# Engine carrier and amplitude modulations complete
# whole periods in four seconds. No network, external assets or per-frame DSP.
static func make_stream(kind: int) -> AudioStreamWAV:
	assert(kind >= 0 and kind < NAMES.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 19871 + kind * 127
	var white := PackedFloat32Array()
	white.resize(FRAMES)
	for i in FRAMES: white[i] = rng.randf_range(-1.0, 1.0)
	var samples := PackedFloat32Array()
	samples.resize(FRAMES)
	var low := 0.0
	var mid := 0.0
	var fast := 0.0
	var crunch := 0.0
	var sum := 0.0
	# 4096 wrapped samples warm even the slowest envelope (>28 time constants).
	for i in range(-4096, FRAMES):
		var w := white[i if i >= 0 else FRAMES + i]
		low += (w - low) * .025
		mid += (w - mid) * .095
		fast += (w - fast) * .31
		if absf(w) > .9975: crunch = maxf(crunch, .8)
		crunch *= .993
		if i < 0: continue
		var t := float(i) / RATE
		var x := 0.0
		match kind:
			0:
				# Irregular four-event pulse pattern at 60 Hz. Band-limited
				# harmonics plus filtered mechanical noise, not a pure tone.
				var p := TAU * (60.0 * t + .009 * sin(TAU * 2.0 * t))
				var pattern := 1.0 + .11 * sin(p * .25 + .8) + .05 * sin(p * .5)
				var pressure := sin(p) * .36 + sin(2.0 * p + .9) * .25 + sin(3.0 * p - .5) * .14 + sin(4.0 * p + .4) * .08 + sin(7.0 * p + 1.3) * .045
				var pulse := .25 + .75 * maxf(0.0, sin(p)) ** 2
				x = pressure * pattern + .48 * low + (mid - low) * pulse * .32 + (fast - mid) * .075
			1:
				# Continuous low rumble and restrained tire hiss.
				x = low * .85 + (mid - low) * .6 + (fast - mid) * .12
			2:
				# Coarser, irregular small stone impulses over broadband tire
				# texture. No rhythmic repetition except the long loop.
				x = low * .55 + (mid - low) * .7 + (fast - mid) * (.28 + 1.15 * crunch)
			3:
				# Air around seals / A pillars, more airy and less rumbly.
				var swell := .8 + .12 * sin(TAU * .75 * t) + .08 * sin(TAU * 1.25 * t + .6)
				x = ((mid - low) * .48 + (fast - mid) * .9 + low * .11) * swell
		samples[i] = x
		sum += x
	var mean := sum / FRAMES
	var peak := .001
	for x in samples: peak = maxf(peak, absf(x - mean))
	var raw := PackedByteArray()
	raw.resize(FRAMES * 2)
	for i in FRAMES:
		raw.encode_s16(i * 2, int(round((samples[i] - mean) / peak * PEAK * 32767.0)))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = raw
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = FRAMES
	return stream
