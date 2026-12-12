extends SceneTree
# WorldView._tiles: cutting a static mesh into tiles keeps every triangle, each tile is as large as its triangles need and holds only its own.
# godot --headless --script tests/test_tiles.gd (project imported once)

func _init() -> void:
	var holder := Node.new()
	var w := WorldView.new(holder, ShaderMaterial.new())
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for cell in [[5.0, 300], [30.0, 100], [200.0, 60]]:  # fine ground near the middle, coarse rings far out, as the fjäll has
		var st: float = cell[0]
		for j in cell[1]:
			for i in cell[1]:
				var o := Vector3((i - cell[1] / 2) * st, 0, (j - cell[1] / 2) * st)
				for q in [Vector3(0, 0, 0), Vector3(st, 0, 0), Vector3(st, 0, st)]:
					v.append(o + q)
					c.append(Color(i, j, st))
	var bad := 0
	var n := 0
	var tiles := w._tiles(Mesh.PRIMITIVE_TRIANGLES, v, c)
	for am in tiles:
		var a: Array = am.surface_get_arrays(0)
		var tv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		n += tv.size()
		var e := tv[1].x - tv[0].x
		var t := WorldView.TILE * 2.0
		while t < e * 16.0: t *= 2.0
		for i in range(0, tv.size(), 3):
			if tv[i + 1].x - tv[i].x != e or floori(tv[i].x / t) != floori(tv[0].x / t) or floori(tv[i].z / t) != floori(tv[0].z / t): bad += 1
	print("triangles ", v.size() / 3, " -> ", n / 3, " in ", tiles.size(), " tiles; misplaced ", bad)
	if n != v.size(): bad += 1; print("FAIL triangles lost or doubled")
	if tiles.size() > 200: bad += 1; print("FAIL too many tiles")
	holder.free()
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
