# godot --headless --path game --script tests/test_parking.gd: no parked car stands on a carriageway, and the car parks stay sparse
extends SceneTree

func _initialize() -> void:
	await process_frame
	var view := WorldView.new(root, ShaderMaterial.new())
	view.build("vrigstad")
	var g := view.gen
	var total := 0
	var on_road := 0
	var bays := 0
	for type in g.cars:
		for c in g.cars[type]:
			total += 1
			if g._on_carriageway(Vector2(c[0], c[1]), Vector2(sin(c[2]), cos(c[2]))): on_road += 1
			if g.park_polys.any(func(p: PackedVector2Array) -> bool: return WorldGenerator.in_poly(Vector2(c[0], c[1]), p)): bays += 1
	var slots := g._parking_slots().size()
	var ok := on_road == 0 and total > 50 and bays < slots * .25
	print("parked cars %d, on a carriageway %d, in car parks %d of %d bays" % [total, on_road, bays, slots])
	print("parking checks passed" if ok else "FAIL parking")
	quit(0 if ok else 1)
