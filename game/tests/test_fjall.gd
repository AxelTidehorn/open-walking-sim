# Headless self-check of the Sälka tile: godot --headless --path game -s tests/test_fjall.gd
# Counts pin the world built from data/salka.json (rebuild with tools/build_world.py salka, then update them on purpose).
extends SceneTree


func _init() -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/salka.json"))
	var t := Time.get_ticks_msec()
	var G := FjallGenerator.new()
	var W: Dictionary = G.build(D)
	var tris := 0
	for m in W.meshes: tris += m.verts.size() / 3
	var inst := 0
	for g in W.inst: inst += g.xforms.size()
	print("generated in %d ms: %d meshes, %d triangles, %d instances, %d huts, spawn %s" % [Time.get_ticks_msec() - t, W.meshes.size(), tris, inst, W.solids.size(), W.spawn])
	var ok := true
	ok = _check("huts", W.solids.size(), 8) and ok
	ok = _check("no lamps or parked cars", W.lamps.size() + W.obstacles.size(), 0) and ok
	ok = _check("spawn stands on Kungsleden, within 5 m of a path point (0 = yes)", 0 if _near_trail(D, Vector2(W.spawn.x, W.spawn.y)) < 5.0 else 1, 0) and ok
	# collision: the ways stay walkable, and the walk does not start inside something
	var sp0 := Vector2(W.spawn.x, W.spawn.y)
	print("walls: %d" % W.walls.size())
	ok = _check("spawn inside a wall (0 = no)", blocked_metres({walls = W.walls}, [[0, [[sp0.x, sp0.y], [sp0.x, sp0.y]]]]), 0) and ok
	ok = _check("metres of way centre line blocked by a wall", blocked_metres(W, D.r), 0) and ok
	var hut := Vector2.ZERO  # the STF hut: the sun there is the midnight sun at midsummer and a low noon sun at midwinter
	Atmosphere.lat = 67.9462
	Atmosphere.lon = 18.2820
	var mid := -90.0
	var noon := -90.0
	for k in 24 * 12:
		mid = maxf(mid, Atmosphere.sun_pos(186, k / 12.0).x) if k < 2 * 12 or k > 22 * 12 else mid
		noon = maxf(noon, Atmosphere.sun_pos(20, k / 12.0).x)
	ok = _check("sun just after midnight in early July is above the horizon (1 = yes)", 1 if mid > 0 else 0, 1) and ok
	ok = _check("midwinter (20 Jan) noon sun under 5 degrees (1 = yes)", 1 if noon < 5 and noon > -1 else 0, 1) and ok
	Atmosphere.lat = 57.00436
	Atmosphere.lon = 14.57281
	# the tile's ground mesh must agree with height(), or huts and cairns float
	var worst := 0.0
	for m in W.meshes:
		if m.cls != WorldGenerator.GRASS or m.verts.size() < 100000: continue
		for k in range(0, m.verts.size(), 3 * 53):
			var c: Vector3 = (m.verts[k] + m.verts[k + 1] + m.verts[k + 2]) / 3
			if absf(c.x) < 1190 and absf(c.z) < 1190: worst = maxf(worst, absf(c.y - G.height(c.x, c.z)))
	ok = _check("ground mesh off height() (cm)", roundi(worst * 100), 0) and ok
	var hi := -INF
	for h in G.terrain.h: hi = maxf(hi, h)
	print("tile relief %.1f m" % hi)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _near_trail(D: Dictionary, q: Vector2) -> float:
	var best := INF
	for e in D.r:
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1: best = minf(best, WorldGenerator.seg_dist(q, p[i], p[i + 1]))
	return best


func _check(name: String, got: Variant, want: Variant) -> bool:
	var good: bool = got == want
	print("%s  %s: %s%s" % ["ok  " if good else "FAIL", name, str(got), "" if good else " (want %s)" % str(want)])
	return good


# metres of way centre line (every way in the data, roads and paths) where the walker would stand inside a wall
static func blocked_metres(W: Dictionary, R: Array, body := .3) -> int:
	var grid := {}
	for w in W.walls:
		var r := Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2] + body)
		for cx in range(floori(r.position.x / 4), floori(r.end.x / 4) + 1):
			for cz in range(floori(r.position.y / 4), floori(r.end.y / 4) + 1):
				var c := Vector2i(cx, cz)
				if not grid.has(c): grid[c] = []
				grid[c].append(w)
	var n := 0
	for e in R:
		for i in e[1].size() - 1:
			var a := Vector2(e[1][i][0], e[1][i][1])
			var b := Vector2(e[1][i + 1][0], e[1][i + 1][1])
			for k in ceili(a.distance_to(b)) + 1:
				var q := a.lerp(b, k / maxf(a.distance_to(b), .01))
				for w in grid.get(Vector2i(floori(q.x / 4), floori(q.y / 4)), []):
					if q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[0], w[1])) < w[2] + body:
						n += 1
						break
	return n
