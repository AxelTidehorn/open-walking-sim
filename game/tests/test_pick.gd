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
	print("pick checks passed" if ok else "PICK CHECKS FAILED")
	quit(0 if ok else 1)

