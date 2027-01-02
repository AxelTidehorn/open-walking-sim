extends "res://tests/test_road_vrigstad.gd"
# The road's end at Kalmar (D-038), and that the town by the sea builds at all.  godot --headless --script tests/test_road_kalmar.gd


func _run() -> void:
	await _end("kalmar", "vk16")


func _town(g: WorldGenerator) -> void:
	check(g.in_city(Vector2(430, -170)), "laid ground on Stortorget")
	check(g._wet(200, 900) and not g._wet(-230, 500), "the sea lies round the castle, which stands on land")
	check(g.landmarks.built.size() == 6, "the castle, its four bastions and the cathedral are drawn (%d)" % g.landmarks.built.size())
