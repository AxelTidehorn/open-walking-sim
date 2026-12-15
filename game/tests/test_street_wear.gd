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
	check(wear.build(props, flat, clean, WorldGenerator.SOLID).is_empty(), "Clean props should add no geometry")
	var cab := {cab = props.cab, bench = [], shelter = []}
	var single := wear.build(cab, flat, used, WorldGenerator.SOLID)
	check(single.size() == 1, "One painted cabinet")
	for m in single:
		check(m.cols.has(Wear.INK) and m.cols.has(Wear.RUST), "Marker and rust on the fixture")
		for p in m.verts:
			check(absf(p.x - 10.224) < .001 and absf(p.z - 4.0) <= .5 and p.y > 7.15 and p.y < 8.5, "Marks follow the rotated cabinet face")
	props.shelter.append([-5.0, 4.0, 0.0, ""])
	var first := wear.build(props, flat, used, WorldGenerator.SOLID)
	var second := wear.build(props, flat, used, WorldGenerator.SOLID)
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
	print("Street wear failures: ", failures)
	quit(1 if failures else 0)
