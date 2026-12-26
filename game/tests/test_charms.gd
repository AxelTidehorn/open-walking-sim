# Run: godot --headless --path game --script res://tests/test_charms.gd
extends SceneTree

const Charms := preload("res://charms.gd")
const Cabin := preload("res://world/cabin.gd")
const Menu := preload("res://menu.gd")
var fail := 0


func check(ok: bool, what: String) -> void:
	if not ok: fail += 1; print("FAIL ", what)


func _init() -> void:
	var prefix := "user://test_charms_%d" % Time.get_ticks_usec()
	Charms.path = prefix + ".json"
	Charms.Discoveries.path = prefix + "_journal.json"
	Charms.Trails.path = prefix + "_trails.json"
	var menu := Menu.new()
	root.add_child(menu)
	await process_frame
	var world := WorldView.new(root, ShaderMaterial.new())
	var cabin := Cabin.new(world)
	world.root.add_child(cabin)
	menu.charm_chosen.connect(cabin.hang)
	check(Charms.chosen() == "horse" and cabin.charm != null, "starts with the Dala horse")
	check(not Charms.choose("finch") and not Charms.choose("salka"), "locked at first")
	for i in 30: cabin.swing(.016, 3.0, 4.0)
	check(cabin.charm.rotation.x > 0 and cabin.charm.rotation.z < 0, "back and out of a left turn")
	for i in 160: cabin.swing(.05, 0, 0)
	check(cabin.charm.rotation.length() < .001, "settles")
	menu.show_charms()
	var buttons := menu.find_children("*", "Button", true, false)
	check(buttons[2].disabled and buttons[3].disabled, "locked choices disabled")
	buttons[0].pressed.emit()
	check(not cabin.charm and Charms.chosen() == "none", "take it down and remember that")
	cabin.swing(.016, 1, 1)
	Charms.Discoveries.enter("domherre", {}, "bird.png")
	Charms.Journeys.write(Charms.Trails.path, {v = 1, trails = {kungsleden_salka = {walked = [1]}}})
	check(Charms.available() == ["none", "horse", "finch"], "a discovery counts, a partial trail does not")
	Charms.Journeys.write(Charms.Trails.path, {v = 1, trails = {kungsleden_salka = {done = {area = "salka"}}}})
	menu.show_charms()
	for id: String in Charms.ART:
		var b: Button = menu.find_children("*", "Button", true, false)[Charms.NAMES.keys().find(id)]
		check(not b.disabled, "unlocked " + id)
		b.pressed.emit()
		check(Charms.chosen() == id and cabin.charm.get_child_count() == 1, "hang " + id)
		for layer in Charms.ART[id]: check(not Geometry2D.triangulate_polygon(Charms.points(layer)).is_empty(), "paint " + id)
	Charms.Journeys.write(Charms.path, {v = 2, id = "unknown"})
	check(not Charms.choose("none") and Charms.chosen() == "", "newer file left alone")
	for path in [Charms.path, Charms.Discoveries.path, Charms.Trails.path]: DirAccess.remove_absolute(path)
	world.root.free()
	menu.free()
	await process_frame
	print("PASS charms" if not fail else "FAIL charms")
	quit(fail)
