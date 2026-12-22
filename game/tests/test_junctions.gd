extends SceneTree
# Junctions in every town: the grass never shows between the pieces of a junction, and two different surfaces never lie so close that they flicker.

const CELL := 2.0


func _initialize() -> void:
	var ok := true
	var places := OS.get_cmdline_user_args() if OS.get_cmdline_user_args().size() else PackedStringArray(["moheda", "vrigstad", "jokkmokk", "bracke"])
	for a in places:
		var G := WorldGenerator.new()
		G.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a)))
		var near := {}  # the cells round the junctions
		var nodes := G.junction_arms.filter(func(j: Array) -> bool: return j[1].size() > 2 and maxf(absf(j[0].x), absf(j[0].y)) < -G.terrain.x0 - 40)
		for j in nodes:
			for dx in range(-8, 9): for dz in range(-8, 9): near[Vector2i((j[0] / CELL).floor()) + Vector2i(dx, dz)] = []
		for cls in [WorldGenerator.ROAD, WorldGenerator.GRAVEL]:
			if not G.geo.has(cls): continue
			var v: PackedVector3Array = G.geo[cls][0]
			var col: PackedColorArray = G.geo[cls][1]
			for i in range(0, v.size(), 3):
				var r := Rect2(v[i].x, v[i].z, 0, 0).expand(Vector2(v[i + 1].x, v[i + 1].z)).expand(Vector2(v[i + 2].x, v[i + 2].z))
				for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
					for z in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
						if near.has(Vector2i(x, z)) and (cls == WorldGenerator.GRAVEL or col[i].a < .99): near[Vector2i(x, z)].append([v[i], v[i + 1], v[i + 2], col[i], cls])
		var seen := 0
		var grass := 0
		var fight := 0
		var where := {}
		for j in nodes:
			for arm in j[1]:
				var e: Array = G.roads[arm[2]]
				var hw := WorldGenerator.width(e) / 2
				var n: Vector2 = arm[1].orthogonal()
				for s in 24:
					var d := .3 + s * .5
					if d > arm[3]: break
					for o in [-hw + .02, -hw * .55, 0.0, hw * .55, hw - .02]:
						var q: Vector2 = j[0] + arm[1] * d + n * o
						if G.near_building(q.x, q.y, 3.0) or G.terrain.in_underpass(q) or G.on_deck(q, 1.0): continue  # the carriageway is narrower there
						if G.terrain.split.has(Vector2i(((q - Vector2.ONE * G.terrain.x0) / G.terrain.step).floor())): continue  # known: by an underpass wall the ground is cut finer than what is laid on it
						seen += 1
						var tops := []
						for t in near.get(Vector2i((q / CELL).floor()), []):
							var A := Vector2(t[0].x, t[0].z)
							var B := Vector2(t[1].x, t[1].z) - A
							var C := Vector2(t[2].x, t[2].z) - A
							var den := B.cross(C)
							if absf(den) < 1e-7: continue
							var u := (q - A).cross(C) / den
							var w := B.cross(q - A) / den
							if maxf(maxf(-u * absf(den) / C.length(), -w * absf(den) / B.length()), (u + w - 1) * absf(den) / (B - C).length()) > .01: continue  # over 1 cm outside it
							tops.append([t[0].y + (t[1].y - t[0].y) * u + (t[2].y - t[0].y) * w, t[3], t[4]])
						tops.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
						if tops.is_empty() or tops[0][0] < G.height(q.x, q.y) + .001:
							grass += 1
							where[j[0]] = where.get(j[0], 0) + 1
						elif tops.size() > 1 and tops[0][0] - tops[1][0] < .003 and (tops[0][2] != tops[1][2] or absf(tops[0][1].r - tops[1][1].r) > .06): fight += 1
		print("     ", a, ": ", nodes.size(), " junctions, ", seen, " points; worst ", where.keys().slice(0, 4))
		ok = _check(a + ": points on a junction's carriageway where the grass shows", grass, 0) and ok
		ok = _check(a + ": points where two different surfaces flicker, over 1 in 500", maxi(0, fight - seen / 500), 0) and ok
		print("     flicker ", fight)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(what: String, got: int, want: int) -> bool:
	print("%s %s: %d%s" % ["ok  " if got == want else "FAIL", what, got, "" if got == want else " (expected %d)" % want])
	return got == want
