extends SceneTree
const Fixture := preload("res://experiments/urban_fixture.gd")
const Urban := preload("res://world/urban_frontage.gd")

func _init() -> void:
	var fail := 0
	var d := Fixture.joined_data()
	var a := WorldGenerator.new()
	var wa := a.build(d.duplicate(true))
	var b := WorldGenerator.new()
	b.urban_district = Fixture.DISTRICT
	var wb := b.build(d.duplicate(true))
	var rows: Dictionary = b.urban_report.rows
	if wa.solids != wb.solids or wb.solids.size() != 9 or rows.size() != 8:
		print("FAIL building footprint/count change"); fail += 1
	var joined := [0, 1, 2, 3, 4, 6]
	var recipes := {}
	for i in rows:
		var r: Dictionary = rows[i]
		if i in joined:
			if r.get("shared_sides", 0) != 1 or r.get("joined_roof", "") not in ["flat", "flush_gable"] or r.get("hidden_windows", 0) <= 0 or r.get("shallow_entries", 0) != 1:
				print("FAIL contact treatment ", i, " ", r); fail += 1
			recipes[r.get("joined_roof", "")] = true
			# Side walls have no remaining openings when the neighbour is taller.
			if i in [0, 3, 4] and r.get("exposed_shared_windows", -1) != 0:
				print("FAIL hidden wall still has windows: ", i); fail += 1
			if i in [1, 2, 6] and r.get("exposed_shared_windows", 0) <= 0:
				print("FAIL taller building's exposed windows lost: ", i); fail += 1
		else:
			if r.has("joined_roof") or r.has("shared_sides"):
				print("FAIL partial-edge or alley incorrectly joined: ", i); fail += 1
		if not is_equal_approx(wa.solid_h[i][1], wb.solid_h[i][1]):
			print("FAIL mapped wall heights altered: ", i); fail += 1
	if recipes.size() != 2:
		print("FAIL both roof variants not exercised: ", recipes); fail += 1
	# Check actual roof triangle vertices on the north row, where every house
	# is joined and no unrelated roof shares this region. A triangle must fit
	# entirely inside one source footprint (no overhang bridging an alley).
	var nroof := 0
	for m in wb.meshes:
		if m.cls != WorldGenerator.ROOF: continue
		for k in range(0, m.verts.size(), 3):
			var p: Vector3 = (m.verts[k] + m.verts[k+1] + m.verts[k+2]) / 3.0
			if p.z < 4.0 or p.z > 18.0 or p.x < -56.0 or p.x > -5.0 or p.y < 4.0: continue
			nroof += 1
			var contained := false
			for i in [0,2,4,6]:
				var q: PackedVector2Array = wb.solids[i]
				var r := Rect2(q[0], Vector2.ZERO)
				for v in q: r = r.expand(v)
				r = r.grow(.001)
				if [k,k+1,k+2].all(func(j: int) -> bool: return r.has_point(Vector2(m.verts[j].x,m.verts[j].z))): contained = true
			if not contained: print("FAIL roof extends past source footprint ", p); fail += 1
	if nroof < 8: print("FAIL insufficient actual roof triangles checked: ", nroof); fail += 1
	# Geometry contract: identical footprints and even centimetre gaps are not
	# contacts; edge order/winding does not change a real shared boundary.
	var p := Urban._points(Fixture.rect(0,0,10,10))
	var q := Urban._points(Fixture.rect(10,0,10,10))
	q.reverse()
	var c := {0: {poly = p, group = 0}, 1: {poly = q, group = 0}}
	if Urban.shared_walls(c).size() != 2: print("FAIL reverse winding contact"); fail += 1
	c[1].poly = Urban._points(Fixture.rect(10.01,0,10,10))
	if not Urban.shared_walls(c).is_empty(): print("FAIL cm gap"); fail += 1
	c[1].poly = p
	if not Urban.shared_walls(c).is_empty(): print("FAIL duplicate footprints treated as adjoining"); fail += 1
	c[1].poly = Urban._points(Fixture.rect(10,2,10,10))
	if not Urban.shared_walls(c).is_empty(): print("FAIL partial edge"); fail += 1
	print("JOINED_TEST ", JSON.stringify({joined_buildings = joined.size(), actual_north_roof_triangles = nroof, roof_variants = recipes.keys(), failures = fail}))
	quit(fail)
