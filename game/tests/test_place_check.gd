extends SceneTree
# PlaceCheck (world/place_check.gd) finds each thing it is there to find and is quiet about an untouched place; and one's own edits lie over those that
# ship with a place as they should (Edits._merged).

var fail := 0


func check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	fail += int(not ok)


func _initialize() -> void:
	await process_frame
	for area in ["moheda", "vrigstad", "jokkmokk"]:
		var M: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % area))
		check("%s as it is: nothing" % area, PlaceCheck.map(M, Edits.none()).is_empty())
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vrigstad.json"))
	var keys: Array = D.r.map(Edits.road_key)
	var hs: Array = D.b.map(Edits.key)
	var says := func(what: String, level: String, text: String, edit: Dictionary) -> void:
		var o := PlaceCheck.map(D, Edits.none().merged(edit, true))
		check("%s: %s" % [what, o.map(func(n: Array) -> String: return n[0] + " " + n[1]).slice(0, 3)], o.any(func(n: Array) -> bool: return n[0] == level and text in n[1]))
	says.call("lost", PlaceCheck.STOP, "hittar inte", {roads = [{at = [9000.0, 0.0], length = 50.0, kind = "main"}]})
	# a street whose far end hangs on it alone
	var ends := {}
	for r in D.r: if PlaceCheck._cars(r): for q in [r[1][0], r[1][-1]]: ends[str(q)] = ends.get(str(q), 0) + 1
	var cut := -1
	for i in D.r.size():
		if cut < 0 and PlaceCheck._cars(D.r[i]) and keys[i].length > 60 and PlaceCheck.map(D, Edits.none().merged({roads = [keys[i].merged({remove = true})]}, true)).size(): cut = i
	check("some street carries others", cut >= 0)
	says.call("cut off", PlaceCheck.STOP, "nås inte längre", {roads = [keys[cut].merged({remove = true})]})
	says.call("made a footpath", PlaceCheck.STOP, "nås inte längre", {roads = [keys[cut].merged({kind = "foot"})]})
	var street: int = range(D.r.size()).filter(func(i: int) -> bool: return D.r[i][0] == "residential" and keys[i].length > 100)[0]
	says.call("width", PlaceCheck.WARN, "ovanlig bredd", {roads = [keys[street].merged({width = 9.0})]})
	var h: int = range(hs.size()).filter(func(i: int) -> bool: return hs[i].area > 200)[0]
	var c := Vector2(hs[h].at[0], hs[h].at[1])
	var box := func(q: Vector2, d: float) -> Array: return [[q.x - d, q.y - d], [q.x + d, q.y - d], [q.x + d, q.y + d], [q.x - d, q.y + d]]
	says.call("plot over a street", PlaceCheck.STOP, "Tomten går över", {houses = [hs[h].merged({plot = box.call(Vector2(keys[street].at[0], keys[street].at[1]), 8.0)})]})
	says.call("no way in", PlaceCheck.WARN, "ingen väg in", {houses = [hs[h].merged({opening = {at = [c.x, c.y], kind = "none"}})]})
	says.call("moved onto a street", PlaceCheck.STOP, "Huset står på", {houses = [hs[h].merged({to = keys[street].at})]})
	says.call("a new house in another", PlaceCheck.WARN, "i ett annat hus", {houses = [Edits.key([0, box.call(c + Vector2(3, 0), 5.0)]).merged({new = box.call(c + Vector2(3, 0), 5.0)})]})
	says.call("off the ground", PlaceCheck.STOP, "hittar inte längre", {houses = [hs[h].merged({to = [9000, 0]})]})
	says.call("a large shed", PlaceCheck.WARN, "ovanligt för uthus", {houses = [hs[h].merged({kind = "shed"})]})
	says.call("many gone", PlaceCheck.WARN, "är borttagna", {houses = hs.slice(0, 90).map(func(k: Dictionary) -> Dictionary: return k.merged({remove = true}))})
	says.call("a car park through a house", PlaceCheck.WARN, "genom ett hus", {drawn = [{kind = "parking", shape = box.call(c, 10.0)}]})
	check("asphalt up to the walls is no fault", not PlaceCheck.map(D, Edits.none().merged({drawn = [{kind = "asphalt", shape = box.call(c, 10.0)}]}, true)).any(func(n: Array) -> bool: return "genom ett hus" in n[1]))
	says.call("a path through a house", PlaceCheck.WARN, "genom ett hus", {drawn = [{kind = "footway", shape = [[c.x - 40, c.y], [c.x + 40, c.y]]}]})
	says.call("a street through a house", PlaceCheck.STOP, "genom ett hus", {drawn = [{kind = "street", shape = [[c.x - 40, c.y], [c.x + 40, c.y]]}]})
	var brook := WorldGenerator.pts(D.stream[0])
	var over := (brook[0] + brook[1]) / 2
	var out := (brook[1] - brook[0]).orthogonal().normalized() * 9.0
	says.call("a street over a brook, joined to nothing", PlaceCheck.WARN, "korsar ett vattendrag", {drawn = [{kind = "street", shape = [[over.x - out.x, over.y - out.y], [over.x + out.x, over.y + out.y]]}]})
	says.call("off the map", PlaceCheck.STOP, "utanför kartan", {drawn = [{kind = "cycleway", shape = [[0, 0], [5000, 0]]}]})
	says.call("over a street", PlaceCheck.WARN, "ligger över", {drawn = [{kind = "parking", shape = box.call(Vector2(keys[street].at[0], keys[street].at[1]), 8.0)}]})
	var short: int = range(D.r.size()).filter(func(i: int) -> bool: return D.r[i][0] == "residential" and keys[i].length > 12 and keys[i].length < 25)[0]
	var tried := Edits.none().merged({roads = [keys[short].merged({islands = "left"})]}, true)
	var got := PlaceCheck.built(WorldGenerator.outline(D, tried, Vector2(keys[short].at[0], keys[short].at[1])))
	check("no room for islands: %s" % [got], got.size() == 1 and "Slalomöarna" in got[0][1])
	check("no town, no pass", PlaceCheck.whole(WorldGenerator.new(), {})[0][0] == PlaceCheck.STOP)

	Edits.folder = "user://test_place_check"
	Edits.shipped = "user://test_place_check_ship"
	var ship := func(all: Dictionary) -> void:  # as if it came with the game
		var was := [Edits.folder, Edits.shipped]
		Edits.folder = was[1]
		Edits.shipped = "user://test_place_check_none"
		Edits.save("vrigstad", all)
		Edits.folder = was[0]
		Edits.shipped = was[1]
	DirAccess.remove_absolute(Edits.path("vrigstad"))
	var e := func(i: int, colour: String) -> Dictionary: return hs[i].merged({colour = colour})
	ship.call({houses = [e.call(0, "red"), e.call(1, "red"), e.call(2, "red")]})
	var mine := Edits.read("vrigstad")
	check("the place's own are read", mine.houses.size() == 3)
	mine.houses[0].colour = "white"  # changed
	mine.houses.remove_at(1)  # put back as on the map
	mine.houses.append(e.call(5, "grey"))  # added
	Edits.save("vrigstad", mine)
	check("saved over them", Edits.read("vrigstad").houses.size() == 3)
	ship.call({houses = [e.call(0, "brick"), e.call(1, "brick"), e.call(2, "brick"), e.call(3, "red"), e.call(5, "red")]})  # the place has moved on
	var now := {}
	for x in Edits.read("vrigstad").houses: now[Edits.find(hs, x)] = x.colour
	check("mine stay, the rest follow: %s" % now, now == {0: "white", 5: "grey", 2: "brick", 3: "red"})
	DirAccess.remove_absolute(Edits.path("vrigstad"))
	DirAccess.remove_absolute(Edits.shipped + "/vrigstad.json")
	print("FAILED" if fail else "PASS")
	quit(1 if fail else 0)
