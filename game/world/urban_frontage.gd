extends RefCounted
# Urban experiment only. A compact, explicitly selected district; no automatic
# city detection or permanent data attributes. Coordinates are local metres.
const STREET := ["primary", "secondary", "tertiary", "residential", "unclassified", "living_street", "storgata", "pedestrian"]
const FRONTAGE_KINDS := ["yes", "residential", "apartments", "commercial", "retail"]
const UNKNOWN_FLOOR_KINDS := ["yes", "residential", "apartments"]
const MIN_FACE := 6.0
const MIN_AREA := 90.0
const MAX_SETBACK := 5.5  # after carriageway edge, includes any sidewalk
const MAX_GAP := 2.5
const MAX_STEP := 1.5
const MAX_EXTENT := 650.0
const MAX_BUILDINGS := 800


static func _points(raw: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in raw:
		p.append(Vector2(q[0], q[1]))
	if p.size() > 1 and p[0] == p[-1]: p.remove_at(p.size() - 1)
	return p


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * .5


# The road need not run for the whole block as one OSM way; use its geometric
# pieces. Exclude grade-separated ways, driveways, paths and road-end guesses.
static func _segments(roads: Array, district: Rect2, width_of: Callable) -> Array:
	var result := []
	for i in roads.size():
		var r: Array = roads[i]
		if r[0] not in STREET or (r.size() > 3 and r[3] != ""): continue
		var p := _points(r[1])
		# A closed road/path is a polyline too. Do not lose its last segment.
		if r[1].size() > 2 and r[1][0] == r[1][-1]: p.append(p[0])
		var half := float(width_of.call(r)) / 2.0
		if not is_finite(half) or half <= 0.0: continue
		for k in range(p.size() - 1):
			var a := p[k]
			var b := p[k + 1]
			if a.distance_to(b) < 1.0: continue
			if not Rect2(a, Vector2.ZERO).expand(b).grow(MAX_SETBACK + half).intersects(district): continue
			var u := a.direction_to(b)
			result.append({a = a, b = b, u = u, half = half, road = i})
	return result


static func _face(poly: PackedVector2Array, segments: Array) -> Dictionary:
	var best := {}
	var best_cost := INF
	for k in poly.size():
		var a := poly[k]
		var b := poly[(k + 1) % poly.size()]
		var mid := (a + b) * .5
		var length := a.distance_to(b)
		if length < MIN_FACE: continue
		var u := a.direction_to(b)
		for s in segments:
			var ru: Vector2 = s.u
			if absf(ru.dot(u)) < .97: continue
			var r0: Vector2 = s.a
			var rl: float = r0.distance_to(s.b)
			var lo := minf((a - r0).dot(ru), (b - r0).dot(ru))
			var hi := maxf((a - r0).dot(ru), (b - r0).dot(ru))
			var overlap := minf(rl, hi) - maxf(0, lo)
			if overlap < maxf(MIN_FACE, length * .65): continue
			var n := ru.orthogonal()
			if (mid - r0).dot(n) < 0: n = -n
			var d0 := (a - r0).dot(n) - float(s.half)
			var d1 := (b - r0).dot(n) - float(s.half)
			if minf(d0, d1) < .25 or maxf(d0, d1) > MAX_SETBACK: continue
			# Road must be on the exterior side of this actual footprint edge.
			if not Geometry2D.is_point_in_polygon(mid + n * .25, poly): continue
			if Geometry2D.is_point_in_polygon(mid - n * .25, poly): continue
			var setback := (d0 + d1) * .5
			var cost := setback - minf(length, 24.0) * .02
			if cost < best_cost:
				best_cost = cost
				best = {a = a, b = b, u = u, n = n, setback = setback, road = s.road}
	return best


static func _adjacent(a: Dictionary, b: Dictionary) -> bool:
	var u: Vector2 = a.u
	var n: Vector2 = a.n
	if absf(u.dot(b.u)) < .97 or n.dot(b.n) < .97: return false
	var origin: Vector2 = a.a
	var a1: float = (a.b - origin).dot(u)
	var b0: float = (b.a - origin).dot(u)
	var b1: float = (b.b - origin).dot(u)
	# Similar frontage line, not merely two buildings near the same street.
	if maxf(absf((b.a - origin).dot(n)), absf((b.b - origin).dot(n))) > MAX_STEP: return false
	var alo := minf(0, a1)
	var ahi := maxf(0, a1)
	var blo := minf(b0, b1)
	var bhi := maxf(b0, b1)
	var gap := maxf(blo - ahi, alo - bhi)
	var overlap := minf(ahi, bhi) - maxf(alo, blo)
	return gap <= MAX_GAP and overlap <= .5


static func inspect(buildings: Array, roads: Array, district: Rect2, width_of: Callable) -> Dictionary:
	var result := {rows = {}, groups = [], skipped = ""}
	if not district.has_area(): return result
	if maxf(district.size.x, district.size.y) > MAX_EXTENT:
		result.skipped = "district over 650 m"; return result
	var segments := _segments(roads, district, width_of)
	var faces: Array[Dictionary] = []
	for i in buildings.size():
		var b: Array = buildings[i]
		if b[0] not in FRONTAGE_KINDS: continue
		# Any explicit land-use/house-purpose or hand-authored building edit
		# wins over the experiment. Known flats are still useful evidence.
		if b.size() > 3 and String(b[3]) in ["villa", "linked", "row", "barn", "shed", "garage"]: continue
		if b.size() > 4 and b[4] is Dictionary and not b[4].is_empty(): continue
		var p := _points(b[1])
		if p.size() < 3 or _area(p) < MIN_AREA: continue
		if not Array(p).all(func(q: Vector2) -> bool: return q.is_finite() and district.has_point(q)): continue
		if Geometry2D.triangulate_polygon(p).is_empty(): continue
		var f := _face(p, segments)
		if f.is_empty(): continue
		f.index = i
		f.levels = int(b[2]) if b.size() > 2 else 0
		f.kind = b[0]
		faces.append(f)
		if faces.size() > MAX_BUILDINGS:
			result.skipped = "over 800 frontage candidates"; return result
	var neighbours := []
	for i in faces.size(): neighbours.append([])
	for i in faces.size():
		for j in range(i + 1, faces.size()):
			if _adjacent(faces[i], faces[j]) and _adjacent(faces[j], faces[i]):
				neighbours[i].append(j)
				neighbours[j].append(i)
	var visited := {}
	for i in faces.size():
		if visited.has(i): continue
		var todo := [i]
		visited[i] = true
		var group := []
		while not todo.is_empty():
			var v: int = todo.pop_back()
			group.append(v)
			for j in neighbours[v]:
				if not visited.has(j): visited[j] = true; todo.append(j)
		if group.size() < 3: continue  # never infer an urban row from one or two houses
		group.sort()
		var mapped_levels := []
		var span := 0.0
		var indices := []
		for v in group:
			var f: Dictionary = faces[v]
			indices.append(f.index)
			span += f.a.distance_to(f.b)
			if f.levels > 0: mapped_levels.append(f.levels)
		if span < 24.0: continue
		mapped_levels.sort()
		# A neutral three-floor candidate for this deliberately urban slice.
		# Prefer a local, consistent observed count when at least two exist.
		var suggested := 3
		var basis := "neutral_experiment"
		if mapped_levels.size() >= 2 and mapped_levels[0] >= 2 and mapped_levels[-1] <= 6 and mapped_levels[-1] - mapped_levels[0] <= 2:
			suggested = mapped_levels[(mapped_levels.size() - 1) / 2]
			basis = "nearby_mapped_levels"
		result.groups.append({indices = indices, front_m = span, known_levels = mapped_levels})
		for v in group:
			var f: Dictionary = faces[v].duplicate()
			f.group = result.groups.size() - 1
			f.suggested_levels = suggested if f.levels <= 0 and f.kind in UNKNOWN_FLOOR_KINDS else 0
			f.level_basis = "mapped" if f.levels > 0 else basis if f.suggested_levels > 0 else "unchanged"
			result.rows[f.index] = f
	return result


# A distinct operation from frontage adjacency. Only exact, whole shared
# edges of rectangular footprints are evidence for the joined-roof experiment.
# A one-centimetre alley, partial overlap, duplicate footprint or T junction
# is intentionally NOT a shared wall. Input contains final/stable candidates.
static func rectangle(p: PackedVector2Array) -> bool:
	if p.size() != 4: return false
	for i in 4:
		var a := p[(i + 1) % 4] - p[i]
		var b := p[(i + 2) % 4] - p[(i + 1) % 4]
		if a.length() < 3.0 or absf(a.normalized().dot(b.normalized())) > .001: return false
	return true


static func edge_key(a: Vector2, b: Vector2) -> Vector4:
	if a.x > b.x or (a.x == b.x and a.y > b.y): return Vector4(b.x, b.y, a.x, a.y)
	return Vector4(a.x, a.y, b.x, b.y)


static func shared_walls(candidates: Dictionary) -> Dictionary:
	var edges := {}
	var contacts := {}
	for id in candidates:
		var item: Dictionary = candidates[id]
		var p: PackedVector2Array = item.poly
		if not rectangle(p): continue
		for i in 4:
			var a := p[i]
			var b := p[(i + 1) % 4]
			var n := (b - a).normalized().orthogonal()
			if Geometry2D.is_point_in_polygon((a + b) * .5 + n * .1, p): n = -n
			var key := edge_key(a, b)
			edges.get_or_add(key, []).append({id = id, edge = i, normal = n, group = item.group})
	for key in edges:
		var pair: Array = edges[key]
		if pair.size() != 2: continue
		var a: Dictionary = pair[0]
		var b: Dictionary = pair[1]
		if a.id == b.id or a.group != b.group or a.normal.dot(b.normal) > -.999: continue
		contacts.get_or_add(a.id, {})[a.edge] = b.id
		contacts.get_or_add(b.id, {})[b.edge] = a.id
	return contacts


# A bounded extension of an existing polygon, not an inferred pavement
# network. Require one straight yard edge spanning the whole facade and a
# real 0.10–1.00 m gap. The polygon must lie towards the street.
static func narrow_strip(front: Dictionary, yard: PackedVector2Array) -> PackedVector2Array:
	if yard.size() < 3: return PackedVector2Array()
	var a: Vector2 = front.a
	var b: Vector2 = front.b
	var u := a.direction_to(b)
	var n := u.orthogonal()
	if n.dot(front.n) > 0.0: n = -n
	var length := a.distance_to(b)
	for i in yard.size():
		var p := yard[i] - a
		var q := yard[(i + 1) % yard.size()] - a
		var lo := minf(p.dot(u), q.dot(u))
		var hi := maxf(p.dot(u), q.dot(u))
		var d0 := p.dot(n)
		var d1 := q.dot(n)
		if lo > .001 or hi < length - .001 or minf(d0, d1) < .099 or maxf(d0, d1) > 1.001 or absf(d0 - d1) > .02: continue
		var da := lerpf(d0, d1, -p.dot(u) / (q - p).dot(u))
		var db := lerpf(d0, d1, (length - p.dot(u)) / (q - p).dot(u))
		var c := b + n * db
		var d := a + n * da
		if not Geometry2D.is_point_in_polygon(d.lerp(c, .5) + n * .05, yard): continue
		return PackedVector2Array([a, b, c, d])
	return PackedVector2Array()
