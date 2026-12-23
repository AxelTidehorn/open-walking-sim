# Trails and their badges (trails.gd): the marks lie on the map's trail, only walking all of it gives the badge, and the file is kept.
# That free mode does not count is tested in test_journeys.gd. Run: godot --headless --path game --script res://tests/test_trails.gd
extends SceneTree

const T := preload("res://trails.gd")
const ID := "kungsleden_salka"

var fail := 0


func check(ok: bool, what: String) -> void:
	if not ok: fail += 1; print("FAIL ", what)


func _init() -> void:
	T.path = "user://test_trails_%d.json" % Time.get_ticks_usec()
	var M := T.marks(ID)
	print("%d marks, %s km" % [M.size(), T.km(M.size())])
	var ways := []  # the way as the world is built from
	for f in ["salka", "salka_0_-1"]:
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % f))
		for e in d.r: if "Kungsleden" in e: ways.append(WorldGenerator.pts(e[1]) if d.area.origin[1] == 0 else Map._moved(WorldGenerator.pts(e[1]), Vector2(d.area.origin[0], d.area.origin[1])))
	var worst := 0.0
	for k in M.size():
		if k: check(M[k].distance_to(M[k - 1]) <= T.STEP + .01, "mark %d is too far on" % k)
		var near := INF
		for w: PackedVector2Array in ways: for i in w.size() - 1: near = minf(near, M[k].distance_to(Geometry2D.get_closest_point_to_segment(M[k], w[i], w[i + 1])))
		worst = maxf(worst, near)
	check(worst < 5.0, "a mark lies %.1f m off the trail" % worst)

	var note := {area = "salka", day = 220, hour = 14.5, weather = "Klart"}
	check(T.walk("salka", M[0] + Vector2(40, 0), note) == "" and T.walk("moheda", M[0], note) == "" and T.book().is_empty(), "beside the trail, or elsewhere: nothing")
	for k in [0, M.size() - 1]: T.walk("salka", M[k], note)
	check(T.path_walked("salka").size() < 8 and T.path_walked("moheda").is_empty(), "on the map: only the ends")
	check(T.walked(T.book(), ID).size() < 6 and not T.book()[ID].has("done"), "both ends only: no badge")
	var got := []
	for k in range(M.size() - 1, -1, -1):  # southwards end first, 8 m to the side
		if k % 40 == 20: continue  # a few cut corners
		var id := T.walk("salka", M[k] + Vector2(8, 0), note)
		if id: got.append(id)
	check(got == [ID] and T.book()[ID].done.day == 220.0, "all of it, the other way: one badge")
	for k in M.size(): check(T.walk("salka", M[k], {day = 1}) == "", "never again")
	check(T.book()[ID].done.day == 220.0, "the first time stays")
	check(T.path_walked("salka").size() == (M.size() - 1) * 2, "on the map: a finished trail is whole")

	FileAccess.open(T.path, FileAccess.WRITE).store_string('{"v": 1, "trails": {"%s": {"walked": [3, 3, -1, 99999, "x"]}}}' % ID)
	check(T.walked(T.book(), ID) == [3], "only marks the trail has")
	for bad in ["{", "[]", '{"v": 2, "trails": {}}', '{"v": 1}']:  # damaged or from a newer version: left alone
		FileAccess.open(T.path, FileAccess.WRITE).store_string(bad)
		check(T.walk("salka", M[0], note) == "" and T.book().has("err") and FileAccess.get_file_as_string(T.path) == bad, "left alone: " + bad)
	DirAccess.remove_absolute(T.path)
	print("PASS trails" if not fail else "FAIL trails")
	quit(fail)
