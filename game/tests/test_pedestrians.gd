extends SceneTree

const Pedestrians = preload("res://people/pedestrians.gd")


func _initialize() -> void:
	await process_frame
	var view := WorldView.new(root, ShaderMaterial.new())
	view.build("moheda")
	var crowd := Pedestrians.new(view)
	var eye := Vector3(view.spawn.x, 0, view.spawn.y)
	crowd.tick(0, eye)
	var near := 0
	var crossings := 0
	var bad := 0
	for w in crowd.walkers:
		if w.person:
			near += 1
			var before: Vector3 = w.person.position
			crowd.tick(0, eye)
			if not before.is_equal_approx(w.person.position): bad += 1
		var prev: Vector2 = w.path[0][0]
		for e in w.path:
			if prev.distance_to(e[0]) > .015: bad += 1
			prev = e[1]
	# Walk a full minute near the spawn. Verify the actual animated positions.
	for step in 600:
		crowd.tick(.1, eye)
		for w in crowd.walkers:
			if not w.person: continue
			var p: Vector3 = w.person.position
			var edge: Array = w.path[maxi(0, w.distances.bsearch(w.d)-1)]
			if edge[4]: crossings += 1
			if WorldGenerator.seg_dist(Vector2(p.x,p.z), edge[0], edge[1]) > .001: bad += 1
			if view.blocked(p.x, p.z): bad += 1
	print("Pedestrians near spawn: ",near,", samples on zebras: ",crossings,", violations: ",bad)
	view.root.queue_free()
	await process_frame
	quit(1 if near == 0 or crossings == 0 or bad > 0 else 0)
