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
	var params := {rain = 0.0, summer = false, litter = .5, fjall = true, phase = 0.0, speed = 2.0, stance = 0, kind = "boards", wind = .6, gust = .5, water = .5, day = true, snow = 0.0, midge = 1.0, ring = 1.0, hush = false, house = 1.0, drip = 1.0, hoppers = 1.0, chill = 0.0, mute = false}
	for i in 300:
		params.phase = fmod(i / 45.0, 1.0)
		a.tick(1.0 / 60, params)
	if a.drips.size() != SS.DRIPS or (a.drips + a.hoppers + a.thunders).any(func(s): return s == null or s.get_length() < .1): bad += 1; print("FAIL drips, grasshoppers or thunder")
	if not a.small.any(func(v): return v.playing): bad += 1; print("FAIL nothing drips or sings")
	if a.gutter.volume_db < -30.0: bad += 1; print("FAIL no water in the gutter")
	a.thunder(1.0)
	if not a.sky_p.playing: bad += 1; print("FAIL no thunder")
	a.shutter(.01)
	var exterior: float = a.g_low
	params.speed = 0.0
	params.ring = 0.0
	params.cabin = true
	for i in 240: a.tick(1.0 / 60, params)
	if a.g_low >= exterior * .35: bad += 1; print("FAIL cabin does not attenuate outside wind")
	params.cabin = false
	for i in 240: a.tick(1.0 / 60, params)
	if a.g_low < exterior * .98: bad += 1; print("FAIL outside sound did not return")
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
