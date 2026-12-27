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
var task := -1  # the place's notes being synthesised on a thread: some 30 ms each, a stutter for every new one on the game's own
var ready_for = null  # the place (fjall) whose notes have been asked for
var made := {}  # the thread's until the task is done
var players: Array[AudioStreamPlayer] = []
var pi := 0
var step_t := 0.0
var step := 0
var motif: Array = []  # [eighth in the two-bar phrase, scale index]
var phrases := 0
var skip_phrase := false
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
	_ready_notes()
	var bpm := _bpm()
	step_t -= dt
	if step_t <= 0.0:
		step_t += 30.0 / bpm  # an eighth note
		_next(p.night)
		step += 1
	for e in pending: e[0] -= dt
	while not pending.is_empty() and pending[0][0] <= 0.0:
		var e: Array = pending.pop_front()
		_play(e[1], e[2])


const RHYTHMS := [[0, 2, 4, 6, 8, 11], [0, 3, 4, 7, 8, 12], [0, 2, 3, 6, 8, 10, 12], [0, 4, 6, 8, 12], [0, 1, 3, 6, 9, 12, 14]]
const ROOTS_MINOR := [0, -4, 3, -2]  # A, F, C, G: the bass follows these, two bars each
const ROOTS_MAJOR := [0, -3, -7, -5]  # C, A, F, G


# a motif that rises to a peak and falls back, ending on the root or the fifth
func _make_motif() -> void:
	var r: Array = RHYTHMS[rng.randi() % RHYTHMS.size()]
	var n := r.size()
	var peak := rng.randi_range(1, n - 2)
	var i := rng.randi_range(2, 5)
	motif = []
	for k in n:
		if k > 0: i += rng.randi_range(1, 2) if k <= peak else -rng.randi_range(1, 2)
		i = clampi(i, 0, 9)
		motif.append([r[k], i])
	var last: int = motif[n - 1][1]
	while last % 5 != 0 and last % 5 != 3: last -= 1 if last > 0 else -1  # settle on a root or a fifth
	motif[n - 1][1] = last


func _next(night: bool) -> void:
	var scale: Array = MINOR if fjall else MAJOR
	var roots: Array = ROOTS_MINOR if fjall else ROOTS_MAJOR
	var base := (57 if fjall else 60)
	var bar := step / 8
	var pos := step % 8
	if step % 64 == 0 or motif.is_empty(): _make_motif()  # a new motif every eight bars
	var root: int = base + roots[(bar / 2) % 4]
	if pos == 0 and bar % 2 == 0:  # the bass, and a slow arpeggio of the chord over it
		_play(root - 12, -11.0)
		if not night and rng.randf() < .7:
			for k in 3: pending.append([30.0 / _bpm() * (1.5 + 1.5 * k), root + [0, 7, 15 if fjall else 16][k], -17.0 - k])
	var ph := (step / 16) % 4  # the phrase within the eight bars: motif, motif varied, motif answering higher, a breath
	if step % 16 == 0: skip_phrase = ph == 3 or rng.randf() < (.35 if night else .18)
	if skip_phrase: return
	var sp := step % 16
	for k in motif.size():
		if motif[k][0] != sp: continue
		var idx: int = motif[k][1]
		if ph == 1 and k >= motif.size() - 2: idx = clampi(idx + (1 if k % 2 == 0 else -1) * rng.randi_range(1, 2), 0, 9)  # the repeat ends differently
		if ph == 2: idx = clampi(idx + 2, 0, 9)
		var m: int = base + 12 * (idx / 5) + scale[idx % 5]
		var db := -5.0 - (1.0 if k == 0 else 0.0) - rng.randf() * 3.0
		_play(m, db)
		if rng.randf() < .25: pending.append([30.0 / _bpm() * 3.0, m, db - 9.0])  # an echo three eighths later


func _bpm() -> float: return 56.0 if fjall else 74.0


func _ready_notes() -> void:  # every note _next can ask for here
	if task >= 0:
		if not WorkerThreadPool.is_task_completed(task): return
		_wait()
	if ready_for == fjall: return
	ready_for = fjall
	var base := 57 if fjall else 60
	var want := {}
	for i in 10: want[base + 12 * (i / 5) + (MINOR if fjall else MAJOR)[i % 5]] = true
	for r: int in ROOTS_MINOR if fjall else ROOTS_MAJOR: for k: int in [-12, 0, 7, 15 if fjall else 16]: want[base + r + k] = true
	var left := want.keys().filter(func(m: int) -> bool: return not cache.has(m))
	if left: task = WorkerThreadPool.add_task(func() -> void: for m: int in left: made[m] = _note(m))


func _wait() -> void:
	if task < 0: return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	cache.merge(made)
	made = {}


func _exit_tree() -> void: _wait()


func _play(midi: int, db: float) -> void:
	if not cache.has(midi): return  # not ready yet, the first second or so
	pi = (pi + 1) % players.size()
	var pl := players[pi]
	pl.stream = cache[midi]
	pl.volume_db = db - 14.0 + linear_to_db(maxf(gain, .001))
	pl.play()


static func _note(m: int) -> AudioStreamWAV:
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
	return s
