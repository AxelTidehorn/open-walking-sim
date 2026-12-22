extends SceneTree
# Road lines, delineator posts and snow stakes (#120) in every town: the dash rhythm of the rules, posts only where NVDB has them, none on a road.
# And where NVDB's speed limit changes along a road: it holds on its own side, with a sign for it.

func _initialize() -> void:
	var ok := true
	for a in ["moheda", "vrigstad", "jokkmokk", "bracke"]:
		var G := WorldGenerator.new()
		G.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a)))
		var long := 0
		var off := 0
		for wi in G.roads.size():
			var e: Array = G.roads[wi]
			var m: Vector2 = G.line_m.get(wi, Vector2.ZERO)
			var l := WorldGenerator._length(WorldGenerator.pts(e[1]))
			if m != Vector2.ZERO and (not G._paved(e) or e[3] == "tunnel"): off += 1
			if m.x > 0.0 and WorldGenerator.width(e) < 5.5: off += 1
			if m.x > l * (.25 if G._rural(e) else .5) + 3.0 or m.y > l * 2 / 3 + 2.0: off += 1
			if G._rural(e) and l > 200 and WorldGenerator._adt(e) > 0 and WorldGenerator.width(e) >= 5.5 and G._paved(e):
				long += 1
				if m.x < l * .2: off += 1
		ok = _check("%s: roads whose lines break the rules (%d long country roads)" % [a, long], off, 0) and ok
		var strewn := 0
		for k in G.road_posts:
			for it in G.road_posts[k]:
				var q := Vector2(it[0], it[1])
				var best := [INF, -1]
				for s in G.seg_grid.get(Vector2i((q / WorldGenerator.CELL).floor()), []):
					var d := WorldGenerator.seg_dist(q, s[0], s[1])
					if WorldGenerator.CARS.has(s[2]) and d < G.seg_w(s) / 2: strewn += 1  # on a carriageway
					if WorldGenerator._adt(G.roads[s[3]]) > 0 and d < best[0]: best = [d, s[3]]
				for pe in G.pedestrian_edges: if WorldGenerator.seg_dist(q, Vector2(pe[0]), Vector2(pe[1])) < WorldGenerator.WALK / 2: strewn += 1  # on a sidewalk that is built
				if best[1] < 0 or best[0] > 6.5: strewn += 1  # by no such road
		ok = _check(a + ": posts and stakes on a carriageway, a sidewalk or by no counted road", strewn, 0) and ok
		var flagged: int = G.roads.filter(func(e: Array) -> bool: return e.size() > 9 and int(e[9]) == 1).size()
		ok = _check(a + ": posts exactly where NVDB has some", int(G.road_posts.posts.size() > 0), int(flagged > 0)) and ok
		var wrong := 0
		var bare := 0
		var edge := -G.terrain.x0 - 30
		for c in G.limits:
			var q := Vector2(c[0], c[1])
			if absf(q.x) > edge or absf(q.y) > edge: continue
			var hit := false
			for e in G.roads:
				if not WorldGenerator.SIGNED.has(e[0]): continue
				var p := WorldGenerator.pts(e[1])
				var s := WorldGenerator._arc(p, q)
				if s.y > .5: continue
				for side in [[2, -3.0], [3, 3.0]]:
					var at := WorldGenerator._along(p, 0, 1, s.x + side[1]) if s.x + side[1] > 0 else []
					if at.is_empty(): continue
					hit = true
					if G._speed_at(e, at[0]) != int(c[side[0]]): wrong += 1
			if not hit: wrong += 1
			if not [c[2], c[3]].any(func(v: float) -> bool: return G.traffic_signs.get("sp%d" % v, []).any(func(it: Array) -> bool: return q.distance_to(Vector2(it[0], it[1])) < 20.0)): bare += 1  # one of the two may lack room, or a crossing street the same limit
		ok = _check("%s: places where the limit changes (%d) and does not hold on its own side" % [a, G.limits.size()], wrong, 0) and ok
		ok = _check(a + ": limits that change with no sign for it", bare, 0) and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(what: String, got: int, want: int) -> bool:
	print("%s %s: %d%s" % ["ok  " if got == want else "FAIL", what, got, "" if got == want else " (expected %d)" % want])
	return got == want
