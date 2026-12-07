# Generative background music: sparse plucked notes (glockenspiel/kalimba-like, synthesised on first use) from a pentatonic scale, a soft
# bass note now and then, an occasional echo, through a reverb bus. Slower and minor on the fjäll, brighter and a little quicker in Moheda.
# Different every session. main.gd feeds `tick()`; the node owns no game state. Experiment: shortcut: no recorded instruments, no chords
# beyond a three-note pool per four bars; a composed loop would replace `_next`.
extends Node

const R := 22050
const MINOR := [0, 3, 5, 7, 10]  # minor pentatonic, semitones
const MAJOR := [0, 2, 4, 7, 9]

var rng := RandomNumberGenerator.new()
var cache := {}
var players: Array[AudioStreamPlayer] = []
var pi := 0
var step_t := 0.0
var step := 0
var pool: Array[int] = [0, 2, 3]
var idx := 5  # position in the scale, two octaves
var pending: Array = []  # echoes: [time left, midi, db]
var gain := 0.0
var fjall := true


func _ready() -> void:
	rng.randomize()
	AudioServer.add_bus()
	var b := AudioServer.bus_count - 1
	AudioServer.set_bus_name(b, "Music")
	var rv := AudioEffectReverb.new()
	rv.room_size = .85
	rv.damping = .45
	rv.wet = .38
	rv.dry = .75
	AudioServer.add_bus_effect(b, rv)
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		add_child(p)
		players.append(p)


# p: on (the player's switch), fjall (which place), duck (photo mode: quieter), night
func tick(dt: float, p: Dictionary) -> void:
	fjall = p.fjall
	gain = lerpf(gain, (0.0 if not p.on else (.5 if p.duck else 1.0)), 1.0 - exp(-1.2 * dt))
	if gain < .01: return
	var bpm := 56.0 if fjall else 74.0
	step_t -= dt
	if step_t <= 0.0:
		step_t += 30.0 / bpm  # an eighth note
		_next(p.night)
		step += 1
	for e in pending: e[0] -= dt
	while not pending.is_empty() and pending[0][0] <= 0.0:
		var e: Array = pending.pop_front()
		_play(e[1], e[2])


func _next(night: bool) -> void:
	var scale: Array = MINOR if fjall else MAJOR
	if step % 32 == 0:  # four bars: a new three-note pool to wander round
		pool = [rng.randi() % 5, rng.randi() % 5, rng.randi() % 5]
	if step % 8 == 0 and rng.randf() < .7: _play(_midi(scale, pool[0], -1), -12.0)  # the bass, an octave below
	var chance := (.22 if night else .3) if fjall else (.3 if night else .4)
	if rng.randf() < chance:
		idx = clampi(idx + rng.randi_range(-2, 2), 0, 9)
		if rng.randf() < .35: idx = pool[rng.randi() % 3] + 5 * (rng.randi() % 2)  # home in on the pool now and then
		var m := _midi(scale, idx % 5, idx / 5)
		var db := -5.0 - rng.randf() * 5.0
		_play(m, db)
		if rng.randf() < .28: pending.append([30.0 / (56.0 if fjall else 74.0) * 3.0, m, db - 9.0])  # an echo three eighths later


func _midi(scale: Array, degree: int, octave: int) -> int:
	return (57 if fjall else 60) + 12 * octave + scale[degree % 5]


func _play(midi: int, db: float) -> void:
	pi = (pi + 1) % players.size()
	var pl := players[pi]
	pl.stream = _note(midi)
	pl.volume_db = db - 14.0 + linear_to_db(maxf(gain, .001))
	pl.play()


func _note(m: int) -> AudioStreamWAV:
	if cache.has(m): return cache[m]
	var f := 440.0 * pow(2.0, (m - 69) / 12.0)
	var n := int(R * 2.4)
	var x := PackedFloat32Array()
	x.resize(n)
	for i in n:
		var t := float(i) / R
		var v := sin(TAU * f * t) * exp(-t / .9) + sin(TAU * f * 1.004 * t) * .5 * exp(-t / .8)  # a little chorus
		v += sin(TAU * f * 2.0 * t) * .3 * exp(-t / .35) + sin(TAU * f * 3.0 * t) * .1 * exp(-t / .18) + sin(TAU * f * 5.4 * t) * .05 * exp(-t / .08)  # the bright mallet
		x[i] = v * smoothstep(0.0, .004, t) * (1.0 - smoothstep(2.2, 2.4, t))
	var peak := .001
	for v in x: peak = maxf(peak, absf(v))
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n: b.encode_s16(i * 2, int(x[i] / peak * .8 * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = R
	s.data = b
	cache[m] = s
	return s
