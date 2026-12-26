class_name Kept
# D-036 (Experiment): a built tile is written to user://built and read back the next time, which takes seconds instead of most of a
# minute. Only a copy of what the generator makes of the place's data and edits: the file can be deleted at any time.
# A file is a header [MAGIC, md5s of all the generator starts from] and then parts, each [size, unpacked size, hash, zstd bytes].
const MAGIC := 0x554b4f53  # another number when what is in the file changes
const LISTS := ["meshes", "lines", "inst"]
const DROPPED := ["out", "decks", "roads", "geo", "near_geo", "lamp_groups", "panes", "eaves"]  # kept in their own way, or gone once a place stands (release_build_buffers)
static var _saving: Thread


static func key(D: Dictionary, place: String, tiles: Array) -> String:  # tiles: a tile's edge meets the place's far rings and depends on which neighbours there are
	var code := "%s %s" % [load("res://menu.gd").VERSION, Engine.get_version_info().hash]
	if OS.has_feature("editor"): code += _source("res://world") + FileAccess.get_md5("res://world_view.gd")  # while the code is being changed the version stands still
	return (code + FileAccess.get_md5("res://data/%s.json" % place) + str(tiles)).md5_text() + var_to_bytes(D).hex_encode().md5_text()


static func _source(dir: String) -> String:
	var s := ""
	for f in DirAccess.get_files_at(dir): if f.ends_with(".gd"): s += FileAccess.get_md5(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir): s += _source(dir + "/" + d)
	return s


static func save(path: String, k: String, g: WorldGenerator, t: Dictionary) -> void:  # on a thread; what the game changes as it runs is packed before it starts
	wait()
	var parts := []
	for l: String in LISTS:
		parts.append(g.out[l].size())
		for m: Dictionary in g.out[l]:
			var x := m.duplicate()
			if x.has("pieces"):  # drawn from its pieces: verts only tells that there are some
				if x.verts.size(): x.verts = PackedVector3Array([Vector3.ZERO])
				for e in ["cols", "normals", "uvs"]: x.erase(e)
			parts.append(x)
	var out := g.out.duplicate()
	for l in LISTS: out.erase(l)
	if out.get("fields", {}).has("img"): out.fields = out.fields.merged({img = _pixels(out.fields.img)}, true)
	parts.append(var_to_bytes([out, state(g), state(g.terrain), g.decks.map(func(d: Array) -> Array: return [d[0], d[1], d[2].get_bound_arguments()[0]]),
		{water = t.water, flow = t.flow, sides = t.sides, map = t.map, ao = [_pixels(t.ao[0]), t.ao[1]]}]))
	_saving = Thread.new()
	_saving.start(_write.bind(path, k, parts))


static func wait() -> void:  # for the file being written, if any
	if _saving: _saving.wait_to_finish()
	_saving = null


static func state(o: Object) -> Dictionary:  # what the walk may ask of it; its helper objects are the build's own
	var d := {}
	for p in o.get_property_list(): if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type != TYPE_OBJECT and not o.get(p.name) is Object and not p.name in DROPPED: d[p.name] = o.get(p.name)
	return d


static func _write(path: String, k: String, parts: Array) -> void:  # never leaves half a file under the real name
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path + ".part", FileAccess.WRITE)
	if not f: return
	f.store_32(MAGIC)
	f.store_pascal_string(k)
	var ok := true
	for x in parts:
		var raw := var_to_bytes(x)
		var z := raw.compress(FileAccess.COMPRESSION_ZSTD)
		f.store_64(z.size())
		f.store_64(raw.size())
		f.store_32(hash(z))
		ok = f.store_buffer(z) and ok
	f.close()
	if not ok or DirAccess.rename_absolute(path + ".part", path) != OK: DirAccess.remove_absolute(path + ".part")  # a full disk: the place is built again next time


static func _part(f: FileAccess) -> Variant:  # null: damaged
	var n := f.get_64()
	var size := f.get_64()
	var h := f.get_32()
	if n > f.get_length() - f.get_position(): return null
	var z := f.get_buffer(n)
	return bytes_to_var(z.decompress(size, FileAccess.COMPRESSION_ZSTD)) if n > 0 and hash(z) == h else null


static func read(path: String, k: String, g: WorldGenerator, D: Dictionary) -> Dictionary:  # g as after build(D), and what WorldView adds to the tile; {} when there is no such file, and g is untouched
	var f := FileAccess.open(path, FileAccess.READ)
	if not f or f.get_32() != MAGIC or f.get_pascal_string() != k: return {}
	var out := {}
	for l: String in LISTS:
		var n: Variant = _part(f)
		if n == null: return {}
		out[l] = []
		for i: int in n:
			out[l].append(_part(f))
			if out[l][i] == null: return {}
	var packed: Variant = _part(f)
	if packed == null: return {}
	var rest: Array = bytes_to_var(packed)
	out.merge(rest[0])
	if out.get("fields", {}).has("img"): out.fields.img = _image(out.fields.img)
	g.out = out
	for p in rest[1]: g.set(p, rest[1][p])
	g.roads = rest[4].map.r
	g.terrain = Terrain.new(D.height)
	for p in rest[2]: g.terrain.set(p, rest[2][p])
	for d in rest[3]: g.decks.append([d[0], d[1], WorldGenerator.deck_y.bind(d[2], g.terrain)])
	rest[4].ao[0] = _image(rest[4].ao[0])
	return rest[4]


static func _pixels(im: Image) -> Array: return [im.get_width(), im.get_height(), im.has_mipmaps(), im.get_format(), im.get_data()] if im else []
static func _image(a: Array) -> Image: return Image.create_from_data(a[0], a[1], a[2], a[3], a[4]) if a else null
