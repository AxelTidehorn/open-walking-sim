extends "res://tests/test_road_vrigstad.gd"
# The road's two ends at Värnamo (D-038), from Växjö and on up the E4, and that the town builds at all.  godot --headless --script tests/test_road_varnamo.gd


func _run() -> void:
	await _end("varnamo", "vn16")
	await _end("varnamo", "ve01")


func _town(g: WorldGenerator) -> void:
	check(g.churches.built.size() >= 5, "its churches are drawn (%d)" % g.churches.built.size())
