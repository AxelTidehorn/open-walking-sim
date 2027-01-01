extends SceneTree
# How even a town's laid ground is: the usual and the worst bump over 10 m on each kind of way and yard, and how steep it is across.
# godot --headless --path game --script res://tests/town_probe.gd -- jonkoping


func _initialize() -> void:
	await process_frame
	for place in OS.get_cmdline_user_args(): _town(place)
	quit()


func _town(place: String) -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place))
	Edits.lay(D, Edits.read(place))
	var g := WorldGenerator.new()
	var t0 := Time.get_ticks_msec()
	g.build(D)
	var T := g.terrain
	print("%s: built in %.1f s (%d ms of it the ground), %d shaped cells" % [place, (Time.get_ticks_msec() - t0) / 1000.0, g.timings.get("shape terrain", 0), T.fine.size()])
	var all := {}  # kind -> [bumps, cross falls, [bump, where]]
	for e: Array in g.roads:
		if e[3] in ["bridge", "tunnel"]: continue
		var p := WorldGenerator.pts(e[1])
		var hw: float = WorldGenerator.width(e) / 2 - .2
		for i in p.size() - 1:
			var d := p[i].direction_to(p[i + 1])
			var n := d.orthogonal() * hw
			for s in range(5, int(p[i].distance_to(p[i + 1])) - 5, 2):
				var q := p[i] + d * s
				if maxf(absf(q.x), absf(q.y)) > T.edge - 150.0 or T.under_at(q, 0.0).size(): continue
				var A: Array = all.get_or_add("%s %s" % [e[0], "paved" if g._paved(e) else e[2]], [[], [], []])
				var b := absf(T.height(q.x - d.x * 5, q.y - d.y * 5) + T.height(q.x + d.x * 5, q.y + d.y * 5) - 2 * T.height(q.x, q.y)) / 2
				A[0].append(b)
				A[1].append(absf(T.height(q.x + n.x, q.y + n.y) - T.height(q.x - n.x, q.y - n.y)) / hw / 2)
				A[2].append([b, q])
	for e: Array in D.areas:
		if e[0] != "parking" and not WorldGenerator.YARDS.has(e[0]): continue
		var p := WorldGenerator.pts(e[1])
		var r := Rect2(p[0], Vector2.ZERO)
		for q in p: r = r.expand(q)
		for x in range(int(r.position.x), int(r.end.x), 4):
			for z in range(int(r.position.y), int(r.end.y), 4):
				if maxf(absf(x), absf(z)) < T.edge - 150.0 and WorldGenerator.in_poly(Vector2(x, z), p): _bump(T, x, z, all.get_or_add("area " + e[0], [[], [], []]))
	for x in range(-1100, 1100, 7):
		for z in range(-1100, 1100, 7):
			if g.in_city(Vector2(x, z)) and not g.near_building(x, z, 6.0): _bump(T, x, z, all.get_or_add("city ground", [[], [], []]))
	for k: String in all:
		var A: Array = all[k]
		var n: int = A[0].size()
		if n < 20: continue
		A[2].sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for i in 2: A[i].sort()
		print("  %-22s %6d  bump cm: p50 %4.1f p95 %5.1f max %4.0f | across %%: p50 %4.1f p95 %5.1f | worst %s" % [k, n, A[0][n / 2] * 100, A[0][n * 95 / 100] * 100, A[0][-1] * 100, A[1][n / 2] * 100, A[1][n * 95 / 100] * 100, A[2].slice(0, 3).map(func(a: Array) -> Vector2: return a[1].round())])


func _bump(T: Terrain, x: float, z: float, A: Array) -> void:
	var h := T.height(x, z)
	var b := maxf(absf(T.height(x - 5, z) + T.height(x + 5, z) - 2 * h), absf(T.height(x, z - 5) + T.height(x, z + 5) - 2 * h)) / 2
	A[0].append(b)
	A[1].append(Vector2(T.height(x + 2, z) - T.height(x - 2, z), T.height(x, z + 2) - T.height(x, z - 2)).length() / 4)
	A[2].append([b, Vector2(x, z)])
