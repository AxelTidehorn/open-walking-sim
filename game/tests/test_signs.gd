extends SceneTree
# The lit signs (world/signs.gd): every typeface has the letters and faces the street, no real shop or chain is named and a chain's stand-in is always the same,
# a sign keeps to its wall, prices read as prices, and a
# place gets its signs, their light and its stations. Run: godot --headless --path game --script res://tests/test_signs.gd
const S := preload("res://world/signs.gd")
var ok := true


func check(good: bool, what: String) -> void:
	if not good: ok = false; print("FAIL ", what)


func _initialize() -> void:
	for face: String in S.CAPS:
		check(absf(Array(S.type("H", face, 1.0, 0.0, 0.0)).map(func(v: Vector3) -> float: return v.y).max() - 1.0) < .03, face + ": a capital is not as high as asked")
		for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖÉabcdefghijklmnopqrstuvwxyzåäöé&":
			var t := S.type(c, face, .5, 0.0, 0.0)
			check(t.size() >= 3 and t.size() % 3 == 0, "%s has no %s" % [face, c])
			for i in range(0, t.size(), 3): if (t[i + 1] - t[i]).cross(t[i + 2] - t[i]).z < -1e-6: check(false, "%s: a triangle of %s faces the wall" % [face, c]); break
	for c in "0123456789,": check(S.text(c, 0.0, .1, .5, 0.0, 1.2).size() >= 6, "no figure " + c)
	for k in S.ICONS: check(S.icon(k, .3, .02, 0.0).size() > 12, "icon " + k)
	# no real shop or chain is named, and a chain is always the same stand-in in the same make of sign
	var ours := {}
	for k in S.CHAINS: ours[S.CHAINS[k][0]] = true
	for k in S.TRADES: for n in S.TRADES[k][1]: ours[n] = true
	for k in S.KINDS: for n in S.KINDS[k]: ours[n] = true
	for n in S.ANY: ours[n] = true
	for place in ["moheda", "bracke", "vrigstad", "jokkmokk"]:
		for q in JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place)).poi:
			if not q[0] in WorldGenerator.NAMED or q[0] == "station" or q[1] == "": continue
			for h in [0.0, .3, .77]:
				var n := S.name_of(q[0], q[1], h)
				check(ours.has(n) or n.get_slice("|", n.count("|")) in S.SURNAMES, "%s is signed %s" % [q[1], n])
				check(n.get_slice("|", n.count("|")) != q[1].get_slice(" ", 0), "%s keeps its owner's name" % q[1])
	for pair in [["ICA Rajden", "ICA Supermarket Grytan"], ["Coop", "Coop Jokkmokk"], ["OKQ8", "OKQ8 Jokkmokk"]]:
		var a := S.shop(pair[0], "shop", 9.0, .1)
		var b := S.shop(pair[1], "shop", 9.0, .8)
		check(a.name == b.name and a.parts.size() == b.parts.size() and a.parts[-1][0] == b.parts[-1][0], "%s and %s are not one chain" % pair)
	for h in [0.0, .4, .9]:
		check(S.name_of("shop", "Estvalls", h) in S.SURNAMES and S.name_of("shop", "Kjellbergs motor", h).begins_with("BIL & MOTOR|"), "a shop with its owner's name gets another's")
		check(not S.name_of("shop", "Jokkmokks livs", h).get_slice("|", 1) in S.SURNAMES, "a place is no owner")
	check(S.name_of("shop", "ICA", 0.0) != S.name_of("shop", "Coop", 0.0), "two chains share a stand-in")
	check([12.0, 22.4, 22.6, 23.6, .5, 1.5, 5.9, 6.0].map(S.shut) == [0, 0, 1, 2, 2, 3, 3, 0], "closing hours")
	check([0, 1, 2, 3].map(func(l: int) -> bool: return S.burns(l, 1)) == [true, true, true, false] and [0, 1, 2, 3].map(func(l: int) -> bool: return S.burns(l, 3)) == [true, false, false, false], "who goes out when")
	for burn: float in [S.TUBE, S.BOX, S.CEILING, S.FAULTY, S.CHASE]: for late in 4:  # as world.gdshader reads it, after eight bits
		var a := roundf((burn - late * S.SHUT_STEP) * 255.0) / 255.0
		check(int((ceilf(a * 5.0 - .03) / 5.0 - a) / S.SHUT_STEP + .5) == late, "the shader misreads %.2f, %d" % [burn, late])
	var styles := {}
	for i in 40:
		for n: String in ["ICA", "Salong Shirley", "Sportringen Dan's", "Pizzeria Verona", "Rojos"]:
			for w: float in [3.0, 8.0, 24.0]:
				var s := S.shop(n, "shop", w, i / 40.0)
				check(s.w <= w + .01, "%s is %.1f m on a %.1f m wall" % [n, s.w, w])
				styles[s.parts.size()] = true
				for p in s.parts: for v: Vector3 in p[1]: if absf(v.x) > w / 2 + .12 or v.y < -.12 or v.y > s.h + .12: check(false, "%s at %.3f runs outside its board: %s" % [s.name, i / 40.0, v]); break
	check(styles.size() > 3, "the signs are all alike")
	for h in [0.0, .37, .99]:
		var p := S.prices(h)
		check(p.size() == 3 and p.all(func(r: Array) -> bool: return RegEx.create_from_string("^1\\d,\\d\\d$").search(r[1]) != null), "prices %s" % [p])
	var g := WorldGenerator.new()
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json"))
	var out: Dictionary = g.build(D)
	check(out.meshes.any(func(m: Dictionary) -> bool: return m.cls == WorldGenerator.NEON), "no signs in Moheda")
	check(out.signs.filter(func(q: Array) -> bool: return not q[4].is_empty()).size() == 2, "Moheda has two stations")
	for q in out.pumps: for e in D.platform: check(not WorldGenerator.in_poly(Vector2(q[0].x, q[0].z), WorldGenerator.pts(e)), "a station on the railway's platform")
	for q in out.pumps: check(absf(q[0].y - g.height(q[0].x, q[0].z)) < .9, "a forecourt %.1f m over the ground" % (q[0].y - g.height(q[0].x, q[0].z)))
	for q in out.signs: check(q[1] > 1.0 and q[1] < 9.0 and q[3] > 5.0 and absf(q[0].y - g.height(q[0].x, q[0].z) - q[1]) < 3.0, "a light %.1f m up at %s" % [q[1], q[0]])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)
