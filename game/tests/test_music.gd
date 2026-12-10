extends SceneTree
const MU = preload("res://music.gd")
# The generated music: notes render, and a minute of ticking plays a sensible number of them. godot --headless --script tests/test_music.gd

func _initialize() -> void:
	var m = MU.new()
	root.add_child(m)
	await process_frame
	var bad := 0
	var s: AudioStreamWAV = m._note(60)
	if s.data.size() < 40000: bad += 1; print("FAIL note")
	for place in [true, false]:
		m.gain = 1.0
		for i in 3600:
			m.tick(1.0 / 60, {on = true, fjall = place, duck = false, night = false})
		print("fjall ", place, " steps ", m.step, " notes cached ", m.cache.size())
		if m.step < 25: bad += 1; print("FAIL tempo")
	m.free()
	var bus := AudioServer.get_bus_index("Music")
	if bus >= 0: AudioServer.remove_bus(bus)
	await process_frame # let the audio server release the generated streams and bus effect
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
