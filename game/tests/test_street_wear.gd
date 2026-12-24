# Synthetic props keep this independent of OSM edits. Run through tests/run_all.sh.
extends SceneTree

const Wear := preload("res://world/street_wear.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1


func _init() -> void:
	var wear := Wear.new()
	var flat := func(_x: float, _z: float) -> float: return 7.0
	var clean := func(_x: float, _z: float, _k: int) -> float: return .9
	var used := func(_x: float, _z: float, _k: int) -> float: return .01
	var props := {cab = [[10.0, 4.0, PI / 2.0, ""]], bench = [[7.0, 8.0, 0.0, ""]], shelter = []}
	check(wear.build(props, flat, clean, WorldGenerator.SOLID, "moheda").is_empty(), "Clean props should add no geometry")
	var cab := {cab = props.cab, bench = [], shelter = []}
	var single := wear.build(cab, flat, used, WorldGenerator.SOLID, "moheda")
	check(single.size() == 1, "One painted cabinet")
	for m in single:
		check(m.cols.has(Wear.INK) and m.cols.has(Wear.RUST), "Marker and rust on the fixture")
		for p in m.verts:
			check(absf(p.x - 10.224) < .001 and absf(p.z - 4.0) <= .5 and p.y > 7.15 and p.y < 8.5, "Marks follow the rotated cabinet face")
	props.shelter.append([-5.0, 4.0, 0.0, ""])
	var first := wear.build(props, flat, used, WorldGenerator.SOLID, "moheda")
	var second := wear.build(props, flat, used, WorldGenerator.SOLID, "moheda")
	check(first.size() == 2, "Two occupied cells, bench and cabinet share one")
	check(first == second, "Repeatable geometry and colour")
	var scraps := 0
	for m in first:
		check(m.cls == WorldGenerator.SOLID and m.near < 100.0, "Ordinary near-only surface")
		check(m.verts.size() == m.cols.size() and m.verts.size() % 3 == 0, "Complete coloured triangles")
		for i in m.cols.size():
			if m.cols[i].is_equal_approx(Color("#c7c0a8")):
				scraps += 1
				check(m.verts[i].y > 7.0 and m.verts[i].y < 7.04, "Scrap follows ground")
	check(scraps == 6, "One folded receipt at the shelter and one by the bench")
	check_details(wear, flat, clean, cab)
	check_cabinet_chips(wear, flat, used)
	check_tag_variety(wear, flat, used)
	print("Street wear failures: ", failures)
	quit(1 if failures else 0)


func check_details(wear: Wear, flat: Callable, clean: Callable, cab: Dictionary) -> void:
	var sticker := func(_x: float, _z: float, k: int) -> float: return .14 if k == 102 else .9
	var painted: Array = wear.build(cab, flat, sticker, WorldGenerator.SOLID, "moheda")
	check(painted.size() == 1, "Sticker fixture")
	for m in painted:
		check(m.cols.has(Color("#d7ca9f")) and not m.cols.has(Wear.INK), "Sticker and tag stay separate")
		for p in m.verts:
			check(p.x >= 10.223 and p.x < 10.24 and p.y > 8.0 and p.y < 8.49, "Peeling corner stays near cabinet")
	var paint := Color("#e6d9bb")
	var wall := Transform3D(Basis.IDENTITY, Vector3(7, 2, 6))
	wear.runoff(wall, paint, .28)
	wear.kerb_grass(Transform3D(Basis.IDENTITY, Vector3(12, 0, 6)), .44)
	var details: Array = wear.build(cab, flat, clean, WorldGenerator.SOLID, "moheda")
	check(details.size() == 1, "Kerb and sill share a cell")
	for m in details:
		check(m.verts.size() == 33 and m.cols.size() == 33, "Two runs, nine blades")
		for i in m.verts.size():
			var p: Vector3 = m.verts[i]
			if i < 6:
				check(p.y <= 2 and p.y >= 1.719 and p.z > 6, "Run ends above plinth")
			else:
				check(p.y >= -.019 and p.y < .19, "Short grass")
	check(wear.build(cab, flat, clean, WorldGenerator.SOLID, "moheda").is_empty(), "No details retained between builds")
	for i in 9:
		var tint := Wear.picket_colour(paint, (i + .5) / 360.0)
		check(roundi(tint.a * 10) == i + 1, "Replacement board index")
	check(Wear.picket_colour(paint, .025) == paint, "Normal fence")
	var kept := 0
	var sound := 0
	for i in 500:  # upkeep: many houses kept well, some let go, and a fence's board survives beside it in the alpha (world.gdshader takes them apart)
		var much := WorldGenerator._shabby(i * 37.0, i * -53.0)
		check(much >= 0.0 and much <= 1.0, "Upkeep within 0..1")
		kept += int(much == 0.0)
		sound += int(WorldGenerator._weathered(paint, much) == paint)
		var both := Wear.neglected(Color(paint, .4), much).a
		check(absf(both - 2.0 * floorf(both * .5) - .4) < .001 and absf(floorf(both * .5) / 8.0 - much) < .07, "Board and upkeep read back")
	for k in 24:  # a wall's: steps of neglect and the façade's mark read back as world.gdshader does, from 8 bits
		var step := k % 6
		var mark := .02 if k % 12 > 5 else 0.0
		var a := WorldGenerator._weathered(Color(paint, 1.0 if k < 12 else .5), .5 + step / 10.0).a - mark
		var back := ((1.0 if a > .75 else .5) - roundf(a * 255) / 255) * 25 + .25
		check(int(floorf(back)) == step and (fposmod(back, 1.0) > .5) == (mark > 0.0), "Wall: upkeep and façade read back")
	check(sound > 340 and sound < 430, "Sound walls: %d of 500" % sound)
	check(kept > 125 and kept < 275, "Kept well: %d of 500" % kept)
	var sign := Color("#244474")
	check(Wear.faded_board(sign, Color.WHITE, .2) != sign, "Faded background")
	check(Wear.faded_board(sign, Color.WHITE, .6) == sign, "Other signs unchanged")
	check(Wear.faded_board(sign, sign, .1) == sign, "Weak contrast protected")

# Cabinets at 10 and 11 m exercise absent and present choices in one mesh cell.
func check_cabinet_chips(wear: Wear, flat: Callable, used: Callable) -> void:
	var pair := {cab = [[10.0, 4.0, PI / 2.0, ""], [11.0, 4.0, PI / 2.0, ""]], bench = [], shelter = []}
	var original := _chips(wear.build(pair, flat, used, WorldGenerator.SOLID, "moheda"))
	check(original.size() == 3, "Exactly one chip in the fixture")
	for vertex in original:
		check(absf(vertex.x - 11.224) < .001 and absf(vertex.y - 7.5) < .02, "Chip follows the selected cabinet door")
	pair.cab.reverse()
	pair.cab.push_front([16.0, 4.0, PI / 2.0, ""])
	check(_chips(wear.build(pair, flat, used, WorldGenerator.SOLID, "moheda")) == original,
		"Reordering and adding a neighbour preserves chip position and tint")

func _chips(batches: Array) -> Dictionary:
	var chips := {}
	for batch in batches:
		for i in batch.cols.size():
			if batch.cols[i] in [Color("#acaba0"), Color("#98998e")]:
				chips[batch.verts[i]] = batch.cols[i]
	return chips

func check_tag_variety(wear: Wear, flat: Callable, used: Callable) -> void:
	for kind in ["cab", "shelter"]:
		var shapes := {}
		for area_index in 64:
			var props := {cab = [], bench = [], shelter = []}
			props[kind].append([1.0, 0.0, 0.0, ""])
			var batches := wear.build(props, flat, used, WorldGenerator.SOLID, "fixture_%d" % area_index)
			var points := PackedVector2Array()
			for batch in batches:
				for i in batch.cols.size():
					if batch.cols[i] == Wear.INK:
						var p: Vector3 = batch.verts[i]
						points.append(Vector2(p.x, p.y))
			check(not points.is_empty(), "Ink on tagged fixture")
			shapes[points] = true
		check(shapes.size() == Wear.TAG_PATHS.size(), "Every tag shape appears on the same panel of " + kind)
