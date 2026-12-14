extends SceneTree
# photo saving (#34): shots in the same second never overwrite each other, the gallery order holds, a failed save says so and leaves nothing.
# the photo's note (#40): round trip, caption, bad notes ignored, a failed note leaves the photo, deleting a photo takes its note.
# Run: godot --headless --path game --script res://tests/test_photos.gd

const MenuS = preload("res://menu.gd")

func _img(c: Color) -> Image:
	var i := Image.create(6, 4, false, Image.FORMAT_RGB8)
	i.fill(c)
	return i

func _init() -> void:
	var fail := 0
	var dir := "user://test_photos_%d" % Time.get_ticks_usec()
	var paths := []
	var hashes := []
	for c in [Color.RED, Color.GREEN, Color.BLUE]:
		var p := MenuS.save_photo(_img(c), dir, "2026-12-14T12-00-00")
		paths.append(p)
		hashes.append(FileAccess.get_sha256(p))
	print(paths.map(func(p: String) -> String: return p.get_file()))
	if paths.has("") or paths[0] == paths[1] or paths[1] == paths[2] or paths[0] == paths[2]: print("FAIL not three unique paths"); fail += 1
	var later := MenuS.save_photo(_img(Color.WHITE), dir, "2026-12-14T12-00-00")  # as after a restart: the names on disk decide
	if later == "" or paths.has(later): print("FAIL fourth shot reused a name"); fail += 1
	paths.append(later)
	for i in 3:
		if FileAccess.get_sha256(paths[i]) != hashes[i]: print("FAIL photo %d changed" % i); fail += 1
	var listed := Array(DirAccess.get_files_at(dir))
	listed.sort()
	listed.reverse()  # as Menu._list(): newest first
	var want := paths.map(func(p: String) -> String: return p.get_file())
	want.reverse()
	if listed != want: print("FAIL gallery order ", listed); fail += 1
	if Image.load_from_file(paths[1]).get_pixel(0, 0) != Color.GREEN: print("FAIL content"); fail += 1

	var blocked := dir + "/blocked"  # a file where the directory should be
	FileAccess.open(blocked, FileAccess.WRITE).store_string("x")
	if MenuS.save_photo(_img(Color.RED), blocked, "2026-12-14T12-00-00") != "": print("FAIL save into a file reported success"); fail += 1
	for f in DirAccess.get_files_at(dir): if f.ends_with(".part"): print("FAIL leftover ", f); fail += 1


	# #40: the note beside a photo
	var rec := {v = 1, area = "moheda", x = 12.5, z = -3.0, yaw = .5, pitch = 0.0, stance = 1, season = 0, day = 186, hour = 22.75, lens = "50 mm f/1.8", mm = 50.0,
		f = 2.8, s = 1 / 60.0, iso = 200, af = false, focus_m = 7.5}
	var png: String = paths[0]
	var before := FileAccess.get_sha256(png)
	if not MenuS.save_record(png, rec): print("FAIL note not saved"); fail += 1
	var back := MenuS.read_record(png)
	if back.get("area") != "moheda" or back.get("x") != 12.5 or back.get("stance") != 1.0: print("FAIL round trip ", back); fail += 1
	var cap := MenuS.caption(back)
	print(cap)
	if cap != "Moheda · 5 juli 22:45 · 50 mm f/1.8 · f/2.8 · 1/60 s · ISO 200 · fokus 7.5 m": print("FAIL caption"); fail += 1
	if MenuS.caption({v = 1, s = 4.0, hour = "x", day = 400, f = NAN}) != "4 s": print("FAIL bad fields in caption: ", MenuS.caption({v = 1, s = 4.0, hour = "x", day = 400})); fail += 1
	var note: String = png.get_basename() + ".json"
	for bad in ["{", "[1]", '{"v": 2, "area": "moheda"}', '{"area": "moheda"}', "x".repeat(70000)]:  # corrupt, not a dict, future, legacy, huge
		FileAccess.open(note, FileAccess.WRITE).store_string(bad)
		if not MenuS.read_record(png).is_empty(): print("FAIL accepted ", bad.left(20)); fail += 1
	DirAccess.remove_absolute(note)
	if not MenuS.read_record(png).is_empty(): print("FAIL missing note"); fail += 1
	if MenuS.save_record(blocked + "/x.png", rec): print("FAIL note into a file reported success"); fail += 1
	MenuS.save_record(png, rec)
	var m := MenuS.new()
	root.add_child(m)
	await process_frame  # in the tree: the menu sizes itself to the viewport
	m.files = PackedStringArray([png])
	m.show_viewer(0)
	if not m.status.text.contains("Moheda · 5 juli"): print("FAIL viewer caption: ", m.status.text); fail += 1
	if FileAccess.get_sha256(png) != before: print("FAIL viewing changed the photo"); fail += 1
	var del: Button = m.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Ta bort")[0]
	del.pressed.emit()
	if not FileAccess.file_exists(note): print("FAIL note deleted before the photo was"); fail += 1
	del.pressed.emit()
	if FileAccess.file_exists(png) or FileAccess.file_exists(note): print("FAIL photo or note left after delete"); fail += 1
	m.free()

	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)
