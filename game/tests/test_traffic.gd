extends SceneTree
const TR = preload("res://traffic.gd")
# Moheda's traffic: cars appear, stay on the roads, move, and keep apart. godot --headless --script tests/test_traffic.gd (project imported once)

func _check_wheels() -> int:
	for type in CarModels.TYPES:
		var model := CarModels.model(type, true)
		var parked := CarModels.model(type)
		var hubs: PackedVector3Array = model.hubs
		if hubs.size() != 4 or model.W.is_empty() or model.R.is_empty(): return 1
		if parked.K.size() != model.K.size() + 4 * model.W.size(): return 1
		if parked.C.size() != model.C.size() + 4 * model.R.size(): return 1
		var radius := hubs[0].y
		var low := INF
		for v in model.W: low = minf(low, v.y + radius)
		if not is_zero_approx(low): return 1
		# A quarter turn forward, then the same distance backwards.
		var c := {pos = Vector2(0, radius * PI / 2), yaw = 0.0, curvature = 0.0, spin = PackedFloat32Array([0, 0, 0, 0])}
		TR._roll(c, hubs, Vector2.ZERO, 0.0, .1)
		for a in c.spin:
			if not is_equal_approx(a, PI / 2): return 1
		TR._roll(c, hubs, c.pos * 2, 0.0, .1)
		for a in c.spin:
			if not is_zero_approx(a): return 1
		# Cross the yaw wrap. The inside front wheel turns more and rolls less.
		c.pos = Vector2(0, -1)
		c.yaw = -PI + .05
		TR._roll(c, hubs, Vector2.ZERO, PI - .05, .1)
		var outer := TR._turn(c.curvature, hubs[2], hubs[0].z)
		var inner := TR._turn(c.curvature, hubs[3], hubs[0].z)
		if not (inner > outer and outer > 0 and c.spin[2] > c.spin[3]): return 1
		if TR._turn(c.curvature, hubs[1], hubs[0].z) != 0.0: return 1
	return 0


func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame # nodes added during _initialize() enter the scene tree on the first frame
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.build("moheda")
	var t = TR.new(w)
	var cam := w.spawn
	var bad := _check_wheels()
	if bad: print("FAIL wheel rig")
	var turned := false
	var moved := 0.0
	var closest := 1e9
	var off_road := 0
	var seen := 0
	for i in 1800:  # 90 s at 20 fps
		t.tick(.05, cam, i > 900, false)
		for c in t.cars:
			seen += 1
			if absf(c.curvature) > .05 and absf(c.spin[0]) > .1: turned = true
			moved = maxf(moved, c.speed)
			if not w.gen.near_road(c.pos.x, c.pos.y, 6.0): off_road += 1
			for o in t.cars:
				if o != c: closest = minf(closest, c.pos.distance_to(o.pos))
	print("ways ", w.gen.drive_ways.size(), " nodes ", t.nodes.size(), " cars ", t.cars.size(), " max speed ", moved, " off-road samples ", off_road, "/", seen, " closest ", closest)
	if not turned: bad += 1; print("FAIL traffic never steers and rolls")
	if not t.cars.is_empty():
		var car: Dictionary = t.cars[0]
		var spin: PackedFloat32Array = car.spin.duplicate()
		var curvature: float = car.curvature
		t.tick(0.0, cam, false, true)
		if spin != car.spin or curvature != car.curvature: bad += 1; print("FAIL wheels move on pause")
	if t.cars.size() < 3: bad += 1; print("FAIL few cars")
	if moved < 3.0: bad += 1; print("FAIL cars do not move")
	if off_road > seen / 50: bad += 1; print("FAIL off the road")
	if closest < 1.5: bad += 1; print("FAIL cars overlap")
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
