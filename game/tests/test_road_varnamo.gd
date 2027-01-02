extends "res://tests/test_road_vrigstad.gd"
# The road's end at Värnamo (D-038), and that the town builds at all.  godot --headless --script tests/test_road_varnamo.gd


func _run() -> void:
	await _end("varnamo", "vn16")


func _town(g: WorldGenerator) -> void:
	check(g.churches.built.size() >= 5, "its churches are drawn (%d)" % g.churches.built.size())
	var hit := []  # the railway's wires go under the road bridges, not through them
	for l in g.out.lines: if l.cls == WorldGenerator.SOLID:
		for i in l.verts.size():
			var q: Vector3 = l.verts[i] if i % 2 else l.verts[i].lerp(l.verts[i + 1], .5)
			var at := Vector2(q.x, q.z)
			for b in g.decks: for j in b[0].size() - 1:
				if WorldGenerator.seg_dist(at, b[0][j], b[0][j + 1]) <= b[1] and absf(q.y - b[2].call(at) - .3) < .9: hit.append(at)
	check(hit.is_empty(), "the wires over the railway keep clear of the road bridges %s" % [hit.slice(0, 4)])
