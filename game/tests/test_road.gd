extends SceneTree
# The roads Kalmar - Växjö - Moheda - Vrigstad - Jönköping and Moheda - Värnamo - Jönköping, and Värnamo - Växjö (D-037, D-038): one unbroken road through all its squares of map, everything that goes over a side goes on at the same point and height; driven
# at 90 km/h over the first sides, each square is built on the thread and in place before one gets there, no frame stalls, and one's own car gets over.
# godot --headless --script tests/test_road.gd (project imported once). The other end: test_road_vrigstad.gd

const Traffic := preload("res://traffic.gd")
const Car := preload("res://car.gd")
const V := 90.0 / 3.6
const MAIN := ["motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "tertiary"]
const CARS := ["motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "tertiary", "unclassified", "residential"]
var bad := 0
var looking := 0.0  # ms the test itself spent in _drawn, not the game's
var drawn := {}  # each piece's centre -> the corners of its roads at its sides
var data := {}  # name -> its json


func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("ok  " if ok else "FAIL ", what)


func _initialize() -> void:
	await process_frame
	await _run()
	print("bad ", bad)
	quit(1 if bad else 0)


func _run() -> void:
	var a := Areas.pieces("moheda")
	var b := Areas.pieces("vrigstad")
	var end: Vector2i = a.keys().filter(func(k: Vector2i) -> bool: return a[k].name == "vrigstad")[0]
	check(b[-end].name == "moheda" and b[-end].o == -a[end].o and is_equal_approx(b[-end].y, -a[end].y), "the road is the same from either end")
	check(Areas.pieces("jokkmokk").size() == 1 and Areas.pieces("salka").size() == 2, "other places are as they were")
	_paper_rails(a)
	for k in a: data[a[k].name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a[k].name))
	_sides(a)
	var city: Vector2 = a[a.keys().filter(func(k: Vector2i) -> bool: return a[k].name == "jonkoping")[0]].o
	var g := _net(a)
	var way := _way(g, Vector2(-850, 300), city)
	var len_ := func(p: PackedVector2Array) -> float: return WorldGenerator._length(p) / 1000.0
	check(way.size() > 0 and way[-1].distance_to(city) < 300.0, "one road all the way to Jönköping")
	print("%.1f km to Vrigstad, %.1f km all the way" % [len_.call(_way(g, Vector2(-850, 300), a[end].o)), len_.call(way)])
	check(len_.call(way) > 50.0 and len_.call(way) < 62.0, "and as long as it should be")
	check(absf(len_.call(_way(g, city, Vector2(-850, 300))) - len_.call(way)) < 4.0, "and back, on the other carriageway (%.1f km)" % len_.call(_way(g, city, Vector2(-850, 300))))
	var town: Vector2 = a[a.keys().filter(func(k: Vector2i) -> bool: return a[k].name == "vaxjo")[0]].o
	var south := _way(g, Vector2(-850, 300), town)
	check(south.size() > 0 and south[-1].distance_to(town) < 300.0, "and one to Växjö")
	check(len_.call(south) > 17.0 and len_.call(south) < 24.0 and absf(len_.call(_way(g, town, Vector2(-850, 300))) - len_.call(south)) < 2.0, "there and back (%.1f and %.1f km)" % [len_.call(south), len_.call(_way(g, town, Vector2(-850, 300)))])
	var coast: Vector2 = a[a.keys().filter(func(k: Vector2i) -> bool: return a[k].name == "kalmar")[0]].o
	var east := _way(g, town, coast)
	check(east.size() > 0 and east[-1].distance_to(coast) < 300.0, "and one on to Kalmar")
	check(len_.call(east) > 36.0 and len_.call(east) < 50.0 and absf(len_.call(_way(g, coast, town)) - len_.call(east)) < 3.0, "there and back (%.1f and %.1f km)" % [len_.call(east), len_.call(_way(g, coast, town))])
	var lagan: Vector2 = a[a.keys().filter(func(k: Vector2i) -> bool: return a[k].name == "varnamo")[0]].o
	var west := _way(g, Vector2(-850, 300), lagan)
	check(west.size() > 0 and west[-1].distance_to(lagan) < 300.0, "and one to Värnamo")
	check(len_.call(west) > 34.0 and len_.call(west) < 46.0 and absf(len_.call(_way(g, lagan, Vector2(-850, 300))) - len_.call(west)) < 3.0, "there and back (%.1f and %.1f km)" % [len_.call(west), len_.call(_way(g, lagan, Vector2(-850, 300)))])
	var north := _way(g, lagan, city)
	check(north.size() > 0 and north[-1].distance_to(city) < 300.0, "and one from Värnamo to Jönköping")
	check(len_.call(north) > 32.0 and len_.call(north) < 50.0 and absf(len_.call(_way(g, city, lagan)) - len_.call(north)) < 4.0, "up the E4, there and back, not round by Moheda (%.1f and %.1f km)" % [len_.call(north), len_.call(_way(g, city, lagan))])
	var across := _way(g, lagan, town)
	check(across.size() > 0 and across[-1].distance_to(town) < 300.0, "and one from Värnamo to Växjö")
	check(len_.call(across) > 42.0 and len_.call(across) < 56.0 and absf(len_.call(_way(g, town, lagan)) - len_.call(across)) < 3.0, "straight on past Alvesta, there and back, not round by Moheda (%.1f and %.1f km)" % [len_.call(across), len_.call(_way(g, town, lagan))])
	var old := _way(g, Vector2(-850, 300), Vector2(8362, 3435)) + _way(g, Vector2(8362, 3435), town)  # and by Ör and road 30, no longer than the one above
	check(len_.call(old) > 17.0 and len_.call(old) < 27.0, "Moheda - Växjö by Ör too (%.1f km)" % len_.call(old))
	var over := {}
	for q in way + south + east + west + north + across + old: for k in a: if maxf(absf(q.x - a[k].o.x), absf(q.y - a[k].o.y)) < a[k].half + 50.0: over[k] = true  # or passes its corner, where one would see the world end without it
	check(a.keys().all(func(k: Vector2i) -> bool: return over.has(k) or a[k].name in ["vk12", "vn03", "vn04", "av04", "ve09"]), "it uses every square but the north half of Nybro, the three Alvesta lies in and Vaggeryd's: %d of %d" % [over.size(), a.size()])
	for n: String in data.keys(): if not n in ["moheda", "mv01", "mv02", "mv03"]: data.erase(n)
	var stop := 0  # driven this far: well into the second square, before the fourth is called for
	while way[stop].y > -4700.0: stop += 1

	var holder := Node3D.new()
	root.add_child(holder)
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.keep_build = true  # for the drawn road (_drawn), let go of once looked at
	w.tile_added.connect(_drawn)
	w.build("moheda")
	check(w.tiles.size() == 1, "only Moheda at the start")
	var gone := 0.0
	var i := 0
	var t = Traffic.new(w)
	w.tile_added.connect(t.add_tile)
	var map := Map.new()
	root.add_child(map)
	map.setup(w, false)
	w.tile_added.connect(map.add_tile)
	t.busy = 4.0  # so that some come by, whatever the dice say
	check(t.joints.is_empty() and t.ends.size() > 0, "Moheda's streets are cut at the side")
	var worst := 0.0
	var last := Time.get_ticks_usec()
	looking = 0.0
	var frames := 0
	var n := 1
	var waits := 0
	var met := {}  # cars that came by, by the piece they did it in
	var near := {}  # car -> how far off it was when it came
	var off := 0
	while i < stop:
		var p := way[i].move_toward(way[i + 1], gone)
		if frames % 30 == 0: w.update_stream(p, WorldView.DRIVE_AT)
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0 - looking
		looking = 0.0
		last = now
		frames += 1
		worst = maxf(worst, ms)
		if w.tiles.size() > n and not w._adding:
			n = w.tiles.size()
			print("%s in place with %.0f m to go to it" % [a[w.tiles[-1].k].name, w._dist(w.tiles[-1].k, p)])
		if not w.inside(p.x, p.y): waits += 1; continue  # the car stands at the end of the map until there is more
		var dt := ms / 1000.0 * (1.0 if w._job or w._adding else 10.0)  # in real time while a piece is on its way
		gone += V * dt
		map.tick(false, p.x, p.y, 0.0, 0.0, 0.0)
		t.tick(minf(dt, .2), Vector3(p.x, 0, p.y), false, true)
		for c in t.cars:
			var d: float = c.pos.distance_to(p)
			if not near.has(c.player.get_instance_id()) and t._open(c): near[c.player.get_instance_id()] = d
			if d < 15.0: met[[w._at(p.x, p.y).o, c.player.get_instance_id()]] = true
			var at: Dictionary = w._at(c.pos.x, c.pos.y)
			if d < 300.0 and not c.has("pump") and frames % 20 == 0 and not at.gen.near_road(c.pos.x - at.o.x, c.pos.y - at.o.y, 6.0): off += 1
		while i < stop and gone >= way[i].distance_to(way[i + 1]):
			gone -= way[i].distance_to(way[i + 1])
			i += 1
	print("worst frame %.1f ms of %d (headless: script time only, no drawing), %d MB" % [worst, frames, OS.get_static_memory_usage() / 1048576])
	check(not map.far.is_empty() and map.far.cover[0].get_width() > 1000, "the paper map's road sheet has its woods and lakes")
	check(waits == 0, "no waiting for the next piece (%d frames)" % waits)
	check(worst < 100.0, "no frame stalls")  # 28 ms alone, 58 with two other tests running
	var by := {}
	for k in met: by[k[0]] = by.get(k[0], 0) + 1
	print("cars met: ", by, ", those on open road came %.0f m off at the nearest" % near.values().reduce(func(a, b): return minf(a, b), INF))
	check(t.joints.size() > 10, "the streets are one net over the sides (%d joints)" % t.joints.size())
	check(met.size() > 2, "one meets cars between the towns")
	check(off == 0, "the cars keep to the roads (%d)" % off)
	t.free()
	check(map.names.any(func(q: Array) -> bool: return q[0] == "Lammhult") and map.names.any(func(q: Array) -> bool: return q[0] == "Moheda"), "towns and villages are on the paper map")
	check(map.refs.any(func(q: Array) -> bool: return q[0] == "126"), "and the roads' numbers")
	map.free()
	for q: Array in [[Vector2i(0, 0), Vector2i(0, -1)], [Vector2i(0, -1), Vector2i(0, -2)], [Vector2i(0, -2), Vector2i(1, -2)]]:
		for k in q: await w.load_at(a[k].o)
		_seam(w, a[q[0]], a[q[1]])
	_car(w, way, [a[Vector2i(0, 0)], a[Vector2i(0, -1)], a[Vector2i(0, -2)]])
	w.close()


func _roads(D: Dictionary, P: Dictionary) -> Array:  # [road, the parts of it inside its square, in the world's metres]
	var h: float = P.half
	var square := PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)])
	return D.r.filter(func(r: Array) -> bool: return r[0] in CARS).map(func(r: Array) -> Array:
		return [r, Geometry2D.intersect_polyline_with_polygon(WorldGenerator.pts(r[1]), square).map(func(p: PackedVector2Array) -> PackedVector2Array: return Transform2D(0, P.o) * p)])


func _over(P: Dictionary, side: Array) -> Array:  # [where, its road] for each road that goes over that side of a square (Areas.beside)
	var out := []
	var u := Vector2(absf(side[0].y), absf(side[0].x))
	for r: Array in _roads(data[P.name], P):
		for p: PackedVector2Array in r[1]:
			for q in [p[0], p[-1]]:
				if absf((q - P.o).dot(side[0]) - P.half) < .02 and (q - P.o).dot(u) > side[1] + .5 and (q - P.o).dot(u) < side[2] - .5: out.append([q, r[0]])
	return out


func _sides(a: Dictionary) -> void:  # in the data: the same roads over each side, and the same ground
	var roads := 0
	var off := 0.0
	var alone := []
	var ground := 0.0
	for k: Vector2i in a:
		for side: Array in Areas.beside(a, k):
			var P: Dictionary = a[k]
			var next: Dictionary = {}
			for j: Vector2i in a: if j != k and absf((a[j].o - P.o).dot(side[0]) - P.half - a[j].half) < 1.0 and is_equal_approx((a[j].o - P.o).dot(Vector2(absf(side[0].y), absf(side[0].x))) - a[j].half, side[1]): next = a[j]
			var there := _over(next, _side(next, P))
			for q: Array in _over(P, side):
				var d := INF
				for o: Array in there: d = minf(d, o[0].distance_to(q[0]))
				roads += 1
				if d < 5.0: off = maxf(off, d)
				else: alone.append("%s %s %s" % [P.name, q[1][0], q[0]])
			var u := Vector2(absf(side[0].y), absf(side[0].x))
			for s in range(int(maxf(side[1], -P.half)) + 10, int(minf(side[2], P.half)) - 10, 5):
				var at: Vector2 = P.o + side[0] * P.half + u * s
				ground = maxf(ground, absf(_ground(P, at) + P.y - _ground(next, at) - next.y))
	check(alone.is_empty(), "every road goes on over the side: %d, not %s" % [roads, alone])
	check(off < 1.0, "at the same point (%.2f m)" % off)
	check(ground < .25, "and so does the ground (%.2f m)" % ground)


func _ground(P: Dictionary, at: Vector2) -> float:
	var H: Dictionary = data[P.name].height
	var q: Vector2 = (at - P.o - Vector2(H.x0, H.x0)) / H.step
	var i := Vector2i(q.floor()).clampi(0, H.n - 2)
	var f := q - Vector2(i)
	var h := func(x: int, z: int) -> float: return H.dm[(i.y + z) * H.n + i.x + x] / 10.0
	return lerpf(lerpf(h.call(0, 0), h.call(1, 0), f.x), lerpf(h.call(0, 1), h.call(1, 1), f.x), f.y)


func _side(P: Dictionary, next: Dictionary) -> Array: return Areas.beside({Vector2i.ZERO: P, Vector2i.ONE: next}, Vector2i.ZERO)[0]


func _drawn(t: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	drawn[t.o] = PackedVector3Array()
	for m in t.gen.out.meshes: if m.cls == WorldGenerator.ROAD: for v: Vector3 in m.verts: if absf(maxf(absf(v.x), absf(v.z)) - t.half) < .05: drawn[t.o].append(v + Vector3(t.o.x, t.y, t.o.y))
	var hit := []  # the railway's wires go in under a bridge over the track, not through it
	for b in t.gen.decks: for j in b[0].size() - 1:
		var near := Rect2(b[0][j], Vector2.ZERO).expand(b[0][j + 1]).grow(b[1])
		for l in t.gen.out.lines: for v: Vector3 in l.verts:
			var at := Vector2(v.x, v.z)
			if near.has_point(at) and WorldGenerator.seg_dist(at, b[0][j], b[0][j + 1]) <= b[1] and absf(v.y - b[2].call(at) - .3) < .9: hit.append(at)
	if t.gen.terrain.rails.size(): check(hit.is_empty(), "no wire goes through a bridge %s" % [hit.slice(0, 4)])
	t.gen.release_build_buffers()
	looking += (Time.get_ticks_usec() - t0) / 1000.0


func _seam(w: WorldView, P: Dictionary, next: Dictionary) -> void:  # as built: road and ground on both sides of the one between two squares
	var side := _side(P, next)
	var s: Vector2 = side[0]
	var u := Vector2(absf(s.y), absf(s.x))
	var where := "%s to %s: " % [P.name, next.name]
	var at_road := []
	for q: Array in _over(P, side):
		var step := 0.0
		for d in range(-2, 3): step = maxf(step, absf(w.walk_height(q[0].x + u.x * d + s.x * .02, q[0].y + u.y * d + s.y * .02) - w.walk_height(q[0].x + u.x * d - s.x * .02, q[0].y + u.y * d - s.y * .02)))
		at_road.append(q[0].dot(u))
		var counted: bool = q[1].size() > 8
		check(step < (.06 if counted else .2), where + "the %s road meets at %s (%.3f m)" % [q[1][0], q[0], step])
		if not counted: continue
		var wide := []
		for o: Dictionary in [P, next]:
			var edge := [INF, -INF]
			for v: Vector3 in drawn[o.o]:
				var p := Vector2(v.x, v.z)
				if absf((p - P.o).dot(s) - P.half) < .05 and absf((p - q[0]).dot(u)) < 8.0: edge = [minf(edge[0], p.dot(u)), maxf(edge[1], p.dot(u))]
			wide.append(edge)
		check(absf(wide[0][0] - wide[1][0]) < .2 and absf(wide[0][1] - wide[1][1]) < .2, where + "as wide on both sides (%s)" % [wide])
	var gen := func(o: Dictionary) -> WorldGenerator: return w.tiles.filter(func(t: Dictionary) -> bool: return t.o == o.o)[0].gen
	# not by the corners, where one square ends and sees less of the land than the other (generator.gd _find_city)
	var apart := range(int(maxf(side[1], -P.half)) + 250, int(minf(side[2], P.half)) - 250).filter(func(i: int) -> bool:
		var q: Vector2 = P.o + s * P.half + u * i
		return gen.call(P).in_city(q - P.o) != gen.call(next).in_city(q - next.o))
	check(apart.size() < 5, where + "a town's laid ground goes on over the side (%d m apart)" % apart.size())
	var worst := 0.0
	var worst_at := 0.0
	for i in range(int(maxf(side[1], -P.half)) + 5, int(minf(side[2], P.half)) - 5):
		var q: Vector2 = P.o + s * P.half + u * i
		if not (w.near_water(q - s) + w.near_water(q + s)).is_empty(): continue  # a bank or a bed, shaped by each piece for itself
		var step := absf(w.height(q.x + s.x * .02, q.y + s.y * .02) - w.height(q.x - s.x * .02, q.y - s.y * .02))
		if step > worst: worst = step; worst_at = q.dot(u)
	check(worst < .6, where + "the ground meets (worst step %.2f m, %.0f m from a road)" % [worst, at_road.map(func(x: float) -> float: return absf(x - worst_at)).min() if at_road else -1.0])  # .5: beside Torpsbruksvägen, which has room for a sidewalk on the town's side only


func _car(w: WorldView, way: PackedVector2Array, squares: Array) -> void:  # one's own car, steered along the right-hand lane out of each square
	var t = Traffic.new(w)
	t.near = INF
	var car = Car.new(w, t)
	for P: Dictionary in squares:
		var into := func(q: Vector2) -> float: return P.half - maxf(absf(q.x - P.o.x), absf(q.y - P.o.y))
		var i := way.size() - 1
		while into.call(way[i]) < 40.0: i -= 1
		var lane := func(k: int) -> Vector2:
			var f := (way[k + 1] - way[k]).normalized()
			return Vector2(-f.y, f.x) * 2.0
		var f: Vector2 = (way[i + 1] - way[i]).normalized()
		var at: Vector2 = way[i] + lane.call(i)
		car.put([at.x, at.y, atan2(f.x, f.y)])
		check(car.c.pos.is_equal_approx(at), "the car stands on the road in %s" % P.name)
		car.get_in()
		var off := 0.0
		for n in 900:
			while i < way.size() - 2 and (way[i + 1].distance_to(car.c.pos) < 12.0 or (way[i + 1] - way[i]).dot(way[i + 1] + lane.call(i) - car.c.pos) < 0.0): i += 1
			var to: Vector2 = way[i + 1] + lane.call(i) - car.c.pos
			car.gas = 1.0 if car.c.speed < 14.0 else 0.0
			car.turn = clampf(wrapf(to.angle_to(Vector2.DOWN) - car.c.yaw, -PI, PI) * 4.0, -1.0, 1.0)
			car.drive(1.0 / 30.0)
			t._pose(car.c, t.hubs[car.TYPE], 1.0 / 30.0, 0.0, 0.0)
			off = maxf(off, absf(car.c.road.origin.y - w.walk_height(car.c.pos.x, car.c.pos.y)))
			if into.call(car.c.pos) < -60.0: break
		check(into.call(car.c.pos) < -60.0, "the car drives out of it (to %s)" % car.c.pos)
		check(off < .3, "on the road all the way (%.2f m off it)" % off)


func _way(g: AStar2D, from: Vector2, to: Vector2) -> PackedVector2Array: return g.get_point_path(g.get_closest_point(from), g.get_closest_point(to))


func _paper_rails(a: Dictionary) -> void:  # on the paper map a railway ends well inside a square, at the sheet's edge or on another one (tools/rail_links.py)
	var M: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/road_map.json"))
	var lines := M.ways.filter(func(w: Array) -> bool: return w[0] == "rail").map(func(w: Array) -> PackedVector2Array: return WorldGenerator.pts(w[2])) as Array
	var sheet := Rect2(M.cover.x0, M.cover.z0, M.cover.n * M.cover.step, 1700 * M.cover.step).grow(-150.0)
	var loose := []
	for p: PackedVector2Array in lines: for q: Vector2 in [p[0], p[-1]]:
		if not sheet.has_point(q) or a.values().any(func(s: Dictionary) -> bool: return maxf(absf(q.x - s.o.x), absf(q.y - s.o.y)) < s.half - 45.0): continue
		if not lines.any(func(o: PackedVector2Array) -> bool: return o != p and q in o): loose.append(q)
	check(lines.size() > 50 and loose.is_empty(), "no railway on the paper map ends nowhere %s" % [loose])


func _net(a: Dictionary) -> AStar2D:  # roads 126, 30, 738, 25, 27 and the E4, from the data's own roads
	var g := AStar2D.new()
	var ids := {}
	var ends := []
	for k: Vector2i in a:
		for r: Array in _roads(data[a[k].name], a[k]):
			if not r[0][0] in MAIN: continue
			var one := WorldGenerator.one_way(r[0])
			var whole := WorldGenerator.pts(r[0][1])
			for p: PackedVector2Array in r[1]:
				var was := -1
				if one and _backwards(p, Transform2D(0, a[k].o) * whole): p.reverse()
				for i in p.size():
					var key := Vector2i((p[i] * 10.0).round())
					var side: bool = absf(maxf(absf(p[i].x - a[k].o.x), absf(p[i].y - a[k].o.y)) - a[k].half) < .01
					if side: for e: Array in ends: if e[0].distance_to(p[i]) < 1.0: key = e[1]
					if not ids.has(key): ids[key] = ids.size(); g.add_point(ids[key], p[i])
					if side: ends.append([p[i], key])
					if was >= 0 and was != ids[key]: g.connect_points(was, ids[key], not one)
					was = ids[key]
	return g


func _backwards(part: PackedVector2Array, whole: PackedVector2Array) -> bool:  # Clipper may turn a line round
	var mid := (part[0] + part[1]) / 2.0
	for i in whole.size() - 1:
		if Geometry2D.get_closest_point_to_segment(mid, whole[i], whole[i + 1]).distance_to(mid) < .05: return (part[1] - part[0]).dot(whole[i + 1] - whole[i]) < 0.0
	return false
