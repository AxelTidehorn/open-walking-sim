extends SceneTree
# Landmarks (#120): each is found by its name on one map, and what is drawn for it stands on its outline, in the ground, closed at the top and of the height it says.

func _init() -> void:
	var fail := 0
	var L: GDScript = WorldGenerator.Landmarks
	var seen := {}
	for a in ["jonkoping", "vaxjo", "vrigstad", "mv08", "vj08", "vj05", "vx07"]:
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a))
		var G := WorldGenerator.new()
		var M: RefCounted = L.new(G, D)
		for i: int in M.at:
			var poly := WorldGenerator.pts(D.b[i][1])
			if poly[0] == poly[-1]: poly.remove_at(poly.size() - 1)
			G.geo.clear()
			G.decks.clear()
			G.out.solids = [poly]
			G.out.solid_h.clear()
			M._draw(M.at[i], poly, 0.0, -.3)
			var n: String = M.at[i].name
			seen[n.to_lower()] = seen.get(n.to_lower(), 0) + 1
			var near: PackedVector2Array = Geometry2D.offset_polygon(poly, 1.0)[0]
			var top := -INF
			var foot := INF
			var stray := 0
			for cls in G.geo: for v: Vector3 in G.geo[cls][0]:
				if not Geometry2D.is_point_in_polygon(Vector2(v.x, v.z), near):
					if Geometry2D.offset_polygon(poly, 40.0).all(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_point_in_polygon(Vector2(v.x, v.z), p)): stray += 1
					continue
				top = maxf(top, v.y)
				foot = minf(foot, v.y)
			var ways := {"Fortnox": [Vector2(978, 837), Vector2(958, 836), Vector2(999, 837)], "ICON": [Vector2(742, 773), Vector2(735, 757), Vector2(719, 772)]}  # one walks through under it here, not through these
			if ways.has(n):
				var inside: Array = ways[n].map(func(q: Vector2) -> bool: return G.out.solids.any(func(p: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(q, p)))
				if inside != [false, true, true]: print("FAIL the way under ", n, " ", inside); fail += 1
			var h: Array = G.out.solid_h[G.out.solids.size() - 1]
			var steps := G.decks.map(func(d: Array) -> float: return d[2].call(Vector2.ZERO))  # steps one walks on: no gap in height higher than a stride
			for d in G.decks: if n != "Kulturhuset Spira" and d[1] > .25: print("FAIL a broad tread reaches out over its neighbour: ", d[1]); fail += 1
			steps.sort()
			for k in range(1, steps.size()): if steps[k] - steps[k - 1] > .35: print("FAIL a step from %.2f to %.2f" % [steps[k], steps[k - 1]]); fail += 1
			print("%s: %.1f to %.1f m, walls to %.1f, %d strays" % [n, foot, top, h[1], stray])
			if stray or foot > -.29 or top < h[1] - .5 or h[1] < 2.5: print("FAIL ", n); fail += 1
	var broad: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/jonkoping.json")).r.filter(func(e: Array) -> bool: return WorldGenerator.broad(e))
	if broad.size() != 1 or WorldGenerator.width(["footway"] + broad[0].slice(1)) < 19.0 or not WorldGenerator.broad(["footway"] + broad[0].slice(1)): print("FAIL Vindbron is not one broad bridge, also as the footway the game makes of it"); fail += 1
	for n in L.DRAWN: if seen.get(n, 0) != 1: print("FAIL %s is on %d maps" % [n, seen.get(n, 0)]); fail += 1
	# a square with one corner cut off: made sharp, rounded again, and its outside on the side the sheets face
	var r: PackedVector2Array = L._ring(PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 19), Vector2(19, 20), Vector2(0, 20)]), 3.0, 1.0)
	var t := (r[1] - r[0]).normalized()
	if absf(WorldGenerator.area(r) - 392.0) > 5.0 or Geometry2D.is_point_in_polygon(r[0].lerp(r[1], .5) + Vector2(t.y, -t.x) * .2, r): print("FAIL the ring ", WorldGenerator.area(r)); fail += 1
	print("landmarks: ", "PASS" if fail == 0 else "%d failures" % fail)
	quit(fail)
