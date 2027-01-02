extends SceneTree
# A road has an even line of its own and the ground gives way to it (terrain.gd _grade): no washboard, no step where OSM breaks the road or a drive joins it.
# godot --headless --script tests/test_grade.gd [-- place ..]
const LIMIT := {primary = .05, secondary = .05, tertiary = .08}  # m, the most the wheel track may leave a straight line over 10 m
const LEAN := .12  # m, the most a main road's edges may lie over or under its middle: two carriageways side by side, or a street close by, must not pull each other down
var bad := 0


func _initialize() -> void:
	await process_frame
	var f := PackedFloat64Array()
	var w := PackedFloat64Array()
	for i in 200: f.append(i * .02 + (.1 if i % 4 < 2 else -.1)); w.append(1.0)
	f[50] = 3.0; w[50] = 1e6
	var g := Terrain.even(f, w, 3e4)
	if absf(g[50] - 3.0) > .001 or absf(g[190] - 3.8) > .05 or absf(g[150] - g[151] * 2.0 + g[152]) > .001: bad += 1; print("FAIL the even line ", g[50], " ", g[190])
	_town_ground()
	_bridges_and_tunnels()
	for place: String in (OS.get_cmdline_user_args() if OS.get_cmdline_user_args() else PackedStringArray(["mv07", "mv10", "vk02", "vk09"])): _place(place)
	print("FAILED" if bad else "PASS")
	quit(1 if bad else 0)


func _flat(wall: bool) -> Dictionary:  # 400 m of ground falling 3 %, lumpy by up to 30 cm; with a 4 m wall down its middle
	var dm := []
	for j in 81: for i in 81: dm.append(roundi(200 + i * 1.5 + (3 if (i * 7 + j * 5) % 4 == 0 else 0) - (40 if wall and i > 40 else 0)))
	return {x0 = -200, step = 5, n = 81, half = 400, dm = dm}


func _town_ground() -> void:  # terrain.gd even_town: a car park lies even, a retaining wall stays one, and what is out in the country is left as measured
	var houses := []
	for x in range(-100, 101, 20): for z in range(-100, 101, 20): houses.append(["house", [[x, z], [x + 8, z], [x + 8, z + 8], [x, z]]])
	for wall in [false, true]:
		var H := _flat(wall)
		var T := Terrain.new(H)
		T.even_town({height = H, b = houses, water = [], areas = [["parking", [[-60, -60], [60, -60], [60, 60], [-60, 60], [-60, -60]]]]}, Callable())
		var worst := 0.0
		for x in range(-45, 46, 5): for z in range(-45, 46, 5): if not wall or absf(x) > 15.0: worst = maxf(worst, absf(T.h0(x - 5, z) + T.h0(x + 5, z) - 2.0 * T.h0(x, z)) / 2.0)
		if worst > .05: bad += 1; print("FAIL a car park with bumps of %.0f cm" % (worst * 100))
		if absf(T.h0(45, 0) - T.h0(-45, 0) - (2.7 - (4.0 if wall else 0.0))) > .25: bad += 1; print("FAIL a car park lost its slope ", T.h0(45, 0) - T.h0(-45, 0))
		if wall and T.h0(0, 0) - T.h0(5, 0) < 3.0: bad += 1; print("FAIL a wall smeared out ", T.h0(0, 0) - T.h0(5, 0))
		if absf(T.h0(-190, -190) - (20.0 + .3 + .3 * int((2 * 7 + 2 * 5) % 4 == 0))) > .001: bad += 1; print("FAIL the country's ground was changed")


func _bridges_and_tunnels() -> void:
	var rail: Array = Terrain.one_track([[[0, 0], [10, 0]], [[30, 1], [20, 0]], [[10, 0], [20, 0]], [[20, 90], [30, 90]], [[30, 90], [30, 99]], [[5, 50], [6, 50]], [[6, 50], [7, 50]], [[6, 50], [7, 51]]])
	if rail.size() != 6 or rail[0] != PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(20, 0), Vector2(30, 1)]): bad += 1; print("FAIL a track in pieces is not one, or goes round a corner or through a switch: ", rail)
	var T := Terrain.new(_flat(false))
	var way := func(cls: String, line: Array, kind := "") -> Array: return [cls, line, "paved", kind, "", 0, 0]
	var R := T._over_tunnels({r = [way.call("path", [[0, -20], [0, 20]], "tunnel"), way.call("secondary", [[-90, -10], [90, -10]]), way.call("secondary", [[90, 8], [-90, 8]])]})
	if R.filter(WorldGenerator._is_bridge).size() != 2: bad += 1; print("FAIL both carriageways over a tunnel get a deck")
	R = T._meeting_bridges([way.call("path", [[-50, 0], [0, 0], [50, 0]], "bridge"), way.call("footway", [[0, 0], [0, 40]], "bridge")])
	if R.size() != 3 or T.bridge_mid.keys() != [Vector2.ZERO]: bad += 1; print("FAIL bridges that meet over water are split there ", R.size(), T.bridge_mid)
	var H := _flat(false)  # a bridge over a bigger road in a cutting 6 m deep: its ends stay up on the banks
	for i in H.dm.size(): if absi(i / 81 - 40) < 4: H.dm[i] -= 60
	T = Terrain.new(H)
	var D := {height = H}
	for k in ["water", "river", "stream", "rail", "areas", "b", "platform"]: D[k] = []
	D.r = [way.call("secondary", [[-190, 0], [190, 0]]), way.call("tertiary", [[0, -190], [0, -35]]), way.call("tertiary", [[0, -35], [0, 35]], "bridge"), way.call("tertiary", [[0, 35], [0, 190]])]
	T.shape(D)
	for z: float in [-45.0, 45.0]: if absf(T.height(0.0, z) - T.h0(0, z)) > .6: bad += 1; print("FAIL a bridge's end sunk to the road under it: %.1f m" % (T.h0(0, z) - T.height(0.0, z)))
	H = _flat(false)  # and a ramp down there, close by the bridge's end: the bank does not spread over it
	for i in H.dm.size(): if absi(i / 81 - 40) < 7: H.dm[i] -= 60
	T = Terrain.new(H)
	D.height = H
	D.r.append(way.call("residential", [[-190, 60], [-60, -27], [60, -27], [190, 60]]))
	T.shape(D)
	for z: float in [-29.0, -27.0, -25.0]:
		var hump := T.height(0.0, z) - (T.height(-25.0, z) + T.height(25.0, z)) / 2.0
		if absf(hump) > .15: bad += 1; print("FAIL a hump under a bridge's end: %.1f m" % hump)
	H = _flat(false)  # a street by a railway in a cutting 6 m deep: the cutting's slope stops at the asphalt
	for i in H.dm.size(): if absi(i / 81 - 40) < 2: H.dm[i] -= 60
	T = Terrain.new(H)
	D.height = H
	D.rail = [[[-190, 0], [190, 0]]]
	D.r = [way.call("secondary", [[-190, 10], [190, 10]])]
	T.shape(D)
	if absf(T.height(0, 7.5) - T.height(0, 12)) > .15 or T.height(0, 10) - T.height(0, 0) < 4.0: bad += 1; print("FAIL a railway's cutting takes the street's edge: %.1f m" % (T.height(0, 12) - T.height(0, 7.5)))
	if not Terrain.graded(way.call("path", [])) or Terrain.graded(["path", [], "", "", ""]) or not Terrain.graded(["footway", [], "", "", ""]): bad += 1; print("FAIL which walks get a level of their own")


func _place(place: String) -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place))
	Edits.lay(D, Edits.read(place))
	var g := WorldGenerator.new()
	g.build(D)
	var half: float = g.terrain.edge - 5.0
	var lean := [0.0, Vector2.ZERO]
	var all := {}  # class -> [metres, the worst, where, metres over 3 cm, most cut or filled]
	for e: Array in g.roads:
		if not e[0] in Terrain.ROAD_CLASSES or e[3] in ["bridge", "tunnel"]: continue
		var p := WorldGenerator.pts(e[1])
		var side := WorldGenerator.width(e) / 2 - .9  # the right wheel track
		var h := PackedFloat32Array()
		var at := PackedVector2Array()
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			var d := (p[i + 1] - p[i]) / maxf(l, .01)
			for s in int(l):
				var q := p[i] + d * s
				if maxf(absf(q.x), absf(q.y)) > half or g.terrain.under_at(q, 0.0).size(): continue  # an underpass's ramps do break
				q += Vector2(-d.y, d.x) * side
				at.append(q)
				h.append(g.terrain.height(q.x, q.y))
		var A: Array = all.get_or_add(e[0], [0, 0.0, Vector2.ZERO, 0, 0.0])
		if e[0] == "secondary":  # every main road is one here
			for i in p.size() - 1:
				var across := (p[i + 1] - p[i]).normalized().orthogonal() * (WorldGenerator.width(e) / 2 - .3)
				for s in range(0, int(p[i].distance_to(p[i + 1])), 2):
					var q := p[i].move_toward(p[i + 1], s)
					if maxf(absf(q.x), absf(q.y)) > half or g.terrain.under_at(q, 0.0).size() or g.terrain.bridge_ends.has(g.terrain._gc(q)): continue
					var mid: float = g.terrain.height(q.x, q.y)
					for rim: Vector2 in [q + across, q - across]:
						var off := absf(g.terrain.height(rim.x, rim.y) - mid)
						if off > lean[0]: lean = [off, q]
		for i in range(5, h.size() - 5):
			if absf(at[i - 5].distance_to(at[i + 5]) - 10.0) > 1.0: continue  # a sharp bend, or the way was out of the square between them
			var k := absf(h[i - 5] + h[i + 5] - 2.0 * h[i]) / 2.0
			A[0] += 1
			if k > A[1]: A[1] = k; A[2] = at[i]
			if k > .03: A[3] += 1
			A[4] = maxf(A[4], absf(h[i] - g.terrain.h0(at[i].x, at[i].y)))
	print("%s: a main road's edge lies %.0f cm off its middle at most, at %s" % [place, lean[0] * 100, lean[1]])
	if lean[0] > LEAN: bad += 1; print("FAIL a road that leans")
	for c: String in all:
		var A: Array = all[c]
		print("%s %s: %d m, worst %.0f cm off a straight line over 10 m at %s, over 3 cm on %.1f %%, cut or filled up to %.1f m" % [place, c, A[0], A[1] * 100, A[2], 100.0 * A[3] / maxf(A[0], 1), A[4]])
		if A[1] > LIMIT.get(c, INF): bad += 1; print("FAIL uneven")
