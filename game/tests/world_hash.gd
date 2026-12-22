extends SceneTree
# A fingerprint of each place as the generators build it (every mesh, instance, lamp, window, wall; and ground heights at 20,000
# points), with the time of each build phase (WorldGenerator.timings). For refactors and speed-ups that must not change the
# world: run it before and after, the hashes must match.  godot --headless --path game --script res://tests/world_hash.gd

func _initialize() -> void:
	for area in Areas.ORDER:
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
		var t := Time.get_ticks_msec()
		var gen: WorldGenerator = FjallGenerator.new() if Areas.ALL[area].fjall else WorldGenerator.new()
		var W: Dictionary = gen.build(D)
		var ms := Time.get_ticks_msec() - t
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_MD5)
		for k in W.keys():
			ctx.update(k.to_utf8_buffer())
			var v: Variant = W[k]
			if k == "fields" and v.has("img"): v = v.merged({img = v.img.get_data()}, true)  # its pixels: an Image is otherwise written as its instance id
			ctx.update(var_to_bytes(v))
		var probe := PackedFloat32Array()  # what the game asks the ground while you walk
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for i in 20000:
			var x := rng.randf_range(-1100, 1100)
			var z := rng.randf_range(-1100, 1100)
			probe.append(gen.walk_height(x, z))
			probe.append(gen.height(x, z))
		ctx.update(probe.to_byte_array())
		print("%s %s built in %d ms" % [area, ctx.finish().hex_encode(), ms])
		for p in gen.timings: print("  %-28s %6d ms" % [p, gen.timings[p]])
	quit()
