extends SceneTree
# The map editor's roads, car parks and drawn ways (world/edits.gd, D-013): sidewalks, trees, bays and islands on the side one chose and clear of driveways
# and crossings, cars that wind round the islands, and picking, changing, drawing and undoing in the editor.

const AREA := "vrigstad"
const traffic := preload("res://traffic.gd")
var fail := 0


func check(what: String, ok: bool) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	fail += int(not ok)


func data() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % AREA))


func _initialize() -> void:
	await process_frame
	Edits.folder = "user://test_edits_roads"
	Edits.shipped = "user://test_edits_none"
	DirAccess.remove_absolute(Edits.path(AREA))
	var D := data()
	var keys: Array = D.r.map(Edits.road_key)
	var same := range(keys.size()).filter(func(i: int) -> bool: return Edits.find(keys, keys[i], "length") != i).size()
	check("every road finds itself: %d of %d do not" % [same, keys.size()], same == 0)
	var streets := range(D.r.size()).filter(func(i: int) -> bool: return D.r[i][0] == "residential" and D.r[i][3] == "" and keys[i].length > 150 and Vector2(keys[i].at[0], keys[i].at[1]).length() < 600)
	streets.sort_custom(func(a: int, b: int) -> bool: return keys[a].length > keys[b].length)
	var isle: int = streets[0]
	var tree: int = streets[1]
	var lot: int = Edits.lots(D)[0]
	var stone: int = streets[2]
	var edits := {houses = [], roads = [keys[isle].merged({islands = "left"}), keys[tree].merged({walk = "right", trees = "right", parking = "left"}), keys[stone].merged({surface = "cobble", walk = "both", walk_surface = "sett_square"}), {at = [9000.0, 0.0], length = 50.0, kind = "main"}],
		lots = [Edits.key(D.areas[lot]).merged({remove = true})], drawn = [{kind = "cycleway", surface = "sett", shape = [[700, 700], [740, 720]]}, {kind = "parking", shape = [[700, 730], [740, 730], [740, 760], [700, 760]]}, {kind = "sett", shape = [[760, 730], [780, 730], [780, 760], [760, 760]]}, {kind = "asphalt", shape = [[800, 730], [820, 730], [820, 760], [800, 760]]}, {kind = "gravel", shape = [[830, 730], [850, 730], [850, 760], [830, 760]]}]}
	var new_street := {kind = "street", name = "Provgatan", walk = "both", shape = [[53.3, 142.0], [74.4, 66.0]]}  # from Garvaregatan to Växjövägen, its ends a metre off
	edits.drawn.append(new_street)
	edits.trees = [{at = [100, 120], kind = "oak", size = 1.0}, {at = [53.3, 141], kind = "birch", size = 1.0}]  # the second on the new street
	check("saved and read back", Edits.save(AREA, edits) and Edits.read(AREA).roads.size() == 4 and Edits.read(AREA).drawn.size() == 6 and not Edits.read(AREA).error)
	for bad: Dictionary in [{drawn = [new_street.merged({name = "x".repeat(60)}, true)]}, {drawn = [new_street.merged({width = 40})]}, {drawn = [{kind = "street", shape = [[0, 0], [0, 0]]}]}, {roads = [keys[0].merged({walk = "up"})]}, {roads = [keys[0].merged({width = 40})]}, {roads = [keys[0].merged({surface = "ice"})]}, {drawn = [{kind = "cobble", shape = [[0, 0], [1, 1]]}]}, {roads = [keys[0].merged({walk_surface = "paved"})]}, {drawn = [{kind = "footway", surface = "ice", shape = [[0, 0], [9, 1]]}]}, {drawn = [{kind = "parking", shape = [[0, 0], [1, 1]]}]}, {drawn = [{kind = "cycleway", shape = "x"}]}, {lots = [3]}]:
		Edits.save(AREA, {houses = []}.merged(bad))
		check("refused: %s" % bad, Edits.read(AREA).error)
	var E := data()
	check("a road that is gone is reported", Edits.lay(E, edits).size() == 1)
	check("a car park gone and one drawn, and a cycle way", E.areas.size() == D.areas.size() + 3 and E.areas[-3][0] == "sett" and E.areas[-4][1].size() == 5 and E.r.size() == D.r.size() + 2 and E.r[-2][0] == "cycleway")
	var ends: Array = [E.r[-1][1][0], E.r[-1][1][-1]].map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))
	var g := WorldGenerator.new()
	g.build(E)
	var way := func(i: int) -> PackedVector2Array: return WorldGenerator.pts(D.r[i][1])
	var right_of := func(p: PackedVector2Array, q: Vector2) -> Array:  # [metres from the line, to the right of it]
		var best := [INF, false]
		for k in p.size() - 1:
			var d := WorldGenerator.seg_dist(q, p[k], p[k + 1])
			if d < best[0]: best = [d, (p[k + 1] - p[k]).cross(q - p[k]) > 0]
		return best
	check("a drawn street has a junction at each end", ends.all(func(q: Vector2) -> bool: return g.junction_arms.any(func(a: Array) -> bool: return a[0].distance_to(q) < .1 and a[1].size() == 3)) and new_street.shape[0] == [53.3, 142.0])
	check("the oak stands, the birch on the street does not", g.trees[WorldGenerator.OAK].any(func(a: Array) -> bool: return a[0] == 100 and a[1] == 120) and not g.trees[WorldGenerator.BIRCH].any(func(a: Array) -> bool: return a[1] == 141))
	# the editor's piece of the town has the town's trees
	var near_ := WorldGenerator.outline(D, edits, Vector2(53, 100), true)
	var in_it := func(w: WorldGenerator) -> Dictionary:
		var o := {}
		for k in w.trees.size(): for a in w.trees[k]: if a[2] > 0.0 and Vector2(a[0], a[1]).distance_to(Vector2(53, 100)) < 90.0: o[[k, snappedf(a[0], .1), snappedf(a[1], .1)]] = true
		return o
	var town: Dictionary = in_it.call(g)
	var piece: Dictionary = in_it.call(near_)
	near_.replant(edits.trees)
	check("and again when only trees have changed", in_it.call(near_) == piece)
	var both := town.keys().filter(func(a: Array) -> bool: return piece.has(a)).size()
	check("the same trees in the editor as in the town: %d of %d, %d there" % [both, town.size(), piece.size()], both > town.size() * .93 and both > piece.size() * .93 and both > 20)
	var brook := Vector2(D.stream[0][0][0], D.stream[0][0][1])
	var bank := WorldGenerator.outline(D, edits, brook, true)
	var there: Array = bank.trees.reduce(func(a: Array, l: Array) -> Array: return a + l, []).filter(func(a: Array) -> bool: return a[2] > 0.0 and Vector2(a[0], a[1]).distance_to(brook) < 60.0 and not bank.in_street(Vector2(a[0], a[1]), 1.0))  # not those on islands: laid out by the whole street, of which this has a part
	check("by the brook too, and none in it: %d" % there.size(), there.size() > 3 and there.all(func(a: Array) -> bool: return not bank._wet(a[0], a[1]) and g.tree_grid.get(Vector2i((Vector2(a[0], a[1]) / 8).floor()), []).any(func(q: Array) -> bool: return q[0].distance_to(Vector2(a[0], a[1])) < .1)))
	check("and its sidewalks", g.pedestrian_edges.filter(func(e: Array) -> bool: return WorldGenerator.seg_dist((e[0] + e[1]) / 2, ends[0], ends[1]) < 5.0).size() > 20)
	# joined: across two ways, one of them at its own corner, and a later one onto the first
	var R := [["residential", [[0, -50], [0, 50]], "", "", ""], ["footway", [[30, -50], [31, 1], [30, 50]], "", "", ""], ["residential", [[50, -9], [50, 9]], "", "bridge", ""]]
	var two := [Edits.row_of({kind = "street", shape = [[-40, 0], [80, 0]]}), Edits.row_of({kind = "street", shape = [[60, 2], [60, 60]]})]
	Edits._knit(R + two, two)
	check("knit: %s" % [two[0][1]], two[0][1].size() == 5 and [0.0, 0.0] in R[0][1] and two[0][1][2] == R[1][1][1] and R[1][1].size() == 3 and R[2][1].size() == 2 and two[1][1][0] == two[0][1][3])
	var walks := [0, 0]
	for e: Array in g.pedestrian_edges:
		var o: Array = right_of.call(way.call(tree), ((e[0] + e[1]) / 2))
		if o[0] > 4.0 and o[0] < 7.0 and not e[4]: walks[int(o[1])] += 1
	check("the sidewalk is on the right: %s" % [walks], walks[1] > 10 and walks[0] < walks[1] / 5)
	var row: Array = g.street_trees.map(func(t: Array) -> Array: return right_of.call(way.call(tree), Vector2(t[0], t[1]))).filter(func(o: Array) -> bool: return o[0] < 6.0)
	check("a row of %d trees between it and the road" % row.size(), row.size() > 5 and row.all(func(o: Array) -> bool: return o[1] and o[0] > 2.8))
	check("%d bays on the left" % g.bays.size(), g.bays.size() > 5 and g.bays.all(func(b: Array) -> bool: return not right_of.call(way.call(tree), b[0])[1]))
	var lot2: PackedVector2Array = WorldGenerator.pts(edits.drawn[1].shape)
	var grown := 0
	for t in g.tree_grid.values(): for q in t: grown += int(Geometry2D.is_point_in_polygon(q[0], lot2))
	check("nothing grows on the drawn car park: %d" % grown, grown == 0 and g.in_street(Vector2(720, 745), 0.0))
	var laid := [0, 0, 0, 0]  # corners of cobbles on the street, of setts on the square and on the drawn way, of square setts beside the street
	for i in g.geo[WorldGenerator.GRAVEL][0].size():
		if g.geo[WorldGenerator.GRAVEL][1][i].a > .75: continue
		var v: Vector3 = g.geo[WorldGenerator.GRAVEL][0][i]
		var kind: float = g.geo[WorldGenerator.GRAVEL][1][i].g
		var sett := kind > .75
		if kind > .25 and not sett: laid[3] += int(right_of.call(way.call(stone), Vector2(v.x, v.z))[0] > 2.0)
		laid[2] += int(sett and WorldGenerator.seg_dist(Vector2(v.x, v.z), Vector2(700, 700), Vector2(740, 720)) < 2.5)
		laid[0] += int(kind < .25 and right_of.call(way.call(stone), Vector2(v.x, v.z))[0] < 6.0)
		laid[1] += int(sett and Rect2(759.9, 729.9, 20.2, 30.2).has_point(Vector2(v.x, v.z)))
	var tells := WorldGenerator.STONES.keys().all(func(k: String) -> bool: return Edits.SURFACES.has(k) and Edits.DRAWN.has(k) and k in Edits.RINGS)
	check("every stone can be chosen and drawn", tells)
	check("a cobbled street and square: %s" % [laid], laid[0] > 100 and laid[1] > 10 and laid[2] > 10 and laid[3] > 100 and g.ground_kind(770, 745) == "road" and g.in_street(Vector2(770, 745), 0.0))
	for yard: Array in [[WorldGenerator.ROAD, 810.0, "asphalt"], [WorldGenerator.GRAVEL, 840.0, "gravel"]]:
		var on: int = range(g.geo[yard[0]][0].size()).filter(func(i: int) -> bool: return Rect2(yard[1] - 10.1, 729.9, 20.2, 30.2).has_point(Vector2(g.geo[yard[0]][0][i].x, g.geo[yard[0]][0][i].z)) and (g.geo[yard[0]][1][i].a < .95) == (yard[2] == "asphalt")).size()
		var green := 0
		for t in g.tree_grid.values(): for q in t: green += int(Rect2(yard[1] - 10, 730, 20, 30).has_point(q[0]))
		check("a yard of %s, bare: %d corners, %d plants" % [yard[2], on, green], on > 10 and green == 0 and g.ground_kind(yard[1], 745) == "road" and g.in_street(Vector2(yard[1], 745), 0.0))
	check("every yard can be drawn", WorldGenerator.YARDS.keys().all(func(k: String) -> bool: return Edits.DRAWN.has(k) and k in Edits.RINGS))
	var paved_arm := [0.0, Vector2.UP, range(g.roads.size()).filter(func(i: int) -> bool: return not g.hand(g.roads[i]).has("walk_surface"))[0]]
	var stone_arm := [0.0, Vector2.RIGHT, range(g.roads.size()).filter(func(i: int) -> bool: return g.hand(g.roads[i]).has("walk_surface"))[0]]
	check("a corner gets the stone whichever street is counted first", g._walk_round(paved_arm, stone_arm, Vector2.ZERO) == g._walk_round(stone_arm, paved_arm, Vector2.ZERO) and g._walk_round(stone_arm, paved_arm, Vector2.ZERO)[0] == WorldGenerator.GRAVEL)
	check("none on a driveway", not g.bays.any(func(b: Array) -> bool: return g._on_drive(b[0], 1.0)) and not g.street_trees.any(func(t: Array) -> bool: return g._on_drive(Vector2(t[0], t[1]), .5)))
	check("%d islands, by turns" % g.islands.size(), g.islands.size() >= 3)
	var wi: int = range(g.roads.size()).filter(func(i: int) -> bool: return WorldGenerator.hand(g.roads[i]).has("islands"))[0]  # the generator may have split a road before it
	var met := [0, 0]
	for l in g.islands: for q: Vector2 in l[0]: met[0] += int(g._on_drive(q, .3)); met[1] += int(g._in_mouth(q, wi))
	check("clear of driveways and side streets: %s" % [met], met == [0, 0])
	# the lane past them: laid as traffic does it, the middle of a car keeps half a car's width from every kerb
	var p: PackedVector2Array = WorldGenerator.pts(g.roads[wi][1])  # as built: its bends are rounded off
	var w := WorldGenerator.width(E.r[isle])
	var tight := INF
	for sd in [-1.0, 1.0]:
		var lane := PackedVector2Array()
		var near := PackedInt32Array()
		for s in WorldGenerator._stations(p):
			var off := g._pushed(s[0])
			lane.append(s[0] + s[1].normalized() * sd * w / 4 * (1.0 - off.length() / w) + off / 2)
			near.append(traffic.EVEN)
		lane = traffic._evened(lane, near)
		near.fill(3)
		for car in traffic._evened(lane, near):
			for l in g.islands: for k in l[0].size() - 1: tight = minf(tight, WorldGenerator.seg_dist(car, l[0][k], l[0][k + 1]))
	check("both lanes pass %.2f m from the kerbs" % tight, tight > .9)

	DirAccess.remove_absolute(Edits.path(AREA))
	var ed: Control = preload("res://editor.gd").new()
	root.add_child(ed)
	ed.open(AREA)
	ed.canvas.size = Vector2(1000, 700)
	var mid := Vector2(keys[tree].at[0], keys[tree].at[1])
	ed.pick(mid)
	check("a tap picks the street", ed.what == "roads" and ed.sel == tree and ed.road_box.visible and not ed.house_box.visible)
	ed.change("walk", "both")
	ed.change("parking", "left")
	ed.change("islands", "right")
	check("islands take the bays' place", ed.all.roads.size() == 1 and not ed.all.roads[0].has("parking") and Edits.read(AREA).roads[0].islands == "right")
	ed.change("remove", true)
	ed.change("", null)
	check("the street as on the map", ed.all.roads.is_empty())
	ed.draw_new("street")
	ed.zoom = 8.0
	ed.pick(Vector2(55, 143))
	check("a tap beside a street lands on it: %s" % [ed.ink], Vector2(ed.ink[0][0], ed.ink[0][1]).distance_to(Vector2(55, 143)) > .3 and range(ed.roads.size()).any(func(i: int) -> bool: return Edits.nearest(ed.roads[i], Vector2(ed.ink[0][0], ed.ink[0][1]))[0].distance_to(Vector2(ed.ink[0][0], ed.ink[0][1])) < .1))
	ed.draw_new("")
	var park: int = range(ed.lots.size()).filter(func(i: int) -> bool: return Geometry2D.is_point_in_polygon(WorldGenerator._centre(ed.lots[i]), ed.lots[i]))[0]
	ed.sel = -1
	ed.data.r = []  # an aisle through it would be picked first
	ed.roads = []
	ed._pick_other(WorldGenerator._centre(ed.lots[park]))
	check("a car park picked: %s %d, %d" % [ed.what, ed.sel, park], ed.what == "lots" and ed.sel == park)
	ed.draw_new("parking")
	for q: Vector2 in [Vector2(700, 730), Vector2(740, 730)]: ed.pick(q)
	ed.finish()
	check("two corners are no car park", ed.all.drawn.is_empty() and ed.pen == "parking")
	ed.draw_new("footway")
	for q: Vector2 in [Vector2(700, 800), Vector2(740, 800)]: ed.pick(q)
	ed.finish()
	ed.change("surface", "cobble")
	var stony: bool = Edits.read(AREA).drawn[0].surface == "cobble" and ed.way_surface.selected > 0
	ed.change("surface", null)
	check("a drawn way in stone and back", stony and not ed.all.drawn[0].has("surface"))
	ed.change("remove", true)
	ed.draw_new("street")
	for q: Vector2 in [Vector2(700, 800), Vector2(740, 800)]: ed.pick(q)
	ed.finish()
	check("a street alone leads nowhere", PlaceCheck.map(ed.data, ed.all).any(func(n: Array) -> bool: return n[0] == PlaceCheck.STOP and "hänger inte ihop" in n[1]))
	ed.street_name.text = " Nygatan "
	ed._named()
	ed.change("islands", "left")
	ed.change("parking", "right")
	ed.change("kind", null)
	var st: Dictionary = Edits.read(AREA).drawn[0]
	check("a street drawn and named: %s" % st, ed.road_box.visible and not ed.draw_box.visible and st.name == "Nygatan" and st.kind == "street" and st.parking == "right" and not st.has("islands"))
	for i in 4: ed.step_back()
	ed.draw_new("parking")
	for q: Vector2 in [Vector2(700, 730), Vector2(740, 730)]: ed.pick(q)
	ed.pick(Vector2(740, 760))
	ed.finish()
	check("drawn, saved and picked", Edits.read(AREA).drawn.size() == 1 and ed.what == "drawn" and ed.sel == 0 and ed.held().size() == 3)
	var pull := func(from: Vector2, to: Vector2) -> void:  # as a finger does it
		for down in [true, false]:
			if not down:
				var m := InputEventMouseMotion.new()
				m.position = ed.base.position + to * ed.zoom
				ed._on_map(m)
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = down
			ev.position = ed.base.position + (from if down else to) * ed.zoom
			ed._on_map(ev)
	ed._zoom(8.0 / ed.zoom, Vector2.ZERO)
	pull.call(Vector2(740, 760), Vector2(750, 770))
	check("a corner dragged", ed.held()[2].distance_to(Vector2(750, 770)) < .2)
	ed.change("remove", true)
	check("and rubbed out", ed.all.drawn.is_empty() and ed.sel == -1)
	for i in 12: ed.step_back()
	check("undone to the start", Edits.LISTS.all(func(l: String) -> bool: return ed.all[l].is_empty()) and ed.undo.disabled)
	ed.free()
	DirAccess.remove_absolute(Edits.path(AREA))
	print("FAILED" if fail else "PASS")
	quit(1 if fail else 0)
