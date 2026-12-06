# Headless self-check of the world generator: godot --headless --path game -s tests/test_generator.gd
# The generator ports experiment 04's rules and random sequence, so its counts should match 04's scene as exported for 08.
extends SceneTree


func _init() -> void:
	var t := Time.get_ticks_msec()
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json"))
	var W: Dictionary = WorldGenerator.new().build(D)
	var ms := Time.get_ticks_msec() - t
	var tris := 0
	for m in W.meshes: tris += m.verts.size() / 3
	var inst := 0
	for g in W.inst: inst += g.xforms.size()
	print("generated in %d ms: %d meshes, %d triangles, %d instance groups, %d instances, %d lamps, %d tail lamps, %d solids, %d cars" % [
		ms, W.meshes.size(), tris, W.inst.size(), inst, W.lamps.size(), W.tails.size(), W.solids.size(), W.obstacles.size()])
	print("spawn ", W.spawn)
	var ok := true
	ok = _check("lamps as in 04", W.lamps.size(), 713) and ok
	ok = _check("tail lamps (the showcase sedan)", W.tails.size(), 2) and ok
	ok = _check("building footprints", W.solids.size(), 559) and ok
	ok = _check("parked cars", W.obstacles.size(), 123) and ok
	assert(W.meshes.size() > 5 and inst > 1000, "world looks empty")
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(what: String, got: int, want: int) -> bool:
	print(("ok   " if got == want else "DIFF ") + what + ": " + str(got) + (" (want %d)" % want if got != want else ""))
	return got == want
