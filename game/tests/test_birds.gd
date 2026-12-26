# Model and placement checks on a synthetic, level patch. No OSM data required.
extends SceneTree

var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _init() -> void:
	var gen := WorldGenerator.new()
	gen.terrain = Terrain.new({x0 = -50, step = 100, n = 2, dm = [30, 30, 30, 30]})
	var seed_before := gen.seed
	var props := [[1.0, 4.0], [3.0, 2.0]]
	for species in ["blames", "talgoxe", "domherre", "koltrast", "skata"]:
		gen._perch(props, 1.2, 1.0, [species])
		gen._bird_group(species, gen.perches[species])
		var group: Dictionary = gen.out.inst.back()
		check(group.xforms.size() == 2 and group.xforms[0].origin.is_equal_approx(Vector3(1, 4.2, 4)), species + " perch")
		check(group.cols[0].r > 0 and group.cols[0].a == 0, species + " head pivot")
		var low := INF
		var parts := {}
		for i in group.verts.size():
			low = minf(low, group.verts[i].y)
			parts[group.vertex_colors[i].a] = true
		check(absf(low) < .001, species + " feet")
		check(parts.size() == 5, species + " motion masks")

	# Find one swan candidate, test open water, a narrow channel and a bridge at the same spot.
	var p := Vector2.ZERO
	for i in 100:
		var roll := WorldGenerator._hash(i, 0, 71)
		if roll > .3 and roll < .49:
			p.x = i
			break
	var a := p - Vector2(0, 100)
	gen.terrain.water_lines = [[PackedVector2Array([a, p]), 10.0]]
	var cell := gen.terrain._gc(p)
	gen.terrain.water[cell] = [[a, p, 10.0, 2.0, 2.0, false]]
	gen._ducks()
	var swan: Dictionary = gen.out.inst.back()
	check(swan.species == "knolsvan" and swan.cols[0].a * 4 == 1.5, "swan swimming radius")
	check(swan.xforms[0].origin.y == 2.0, "swan water level")
	gen.terrain.bridge_spans = [[p, p + Vector2.ONE, 10.0]]
	gen._ducks()
	gen.terrain.bridge_spans.clear()
	gen.terrain.water[cell][0][2] = 1.0
	gen._ducks()
	check(gen.out.inst.size() == 6, "no swans by bridges or on narrow water")
	for g in gen.out.inst:
		check(g.cls == WorldGenerator.BIRD and g.verts.size() == g.vertex_colors.size(), g.species + " vertex colours")
		check(g.verts.size() > 0 and g.verts.size() % 3 == 0, g.species + " complete triangles")
	check(gen.seed == seed_before, "bird placement must not advance the town RNG")
	print("PASS birds" if not failures else "FAIL birds")
	quit(failures)
