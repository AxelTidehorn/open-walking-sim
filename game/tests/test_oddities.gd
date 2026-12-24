extends SceneTree
# The cat, the mitten and the gnome find real spots in Moheda, stay put while you are near, and the gnome only moves out of view.
# godot --headless --path game --script res://tests/test_oddities.gd

func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var world := WorldView.new(holder, ShaderMaterial.new())
	world.stream = false
	world.build("moheda")
	var cam := Camera3D.new()
	holder.add_child(cam)
	await process_frame
	var bad := 0
	var n := {cat = 0, mitten = 0, gnome = 0}
	var worst := 0
	for i in 60:
		var o = load("res://oddities.gd").new(world)
		cam.position = world.windows[i * 37 % world.windows.size()][0] + Vector3(6, 1, 0)
		var us := Time.get_ticks_usec()
		o.tick(.1, cam, 20 + i % 40, 12.0, .3, false)
		worst = maxi(worst, Time.get_ticks_usec() - us)
		for k in ["cat", "mitten", "gnome"]: n[k] += int(o.get(k).visible)
		if o.cat.visible and not world.windows.any(func(w: Array) -> bool: return w[3] and w[0].distance_to(o.cat.position) < .8): bad += 1; print("FAIL a cat without a window")
		if o.mitten.visible and not world.posts.has(o.mitten.position): bad += 1; print("FAIL a mitten in the air")
		if o.gnome.visible:
			var at: Vector3 = o.gnome.position
			if world.ground_kind(at.x, at.z) != "grass": bad += 1; print("FAIL the gnome is not on grass")
			cam.look_at_from_position(at + Vector3(3, 1.5, 3), at)
			for j in 300: o.tick(.1, cam, 20 + i % 40, 12.0, .3, false)
			if o.gnome.position != at: bad += 1; print("FAIL the gnome moved while watched")
			cam.look_at_from_position(at + Vector3(3, 1.5, 3), at + Vector3(6, 1.5, 6))
			for j in 300: o.tick(.1, cam, 20 + i % 40, 12.0, .3, false)
			if o.gnome.position != at: n.moved = n.get("moved", 0) + 1
		for q in [o.cat, o.gnome, o.mitten]: q.free()
	print("of 60 places: ", n, ", slowest pick %.1f ms" % (worst / 1000.0))
	for k in ["cat", "mitten", "gnome", "moved"]: if n.get(k, 0) < 8: bad += 1; print("FAIL too few: ", k)
	print("PASS" if bad == 0 else "FAILED")
	world.close()
	quit(bad)
