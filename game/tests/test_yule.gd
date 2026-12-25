extends SceneTree
# Christmas lights (world/yule.gd): some houses none, some a little, a few all in; nothing in a street or a wall; only in winter.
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
	if groups.size() != 3: bad += 1; print("FAIL %d kinds of lights, not 3" % groups.size())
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
		if q.xforms.size() < 100: bad += 1; print("FAIL too few")
	var low := 0
	for t: Transform3D in groups[0].xforms:
		var m := t * Vector3(0, 0, .5)
		if not m.is_finite() or absf(t.basis.determinant()) < 1e-6: bad += 1; print("FAIL a broken string at %s" % t); break
		if m.y < g.height(m.x, m.z) - .3: low += 1
		if m.y < g.height(m.x, m.z) + 1.9 and g.in_street(Vector2(m.x, m.z), -.3, false): bad += 1; print("FAIL a string across the street at %s" % m)
	if low > 0: bad += 1; print("FAIL %d strings under the ground" % low)
	print("test_yule: %s" % ("PASS" if bad == 0 else "FAIL"))
	quit(mini(bad, 1))
