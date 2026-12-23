# Photo bingo (bingo.gd) and its page: a photo sits in one square, lines, the file is kept, only photos from ordinary walks can be placed.
# Run: godot --headless --path game --script res://tests/test_bingo.gd
extends SceneTree

const B := preload("res://bingo.gd")
const MenuS := preload("res://menu.gd")

var fail := 0


func check(ok: bool, what: String) -> void:
	if not ok: fail += 1; print("FAIL ", what)


func buttons(m: Node) -> Array: return m.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.is_queued_for_deletion())


func _init() -> void:
	B.path = "user://test_bingo_%d.json" % Time.get_ticks_usec()
	check(B.card().is_empty() and B.full(B.card()).is_empty(), "empty at first")
	for id in ["bro", "tystnad"]: check(B.place(id, "user://photos/%s.png" % id), "placed")
	check(B.full(B.card()).is_empty() and B.place("spar", "c.png") and B.full(B.card()) == [[0, 4, 8]], "a slanting line")
	check(B.place("hus", "user://photos/tystnad.png") and not B.card().has("tystnad") and B.card().hus == "tystnad.png" and B.full(B.card()).is_empty(), "moved: one square at a time")
	check(B.place("bro", "ny.png") and B.card().bro == "ny.png" and B.card().size() == 3, "changed")
	for s in B.SUBJECTS: B.place(s[0], s[0] + ".png")
	check(B.full(B.card()).size() == B.LINES.size(), "the whole card")

	var m = MenuS.new()
	root.add_child(m)
	await process_frame
	DirAccess.remove_absolute(B.path)
	m.show_bingo("user://photos/a.png")
	var b: Array = buttons(m)
	check(b.size() == 10 and m.screen == "bingo", "nine squares and a way back: %d" % b.size())
	b[4].pressed.emit()
	check(B.card() == {tystnad = "a.png"}, "placed by pressing its square")
	m.show_bingo()
	buttons(m)[0].pressed.emit()
	check(B.card() == {tystnad = "a.png"}, "looking at the card changes nothing")

	for bad in ["{", "[]", '{"v": 2, "card": {}}', '{"v": 1}']:  # damaged or from a newer version: left alone
		FileAccess.open(B.path, FileAccess.WRITE).store_string(bad)
		check(B.card().has("err") and not B.place("bro", "x.png") and FileAccess.get_file_as_string(B.path) == bad, "left alone: " + bad)
		m.show_bingo("x.png")
	DirAccess.remove_absolute(B.path)
	m.queue_free()
	await process_frame
	print("PASS bingo" if not fail else "FAIL bingo")
	quit(fail)
