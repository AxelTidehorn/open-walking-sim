extends SceneTree
# The houses' outsides in every town. Gutters and downpipes (#120): they hang under an eave outside every building, and a pipe ends just over the ground.
# Also that every outer wall faces out: from the middle of an L-shaped house its notch walls were taken for facing in, and one saw into the house.

func _initialize() -> void:
	var ok := true
	# A square hip comes to a point. Every roof covers the rectangle up to its gutters exactly once in plan.
	for row in [[Region.OLD, 12, 8, 1, HouseRoof.BROKEN], [Region.MID, 10, 10, 2, HouseRoof.HIP], [Region.MID, 12, 9, 2, HouseRoof.HIP], [Region.LATE, 15, 8, 1, HouseRoof.LOW]]:
		var kind := HouseRoof.villa(row[0], row[1], row[2], row[3], true, .1)
		var g := WorldGenerator.new()
		var P := func(x: float, z: float, h: float) -> Vector3: return Vector3(x, h, z)
		var fc := {x = 0.0, z = 0.0, plinth = .45, trim = Color.WHITE, col = Color.RED}
		var y := HouseRoof.villa_roof(g, kind, P, row[1] * .5, row[2] * .5, 3.0, 2.0, fc, Color.BLACK)
		var v: PackedVector3Array = g.geo[g.ROOF][0]
		var area := 0.0
		var sound: bool = kind == row[4] and y < 3.0
		for i in range(0, v.size(), 3):
			var a := absf((v[i + 1] - v[i]).cross(v[i + 2] - v[i]).y) * .5
			area += a
			if a <= 0 or minf(v[i].y, minf(v[i + 1].y, v[i + 2].y)) < y - .001: sound = false
		if not sound or not is_equal_approx(area, (row[1] + 2 * HouseRoof.EAVE) * (row[2] + 2 * HouseRoof.EAVE)):
			print("FAIL villa roof ", row, " area ", area)
			ok = false
	# the roofs of an L, a T and a U: as many parts as they have wings, nothing over the open ground, one over a shallow step
	for c in [[2, [0, 0, 12, 0, 12, 6, 6, 6, 6, 14, 0, 14]], [2, [0, 0, 14, 0, 14, 6, 10, 6, 10, 12, 4, 12, 4, 6, 0, 6]], [3, [0, 0, 16, 0, 16, 12, 11, 12, 11, 5, 5, 5, 5, 12, 0, 12]], [1, [0, 0, 9, 0, 9, 7, 5, 7, 5, 6.8, 0, 6.8]], [1, [0, 0, 12, 0, 12, 7, 10, 7, 10, 7.5, 0, 7.5]]]:
		var p := PackedVector2Array()
		for i in range(0, c[1].size(), 2): p.append(Vector2(c[1][i], c[1][i + 1]))
		var rs := HouseRoof.parts(p)
		var sum := 0.0
		for r in rs: sum += r.get_area()
		if rs.size() != c[0] or absf(sum - WorldGenerator.area(p)) > 1.1:
			print("FAIL roof parts: %d, %.1f m2 of %.1f" % [rs.size(), sum, WorldGenerator.area(p)])
			ok = false
	for a in ["moheda", "vrigstad", "jokkmokk", "bracke"]:
		var G := WorldGenerator.new()
		G.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a)))
		var grp: Dictionary = G.out.inst.filter(func(g: Dictionary) -> bool: return g.get("src", "") == "draw" and g.far == Gutters.FAR)[0]
		var bad := 0
		var pipes := 0
		for t: Transform3D in grp.xforms:
			var z := t.basis.z
			if not t.is_finite() or t.basis.determinant() <= 0.0: bad += 1  # a mirrored box is drawn inside out
			if absf(z.normalized().y) < .99: continue
			pipes += 1
			var foot := t.origin.y - absf(z.y) / 2 - G.height(t.origin.x, t.origin.z)
			if foot < .2 or foot > .35 or G.near_building(t.origin.x, t.origin.z, 0.0): bad += 1
		print("%s: %d eaves, %d downpipes, %d pieces" % [a, G.eaves.size(), pipes, grp.xforms.size()])
		if bad or pipes < G.eaves.size() / 2:
			print("FAIL %s: %d pieces inside out, inside a building or ending wrong" % [a, bad])
			ok = false
		var kinds := {}  # the industrial buildings (Halls): no longer all of one kind, each behind a fence
		var fenced := 0
		for i in G.halls.at:
			kinds[G.halls.at[i].kind] = 1
			if G.halls.at[i].fence or G.industrial.any(func(ia: Array) -> bool: return G.halls.area_fenced(ia[0]) and WorldGenerator.in_poly(G._centre(G.out.solids[i]), ia[0])): fenced += 1
		print("%s: %d industrial buildings of %d kinds, %d fenced" % [a, G.halls.at.size(), kinds.size(), fenced])
		if kinds.size() < 4 or fenced * 3 > G.halls.at.size():
			print("FAIL " + a + ": industrial buildings too alike or too many fences")
			ok = false
		if a == "moheda" and G.halls.at.values().filter(func(h: Dictionary) -> bool: return h.low and h.kind == "plaster" and not h.gable).size() < 2: print("FAIL Moheda's two filling stations have a low house each"); ok = false
		if a == "moheda" and not G.halls.at.values().any(func(h: Dictionary) -> bool: return h.kind == "sheet" and h.col == "#78a6dc"):
			print("FAIL the blue hall on Storgatan is gone")
			ok = false
		var walls := 0
		var inward := 0
		for cls in WorldGenerator.CLS.values():
			if not G.geo.has(cls): continue
			var vs: PackedVector3Array = G.geo[cls][0]
			var cs: PackedColorArray = G.geo[cls][1]
			for i in range(0, vs.size(), 3):
				if absf(cs[i].a - .98) > .005 and absf(cs[i].a - .48) > .005: continue  # only _wall's faces are marked so
				var n := (vs[i + 2] - vs[i]).cross(vs[i + 1] - vs[i])
				if n.length() < .02 or absf(n.normalized().y) > .1: continue
				n = n.normalized()
				var m := (vs[i] + vs[i + 1] + vs[i + 2]) / 3
				walls += 1
				if [.02, .1].all(func(d: float) -> bool: return G.near_building(m.x + n.x * d, m.z + n.z * d, 0.0) and not G.near_building(m.x - n.x * d, m.z - n.z * d, 0.0)): inward += 1  # at one distance only it is a sharp corner or a house that touches
		print("%s: %d of %d wall faces turned inwards" % [a, inward, walls])
		if inward or walls < 1000:
			print("FAIL " + a + ": walls turned inwards")
			ok = false
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
