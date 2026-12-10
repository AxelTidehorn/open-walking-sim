extends SceneTree
const SS = preload("res://audio.gd")
# Every recording loads and tick() runs a few seconds without errors. Needs the project imported once (godot --headless --import).
# godot --headless --script tests/test_audio.gd

func _initialize() -> void:
	var a = SS.new()
	root.add_child(a)
	await process_frame
	var bad := 0
	for k in SS.COUNTS:
		if a.steps[k].size() != SS.COUNTS[k] or a.steps[k].any(func(s): return s == null or s.get_length() < .1): bad += 1; print("FAIL steps ", k)
	if a.birds.size() != SS.BIRDS or a.birds.any(func(s): return s == null or s.get_length() < .2): bad += 1; print("FAIL birds")
	for p in [a.wind_low, a.wind_air, a.river]: if p.stream == null or not p.stream.loop or not p.playing: bad += 1; print("FAIL loop")
	for i in 300: a.tick(1.0 / 60, {summer = false, litter = .5, fjall = true, phase = fmod(i / 45.0, 1.0), speed = 2.0, stance = 0, kind = "boards", wind = .6, water = .5, day = true, snow = 0.0, midge = 1.0, ring = 1.0, mute = false})
	a.shutter(.01)
	a.free()
	await process_frame # let the audio server release streams from the freed players
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
