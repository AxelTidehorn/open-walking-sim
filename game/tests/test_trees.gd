# The tree kinds: crowns as wide as _plant counts on (CROWN_R), wood and a colour for every corner, clumps that shrink into their boughs, cheaper
# stand-ins, and which kinds grow how far north. Fast: one tree of each on flat ground, no place is built.
extends SceneTree

class Flat extends WorldGenerator:
	func height(_x: float, _z: float) -> float: return 0.0

var ok := true

func _check(what: String, good: bool) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	ok = ok and good

func _init() -> void:
	var g := Flat.new()
	g.trees = WorldGenerator.CROWN_R.map(func(_r) -> Array: return [[0.0, 0.0, 1.0]])
	g._draw_trees()
	var names: Array = ["SPRUCE", "PINE", "BIRCH", "LEAFY", "OAK", "MAPLE", "ASPEN", "ROWAN"]  # the order they are drawn in
	_check("a group for each kind", g.out.inst.size() == names.size() and names.size() == WorldGenerator.CROWN_R.size())
	for i in names.size():
		var t: Dictionary = g.out.inst[i]
		var x: Transform3D = t.xforms[0]
		var wide := 0.0
		var foot := INF
		var low := INF
		for v: Vector3 in t.verts:
			wide = maxf(wide, Vector2((x * v).x, (x * v).z).length())
			low = minf(low, (x * v).y)
		for v: Vector3 in t.stem: foot = minf(foot, (x * v).y)
		var tris := [(t.verts.size() + t.stem.size()) / 3, (t.lod.size() + t.stem_lod.size()) / 3]
		var planned: float = WorldGenerator.CROWN_R[WorldGenerator[names[i]]]
		_check("%s: crown %.2f m wide, planned %.2f; from %.2f m; %d triangles, %d far off" % [names[i], wide, planned, low, tris[0], tris[1]], absf(wide - planned) < .3 and tris[1] * 2 < tris[0] + 60 and absf(foot) < .02)
		_check("%s: a colour per corner" % names[i], t.vertex_colors.size() == t.verts.size() + t.stem.size() and t.lod_colors.size() == t.lod.size() + t.stem_lod.size())
		if t.cls == WorldGenerator.LEAF:
			_check("%s: high enough to count as a tree in the sky-light map" % names[i], low > 1.0)
			var off := 0
			for k in t.verts.size():
				var c: Color = t.vertex_colors[k]
				if t.verts[k].distance_to((Vector3(c.r, c.g, c.b) - Vector3(.5, 0, .5)) * WorldGenerator.CLUMP_BOX) > 2.6: off += 1
			_check("%s: clumps know their middle (%d do not)" % [names[i], off], off == 0)
	g.out.inst.clear()
	g._draw_bushes([[0.0, 0.0, 1.0]])
	var b: Dictionary = g.out.inst[0]
	_check("bush: %d triangles, %d far off" % [(b.verts.size() + b.stem.size()) / 3, (b.lod.size() + b.stem_lod.size()) / 3], (b.lod.size() + b.stem_lod.size()) * 2 < b.verts.size() + b.stem.size())
	_check("bush: a colour per corner", b.vertex_colors.size() == b.verts.size() + b.stem.size() and b.lod_colors.size() == b.lod.size() + b.stem_lod.size())
	var grows := func(at: float) -> Array:
		g.lat = at
		var n := {}
		for k in 4000: n[g._kind(false, k * 7.0, k * 3.0, [0, 112, 116][k % 3])] = true
		return n.keys()
	var south: Array = grows.call(57.0)
	var north: Array = grows.call(66.6)
	_check("oak, maple, aspen, rowan and lime in Småland", [WorldGenerator.OAK, WorldGenerator.MAPLE, WorldGenerator.ASPEN, WorldGenerator.ROWAN, WorldGenerator.LEAFY].all(func(k: int) -> bool: return k in south))
	_check("no oak, maple or lime by the Arctic Circle", not [WorldGenerator.OAK, WorldGenerator.MAPLE, WorldGenerator.LEAFY].any(func(k: int) -> bool: return k in north) and WorldGenerator.ASPEN in north and WorldGenerator.ROWAN in north)
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
