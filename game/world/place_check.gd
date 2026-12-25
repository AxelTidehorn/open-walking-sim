class_name PlaceCheck
# Is a place still whole with its edits laid over it (D-013, Experiment)? The editor's "Kontrollera" and the test of the edits that ship with the game
# (tests/test_shipped_edits.gd) ask the same questions. A note is [STOP or WARN, what is wrong, where]: STOP breaks the place, WARN is odd but may be true.
# It knows the map, not the street outside: what is only wrong in reality takes a person who has been there.

const STOP := "Fel"
const WARN := "Obs"
const NAMELESS := "en väg utan namn"
const EDGE := 60.0  # a street that ends this near the map's edge goes on outside it


static func map(D: Dictionary, all: Dictionary) -> Array:  # what can be told from the map data and the edits alone. D is left as it is
	var o := []
	var E := D.duplicate(true)
	for e: Dictionary in Edits.lay(E, all, true): o.append([STOP, "En ändring hittar inte längre det den gällde.", _at(e)])
	o.append_array(_cut_off(D, E))
	var streets := []  # [polyline, name] of the roads for cars; service roads run up to and under halls
	for r in E.r: if _cars(r) and r[0] != "service" and WorldGenerator._level(r): streets.append([WorldGenerator.pts(r[1]), _name(r)])
	_houses(D, E, all.houses, streets, o)
	_roads(D, all.roads, o)
	for e: Dictionary in all.lots: if e.has("shape"): _shape(E, "parking", WorldGenerator.pts(e.shape), streets, o)
	_streets(E, all.drawn, o)
	for e: Dictionary in all.drawn: _shape(E, e.kind, WorldGenerator.pts(e.shape), streets, o)
	for e: Dictionary in all.trees:
		if e.get("remove", false): continue
		var q := _at(e)
		if maxf(absf(q.x), absf(q.y)) > -E.height.x0: o.append([STOP, "Ett träd står utanför kartan.", q])
		elif E.b.any(func(b: Array) -> bool: return absf(b[1][0][0] - q.x) < 200.0 and absf(b[1][0][1] - q.y) < 200.0 and WorldGenerator.in_poly(q, _ring(b[1]))): o.append([WARN, "Ett träd står i ett hus och kommer inte med.", q])
		for r in E.r:
			var p := WorldGenerator.pts(r[1])
			if _cars(r) and range(p.size() - 1).any(func(k: int) -> bool: return WorldGenerator.seg_dist(q, p[k], p[k + 1]) < WorldGenerator.width(r) / 2): o.append([WARN, "Ett träd står på %s och kommer inte med." % _name(r), q]); break
	return o


static func built(g: WorldGenerator) -> Array:  # g: the place or a piece of it (WorldGenerator.outline). What was asked for beside a street and found no room at all
	var o := []
	for r in g.roads:
		var h := WorldGenerator.hand(r)
		if h.is_empty() or not WorldGenerator.CARS.has(r[0]): continue
		var p := WorldGenerator.pts(r[1])
		var far := WorldGenerator.width(r) / 2 + WorldGenerator.reach(r) + 1.0
		var none := func(spots: Array) -> bool: return not spots.any(func(q: Vector2) -> bool: return range(p.size() - 1).any(func(k: int) -> bool: return WorldGenerator.seg_dist(q, p[k], p[k + 1]) < far))
		for f in [["islands", "Slalomöarna", g.islands.map(func(l: Array) -> Vector2: return l[0][l[0].size() / 2])], ["parking", "P-fickorna", g.bays.map(func(b: Array) -> Vector2: return b[0])],
			["trees", "Träden", g.street_trees.map(func(t: Array) -> Vector2: return Vector2(t[0], t[1]))], ["walk", "Trottoaren", g.pedestrian_edges.map(func(e: Array) -> Vector2: return e[0])]]:
			if h.get(f[0], "none") != "none" and none.call(f[2]): o.append([WARN, "%s fick ingen plats på %s." % [f[1], _name(r)], _at(Edits.road_key(r))])
	return o


static func whole(g: WorldGenerator, W: Dictionary) -> Array:  # and of the whole place, built to the end
	if W.get("solids", []).is_empty(): return [[STOP, "Orten gick inte att bygga.", Vector2.ZERO]]
	var o := built(g)
	var s := Vector2(W.spawn.x, W.spawn.y)
	if g.near_building(s.x, s.y, .3) or g._wet(s.x, s.y): o.append([STOP, "Startplatsen ligger i ett hus eller i vatten.", s])
	return o


static func _at(e: Dictionary) -> Vector2: return Vector2(e.at[0], e.at[1])


static func _name(r: Array) -> String: return r[4] if r.size() > 4 and r[4] != "" else NAMELESS


static func _cars(r: Array) -> bool: return WorldGenerator.CARS.has(WorldGenerator.CLASS_AS.get(r[0], r[0]))


static func _parts(D: Dictionary) -> Array:  # the car roads' separate nets, the longest first: [{node: true}, metres, a street's name, it reaches the map's edge]
	var to := {}
	for r in D.r:
		if not _cars(r): continue
		var p := WorldGenerator.pts(r[1])
		for i in p.size() - 1:
			for v in [[p[i], p[i + 1]], [p[i + 1], p[i]]]: to.get_or_add(Vector2i((v[0] * 10.0).round()), []).append([Vector2i((v[1] * 10.0).round()), p[i].distance_to(p[i + 1]) / 2, _name(r)])
	var lim: float = -D.height.x0 - EDGE
	var seen := {}
	var o := []
	for n: Vector2i in to:
		if seen.has(n): continue
		seen[n] = true
		var part := [{}, 0.0, "", false]
		var queue := [n]
		while queue.size():
			var a: Vector2i = queue.pop_back()
			part[0][a] = true
			part[3] = part[3] or maxi(absi(a.x), absi(a.y)) > lim * 10
			for e in to[a]:
				part[1] += e[1]
				if part[2] == "" or part[2] == NAMELESS: part[2] = e[2]
				if not seen.has(e[0]): seen[e[0]] = true; queue.append(e[0])
		o.append(part)
	o.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return o


static func _cut_off(D: Dictionary, E: Dictionary) -> Array:  # streets that were joined to the town and no longer are
	var before := _parts(D)
	var o := []
	if before.is_empty(): return o
	for part in _parts(E).slice(1):
		if part[3]: continue
		for n: Vector2i in part[0]:
			if not before[0][0].has(n): continue
			o.append([STOP, "%s nås inte längre med bil." % [part[2].left(1).to_upper() + part[2].substr(1)], Vector2(n) / 10.0])
			break
	return o


static func _crossed(p: PackedVector2Array, streets: Array) -> String:  # the street whose middle runs through the ring p
	for s in streets: if not Geometry2D.intersect_polyline_with_polygon(s[0], p).is_empty(): return s[1]
	return ""


static func _ring(raw: Array) -> PackedVector2Array: return WorldGenerator.pts(raw).slice(0, -1)


static func _houses(D: Dictionary, E: Dictionary, houses: Array, streets: Array, o: Array) -> void:
	D = D.duplicate()
	D.b = D.b.duplicate()
	var keys := Edits.with_new(D, houses)
	var gone := 0
	for e: Dictionary in houses:
		var i := Edits.find(keys, e)
		if i < 0: continue
		if e.get("remove", false): gone += 1; continue
		var ring := _ring(D.b[i][1])
		var stands := Edits.placed(ring, WorldGenerator._centre(ring), e)
		var here := WorldGenerator._centre(stands)
		if e.has("turn") or e.has("to") or e.has("new"):
			var on := _crossed(stands, streets)
			if on != "" and (e.has("new") or _crossed(ring, streets) == ""): o.append([STOP, "Huset står på %s." % on, here])
			if E.water.any(func(w: Array) -> bool: return not Geometry2D.intersect_polygons(stands, _ring(w)).is_empty()): o.append([STOP, "Huset står i vatten.", here])
			for b in E.b:
				var other := _ring(b[1])
				if other.size() < 3 or other[0].distance_to(here) > 150.0 or WorldGenerator._centre(other).distance_to(here) < .05: continue  # the last: itself
				var both := Geometry2D.intersect_polygons(stands, other).reduce(func(m: float, q: PackedVector2Array) -> float: return m + WorldGenerator.area(q), 0.0) as float
				if both > 2.0: o.append([WARN, "Huset står i ett annat hus.", here]); break
		if e.has("plot"):
			var plot := WorldGenerator.pts(e.plot)
			var on := _crossed(plot, streets)
			if on != "": o.append([STOP, "Tomten går över %s." % on, here])
			for j in keys.size():
				if j != i and keys[j].area > 40.0 and _at(keys[j]).distance_to(here) < 150.0 and WorldGenerator.in_poly(_at(keys[j]), plot) and not houses.any(func(x: Dictionary) -> bool: return x.get("remove", false) and Edits.find([keys[j]], x) == 0):
					o.append([WARN, "Ett annat hus på %d m² står på tomten." % keys[j].area, _at(keys[j])])
		if e.has("opening") and e.opening.kind == "none": o.append([WARN, "Tomten har ingen väg in.", here])
		var kind: String = e.get("kind", "")
		if kind == "shed" and keys[i].area > 150.0 or kind == "villa" and keys[i].area > 400.0 or kind == "flats" and keys[i].area < 100.0:
			o.append([WARN, "%d m² är ovanligt för %s." % [keys[i].area, Edits.KINDS[kind][0].to_lower()], here])
		if e.has("floors") and (kind == "shed" and e.floors > 1 or kind in ["villa", "row"] and e.floors > 3): o.append([WARN, "%d våningar är ovanligt för %s." % [e.floors, Edits.KINDS[kind][0].to_lower()], here])
	if gone >= 10 and gone > keys.size() * .05: o.append([WARN, "%d av ortens %d byggnader är borttagna." % [gone, keys.size()], Vector2.INF])


static func _roads(D: Dictionary, roads: Array, o: Array) -> void:
	var keys: Array = D.r.map(Edits.road_key) if roads.size() else []
	for e: Dictionary in roads:
		var i := Edits.find(keys, e, "length")
		if i < 0 or e.get("remove", false) or not e.has("width"): continue
		var r: Array = D.r[i]
		var name := _name(r)
		var known: float = r[7] if r.size() > 7 and r[3] != "tunnel" else 0.0  # NVDB's
		if known > 0.0 and absf(known - e.width) >= 2.5 and not e.has("islands"): o.append([WARN, "%s är %d m bred här men %.1f m enligt Trafikverket." % [name, e.width, known], _at(e)])
		var cls: String = Edits.ROADS[e.kind][1] if e.has("kind") else WorldGenerator.CLASS_AS.get(r[0], r[0])
		if WorldGenerator.CARS.has(cls):
			if cls in ["residential", "living_street", "service"] and e.width >= 8 and not e.has("islands") or cls in ["tertiary", "secondary"] and e.width < 5: o.append([WARN, "%d m är en ovanlig bredd för %s." % [e.width, name], _at(e)])
		elif e.width > 4: o.append([WARN, "%d m är brett för en gång- eller cykelväg." % e.width, _at(e)])


static func _streets(E: Dictionary, drawn: Array, o: Array) -> void:  # do the drawn ones lead anywhere, and is what they cross such that a road can
	var ways := drawn.filter(func(e: Dictionary) -> bool: return not e.kind in Edits.RINGS)
	for i in ways.size():
		if not ways[i].kind in Edits.ROADS: continue
		var r: Array = E.r[E.r.size() - ways.size() + i]  # laid last, in order
		if not _cars(r): continue
		var name := _name(r) if _name(r) != NAMELESS else "Den ritade gatan"
		var p := WorldGenerator.pts(r[1])
		if not E.r.any(func(x: Array) -> bool: return not is_same(x, r) and _cars(x) and x[1].any(func(q: Array) -> bool: return q in r[1])): o.append([STOP, "%s hänger inte ihop med någon annan gata." % name, p[0]])
		for over in [["rail", "järnvägen"], ["river", "ett vattendrag"], ["stream", "ett vattendrag"]]:
			for raw in E[over[0]]:
				var line := WorldGenerator.pts(raw)
				var at: Variant = null
				for a in p.size() - 1: for b in line.size() - 1: if at == null: at = Geometry2D.segment_intersects_segment(p[a], p[a + 1], line[b], line[b + 1])
				if at != null: o.append([WARN, "%s korsar %s utan bro." % [name, over[1]], at]); break


static func _shape(E: Dictionary, kind: String, p: PackedVector2Array, streets: Array, o: Array) -> void:
	var lot := kind in Edits.RINGS
	var what: String = Edits.name_of(kind) + ("n" if Edits.name_of(kind).ends_with("a") else "en")
	var bad := STOP if kind in Edits.ROADS else WARN  # a street takes the house it runs into (WorldGenerator._clear_of_roads)
	var lim: float = -E.height.x0 - 5.0
	for q in p: if maxf(absf(q.x), absf(q.y)) > lim: o.append([STOP, "%s går utanför kartan." % what, p[0]]); return
	var meets := func(raw: Array) -> bool:
		var ring := _ring(raw)
		return ring.size() > 2 and not (Geometry2D.intersect_polygons(p, ring) if lot else Geometry2D.intersect_polyline_with_polygon(p, ring)).is_empty()
	if not WorldGenerator.YARDS.has(kind):  # laid ground reaches up to the walls and in under them
		for b in E.b: if meets.call(b[1]): o.append([bad, "%s går genom ett hus." % what, WorldGenerator._centre(_ring(b[1]))])
	for w in E.water: if meets.call(w): o.append([bad, "%s ligger i vatten." % what, p[0]])
	if kind != "parking": return
	var on := _crossed(p, streets)
	if on != "": o.append([WARN, "Parkeringen ligger över %s." % on, p[0]])
	if WorldGenerator.area(p) < WorldGenerator.BAY_W * WorldGenerator.BAY_D: o.append([WARN, "Parkeringen är mindre än en bil.", p[0]])
