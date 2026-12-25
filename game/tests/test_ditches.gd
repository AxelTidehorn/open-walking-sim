extends SceneTree
# Ditches (terrain.gd ditch): there are some, none on a way or by a house, the ground has them in one piece, and what stands there follows.
# godot --headless --path game --script res://tests/test_ditches.gd

func _initialize() -> void:
	var ok := true
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json"))
	var G := WorldGenerator.new()
	var W: Dictionary = G.build(D)
	var T := G.terrain
	var dug := 0
	var on_way := 0
	var shallow := 0
	for e in G.roads:
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1:
			var n := (p[i + 1] - p[i]).orthogonal().normalized()
			for s in int(p[i].distance_to(p[i + 1]) / 5.0):
				var c := p[i].move_toward(p[i + 1], s * 5.0)
				for w in [-.5, 0.0, .5]:
					if T.ditch(c + n * w * WorldGenerator.width(e)) < .01: continue
					on_way += 1
					if on_way < 6: print("a ditch across ", e.slice(0, 1) + e.slice(2), " at ", c, " ", w)
				if e[0] not in Terrain.DITCH_ROADS: continue
				for sd in [-1.0, 1.0]:
					var q: Vector2 = c + n * sd * (WorldGenerator.width(e) / 2 + WorldGenerator.verge(e) + Terrain.DITCH_AT)
					if T.ditch(q) < Terrain.DITCH * .7: continue
					dug += 5
					shallow += int(G.height(q.x, q.y) > G.height(c.x, c.y) - .1 and T.h0(q.x, q.y) < G.height(c.x, c.y) + .1)
	print("ditches %d m, %d fine cells of %d, %d culverts; level with the road %d" % [dug, T.ditched.size(), T.fine.size(), G.culverts.size(), shallow])
	ok = dug > 3000 and on_way == 0 and G.culverts.size() > 3 and shallow * 5 < dug / 20 and ok
	var bare := 0  # between the fields: on the strip of grass, never in the crop
	var field := 0
	for l in T.field_lines:
		for k in int(l[0].distance_to(l[1])):
			var q: Vector2 = l[0].move_toward(l[1], k)
			if T.ditch(q) < .25: continue
			field += 1
			bare += int(G.crop_at(q) >= 0)
	print("ditches between fields %d m, in a crop %d" % [field, bare])
	ok = field > 1000 and bare == 0 and ok
	# no road turns in an angle where the map has a single point (WorldGenerator._round_bends)
	var used := {}
	var meet := {}  # where one road ends and the next begins -> the way each leaves it
	var roads: Array = G.roads.filter(func(e: Array) -> bool: return e[0] != "service" and WorldGenerator.CARS.has(e[0]) and WorldGenerator._level(e))
	for e in G.roads: for q in WorldGenerator.pts(e[1]): used[q] = used.get(q, 0) + 1
	for e in roads:
		var p := WorldGenerator.pts(e[1])
		for ab in [[p[0], p[1]], [p[-1], p[-2]]]: meet.get_or_add(ab[0], []).append(ab[0].direction_to(ab[1]))
	var sharp := 0
	for e in G.roads:
		if e[0] == "service" or not WorldGenerator.CARS.has(e[0]) or not WorldGenerator._level(e): continue
		var p := WorldGenerator.pts(e[1])
		for i in range(1, p.size() - 1):
			if minf(p[i].distance_to(p[0]), p[i].distance_to(p[-1])) < 6.0: continue  # a hook of a few metres at a dead end: no room for a bend
			if used[p[i]] > 1 or minf(p[i - 1].distance_to(p[i]), p[i].distance_to(p[i + 1])) < .8 or maxf(absf(p[i].x), absf(p[i].y)) > 1200: continue
			if absf(p[i - 1].direction_to(p[i]).angle_to(p[i].direction_to(p[i + 1]))) > .6:
				sharp += 1
				print("a sharp bend at ", p[i], " ", e[0])
	var joints := 0
	for q: Vector2 in meet:
		if used[q] != 2 or meet[q].size() != 2 or maxf(absf(q.x), absf(q.y)) > 1200: continue
		joints += 1
		if absf(meet[q][0].angle_to(-meet[q][1])) > .6: sharp += 1; print("a sharp bend where two ways meet at ", q)
	ok = sharp == 0 and joints > 10 and ok
	var over := 0  # one can drive from field to field, with a pipe under
	for l in T.field_lines: over += int(T.ditch(l[2]) < .01 and G.culverts.any(func(c: Array) -> bool: return c[0] == l[2]))
	print("joints %d, ways over field ditches %d of %d" % [joints, over, T.field_lines.size()])
	ok = over > 5 and ok
	var by_house := 0
	for b in D.b: for q in WorldGenerator.pts(b[1]): by_house += int(T.ditch(q + Vector2(20, 0)) > 0.0)
	var by_walk := 0
	for e in G.pedestrian_edges: by_walk += int(T.ditch((e[0] + e[1]) / 2) > .02)
	print("under a sidewalk %d of %d" % [by_walk, G.pedestrian_edges.size()])
	ok = by_walk == 0 and ok
	# one surface: across every edge of a twice as fine cell the ground is the same on both sides, and as drawn
	var step := 0.0
	for c in T.ditched:
		var o := Vector2(T.x0, T.x0) + Vector2(c) * T.step
		for k in 21:
			var t := T.step * k / 20.0
			for ab in [[Vector2(t, -.001), Vector2(t, .001)], [Vector2(-.001, t), Vector2(.001, t)], [Vector2(t, T.step - .001), Vector2(t, T.step + .001)], [Vector2(T.step - .001, t), Vector2(T.step + .001, t)]]:
				var a: Vector2 = o + ab[0]
				var b: Vector2 = o + ab[1]
				step = maxf(step, absf(T.height(a.x, a.y) - T.height(b.x, b.y)))
	var off := 0.0
	for m in W.meshes:
		if m.cls != WorldGenerator.GRASS: continue
		for i in range(0, m.verts.size(), 3):
			var c: Vector3 = (m.verts[i] + m.verts[i + 1] + m.verts[i + 2]) / 3
			if T.ditched.has(Vector2i(((Vector2(c.x, c.z) - Vector2(T.x0, T.x0)) / T.step).floor())): off = maxf(off, absf(c.y - T.height(c.x, c.z)))
	print("by houses %d, largest step between cells %.3f m, mesh off the ground %.3f m" % [by_house, step, off])
	ok = by_house == 0 and step < .02 and off < .01 and ok
	# water: in the ditches a wet spring, hardly any in a dry summer, and never on a road
	var wet := [0, 0, 0]
	for m in W.meshes:
		if not m.has("uvs"): continue
		for i in m.uvs.size():
			var w: Vector2 = m.uvs[i]  # deep, fills
			for k in 2: wet[k] += int(w.x - .26 * (1.0 - [.85, .1][k] * w.y) > 0.0)  # as the shader does
			wet[2] += int(w.x > 0.0 and G.in_street(Vector2(m.verts[i].x, m.verts[i].z), 0.0, false, false))
	print("corners under water: a wet spring %d, a dry summer %d, on a road %d" % wet)
	ok = wet[0] > 1000 and wet[1] * 20 < wet[0] and wet[2] == 0 and ok
	var sky := Atmosphere.new({hour = 12.0, cover = .1, precip = 0.0, moist = 0.0, soak = 0.0, parch = 0.0, fog = 0.0, season = 0, day = 80}, null, null)
	var spring: float = sky.ditches({wet = .4})
	sky.state.day = 215
	var summer: float = sky.ditches({})
	sky.state.soak = 1.0
	var rained: float = sky.ditches({})
	print("in the ditches: snowmelt %.2f, August %.2f, after days of rain %.2f" % [spring, summer, rained])
	ok = spring > .7 and summer < .15 and rained > summer + .5 and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
