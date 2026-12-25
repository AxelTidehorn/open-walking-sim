extends SceneTree
# The lit signs (world/signs.gd): every letter a shop's name can hold is drawn and faces the street, a sign keeps to its wall, prices read as prices, and a
# place gets its signs, their light and its stations. Run: godot --headless --path game --script res://tests/test_signs.gd
const S := preload("res://world/signs.gd")
var ok := true


func check(good: bool, what: String) -> void:
	if not good: ok = false; print("FAIL ", what)


func _initialize() -> void:
	for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖÉabcdefghijklmnopqrstuvwxyzåäöé0123456789&-.,'!/+":
		var t := S.text(c, 0.0, .1, .5, 0.0, 1.2)
		check(t.size() >= 6 and t.size() % 3 == 0, "no strokes for " + c)
		for i in range(0, t.size(), 3): if (t[i + 1] - t[i]).cross(t[i + 2] - t[i]).z < -1e-6: check(false, "a triangle of %s faces the wall" % c); break
	for k in S.ICONS: check(S.icon(k, .3, .02, 0.0).size() > 12, "icon " + k)
	var styles := {}
	for i in 40:
		for n: String in ["ICA", "Oljeshejkerna Johnsson Moheda", "Sportringen Dan's", "Bräcke Järn & Färg"]:
			for w: float in [3.0, 8.0, 24.0]:
				var s := S.shop(n, "shop", w, i / 40.0)
				check(s.w <= w + .01, "%s is %.1f m on a %.1f m wall" % [n, s.w, w])
				styles[s.parts.size()] = true
				for p in s.parts: for v: Vector3 in p[1]: if absf(v.x) > w / 2 + .12 or v.y < -.12 or v.y > s.h + .12: check(false, "%s at %.2f runs outside its board: %s" % [n, i / 40.0, v]); break
	check(styles.size() > 3, "the signs are all alike")
	for h in [0.0, .37, .99]:
		var p := S.prices(h)
		check(p.size() == 3 and p.all(func(r: Array) -> bool: return RegEx.create_from_string("^1\\d,\\d\\d$").search(r[1]) != null), "prices %s" % [p])
	var g := WorldGenerator.new()
	var out: Dictionary = g.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json")))
	check(out.meshes.any(func(m: Dictionary) -> bool: return m.cls == WorldGenerator.NEON), "no signs in Moheda")
	check(out.signs.filter(func(q: Array) -> bool: return not q[4].is_empty()).size() == 2, "Moheda has two stations")
	for q in out.signs: check(q[1] > 1.0 and q[1] < 9.0 and q[3] > 5.0 and absf(q[0].y - g.height(q[0].x, q[0].z) - q[1]) < 3.0, "a light %.1f m up at %s" % [q[1], q[0]])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
