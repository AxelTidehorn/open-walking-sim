# Sound: CC0 recordings (assets/audio, see CREDITS.md) for wind, water, footsteps, birds and the shutter, plus two tiny synthesised clicks.
# main.gd feeds `tick()` every frame; this node owns no game state. Experiment.
extends Node

const R := 22050
const DIR := "res://assets/audio/"
const STEP_DB := {grass = -9.0, road = -9.0}  # per surface, on top of the speed curve
const STEP_LP := {grass = 1500.0, road = 2200.0, boards = 3000.0, gravel = 4000.0, rock = 3200.0, snow = 3500.0, leaves = 9000.0}  # soft ground is a dull thud, not a crisp click
const COUNTS := {grass = 6, gravel = 2, boards = 3, snow = 10, rock = 7, road = 1, leaves = 2, kick = 2}  # recorded steps per surface
const BIRDS := 11

var rng := RandomNumberGenerator.new()
var steps := {}  # surface -> [AudioStream]
var birds: Array[AudioStream] = []
var wind_low: AudioStreamPlayer
var wind_air: AudioStreamPlayer
var river: AudioStreamPlayer
var river_fjall: AudioStream
var river_calm: AudioStream  # the slow stream of the lowlands
var fjall_now := true
var shutter_a: AudioStream
var shutter_b: AudioStreamWAV
var tick_s: AudioStreamWAV
var whine: AudioStreamPlayer  # a mosquito by your ear when the swarms are thick
var g_whine := 0.0
var pool: Array[AudioStreamPlayer] = []
var one_shots: Array[AudioStreamPlayer] = []
var t := 0.0
var g_low := 0.0  # smoothed linear gains
var g_air := 0.0
var g_river := 0.0
var master := 1.0
var last_step := -1
var bird_t := 6.0
var ring_t := 0.0
var pool_i := 0
var last_clip := -1
var foot := 1.0  # left and right foot land a little differently
var step_lp := AudioEffectLowPassFilter.new()


func _ready() -> void:
	rng.seed = 4242
	AudioServer.add_bus()
	var sb := AudioServer.bus_count - 1
	AudioServer.set_bus_name(sb, "Steps")
	AudioServer.add_bus_effect(sb, step_lp)
	for i in 6:
		pool.append(_player(-6.0))
		pool[-1].bus = "Steps"
	for i in 3: one_shots.append(_player(-8.0))
	for k in COUNTS:
		steps[k] = []
		for i in COUNTS[k]: steps[k].append(load("%ssteps/%s_%d.ogg" % [DIR, k, i + 1]))
	for i in BIRDS: birds.append(load("%sbird_%d.ogg" % [DIR, i + 1]))
	wind_low = _loop("wind_low.ogg")
	wind_air = _loop("wind_air.ogg")
	river = _loop("river.ogg")
	river_fjall = river.stream
	river_calm = load(DIR + "river_calm.ogg")
	river_calm.loop = true
	shutter_a = load(DIR + "shutter.ogg")
	shutter_b = _shutter()
	tick_s = _tick()
	whine = _player(-80.0)
	whine.stream = _whine()
	whine.play()


func _loop(file: String) -> AudioStreamPlayer:
	var p := _player(-80.0)
	var s: AudioStreamOggVorbis = load(DIR + file)
	s.loop = true
	p.stream = s
	p.play(rng.randf() * s.get_length())  # not always from the start
	return p


func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p


func _play(pl: Array, s: AudioStream, db: float, pitch := 1.0) -> void:
	pool_i = (pool_i + 1) % pl.size()
	var p: AudioStreamPlayer = pl[pool_i]
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# p: phase (the walker's step cycle), speed (m/s), stance, kind (surface), wind 0..1, water 0..1, day, snow, midge 0..1, ring (focus ring), mute
func tick(dt: float, p: Dictionary) -> void:
	t += dt
	master = lerpf(master, .25 if p.mute else 1.0, 1.0 - exp(-3.0 * dt))
	var gust := clampf(.55 + .35 * sin(t * .31 + 1.3 * sin(t * .13)) + .15 * sin(t * .9), 0.0, 1.0)
	var k := 1.0 - exp(-1.5 * dt)  # gains glide, so a gust swells instead of jumping
	g_low = lerpf(g_low, p.wind * (.55 + .45 * gust) * master, k)
	g_air = lerpf(g_air, pow(p.wind, 2.0) * gust * .35 * master, k)  # the airy layer only in strong wind, and softly
	if p.fjall != fjall_now:  # another place: another water
		fjall_now = p.fjall
		river.stream = river_fjall if fjall_now else river_calm
		river.play(rng.randf() * river.stream.get_length())
	g_river = lerpf(g_river, p.water * master * (.8 if fjall_now else .3), k)
	wind_low.volume_db = linear_to_db(maxf(g_low, .0001)) - 5.0
	wind_air.volume_db = linear_to_db(maxf(g_air, .0001)) - 7.0
	river.volume_db = linear_to_db(maxf(g_river, .0001))
	var near := clampf(sin(t * .7) * .6 + sin(t * 1.9 + 1.0) * .5, 0.0, 1.0)  # it comes close, then drifts off
	g_whine = lerpf(g_whine, clampf((p.midge - .3) / .5, 0.0, 1.0) * near * master, 1.0 - exp(-4.0 * dt))
	whine.volume_db = linear_to_db(maxf(g_whine, .0001)) - 26.0
	whine.pitch_scale = 1.0 + .03 * sin(t * 2.3)  # and the pitch shifts as it passes
	var idx := int(p.phase * 2.0)  # two steps per cycle
	if idx != last_step:
		last_step = idx
		if p.speed > .35: _footstep(p)
	bird_t -= dt
	if bird_t <= 0.0:
		bird_t = 8.0 + rng.randf() * 22.0
		if (p.day or p.summer) and p.wind < .55 and p.snow < .6 and not p.mute: _play(one_shots, birds[rng.randi() % BIRDS], -20.0 + rng.randf() * 5.0, .95 + rng.randf() * .1)
	ring_t -= dt
	if absf(p.ring) > 0.0 and ring_t <= 0.0:
		ring_t = .05
		_play(one_shots, tick_s, -24.0, .9 + rng.randf() * .2)


func _footstep(p: Dictionary) -> void:
	var kind: String = "snow" if p.snow > .4 and p.kind in ["grass", "gravel"] else p.kind
	if kind in ["grass", "gravel"] and rng.randf() < .2 * p.litter: kind = "leaves"  # a crunch of dry leaves now and then in the autumn
	var v: float = clampf(p.speed / 2.2, .3, 2.2)
	var db: float = -18.0 + 6.0 * log(v) / log(2.0) + STEP_DB.get(kind, 0.0)  # grass, asphalt and loose stuff are quiet: they were distracting
	foot = -foot
	db += rng.randf_range(-1.5, 1.5) + .7 * foot
	var pitch := 1.0 + .015 * foot + rng.randf_range(-.03, .03)  # a fixed clip at a fixed pitch is what made it sound like a game
	if p.stance == 1: db -= 5.0; pitch *= .95
	elif p.stance == 2: db -= 14.0; pitch *= .85  # crawling: slow and soft
	var list: Array = steps[kind]
	var i := rng.randi() % list.size()
	if list.size() > 1 and i == last_clip: i = (i + 1 + rng.randi() % (list.size() - 1)) % list.size()  # never the same clip twice running
	last_clip = i
	step_lp.cutoff_hz = STEP_LP.get(kind, 6000.0) * (.6 if p.stance == 2 else 1.0)
	get_tree().create_timer(rng.randf() * .03).timeout.connect(func(): _play(pool, list[i], db, pitch))  # feet do not land on the beat
	if p.fjall and kind in ["gravel", "grass"] and rng.randf() < .09:  # heavy boots now and then kick a stone aside
		get_tree().create_timer(.07 + rng.randf() * .08).timeout.connect(func(): _play(one_shots, steps.kick[rng.randi() % 2], db + 3.0, .9 + rng.randf() * .3))


func shutter(secs: float) -> void:
	_play(one_shots, shutter_a, -6.0, 1.0)
	if secs > .05: get_tree().create_timer(secs).timeout.connect(func(): _play(one_shots, shutter_b, -10.0, 1.0))


func click() -> void: _play(one_shots, tick_s, -20.0, .95 + rng.randf() * .1)


# ---------- tiny synthesised clips: the shutter's closing click, the control ticks and the mosquito's whine ----------
func _whine() -> AudioStreamWAV:  # 1 s loop: ~600 Hz wavering 3 times a second; whole cycles of both, so the loop is seamless
	var x := PackedFloat32Array()
	x.resize(R)
	for i in R:
		var tt := float(i) / R
		var ph := TAU * (600.0 * tt + 20.0 / (6.0 * PI) * (1.0 - cos(6.0 * PI * tt)))
		x[i] = sin(ph) * .6 + sin(2.0 * ph) * .3 + sin(3.0 * ph) * .15
	var s := _wav(x)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = R
	return s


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


func _shutter() -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var x := PackedFloat32Array()
	var n := int(R * .06)
	x.resize(n)
	var lp := 0.0
	for i in n:
		var tt := float(i) / R
		var w := r.randf() * 2.0 - 1.0
		lp += (w - lp) * .35
		x[i] = (w - lp) * exp(-tt / .002) * 1.2 + sin(tt * TAU * 170.0) * exp(-tt / .02) * .9
	return _wav(x)


func _tick() -> AudioStreamWAV:
	var x := PackedFloat32Array()
	var n := int(R * .018)
	x.resize(n)
	for i in n:
		var tt := float(i) / R
		x[i] = sin(tt * TAU * 1900.0) * exp(-tt / .003) + sin(tt * TAU * 700.0) * exp(-tt / .006) * .6
	return _wav(x)
