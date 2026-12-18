extends SceneTree
# Sälka's tiles while walking (D-007 step 2): at the spawn only Sälka's own tile is built and the far ring stands over the north square;
# walking towards it the north tile is built on a thread and added a few ms a frame, then the ring's piece goes; walking away it is dropped
# and the ring comes back. The seam meets as when both are built at the start, and the north tile's walls block only while it is loaded.
# godot --headless --script tests/test_tile_stream.gd (project imported once)

var ok := true


func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	var w := WorldView.new(holder, ShaderMaterial.new())
	var added := []
	w.tile_added.connect(func(t: Dictionary) -> void: added.append(t.k))
	w.build("salka")
	_check("tiles at the spawn", w.tiles.size(), 1)
	_check("the ring stands over the north square", _shown(w, Vector2i(0, -1)), true)
	_check("no ring over Sälka's own square", _shown(w, Vector2i(0, 0)), false)
	# walk towards the seam: within LOAD_AT of the north square
	var me := Vector2(20, -1200 + WorldView.LOAD_AT - 50)
	var t0 := Time.get_ticks_msec()
	var worst := 0.0
	var last := Time.get_ticks_usec()
	var frames := 0
	while (w.tiles.size() < 2 or w._adding) and Time.get_ticks_msec() - t0 < 180000:
		w.update_stream(me)
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		frames += 1
	print("north tile loaded in %d ms over %d frames, worst frame %.1f ms (headless: script time only, no drawing)" % [Time.get_ticks_msec() - t0, frames, worst])
	_check("tiles after walking north", w.tiles.size(), 2)
	_check("tile_added said so (the first tile at the build)", added, [Vector2i(0, 0), Vector2i(0, -1)])
	_check("the ring's piece is gone over the north tile", _shown(w, Vector2i(0, -1)), false)
	_check("worst frame under 40 ms while it came (1 = yes)", 1 if worst < 40.0 else 0, 1)
	var step := 0.0
	for i in 2381:
		var x := -1190.0 + i
		step = maxf(step, absf(w.height(x, -1200.01) - w.height(x, -1199.99)))
	print("worst step across the seam %.2f m" % step)
	_check("seam step under 0.1 m (1 = yes)", 1 if step < .1 else 0, 1)
	_check("the north tile answers north of the seam", is_equal_approx(w.height(100, -2400), w.tiles[1].gen.height(100, 0)), true)
	var W2: Dictionary = w.tiles[1].gen.out
	var wall: Vector2 = (W2.walls[0][0] + W2.walls[0][1]) / 2 + w.tiles[1].o
	_check("a north tile wall blocks", w.blocked(wall.x, wall.y), true)
	var node: Node3D = w.tiles[1].node
	# walk away south: past DROP_AT
	w.update_stream(Vector2(20, -1200 + WorldView.DROP_AT + 50))
	_check("tiles after walking away", w.tiles.size(), 1)
	_check("the ring is back over the north square", _shown(w, Vector2i(0, -1)), true)
	_check("its nodes go", node.is_queued_for_deletion(), true)
	_check("its wall no longer blocks", w.blocked(wall.x, wall.y), false)
	_check("walking there follows the ring", is_equal_approx(w.walk_height(100, -2400), w.far.far_height(Vector2(100, -2400))), true)
	# a jump onto the north tile (returning to a photo there) builds it at once
	_check("a spot on the north tile needs it", w.needs_tile(Vector2(20, -2400)), true)
	await w.load_at(Vector2(20, -2400))
	_check("tiles after a jump there", w.tiles.size(), 2)
	_check("the spot is on a loaded tile", w.inside(20, -2400), true)
	w.close()
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _shown(w: WorldView, k: Vector2i) -> bool:  # the far ring's piece over square k is drawn
	var m: Array = w.chunks.get(k, [])
	return not m.is_empty() and m.all(func(mi: MeshInstance3D) -> bool: return mi.visible)


func _check(what: String, got: Variant, want: Variant) -> void:
	var good: bool = got == want
	print("%s %s: %s" % ["ok   " if good else "FAIL ", what, got])
	ok = ok and good
