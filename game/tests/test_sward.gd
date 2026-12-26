extends SceneTree
# The grass keeps ahead of a car doing 90 km/h (sward.gd): nothing is missing in front of it nearer than where the blades start to grow.
# godot --headless --script tests/test_sward.gd

func _initialize() -> void:
	await process_frame
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mv07.json"))
	var g := WorldGenerator.new()
	g.build(D)
	var w := WorldView.new(root, ShaderMaterial.new())
	w.tiles = [{gen = g, o = Vector2.ZERO, y = 0.0, half = 1290.0}]
	var s: Node3D = load("res://world/sward.gd").new()
	root.add_child(s)
	Engine.max_fps = 60
	var p := Vector2(0, 900)
	s.update(w, Vector3(p.x, 0, p.y))
	var worst := INF  # the nearest hole ahead
	var slowest := 0.0
	for i in 480:  # 8 s
		await process_frame
		p.y -= 25.0 * s.get_process_delta_time()
		var t0 := Time.get_ticks_usec()
		s.update(w, Vector3(p.x, 0, p.y))
		slowest = maxf(slowest, (Time.get_ticks_usec() - t0) / 1000.0)
		if i > 90: for k: Vector2i in s._want(p, w): worst = minf(worst, ((Vector2(k) + Vector2(.5, .5)) * 8.0).distance_to(p))
	print("grown to %.0f m ahead, %d squares, the slowest frame %.1f ms" % [minf(worst, s.reach), s.cells.size(), slowest])
	var ok: bool = minf(worst, s.reach) > s.FAR * .8 and s.cells.size() < 260
	for i in 60:  # and back to a walker's when one stops
		await process_frame
		s.update(w, Vector3(p.x, 0, p.y))
	ok = ok and s.reach == s.R
	print("PASS" if ok else "FAILED")
	s._wait()
	w.tiles = []
	w.close()
	quit(0 if ok else 1)
