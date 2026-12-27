extends "res://tests/test_road.gd"
# The other end of the road (D-037): the last square is laid in Vrigstad's own metres and must meet the town as built. Jönköping's: test_road_jonkoping.gd
# godot --headless --script tests/test_road_vrigstad.gd


func _town(g: WorldGenerator) -> void: check(g.city.is_empty(), "a small town has lawns, no laid ground between its houses")


func _run() -> void: await _end("vrigstad", "mv10")


func _end(town: String, last: String) -> void:  # the town and the square that meets it
	var a := Areas.pieces(town)
	var k: Vector2i = a.keys().filter(func(q: Vector2i) -> bool: return a[q].name == last)[0]
	for q in [Vector2i.ZERO, k]: data[a[q].name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a[q].name))
	var holder := Node3D.new()
	root.add_child(holder)
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.keep_build = true
	w.tile_added.connect(_drawn)
	w.build(town)
	await w.load_at(a[k].o)
	_seam(w, a[k], a[Vector2i.ZERO])
	_town(w.tiles[0].gen)
	w.close()
