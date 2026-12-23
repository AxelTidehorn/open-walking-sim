extends SceneTree
# #79: walks kept as journeys. Two of them come back each at its own place, date, clock and weather; a discarded one leaves its photos; old, damaged,
# newer and homeless files are told apart and left alone; nothing is ever lost or doubled on the way. Run with game/tests/run_all.sh.

const Trails := preload("res://trails.gd")
const J = preload("res://journeys.gd")
const MenuS = preload("res://menu.gd")
var m
var fail := 0


func _check(ok: bool, what: String) -> void:
	if not ok: print("FAIL ", what); fail += 1


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func _wipe() -> void:
	DirAccess.make_dir_recursive_absolute(J.dir)
	for f in DirAccess.get_files_at(J.dir): DirAccess.remove_absolute(J.dir + "/" + f)
	for f in [J.session, J.session + ".part"]: DirAccess.remove_absolute(f)


func _press(label: String) -> void:
	for b: Button in m.menu.find_children("*", "Button", true, false):
		if b.text == label: b.pressed.emit(); return
	_check(false, "no button %s on %s" % [label, m.menu.screen])


func _walk(a: String, season: int, hour: float, free := false) -> void:
	m.menu.new_walk.emit(a, season, hour, free)
	for i in 6000:
		if m.playing: return
		await process_frame
	_check(false, "the walk in %s never began" % a)


func _files() -> void:
	_wipe()
	# before build 22: no version, no id. Kept as it is, under a name of its own, never rewritten by that
	var old := '{"area":"vrigstad","player":{"x":1,"z":2,"yaw":0,"pitch":0},"state":{"season":2,"hour":9.5},"photo":{}}'
	_put(J.session, old)
	_check(J.read(J.session).err == "" and J.latest() == J.session, "an old save is refused")
	_check(J.make_way() and not FileAccess.file_exists(J.session), "an old save blocks a new walk")
	_check(J.list().size() == 1 and FileAccess.get_file_as_string(J.list()[0]) == old and J.latest() == J.list()[0], "an old save was lost or changed: %s" % J.list())
	_check(MenuS.journey_text(J.read(J.list()[0])).begins_with("Vrigstad · 1 oktober 09:30"), "journey text: %s" % MenuS.journey_text(J.read(J.list()[0])))
	_check(J.make_way() and J.list().size() == 1, "making way with no session did something")
	# what cannot be walked says why, and moves aside unharmed too
	for c in [["{", J.UNREADABLE], ["[1]", J.UNREADABLE], ['{"v":"x"}', J.UNREADABLE], ['{"area":5}', J.UNREADABLE], ['{"v":3,"area":"moheda"}', J.NEWER], ['{"v":2,"area":"atlantis"}', J.NO_PLACE], [" ".repeat(70000), J.UNREADABLE]]:
		_wipe()
		_put(J.session, c[0])
		_check(J.read(J.session).err == c[1], "%s: %s" % [c[0].left(30), J.read(J.session).err])
		_check(J.make_way() and J.list().size() == 1 and FileAccess.get_file_as_string(J.list()[0]) == c[0], "%s was lost on the way" % c[0].left(30))
	# an id is a file name inside the directory or it is not used; one already taken never replaces the journey there
	_wipe()
	_put(J.session, '{"v":2,"id":"../../x","area":"moheda"}')
	_check(J.keep().get_base_dir() == J.dir, "an id left the directory")
	_put(J.dir + "/a.json", "first")
	_put(J.session, '{"v":2,"id":"a","area":"moheda"}')
	J.keep()
	_check(FileAccess.get_file_as_string(J.dir + "/a.json") == "first" and J.list().size() == 3, "a journey was written over")
	# free mode is never a journey: its place is simply taken
	_wipe()
	_put(J.session, '{"v":2,"free":true,"area":"moheda"}')
	_check(J.make_way() and J.list().is_empty(), "a free walk became a journey")
	_check(J.counts({walk = "a", free = false}) and not J.counts({walk = "a", free = true}) and not J.counts({}) and not J.counts({walk = "", free = false}), "which photos count")
	_check(J.new_id() != J.new_id() and J.new_id().is_valid_filename(), "ids")


func _init() -> void:
	J.session = "user://test_journeys_save.json"
	J.dir = "user://test_journeys"
	Trails.path = "user://test_journeys_trails.json"
	DirAccess.remove_absolute(Trails.path)
	_files()
	_wipe()
	var sv := SubViewport.new()
	sv.size = Vector2i(1600, 900)
	root.add_child(sv)
	m = load("res://main.gd").new()
	sv.add_child(m)
	for i in 3: await process_frame

	# a journey in Vrigstad on an autumn morning
	await _walk("vrigstad", 2, 8.0)
	_check(m.state.season == 2 and absf(m.state.hour - 8.0) < .1 and not m.free_mode, "not the moment chosen: %s" % m.state)
	m.act(KEY_T); m.act(KEY_Y); m.act(KEY_U)
	_check(m.state.season == 2 and absf(m.state.hour - 8.0) < .1 and absf(m.state.cover - .3) < .05 and "fritt" in m.note, "time, season or weather jumped in a journey")
	m.player.yaw = .7
	m.player.x += .5
	m.state.cover = .9; m.state.precip = .8; m.state.moist = .6
	m.sky.settle({target = .95, spell = .8, precip_to = .8, wx = -9.0})
	var a := {id = m.walk_id, x = m.player.x, z = m.player.z}
	m.act(KEY_ESCAPE)
	m.menu.to_start.emit()
	_check(m.menu.screen == "end" and m.playing, "not asked whether to keep the walk")
	DirAccess.make_dir_absolute(J.session + ".part")  # an interrupted write: still walking, nothing kept
	_press("Behåll som resa")
	_check(m.playing and m.menu.screen == "end" and "Kunde inte" in m.menu.status.text and J.list().is_empty(), "left a walk that was not saved")
	DirAccess.remove_absolute(J.session + ".part")
	_press("Behåll som resa")
	var pa: String = J.dir + "/" + a.id + ".json"
	_check(m.menu.screen == "start" and not m.playing and J.list() == PackedStringArray([pa]) and not FileAccess.file_exists(J.session), "not kept: %s" % J.list())

	# another on the fjäll in winter: a fresh sky, not Vrigstad's rain
	await _walk("salka", 5, 12.0)
	_check(m.state.precip < .05 and m.state.moist < .05 and m.sky.spell == 0.0 and m.sky.wind.x > 0.0 and m.walk_id != a.id, "the new walk took over the old one's weather")
	for i in 16: await process_frame
	var trod := FileAccess.get_file_as_string(Trails.path)
	_check(Trails.walked(Trails.book(), "kungsleden_salka").size() in [1, 2], "the start is on Kungsleden: " + trod)
	m.player.z += .5
	var b := {id = m.walk_id, x = m.player.x, z = m.player.z}
	m.act(KEY_ESCAPE)
	_press("Vila")
	var first: Button = m.menu.find_children("*", "Button", true, false)[0]
	_check(m.menu.screen == "rest" and "20 januari" in first.text and first.text.begins_with("Blå timmen"), "the soonest rest is not first: %s" % first.text)
	m.menu.rest.emit(11.0)
	_check(not m.save_game() and m.menu.screen == "resting", "saved halfway through a rest")
	await create_timer(1.5).timeout
	_check(m.playing and not m.menu.visible and m.state.day == 21 and absf(m.state.hour - 11.0) < .1 and m.player.z == b.z, "rest to the next day: %s" % m.state)
	m.menu.to_start.emit()
	_press("Behåll som resa")
	_check("21 januari 11:0" in MenuS.journey_text(J.read(J.dir + "/" + b.id + ".json")), "the journey's date: %s" % MenuS.journey_text(J.read(J.dir + "/" + b.id + ".json")))
	_check(J.list().size() == 2, "two journeys expected: %s" % J.list())

	# a third is thrown away: its photo stays, the journeys too
	await _walk("salka", 0, 12.0)
	var rec: Dictionary = m.capture_record()
	_check(J.counts(rec) and rec.walk == m.walk_id, "a session's photo does not count")
	var png := MenuS.save_photo(Image.create(4, 4, false, Image.FORMAT_RGB8), "user://test_journeys_photos", "2026-12-23T12-00-00")
	_check(png != "" and MenuS.save_record(png, rec) and m.save_game(), "photo or session not saved")
	m.menu.to_start.emit()
	_press("Släng promenaden")
	_check(m.playing and FileAccess.file_exists(J.session), "thrown away at the first press")
	_press("Säker?")
	_check(m.menu.screen == "start" and not m.playing and not FileAccess.file_exists(J.session) and J.list().size() == 2, "discarding: %s" % J.list())
	m.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not FileAccess.file_exists(J.session), "a discarded walk came back")
	_check(FileAccess.file_exists(png) and J.counts(MenuS.read_record(png)), "the photo went with the walk")
	for f in [png, png.get_basename() + ".json"]: DirAccess.remove_absolute(f)

	# after a restart: the list, and each journey at its own place and moment
	var kept := FileAccess.get_file_as_string(J.dir + "/" + b.id + ".json")
	m.queue_free()
	await process_frame
	m = load("res://main.gd").new()
	sv.add_child(m)
	for i in 3: await process_frame
	_check(m.menu.has_save and m.save_path in J.list(), "nothing to continue after a restart")
	m.menu.show_journeys()
	_check(m.menu.find_children("*", "Button", true, false).size() == 5, "the list is not two journeys and a way back")
	m.menu.open_journey.emit(pa)
	for i in 6000:
		if m.playing: break
		await process_frame
	_check(m.area == "vrigstad" and m.walk_id == a.id and Vector2(m.player.x, m.player.z).distance_to(Vector2(a.x, a.z)) < .01 and is_equal_approx(m.player.yaw, .7), "Vrigstad: elsewhere")
	_check(m.state.season == 2 and absf(m.state.hour - 8.0) < .2 and m.state.cover > .85 and m.state.precip > .75 and m.sky.wind.x < -8.0 and is_equal_approx(m.sky.target, .95), "Vrigstad: another sky %s" % m.state)
	for i in 3: _check(m.save_game(), "save %d" % i)

	# to a photo from another place: the journey stays where it is, the visit is a free walk
	await m.revisit({v = 1, area = "salka", x = b.x, z = b.z}, false)
	_check(m.area == "salka" and m.free_mode and m.save_path == J.session and m.walk_id != a.id and not J.counts(m.capture_record()), "the visit is not a free walk")
	m.player.x = 45.0; m.player.z = 135.0  # on Kungsleden, but in free mode
	for i in 16: await process_frame
	_check(Trails.walked(Trails.book(), "kungsleden_salka").size() in [1, 2], "a free walk counted")
	DirAccess.remove_absolute(Trails.path)
	_check(m.save_game() and J.read(pa).area == "vrigstad" and J.list().size() == 2, "the visit moved the journey, or doubled it")
	m.act(KEY_Y)
	_check(m.state.season == 3, "free mode cannot change season")
	m.menu.to_start.emit()
	_check(m.menu.screen == "start" and FileAccess.file_exists(J.session), "a free walk was asked about or lost")

	var pb: String = J.dir + "/" + b.id + ".json"
	_check(FileAccess.get_file_as_string(pb) == kept, "the other journey changed")
	m.menu.open_journey.emit(pb)
	for i in 6000:
		if m.playing: break
		await process_frame
	_check(m.area == "salka" and not m.free_mode and m.state.season == 5 and m.state.day == 21 and absf(m.state.hour - 11.0) < .2 and Vector2(m.player.x, m.player.z).distance_to(Vector2(b.x, b.z)) < .01, "Sälka: elsewhere or another moment")
	m.menu.to_start.emit()
	_check(m.menu.screen == "start" and m.save_path == pb and J.list().size() == 2, "a journey left is asked about or doubled")

	# a journey to a place this version does not have: refused, untouched, the other still there
	_put(J.dir + "/gone.json", '{"v":2,"area":"atlantis"}')
	var w = m.world
	m.menu.open_journey.emit(J.dir + "/gone.json")
	await process_frame
	_check(not m.playing and m.world == w and m.menu.screen == "start" and m.menu.status.text == J.NO_PLACE and J.list().size() == 3, "a homeless journey")
	_wipe()
	print("journeys: %s" % ("PASS" if fail == 0 else "%d failures" % fail))
	quit(1 if fail else 0)
