extends SceneTree
# The passing train (train.gd): the route's sampling (zero-length steps, the ends), and a run without a world: the front moves
# steadily, stops with dt 0 (the walk paused), and the train goes at the far end and waits. A missing or short route: no train.
# godot --headless --path game -s tests/test_train.gd
const Train := preload("res://train.gd")

func _init() -> void:
	var ok := true
	var t = Train.new()
	var p := PackedVector2Array([Vector2(0, 0), Vector2(0, 0), Vector2(300, 0), Vector2(300, 400), Vector2(300, 400)])
	ok = ok and t.set_route(p, PackedFloat32Array([1, 1, 2, 4, 4]))
	print("route: %d points, %.1f m" % [t.p.size(), t.length])
	ok = ok and t.p.size() == 3 and is_equal_approx(t.length, 700.0)
	var a: Vector3 = t.at(150.0)
	var b: Vector3 = t.at(500.0)
	print("at 150: ", a, "  at 500: ", b, "  past the end: ", t.at(900.0))
	ok = ok and a.is_equal_approx(Vector3(150, 1.5 + Train.RAIL_HEAD, 0)) and b.is_equal_approx(Vector3(300, 3 + Train.RAIL_HEAD, 200))
	ok = ok and t.at(900.0).is_equal_approx(t.at(700.0)) and t.at(-5.0).is_equal_approx(t.at(0.0))
	var last := -1.0
	for i in 1401:  # monotonic along the line, and every point on it
		var q: Vector3 = t.at(i * .5)
		var along: float = q.x + q.z
		ok = ok and along >= last - 1e-3 and (is_equal_approx(q.z, 0.0) or is_equal_approx(q.x, 300.0))
		last = along
	t.start("x2000", 10.0, 1.0)  # no models loaded: the front still runs
	var h0: float = t.head
	t.tick(1.0, Vector3(5000, 0, 5000), 12.0, false)
	var h1: float = t.head
	t.tick(0.0, Vector3(5000, 0, 5000), 12.0, false)
	print("front: %.1f -> %.1f -> %.1f (paused)" % [h0, h1, t.head])
	ok = ok and is_equal_approx(h1 - h0, Train.MODELS.x2000) and is_equal_approx(t.head, h1)
	for i in 40: t.tick(1.0, Vector3(5000, 0, 5000), 12.0, false)
	print("after the far end: running '%s', next in %.0f s" % [t.run, t.wait])
	ok = ok and t.run == "" and t.wait >= Train.GAP.x
	t.wait = 0.0
	t.tick(1.0, Vector3(0, 0, 0), 12.0, false)  # you stand at an end: it waits
	ok = ok and t.run == "" and t.wait > 0
	var short = Train.new()
	ok = ok and not short.set_route(PackedVector2Array([Vector2(0, 0), Vector2(0, 0)]), PackedFloat32Array([0, 0])) and not short.set_route(PackedVector2Array(), PackedFloat32Array())
	short.tick(1000.0, Vector3.ZERO, 12.0, false)
	ok = ok and short.run == ""
	t.free()
	short.free()
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
