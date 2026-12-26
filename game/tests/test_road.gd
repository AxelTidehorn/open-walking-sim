extends SceneTree
# The road Moheda - Hjälmseryd - Vrigstad (D-037): driven at 80 km/h, each piece is built on the thread and in place before one gets there, no
# frame stalls, the road and the ground meet at both seams, and nothing of a piece is drawn over the next.
# godot --headless --script tests/test_road.gd (project imported once)

const Traffic := preload("res://traffic.gd")
const Car := preload("res://car.gd")
const V := 80.0 / 3.6
var bad := 0
var looking := 0.0  # ms the test itself spent in _drawn, not the game's
var drawn := {}  # each piece's centre -> the corners of its roads at its south and north sides


func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("ok  " if ok else "FAIL ", what)


func _initialize() -> void:
	var a := Areas.pieces("moheda")
	var b := Areas.pieces("vrigstad")
	var there: Dictionary = a[Vector2i(0, -2)]
	var back: Dictionary = b[Vector2i(0, 2)]
	check(there.name == "vrigstad" and back.name == "moheda" and there.o == -back.o and is_equal_approx(there.y, -back.y), "the road is the same from either end")
	check(Areas.pieces("jokkmokk").size() == 1 and Areas.pieces("salka").size() == 2, "other places are as they were")
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.keep_build = true  # for the drawn road (_drawn), let go of once looked at
	w.tile_added.connect(_drawn)
	w.build("moheda")
	check(w.tiles.size() == 1, "only Moheda at the start")
	var way := _way(w, a)
	check(way.size() > 100, "a road all the way: %d points" % way.size())
	var len_ := 0.0
	for i in way.size() - 1: len_ += way[i].distance_to(way[i + 1])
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
	while i < way.size() - 1:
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
			print("piece %d in place with %.0f m to go to it" % [n, w._dist(Vector2i(0, 1 - n), p)])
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
		while i < way.size() - 1 and gone >= way[i].distance_to(way[i + 1]):
			gone -= way[i].distance_to(way[i + 1])
			i += 1
	print("%.1f km, worst frame %.1f ms of %d (headless: script time only, no drawing), %d MB" % [len_ / 1000.0, worst, frames, OS.get_static_memory_usage() / 1048576])
	check(waits == 0, "no waiting for the next piece (%d frames)" % waits)
	check(worst < 100.0, "no frame stalls")  # 28 ms alone, 58 with two other tests running
	var by := {}
	for k in met: by[k[0]] = by.get(k[0], 0) + 1
	print("cars met: ", by, ", those on open road came %.0f m off at the nearest" % near.values().reduce(func(a, b): return minf(a, b), INF))
	check(t.joints.size() == 2, "the streets are one net over both seams (%s)" % [t.joints.keys()])
	check(by.get(a[Vector2i(0, -1)].o, 0) > 1, "one meets cars between the towns")
	check(off == 0, "the cars keep to the roads (%d)" % off)
	t.free()
	check(map.names.map(func(q: Array) -> String: return q[0]) == ["Moheda", "Nya Hjälmseryd", "Vrigstad"], "all three are on the paper map")
	check(map.rails.all(func(q: PackedVector2Array) -> bool: return q[0].y > -1300.1 and q[-1].y > -1300.1), "Moheda's railway stops at the side on it")
	map.free()
	check(w.tiles.size() == 3 or w.tiles.size() == 2, "Vrigstad is there")
	for tile: Dictionary in w.tiles:
		for g: Array in Areas.SIGNPOSTS.get(w.avail[tile.k].name, []): check(tile.gen.traffic_signs.has(g[0] + " " + g[3]), "%s has a sign to %s" % [w.avail[tile.k].name, g[3]])
	await w.load_at(a[Vector2i(0, -1)].o)
	for s in [[a[Vector2i(0, 0)], a[Vector2i(0, -1)]], [a[Vector2i(0, -1)], there]]: _seam(w, s[0], s[1], way)
	_car(w, way, [a[Vector2i(0, 0)].o.y - a[Vector2i(0, 0)].half, there.o.y + there.half])
	w.close()
	print("bad ", bad)
	quit(1 if bad else 0)


func _drawn(t: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	drawn[t.o] = PackedVector3Array()
	for m in t.gen.out.meshes: if m.cls == WorldGenerator.ROAD: for v: Vector3 in m.verts: if absf(absf(v.z) - t.half) < .05: drawn[t.o].append(v)
	t.gen.release_build_buffers()
	looking += (Time.get_ticks_usec() - t0) / 1000.0


func _seam(w: WorldView, near: Dictionary, next: Dictionary, way: PackedVector2Array) -> void:
	var z: float = near.o.y - near.half
	check(is_equal_approx(z, next.o.y + next.half), "%s and %s share a side" % [near.name, next.name])
	var x := 0.0
	for i in way.size() - 1: if (way[i].y - z) * (way[i + 1].y - z) <= 0.0 and way[i].y != way[i + 1].y: x = lerpf(way[i].x, way[i + 1].x, (z - way[i].y) / (way[i + 1].y - way[i].y))
	var on_road := 0.0
	for d in range(-3, 4): on_road = maxf(on_road, absf(w.walk_height(x + d, z + .02) - w.walk_height(x + d, z - .02)))
	check(on_road < .06, "%s to %s: the road meets within 6 cm (%.3f m)" % [near.name, next.name, on_road])
	var sides := []  # [west, east] edge of the drawn road at the seam, in each piece
	for P in [near, next]:
		var edge := [INF, -INF]
		for v: Vector3 in drawn[P.o]:
			if absf(v.z + P.o.y - z) > .05 or absf(v.x + P.o.x - x) > 6.0: continue
			edge = [minf(edge[0], v.x + P.o.x), maxf(edge[1], v.x + P.o.x)]
		sides.append(edge)
	check(absf(sides[0][0] - sides[1][0]) < .2 and absf(sides[0][1] - sides[1][1]) < .2, "%s to %s: as wide on both sides (%s)" % [near.name, next.name, sides])
	var step := 0.0
	var at := 0.0
	var from := maxf(near.o.x - near.half, next.o.x - next.half) + 5.0
	while from < minf(near.o.x + near.half, next.o.x + next.half) - 5.0:
		var s := absf(w.height(from, z + .02) - w.height(from, z - .02))
		var wet := w.near_water(Vector2(from, z - 1.0)) + w.near_water(Vector2(from, z + 1.0))  # a bank or a bed, shaped by each piece for itself; so is a road's verge, whose width may differ (.36 m at Vrigstad)
		if s > step and wet.is_empty(): step = s; at = from
		from += 1.0
	check(step < .5, "%s to %s: the ground beside it meets (worst step %.2f m, %.0f m from the road)" % [near.name, next.name, step, at - x])


func _car(w: WorldView, way: PackedVector2Array, sides: Array) -> void:  # one's own car, steered along the right-hand lane over both seams
	var t = Traffic.new(w)
	t.near = INF
	var car = Car.new(w, t)
	for z: float in sides:
		var i := 0
		while way[i + 1].y > z + 40.0: i += 1
		var lane := func(k: int) -> Vector2:
			var f := (way[k + 1] - way[k]).normalized()
			return Vector2(-f.y, f.x) * 2.0
		var f: Vector2 = (way[i + 1] - way[i]).normalized()
		var at: Vector2 = way[i] + f * ((z + 40.0 - way[i].y) / f.y) + lane.call(i)
		car.put([at.x, at.y, atan2(f.x, f.y)])
		check(car.c.pos.is_equal_approx(at), "the car stands on the road before the side at %.0f" % z)
		car.get_in()
		var off := 0.0
		for n in 600:
			while i < way.size() - 2 and way[i + 1].distance_to(car.c.pos) < 12.0 or way[i + 1].y > car.c.pos.y: i += 1
			var to: Vector2 = way[i + 1] + lane.call(i) - car.c.pos
			car.gas = 1.0 if car.c.speed < 14.0 else 0.0
			car.turn = clampf(wrapf(to.angle_to(Vector2.DOWN) - car.c.yaw, -PI, PI) * 4.0, -1.0, 1.0)
			car.drive(1.0 / 30.0)
			t._pose(car.c, t.hubs[car.TYPE], 1.0 / 30.0, 0.0, 0.0)
			off = maxf(off, absf(car.c.road.origin.y - w.walk_height(car.c.pos.x, car.c.pos.y)))
			if car.c.pos.y < z - 60.0: break
		check(car.c.pos.y < z - 60.0, "the car drives over it (to %s)" % car.c.pos)
		check(off < .3, "on the road all the way (%.2f m off it)" % off)


func _way(w: WorldView, a: Dictionary) -> PackedVector2Array:  # the road from Moheda's middle to Vrigstad's: the shortest way over the drawn streets' own points
	var g := AStar2D.new()
	var ids := {}
	for k: Vector2i in a:
		var P: Dictionary = a[k]
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % P.name))
		for r in D.r:
			if not r[0] in ["primary", "secondary", "tertiary", "unclassified", "residential"]: continue
			var was := -1
			var from := Vector2.INF
			for q in r[1]:
				var p: Vector2 = Vector2(q[0], q[1])
				if from.is_finite():
					var edge := Vector2.INF  # cut at the square's side, where the next piece's road takes over
					for s: float in [-P.half, P.half]: if (from.y - s) * (p.y - s) < 0.0: edge = from.lerp(p, (s - from.y) / (p.y - from.y))
					if edge.is_finite():
						var e := _id(g, ids, edge + P.o, 1.0)
						if absf(from.y) < P.half: g.connect_points(was, e)
						elif absf(p.y) < P.half: g.connect_points(e, _id(g, ids, p + P.o, .1))
						was = _id(g, ids, p + P.o, .1)
						from = p
						continue
				var id := _id(g, ids, p + P.o, .1)
				if was >= 0 and absf(p.y) < P.half and absf(from.y) < P.half and was != id: g.connect_points(was, id)
				was = id
				from = p
	return g.get_point_path(g.get_closest_point(Vector2(w.spawn.x, w.spawn.y)), g.get_closest_point(a[Vector2i(0, -2)].o))


func _id(g: AStar2D, ids: Dictionary, p: Vector2, near: float) -> int:
	var k := Vector2i((p / near).round())
	for d in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if ids.has([near, k + d]): return ids[[near, k + d]]
	ids[[near, k]] = g.get_point_count()
	g.add_point(ids[[near, k]], p)
	return ids[[near, k]]
