extends SceneTree
# Landmarks (#120): each is found by its name on one map, and what is drawn for it stands on its outline, in the ground, closed at the top and of the height it says.

func _init() -> void:
	var fail := 0  # the castle in Kalmar reaches 75 m out, not 40: its wall goes round the banks
	var L: GDScript = WorldGenerator.Landmarks
	var seen := {}
	for a in ["jonkoping", "vaxjo", "vrigstad", "mv08", "vj08", "vj05", "vx07", "kalmar"]:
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
			M.mark()
			G.eaves.append({ghost = true})  # a gutter of the plain house it stands in for
			M.replace(i, poly, 0.0, -.3)
			if G.eaves.any(func(e: Dictionary) -> bool: return e.has("ghost")): print("FAIL the plain house's gutters still hang: ", M.at[i].name); fail += 1
			var n: String = M.at[i].name
			if M.at[i].draw == "_gone":  # a canopy the map calls a house: its walls lie inside the landmark it belongs to
				var host: Array = D.b.filter(func(b: Array) -> bool: return Geometry2D.is_point_in_polygon(G.out.solids[-1][0], WorldGenerator.pts(b[1])))
				if G.geo or host.is_empty() or Geometry2D.is_point_in_polygon(G.out.solids[-1][0], poly): print("FAIL still there: ", n); fail += 1
				seen[n.to_lower()] = 1
				continue
			seen[n.to_lower()] = seen.get(n.to_lower(), 0) + 1
			var near: PackedVector2Array = Geometry2D.offset_polygon(poly, 1.0)[0]
			var top := -INF
			var foot := INF
			var stray := 0
			for cls in G.geo: for v: Vector3 in G.geo[cls][0]:
				if not Geometry2D.is_point_in_polygon(Vector2(v.x, v.z), near):
					if Geometry2D.offset_polygon(poly, 75.0 if M.at[i].draw == "_castle" else 40.0).all(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_point_in_polygon(Vector2(v.x, v.z), p)): stray += 1
					continue
				top = maxf(top, v.y)
				foot = minf(foot, v.y)
			var ways := {"Fortnox": [Vector2(978, 837), Vector2(958, 836), Vector2(999, 837)], "ICON": [Vector2(742, 773), Vector2(735, 757), Vector2(719, 772)], "Katedralskolan": [Vector2(892.3, -144.4), Vector2(905.6, -150.8), Vector2(881.3, -144.9)]}  # one walks through under it here, not through these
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
	if seen.keys().filter(func(n: String) -> bool: return n.begins_with("skärmtaket")).size() != 3: print("FAIL a canopy is not on the map: ", seen.keys()); fail += 1
	# D-033: no real firm on a sign, though the map and the code name the house after it
	var firm := RegEx.create_from_string("(?i)vida|fortnox|tele|konsult$|icon|visma|posten|grand hotel|tipshallen")
	var words := RegEx.create_from_string("(?:_text\\(\\w+, |\\[)\"([^\"]+)\", ?(?:[0-9]|Vector2|e\\[)")
	var lettered := 0
	for f in ["landmarks", "known_houses"]:
		for m in words.search_all(FileAccess.get_file_as_string("res://world/%s.gd" % f)):
			lettered += 1
			if firm.search(m.get_string(1)) or not preload("res://world/signs.gd").chain_of(m.get_string(1)).is_empty(): print("FAIL a real firm on a sign: ", m.get_string(1)); fail += 1
	if lettered < 25: print("FAIL only %d signs read" % lettered); fail += 1
	if seen.keys().filter(func(n: String) -> bool: return n.begins_with("way")).size() != 28: print("FAIL a house by Munksjön is not on the map"); fail += 1
	for n in L.DRAWN: if seen.get(n, 0) != 1: print("FAIL %s is on %d maps" % [n, seen.get(n, 0)]); fail += 1
	# a square with one corner cut off: made sharp, rounded again, and its outside on the side the sheets face
	var r: PackedVector2Array = L._ring(PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 19), Vector2(19, 20), Vector2(0, 20)]), 3.0, 1.0)
	var t := (r[1] - r[0]).normalized()
	if absf(WorldGenerator.area(r) - 392.0) > 5.0 or Geometry2D.is_point_in_polygon(r[0].lerp(r[1], .5) + Vector2(t.y, -t.x) * .2, r): print("FAIL the ring ", WorldGenerator.area(r)); fail += 1
	print("landmarks: ", "PASS" if fail == 0 else "%d failures" % fail)
	quit(fail)
