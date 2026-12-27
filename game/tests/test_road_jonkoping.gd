extends "res://tests/test_road_vrigstad.gd"
# The road's end at Jönköping (D-038), and that the town builds at all.  godot --headless --script tests/test_road_jonkoping.gd


func _run() -> void:
	await _end("jonkoping", "vj09")


func _town(g: WorldGenerator) -> void:
	check(g.in_city(Vector2(372, -350)), "laid ground by Östra Storgatan")
	check(not g.in_city(Vector2(-23, -384)), "but not in the park north of it")
	check(g.roads.filter(WorldGenerator.one_way).size() > 200, "its one-way streets are one-way")
	check(g._wet(-450, -900) and g._wet(500, -1290), "Vättern reaches the edge of the map")
