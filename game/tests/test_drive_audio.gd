# Pure sound-layer shape/mix + real Godot AudioStreamPlayer3D lifecycle.
# No assets or world data required; headless cannot assess listening quality.
extends SceneTree
const Sound := preload("res://experiments/drive_audio.gd")
const Outside := preload("res://audio.gd")
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL ", what)


func stats(s: AudioStreamWAV) -> Dictionary:
	var b := s.data
	var sum := 0.0
	var squares := 0.0
	var peak := 0.0
	var step_max := 0.0
	var diff_sq := 0.0
	var previous := b.decode_s16(0) / 32768.0
	for i in Sound.FRAMES:
		var x := b.decode_s16(i * 2) / 32768.0
		sum += x
		squares += x * x
		peak = maxf(peak, absf(x))
		var delta := x - previous
		step_max = maxf(step_max, absf(delta))
		diff_sq += delta * delta
		previous = x
	var seam := absf(previous - b.decode_s16(0) / 32768.0)
	return {seconds = s.get_length(), peak = peak, rms = sqrt(squares / Sound.FRAMES),
		mean = sum / Sound.FRAMES, step_max = step_max, seam = seam,
		step_rms = sqrt(diff_sq / Sound.FRAMES), bytes = b.size()}


func _initialize() -> void:
	check(Outside.cabin_gains(0.0) == Vector2.ONE, "walking ambience unchanged")
	var attenuation := Outside.cabin_gains(1.0)
	check(attenuation.x < .3 and attenuation.y > .6, "cabin muffles wind more than rain")
	check(Outside.cabin_gains(.5).x > attenuation.x, "gradual enclosure blend")
	var start := Time.get_ticks_usec()
	var sound := Sound.new()
	root.add_child(sound)
	await process_frame
	var ready_ms := (Time.get_ticks_usec() - start) / 1000.0
	var resources := {}
	var allocated := 0
	for i in Sound.NAMES.size():
		var s: AudioStreamWAV = sound.players[i].stream
		var m := stats(s)
		allocated += m.bytes
		resources[Sound.NAMES[i]] = m
		check(s.loop_mode == AudioStreamWAV.LOOP_FORWARD and s.loop_end == Sound.FRAMES and s.mix_rate == Sound.RATE, "loop format")
		check(m.peak < .701 and m.rms > .03 and absf(m.mean) < .0001, "level and DC")
		check(m.seam <= m.step_max and m.seam < maxf(m.step_rms * 5.0, .01), "loop boundary not a large discontinuity: %s" % Sound.NAMES[i])
		check(not sound.players[i].playing and sound.players[i].volume_db <= -80.0, "initial silence")
	check(allocated <= 800000, "bounded PCM bytes")
	# The motor only depends on RPM/load; independently vary speed and surface.
	var idle := Sound.target(850, 0, 0, "road")
	var rev := Sound.target(4000, 0, 1, "road")
	var road := Sound.target(2200, 80.0/3.6, .4, "road")
	var gravel := Sound.target(2200, 80.0/3.6, .4, "gravel")
	var reverse := Sound.target(2200, -80.0/3.6, .4, "road")
	var more_rpm := Sound.target(3000, 80.0/3.6, .4, "road")
	check(idle.gains.y == 0 and idle.gains.z == 0 and idle.gains.w == 0, "stationary only engine")
	check(rev.gains.x > idle.gains.x and rev.pitches.x > idle.pitches.x and rev.gains.y == 0, "rev at rest no road")
	check(gravel.gains.z > road.gains.y and gravel.gains.y == 0 and road.gains.z == 0, "surface distinct")
	check(road.gains.x == gravel.gains.x and road.gains.w == gravel.gains.w, "surface isolates engine/wind")
	check(road.gains == reverse.gains and road.pitches == reverse.pitches, "reverse uses magnitude")
	check(absf(more_rpm.gains.y - road.gains.y) < .0001 and more_rpm.pitches.y == road.pitches.y and more_rpm.gains.w == road.gains.w, "gear shifts do not pitch tires or wind")
	var full: Vector4 = Sound.target(5800, 36, 1, "gravel").gains
	check(full.x + full.y + full.z + full.w < .70, "nominal mix headroom")
	for i in 120: sound.tick(DT, 2200, 22.222, .4, "road", false, false, 0.0)
	await process_frame
	var prior := sound.gain
	sound.tick(DT, 2200, 22.222, .4, "gravel", false, false, 0.0)
	check(sound.gain.y > 0 and sound.gain.z > 0 and sound.gain.y < prior.y, "surface crossfades")
	for i in 90: sound.tick(DT, 2200, 22.222, .4, "gravel", false, false, 0.0)
	check(sound.gain.z > .1 and sound.gain.y < .001, "gravel settles")
	var held := sound.gain
	for i in 30: sound.tick(0.0, 2200, 22.222, .4, "gravel", true, false, 0.0)
	check(sound.gain == held and sound.players.all(func(p): return p.stream_paused and p.volume_db <= -80.0), "pause freezes and mutes")
	sound.tick(DT, 2200, 22.222, .4, "gravel", false, false, 0.0)
	check(sound.players.all(func(p): return not p.stream_paused), "resume")
	sound.tick(DT, 850, 0, 0, "road", false, true, 0.0)
	check(sound.gain == Vector4.ZERO and sound.players.all(func(p): return not p.playing and p.volume_db <= -80.0), "park stops and resets")
	var second := Sound.new()
	root.add_child(second)
	await process_frame
	check(second.players[0].stream == sound.players[0].stream, "place switch reuses generated PCM")
	check(second.players.all(func(p): return not p.playing), "later car starts silent")
	second.queue_free()
	var duplicate := Sound.make_stream(0)
	check(duplicate.data == sound.players[0].stream.data, "deterministic engine samples")
	print("DRIVE_AUDIO_TEST ", JSON.stringify({layers = resources, pcm_bytes = allocated, ready_ms = ready_ms, elapsed_ms = (Time.get_ticks_usec()-start)/1000.0, failures = bad}))
	sound.queue_free()
	await process_frame
	await process_frame
	check(not is_instance_valid(sound), "audio node freed")
	quit(1 if bad else 0)
