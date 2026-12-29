extends SceneTree
# the real main.gd driven by synthetic input, headless (builds Moheda once, ~20 s): no world before a place is chosen (#47), touch focus (#35), returning to a photo's spot (#41), pause (#38),
# a frozen camera during exposure (#37).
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

func _idle() -> void:  # until the shutter has closed (at most ~10 s)
	for i in 2000:
		if not m.photo.busy: return
		await process_frame

func _check(ok: bool, what: String) -> void:
	if not ok: print("FAIL ", what); fail += 1

func _put(text: String) -> void:
	var f := FileAccess.open(m.save_path, FileAccess.WRITE)
	f.store_string(text)

func _on_disk() -> String: return FileAccess.get_file_as_string(m.save_path)

func _saves() -> void:  # #131: a failed save keeps the old one, a restored walk stands somewhere walkable, nothing is saved on the way. Starts on Sälka's northern tile
	m.Journeys.session = "user://test_save.json"
	m.Trails.path = "user://test_trails_input.json"
	m.save_path = m.Journeys.session
	m.free_mode = true  # leaves for the start screen without being asked to keep it; test_journeys.gd has the rest
	var part: String = m.save_path + ".part"
	for f in [part, m.save_path]: DirAccess.remove_absolute(f)
	var at := Vector2(m.player.x, m.player.z)
	_check(m.save_game() and not FileAccess.file_exists(part), "save failed or left its part")
	var good := _on_disk()
	_check(JSON.parse_string(good).area == "salka", "the save does not say salka")
	m.player.yaw = .5
	DirAccess.make_dir_absolute(part)  # the new file cannot be written
	_check(not m.save_game() and _on_disk() == good, "an unwritable save harmed the old one")
	m.menu.show_pause()
	m.menu.to_start.emit()
	_check(m.playing and m.menu.screen == "pause" and m.menu.status.text != "", "left the walk although it was not saved")
	DirAccess.remove_absolute(part)
	m.moving = true
	_check(not m.save_game() and _on_disk() == good, "saved on the way to another place")
	m.moving = false
	var kept: String = m.save_path
	m.save_path = "user://test_save_dir"  # the new file cannot take the old one's place
	DirAccess.make_dir_absolute(m.save_path)
	_check(not m.save_game() and not FileAccess.file_exists(m.save_path + ".part"), "a failed replacement passed as saved")
	DirAccess.remove_absolute(m.save_path)
	m.save_path = kept

	# damaged saves: told on the start screen, no world built, the file as it was; a leftover .part is not a save
	var w = m.world
	m.menu.to_start.emit()
	_check(not m.playing and m.menu.screen == "start", "did not reach the start screen")
	good = _on_disk()
	for bad in ["", good.left(40), "[1]", '{"area": "nowhere"}', '{"area": 5}', " ".repeat(70000)]:
		_put(bad)
		await m.resume_walk()
		_check(not m.playing and m.world == w and m.menu.screen == "start" and m.menu.status != null and _on_disk() == bad, "damaged save: %s" % bad.left(30))
	DirAccess.rename_absolute(m.save_path, part)
	await m.resume_walk()
	_check(not m.playing, "a part file passed as a save")
	DirAccess.remove_absolute(part)

	# back on the northern tile, unloaded meanwhile
	_put(good)
	for t in m.world.tiles.duplicate(): if t.k != Vector2i.ZERO: m.world._drop(t)
	_check(m.world.needs_tile(at), "the northern tile did not go")
	m.to_spawn()
	await m.resume_walk()
	_check(m.playing and m.world == w and m.world.inside(at.x, at.y) and Vector2(m.player.x, m.player.z).distance_to(at) < .01 and is_equal_approx(m.player.yaw, .5), "not back on the northern tile: %s" % Vector2(m.player.x, m.player.z))
	# off the map or no position at all: the start, and it says so. Settings still come back
	for p in ['{"x": 90000.0, "z": 0.0}', '{"x": 1e300, "z": 0.0}', '{"x": "3"}', '7']:
		m.playing = false
		m.player.x = 5.0
		_put('{"area": "salka", "player": %s, "state": {"season": 2}}' % p)
		await m.resume_walk()
		_check(m.playing and m.player.x == m.world.spawn.x and m.note.contains("starten") and m.state.season == 2, "position %s" % p)
	# inside something: beside it
	var b: Vector2 = Vector2.INF
	for i in 40000:
		var c: Vector2 = Vector2(m.world.spawn.x, m.world.spawn.y) + Vector2(i % 200 - 100, i / 200 - 100)
		if m.world.blocked(c.x, c.y): b = c; break
	m.playing = false
	_put(JSON.stringify({area = "salka", player = {x = b.x, z = b.y}}))
	await m.resume_walk()
	_check(b.is_finite() and not m.world.blocked(m.player.x, m.player.z), "restored inside something at %s" % b)
	DirAccess.remove_absolute(m.save_path)

func _init() -> void:
	var sv := SubViewport.new()  # the headless window is 64 px: give the game a tablet-sized screen of its own
	sv.size = Vector2i(1600, 900)
	root.add_child(sv)
	m = load("res://main.gd").new()
	m.Journeys.session = "user://test_save.json"  # never the player's own
	m.Trails.path = "user://test_trails_input.json"
	m.Journeys.dir = "user://test_journeys_input"
	for f in DirAccess.get_files_at(m.Journeys.dir) if DirAccess.dir_exists_absolute(m.Journeys.dir) else PackedStringArray(): DirAccess.remove_absolute(m.Journeys.dir + "/" + f)
	DirAccess.remove_absolute(m.Journeys.session)
	sv.add_child(m)
	for i in 3: await process_frame
	# #47: the start screen comes up with no world built; the gallery works; a new walk builds exactly the place chosen
	_check(m.world == null and m.menu.screen == "start" and not m.playing, "a world was built before a place was chosen")
	m.menu.show_gallery()
	await process_frame
	_check(m.menu.screen == "gallery", "gallery before a world")
	m.menu.show_start()
	# #129: a selection (or Escape) must leave the world and save untouched until explicit confirmation.
	var save_before := FileAccess.get_file_as_bytes(m.save_path) if FileAccess.file_exists(m.save_path) else PackedByteArray()
	m.menu.show_places()
	m.menu._select_place("salka")
	_check(m.world == null and not m.playing, "browsing built a world")
	var escape := InputEventKey.new()
	escape.pressed = true; escape.keycode = KEY_ESCAPE
	m._unhandled_input(escape)
	_check(m.menu.screen == "start" and m.world == null, "escape did not return to start")
	var save_after := FileAccess.get_file_as_bytes(m.save_path) if FileAccess.file_exists(m.save_path) else PackedByteArray()
	_check(save_before == save_after, "browsing changed the save")
	m.menu.show_places()
	m.menu._select_place("moheda")
	m.menu._confirm_place()
	m.menu._confirm_place()  # a rapid second confirmation cannot start a second build
	for i in 600:
		if m.playing: break
		await process_frame
	_check(m.playing and m.world != null and m.area == "moheda" and not m.menu.visible and not m.menu.has_node("StartSlides"), "new walk did not start in Moheda")
	_check(Vector2(m.player.x, m.player.z) == Vector2(m.world.spawn.x, m.world.spawn.y), "not at the spawn")
	# #38: a paused walk stands still: cars, their spawn timer, the walker and the clock
	var until := Time.get_ticks_msec() + 20000  # not in frames: four in ten tries find no street for a car, and the next comes 3 s later
	while m.traffic.cars.size() < 2 and Time.get_ticks_msec() < until: await process_frame
	m.walker.vel = Vector2(1.2, 0.0)
	m.act(KEY_ESCAPE)
	_check(m.menu.screen == "pause" and m.walker.vel == Vector2.ZERO, "pause did not stop the walker")
	var snap := func() -> Array: return [m.traffic.cars.map(func(c: Dictionary) -> Vector2: return c.pos), m.traffic.spawn_t, m.player.x, m.player.z, m.state.hour]
	var paused: Array = snap.call()
	for i in 300: await process_frame
	_check(snap.call() == paused and m.traffic.cars.size() > 0, "the walk moved while paused: %s / %s" % [paused, snap.call()])
	m.menu.close(); m.play()
	for i in 30: await process_frame
	_check(m.traffic.cars.map(func(c: Dictionary) -> Vector2: return c.pos) != paused[0] and Vector2(m.player.x, m.player.z) == Vector2(paused[2], paused[3]), "after resume: cars still or walker moved")
	# #39: a quiet HUD: place and weather for a moment on arrival or a change (not each clock minute), help (F1) and diagnostics (F3) on demand, a save message always
	_check(m.hud.visible and m.hud.text.begins_with("Moheda · ") and not m.hud.text.contains("fps"), "arrival HUD: %s" % m.hud.text)
	m.info_until = 0; m.seen = m.info_key(); m.draw_hud()
	_check(not m.hud.visible, "the HUD did not go quiet: %s" % m.hud.text)
	m.state.hour += 1.0 / 60.0; m.apply_tod()
	_check(not m.hud.visible, "a clock minute spoke: %s" % m.hud.text)
	m.info_until = -61000; m.state.season = 1; m.apply_tod()
	_check(m.hud.visible and m.hud.text.contains("Sensommar"), "a new season said nothing: %s" % m.hud.text)
	m.state.season = 0; m.apply_tod(); m.info_until = 0; m.seen = m.info_key(); m.draw_hud()
	m.act(KEY_F1)
	_check(m.hud.text.contains("M karta") and m.hud.text.contains("C kamera") and not m.hud.text.contains("fps"), "walking help: %s" % m.hud.text)
	m.photo.on = true; m.draw_hud()
	_check(m.hud.text.contains("Tab kamerahus") and m.hud.text.contains("O objektiv") and m.hud.text.contains("M auto/manuell"), "photo help: %s" % m.hud.text)
	var env: Environment = m.vp.find_world_3d().environment
	var glow := [env.glow_blend_mode, env.glow_hdr_threshold, env.glow_hdr_scale, env.glow_intensity]
	m.act(KEY_F2); _check(m.pigment == 1.0 and env.glow_hdr_threshold < .9, "F2 turns the new light on")
	m.act(KEY_F2); _check(m.pigment == 0.0 and glow == [env.glow_blend_mode, env.glow_hdr_threshold, env.glow_hdr_scale, env.glow_intensity], "F2 again brings the old glow back")
	m.photo.on = false; m.act(KEY_F1); m.act(KEY_F3)
	_check(m.hud.text.contains("fps") and m.hud.text.contains("P upplösning") and not m.hud.text.contains("M karta"), "diagnostics: %s" % m.hud.text)
	m.act(KEY_F3); m.act(KEY_H); m.note = "Kunde inte spara bilden"; m.draw_hud()
	_check(m.hud.visible and m.hud.text == m.note, "a save failure under a clean picture: %s" % m.hud.text)
	m.act(KEY_H); m.note = ""; m.draw_hud()
	_check(not m.hud.visible, "HUD after help, diagnostics and H off again: %s" % m.hud.text)
	# touch: each mode its own few controls, the rest behind Mer; no overlaps, nothing off screen or over the picture's centre at three sizes;
	# every former button's key still on one; a touch on a button presses it and neither walks, looks nor focuses
	m.build_touch()
	var shown := func() -> Array: return m.touch_ui.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	var reach := {}
	for s: Vector2i in [Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1600, 900)]:
		sv.size = s
		for v in 4:  # walking, photo mode; Mer shut, then open
			var ph := v % 2 == 1
			m.photo.on = ph; m.photo.eye = 1.0 if ph else 0.0; m.diag = true; m.more_open = v > 1
			m.resize(); m.touch_refresh()
			await process_frame
			var bs: Array = shown.call()
			var fr0: Rect2 = m.vf.frame_rect()
			var mid := Rect2(fr0.position + fr0.size * .3, fr0.size * .4)  # the centre: round the inner nine AF points
			for i in bs.size():
				var r: Rect2 = bs[i].get_global_rect()
				reach[bs[i].get_meta("key")] = true
				_check(Rect2(Vector2.ZERO, Vector2(s)).encloses(r), "%s at %s: %s off screen %s" % [bs[i].text, s, "photo" if ph else "walk", r])
				_check(not (ph and r.intersects(Rect2(fr0.position.x, fr0.end.y, fr0.size.x, fr0.size.y * .1))), "%s covers the LCD strip at %s" % [bs[i].text, s])
				_check(not r.intersects(mid) or (m.more_open and not ph), "%s covers the picture's centre at %s" % [bs[i].text, s])  # an open Mer may, while walking
				for j in i: _check(not r.intersects(bs[j].get_global_rect()), "%s and %s overlap at %s" % [bs[i].text, bs[j].text, s])
			var names: Array = bs.map(func(b: Button) -> String: return b.text)
			_check(("Karta" in names) != ph and ("Auto / Man." in names) == (ph and m.more_open) and ("Ta bild" in names) == ph and ("Kamera" in names) != ph, "%s buttons: %s" % ["photo" if ph else "walk", names])
	for k in [KEY_ESCAPE, KEY_PERIOD, KEY_CTRL, KEY_ALT, KEY_C, KEY_M, KEY_T, KEY_U, KEY_Y, KEY_L, KEY_K, KEY_G, KEY_P, KEY_H, KEY_SPACE, KEY_O, KEY_Q, KEY_E, KEY_Z, KEY_X, KEY_I, KEY_TAB, KEY_F, KEY_N, KEY_J, KEY_R, KEY_V, KEY_F1, KEY_F2, KEY_F3]:
		_check(reach.has(k), "no button presses %s" % OS.get_keycode_string(k))
	m.diag = false; m.more_open = false; m.touch_refresh()
	_check(shown.call().all(func(b: Button) -> bool: return b.get_meta("mode", "") != "d"), "look keys shown without the diagnostics")
	var press := func(label: String) -> void:  # a finger on the button, through the GUI as a device sends it
		var b: Button = shown.call().filter(func(x: Button) -> bool: return x.text == label)[0]
		for down: bool in [true, false]:
			var e := InputEventScreenTouch.new(); e.position = b.get_global_rect().get_center(); e.pressed = down
			sv.push_input(e)
	var ap: int = m.photo.ap
	m.photo.afp = 7
	press.call("f +")
	_check(m.photo.ap == ap + 1 and m.photo.afp == 7 and m.touch.look == -1 and m.touch.move == -1, "f + by touch: ap %d, afp %d, look %d" % [m.photo.ap, m.photo.afp, m.touch.look])
	m.photo.ap = ap
	m.photo.on = false; m.photo.eye = 0.0; m.resize(); m.touch_refresh()
	await process_frame
	press.call("Karta")
	_check(m.map.open and m.touch.move == -1 and m.touch.look == -1, "Karta by touch")
	press.call("Karta")
	if m.map.open:  # Moheda has a second sheet, the road to Vrigstad, once it is read
		_check(m.map.wide, "Karta did not turn the map")
		press.call("Karta")
	_check(not m.map.open and not m.map.wide, "Karta did not put the map away")
	# the player's own car: E gets in only beside it, the walking keys drive it, it has to stand still before one gets out, and the save knows where it is
	var car = m.car
	m.act(KEY_E)
	_check(not car.driving() and not m.car_btn.visible, "got in from the spawn")
	m.player.x = car.door().x; m.player.z = car.door().y
	await process_frame
	_check(m.car_btn.is_visible_in_tree(), "no button beside the car")
	press.call("Bilen")
	_check(car.driving(), "did not get in")
	var walks_fov: float = m.cam.fov
	await process_frame
	_check(m.cam.fov > walks_fov + 5.0, "no wider view at the wheel")
	var stood_at: Vector2 = car.c.pos
	m.touch.mz = -1.0
	until = Time.get_ticks_msec() + 5000  # headless frames are far shorter than real ones
	while car.c.pos.distance_to(stood_at) < .4 and Time.get_ticks_msec() < until: await process_frame
	m.touch.mz = 0.0
	_check(car.c.pos.distance_to(stood_at) > .3 and Vector2(m.player.x, m.player.z).distance_to(car.c.pos) < 1.0, "it did not drive off with its driver")
	# Compare the driving modes in the same car while the pause menu holds it still.
	m.act(KEY_ESCAPE)
	var frozen := [car.c.pos, car.c.speed, car.c.yaw, car.steer, car.cabin]
	var choose := func(label: String) -> void:
		for b: Button in m.menu.find_children("*", "Button", true, false):
			if b.text == label:
				b.pressed.emit()
				return
		_check(false, "missing pause option " + label)
	choose.call("Körmodell · Original")
	m._unhandled_input(escape)
	_check(m.menu.screen == "pause" and not car.feel, "cancel changed the drive mode")
	for choice: Array in [["Original", "Tyngre", "weighted"], ["Tyngre", "Tyngre + automat", "auto"], ["Tyngre + automat", "Original", "original"]]:
		choose.call("Körmodell · " + choice[0])
		choose.call(choice[1])
		await process_frame
		_check(m.menu.screen == "pause" and m.drive_mode == choice[2], "wrong selected drive mode")
		_check((car.feel != null) == (choice[2] != "original") and (car.powertrain != null) == (choice[2] == "auto"), "wrong dynamics")
		_check(car.c.has("engine_gain_db") == (choice[2] == "auto"), "stale engine mix")
		_check(frozen == [car.c.pos, car.c.speed, car.c.yaw, car.steer, car.cabin], "drive mode moved or rebuilt the car")
	choose.call("Kupé · Original")
	m._unhandled_input(escape)
	_check(m.menu.screen == "pause" and car.cabin.style == "original", "cancel changed the cabin")
	choose.call("Körmodell · Original")
	choose.call("Tyngre + automat")
	var live := [car.feel, car.powertrain, car.cabin.charm, car.cabin.rear, car.cabin.wipers[0], car.cabin.speed]
	for choice: Array in [["Original", "Norr", "nordic"], ["Norr", "Sport", "sport"], ["Sport", "Original", "original"]]:
		choose.call("Kupé · " + choice[0])
		choose.call(choice[1])
		await process_frame
		_check(m.menu.screen == "pause" and car.cabin.style == choice[2], "wrong cabin")
		_check(frozen == [car.c.pos, car.c.speed, car.c.yaw, car.steer, car.cabin], "cabin change moved the car")
		_check(live == [car.feel, car.powertrain, car.cabin.charm, car.cabin.rear, car.cabin.wipers[0], car.cabin.speed], "lost live parts")
		_check(car.cabin.wheel.get_child_count() == 1 and car.cabin.fittings.get_child_count() == 2, "duplicate cabin meshes")
	choose.call("Körmodell · Tyngre + automat")
	choose.call("Original")
	choose.call("Fortsätt")
	car.c.speed = 5.0
	m.act(KEY_E); m.act(KEY_C)
	_check(car.driving() and not m.photo.on, "out of a moving car, or a camera at the wheel")
	car.c.speed = 0.0
	_check(m.save_game() and JSON.parse_string(_on_disk()).car.size() == 3, "the save has no car")
	m.act(KEY_E)
	_check(not car.driving() and not m.world.blocked(m.player.x, m.player.z), "not out on free ground")
	await process_frame
	_check(is_equal_approx(m.cam.near, .3) and is_equal_approx(m.cam.fov, walks_fov), "still the car's lens")
	var bike = m.moped
	var parked: Vector2 = bike.c.pos
	m.player.x = bike.door().x; m.player.z = bike.door().y
	await process_frame
	_check(m.car_btn.is_visible_in_tree() and m.car_btn.text == "Moppen", "no button beside the moped")
	press.call("Moppen")
	_check(bike.driving() and not car.driving(), "wrong vehicle")
	m.touch.mz = -1.0
	until = Time.get_ticks_msec() + 5000
	while bike.c.pos.distance_to(parked) < .4 and Time.get_ticks_msec() < until: await process_frame
	m.touch.mz = 0.0
	_check(bike.c.pos.distance_to(parked) > .3 and Vector2(m.player.x, m.player.z).distance_to(bike.c.pos) < .7, "rider did not follow moped")
	m.act(KEY_E); m.act(KEY_C)
	_check(bike.driving() and not m.photo.on, "dismounted or took a photo while moving")
	bike.c.speed = 0.0
	m.act(KEY_E)
	_check(not bike.driving() and not m.world.blocked(m.player.x, m.player.z), "could not dismount")
	_check(m.save_game() and JSON.parse_string(_on_disk()).moped.size() == 3, "missing moped position")
	bike.put(null)
	m.car.put(null)
	m.to_spawn()
	await process_frame
	# #40: the note holds where and how, in units, not table indices
	m.walker.stance = 1; m.photo.lens = 2; m.photo.sh = 14; m.photo.af = false; m.photo.focus = 12.0
	var r: Dictionary = m.capture_record()
	_check(r.area == "moheda" and r.x == m.player.x and r.stance == 1 and r.mm == 135.0 and r.s == 4.0 and r.focus_m == 12.0 and r.day == 186, "capture record %s" % r)
	m.walker.stance = 0; m.photo.lens = 1; m.photo.sh = 6; m.photo.af = true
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

	# a long exposure: camera settings, AF point and picture size hold until it ends; the world keeps going
	m.photo.auto = true
	await process_frame
	m.photo.auto = false
	m.photo.sh = PhotoCamera.SHUTTERS.find(1.0)
	var before := {lens = m.photo.lens, ap = m.photo.ap, iso = m.photo.iso, sh = m.photo.sh, body = m.photo.body, afp = m.photo.afp, auto = m.photo.auto, on = m.photo.on}
	var size: Vector2i = m.vp.size
	var rows: int = m.state.rows
	process_frame.connect(func() -> void: RenderingServer.frame_post_draw.emit())  # headless draws nothing, so the shutter's frames are faked
	m.camera.expose()  # not awaited: the keys come while it is open
	await process_frame
	_check(m.photo.busy, "shutter not open")
	for k in [KEY_O, KEY_Q, KEY_E, KEY_Z, KEY_X, KEY_I, KEY_M, KEY_TAB, KEY_F, KEY_N, KEY_C, KEY_P]: m.act(k)
	_tap(_at(0))
	m.resize()  # as the window changing under the shutter
	var during := {lens = m.photo.lens, ap = m.photo.ap, iso = m.photo.iso, sh = m.photo.sh, body = m.photo.body, afp = m.photo.afp, auto = m.photo.auto, on = m.photo.on}
	_check(during == before, "settings changed under an open shutter: %s -> %s" % [before, during])
	_check(m.vp.size == size and m.state.rows == rows, "picture size changed under an open shutter")
	var hour: float = m.state.hour
	m.free_mode = true
	m.act(KEY_T)  # the world is not frozen
	_check(m.state.hour != hour, "the clock key was blocked")
	m.state.hour = hour
	await _idle()
	_check(not m.photo.busy and m.camera.hand_drift() == Vector3.ZERO, "camera still busy after the exposure")
	m.act(KEY_I)
	_check(m.photo.iso != before.iso, "keys still blocked after the exposure")

	# the arrow keys take small steps with the camera up, and + lightens the automatic's picture
	var steps := []
	for key: Key in [KEY_UP, KEY_W]:
		m.walker.vel = Vector2.ZERO
		_hold(key, true)
		for i in 20: await process_frame
		steps.append(m.walker.vel.length())
		_hold(key, false)
	_check(steps[0] < .3 and steps[1] > steps[0] * 2.0, "fine steps: %s" % [steps])
	m.photo.auto = true
	m.act(KEY_PLUS); m.act(KEY_PLUS); m.act(KEY_MINUS)
	_check(m.photo.comp == 1, "compensation: %d" % m.photo.comp)
	m.photo.auto = false
	m.act(KEY_PLUS)
	_check(m.photo.comp == 1, "manual exposure took the compensation")
	m.photo.comp = 0

	# the tripod: the feet stay while the head turns, and with the shutter open nothing of the camera moves; it comes up with the camera
	m.walker.vel = Vector2(2, 0)
	m.act(KEY_P)
	_check(m.photo.tripod and m.state.rows == rows, "P in photo mode is the tripod, not the picture's size")
	var stood := Vector3(m.player.x, m.player.z, m.player.yaw)
	m.touch.mz = -1.0  # walks on
	for i in 5: await process_frame
	_check(Vector2(m.player.x, m.player.z) == Vector2(stood.x, stood.y) and m.walker.vel == Vector2.ZERO, "walked off with the tripod")
	m.look_by(Vector2(.1, .1))
	_check(not is_equal_approx(m.player.yaw, stood.z), "the head does not turn")
	m.photo.sh = PhotoCamera.SHUTTERS.find(1.0)
	m.camera.expose()
	for i in 3: await process_frame
	var pose: Transform3D = m.cam.global_transform
	m.look_by(Vector2(.1, .1)); m.act(KEY_CTRL); m.act(KEY_P)
	for i in 20: await process_frame
	_check(m.photo.busy and m.photo.tripod and m.camera.hand_drift() == Vector3.ZERO and m.cam.global_transform == pose, "the camera moved during the exposure")
	await _idle()
	m.touch.mz = 0.0
	m.act(KEY_C); m.act(KEY_C)
	_check(m.photo.on and not m.photo.tripod, "the tripod stayed when the camera was lowered")

	# light trails: a lamp's stroke goes from where it was to where it is; one behind you, or a frame not in the picture, draws nothing
	var ahead := func(right: float, far: float) -> Vector3: return m.cam.global_transform * Vector3(right, 0, -far)
	var tm: ShaderMaterial = m.film.trail_rect.material
	m.camera.was = {}
	m.camera.burning = .5
	m.camera.streak(m.cam, {a = ahead.call(-1.0, 10.0), b = ahead.call(0.0, -5.0)})
	_check(tm.get_shader_parameter("count") == 1 and m.camera.burning == 0.0, "a lamp ahead and one behind: %s strokes" % tm.get_shader_parameter("count"))
	var first: Vector4 = tm.get_shader_parameter("seg")[0]
	var slow: float = tm.get_shader_parameter("lamp")[0].y
	m.camera.streak(m.cam, {a = ahead.call(9.0, 10.0)})
	_check(tm.get_shader_parameter("seg")[0] == first, "drew on a frame that is not in the picture")
	m.camera.burning = .5
	m.camera.streak(m.cam, {a = ahead.call(1.0, 10.0)})
	var stroke: Vector4 = tm.get_shader_parameter("seg")[0]
	_check(Vector2(stroke.x, stroke.y).is_equal_approx(Vector2(first.z, first.w)) and stroke.z > stroke.x and tm.get_shader_parameter("lamp")[0].y < slow, "stroke %s after %s" % [stroke, first])

	# leaving the walk or changing place with the shutter open: no picture, the camera is free, a new picture can start
	m.photo.sh = PhotoCamera.SHUTTERS.find(4.0)
	var shots_before: int = m.shots
	m.shoot()
	await process_frame
	m.camera.cancel()
	for i in 3: await process_frame
	_check(not m.photo.busy and m.shots == shots_before, "cancelled exposure: busy %s, shots %d" % [m.photo.busy, m.shots])
	var res := ["pending"]
	var run := func() -> void: res[0] = await m.camera.expose()
	run.call()
	await process_frame
	_check(m.photo.busy, "no new exposure after a cancel")
	m.camera.cancel()
	for i in 20:
		if typeof(res[0]) != TYPE_STRING: break
		await process_frame  # the coroutine notices the cancel at its next frame
	_check(res[0] == null, "a cancelled exposure returned a picture")

	# #41: back to a photo's spot. Same place with its aim and camera; a spot now inside a house moves aside; bad or unreachable notes change nothing
	var w0 = m.world
	var sp := Vector2(w0.spawn.x, w0.spawn.y)
	m.photo.on = false; m.photo.eye = 0.0; m.walker.stance = 0
	await m.revisit({v = 1, area = "moheda", x = sp.x + 3.0, z = sp.y - 2.0, yaw = 1.25, pitch = -.2, stance = 2, lens = "135 mm f/2.8", body = "MF-7 · manuell fokus, prismaskärm", af = false, focus_m = 9.0}, true)
	_check(m.world == w0 and m.player.x == sp.x + 3.0 and m.player.yaw == 1.25 and m.player.pitch == -.2 and m.walker.stance == 2 and m.photo.lens == 2 and m.photo.body == 1 and not m.photo.af and m.photo.focus == 9.0 and m.photo.on and m.playing, "compose did not restore the shot")
	var inside := Vector2.INF  # a point in a house near the spawn
	for i in 4000:
		var c := sp + Vector2(i % 80 - 40, i / 80 - 25) * 4.0
		if w0.blocked(c.x, c.y): inside = c; break
	_check(inside.is_finite(), "no house found near the spawn")
	await m.revisit({v = 1, area = "moheda", x = inside.x, z = inside.y, yaw = 0.0}, false)
	var at := Vector2(m.player.x, m.player.z)
	_check(not w0.blocked(at.x, at.y) and at.distance_to(inside) <= 5.0 and at != inside and m.note.contains("bredvid"), "blocked spot: at %s from %s, note %s" % [at, inside, m.note])
	_check(m.player.yaw == 1.25, "a plain return changed the aim")
	for bad in [{area = "nowhere", x = 0.0, z = 0.0}, {area = "moheda", x = "1", z = 0.0}, {area = "moheda", x = 1e7, z = 0.0}, {}]:
		await m.revisit(bad, false)
		_check(m.world == w0 and Vector2(m.player.x, m.player.z) == at, "bad note moved the walk: %s" % bad)
	# another place: Sälka's northern tile
	await m.revisit({v = 1, area = "salka", x = 20.0, z = -2400.0, yaw = 0.0}, false)
	_check(m.area == "salka" and m.world != w0 and m.world.inside(m.player.x, m.player.z) and Vector2(m.player.x, m.player.z).distance_to(Vector2(20, -2400)) <= 5.0 and m.playing, "Sälka north tile: %s at %s" % [m.area, Vector2(m.player.x, m.player.z)])

	await _saves()

	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)


func _hold(key: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
