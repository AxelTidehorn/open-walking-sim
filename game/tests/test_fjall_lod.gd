extends SceneTree
# Sälka's ground drawn coarser with distance (WorldView._patches, #45): every patch's coarser copies cover the same ground as its full
# one and keep the same outline, point for point, so patches meet without a crack whichever copy each one draws, the switch going either way.
# godot --headless --script tests/test_fjall_lod.gd (project imported once)


func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.keep_build = true
	w.stream = false  # both tiles: the north one has an open side to the far ring on three sides, the first one too
	w.build("salka")
	var ok := true
	for tl in w.tiles:
		var g: Dictionary = tl.gen.out.meshes.filter(func(m: Dictionary) -> bool: return m.get("ground", false))[0]
		var full := 0
		var tris := [0, 0, 0]
		var bad_outline := 0
		var bad_area := 0
		var bad_keys := 0
		var levels := 0
		for p: Array in g.pieces:
			var pv: PackedVector3Array = p[0]
			var idx: PackedInt32Array = p[2]
			var lods: Dictionary = p[3]
			full += idx.size() / 3
			tris[0] += idx.size() / 3
			var outline := _outline(pv, idx)
			var area := _area(pv, idx)
			var last := -1.0
			var lvl := 1
			for key: float in lods:
				var li: PackedInt32Array = lods[key]
				tris[lvl] += li.size() / 3
				lvl += 1
				if key <= last: bad_keys += 1
				last = key
				if _outline(pv, li) != outline: bad_outline += 1
				if absf(_area(pv, li) - area) > .01: bad_area += 1
			levels = maxi(levels, lods.size())
		var t0 := Time.get_ticks_msec()
		WorldView._patches(g, tl.gen.terrain, tl.half)
		print("tile %s: %d patches in %d ms, triangles full %d, coarser copies %s" % [tl.o, g.pieces.size(), Time.get_ticks_msec() - t0, tris[0], tris.slice(1)])
		ok = _check("full copies draw the whole ground (tile %s)" % tl.o, full, g.verts.size() / 3) and ok
		ok = _check("coarser copies with another outline than the full one", bad_outline, 0) and ok
		ok = _check("coarser copies covering more or less ground", bad_area, 0) and ok
		ok = _check("lod keys not rising", bad_keys, 0) and ok
		ok = _check("patches have coarser copies (1 = yes)", 1 if levels == 2 and tris[2] < tris[0] * .7 else 0, 1) and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


# a mesh's edges that only one of its triangles has: where it meets its neighbours. As xz in centimetres, sorted
static func _outline(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var n := {}
	for i in range(0, idx.size(), 3):
		for k in 3:
			var a := Vector2i(roundi(v[idx[i + k]].x * 100), roundi(v[idx[i + k]].z * 100))
			var b := Vector2i(roundi(v[idx[i + (k + 1) % 3]].x * 100), roundi(v[idx[i + (k + 1) % 3]].z * 100))
			var e := Vector4i(a.x, a.y, b.x, b.y) if a < b else Vector4i(b.x, b.y, a.x, a.y)
			n[e] = n.get(e, 0) + 1
	var out := []
	for e: Vector4i in n: if n[e] == 1: out.append(e)
	out.sort()
	return out


static func _area(v: PackedVector3Array, idx: PackedInt32Array) -> float:  # on the map, signed: a triangle turned over would subtract
	var s := 0.0
	for i in range(0, idx.size(), 3):
		var a := Vector2(v[idx[i]].x, v[idx[i]].z)
		s += (Vector2(v[idx[i + 1]].x, v[idx[i + 1]].z) - a).cross(Vector2(v[idx[i + 2]].x, v[idx[i + 2]].z) - a) / 2
	return s


func _check(name: String, got: Variant, want: Variant) -> bool:
	var good: bool = got == want
	print("%s  %s: %s%s" % ["ok  " if good else "FAIL", name, str(got), "" if good else " (want %s)" % str(want)])
	return good
