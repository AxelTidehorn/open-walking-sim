extends "res://tests/test_road.gd"
# The other end of the road (D-037): the last square is laid in Vrigstad's own metres and must meet the town as built.
# godot --headless --script tests/test_road_vrigstad.gd


func _run() -> void:
	var a := Areas.pieces("vrigstad")
	for k in [Vector2i.ZERO, Vector2i(0, 1)]: data[a[k].name] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a[k].name))
	var holder := Node3D.new()
	root.add_child(holder)
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.keep_build = true
	w.tile_added.connect(_drawn)
	w.build("vrigstad")
	await w.load_at(a[Vector2i(0, 1)].o)
	_seam(w, a[Vector2i(0, 1)], a[Vector2i.ZERO])
	w.close()
