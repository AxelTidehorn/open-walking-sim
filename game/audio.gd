# Sound, all synthesised in code (no files, no licences): wind that follows the weather, running water near the water, footsteps by surface,
# a few birds, the camera's shutter and rings. main.gd feeds `tick()` every frame; this node owns no game state. Experiment: shortcut: noise
# through one-pole filters sounds thin next to recordings; recorded loops would replace `_wind`/`_water`/`_step_sample` one for one.
extends Node

const R := 22050
const KINDS := ["grass", "gravel", "boards", "snow", "rock", "road"]

var rng := RandomNumberGenerator.new()
var wind_pb: AudioStreamGeneratorPlayback
var water_pb: AudioStreamGeneratorPlayback
var steps := {}  # kind -> [AudioStreamWAV]
var chirps: Array[AudioStreamWAV] = []
var shutter_a: AudioStreamWAV
var shutter_b: AudioStreamWAV
var tick_s: AudioStreamWAV
var pool: Array[AudioStreamPlayer] = []
var one_shots: Array[AudioStreamPlayer] = []
var t := 0.0
var wind_g := 0.0  # smoothed gains
var water_g := 0.0
var master := 1.0
var f := {l1 = 0.0, l2 = 0.0, l3 = 0.0, l4 = 0.0, l5 = 0.0, l6 = 0.0, bub = .5, bub_t = .5, n = 0}
var last_step := -1
var bird_t := 6.0
var ring_t := 0.0
var pool_i := 0


func _ready() -> void:
	rng.seed = 4242
	wind_pb = _generator()
	water_pb = _generator()
	for i in 6: pool.append(_player(-6.0))
	for i in 3: one_shots.append(_player(-8.0))
	for k in KINDS:
		steps[k] = []
		for v in 3: steps[k].append(_step_sample(k, v))
	for v in 5: chirps.append(_chirp(v))
	shutter_a = _shutter(true)
	shutter_b = _shutter(false)
	tick_s = _tick()


func _generator() -> AudioStreamGeneratorPlayback:
	var p := AudioStreamPlayer.new()
	var g := AudioStreamGenerator.new()
	g.mix_rate = R
	g.buffer_length = .3
	p.stream = g
	add_child(p)
	p.play()
	return p.get_stream_playback()


func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p


func _play(pl: Array, s: AudioStreamWAV, db: float, pitch := 1.0) -> void:
	pool_i = (pool_i + 1) % pl.size()
	var p: AudioStreamPlayer = pl[pool_i]
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# p: phase (the walker's step cycle), speed (m/s), stance, kind (surface), wind 0..1, water 0..1, day, snow, ring (focus ring -1..1), mute
func tick(dt: float, p: Dictionary) -> void:
	t += dt
	master = lerpf(master, .25 if p.mute else 1.0, 1.0 - exp(-3.0 * dt))
	var gust := clampf(.55 + .35 * sin(t * .31 + 1.3 * sin(t * .13)) + .15 * sin(t * .9), 0.0, 1.0)
	_wind(p.wind * (.35 + .65 * gust) * master, gust)
	_water(p.water * master)
	var idx := int(p.phase * 2.0)  # two steps per cycle
	if idx != last_step:
		last_step = idx
		if p.speed > .35: _footstep(p)
	bird_t -= dt
	if bird_t <= 0.0:
		bird_t = 5.0 + rng.randf() * 15.0
		if p.day and p.wind < .55 and p.snow < .6 and not p.mute: _play(one_shots, chirps[rng.randi() % chirps.size()], -24.0 + rng.randf() * 6.0, .9 + rng.randf() * .25)
	ring_t -= dt
	if absf(p.ring) > 0.0 and ring_t <= 0.0:
		ring_t = .05
		_play(one_shots, tick_s, -22.0, .9 + rng.randf() * .2)


func _wind(target: float, gust: float) -> void:
	var n := mini(wind_pb.get_frames_available(), int(R * .25))
	if n <= 0: return
	var buf := PackedVector2Array()
	buf.resize(n)
	var a_low := .03 + .05 * gust
	for i in n:
		wind_g += (target - wind_g) * .0015
		var w := rng.randf() * 2.0 - 1.0
		f.l1 += (w - f.l1) * a_low  # the rumble
		f.l2 += (w - f.l2) * .06
		f.l3 += (w - f.l3) * .25
		var band: float = f.l3 - f.l2  # the whistle in the grass and round the huts
		var hiss: float = w - f.l3
		var o: float = (f.l1 * 5.0 + band * (1.5 + 3.0 * gust * gust) + hiss * .12 * gust) * wind_g * .55
		buf[i] = Vector2(o, o)
	wind_pb.push_buffer(buf)


func _water(target: float) -> void:
	var n := mini(water_pb.get_frames_available(), int(R * .25))
	if n <= 0: return
	var buf := PackedVector2Array()
	buf.resize(n)
	for i in n:
		water_g += (target - water_g) * .002
		f.n += 1
		if f.n % 350 == 0: f.bub_t = .3 + rng.randf() * .9
		f.bub += (f.bub_t - f.bub) * .02
		var w := rng.randf() * 2.0 - 1.0
		f.l4 += (w - f.l4) * .5
		f.l5 += (w - f.l5) * .04
		var o: float = (f.l4 - f.l5) * f.bub * water_g * .9
		buf[i] = Vector2(o, o)
	water_pb.push_buffer(buf)


func _footstep(p: Dictionary) -> void:
	var kind: String = "snow" if p.snow > .4 and p.kind in ["grass", "gravel"] else p.kind
	var v: float = clampf(p.speed / 2.2, .3, 2.2)
	var db := -14.0 + 7.0 * log(v) / log(2.0)
	var pitch := .92 + rng.randf() * .16
	if p.stance == 1: db -= 6.0; pitch *= .93
	elif p.stance == 2: kind = "grass"; db -= 16.0; pitch *= .8  # crawling: cloth and breath, not boots
	_play(pool, steps[kind][rng.randi() % 3], db, pitch)


func shutter(secs: float) -> void:
	_play(one_shots, shutter_a, -6.0, 1.0)
	if secs > .05: get_tree().create_timer(secs).timeout.connect(func(): _play(one_shots, shutter_b, -10.0, 1.0))


func click() -> void: _play(one_shots, tick_s, -18.0, .95 + rng.randf() * .1)


# ---------- synthesis ----------
func _wav(x: PackedFloat32Array) -> AudioStreamWAV:
	var peak := .001
	for v in x: peak = maxf(peak, absf(v))
	var b := PackedByteArray()
	b.resize(x.size() * 2)
	for i in x.size(): b.encode_s16(i * 2, int(clampf(x[i] / peak * .85, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = R
	s.data = b
	return s


func _step_sample(kind: String, v: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 100 + v * 17 + KINDS.find(kind) * 1000
	var n := int(R * .3)
	var x := PackedFloat32Array()
	x.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var tt := float(i) / R
		var w := r.randf() * 2.0 - 1.0
		var o := 0.0
		match kind:
			"grass":  # a soft swish and a dull thud
				lp += (w - lp) * .18
				o = lp * exp(-tt / .07) * 2.2 * smoothstep(0.0, .012, tt) + sin(tt * TAU * 65.0) * exp(-tt / .045) * .7
			"gravel":  # many small grains
				lp2 += (w - lp2) * .5
				var grain := 1.0 if r.randf() < .02 * exp(-tt / .09) * 14.0 else 0.0
				o = (w - lp2) * grain * exp(-tt / .1) * 1.6 + sin(tt * TAU * 80.0) * exp(-tt / .04) * .5
			"boards":  # hollow planks: damped tones and a click
				o = sin(tt * TAU * (180.0 + 12.0 * v)) * exp(-tt / .07) + sin(tt * TAU * 310.0) * exp(-tt / .045) * .6 + sin(tt * TAU * 520.0) * exp(-tt / .03) * .3
				o += w * exp(-tt / .003) * .8
			"snow":  # a squeaky crunch: gated noise
				lp += (w - lp) * .22
				var gate := 1.0 if fmod(tt * 95.0 + v * .3, 1.0) < .55 else .35
				o = lp * gate * exp(-tt / .12) * 2.0 + sin(tt * TAU * 60.0) * exp(-tt / .05) * .5
			"rock":  # a sharp tick
				lp2 += (w - lp2) * .6
				o = (w - lp2) * exp(-tt / .006) * 1.4 + sin(tt * TAU * (1100.0 + 80.0 * v)) * exp(-tt / .02) * .35 + sin(tt * TAU * 90.0) * exp(-tt / .03) * .3
			_:  # asphalt: a dry scuff and a tap
				lp2 += (w - lp2) * .45
				o = (w - lp2) * exp(-tt / .012) * 1.1 + sin(tt * TAU * 140.0) * exp(-tt / .035) * .6
		x[i] = o
	return _wav(x)


func _chirp(v: int) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + v
	var syl := 2 + r.randi() % 4
	var x := PackedFloat32Array()
	var base := 2800.0 + r.randf() * 1800.0
	for s in syl:
		var len := int(R * (.05 + r.randf() * .06))
		var f0 := base * (.9 + r.randf() * .3)
		var df := (r.randf() - .4) * 1800.0
		var ph := 0.0
		for i in len:
			var u := float(i) / len
			ph += TAU * (f0 + df * u + sin(u * 40.0) * 120.0) / R
			x.append(sin(ph) * sin(u * PI) * .8)
		for i in int(R * (.03 + r.randf() * .05)): x.append(0.0)
	return _wav(x)


func _shutter(open: bool) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 7 if open else 8
	var x := PackedFloat32Array()
	var n := int(R * (.16 if open else .06))
	x.resize(n)
	var lp := 0.0
	for i in n:
		var tt := float(i) / R
		var w := r.randf() * 2.0 - 1.0
		lp += (w - lp) * .35
		var o := (w - lp) * exp(-tt / .002) * 1.2 + sin(tt * TAU * 170.0) * exp(-tt / .02) * .9  # the shutter curtain
		if open: o += (sin(tt * TAU * 85.0) * exp(-(tt - .028) * (tt - .028) / .00004)) * 1.1 + w * exp(-(tt - .045) * (tt - .045) / .000004) * .5  # the mirror's slap and the shutter's start
		x[i] = o
	return _wav(x)


func _tick() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	var n := int(R * .018)
	x.resize(n)
	for i in n:
		var tt := float(i) / R
		x[i] = sin(tt * TAU * 1900.0) * exp(-tt / .003) + sin(tt * TAU * 700.0) * exp(-tt / .006) * .6
	return _wav(x)
