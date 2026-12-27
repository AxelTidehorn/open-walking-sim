extends SceneTree
# What stands by the road between Moheda and Vrigstad (D-037): lamps only where someone needs them, posts, power line and signposts clear of the road, and the places
# to stop at (data/edits/mv06.json by a forest tarn, mv15.json by a lake; mv13.json is the church's car park).  godot --headless --path game --script res://tests/test_roadside.gd
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL ", what)


func _initialize() -> void:
	await process_frame
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mv13.json"))
	var edits := Edits.read("mv13")
	check(Edits.lay(D, edits).is_empty(), "every edit finds its place")
	var g := WorldGenerator.new()
	g.build(D)
	var at := func(o: Array) -> Vector2: return Vector2(o[0], o[1])
	var near := func(list: Array, q: Vector2, r: float) -> int: return list.filter(func(o: Array) -> bool: return at.call(o).distance_to(q) < r).size()

	check(g.lamp_src.size() > 15 and near.call(g.lamp_src, Vector2(174, -665), 60.0) >= 2, "lamps where road 744 meets road 30")
	for q: Vector2 in [Vector2(813, -874), Vector2(-77, 706), Vector2(-637, 416)]: check(near.call(g.lamp_src, q, 150.0) == 0, "a lamp out in the country at %s" % q)
	for e in g.roads: if WorldGenerator._speed(e) >= WorldGenerator.OPEN_ROAD: check(WorldGenerator.reach(e) == 0.0, "a sidewalk by a country road")

	var signs := []
	for k: String in g.traffic_signs: signs.append_array(g.traffic_signs[k])
	for group: Array in [["lamp", g.lamp_src], ["pole", g.pole_src], ["sign", signs], ["post", g.road_posts.posts]]:
		for o: Array in group[1]: check(not g._car_road(at.call(o), .1), "a %s in the road at %.0f, %.0f" % [group[0], o[0], o[1]])
	check(g.road_posts.posts.size() > 60, "%d delineators" % g.road_posts.posts.size())
	check(near.call(g.pole_src, Vector2(-87, 16), 200.0) >= 3, "a power line by the road through the fields")

	for s: Array in Areas.SIGNPOSTS.mv13:  # each stands by its junction and points down its arm
		var here: Array = g.traffic_signs.get(s[0] + " " + s[3], []).filter(func(o: Array) -> bool: return at.call(o).distance_to(Vector2(s[1], s[2])) < 40.0)
		check(here.size() == 1, "%d signs to %s" % [here.size(), s[3]])
		if s[0] == "name" or here.is_empty(): continue
		var dir := Vector2(cos(here[0][2]), -sin(here[0][2]))
		check(g._arc(g.pts(g.roads[_way(g, Vector2(s[1], s[2]))][1]), at.call(here[0]) + dir * 30.0).y < 12.0, "the sign to %s points along its road" % s[3])
		if s[3] in ["Moheda", "Vrigstad"]: check((dir.y > 0.0) == (s[3] == "Moheda"), "Moheda is south and Vrigstad north")

	_stop("mv06")
	_stop("mv15")
	# a place left while the next piece writes its signs: the two threads waited for each other, and the game stood still
	var w := WorldView.new(root, ShaderMaterial.new())
	w._job = Thread.new()
	w._job.start(func() -> Dictionary: OS.delay_msec(200); return StreetProps.town_sign("Rörvik"))
	w.close()
	check(w._job == null, "a place can be left while its next piece is built")
	print("FAILED" if bad else "PASS")
	quit(1 if bad else 0)


func _stop(place: String) -> void:  # a rest place by the road, and a path from it that comes out by real water with nothing in the way
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place))
	var edits := Edits.read(place)
	check(Edits.lay(D, edits).is_empty(), place + ": every edit finds its place")
	var g := WorldGenerator.new()
	g.build(D)
	var p := PackedVector2Array()
	for e: Dictionary in edits.drawn: if e.kind == "footway": p = WorldGenerator.pts(e.shape)
	var w: Array = g.terrain.near_water(p[-1])
	check(w.size() > 0 and w[0] < 12.0, place + ": the path ends by the water")
	for i in p.size() - 1:
		for f in [0.0, .25, .5, .75]:
			var q := p[i].lerp(p[i + 1], f)
			check(not g.out.obstacles.any(func(o: Dictionary) -> bool: return Vector2(o.x, o.z).distance_to(q) < .8), "%s: something stands on the path at %s" % [place, q])


func _way(g: WorldGenerator, q: Vector2) -> int:
	var best := 0
	for i in g.roads.size(): if WorldGenerator.CARS.has(g.roads[i][0]) and g._arc(g.pts(g.roads[i][1]), q).y < g._arc(g.pts(g.roads[best][1]), q).y: best = i
	return best
