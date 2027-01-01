extends SceneTree
# The shore map (world_view.gd _shore_image): dry ground takes the distance to, and the height of, the water nearest to it.
# godot --headless --script tests/test_shore.gd

func _init() -> void:
	var water := Image.create(7, 1, false, Image.FORMAT_RF)
	water.fill(Color(-1000, 0, 0))
	water.set_pixel(0, 0, Color(10, 0, 0))
	water.set_pixel(6, 0, Color(20, 0, 0))
	var r: Array = WorldView._shore_image(water, 1.0)
	var bad := 0
	for c in [[0, 0.0, 10.0], [2, 2.0, 10.0], [5, 1.0, 20.0], [6, 0.0, 20.0]]:
		if absf(r[0].get_pixel(c[0], 0).r * WorldView.SHORE_M - c[1]) > .02 or r[1].get_pixel(c[0], 0).r != c[2]: bad += 1
	print("PASS" if bad == 0 else "FAIL: %d of 4" % bad)
	quit(bad)
