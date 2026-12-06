# Headless self-check of the world generator: godot --headless --path game -s tests/test_generator.gd
# Counts pin the world built from data/moheda.json (rebuild the data with tools/build_world.py, then update them on purpose).
extends SceneTree


func _init() -> void:
	var t := Time.get_ticks_msec()
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json"))
	var G := WorldGenerator.new()
	var W: Dictionary = G.build(D)
	var ms := Time.get_ticks_msec() - t
	var tris := 0
	for m in W.meshes: tris += m.verts.size() / 3
	var inst := 0
	for g in W.inst: inst += g.xforms.size()
	print("generated in %d ms: %d meshes, %d triangles, %d instance groups, %d instances, %d lamps, %d tail lamps, %d solids, %d cars" % [
		ms, W.meshes.size(), tris, W.inst.size(), inst, W.lamps.size(), W.tails.size(), W.solids.size(), W.obstacles.size()])
	print("spawn ", W.spawn)
	var ok := true
	ok = _check("street lamps", W.lamps.size(), 659) and ok
	ok = _check("tail lamps (the showcase sedan)", W.tails.size(), 2) and ok
	ok = _check("building footprints", W.solids.size(), 916) and ok
	ok = _check("parked cars", W.obstacles.size(), 134) and ok
	# terrain: the ground mesh and height() must agree, or roads and objects float or sink
	var worst := 0.0
	for m in W.meshes:
		if m.cls != WorldGenerator.GRASS: continue
		for i in range(0, m.verts.size(), 97): worst = maxf(worst, absf(m.verts[i].y - G.height(m.verts[i].x, m.verts[i].z)))
	var mid := Vector3(13.3, 0, -7.7)  # inside a ground triangle: height() is the plane through its three corners
	var s: float = G.hg.step
	var x0: float = G.hg.x0
	var gx := floorf((mid.x - x0) / s) * s + x0
	var gz := floorf((mid.z - x0) / s) * s + x0
	var fx := (mid.x - gx) / s
	var fz := (mid.z - gz) / s
	var c00 := G.height(gx, gz)
	var want: float = c00 + fx * (G.height(gx + s, gz) - c00) + fz * (G.height(gx + s, gz + s) - G.height(gx + s, gz)) if fx >= fz else c00 + fz * (G.height(gx, gz + s) - c00) + fx * (G.height(gx + s, gz + s) - G.height(gx, gz + s))
	worst = maxf(worst, absf(G.height(mid.x, mid.z) - want))
	ok = _check("ground mesh off height() (cm)", roundi(worst * 100), 0) and ok
	var relief: float = Array(G.hg.h).max()
	print("terrain relief %.1f m" % relief)
	assert(relief > 5, "terrain is flat: height data missing?")
	assert(W.meshes.size() > 5 and inst > 1000, "world looks empty")
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(what: String, got: int, want: int) -> bool:
	print(("ok   " if got == want else "DIFF ") + what + ": " + str(got) + (" (want %d)" % want if got != want else ""))
	return got == want
