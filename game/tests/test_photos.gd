extends SceneTree
# photo saving (#34): shots in the same second never overwrite each other, the gallery order holds, a failed save says so and leaves nothing.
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

	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)
	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)
