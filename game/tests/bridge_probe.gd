extends SceneTree
# Prints, for every bridge of a place, the deck's level at its two ends against the ground just beyond each end (what the road reaches the bridge at)
# and the ground and deck in the middle. godot --headless --path game --script res://tests/bridge_probe.gd -- moheda

func _initialize() -> void:
	var area: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "moheda"
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
	var gen := WorldGenerator.new()
	gen.build(D)
	for b in gen.decks:
		var p: PackedVector2Array = b[0]
		var a := p[0]
		var z := p[p.size() - 1]
		var da := (a - p[1]).normalized()
		var dz := (z - p[p.size() - 2]).normalized()
		var m := (a + z) / 2
		var f := func(q: Vector2) -> String: return "%.2f" % gen.height(q.x, q.y)
		print("bridge %s len %.0f  deck a/mid/z %.2f %.2f %.2f | ground at a, 4 m before a, mid, z, 4 m after z: %s %s %s %s %s" % [str(a.snapped(Vector2(.1, .1))), a.distance_to(z), b[2].call(a), b[2].call(m), b[2].call(z), f.call(a), f.call(a + da * 4), f.call(m), f.call(z), f.call(z + dz * 4)])
	quit()
