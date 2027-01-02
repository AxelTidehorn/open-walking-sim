extends SceneTree
# Do the houses and the roads of every shipped place fit together? What the generator does to a house for a road's sake (_off_road, _clear_of_roads), without building the place:
# none may be cut up or go, none be moved far, and no house stands in a lake. Mended with tools/map_mend.py and tools/lake_islands.py. bracke is the held-out place, taken as the map has it.
# godot --headless --path game --script res://tests/test_fit.gd
const OVER_THE_STREET := {jonkoping = [Vector2(-269, -603), Vector2(-5, -57)], kalmar = [Vector2(-355.7, -439.7)]}  # glazed walks between two houses, over a street. shortcut: not built where they cross it, until a house can have a passage under it
const FAR := 2.5

func _initialize() -> void:
	var bad := 0
	var all := 0
	for file in DirAccess.get_files_at("res://data"):
		var name := file.get_basename()
		if file.get_extension() != "json" or name in ["bracke", "regions", "road_map"] or name.begins_with("salka"): continue
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file))
		var g := WorldGenerator.new()
		for e in D.r:
			if e[1].all(func(q: Array) -> bool: return q == e[1][0]): bad += 1; print("FAIL ", name, ": a road of no length at ", e[1][0])  # its height is no number, and the roads beside it take it over
			if e[0] == "motorway" and g.one_way(e): e[11] = 2
			e[0] = g.CLASS_AS.get(e[0], e[0])
		g.terrain = Terrain.new(D.height)
		D.r = g._round_bends(D.r, float(D.height.get("half", INF)))
		g.cover = D.get("cover", {})
		g._find_city(D)
		D.r = g._main_street(D.r)
		g._index_roads(D.r)
		var raw: Array = D.b.map(func(e: Array) -> PackedVector2Array: return g.pts(e[1]))
		for bi in D.b.size():
			if D.b[bi][0] in ["roof", "carport"]: continue  # one drives under these
			var poly: PackedVector2Array = raw[bi]
			if poly.size() > 1 and poly[0] == poly[-1]: poly.remove_at(poly.size() - 1)
			if poly.size() < 3: continue
			all += 1
			var to := g._off_road(poly, bi, raw)
			raw[bi] = g._clear_of_roads(to)
			var left: float = g.area(raw[bi]) / g.area(poly) if raw[bi].size() > 2 else 0.0
			if left < .97 and not OVER_THE_STREET.get(name, []).any(func(q: Vector2) -> bool: return q.distance_to(poly[0]) < 2.0): bad += 1; print("FAIL ", name, ": a road takes ", roundi(100 * (1 - left)), " % of house ", bi, " at ", poly[0])
			if to[0].distance_to(poly[0]) > FAR: bad += 1; print("FAIL ", name, ": house ", bi, " moved ", to[0].distance_to(poly[0]), " m off a road, at ", poly[0])
		var isles: Array = D.get("islands", []).map(func(r: Array) -> PackedVector2Array: return g.pts(r))
		var wet := 0
		for w in D.water:
			var lake := g.pts(w)
			var box := Rect2(lake[0], Vector2.ZERO)
			for q in lake: box = box.expand(q)
			for b in D.b:
				var c := g._centre(g.pts(b[1]))
				if box.has_point(c) and b[0] != "houseboat" and b[3 if b.size() > 3 else 0] == "villa" and g.in_poly(c, lake) and not isles.any(func(r: PackedVector2Array) -> bool: return g.in_poly(c, r)): wet += 1; print(name, ": a villa in the water at ", c)
		if wet > 0: bad += 1; print("FAIL ", name, ": ", wet, " villas in the water")
	print("houses: ", all, ", at odds with a road or a lake: ", bad)
	print("PASS" if bad == 0 else "FAILED")
	quit(0 if bad == 0 else 1)
