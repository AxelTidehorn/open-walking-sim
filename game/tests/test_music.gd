extends SceneTree
# The generated music: notes render, a minute of ticking plays a sensible number of them, and every one was made ready on the thread.
# godot --headless --script tests/test_music.gd

class Heard extends "res://music.gd":
	var missed := 0
	func _play(midi: int, db: float) -> void:
		missed += int(not cache.has(midi))
		super(midi, db)


func _initialize() -> void:
	var m := Heard.new()
	root.add_child(m)
	await process_frame
	var bad := 0
	var s: AudioStreamWAV = m._note(60)
	if s.data.size() < 40000: bad += 1; print("FAIL note")
	for place in [true, false]:
		m.gain = 1.0
		m.fjall = place
		m._ready_notes()
		m._wait()
		for i in 3600:
			m.tick(1.0 / 60, {on = true, fjall = place, duck = false, night = false})
		print("fjall ", place, " steps ", m.step, " notes cached ", m.cache.size(), " missed ", m.missed)
		if m.step < 25: bad += 1; print("FAIL tempo")
	if m.missed: bad += 1; print("FAIL notes not ready")
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
