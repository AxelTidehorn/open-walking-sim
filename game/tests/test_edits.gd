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
	var keys: Array = D.b.map(Edits.key)
	var villas := range(D.b.size()).filter(func(i: int) -> bool: return D.b[i].size() > 3 and D.b[i][3] == "villa" and keys[i].area > 80 and Vector2(keys[i].at[0], keys[i].at[1]).length() < 500)
	var a: int = villas[3]
	var b: int = villas[villas.size() / 2]
	var c: int = villas[-4]
	check("no file is no edits", Edits.read("vrigstad") == {houses = [], error = false})
	check("every building finds itself", range(keys.size()).filter(func(i: int) -> bool: return Edits.find(keys, keys[i]) != i).size() == 0)
	var gone := {at = [9000.0, 0.0], area = 100.0, remove = true}
	var edits := [keys[a].merged({remove = true}), keys[b].merged({colour = "white", floors = 2}), keys[c].merged({kind = "shed"}), gone]
	check("saved and read back", Edits.save("vrigstad", edits) and Edits.read("vrigstad").houses.size() == 4 and not Edits.read("vrigstad").error)
	var E := data()
	var lost := Edits.lay(E, Edits.read("vrigstad").houses)
	check("an edit without its house is reported", lost.size() == 1 and lost[0].at[0] == 9000.0)
	check("one house gone, two changed", E.b.size() == D.b.size() - 1 and E.b[b - 1][2] == 2.0 and E.b[b - 1][4] == ["#d6d2c6", "wood"] and E.b[c - 1][3] == "shed")

	var g0 := WorldGenerator.new()
	var g1 := WorldGenerator.new()
	var A := g0.build(D)
	var B := g1.build(E)
	var spots := [a, b, c].map(func(i: int) -> Vector2: return Vector2(keys[i].at[0], keys[i].at[1]))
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
	check("nothing picked off the map", ed.picked == -1 and ed.remove.disabled)
	ed.pick(spots[1])
	check("a tap picks the house", ed.picked == b and not ed.kind.disabled)
	ed.change("floors", 3)
	ed.change("colour", "brick")
	check("two changes are one edit", ed.edits.size() == 1 and Edits.read("vrigstad").houses[0].floors == 3.0 and Edits.read("vrigstad").houses[0].colour == "brick" and said[0] == 2)
	ed.change("floors", null)
	check("as on the map again", not Edits.read("vrigstad").houses[0].has("floors"))
	ed.change("", null)
	check("the house put back", Edits.read("vrigstad").houses.is_empty())
	for i in 4: ed.step_back()
	check("undone to the start", ed.edits.is_empty() and ed.undo.disabled and Edits.read("vrigstad").houses.is_empty())
	ed.free()
	DirAccess.remove_absolute(Edits.path("vrigstad"))
	print("FAILED" if fail else "PASS")
	quit(1 if fail else 0)
