extends SceneTree
# Dust stands behind a car on dry gravel and nowhere else, stays where it was stirred up, and is gone when it has settled.
# godot --headless --path game --script res://tests/test_dust.gd

func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldView.new(holder, ShaderMaterial.new())
	world.stream = false
	world.build("moheda")
	var gen: WorldGenerator = world.tiles[0].gen
	var bad := 0
	var on := {gravel = 0, paved = 0}
	for e in gen.roads:  # the middle of each car road's longer pieces, away from where another crosses
		if not WorldGenerator.CARS.has(e[0]): continue
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1:
			var m := (p[i] + p[i + 1]) / 2
			if p[i].distance_to(p[i + 1]) < 40.0: continue
			on.paved += int(gen._paved(e))
			on.gravel += int(not gen._paved(e))
			if gen.on_gravel(m) == gen._paved(e): bad += 1
	print("pieces ", on, ", taken for the other kind: ", bad)
	if on.gravel < 10 or on.paved < 10: bad += 1

	var road: Array = gen.roads.filter(func(e: Array) -> bool: return WorldGenerator.CARS.has(e[0]) and not gen._paved(e) and e[0] == "unclassified")[0]
	var p := WorldGenerator.pts(road[1])
	var gravel := (p[0] + p[1]) / 2
	var node := Node3D.new()
	root.add_child(node)
	var dust := Dust.new()
	root.add_child(dust)
	var laid := func(at: Vector2, speed: float, dry: float) -> int:  # how many puffs a car makes in a second, driven on the spot; then all have settled
		var cars := [{pos = at, speed = speed, yaw = 0.0, type = "none", node = node}]
		for i in 20: dust.tick(.05, cars, Vector3(at.x, 0, at.y), dry, gen, {})
		var n := dust.alive()
		var was := dust.multimesh.get_instance_transform(0)
		for i in 100: dust.tick(.05, [], Vector3(at.x, 0, at.y), dry, gen, {})
		if dust.alive() != n or dust.multimesh.get_instance_transform(0) != was: bad += 1
		for i in 100: dust.tick(.05, [], Vector3(at.x, 0, at.y), dry, gen, {})
		if dust.alive() != 0 or dust.visible: bad += 1
		return n
	var got := [laid.call(gravel, 14.0, 1.0), laid.call(gravel, 14.0, 0.0), laid.call(gravel, 2.0, 1.0), laid.call(Vector2(5000, 5000), 14.0, 1.0)]
	print("puffs a second: dry gravel, wet gravel, crawling, off the road: ", got)
	if got[0] < 11 or got[0] > 13 or got.slice(1) != [0, 0, 0]: bad += 1

	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	var sky := Atmosphere.new(load("res://main.gd").new().state.duplicate(true), ShaderMaterial.new(), sun)
	sky.state.merge({precip = 0.0, moist = 0.0}, true)
	var dry := sky.road_dust({snow = 0.0, heat = 0.0})
	sky.state.moist = .5
	var wet := sky.road_dust({snow = 0.0, heat = 0.0})
	sky.state.moist = 0.0
	if dry < .5 or wet > 0.0 or sky.road_dust({snow = .5, heat = 0.0}) > 0.0 or sky.road_dust({snow = 0.0, heat = 1.0}) > 0.0: bad += 1
	print("dry ", dry, " wet ", wet)
	print("PASS" if bad == 0 else "FAIL")
	quit(1 if bad else 0)
