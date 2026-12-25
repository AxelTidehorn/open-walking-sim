extends SceneTree
# Hand-made corrections (world/edits.gd, D-013): they find their house, survive a damaged file, and move nothing further off in the town. And the editor
# (editor.gd): pick, change, undo, saved each time.

var fail := 0


func check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	fail += int(not ok)


func data() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/vrigstad.json"))


func far_from(q: Vector2, spots: Array) -> bool: return spots.all(func(s: Vector2) -> bool: return s.distance_to(q) > 80.0)


func _initialize() -> void:
	await process_frame
	Edits.folder = "user://test_edits"
	Edits.shipped = "user://test_edits_none"
	DirAccess.remove_absolute(Edits.path("vrigstad"))
	var D := data()
	var ell := PackedVector2Array([Vector2(0, 0), Vector2(10, .5), Vector2(9.7, 5), Vector2(5, 5.2), Vector2(5.2, 9), Vector2(.2, 9)])
	var sq := Edits.squared(ell)
	check("an L made square", range(6).all(func(i: int) -> bool: return sq[i].distance_to(ell[i]) < .7 and absf((sq[(i + 1) % 6] - sq[i]).dot(sq[i] - sq[i - 1])) < .01))
	var slant := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(6, 6), Vector2(0, 6)])
	check("a slanted one left as it is", Edits.squared(slant) == slant)
	var keys: Array = D.b.map(Edits.key)
	var villas := range(D.b.size()).filter(func(i: int) -> bool: return D.b[i].size() > 3 and D.b[i][3] == "villa" and keys[i].area > 80 and Vector2(keys[i].at[0], keys[i].at[1]).length() < 500)
	var a: int = villas[3]
	var b: int = villas[villas.size() / 2]
	var c: int = villas[-4]
	check("no file is no edits", Edits.read("vrigstad") == Edits.none().merged({error = false}))
	check("every building finds itself", range(keys.size()).filter(func(i: int) -> bool: return Edits.find(keys, keys[i]) != i).size() == 0)
	var gone := {at = [9000.0, 0.0], area = 100.0, remove = true}
	# the garden: turned, its door on a gable, a plot of its own with a hedge and a gate in the side away from the street
	var h: int = villas.filter(func(i: int) -> bool: return D.b[i][1].size() == 5 and keys[i].area < 200 and i not in [a, b, c])[8]
	var mid := Vector2(keys[h].at[0], keys[h].at[1])
	var ring := WorldGenerator.pts(D.b[h][1]).slice(0, -1)
	var short := 0 if ring[0].distance_to(ring[1]) < ring[1].distance_to(ring[2]) else 1
	var gable := (ring[short] + ring[short + 1]) / 2
	var own := [mid + Vector2(-13, -12), mid + Vector2(14, -12), mid + Vector2(14, 13), mid + Vector2(-13, 13)].map(func(q: Vector2) -> Array: return [q.x, q.y])
	var yard: Dictionary = keys[h].merged({turn = 20, front = [gable.x, gable.y], plot = own, fence = "low_hedge", opening = {at = [mid.x - 13, mid.y], kind = "gate"}})
	var edits := [keys[a].merged({remove = true}), keys[b].merged({colour = "white", floors = 2}), keys[c].merged({kind = "shed"}), gone, yard]
	check("saved and read back", Edits.save("vrigstad", {houses = edits}) and Edits.read("vrigstad").houses.size() == 5 and not Edits.read("vrigstad").error)
	var E := data()
	var lost := Edits.lay(E, Edits.read("vrigstad"))
	check("an edit without its house is reported", lost.size() == 1 and lost[0].at[0] == 9000.0)
	check("one house gone, two changed", E.b.size() == D.b.size() - 1 and E.b[b - 1][2] == 2.0 and E.b[b - 1][4].paint == ["#d6d2c6", "wood"] and E.b[c - 1][3] == "shed")

	var g0 := WorldGenerator.new()
	var g1 := WorldGenerator.new()
	var A := g0.build(D)
	var B := g1.build(E)
	var si := range(g1.solid_edit.size()).filter(func(i: int) -> bool: return g1.solid_edit[i].has("raw"))[0] as int
	var want: Vector2 = Edits.turned([gable], WorldGenerator._centre(ring), 20.0)[0]
	check("turned, with its door on the gable", WorldGenerator._centre(B.solids[si]).distance_to(mid) < .2 and g1.fronts[si][0].distance_to(want) < 2.0 and absf(g1.fronts[si][1].dot((want - mid).normalized())) > .95)
	var mine: Array = g1.plot_fence.filter(func(f: Array) -> bool: return f[2] == si)
	check("its own plot, hedged, open at the gate: %d sections" % mine.size(), g1.plots[si] == WorldGenerator.pts(own) and mine.size() > 20 and mine.all(func(f: Array) -> bool: return ((f[0] + f[1]) / 2).distance_to(mid + Vector2(-13, 0)) >= .8))
	check("no neighbour's plot reaches into it", range(g1.solid_edit.size()).all(func(i: int) -> bool: return i == si or not g1.plots.has(i) or Geometry2D.intersect_polygons(g1.plots[i], g1.plots[si]).all(func(p: PackedVector2Array) -> bool: return WorldGenerator.area(p) < .5)))
	var doorless := range(g0.solid_kind.size()).filter(func(i: int) -> bool: return g0.solid_kind[i] == "house" and WorldGenerator.area(A.solids[i]) >= 30.0 and g0.solid_look[i].get("kind", "") == "house" and not g0.fronts.has(i)).size()
	check("every house has a door: %d without" % doorless, doorless == 0)
	var off := 0
	for i: int in [a, b, h, villas[20], villas[60]]:  # what the editor shows is what is built
		var full: WorldGenerator = g0 if i != h else g1
		var o := WorldGenerator.outline(D, {houses = [yard] if i == h else []}, Vector2(keys[i].at[0], keys[i].at[1]))
		var k: int = range(o.solid_edit.size()).filter(func(n: int) -> bool: return o.solid_edit[n].get("id", -1) == i)[0]
		var n: int = range(full.out.solids.size()).filter(func(m: int) -> bool: return full.out.solids[m] == o.out.solids[k])[0]
		if o.plots.get(k) != full.plots.get(n) or o.fronts.get(k) != full.fronts.get(n) or o.openings.get(k) != full.openings.get(n): off += 1; print("     ", i, o.openings.get(k), full.openings.get(n), o.fronts.get(k), full.fronts.get(n))
	check("the editor's plots, doors and openings are the town's: %d differ" % off, off == 0)
	var spots := [a, b, c, h].map(func(i: int) -> Vector2: return Vector2(keys[i].at[0], keys[i].at[1]))
	for side in [[A, B, "gone"], [B, A, "new"]]:
		var moved := 0
		for j in side[0].inst.size():
			if side[0].inst[j].cls == WorldGenerator.BIRD: continue  # a town-wide choice of perches, and they fly about anyway
			var there := {}
			if j < side[1].inst.size(): for t in side[1].inst[j].xforms: there[t] = true
			for t: Transform3D in side[0].inst[j].xforms: if not there.has(t) and far_from(Vector2(t.origin.x, t.origin.z), spots): moved += 1
		var walls := {}
		for w in side[1].walls: walls[w] = true
		for w in side[0].walls: if not walls.has(w) and far_from(w[0], spots): moved += 1
		check("nothing %s more than 80 m from an edit: %d" % [side[2], moved], moved == 0)

	var f := FileAccess.open(Edits.path("vrigstad"), FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"houses\": [{\"at\": [1")
	f.close()
	check("a damaged file is an error, not an empty list", Edits.read("vrigstad").error)
	var ed: Control = preload("res://editor.gd").new()
	root.add_child(ed)
	ed.open("vrigstad")
	ed.pick(spots[0])
	ed.change("remove", true)
	check("the editor leaves it alone", Edits.read("vrigstad").error and ed.edits.is_empty())
	ed.free()
	DirAccess.remove_absolute(Edits.path("vrigstad"))
	ed = preload("res://editor.gd").new()
	root.add_child(ed)
	var said := [0]
	ed.changed_place.connect(func() -> void: said[0] += 1)
	ed.open("vrigstad")
	ed.pick(Vector2(9000, 0))
	check("nothing picked off the map", ed.picked == -1 and not ed.house_box.visible)
	ed.pick(spots[1])
	check("a tap picks the house", ed.picked == b and not ed.kind.disabled)
	ed.change("floors", 3)
	ed.change("colour", "brick")
	check("two changes are one edit", ed.edits.size() == 1 and Edits.read("vrigstad").houses[0].floors == 3.0 and Edits.read("vrigstad").houses[0].colour == "brick" and said[0] == 2)
	var out := "user://test_edits_out.json"
	ed._write_out(out, Edits.text_of(ed.all), 0)
	var got := Edits._file(out)
	check("exported: the same edits, a whole file", got.there and not got.error and got.houses.size() == 1 and got.houses[0].colour == "brick" and got.base == Edits.none() and "Exporterad" in ed.say.text and not ed.share.disabled)
	ed._write_out("user://no_such_folder/x.json", "x", 0)
	check("a file that cannot be written is told", "Kunde inte" in ed.say.text)
	DirAccess.remove_absolute(out)
	# somebody else's file: looked at first, then taken or not
	var give := func(more: Dictionary, houses: Array, drawn := []) -> void:
		var o := FileAccess.open(out, FileAccess.WRITE)
		o.store_string(Edits.text_of({houses = houses, drawn = drawn}, more))
		o.close()
	var settle := func() -> void: while ed.check.disabled: await process_frame
	var had: Dictionary = ed.all.duplicate(true)
	var other: Dictionary = keys[a].merged({colour = "white"})
	var same: Dictionary = keys[b].merged({colour = "red"})
	give.call({place = "moheda"}, [other])
	ed.take_in(out)
	check("a file of another town is refused", ed.trial.is_empty() and "Moheda" in ed.say.text and ed.all == had)
	give.call({place = "vrigstad"}, [keys[a].merged({colour = "pink"})])
	ed.take_in(out)
	check("and a broken one", ed.trial.is_empty() and "går inte att läsa" in ed.say.text and ed.all == had)
	var o := FileAccess.open(out, FileAccess.WRITE)
	o.store_string('{"version": 1, "houses": [{"at": [1e999, 0], "area": 90, "colour": "red"}]}')
	o.close()
	check("no place at infinity", Edits._file(out).error)
	give.call({place = "vrigstad"}, had.houses)
	ed.take_in(out)
	check("nothing new is told", ed.trial.is_empty() and "inget nytt" in ed.say.text)
	var yard_: Dictionary = {kind = "gravel", shape = [[700, 700], [720, 700], [720, 720]]}
	give.call({place = "vrigstad"}, [other, same, {at = [5000, 5000], area = 90, colour = "red"}], [yard_])
	ed.take_in(out)
	await settle.call()
	await process_frame
	ed.change("colour", "grey")
	check("three new, one clash, one lost: %s" % ed.say.text, "3 ändringar" in ed.say.text and "1 gäller" in ed.say.text and "1 hittar inte" in ed.say.text and ed.offer.visible and ed.take_first.visible)
	check("shown, not saved", ed.edits.size() == 2 and ed.all.drawn.size() == 1 and Edits.read("vrigstad").houses.size() == 1 and Edits.read("vrigstad").drawn.is_empty())
	ed._end_trial(false)
	check("let be: all as before", ed.all == had and not ed.offer.visible and not ed.locked and ed.notes.get_child_count() == 0)
	ed.take_in(out)
	await settle.call()
	ed._end_trial(true)
	var now := Edits.read("vrigstad")
	check("taken, one's own first", now.houses.size() == 2 and now.drawn.size() == 1 and now.houses.any(func(e: Dictionary) -> bool: return e.get("floors") == 3.0 and e.colour == "brick"))
	ed.step_back()
	check("undone in one step", Edits.read("vrigstad").houses.size() == 1 and Edits.read("vrigstad").drawn.is_empty())
	ed.take_in(out)
	await settle.call()
	ed.take_first.button_pressed = true
	await settle.call()
	ed._end_trial(true)
	now = Edits.read("vrigstad")
	check("theirs first", now.houses.size() == 2 and now.houses.any(func(e: Dictionary) -> bool: return e.colour == "red" and not e.has("floors")))
	ed.step_back()
	var ship := Edits.none().merged({houses = [other]}, true)
	check("what shipped with the place is not theirs", Edits.joined(Edits.none(), ship, ship, true).new.is_empty())
	DirAccess.remove_absolute(out)
	ed.pick(spots[1])
	ed.change("floors", null)
	check("as on the map again", not Edits.read("vrigstad").houses[0].has("floors"))
	ed.change("", null)
	check("the house put back", Edits.read("vrigstad").houses.is_empty())
	ed.canvas.size = Vector2(1000, 700)
	var at_px := func(q: Vector2) -> Vector2: return ed.base.position + q * ed.zoom
	var pull := func(from: Vector2, to: Vector2) -> void:  # as a finger does it
		for step in [[from, true], [to, false]]:
			if not step[1]:
				var m := InputEventMouseMotion.new()
				m.position = at_px.call(to)
				ed._on_map(m)
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = step[1]
			ev.position = at_px.call(step[0])
			ed._on_map(ev)
	var old: PackedVector2Array = ed.near.plots[ed.solid]
	var to: Vector2 = old[0] + (old[0] - spots[1]).normalized() * 3.0
	pull.call(old[0], to)
	check("a corner dragged", ed.edits.size() == 1 and ed.edits[0].plot.size() == old.size() and ed.near.plots[ed.solid][0].distance_to(to) < .1)
	pull.call(ed.near.plots[ed.solid][0], ed.near.plots[ed.solid][0] + (spots[1] - to) * 3.0)
	check("not across itself", ed.near.plots[ed.solid][0].distance_to(to) < .1)
	var back: Vector2 = spots[1] - ed.near.fronts[ed.solid][1] * 30.0
	pull.call(ed.near.fronts[ed.solid][0] + ed.near.fronts[ed.solid][1] * ed.DOOR_OUT, back)
	check("the door dragged to the other side", ed.edits[0].has("front") and ed.near.fronts[ed.solid][1].dot((back - spots[1]).normalized()) > .9)
	ed.change("opening", "gate")
	ed.change("fence", "none")
	ed.turn(5.0)
	ed.turn(-5.0)
	check("way in, fence, turned and back", ed.edits[0].opening.kind == "gate" and ed.near.openings[ed.solid][1] < 1.0 and not ed.near.plot_fence.any(func(f: Array) -> bool: return f[2] == ed.solid) and not ed.edits[0].has("turn"))
	# trees: one planted, one of the generator's own taken away and one moved
	ed.draw_new("tree")
	var free: Vector2 = range(400).map(func(i: int) -> Vector2: return ed.grove + Vector2.from_angle(i * 2.4) * (3.0 + i * .2)).filter(func(q: Vector2) -> bool: return not ed.near.in_street(q, 2.0) and ed.near._house_dist(q, 9.0) > 8.0 and ed._trees().all(func(t: Array) -> bool: return t[0].distance_to(q) > 5.0))[0]
	ed.tree_kind.select(3)
	ed.pick(free)
	check("an oak planted", Edits.read("vrigstad").trees.size() == 1 and ed._trees().any(func(t: Array) -> bool: return t[0].distance_to(free) < .1 and t[2] == WorldGenerator.OAK and t[1] > .9))
	ed.finish()
	ed.draw_new("tree")
	var wild: Array = ed._trees().filter(func(t: Array) -> bool: return t[0].distance_to(free) > 25.0 and t[0].distance_to(ed.grove) < 80.0)
	var many: int = ed._trees().size()
	ed.pick(wild[0][0])
	ed._set_tree({})
	check("one taken away, none in its place", ed._trees().size() == many - 1 and ed._trees().all(func(t: Array) -> bool: return t[0].distance_to(wild[0][0]) > 1.0))
	ed.pick(wild[0][0] + Vector2(60, 0) if wild.size() < 2 else wild[1][0])
	ed.change("remove", true)  # nothing else is picked: the house stays
	pull.call(ed.tree, ed.tree + Vector2(1.0, .5))
	check("one moved: %s" % [ed.all.trees], ed.all.trees.size() == 4 and ed.all.trees[2].remove and ed._trees().size() == many - 1)
	var street_at := Vector2(ed.roads[0][0].x, ed.roads[0][0].y)
	ed.tree = Vector2.INF
	ed.grove = street_at
	ed._refresh()
	ed.pick(street_at)
	check("none on the street: %s" % ed.say.text, ed.all.trees.size() == 4 or not ed.tree.is_equal_approx(street_at))
	ed.finish()
	while ed.all.trees.size(): ed.step_back()
	ed.pick(spots[1])
	# moved, with what one has set round it; and a new one, tapped out crooked
	var from: Vector2 = ed._middle(ed.picked)
	var door: Vector2 = ed.near.fronts[ed.solid][0]
	var plot0: Vector2 = WorldGenerator.pts(ed.edits[0].plot)[0]
	pull.call(from, from + Vector2(6, -4))
	check("moved, its plot and door with it", ed._middle(ed.picked).distance_to(from + Vector2(6, -4)) < .1 and WorldGenerator.pts(ed.edits[0].plot)[0].distance_to(plot0 + Vector2(6, -4)) < .15 and WorldGenerator._centre(ed.near.out.solids[ed.solid]).distance_to(ed._middle(ed.picked)) < .3 and ed.near.fronts[ed.solid][0].distance_to(door + Vector2(6, -4)) < .3)
	ed.draw_new("house")
	for q in [Vector2(900, 900), Vector2(912, 900.6), Vector2(911.5, 908), Vector2(900.3, 907.4)]: ed.pick(q)
	ed.finish()
	var fresh: Dictionary = ed.edits[-1]
	var r4 := WorldGenerator.pts(fresh.get("new", [[0, 0], [1, 0], [2, 1], [1, 5]]))
	check("a new house, its corners square: %s" % [r4], ed.picked == ed.houses.size() and range(4).all(func(i: int) -> bool: return absf((r4[(i + 1) % 4] - r4[i]).normalized().dot((r4[i] - r4[i - 1]).normalized())) < .02) and ed.solid >= 0)
	ed.change("colour", "red")
	pull.call(ed._middle(ed.picked), Vector2(950, 950))
	check("changed and moved as any other", ed.edits.size() == 2 and ed.edits[-1].colour == "red" and ed._middle(ed.picked).distance_to(Vector2(950, 950)) < .1 and ed.solid >= 0)
	var M := data()
	var none_lost := Edits.lay(M, Edits.read("vrigstad")).is_empty()
	check("both on the map as laid", none_lost and M.b.size() == D.b.size() + 1 and WorldGenerator._centre(WorldGenerator.pts(M.b[-1][1]).slice(0, -1)).distance_to(Vector2(950, 950)) < .1 and M.b[-1][4].paint[1] == "wood")
	ed.change("remove", true)
	check("rubbed out", ed.edits.size() == 1 and ed.picked == -1)
	for i in 4: ed.step_back()
	ed.pick(spots[1])
	for i in 11: ed.step_back()
	check("undone to the start", ed.edits.is_empty() and ed.undo.disabled and ed.share.disabled and Edits.read("vrigstad").houses.is_empty())
	ed.free()
	DirAccess.remove_absolute(Edits.path("vrigstad"))
	print("FAILED" if fail else "PASS")
	quit(1 if fail else 0)
