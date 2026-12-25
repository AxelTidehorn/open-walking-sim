extends SceneTree
# Christmas lights (world/yule.gd): some houses none, some a little, a few all in; the town's spruce, garlands and masts stand where they can; nothing in a street or a wall; only in winter.
# godot --headless --path game --script res://tests/test_yule.gd

func _initialize() -> void:
	var bad := 0
	for c in [[180, 0.0], [300, 0.0], [355, 1.0], [1, 1.0], [60, 0.0]]:
		if Atmosphere.yule(c[0], 18.0, true).x != c[1]: bad += 1; print("FAIL day %d: %s of the houses" % [c[0], Atmosphere.yule(c[0], 18.0, true).x])
	var part := Atmosphere.yule(20, 18.0, true).x
	if part < .6 or part > .95: bad += 1; print("FAIL 20 January: %.2f" % part)
	if Atmosphere.yule(355, 2.0, true).y >= Atmosphere.yule(355, 18.0, true).y: bad += 1; print("FAIL none is switched off at night")
	var g := WorldGenerator.new()
	var out := g.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json")))
	var groups: Array = out.inst.filter(func(q: Dictionary) -> bool: return q.cls == WorldGenerator.YULE)
	var of := func(mesh: Array) -> Array:  # what is drawn with this mesh
		for q: Dictionary in groups: if q.verts == mesh[0]: return q.xforms
		return []
	var strings: Array = of.call(Yule._string())
	for m in [[Yule._string(), 5000], [Yule._arch(), 1000], [YuleTown.flare(), 20], [YuleTown._spruce(), 1], [YuleTown._garland(), 10], [YuleTown._mast(), 1]]:
		var n: int = of.call(m[0]).size()
		if n < m[1]: bad += 1; print("FAIL only %d of a thing of %d triangles" % [n, m[0][0].size() / 3])
	if g.town_tree == null or g.in_street(g.town_tree, 2.0) or g.near_building(g.town_tree.x, g.town_tree.y, 3.0): bad += 1; print("FAIL the town's spruce at %s" % g.town_tree)
	for t: Transform3D in of.call(YuleTown._garland()):
		if t.origin.y < g.height(t.origin.x, t.origin.z) + 4.7: bad += 1; print("FAIL a garland too low for a lorry at %s" % t.origin); break
	for t: Transform3D in of.call(YuleTown._mast()):
		if g.in_street(Vector2(t.origin.x, t.origin.z), .3): bad += 1; print("FAIL a mast in the street at %s" % t.origin)
	var lit := {}  # 2 m cells with a string in them, to find the houses that go without
	for t: Transform3D in strings: lit[Vector2i(roundi(t.origin.x / 2), roundi(t.origin.z / 2))] = true
	var bare := 0
	for si in g.yard:
		if g.solid_kind[si] != "house" or Yule.mood(Yule._h(Yule._middle(out.solids[si]), 800)) != Yule.ALL_IN: continue
		var c := Yule._middle(out.solids[si]) / 2.0
		var any := false
		for x in range(-12, 13): for z in range(-12, 13): any = any or lit.has(Vector2i(roundi(c.x) + x, roundi(c.y) + z))
		if not any: bare += 1
	if bare > 0: bad += 1; print("FAIL %d houses that go all in have nothing" % bare)
	var homes := 0
	var moods := [0, 0, 0, 0]
	for si in g.solid_kind.size():
		if g.solid_kind[si] != "house": continue
		homes += 1
		moods[Yule.mood(Yule._h(Yule._middle(out.solids[si]), 800))] += 1
	print("%d houses: %d nothing outside, %d a little, %d more, %d all in" % ([homes] + moods))
	if moods[0] < homes * .3 or moods[1] < homes * .2 or moods[3] < homes * .03 or moods[3] > homes * .13: bad += 1; print("FAIL the mix of houses")
	for q in groups:
		print("%d instances of %d triangles" % [q.xforms.size(), q.verts.size() / 3])
	var low := 0
	for t: Transform3D in strings:
		var m := t * Vector3(0, 0, .5)
		if not m.is_finite() or absf(t.basis.determinant()) < 1e-6: bad += 1; print("FAIL a broken string at %s" % t); break
		if m.y < g.height(m.x, m.z) - .3: low += 1
		if m.y < g.height(m.x, m.z) + 1.9 and g.in_street(Vector2(m.x, m.z), -.3, false): bad += 1; print("FAIL a string across the street at %s" % m)
	if low > 0: bad += 1; print("FAIL %d strings under the ground" % low)
	print("test_yule: %s" % ("PASS" if bad == 0 else "FAIL"))
	quit(mini(bad, 1))
