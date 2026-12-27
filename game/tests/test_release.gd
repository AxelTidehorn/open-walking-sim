extends SceneTree
# #60: after WorldView.build() the generators drop their mesh arrays, and the walk asks the world exactly what it asked before:
# walk and ground height, collision, ground kind, water's edge and water sound at 1000 random places per tile, in Moheda and Sälka.
# D-036: a place read back from its file (kept.gd) is the one that was built.
# Prints the memory released. godot --headless --path game --script res://tests/test_release.gd

const Places := preload("res://world/town/places.gd")

func _sample(w: WorldView) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for t in w.tiles:
		for i in 1000:
			var x: float = t.o.x + rng.randf_range(-1100, 1100)
			var z: float = t.o.y + rng.randf_range(-1100, 1100)
			out.append([w.walk_height(x, z), w.height(x, z), w.blocked(x, z), w.ground_kind(x, z), w.near_water(Vector2(x, z)), w.water_sound(Vector2(x, z))])
	return out

func _objects(v: Variant) -> bool:  # does it hold anything that cannot be written to a file?
	match typeof(v):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID: return true
		TYPE_ARRAY: return v.any(_objects)
		TYPE_DICTIONARY: return v.keys().any(_objects) or v.values().any(_objects)
	return false

func _kept(w: WorldView, area: String) -> int:  # the file gives back what was built, and only for the same data
	Kept.wait()
	var fail := 0
	var t: Dictionary = w.tiles[0]
	var path := "%s/%s.tile" % [w.built_dir, area]
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
	if area != "salka":
		Edits.lay(D, Edits.read(area))
		D.beside = Areas.beside(w.avail, Vector2i.ZERO)
	var near := w.avail.keys() if area == "salka" else []  # a town's file is the same wherever along a road it is
	var key := Kept.key(D, area, near)
	var g: WorldGenerator = FjallGenerator.new() if area == "salka" else WorldGenerator.new()
	var had := Kept.read(path, key, g, D)
	if had.is_empty(): print("FAIL %s was not kept" % area); return 1
	for q in [[t.gen, g], [t.gen.terrain, g.terrain]]:
		var a := Kept.state(q[0])
		var b := Kept.state(q[1])
		for k in a:
			if _objects(a[k]): print("FAIL %s: %s cannot be kept" % [area, k]); fail += 1
			elif a[k] != b[k]: print("FAIL %s: %s came back different" % [area, k]); fail += 1
	for l in Kept.LISTS:
		if g.out[l].size() != t.gen.out[l].size(): print("FAIL %s: %s came back %d of %d" % [area, l, g.out[l].size(), t.gen.out[l].size()]); fail += 1; continue
		for i in g.out[l].size():
			var m: Dictionary = t.gen.out[l][i]
			var n: Dictionary = g.out[l][i]
			for k in m: if (n.get(k) != m[k]) if not m.has("pieces") else (k == "pieces" and n.pieces != m.pieces): print("FAIL %s: %s %d %s differs" % [area, l, i, k]); fail += 1
	for k in g.out: if k != "fields" and not k in Kept.LISTS and g.out[k] != t.gen.out[k]: print("FAIL %s: %s came back different" % [area, k]); fail += 1
	for k in had: if k != "ao" and had[k] != t[k]: print("FAIL %s: the tile's %s came back different" % [area, k]); fail += 1
	D.area.name = "x"
	if Kept.key(D, area, near) == key: print("FAIL %s: other data, same key" % area); fail += 1
	if not Kept.read(path, "other", WorldGenerator.new(), D).is_empty(): print("FAIL %s: read under another key" % area); fail += 1
	var raw := FileAccess.get_file_as_bytes(path)
	raw[raw.size() / 2] ^= 255
	var f := FileAccess.open(path + "x", FileAccess.WRITE)
	f.store_buffer(raw)
	f.close()
	if not Kept.read(path + "x", key, WorldGenerator.new(), D).is_empty(): print("FAIL %s: a damaged file was read" % area); fail += 1
	return fail

func _initialize() -> void:
	var fail := 0
	for area in ["moheda", "salka"]:
		var holder := Node3D.new()
		root.add_child(holder)
		await process_frame
		var w := WorldView.new(holder, ShaderMaterial.new())
		w.keep_build = true
		w.built_dir = "user://test_built"
		w.build(area)
		fail += _kept(w, area)
		var sites: Array = Places.new().plan(w) if area == "moheda" else []
		var before := _sample(w)
		var m0 := OS.get_static_memory_usage()
		for t in w.tiles: t.gen.release_build_buffers()
		for t in w.tiles: t.gen.release_build_buffers()  # twice: harmless
		var m1 := OS.get_static_memory_usage()
		var same := before == _sample(w)
		var empty := w.tiles.all(func(t: Dictionary) -> bool: return t.gen.out.meshes.is_empty() and t.gen.geo.is_empty() and t.gen.out.inst.is_empty())
		print("%s: released %.1f MiB of %.1f; same answers %s" % [area, (m0 - m1) / 1048576.0, m0 / 1048576.0, same])
		if not same: print("FAIL %s answers changed after the release" % area); fail += 1
		if not empty or m1 >= m0: print("FAIL %s buffers not released" % area); fail += 1
		var w2 := WorldView.new(holder, ShaderMaterial.new())  # the default: released by build() itself
		w2.built_dir = w.built_dir
		w2.build(area)  # and read back, not built
		if w2.gen.halls or w2.gen.churches: print("FAIL %s was built again" % area); fail += 1
		var again: Array = Places.new().plan(w2) if area == "moheda" else []  # before the samples, as above: it puts out tables one cannot walk through
		if before != _sample(w2): print("FAIL %s: a kept place answers otherwise" % area); fail += 1
		if str(again) != str(sites): print("FAIL %s: the town's things stand elsewhere" % area); fail += 1
		if not w2.tiles.all(func(t: Dictionary) -> bool: return t.gen.out.meshes.is_empty()): print("FAIL %s build() kept its buffers" % area); fail += 1
		holder.queue_free()
		await process_frame
	for f in DirAccess.get_files_at("user://test_built"): DirAccess.remove_absolute("user://test_built/" + f)
	print("PASS" if fail == 0 else "FAILED: %d" % fail)
	quit(1 if fail else 0)
