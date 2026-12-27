extends SceneTree
# A road has an even line of its own and the ground gives way to it (terrain.gd _grade): no washboard, no step where OSM breaks the road or a drive joins it.
# godot --headless --script tests/test_grade.gd [-- place ..]
const LIMIT := {primary = .05, secondary = .05, tertiary = .08}  # m, the most the wheel track may leave a straight line over 10 m
var bad := 0


func _initialize() -> void:
	await process_frame
	var f := PackedFloat64Array()
	var w := PackedFloat64Array()
	for i in 200: f.append(i * .02 + (.1 if i % 4 < 2 else -.1)); w.append(1.0)
	f[50] = 3.0; w[50] = 1e6
	var g := Terrain.even(f, w, 3e4)
	if absf(g[50] - 3.0) > .001 or absf(g[190] - 3.8) > .05 or absf(g[150] - g[151] * 2.0 + g[152]) > .001: bad += 1; print("FAIL the even line ", g[50], " ", g[190])
	for place: String in (OS.get_cmdline_user_args() if OS.get_cmdline_user_args() else PackedStringArray(["mv07", "mv14"])): _place(place)
	print("FAILED" if bad else "PASS")
	quit(1 if bad else 0)


func _place(place: String) -> void:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place))
	Edits.lay(D, Edits.read(place))
	var g := WorldGenerator.new()
	g.build(D)
	var half: float = g.terrain.edge - 5.0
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
		for i in range(5, h.size() - 5):
			if absf(at[i - 5].distance_to(at[i + 5]) - 10.0) > 1.0: continue  # a sharp bend, or the way was out of the square between them
			var k := absf(h[i - 5] + h[i + 5] - 2.0 * h[i]) / 2.0
			A[0] += 1
			if k > A[1]: A[1] = k; A[2] = at[i]
			if k > .03: A[3] += 1
			A[4] = maxf(A[4], absf(h[i] - g.terrain.h0(at[i].x, at[i].y)))
	for c: String in all:
		var A: Array = all[c]
		print("%s %s: %d m, worst %.0f cm off a straight line over 10 m at %s, over 3 cm on %.1f %%, cut or filled up to %.1f m" % [place, c, A[0], A[1] * 100, A[2], 100.0 * A[3] / maxf(A[0], 1), A[4]])
		if A[1] > LIMIT.get(c, INF): bad += 1; print("FAIL uneven")
