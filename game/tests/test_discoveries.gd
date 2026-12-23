# Discoveries and the field journal (discoveries.gd), without a renderer: when things are out, what counts as in the picture, and the
# journal file. Whether something hides them needs a rendered picture (README, --shoot --look) and is not covered here.
# Run: godot --headless --path game --script res://tests/test_discoveries.gd
extends SceneTree

const D := preload("res://discoveries.gd")
const Journeys := preload("res://journeys.gd")
const MenuS := preload("res://menu.gd")

var fail := 0


func check(ok: bool, what: String) -> void:
	if not ok: fail += 1; print("FAIL ", what)


func _init() -> void:
	check(D.finches_out(20, 9.5, 2.0, 0.0), "bullfinch on a calm January morning")
	check(not D.finches_out(200, 9.5, 2.0, 0.0), "no bullfinch in July")
	check(not D.finches_out(20, 9.5, 9.0, 0.0) and not D.finches_out(20, 9.5, 2.0, .8), "none in wind or snowfall")
	check(not D.finches_out(20, 3.0, 2.0, 0.0), "none at night")
	check(D.finches_out(21, 13.0, 2.0, 0.0) and not D.finches_out(20, 13.0, 2.0, 0.0), "afternoons now and then")
	check(D.vintage_out(186, 13.0, 0.0, 0.0) and not D.vintage_out(186, 13.0, .5, 0.0) and not D.vintage_out(186, 13.0, 0.0, .6) and not D.vintage_out(20, 13.0, 0.0, 0.0) and not D.vintage_out(186, 22.0, 0.0, 0.0), "vintage car in dry summer days only")

	var view := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(100, 2, 50))  # looks along -x
	var fov := rad_to_deg(2.0 * atan(12.0 / 50.0))
	check(is_equal_approx(D.size_in(view, fov, 1.5, Vector3(90, 2, 50), .24), .1), "size in the picture")
	check(D.size_in(view, fov, 1.5, Vector3(110, 2, 50), .24) == 0.0, "behind the camera")
	check(D.size_in(view, fov, 1.5, Vector3(90, 5, 50), .24) == 0.0, "above the picture")
	check(D.size_in(view, fov, 1.5, Vector3(90, 2, 53), .24) > 0.0 and D.size_in(view, fov, 1.5, Vector3(90, 2, 54), .24) == 0.0, "to the side: 3:2 is wider than high")

	D.path = "user://test_journal_%d.json" % Time.get_ticks_usec()
	var rec := {v = 1, walk = "a", free = false, area = "moheda", day = 20, hour = 9.5, weather = "Halvklart"}
	check(D.journal().is_empty(), "empty at first")
	check(D.enter("domherre", rec, "user://photos/a.png") and not D.enter("domherre", rec, "user://photos/b.png"), "entered once")
	check(D.enter("veteranbil", rec, "user://photos/c.png") and D.journal().size() == 2 and D.journal().domherre.photo == "a.png", "both kept, the first picture stays")
	print(MenuS.found_text(D.journal().domherre))
	check(MenuS.found_text(D.journal().domherre) == "Moheda · 20 januari 09:30 · Halvklart", "its line")
	for bad in ["{", "[]", '{"v": 2, "found": {}}', '{"v": 1}']:  # damaged or from a newer version: left alone
		FileAccess.open(D.path, FileAccess.WRITE).store_string(bad)
		check(D.journal().has("err") and not D.enter("domherre", rec, "x.png") and FileAccess.get_file_as_string(D.path) == bad, "left alone: " + bad)
	DirAccess.remove_absolute(D.path)

	print("PASS discoveries" if not fail else "FAIL discoveries")
	quit(fail)
