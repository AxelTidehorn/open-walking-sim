extends SceneTree
# The lit signs (world/signs.gd): every typeface has the letters and faces the street, no real shop or chain is named and a chain's stand-in is always the same,
# a sign keeps to its wall, prices read as prices, and a
# place gets its signs, their light and its stations. Run: godot --headless --path game --script res://tests/test_signs.gd
const S := preload("res://world/signs.gd")
var ok := true


func check(good: bool, what: String) -> void:
	if not good: ok = false; print("FAIL ", what)


# A shop at a corner gets one entrance, with its sign and a clear aisle on that side. The editor can move it to the gable.
func _fronts() -> void:
	for case in [["supermarket", "Coop", 3, 0], ["yes", "Vårblommor", 5, 3], ["yes", "Optica", 0, 2]]:
		var large: bool = case[0] == "supermarket"
		var w := 16 if large else 8
		var d := 12 if large else 5
		var hand := {} if large else {front = Vector2(w, 0)}
		var D := {b = [[case[0], [[-w, -d], [w, -d], [w, d], [-w, d], [-w, -d]], case[3], "business", hand]],
			r = [["residential", [[-50, -d - 9], [50, -d - 9]]], ["residential", [[w + 10, -50], [w + 10, 50]]]],
			poi = [["shop", case[1], 0, 0]]}
		var g := WorldGenerator.new()
		g.terrain = Terrain.new({n = 2, step = 200, x0 = -100, dm = [80, 80, 80, 80]})
		g.churches = WorldGenerator.Churches.new(g, D)
		g.landmarks = WorldGenerator.Landmarks.new(g, D)
		g.halls = Halls.new(g, D)
		g.poi = D.poi
		g._index_roads(D.r)
		g._buildings(D)
		g._name_signs(D)
		var at := Vector2(0, -d) if large else Vector2(w, 0)
		var n := at.normalized()
		check(g.fronts.get(0) == [at, n] and g._door_front(at + n, .1), "shop entrance and approach " + case[1])
		check(not g.out.signs.is_empty() and g.out.signs.all(func(l: Array) -> bool: return (Vector2(l[0].x, l[0].z) - at).dot(n) > 0), "signs on the shop wall")
		check(not g.out.shop_windows.is_empty() and g.out.shop_windows.all(func(w: Array) -> bool: return Vector2.from_angle(w[1]).dot(n) > .999), "shop light faces the street")
		check(g.geo.has(g.SHOPGLASS), "missing shop glass")
		if not g.geo.has(g.SHOPGLASS): continue
		var glass: Array = g.geo[g.SHOPGLASS]
		var doors := 0
		for i in range(0, glass[0].size(), 6):
			var a: Vector3 = glass[0][i]
			var c: Color = glass[1][i]
			if a.y < 8.15: doors += 1
			var offset := Vector2(a.x, a.z) - at
			check(absf(offset.dot(n)) < .12 and is_equal_approx(offset.dot(n.orthogonal()), (c.g - .5) * 32.0), "room aligned with the door")
			check(roundi(c.r * 16) == case[2] and c.b == 1.0 and is_zero_approx(c.a), "shop kind and floor " + case[1])
		check(doors == 1 and glass[0].size() >= 18, "one door with windows either side")


# Change the clock without changing the amount of street or residential light.
func _hours() -> void:
	for kind in 7:
		var store := WorldGenerator.new()
		store.shop_glass(Vector3.ZERO, Vector3.RIGHT, 2.0, 0.0, 1.0, 0.0, kind)
		var timed := kind in [0, 2, 3, 5]
		check((store.geo[store.SHOPGLASS][1][0].b > .5) == timed and (not store.out.shop_windows.is_empty()) == timed, "shop hours for room %d" % kind)
	var holder := Node3D.new()
	var view := WorldView.new(holder, ShaderMaterial.new())
	var mat := ShaderMaterial.new()
	view.world_mats.append(mat)
	view.signs.append([Vector3.UP * 4, 4.0, Color.WHITE, 14.0, [], Vector3.ZERO])
	view.shop_windows.append(Vector4(1, 1, 0, 0))
	view.windows.append([Vector3.UP, 0.0, .1, false])
	var atm := Atmosphere.new({hour = 12.0}, null, null)
	atm.win = .5
	for sample in [[12.0, true], [22.0 - 1.0 / 60, true], [22.0, false], [0.0, false], [6.0 - 1.0 / 60, false], [6.0, true]]:
		atm.state.hour = sample[0]
		atm.lit = sample[0] != 12.0
		check(atm.shops_lit() == sample[1], "shop lights at %.3f" % sample[0])
		view.apply_lighting(atm, true)
		check(view.lit_windows.has(view.shop_windows[0]) == (atm.lit and sample[1]), "shop light on pavement at %.3f" % sample[0])
		check(view.lit_windows.has(Vector4(0, 1, 0, 0)) == atm.lit, "residential window at %.3f" % sample[0])
		view._near_signs(Vector3.ZERO)
		check(mat.get_shader_parameter("SN") == 1, "sign missing at %.3f" % sample[0])
	holder.free()


func _initialize() -> void:
	_hours()
	_fronts()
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
