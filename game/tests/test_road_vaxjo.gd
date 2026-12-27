extends "res://tests/test_road_vrigstad.gd"
# The road's end at Växjö (D-038), and that the town builds at all.  godot --headless --script tests/test_road_vaxjo.gd


func _run() -> void:
	await _end("vaxjo", "vx07")


func _town(g: WorldGenerator) -> void:
	check(g.in_city(Vector2(260, 120)), "laid ground in the grid of streets")
	check(not g.in_city(Vector2(560, 330)), "but not in Linnéparken")
	check(g.roads.filter(WorldGenerator.one_way).size() > 200, "its one-way streets are one-way")
	check(g._wet(300, 1290), "Växjösjön reaches the edge of the map")
