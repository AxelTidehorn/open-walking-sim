extends SceneTree
# WorldView's grids answer exactly as a search through everything did: blocked() (houses, walls, obstacles), the nearest lamps
# and the lit windows near the camera, at thousands of random places in Moheda. Prints how much faster each is.
# godot --headless --script tests/test_grids.gd (project imported once)

var w: WorldView


func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	w = WorldView.new(holder, ShaderMaterial.new())
	w.build("moheda")
	var atm = load("res://atmosphere.gd").new({}, null, null)
	atm.lit = true
	atm.win = 1.0
	atm.yule_now = Vector2.ONE  # with the Christmas lights
	w.apply_lighting(atm, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bad := 0
	# collision: near houses and obstacles (where it matters) and anywhere in the middle 1.6 km
	var pts: Array[Vector2] = []
	var houses: Array = w.gen.out.solids
	for i in 6000:
		var p: Vector2
		match i % 3:
			0: p = (houses[rng.randi() % houses.size()] as PackedVector2Array)[0] + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3))
			1:
				var o: Dictionary = w.obstacles[rng.randi() % w.obstacles.size()]
				p = Vector2(o.x, o.z) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-4, 4))
			_: p = Vector2(rng.randf_range(-800, 800), rng.randf_range(-800, 800))
		pts.append(p)
	var boxes := []
	for pv in houses:
		var r := Rect2(pv[0], Vector2.ZERO)
		for q in pv: r = r.expand(q)
		boxes.append([pv, r.grow(.5)])
	var t0 := Time.get_ticks_usec()
	var want := []
	for p in pts: want.append(_blocked_all(boxes, p.x, p.y))
	var t1 := Time.get_ticks_usec()
	var hits := 0
	for i in pts.size():
		var got := w.blocked(pts[i].x, pts[i].y)
		if got: hits += 1
		if got != want[i]: bad += 1
	var t2 := Time.get_ticks_usec()
	print("blocked: %d places, %d blocked, %d differ; %.1f -> %.1f us a call" % [pts.size(), hits, bad, float(t1 - t0) / pts.size(), float(t2 - t1) / pts.size()])
	# lamps: a walk in steps of 0.2-1.5 m (and now and then a jump across town), the set kept against a full sort at every step
	var lamp_bad := 0
	var tl := [0, 0]
	var me := Vector3(0, 150, 0)
	var steps := 3000
	for i in steps:
		if i % 500 == 0: me = Vector3(rng.randf_range(-900, 900), 150, rng.randf_range(-900, 900))
		var dir := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		me += dir * rng.randf_range(.2, 1.5)
		var a := Time.get_ticks_usec()
		var all := w.heads.duplicate()
		all.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.distance_squared_to(me) < q.distance_squared_to(me))
		var b := Time.get_ticks_usec()
		var near := w.near_lamps(me)
		var c := Time.get_ticks_usec()
		tl[0] += b - a; tl[1] += c - b
		var want_l := all.slice(0, WorldView.NL)
		var got := near.duplicate()
		want_l.sort(); got.sort()
		if want_l != got:
			var dw: float = (all[WorldView.NL - 1] as Vector3).distance_to(me)
			var dn: float = (all[WorldView.NL] as Vector3).distance_to(me) if all.size() > WorldView.NL else INF
			if dn - dw > .001: lamp_bad += 1  # a tie at the edge of the set may go either way
	print("lamps: %d heads, %d of %d steps differ; %.0f -> %.0f us a frame" % [w.heads.size(), lamp_bad, steps, tl[0] / float(steps), tl[1] / float(steps)])
	# lit windows: anywhere, out past the edge of town
	var win_bad := 0
	var tw := [0, 0]
	for i in 400:
		me = Vector3(rng.randf_range(-1400, 1400), 150, rng.randf_range(-1400, 1400)) if i % 4 == 0 else Vector3(rng.randf_range(-500, 500), 150, rng.randf_range(-500, 500))
		var d := Time.get_ticks_usec()
		var wa := w.lit_windows.filter(func(q: Vector4) -> bool: return absf(q.x - me.x) < 60 and absf(q.z - me.z) < 60)
		var e := Time.get_ticks_usec()
		var wb := w.near_windows(me)
		var f := Time.get_ticks_usec()
		wa.sort(); wb.sort()
		if wa != wb: win_bad += 1
		tw[0] += e - d; tw[1] += f - e
	print("lit windows: %d, %d of 400 places differ; %.0f -> %.0f us" % [w.lit_windows.size(), win_bad, tw[0] / 400.0, tw[1] / 400.0])
	if bad: print("FAIL blocked differs")
	if lamp_bad: print("FAIL nearest lamps differ")
	if win_bad: print("FAIL lit windows differ")
	if hits < 1000: print("FAIL too few blocked places to say anything"); bad += 1
	if w.lit_windows.size() < 100: print("FAIL no lit windows to look up"); bad += 1
	bad += lamp_bad + win_bad
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)


func _blocked_all(boxes: Array, x: float, z: float) -> bool:  # blocked() as it was: through every house and obstacle
	var q := Vector2(x, z)
	for s in boxes:
		if not (s[1] as Rect2).has_point(q): continue
		var pv: PackedVector2Array = s[0]
		if WorldGenerator.in_poly(q, pv): return true
		for i in pv.size():
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q, pv[i], pv[(i + 1) % pv.size()])) < .3: return true
	for wl in w.walls.get(Vector2i(floori(x / w.WALL_CELL), floori(z / w.WALL_CELL)), []):
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, wl[0], wl[1])) < wl[2] + w.BODY: return true
	for o in w.obstacles:
		var dx := x - float(o.x)
		var dz := z - float(o.z)
		var c := cos(float(o.r))
		var s2 := sin(float(o.r))
		if absf(dx * c - dz * s2) < float(o.hw) + .3 and absf(dx * s2 + dz * c) < float(o.hl) + .3: return true
	return false
