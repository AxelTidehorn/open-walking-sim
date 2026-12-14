extends SceneTree
# the real main.gd driven by synthetic input, headless (builds Moheda once, ~20 s): touch focus (#35).
# Run: godot --headless --path game --script res://tests/test_main_input.gd

var m
var fail := 0

func _touch(i: int, p: Vector2, down: bool, cancel := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i; e.position = p; e.pressed = down; e.canceled = cancel
	m._unhandled_input(e)

func _drag(i: int, p: Vector2, rel: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i; e.position = p; e.relative = rel
	m._unhandled_input(e)

func _tap(p: Vector2) -> void: _touch(0, p, true); _touch(0, p, false)

func _at(k: int) -> Vector2:  # the screen position of AF point k
	var fr: Rect2 = m.vf.frame_rect()
	return fr.position + PhotoCamera.AF_POINTS[k] * fr.size

func _check(ok: bool, what: String) -> void:
	if not ok: print("FAIL ", what); fail += 1

func _init() -> void:
	var sv := SubViewport.new()  # the headless window is 64 px: give the game a tablet-sized screen of its own
	sv.size = Vector2i(1600, 900)
	root.add_child(sv)
	m = load("res://main.gd").new()
	sv.add_child(m)
	for i in 3: await process_frame
	m.menu.close()
	m.playing = true
	m.photo.on = true
	m.photo.eye = 1.0
	m.photo.body = 0
	await process_frame
	print("viewport ", m.get_viewport().get_visible_rect().size, " finder ", m.vf.frame_rect())

	# every point by a tap, on both halves of the screen; the sequence from the bug report first
	m.photo.afp = 7
	var got := []
	for k in [5, 6, 7, 8, 9]: _tap(_at(k)); got.append(m.photo.afp)
	_check(got == [5, 6, 7, 8, 9], "taps on 5..9 chose %s" % [got])
	for k in PhotoCamera.AF_POINTS.size():
		_tap(_at(k))
		_check(m.photo.afp == k and m.photo.af, "tap on point %d chose %d" % [k, m.photo.afp])

	# a tap with a little wobble still focuses and neither walks nor turns
	var yaw: float = m.player.yaw
	_touch(0, _at(3), true); _drag(0, _at(3) + Vector2(5, 3), Vector2(5, 3))
	_check(m.touch.mx == 0.0 and m.touch.mz == 0.0 and m.player.yaw == yaw, "a wobbly tap moved or turned")
	_touch(0, _at(3) + Vector2(5, 3), false)
	_check(m.photo.afp == 3, "wobbly tap did not focus")

	# dragged away and back: a look, not a tap
	_touch(0, _at(11), true); _drag(0, _at(11) + Vector2(40, 0), Vector2(40, 0)); _drag(0, _at(11), Vector2(-40, 0)); _touch(0, _at(11), false)
	_check(m.photo.afp == 3, "drag out and back counted as a tap")

	# a cancelled touch, a tap on the LCD strip or outside the picture, and the MF-7 change nothing
	_touch(0, _at(12), true); _touch(0, _at(12), false, true)
	_check(m.photo.afp == 3, "cancelled touch focused")
	var fr: Rect2 = m.vf.frame_rect()
	_tap(Vector2(fr.get_center().x, fr.end.y + 10))
	_tap(Vector2(fr.position.x - 20, fr.get_center().y))
	_check(m.photo.afp == 3, "tap outside the picture focused")
	m.photo.body = 1
	_tap(_at(0))
	_check(m.photo.afp == 3, "MF-7 took a focus tap")
	m.photo.body = 0

	# one finger walks, the other taps a point
	var w := Vector2(100, 450)
	_touch(0, w, true); _drag(0, w + Vector2(0, -50), Vector2(0, -50))
	_check(m.touch.mz < 0.0, "walking finger did not walk")
	_touch(1, _at(9), true); _touch(1, _at(9), false)
	_check(m.photo.afp == 9 and m.touch.mz < 0.0, "second finger's tap: afp %d, walking %s" % [m.photo.afp, m.touch.mz < 0.0])

	# a menu that swallows the release leaves no walking behind
	m.menu.show_pause()
	await process_frame
	m.menu.close()
	_check(m.touch.mz == 0.0 and m.touch.move == -1, "still walking after a menu")

	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)
