# Sound: CC0 recordings (assets/audio, see CREDITS.md) for wind, water, footsteps, birds and the shutter, plus two tiny synthesised clicks.
# main.gd feeds `tick()` every frame; this node owns no game state. Experiment.
extends Node

const R := 22050
const DIR := "res://assets/audio/"
const STEP_DB := {grass = -7.0, road = -3.0, rock = 3.0, boards = 12.0}  # per surface, on top of the speed curve
const COUNTS := {grass = 6, gravel = 10, boards = 12, snow = 10, rock = 12, road = 14, leaves = 2, kick = 2}  # recorded steps per surface
const BIRDS := 11
const DRIPS := 6

var rng := RandomNumberGenerator.new()
var steps := {}  # surface -> [AudioStream]
var birds: Array[AudioStream] = []
var drips: Array[AudioStream] = []  # off eaves and trees after rain
var hoppers: Array[AudioStream] = []  # grasshoppers in the warm grass
var thunders: Array[AudioStream] = []
var gutter: AudioStreamPlayer  # the downpipe of a house close by, in rain and for a while after
var small: Array[AudioStreamPlayer] = []  # voices for drips and grasshoppers
var sky_p: AudioStreamPlayer  # thunder: a long clip, on a voice of its own
var g_gutter := 0.0
var drip_t := 0.0
var hop := [1.0, 3.0, 5.0, 8.0]  # seconds to each grasshopper's next song
var wind_low: AudioStreamPlayer
var wind_air: AudioStreamPlayer
var river: AudioStreamPlayer
var rain: AudioStreamPlayer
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
var g_rain := 0.0
var master := 1.0
var cabin_blend := 0.0
var last_step := -1
var bird_t := 6.0
var ring_t := 0.0
var pool_i := 0
var last_clip := -1


func _ready() -> void:
	rng.seed = 4242
	for i in 6: pool.append(_player(-6.0))
	for i in 3: one_shots.append(_player(-8.0))
	for k in COUNTS:
		steps[k] = []
		for i in COUNTS[k]: steps[k].append(load("%ssteps/%s_%d.ogg" % [DIR, k, i + 1]))
	for i in BIRDS: birds.append(load("%sbird_%d.ogg" % [DIR, i + 1]))
	for i in DRIPS: drips.append(load("%sdrip_%d.ogg" % [DIR, i + 1]))
	for i in 2:
		hoppers.append(load("%shopper_%d.ogg" % [DIR, i + 1]))
		thunders.append(load("%sthunder_%d.ogg" % [DIR, i + 1]))
	for i in 6: small.append(_player(-20.0))
	sky_p = _player(-10.0)
	gutter = _loop("gutter.ogg")
	wind_low = _loop("wind_low.ogg")
	wind_air = _loop("wind_air.ogg")
	river = _loop("river.ogg")
	rain = _loop("rain.ogg")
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
	for k in pl.size():  # the next voice that is free, or the oldest
		pool_i = (pool_i + 1) % pl.size()
		if not pl[pool_i].playing: break
	var p: AudioStreamPlayer = pl[pool_i]
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# p: rain 0..1, phase (the walker's step cycle), speed (m/s), stance, kind (surface), wind 0..1, gust 0..1, water 0..1, day, snow, midge 0..1, ring (focus ring), hush (no birds: thunder in the air), mute,
# house 0..1 (a house close by), drip 0..1 (water still running off after rain), hoppers 0..1 (warm sunny grass), chill 0..1 (hard cold)
# Windows closed: soften outside ambience, keep some rain on the cabin.
# x = exterior gain, y = outside rain gain. Shutter / control sounds are dry.
static func cabin_gains(blend: float) -> Vector2:
	var b := clampf(blend, 0.0, 1.0)
	return Vector2(1.0 - .72 * b, 1.0 - .35 * b)


func tick(dt: float, p: Dictionary) -> void:
	t += dt
	cabin_blend = lerpf(cabin_blend, 1.0 if p.get("cabin", false) else 0.0, 1.0 - exp(-5.0 * dt))
	var enclosure := cabin_gains(cabin_blend)
	var outside_db := linear_to_db(enclosure.x)
	master = lerpf(master, .25 if p.mute else 1.0, 1.0 - exp(-3.0 * dt))
	var k := 1.0 - exp(-1.5 * dt)  # gains glide, so a gust swells instead of jumping
	g_low = lerpf(g_low, p.wind * (.55 + .45 * p.gust) * master * enclosure.x, k)
	g_air = lerpf(g_air, pow(p.wind, 2.0) * p.gust * .35 * master * enclosure.x, k)  # the airy layer only in strong wind, and softly
	if p.fjall != fjall_now:  # another place: another water
		fjall_now = p.fjall
		river.stream = river_fjall if fjall_now else river_calm
		river.play(rng.randf() * river.stream.get_length())
	g_river = lerpf(g_river, p.water * master * (.8 if fjall_now else .3) * enclosure.x, k)
	wind_low.volume_db = linear_to_db(maxf(g_low, .0001)) - 5.0
	wind_air.volume_db = linear_to_db(maxf(g_air, .0001)) - 7.0
	river.volume_db = linear_to_db(maxf(g_river, .0001))
	g_rain = lerpf(g_rain, p.rain * master * enclosure.y, k)
	rain.volume_db = linear_to_db(maxf(g_rain, .0001)) - 3.0
	g_gutter = lerpf(g_gutter, maxf(p.rain * .8, p.drip * .35) * p.house * master * enclosure.x, k)
	gutter.volume_db = linear_to_db(maxf(g_gutter, .0001)) - 9.0
	drip_t -= dt
	if drip_t <= 0.0:  # drips: thick just after the rain, then one now and then
		drip_t = lerpf(3.0, .22, p.drip) * rng.randf_range(.3, 1.7)
		if p.drip > .04 and not p.mute: _play(small, drips[rng.randi() % DRIPS], rng.randf_range(-36.0, -24.0) + 5.0 * p.house + outside_db, rng.randf_range(.8, 1.25))
	for i in hop.size():  # each grasshopper sings a few phrases with its own voice and distance, then rests
		hop[i] -= dt
		if hop[i] > 0.0: continue
		var sings := fmod(t * .05 + i * .37, 1.0) < .55
		hop[i] = rng.randf_range(1.1, 2.6) if sings else rng.randf_range(3.0, 7.0)
		if sings and p.hoppers > .05 and not p.mute: _play(small, hoppers[i % 2], [-27.0, -31.0, -34.0, -37.0][i] + linear_to_db(p.hoppers) + outside_db, [1.0, .9, 1.08, .95][i] + rng.randf_range(-.01, .01))
	var near := clampf(sin(t * .7) * .6 + sin(t * 1.9 + 1.0) * .5, 0.0, 1.0)  # it comes close, then drifts off
	g_whine = lerpf(g_whine, clampf((p.midge - .3) / .5, 0.0, 1.0) * near * master * enclosure.x, 1.0 - exp(-4.0 * dt))
	whine.volume_db = linear_to_db(maxf(g_whine, .0001)) - 26.0
	whine.pitch_scale = 1.0 + .03 * sin(t * 2.3)  # and the pitch shifts as it passes
	var idx := int(p.phase * 2.0)  # two steps per cycle
	if idx != last_step:
		last_step = idx
		if p.speed > .35: _footstep(p)
	bird_t -= dt
	if bird_t <= 0.0:
		bird_t = 8.0 + rng.randf() * 22.0
		if (p.day or p.summer) and p.wind < .55 and p.snow < .6 and not p.hush and not p.mute: _play(one_shots, birds[rng.randi() % BIRDS], -20.0 + rng.randf() * 5.0 + outside_db, .95 + rng.randf() * .1)
	ring_t -= dt
	if absf(p.ring) > 0.0 and ring_t <= 0.0:
		ring_t = .05
		_play(one_shots, tick_s, -24.0, .9 + rng.randf() * .2)


func _footstep(p: Dictionary) -> void:
	var kind: String = "snow" if p.snow > .4 and p.kind in ["grass", "gravel"] else p.kind
	if kind in ["grass", "gravel"] and rng.randf() < .2 * p.litter: kind = "leaves"  # a crunch of dry leaves now and then in the autumn
	var v: float = clampf(p.speed / 2.2, .3, 2.2)
	var db: float = -18.0 + 6.0 * log(v) / log(2.0) + STEP_DB.get(kind, 0.0)  # grass, asphalt and loose stuff are quiet: they were distracting
	db += rng.randf_range(-1.5, 1.5)
	var pitch := 1.0 + rng.randf_range(-.03, .03)  # a fixed clip at a fixed pitch is what made it sound like a game
	if kind == "snow": pitch *= 1.0 + .14 * p.chill; db += 3.0 * p.chill  # hard cold makes the snow creak
	if p.stance == 1: db -= 5.0; pitch *= .95
	elif p.stance == 2: db -= 14.0; pitch *= .85  # crawling: slow and soft
	var list: Array = steps[kind]
	var i := rng.randi() % list.size()
	if list.size() > 1 and i == last_clip: i = (i + 1 + rng.randi() % (list.size() - 1)) % list.size()  # never the same clip twice running
	last_clip = i
	get_tree().create_timer(rng.randf() * .03).timeout.connect(func(): _play(pool, list[i], db, pitch))  # feet do not land on the beat
	if p.fjall and kind in ["gravel", "grass"] and rng.randf() < .09:  # heavy boots now and then kick a stone aside
		get_tree().create_timer(.07 + rng.randf() * .08).timeout.connect(func(): _play(one_shots, steps.kick[rng.randi() % 2], db + 3.0, .9 + rng.randf() * .3))


func thunder(k: float) -> void:  # k 0..1: far off and dull .. over the next street
	_play([sky_p], thunders[0 if k > .7 or rng.randf() < .5 else 1], lerpf(-24.0, -7.0, k) + (linear_to_db(maxf(master, .01))), rng.randf_range(.8, 1.0))


func bang(k: float) -> void:  # a firework, k 0..1 far to near: the sharp clap of the shorter thunder, played fast (Experiment, unheard)
	var p: AudioStreamPlayer = one_shots[rng.randi() % one_shots.size()]
	p.stream = thunders[1]
	p.volume_db = lerpf(-26.0, -10.0, k) + linear_to_db(maxf(master, .01))
	p.pitch_scale = rng.randf_range(1.7, 2.6)
	p.play(.62)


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
