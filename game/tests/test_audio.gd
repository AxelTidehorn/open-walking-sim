extends SceneTree
const SS = preload("res://audio.gd")
# The synthesised sounds exist and are not silent or clipped; tick() runs a few seconds without errors. godot --headless --script tests/test_audio.gd

func _initialize() -> void:
	var a = SS.new()
	root.add_child(a)
	await process_frame
	var bad := 0
	for k in SS.KINDS:
		for s in a.steps[k]:
			var d: PackedByteArray = s.data
			var peak := 0
			for i in range(0, d.size(), 2): peak = maxi(peak, absi(d.decode_s16(i)))
			if d.size() < 2000 or peak < 15000 or peak > 32767: bad += 1; print("FAIL step ", k, " ", d.size(), " ", peak)
	print("steps ok" if bad == 0 else "steps bad")
	for i in 300: a.tick(1.0 / 60, {phase = fmod(i / 45.0, 1.0), speed = 2.0, stance = 0, kind = "boards", wind = .6, water = .5, day = true, snow = 0.0, ring = 1.0, mute = false})
	a.shutter(.01)
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
