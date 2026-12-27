extends SceneTree
# Sälka as two tiles (data/salka.json and salka_0_-1.json, D-007): WorldView puts the second 2.4 km north, the ground meets at the seam,
# what the north tile blocks blocks at its place in the world, and height, ground and water are asked of the tile one stands on.
# godot --headless --script tests/test_fjall_tiles.gd (project imported once)


func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	var t := Time.get_ticks_msec()
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.keep_build = true  # the checks below read the ground mesh the generator made
	w.stream = false  # both tiles at the start, as if you stood at the seam (tests/test_tile_stream.gd loads them walking)
	w.build("salka")
	print("built in %d ms" % (Time.get_ticks_msec() - t))
	var ok := true
	ok = _check("tiles", w.tiles.size(), 2) and ok
	ok = _check("north tile's centre", w.tiles[1].o, Vector2(0, -2400)) and ok
	# the seam at z = -1200: the measured grids share their points there and reach 30 m past it, and water levels come with the data, so the ground meets
	var worst := 0.0
	var at := 0.0
	for i in 2381:
		var x := -1190.0 + i
		var d := absf(w.height(x, -1200.01) - w.height(x, -1199.99))
		if d > worst:
			worst = d
			at = x
	print("worst step across the seam %.2f m at x %.0f" % [worst, at])
	ok = _check("seam step under 0.1 m (1 = yes)", 1 if worst < .1 else 0, 1) and ok
	# each tile's ground stops at its own edge: the grid reaches 30 m past it, and that strip drawn twice hid the neighbour's trail
	for tl in w.tiles:
		var past := 0
		for p: Vector3 in tl.gen.out.meshes[0].verts: if maxf(absf(p.x), absf(p.z)) > float(tl.half) + .01: past += 1
		ok = _check("ground points past the tile's edge (tile at %s)" % tl.o, past, 0) and ok
	# where no tile is beyond, the ground meets the far ring as drawn: no step, no gap to the sky; walking out there follows the ring
	var off := 0.0
	var off_at := Vector2.ZERO
	var on_edge := 0
	for tl in w.tiles:
		for p: Vector3 in tl.gen.out.meshes[0].verts:
			var q := Vector2(p.x, p.z)
			for s: Vector2 in tl.sides:
				if absf(q.dot(s) - float(tl.half)) > .01: continue
				on_edge += 1
				var d := absf(p.y - w.far.far_height(q + tl.o, s))
				if d > off:
					off = d
					off_at = q + tl.o
	print("%d ground points on open sides, worst %.3f m off the ring at %s" % [on_edge, off, off_at])
	ok = _check("open sides meet the ring within 2 cm (1 = yes)", 1 if off < .02 and on_edge > 1000 else 0, 1) and ok
	ok = _check("walking past the tiles follows the ring", is_equal_approx(w.walk_height(2000, 500), w.far.far_height(Vector2(2000, 500))), true) and ok
	ok = _check("the north tile answers north of the seam (height there is its own)", is_equal_approx(w.height(100, -2400), w.tiles[1].gen.height(100, 0)), true) and ok
	# the north tile's walls stand where its data puts them, 2400 m north
	var W2: Dictionary = w.tiles[1].gen.out
	var hit := 0
	for k in range(0, W2.walls.size(), maxi(1, W2.walls.size() / 200)):
		var c: Vector2 = (W2.walls[k][0] + W2.walls[k][1]) / 2 + w.tiles[1].o
		if w.blocked(c.x, c.y): hit += 1
	ok = _check("north tile walls block at their world place (of %d sampled)" % ceili(W2.walls.size() / float(maxi(1, W2.walls.size() / 200))), hit, ceili(W2.walls.size() / float(maxi(1, W2.walls.size() / 200)))) and ok
	# Kungsleden stays walkable over the seam: no wall within a body of its centre line, from 300 m south of the seam to 1 km north of it
	var D2: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/salka_0_-1.json"))
	var stuck := 0
	var walked := 0.0
	for e in D2.r:
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1:
			var o1: Vector2 = w.tiles[1].o
			var a: Vector2 = p[i] + o1
			var b: Vector2 = p[i + 1] + o1
			var l := a.distance_to(b)
			for s in range(0, int(l)):
				var q := a.lerp(b, s / l)
				if q.y < -900 and q.y > -2200 and absf(q.x) < 1200:
					walked += 1
					if w.blocked(q.x, q.y): stuck += 1
	print("checked %d m of path round the seam" % walked)
	ok = _check("metres of path blocked", stuck, 0) and ok
	# the river's sound goes by the width of the water (water_sound): near_water only knows it within a bank's width, and a lake is still
	var on := Vector2(147, -95)  # on the stream south of the huts
	var nw: Array = w.near_water(on)
	ok = _check("a stream at %s" % on, nw.size() > 0 and nw[0] < 2.0, true) and ok
	var t0 := Time.get_ticks_usec()
	var at_stream := w.water_sound(on)
	print("water_sound on the stream %.2f in %d us, 30 m off %.2f, by the river %.2f" % [at_stream, Time.get_ticks_usec() - t0, w.water_sound(on + Vector2(30, 0)), w.water_sound(Vector2(-540, 565))])
	ok = _check("a stream quieter than the river (1 = yes)", 1 if at_stream > .3 and at_stream < w.water_sound(Vector2(-540, 565)) else 0, 1) and ok
	ok = _check("a stream fades with distance (1 = yes)", 1 if w.water_sound(on + Vector2(30, 0)) < at_stream * .5 else 0, 1) and ok
	ok = _check("a lake's middle is silent", w.water_sound(Vector2(-386, -360)), 0.0) and ok
	ok = _check("silence out on the far ring", w.water_sound(Vector2(5000, 5000)), 0.0) and ok
	# Compare the sound grid with every stretch on both tiles, crossing cells and the seam in both directions.
	var misses := 0
	for i in range(-20, 21):
		for p in [Vector2(i * Terrain.SOUND_CELL, -1200), Vector2(-540, i * Terrain.SOUND_CELL - .01)]:
			if not is_equal_approx(w.water_sound(p), _all_water(w, p)): misses += 1
	ok = _check("water sound differs from a full search", misses, 0) and ok
	ok = _check("spawn is the first tile's", Vector2(w.spawn.x, w.spawn.y).distance_to(Vector2(w.tiles[0].gen.out.spawn.x, w.tiles[0].gen.out.spawn.y)) < .01, true) and ok
	# five minutes' walk along the east edge, inside the band where the ground is lifted to the ring: the seam lookup does not grow (#61)
	var n0: int = w._lifts.size()
	for i in 18000: w.walk_height(1190.0, -330.0 + i * 2.2 / 60.0)
	ok = _check("seam lookup entries added by walking the edge", w._lifts.size() - n0, 0) and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(name: String, got: Variant, want: Variant) -> bool:
	var good: bool = got == want
	print("%s  %s: %s%s" % ["ok  " if good else "FAIL", name, str(got), "" if good else " (want %s)" % str(want)])
	return good


func _all_water(w: WorldView, p: Vector2) -> float:
	var best := 0.0
	for tile in w.tiles:
		var local: Vector2 = p - tile.o
		for line in tile.gen.terrain.water_lines:
			var points: PackedVector2Array = line[0]
			var hw: float = line[1]
			for i in points.size() - 1:
				var d := local.distance_to(Geometry2D.get_closest_point_to_segment(local, points[i], points[i + 1]))
				var fade := clampf(1.0 - (d - hw) / (hw * Terrain.SOUND_REACH), 0.0, 1.0)
				best = maxf(best, sqrt(hw / Terrain.RIVER_HW) * fade * fade)
	return best
