extends SceneTree
const TR = preload("res://traffic.gd")
# Moheda's traffic: cars appear, stay on the roads, move, and keep apart. godot --headless --script tests/test_traffic.gd (project imported once)

func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame # nodes added during _initialize() enter the scene tree on the first frame
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.build("moheda")
	var t = TR.new(w)
	var cam := w.spawn
	var bad := 0
	var moved := 0.0
	var closest := 1e9
	var off_road := 0
	var seen := 0
	for i in 1800:  # 90 s at 20 fps
		t.tick(.05, cam, i > 900, false)
		for c in t.cars:
			seen += 1
			moved = maxf(moved, c.speed)
			if not w.gen.near_road(c.pos.x, c.pos.y, 6.0): off_road += 1
			for o in t.cars:
				if o != c: closest = minf(closest, c.pos.distance_to(o.pos))
	print("ways ", w.gen.drive_ways.size(), " nodes ", t.nodes.size(), " cars ", t.cars.size(), " max speed ", moved, " off-road samples ", off_road, "/", seen, " closest ", closest)
	if t.cars.size() < 3: bad += 1; print("FAIL few cars")
	if moved < 3.0: bad += 1; print("FAIL cars do not move")
	if off_road > seen / 50: bad += 1; print("FAIL off the road")
	if closest < 1.5: bad += 1; print("FAIL cars overlap")
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
