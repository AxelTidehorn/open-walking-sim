extends SceneTree
# New Year's fireworks, the Walpurgis bonfire and the maypole (festivals.gd): on their own days only, on open ground, and one cannot walk through them.
# godot --headless --path game --script res://tests/test_festivals.gd
const Festivals := preload("res://festivals.gd")

var bad := 0


func check(ok: bool, what: String) -> void: if not ok: bad += 1; print("FAIL ", what)


func _initialize() -> void:
	for c in [[200, 23.9, false], [364, 23.9, false], [365, 12.0, false], [365, 23.99, true], [1, .02, true], [1, 3.0, false], [2, .02, false]]:
		check((Festivals.fireworks(c[0], c[1]) > 0.0) == c[2], "fireworks day %d at %.2f" % [c[0], c[1]])
	for c in [[119, 22.0, false], [120, 15.0, false], [120, 22.0, true], [121, .5, true], [121, 22.0, false], [1, 22.0, false]]:
		check((Festivals.burning(c[0], c[1]) > 0.0) == c[2], "the bonfire day %d at %.2f" % [c[0], c[1]])
	var vp := SubViewport.new()
	root.add_child(vp)
	var w := WorldView.new(vp, ShaderMaterial.new())
	w.sync = true
	w.build("moheda", Vector2.ZERO)
	var f := Festivals.new(w)
	check(f.meadow != null, "no open ground for the fire")
	if f.meadow != null:
		var m: Vector2 = f.meadow
		print("meadow %s" % m)
		check(w.gen._house_dist(m, 40.0) >= 25.0 and Festivals._rail(w.gen, m) >= 45.0, "the fire is near a house or the railway")
		var eye := Vector3(m.x + 20, 2, m.y)
		for c in [[100, 12.0, false], [119, 12.0, true], [120, 22.0, true], [130, 12.0, false], [173, 12.0, true], [200, 12.0, false]]:
			f.tick(.016, eye, c[0], c[1], false, Vector2.ZERO)
			check(w.blocked(m.x, m.y) == c[2], "day %d: %s to walk through" % [c[0], "solid, nothing there" if not c[2] else "something there"])
		f.tick(.016, eye, 120, 22.0, false, Vector2.ZERO)
		check(f.fire.visible and w.fire.w > 12.5 and not f.pole.visible, "the fire burns and lights the ground")
	var tree: Vector2 = w.gen.town_tree
	f.tick(.016, Vector3.ZERO, 200, 12.0, false, Vector2.ZERO)
	check(not w.blocked(tree.x, tree.y) and w.fire.y < -999.0, "something is left in July")
	f.tick(.016, Vector3.ZERO, 355, 12.0, false, Vector2.ZERO)
	check(w.blocked(tree.x, tree.y), "one walks through the town's spruce")
	var up := 0
	var heard := 0
	for i in 1200:
		heard += f.tick(1.0 / 60.0, Vector3(80, 2, 200), 1, .02, i > 600 and i < 840, Vector2.ZERO).size()
		up = maxi(up, f.bursts.filter(func(b: Dictionary) -> bool: return b.age < INF).size())
	print("20 s at midnight: %d bangs, at most %d in the air" % [heard, up])
	check(heard > 20 and up <= Festivals.BURSTS, "midnight")
	for i in 600: f.tick(1.0 / 60.0, Vector3(80, 2, 200), 2, 12.0, false, Vector2.ZERO)
	check(f.bursts.all(func(b: Dictionary) -> bool: return b.age == INF and not b.node.visible), "fireworks left the day after")
	print("PASS" if bad == 0 else "FAILED")
	quit(mini(bad, 1))
