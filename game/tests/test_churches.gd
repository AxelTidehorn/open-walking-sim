extends SceneTree
# Churches (#120): each part's roof keeps to the outline under it, free churches have no tower and no walled yard, churchyard walls stand clear of streets and leave the ways open, graves lie inside them.

func _initialize() -> void:
	var ok := true
	# a nave with a narrower chancel and a transept: three widths, no bounding box over them all
	var cross := PackedVector2Array([Vector2(-20, -4), Vector2(0, -4), Vector2(0, -9), Vector2(6, -9), Vector2(6, -4), Vector2(12, -4), Vector2(12, -2.5), Vector2(18, -2.5), Vector2(18, 2.5), Vector2(12, 2.5), Vector2(12, 4), Vector2(6, 4), Vector2(6, 9), Vector2(0, 9), Vector2(0, 4), Vector2(-20, 4)])
	ok = _check("parts of a cruciform plan", WorldGenerator.Churches._bays(cross).size(), 4) and ok
	var want := {
		moheda = {"Moheda kyrka": "medieval", "Moheda Filadelfia": "free", "Equmeniakyrkan Alvesta - Moheda": "free"},
		vrigstad = {"Vrigstad Kyrka": "stone", "Vrigstad missionskyrka": "free", "Pingstkyrkan Vrigstad": "free"},
		jokkmokk = {"Jokkmokks Nya Kyrka": "wood", "Jokkmokks Gamla Kyrka": "logs"}}
	for a in want:
		var G := WorldGenerator.new()
		G.build(JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a)))
		var C: RefCounted = G.churches
		var got := {}
		var over := 0
		for b in C.built:
			got[b.name] = b.style
			for v in b.bays:
				var s: Vector2 = C._span(b.loc, (v[0] + v[1]) / 2)
				if (v[2] + v[4]) / 2 < s.x - 1.0 or (v[3] + v[5]) / 2 > s.y + 1.0: over += 1
		ok = _check("%s: churches %s" % [a, got], int(got == want[a]), 1) and ok
		ok = _check(a + ": parts wider than the outline under them", over, 0) and ok
		if a == "moheda": ok = _check("moheda: mapped bell towers that are the church's own", C.swallowed.size(), 1) and ok
		var bad := 0
		for w in C.walls:
			var m: Vector2 = (w[0] + w[1]) / 2
			if C._on_street(m, 0.0) or G._on_way(w[0], w[1], .3): bad += 1
		ok = _check(a + ": churchyard wall sections in a street or across a way", bad, 0) and ok
		ok = _check("%s: a walled churchyard with gates (%d m, %d gates)" % [a, C.wall_m, C.gates.size()], int(C.wall_m > 200 and C.gates.size() > 0), int(a != "jokkmokk")) and ok
		var wrong := 0
		for it in C.graves:
			var q: Vector2 = it[0]
			if not G.graveyards.any(func(p: PackedVector2Array) -> bool: return WorldGenerator.in_poly(q, p)) or G.near_building(q.x, q.y, 1.0) or G._on_way(q, q, .5) or C._on_street(q, 0.0): wrong += 1
		ok = _check("%s: graves outside the churchyard, by a wall or on a way (%d graves)" % [a, C.graves.size()], wrong, 0) and ok
		ok = _check(a + ": has graves", int(C.graves.size() > 100), 1) and ok
		var close := 0
		for i in C.gates.size(): for j in i: if C.gates[i][0].distance_to(C.gates[j][0]) < C.gates[i][1] + C.gates[j][1] + .5: close += 1
		ok = _check(a + ": gates on top of each other", close, 0) and ok
	# the churches drawn from photographs: each is found by its name on its own map and drawn there alone, on flat ground. Heights are the drawn ones, spire and cross in; only the cathedral's is known (63 m)
	var known := {vaxjo = {"växjö domkyrka": 64, "skogslyckans kyrka": 17}, jonkoping = {"sofiakyrkan": 57, "kristine kyrka": 34, "slottskapellet": 17, "österns assyriska kyrka": 30},
		mv08 = {"lammhults kyrka": 15}, mv09 = {"hjälmseryds kyrka": 32}, vj03 = {"svenarums kyrka": 25}, vj07 = {"barnarps kyrka": 13}, vj09 = {"ljungarums kyrka": 13}, vx03 = {"öhrs kyrka": 24}, vx05 = {"öjaby kyrka": 14},
		varnamo = {"värnamo kyrka": 42, "sankt johannes kyrka": 6}, vn03 = {"alvesta kyrka": 13, "skogskyrkan": 11}, ve05 = {"skillingaryds kyrka": 10}, ve09 = {"vaggeryds kyrka": 17}}
	var seen := ["moheda kyrka", "vrigstad kyrka", "jokkmokks nya kyrka", "jokkmokks gamla kyrka"]  # built above
	for a in known:
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % a))
		for name in known[a]:
			var G := WorldGenerator.new()
			var C := WorldGenerator.Churches.new(G, D)
			seen.append(name)
			var it: Array = C.at.keys().filter(func(i: int) -> bool: return C.at[i].name.to_lower() == name)
			ok = _check("%s: %s is on the map" % [a, name], it.size(), 1) and ok
			if it.is_empty(): continue
			G.bell_nodes = D.towers
			C._draw(C.at[it[0]], WorldGenerator.pts(D.b[it[0]][1]), 0.0, 0.0)
			var top := 0.0
			for k in G.geo: for v: Vector3 in G.geo[k][0]: top = maxf(top, v.y)
			ok = _check("%s: %.1f m high, about %d wanted" % [name, top, known[a][name]], int(absf(top - known[a][name]) < 2.0), 1) and ok
	ok = _check("known churches no map is asked for", WorldGenerator.Churches.KNOWN.keys().filter(func(n: String) -> bool: return not n in seen).size(), 0) and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _check(what: String, got: int, want: int) -> bool:
	print("%s %s: %d%s" % ["ok  " if got == want else "FAIL", what, got, "" if got == want else " (expected %d)" % want])
	return got == want
