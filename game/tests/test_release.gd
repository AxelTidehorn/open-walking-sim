extends SceneTree
# #60: after WorldView.build() the generators drop their mesh arrays, and the walk asks the world exactly what it asked before:
# walk and ground height, collision, ground kind, water's edge and water sound at 1000 random places per tile, in Moheda and Sälka.
# Prints the memory released. godot --headless --path game --script res://tests/test_release.gd

func _sample(w: WorldView) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for t in w.tiles:
		for i in 1000:
			var x: float = t.o.x + rng.randf_range(-1100, 1100)
			var z: float = t.o.y + rng.randf_range(-1100, 1100)
			out.append([w.walk_height(x, z), w.height(x, z), w.blocked(x, z), w.ground_kind(x, z), w.near_water(Vector2(x, z)), w.water_sound(Vector2(x, z))])
	return out

func _initialize() -> void:
	var fail := 0
	for area in ["moheda", "salka"]:
		var holder := Node3D.new()
		root.add_child(holder)
		await process_frame
		var w := WorldView.new(holder, ShaderMaterial.new())
		w.keep_build = true
		w.build(area)
		var before := _sample(w)
		var m0 := OS.get_static_memory_usage()
		for t in w.tiles: t.gen.release_build_buffers()
		for t in w.tiles: t.gen.release_build_buffers()  # twice: harmless
		var m1 := OS.get_static_memory_usage()
		var same := before == _sample(w)
		var empty := w.tiles.all(func(t: Dictionary) -> bool: return t.gen.out.meshes.is_empty() and t.gen.geo.is_empty() and t.gen.out.inst.is_empty())
		print("%s: released %.1f MiB of %.1f; same answers %s" % [area, (m0 - m1) / 1048576.0, m0 / 1048576.0, same])
		if not same: print("FAIL %s answers changed after the release" % area); fail += 1
		if not empty or m1 >= m0: print("FAIL %s buffers not released" % area); fail += 1
		var w2 := WorldView.new(holder, ShaderMaterial.new())  # the default: released by build() itself
		w2.build(area)
		if not w2.tiles.all(func(t: Dictionary) -> bool: return t.gen.out.meshes.is_empty()): print("FAIL %s build() kept its buffers" % area); fail += 1
		holder.queue_free()
		await process_frame
	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)
