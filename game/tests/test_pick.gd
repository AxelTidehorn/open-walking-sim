# Headless self-check of Pick (world/pick.gd): fixed output vectors, negative cells, channels and spread.
#   godot --headless --path game -s tests/test_pick.gd
# The vectors come from an independent 32-bit implementation (Python, same constants); a change to them changes every world.
extends SceneTree
var ok := true


func _check(what: String, cond: bool) -> void:
	print(("ok   " if cond else "FAIL ") + what)
	ok = ok and cond


func _init() -> void:
	var k := Pick.key("vrigstad", "fields")
	_check("key(vrigstad, fields)", k == 36115597)
	_check("key(moheda, fields)", Pick.key("moheda", "fields") == 1172457595)
	var want := [[0, 0, 0, 3975183587], [1, 0, 0, 1823113460], [0, 1, 0, 1013967847], [0, 0, 1, 2066005001],
		[-1, -1, 0, 1267653716], [-7, 3, 2, 2828722624], [123456, -654321, 9, 2126351455]]
	for w in want: _check("u32%s" % str(w.slice(0, 3)), Pick.u32(k, w[0], w[1], w[2]) == w[3])
	_check("cells round down below zero", Pick.cell(-.1, 10.0) == -1 and Pick.cell(-10.0, 10.0) == -1 and Pick.cell(9.99, 10.0) == 0)
	_check("a tile's local point plus its origin is the world point", Pick.at(k, Vector2(-40.0, 1210.0) + Vector2(0, -2400), 150.0, 1) == Pick.at(k, Vector2(-40.0, -1190.0), 150.0, 1))
	var sum := 0.0
	var lo := 1.0
	var hi := 0.0
	var same := 0
	var buckets := PackedInt32Array()
	buckets.resize(10)
	for i in 20000:
		var u := Pick.unit(k, i % 141 - 70, i / 141 - 70, 0)
		sum += u
		lo = minf(lo, u)
		hi = maxf(hi, u)
		buckets[int(u * 10)] += 1
		if (Pick.unit(k, i % 141 - 70, i / 141 - 70, 1) < .5) == (u < .5): same += 1
	_check("units in [0, 1)", lo >= 0.0 and hi < 1.0)
	_check("mean near one half", absf(sum / 20000 - .5) < .01)
	_check("tenths evenly filled", Array(buckets).all(func(n: int) -> bool: return absf(n - 2000) < 150))
	_check("channels independent", absf(same / 20000.0 - .5) < .02)
	_fields_local()
	print("pick checks passed" if ok else "PICK CHECKS FAILED")
	quit(0 if ok else 1)


# The pilot (#49): the fields' parcel seeds. A synthetic land cover, so no place needs building.
func _cover(x0: float, blocks: Array) -> Dictionary:  # 10 m cells, 240 a side; blocks: world rects that are arable
	var c := PackedInt32Array()
	c.resize(240 * 240)
	for j in 240:
		for i in 240:
			for b: Rect2 in blocks: if b.has_point(Vector2(x0 + i * 10.0, x0 + j * 10.0)): c[j * 240 + i] = 3
	return {x0 = x0, step = 10.0, n = 240, c = c}


func _world(seeds: PackedVector4Array, o: Vector2) -> Dictionary:  # world cell of a seed -> [x, z, crop, angle] in world metres
	var out := {}
	for s in seeds: out[Vector2i(roundi(s.x + o.x), roundi(s.y + o.y))] = Vector4(snappedf(s.x + o.x, .001), snappedf(s.y + o.y, .001), s.z, s.w)
	return out


func _fields_local() -> void:
	var g := WorldGenerator.new()
	var pk := Pick.key("test", "fields")
	var base := [Rect2(-900, -700, 600, 400), Rect2(100, 200, 500, 700), Rect2(-1100, 600, 300, 300)]
	g.cover = _cover(-1195.0, base)
	var a := _world(g.field_seeds(pk, Vector2.ZERO, 57.0), Vector2.ZERO)
	_check("fields: seeds found", a.size() > 10)
	g.cover = _cover(-1195.0, base + [Rect2(700, -1100, 300, 300)])  # a new field far from the others
	var b := _world(g.field_seeds(pk, Vector2.ZERO, 57.0), Vector2.ZERO)
	var kept := true
	for k in a: kept = kept and b.has(k) and b[k] == a[k]
	var extra := true
	for k in b: if not a.has(k): extra = extra and Rect2(700, -1100, 300, 300).grow(150).has_point(Vector2(k))
	_check("fields: a new field leaves every other parcel, its crop and rows as they were", kept and b.size() > a.size())
	_check("fields: the new parcels lie in the new field", extra)
	var o := Vector2(300, 300)  # the same world as a tile whose origin is o: its local grid starts o earlier, so its points are the same world points
	var shifted := []
	for r: Rect2 in base: shifted.append(Rect2(r.position - o, r.size))
	g.cover = _cover(-1195.0 - 300.0, shifted)
	var c := _world(g.field_seeds(pk, o, 57.0), o)
	_check("fields: a tile with another origin picks the same parcels, crops and rows (%d of %d)" % [c.size(), a.size()], c == a)
