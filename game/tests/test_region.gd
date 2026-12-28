extends SceneTree
# Regional looks (Region, #120): the held-out place is untouched, neighbours belong together, barns stand by fields, the regions differ, and the choice repeats.

func _initialize() -> void:
	var farmstead := 0
	var ok := true
	var share := {}
	for a in ["moheda", "vrigstad", "jokkmokk", "bracke"]:
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a))
		var g := WorldGenerator.new()
		g.cover = D.get("cover", {})
		var L := Region.looks(g, D)
		ok = _check(a + ": one look per building", L.size() == D.b.size()) and ok
		var on := _on_each_other(D.b)
		ok = _check("%s: %d pairs of houses stand on each other" % [a, on], on <= 2) and ok  # 7 in Moheda when its middle was moved 12.5 m by mistake (build 85)
		if a == "bracke":
			ok = _check("bracke has no region: the general look", L.all(func(l: Dictionary) -> bool: return l.is_empty())) and ok
			continue
		ok = _check(a + ": the same again", L == Region.looks(g, D)) and ok
		if a == "moheda": farmstead = L.filter(func(l: Dictionary) -> bool: return l.has("museum") and l.age == Region.OLD and Region.facade(l, .9)[0] == Region.RED).size()
		var houses: Array = L.filter(func(l: Dictionary) -> bool: return l.get("kind", "") == "house")
		var ages := [0.0, 0.0, 0.0]
		for h in houses: ages[h.age] += 1.0 / houses.size()
		var same := 0
		for h in houses:
			var best := INF
			var age := -1
			for o in houses:
				var d := Vector2(h.x, h.z).distance_squared_to(Vector2(o.x, o.z))
				if d > 0.0 and d < best: best = d; age = o.age
			if age == h.age: same += 1
		var chance: float = ages[0] ** 2 + ages[1] ** 2 + ages[2] ** 2
		print("  %s ages %.2f %.2f %.2f, the nearest house as old: %.2f (by chance %.2f)" % [a, ages[0], ages[1], ages[2], same / float(houses.size()), chance])
		ok = _check(a + ": every age is there", ages.min() > .1) and ok
		ok = _check(a + ": neighbours belong together", same / float(houses.size()) > chance + .3) and ok
		var tile := 0.0
		for h in houses: if WorldGenerator._hash(h.x, h.z, 30) < h.region.tile[h.age]: tile += 1.0 / houses.size()
		share[a] = tile
		for i in L.size():
			if L[i].is_empty() or L[i].has("museum"): continue  # a hembygdsgård's, checked below
			var use: String = D.b[i][3] if D.b[i].size() > 3 else ""
			var right: bool = L[i].kind in {villa = ["house"], linked = ["house"], row = ["row"], flats = ["flats"], shed = ["shed", "barn"], farm = ["barn"], unknown = ["house", "shed", "barn"]}.get(use if use != "" else "unknown", [])
			if not right or not (D.b[i][0] in Region.HOUSE or use == "flats"): ok = _check("%s: building %d, a %s used as %s, drawn as %s" % [a, i, D.b[i][0], use, L[i].kind], false)
		var known: int = D.b.reduce(func(n: int, e: Array) -> int: return n + int(e.size() > 3), 0)
		ok = _check("%s: Lantmäteriet knows %d of %d buildings" % [a, known, D.b.size()], known > .85 * D.b.size()) and ok
	ok = _check("red tile in Småland, metal in Jokkmokk", share.moheda > .5 and share.vrigstad > .5 and share.jokkmokk < .2) and ok
	ok = _check("Moheda's hembygdsgård: %d old red houses" % farmstead, farmstead >= 12) and ok
	for r in Region.all().values(): for f in r.get("look", {}).get("facades", []): ok = _check("facade shares end at 1", f[-1][0] == 1.0) and ok
	# where a place lies picks its profile: the works village before its province, nothing where nothing is known
	for q in [["Moheda", 57.00436, 14.57281, "smaland"], ["Sälka", 67.9462, 18.2820, ""], ["Bräcke", 62.7515, 15.42, ""], ["Bovallstrand", 58.48, 11.33, "bohuslan_coast"],
			["Kosta", 56.84, 15.39, "smaland_glassworks"], ["Kalmar, across the sound from Öland", 56.66, 16.36, ""], ["Kiruna", 67.86, 20.23, "kiruna"], ["Stockholm", 59.33, 18.07, ""]]:
		var got := Region.at(q[1], q[2])
		ok = _check("%s: %s" % [q[0], got if got != "" else "the general look"], got == q[3]) and ok
	var coast := {region = Region.all().bohuslan_coast.look, kind = "house", age = Region.OLD}
	ok = _check("a gap is filled from the base", coast.region.barn_metal == Region.all().smaland.look.barn_metal) and ok
	ok = _check("Bohuslän: a white house, its shed red", Region.facade(coast, .3)[0] == "#e2dfd4" and Region.facade(coast.merged({kind = "shed"}, true), .3)[0] == Region.RED) and ok
	var works := {layout = "works_street", storeys = [1, 2.5], plot_m2 = [1500, 2500]}
	var free := {storeys = [1, 2.5], plot_m2 = [1500, 2500]}
	var seen := {}
	for n in 200:
		var c := Vector2(n * 7.3, n * 3.1)
		seen[Region.storeys(free, c)] = true
		ok = (Region.plot_size(free, c) >= 1500 and Region.plot_size(free, c) <= 2500) and ok
	ok = _check("storeys in halves from least to most", seen.size() == 4 and seen.has(1.0) and seen.has(1.5) and seen.has(2.5)) and ok
	ok = _check("a works street is built alike", range(10).all(func(n: int) -> bool: return Region.storeys(works, Vector2(10 + n * 20, 30)) == Region.storeys(works, Vector2(10, 30)))) and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _on_each_other(B: Array) -> int:  # pairs that share more than 28 m²
	var n := 0
	var rects := []
	var polys := []
	for e in B:
		var p := WorldGenerator.pts(e[1])
		var r := Rect2(p[0], Vector2.ZERO)
		for q in p: r = r.expand(q)
		polys.append(p)
		rects.append(r)
	for i in B.size(): for j in i:
		if not rects[i].intersects(rects[j]) or rects[i].intersection(rects[j]).get_area() < 28.0: continue
		var shared := 0.0
		for q in Geometry2D.intersect_polygons(polys[i], polys[j]): shared += WorldGenerator.area(q)
		if shared > 28.0: n += 1
	return n


func _check(what: String, ok: bool) -> bool:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	return ok
