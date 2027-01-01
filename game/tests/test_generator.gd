# Headless self-check of the world generator: godot --headless --path game -s tests/test_generator.gd
# Counts pin the world built from data/moheda.json (rebuild the data with tools/build_world.py, then update them on purpose).
extends SceneTree

const CORNERS := 253  # 2027-01-01: the villa streets on NVDB's line (256 before); pins the junction pass (_junctions) on moheda.json


func _init() -> void:
	var t := Time.get_ticks_msec()
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moheda.json"))
	var G := WorldGenerator.new()
	var W: Dictionary = G.build(D)
	var ms := Time.get_ticks_msec() - t
	var tris := 0
	for m in W.meshes: tris += m.verts.size() / 3
	var inst := 0
	for g in W.inst: inst += g.xforms.size()
	print("generated in %d ms: %d meshes, %d triangles, %d instance groups, %d instances, %d lamps, %d tail lamps, %d solids, %d cars" % [
		ms, W.meshes.size(), tris, W.inst.size(), inst, W.lamps.size(), W.tails.size(), W.solids.size(), W.obstacles.size()])
	print("spawn ", W.spawn)
	var ok := true
	var laid := {}  # class -> [metres x age, metres]: the state's through roads are relaid more often than a small place's streets (_age)
	for wi in G.roads.size():
		var e: Array = G.roads[wi]
		var line := WorldGenerator.pts(e[1])
		for k in line.size() - 1:
			var sum: Array = laid.get_or_add(e[0], [0.0, 0.0])
			sum[0] += line[k].distance_to(line[k + 1]) * G._age(wi, line[k])
			sum[1] += line[k].distance_to(line[k + 1])
	ok = _check("through roads newer than the village's streets (1 = yes)", int(laid.secondary[0] / laid.secondary[1] < laid.residential[0] / laid.residential[1]), 1) and ok
	var bare := 0  # carriageway vertices (alpha under 1) outside the shader's two bands across the road (_wear)
	for c: Color in G.geo[WorldGenerator.ROAD][1]: if c.a < .999 and not (absf(c.a - .225) < .201 or absf(c.a - .725) < .201): bare += 1
	ok = _check("carriageway vertices with no place across the road", bare, 0) and ok
	var ragged := 0  # a hedge piece's two ends are alike and symmetric, so that pieces meet whichever way round they stand
	for wild in [false, true]:
		var piece := G._hedge(wild)
		for v in piece: if v.x == 0.0 and not (piece.has(Vector3(2, v.y, v.z)) and piece.has(Vector3(0, v.y, -v.z))): ragged += 1
	ok = _check("hedge pieces that do not meet the next", ragged, 0) and ok
	ok = _check("street lamps", W.lamps.size(), 589) and ok  # 2027-01-01: the villa streets on NVDB's line (586 before); 2026-12-28: houses put back in their places (585 before); 2026-12-26: country roads lit only by houses and crossings, larger roads in town lit too (664 before); 2026-12-25: bends rounded off (672 before)
	ok = _check("tail lamps (no lit car since the spawn showcase went)", W.tails.size(), 0) and ok
	ok = _check("pump lanes one drives to from the street", W.pumps.filter(func(q: Array) -> bool: return q[2].size() > 0).size(), 4) and ok  # both stations
	ok = _check("building footprints", W.solids.size(), 1815) and ok  # 2026-12-28: the filling station by the bridge had its own roof as a house in front of it (1816 before)
	ok = _check("footprints with a wall top (sky-light map)", W.solid_h.size(), 1815) and ok
	var ao: Array = WorldView._ao_image(W, G)  # each house stands in the sky-light map at its centre, the open ground beside the map's corner does not
	var aimg: Image = ao[0]
	var held := 0
	for sp: PackedVector2Array in W.solids:
		var c := Vector2.ZERO
		for q in sp: c += q / sp.size()
		var px := aimg.get_pixelv(Vector2i(((c - Vector2(ao[1].x, ao[1].y)) * Vector2(ao[1].z, ao[1].w) * Vector2(aimg.get_size())).floor()))
		var edge := INF
		for k in sp.size(): edge = minf(edge, WorldGenerator.seg_dist(c, sp[k], sp[(k + 1) % sp.size()]))
		if not WorldGenerator.in_poly(c, sp) or edge < 1.0 or (px.r > 0.0 and px.g < .995): held += 1  # an L-shaped footprint's centre can lie outside it or by an edge, which the map rounds to its 1 m texels
	ok = _check("houses held by the sky-light map", held, W.solids.size()) and ok
	ok = _check("open ground at the sky-light map's corner", int(aimg.get_pixel(0, 0).r * 100), 0) and ok
	ok = _check("obstacles (parked cars, benches, bus shelter, garden things, cabinets)", W.obstacles.size(), 560) and ok  # 2027-01-01: one parked car fewer since roads close by each other share a level; 2027-01-01: the villa streets on NVDB's line, so there is room for drives and gardens on both sides (537 before); a town's ground evened out, more garden things find level ground (523 before); 2026-12-28: the food shop is one building (525 before); 2026-12-28: houses put back in their places (529 before); 2026-12-27: no trampoline or garden things at the hembygdsgård (531 before); 2026-12-26: even roads, two parked cars fewer (533 before); other lamps beside the cabinets (534 before); 2026-12-25: no turning circles in the middle of a street; 2026-12-22 (D-013): the draws start over at every house (539 before); 2026-12-22: Lantmäteriet's missing buildings, roads put right; 2026-12-21: houses stepped back off the road, no plot slivers under .5 m; 2026-12-20 (#51): about two in five free driveways get a car (424 before); 2026-12-19: the bus shelter on the OSM platform
	# fields (Crops, Experiment): parcels on the arable land, every crop grown here, crop edges and bales built
	var F: Dictionary = W.get("fields", {})
	var seeds: PackedVector4Array = F.get("seeds", PackedVector4Array())
	var kinds := {}
	var off_field := 0
	for sd in seeds:
		kinds[int(sd.z)] = true
		if G.field_mask(sd.x, sd.y) < .9: off_field += 1
	ok = _check("field parcels (at least 20)", mini(seeds.size(), 20), 20) and ok
	ok = _check("parcel seeds off the arable land", off_field, 0) and ok
	ok = _check("crops grown (of 8 Crops.NAMES; each parcel draws its own since #49, so a rare one may be missing; at least 6)", mini(kinds.size(), 6), 6) and ok
	var edge_v := 0
	for m in W.meshes: if m.cls == WorldGenerator.CROP: edge_v += m.verts.size()
	var bales := 0
	for g in W.inst: if g.cls == WorldGenerator.CROP: bales += g.xforms.size()
	ok = _check("crop edges built", mini(edge_v, 1), 1) and ok
	ok = _check("wrapped bales on the leys (at least 20)", mini(bales, 20), 20) and ok
	print("fields: %d parcels, %d crop edge triangles, %d bales, %d ms" % [seeds.size(), edge_v / 3, bales, G.timings.get("walls, fields", -1)])
	# bridges carry the walker: mid-span the feet are on the deck, not down in the water
	var bridges: Array = G.decks.filter(_bridge)
	var sunk := 0.0
	for b in bridges:
		var m: Vector2 = (b[0][0] + b[0][b[0].size() - 1]) / 2
		sunk = maxf(sunk, b[2].call(m) - G.walk_height(m.x, m.y))
	var hung := 0  # plants whose origin is not their foot: the wind (world.gdshader) would hold everything below it still
	for g in W.inst: if g.cls == WorldGenerator.LEAF or g.cls == WorldGenerator.VEG:
		for x: Transform3D in g.xforms: hung += int(absf(x.origin.y - G.height(x.origin.x, x.origin.z)) > .01)
	ok = _check("plants not standing on their foot", hung, 0) and ok
	ok = _check("bridges", bridges.size(), 5) and ok
	ok = _check("walker below a bridge deck (cm)", roundi(sunk * 100), 0) and ok
	var step := 0.0  # the road reaching a deck's end meets it: the ground there is the abutment, at the deck's level (terrain.gd ABUT_IN)
	for b in bridges:
		for e in [b[0][0], b[0][b[0].size() - 1]]: step = maxf(step, absf(b[2].call(e) - G.height(e.x, e.y)))
	ok = _check("road ends a step off a bridge deck (cm, 5 allowed)", maxi(0, roundi(step * 100) - 5), 0) and ok
	# platforms: flat across at PLATFORM_H over the rail head, the edge clear of the train, and the walker on top
	var plat := [0, 0, 0]  # [points off the height, points under PLATFORM_EDGE from a track, points the walker is not on]
	for pl in G.platforms:
		var r: Rect2 = pl[1]
		for x in range(floori(r.position.x), ceili(r.end.x)):
			for z in range(floori(r.position.y), ceili(r.end.y)):
				var q := Vector2(x + .5, z + .5)
				if not WorldGenerator.in_poly(q, pl[0]): continue
				var rl: Array = G.terrain.near_rail(q)
				if absf(G.platform_y(q) - (rl[1] + G.RAIL_HEAD + G.PLATFORM_H)) > .01: plat[0] += 1
				if rl[0] < G.PLATFORM_EDGE - .05: plat[1] += 1
				if absf(G.walk_height(q.x, q.y) - G.platform_y(q)) > .01: plat[2] += 1
	ok = _check("platforms", G.platforms.size(), 2) and ok
	ok = _check("platform points off rail head + PLATFORM_H, inside the train's clearance, not walkable", plat[0] + plat[1] + plat[2], 0) and ok
	print("railway fences: %d m noise barrier, %d m panel fence" % [G.rail_fence_m.barrier, G.rail_fence_m.fence])
	ok = _check("railway fence metres (barrier + panel, 10 m bins)", roundi((G.rail_fence_m.barrier + G.rail_fence_m.fence) / 10), 274) and ok
	ok = _check("country-road letter boxes, and those in shared rows (2026-12-20)", G.mail_rows.reduce(func(a, n): return a + n, 0) * 100 + G.mail_rows.filter(func(n): return n > 1).size(), 25 * 100 + 4) and ok
	# collision: the ways stay walkable, and the walk does not start inside something
	var sp0 := Vector2(W.spawn.x, W.spawn.y)  # (x, z, yaw)
	print("walls: %d" % W.walls.size())
	ok = _check("spawn inside a wall (0 = no)", blocked_metres({walls = W.walls}, [[0, [[sp0.x, sp0.y], [sp0.x, sp0.y]]]]), 0) and ok
	ok = _check("metres of way centre line blocked by a wall", blocked_metres(W, D.r, .3, G), 0) and ok
	# the sun path: highest sun at midsummer and midwinter in Moheda (57.0 N): 90 - 57 +/- 23.4 degrees
	var hi := [0.0, 0.0]
	for k in 24 * 12:
		hi[0] = maxf(hi[0], Atmosphere.sun_pos(172, k / 12.0).x)
		hi[1] = maxf(hi[1], Atmosphere.sun_pos(355, k / 12.0).x)
	print("sun at noon: midsummer %.1f, midwinter %.1f degrees" % hi)
	ok = _check("midsummer noon sun (degrees)", roundi(hi[0]), 56) and ok
	ok = _check("midwinter noon sun (degrees)", roundi(hi[1]), 10) and ok
	ok = _check("midsummer sun at 13:03 summer time, due south (degrees)", roundi(Atmosphere.sun_pos(172, 13.05).y), 180) and ok
	# terrain: the ground mesh and height() must agree, or roads and objects float or sink
	var worst := 0.0  # each ground triangle's corners and centre lie on height(), coarse and refined cells alike
	for m in W.meshes:
		if m.cls != WorldGenerator.GRASS or m.verts.size() < 10000: continue  # the small one is the grass caps behind underpass walls
		for k in range(0, m.verts.size(), 3 * 37):
			var c: Vector3 = (m.verts[k] + m.verts[k + 1] + m.verts[k + 2]) / 3
			worst = maxf(worst, absf(c.y - G.height(c.x, c.z)))
			var q: Vector3 = m.verts[k].lerp(c, .01)  # a hair inside: on an underpass wall line a corner has two heights, foot and top
			worst = maxf(worst, absf(q.y - G.height(q.x, q.z)))
	ok = _check("ground mesh off height() (cm)", roundi(worst * 100), 0) and ok
	# no house in a road: no metre of a car road's centre line lies inside a footprint
	var hit := 0
	var boxes := []
	for sp in W.solids:
		var r := Rect2(sp[0], Vector2.ZERO)
		for q in sp: r = r.expand(q)
		boxes.append(r)
	for e in D.r:
		if not WorldGenerator.CARS.has(e[0]): continue
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			for k in ceili(l):
				var q := p[i].lerp(p[i + 1], (k + .5) / maxf(l, .01))
				if q.distance_to(p[0]) < 1.0 or q.distance_to(p[p.size() - 1]) < 1.0: continue  # a driveway may end on a garage's door, in its wall (Bräcke)
				for j in W.solids.size():  # bounds first: is_point_in_polygon can answer true for points far outside
					if boxes[j].has_point(q) and WorldGenerator.in_poly(q, W.solids[j]): hit += 1
	ok = _check("road centre metres inside houses", hit, 0) and ok
	# the ground must not show through a road (as grass): checked on every road triangle's centre (within 400 m of the middle until 2026-12-18, which hid Växjövägen's branch ramp).
	# Up to ~7 cm still pokes through at a few deck ends and odd ground creases; more than 8 cm is a real break
	var through := 0
	for m in W.meshes:
		if m.cls != WorldGenerator.ROAD: continue
		var v: PackedVector3Array = m.verts
		for i in range(0, v.size(), 3):
			var c: Vector3 = (v[i] + v[i + 1] + v[i + 2]) / 3
			if G.height(c.x, c.z) > c.y + .08: through += 1
	ok = _check("road triangles the ground shows through by over 8 cm", through, 0) and ok
	# street furniture, trees, bushes and posts stand beside the street, not on its carriageway, sidewalk or junction corners
	var in_way := 0
	for w in W.walls: if w[0] == w[1] and G.in_street(w[0], -.3) and not G.canopy_posts.has(w[0]) and not G.road_posts.posts.any(func(it: Array) -> bool: return Vector2(it[0], it[1]) == w[0]): in_way += 1  # in_street keeps room for a sidewalk even where none is built; delineators: test_road_lines.gd
	ok = _check("posts, props and plants standing in a street", in_way, 0) and ok
	ok = _check("rounded junction corners and turning circles", G.street_area.size(), CORNERS) and ok
	ok = _check("zebra crossings over side streets", G.zebras, 25) and ok  # 2027-01-01: the villa streets on NVDB's line (26 before); 2026-12-25: bends rounded off (25 before)
	ok = _check("turning circles at dead ends", G.turning_circles, 21) and ok  # 2027-01-01: the villa streets on NVDB's line (20 before); 22 before 2026-12-25: two lay in the middle of a street, where its points are 20 cm apart
	var signs := 0
	for k in G.traffic_signs: signs += G.traffic_signs[k].size()
	ok = _check("traffic signs (give way, speed limits where they change, zebra crossings)", signs, 91) and ok  # 2027-01-01: the villa streets on NVDB's line (93 before); 2026-12-27: the way to Växjö (92 before); 2026-12-26: a moose sign every 2.5 km, not every km (94 before); place names, a signpost and moose signs (87 before); 2026-12-25: bends rounded off (85 before)
	# where a plot's driveway crosses a sidewalk, the kerb is lowered (2 cm over the carriageway, 6 cm over the ground)
	var walk_top := {}  # metre cell -> sidewalk vertices there
	var rv: PackedVector3Array = G.geo[WorldGenerator.ROAD][0]
	var rc: PackedColorArray = G.geo[WorldGenerator.ROAD][1]
	for i in rv.size():
		if absf(rc[i].a - WorldGenerator.WALK_A) > .0005: continue
		var k := Vector2i(floori(rv[i].x), floori(rv[i].z))
		if not walk_top.has(k): walk_top[k] = []
		walk_top[k].append(rv[i])
	var crossed := 0
	var high := 0
	var done := {}
	for cell in G.drive_grid:
		for d in G.drive_grid[cell]:
			if done.has(d): continue
			done[d] = true
			var top := -1.0
			for s in 20:
				var p: Vector2 = d[0].lerp(d[1], s / 19.0 * minf(1.0, 8.0 / d[0].distance_to(d[1])))
				for q in walk_top.get(Vector2i(floori(p.x), floori(p.y)), []):
					if WorldGenerator.seg_dist(Vector2(q.x, q.z), d[0], d[1]) < .6: top = maxf(top, q.y - G.height(q.x, q.z))
			if top >= 0: crossed += 1
			if top > .1: high += 1
	# snow banks and shovelled heaps keep off the carriageways and out of the driveways, and a bank is never a tall wall
	var piled := 0
	var tall := 0.0
	var snow_n := 0
	for m in W.meshes:
		if m.cls != WorldGenerator.SNOWBANK: continue
		for i in m.verts.size():
			snow_n += 1
			tall = maxf(tall, m.cols[i].a)
			if m.cols[i].a < .15: continue
			var q := Vector2(m.verts[i].x, m.verts[i].z)
			if G._on_drive(q, -.4): piled += 1; continue
			for s in G.seg_grid.get(Vector2i(floori(q.x / WorldGenerator.CELL), floori(q.y / WorldGenerator.CELL)), []):
				if s[2] in WorldGenerator.CARS and WorldGenerator.seg_dist(q, s[0], s[1]) < G.seg_w(s) / 2 - .6: piled += 1; break
	print("snow bank triangles %d, highest %.1f m, corners out in the way %d" % [snow_n / 3, tall, piled])
	ok = _check("more than 1 in 200 snow bank corners out in the way", int(piled > snow_n / 200), 0) and ok
	ok = _check("snow heaps over 2 m", int(tall > 2.0), 0) and ok
	# trees: no crown reaches more than 10 % into a house; sight triangles at street corners free of hedges, fences, bushes and spruce
	var into := 0
	for cell in G.tree_grid:
		for tr in G.tree_grid[cell]: if G._house_dist(tr[0], tr[1]) < tr[1] * .9 - .01: into += 1
	ok = _check("tree crowns reaching into a house", into, 0) and ok
	var hidden := 0
	for w in W.walls:
		var m: Vector2 = (w[0] + w[1]) / 2
		if (w[0] != w[1] and w[2] > .07) or (w[2] > .35 and not is_equal_approx(w[2], .4)): if G._in_sight(m): hidden += 1  # .4: wheelie bins, low enough
	ok = _check("hedges, fences, bushes and spruce in a corner's sight triangle", hidden, 0) and ok
	var lamp_close := 0
	for i in G.lamp_src.size():
		for j in range(i + 1, G.lamp_src.size()):
			if Vector2(G.lamp_src[i][0], G.lamp_src[i][1]).distance_to(Vector2(G.lamp_src[j][0], G.lamp_src[j][1])) < 12: lamp_close += 1
	ok = _check("street lamps closer than 12 m", lamp_close, 0) and ok
	# underpasses: standing headroom under every track's deck (2.4 m: the eye at 1.65 and the ceiling lamp well clear)
	var low_deck := 0
	for u in G.terrain.under:
		for r in G.terrain.rails:
			var rp: PackedVector2Array = r.p
			for i in rp.size() - 1:
				var c := Geometry2D.get_closest_points_between_segments(rp[i], rp[i + 1], u.a, u.b)
				if c[0].distance_to(c[1]) > .01: continue
				var fy: float = lerpf(r.f[i], r.f[i + 1], c[0].distance_to(rp[i]) / rp[i].distance_to(rp[i + 1]))
				var dr := (rp[i + 1] - rp[i]).normalized()
				for s in range(-2, 3):
					for tt in range(-3, 4):
						var q: Vector2 = c[1] + dr * s + (u.b - u.a).normalized() * tt
						if fy - Terrain.DECK - G.walk_height(q.x, q.y) < 2.4: low_deck += 1
	ok = _check("places under a rail deck with less than 2.4 m headroom", low_deck, 0) and ok
	print("driveways across a sidewalk: %d" % crossed)
	ok = _check("driveways across a full-height kerb", high, 0) and ok
	var relief: float = Array(G.terrain.h).max()
	print("terrain relief %.1f m" % relief)
	assert(relief > 5, "terrain is flat: height data missing?")
	assert(W.meshes.size() > 5 and inst > 1000, "world looks empty")
	var lods: Array = W.inst.filter(func(g: Dictionary) -> bool: return g.has("lod"))  # the trees' far stand-ins: cheaper, and whole triangles
	ok = _check("trees and hedges with a coarse stand-in", lods.size(), 11) and ok
	var kept := {}  # world.gdshader: evergreen, half its leaves withered, bare in winter
	for g in W.inst: if g.get("holed", false): for c: Color in g.cols: kept[roundi(c.a * 100)] = kept.get(roundi(c.a * 100), 0) + 1
	ok = _check("hedges bare in winter %s: more than hold their leaves, some of each" % kept, int(kept.size() == 3 and kept.get(94, 0) > kept.get(93, 0) and kept.get(92, 0) > 0), 1) and ok
	ok = _check("stand-ins not cheaper than their tree", lods.filter(func(g: Dictionary) -> bool: return g.lod.size() >= g.verts.size() or g.lod.size() % 3 != 0).size(), 0) and ok
	var stems: Array = lods.filter(func(g: Dictionary) -> bool: return g.has("stem"))
	ok = _check("trees and bushes whose leaves carry their wood", stems.size(), 9) and ok
	ok = _check("trunks off the ground, or without a colour per corner", stems.filter(func(g: Dictionary) -> bool:
		var x: Transform3D = g.xforms[0]
		var foot := INF
		for v: Vector3 in g.stem: foot = minf(foot, (x * v).y)
		return absf(foot - G.height(x.origin.x, x.origin.z)) > .02 or g.vertex_colors.size() != g.verts.size() + g.stem.size() or g.lod_colors.size() != g.lod.size() + g.stem_lod.size()).size(), 0) and ok
	# name signs: a long name breaks onto two lines and still fits the wall; letters the font lacks are spaces, not a crash
	var S1 := StreetProps.name_sign("Oljeshejkerna Johnsson Moheda", 6.0)
	ok = _check("long sign fits a 6 m wall (cm over)", maxi(0, roundi((S1.w - 6.0) * 100)), 0) and ok
	ok = _check("long sign on two lines", roundi(S1.h / .046), 21) and ok
	ok = _check("sign with odd characters has letters", int(StreetProps.name_sign("Å-Ö & 7", 9.0).Text.size() > 0), 1) and ok
	ok = _jokkmokk() and ok
	var DV: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vrigstad.json"))
	var GV := WorldGenerator.new()
	ok = _clean("Vrigstad", DV, GV, GV.build(DV)) and ok
	ok = _clean("Moheda", D, G, W) and ok
	# Bräcke is held out: the generator was never tuned on it, so it shows what a new place gets with no hand edits (no pins, only _clean)
	var DB: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/bracke.json"))
	var GB := WorldGenerator.new()
	ok = _clean("Bräcke", DB, GB, GB.build(DB)) and ok
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


# Jokkmokk: cycleways under the trunk road and a path through the railway's high bank. Walked along each underpass with the feet carried
# from step to step, the walker meets no railing and stands under any deck with headroom; across every deck it stays on top
func _jokkmokk() -> bool:
	var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/jokkmokk.json"))
	var G := WorldGenerator.new()
	var W: Dictionary = G.build(D)
	var ok := true
	ok = _check("Jokkmokk: roads split for a deck over a tunnel", G.terrain.tunnels.filter(func(t: Array) -> bool: return t[4].size() > 0).size(), 2) and ok
	var hits := 0
	var low := 0
	for u in G.terrain.under:
		if u.s0 == u.s1: continue  # a branch ramp
		var foot := INF
		var s := 0.0
		while s < u.arc[u.arc.size() - 1]:
			var q: Vector2
			for i in u.p.size() - 1:
				if u.arc[i + 1] >= s:
					q = u.p[i].lerp(u.p[i + 1], (s - u.arc[i]) / maxf(u.arc[i + 1] - u.arc[i], .001))
					break
			foot = G.walk_height(q.x, q.y, G.height(q.x, q.y) if foot == INF else foot)
			for w in W.walls:
				if w.size() > 3 and foot < w[3] - WorldGenerator.UNDER_ROOM: continue
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[0], w[1])) < w[2] + .3: hits += 1
			for b in G.decks:
				var bp: PackedVector2Array = b[0]
				if G.seg_dist(q, bp[0], bp[bp.size() - 1]) <= b[1] and b[2].call(q) - foot > WorldGenerator.UNDER_ROOM and b[2].call(q) - .6 - foot < 2.4: low += 1
			s += .5
	ok = _check("Jokkmokk: underpass steps against a wall or railing", hits, 0) and ok
	ok = _check("Jokkmokk: underpass steps under a deck with less than 2.4 m headroom", low, 0) and ok
	var off := 0.0
	for b in G.decks:
		var bp: PackedVector2Array = b[0]
		var foot := INF
		for k in 41:
			var q := bp[0].lerp(bp[bp.size() - 1], k / 40.0)
			foot = G.walk_height(q.x, q.y, foot)
			off = maxf(off, absf(foot - b[2].call(q)))
	ok = _check("Jokkmokk: walker off a deck while crossing it (cm)", roundi(off * 100), 0) and ok
	return _clean("Jokkmokk", D, G, W) and ok


func _bridge(b: Array) -> bool: return b[1] > .3  # a landmark's steps and loading dock are decks too, in strips narrower than this (landmarks.gd _tread)


# what every place must keep, with no pins: Moheda's own checks above, run on another place's data (until 2026-12-18 only Moheda had them,
# and Jokkmokk and Vrigstad had P signs, price pylons and pump islands in the carriageway)
func _clean(place: String, D: Dictionary, G: WorldGenerator, W: Dictionary) -> bool:
	var ok := true
	var step := 0.0
	for b in G.decks.filter(_bridge):
		for e in [b[0][0], b[0][b[0].size() - 1]]: step = maxf(step, absf(b[2].call(e) - G.height(e.x, e.y)))
	ok = _check(place + ": road ends a step off a bridge deck (cm, 5 allowed)", maxi(0, roundi(step * 100) - 5), 0) and ok
	var sp0 := Vector2(W.spawn.x, W.spawn.y)
	ok = _check(place + ": spawn inside a wall (0 = no)", blocked_metres({walls = W.walls}, [[0, [[sp0.x, sp0.y], [sp0.x, sp0.y]]]]), 0) and ok
	ok = _check(place + ": metres of way centre line blocked by a wall", blocked_metres(W, D.r, .3, G), 0) and ok
	var worst := 0.0
	for m in W.meshes:
		if m.cls != WorldGenerator.GRASS or m.verts.size() < 10000: continue
		for k in range(0, m.verts.size(), 3 * 37):
			var c: Vector3 = (m.verts[k] + m.verts[k + 1] + m.verts[k + 2]) / 3
			var q: Vector3 = m.verts[k].lerp(c, .01)
			worst = maxf(worst, maxf(absf(c.y - G.height(c.x, c.z)), absf(q.y - G.height(q.x, q.z))))
	ok = _check(place + ": ground mesh off height() (cm)", roundi(worst * 100), 0) and ok
	var boxes := []
	for sp in W.solids:
		var r := Rect2(sp[0], Vector2.ZERO)
		for q in sp: r = r.expand(q)
		boxes.append(r)
	var hit := 0
	for e in D.r:
		if not WorldGenerator.CARS.has(e[0]): continue
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			for k in ceili(l):
				var q := p[i].lerp(p[i + 1], (k + .5) / maxf(l, .01))
				if q.distance_to(p[0]) < 1.0 or q.distance_to(p[p.size() - 1]) < 1.0: continue  # a driveway may end on a garage's door, in its wall (Bräcke)
				for j in W.solids.size(): if boxes[j].has_point(q) and WorldGenerator.in_poly(q, W.solids[j]): hit += 1
	ok = _check(place + ": road centre metres inside houses", hit, 0) and ok
	var through := 0
	for m in W.meshes:
		if m.cls != WorldGenerator.ROAD: continue
		var v: PackedVector3Array = m.verts
		for i in range(0, v.size(), 3):
			var c: Vector3 = (v[i] + v[i + 1] + v[i + 2]) / 3
			if G.height(c.x, c.z) > c.y + .08: through += 1
	ok = _check(place + ": road triangles the ground shows through by over 8 cm", through, 0) and ok
	var in_way := 0
	var on_square := {}  # a traffic sign may stand on a square's paving, but like all else not in a carriageway
	for k in G.traffic_signs: for it in G.traffic_signs[k]: on_square[Vector2(it[0], it[1])] = true
	for w in W.walls: if w[0] == w[1] and G.in_street(w[0], -.3, true, true, not on_square.has(w[0])) and not G.canopy_posts.has(w[0]) and not G.road_posts.posts.any(func(it: Array) -> bool: return Vector2(it[0], it[1]) == w[0]): in_way += 1  # in_street keeps room for a sidewalk even where none is built; delineators: test_road_lines.gd
	ok = _check(place + ": posts, props and plants standing in a street", in_way, 0) and ok
	var into := 0
	for cell in G.tree_grid:
		for tr in G.tree_grid[cell]: if G._house_dist(tr[0], tr[1]) < tr[1] * .9 - .01: into += 1
	ok = _check(place + ": tree crowns reaching into a house", into, 0) and ok
	var lamp_close := 0
	for i in G.lamp_src.size():
		for j in range(i + 1, G.lamp_src.size()):
			if Vector2(G.lamp_src[i][0], G.lamp_src[i][1]).distance_to(Vector2(G.lamp_src[j][0], G.lamp_src[j][1])) < 12: lamp_close += 1
	ok = _check(place + ": street lamps closer than 12 m", lamp_close, 0) and ok
	var lawn := 0
	for t in G.cars:
		for it in G.cars[t]:
			var q := Vector2(it[0], it[1])
			if not G._on_drive(q, 0) and G.ground_kind(q.x, q.y) != "road" and not G.park_polys.any(func(pp): return WorldGenerator.in_poly(q, pp)): lawn += 1
	ok = _check(place + ": parked cars off the paving (on a lawn)", lawn, 0) and ok
	var loose := 0  # a driveway must start on the car road it leads to, not on a straight line run on past the road's end (#51, 2026-12-20)
	var steep := 0  # a car on a driveway stands level enough: 12 % along, 8 % across (with a margin for the height samples)
	for d in G.drive_list:
		var best := INF
		for c in G._cells(Rect2(d[0], Vector2.ZERO).grow(8)):
			for sg in G.seg_grid.get(c, []):
				if WorldGenerator.CARS.has(sg[2]): best = minf(best, WorldGenerator.seg_dist(d[0], sg[0], sg[1]) - G.seg_w(sg) / 2)
		if best > 0.0: loose += 1
	for t in G.cars:
		for it in G.cars[t]:
			var q := Vector2(it[0], it[1])
			if not G._on_drive(q, 0): continue
			var f := Vector2(sin(it[2]), cos(it[2]))
			var r := f.orthogonal()
			if absf(G.height(q.x + f.x * 1.3, q.y + f.y * 1.3) - G.height(q.x - f.x * 1.3, q.y - f.y * 1.3)) > 2.6 * .125 or absf(G.height(q.x + r.x * .8, q.y + r.y * .8) - G.height(q.x - r.x * .8, q.y - r.y * .8)) > 1.6 * .085: steep += 1
	ok = _check(place + ": driveways that do not start on a car road", loose, 0) and ok
	ok = _check(place + ": cars on a driveway too steep to park on", steep, 0) and ok
	var pierced := 0  # a fence, hedge, tree, bush or sign through a parked car's body
	for t in G.cars:
		for it in G.cars[t]:
			var c := Vector2(it[0], it[1])
			var f := Vector2(sin(it[2]), cos(it[2]))
			var sd := Vector2(f.y, -f.x)
			var box := PackedVector2Array([c + f * 2.2 + sd * .9, c + f * 2.2 - sd * .9, c - f * 2.2 - sd * .9, c - f * 2.2 + sd * .9])
			for w in W.walls:
				if w.size() > 3 or (w[0].distance_to(c) > 12 and w[1].distance_to(c) > 12): continue
				var stab: bool = w[0] == w[1] and WorldGenerator.in_poly(w[0], box)
				for k in 4: stab = stab or Geometry2D.segment_intersects_segment(box[k], box[(k + 1) % 4], w[0], w[1]) != null
				if stab:
					pierced += 1
					break
	ok = _check(place + ": parked cars with a fence, plant or sign through them", pierced, 0) and ok
	var across := 0  # drawn, but _clear_ways took its wall off a way: you would walk through it (bridge railings, .06, open where a way joins)
	for r in G.cleared: if not is_equal_approx(r, .06): across += G.cleared[r].size()
	ok = _check(place + ": fences, plants and posts drawn on a way", across, 0) and ok
	ok = _check(place + ": plot fences and hedges that cross, or stand alone", _fence_faults(G), 0) and ok
	ok = _check("long grass in a street or before a door", G.weeds.filter(func(w: Array) -> bool: return G.in_street(Vector2(w[0], w[1]), 0.0) or G._door_front(Vector2(w[0], w[1]), 0.0)).size(), 0) and ok
	var wgrid := {}  # every wall, fence, hedge, post and plant the finished place has, on a 4 m grid
	for w in W.walls:
		var r := Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2])
		for cx in range(floori(r.position.x / 4), floori(r.end.x / 4) + 1):
			for cz in range(floori(r.position.y / 4), floori(r.end.y / 4) + 1):
				if not wgrid.has(Vector2i(cx, cz)): wgrid[Vector2i(cx, cz)] = []
				wgrid[Vector2i(cx, cz)].append(w)
	var shut := 0  # #70: a door sits on its building's own wall and opens onto ground one can reach (rule 1.9): not into a wall, fence, hedge, post, plant or building, not onto a carriageway
	var kinds := {}
	for d in G.doors:
		kinds[d[5]] = kinds.get(d[5], 0) + 1
		var sp: PackedVector2Array = W.solids[d[0]]
		var on := INF
		for k in sp.size(): on = minf(on, WorldGenerator.seg_dist(d[1], sp[k], sp[(k + 1) % sp.size()]))
		var bad: bool = on > .05 or WorldGenerator.in_poly(d[1] + d[2] * .3, sp) or not WorldGenerator.in_poly(d[1] - d[2] * .3, sp)
		var t: Vector2 = d[2].orthogonal()
		for i in 9:
			for j in 3:
				var q: Vector2 = d[1] + d[2] * lerpf(.4, d[3], i / 8.0) + t * d[4] * (j - 1)
				bad = bad or G.near_building(q.x, q.y, .2) or G._car_road(q, 0.0)
				for w in wgrid.get(Vector2i(floori(q.x / 4), floori(q.y / 4)), []): bad = bad or WorldGenerator.seg_dist(q, w[0], w[1]) < w[2]
		if bad: shut += 1
	print("     ", place, " doors (#70): ", kinds, " on ", G.facades.size(), " halls, shops and large blocks")
	ok = _check(place + ": doors off their wall, or opening into a wall, fence, plant, building or carriageway", shut, 0) and ok
	var deep := 0.0  # an underpass dips 3-4 m under its deck; deeper is a cut that ran away (Bräcke, before: 7-10 m trenches across the town)
	for u in G.terrain.under: deep = maxf(deep, G.terrain.h0(u.p[0].x, u.p[0].y) - u.level)
	ok = _check(place + ": underpass cut deeper than 5 m (cm over)", maxi(0, roundi((deep - 5.0) * 100)), 0) and ok
	ok = _check(place + ": OSM stop and give-way nodes with no junction near", G.ctl_unplaced, 0) and ok
	var placed := 0
	for k in G.traffic_signs: placed += G.traffic_signs[k].size()
	var missed := 0
	for k in G.signs_missed: missed += G.signs_missed[k]
	print("     ", place, " traffic signs: ", G.traffic_signs.keys().map(func(k): return "%s %d" % [k, G.traffic_signs[k].size()]), " missed ", G.signs_missed)
	ok = _check(place + ": traffic signs the rules ask for with nowhere to stand, over 5 %", maxi(0, missed - placed / 20), 0) and ok
	return ok


func _check(what: String, got: int, want: int) -> bool:
	print(("ok   " if got == want else "DIFF ") + what + ": " + str(got) + (" (want %d)" % want if got != want else ""))
	return got == want


# metres of way centre line (every way in the data, roads and paths) where the walker would stand inside a wall
static func blocked_metres(W: Dictionary, R: Array, body := .3, G: WorldGenerator = null) -> int:  # with G, a railing over the ground there (a deck over an underpass) is passed under
	var grid := {}
	for w in W.walls:
		var r := Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2] + body)
		for cx in range(floori(r.position.x / 4), floori(r.end.x / 4) + 1):
			for cz in range(floori(r.position.y / 4), floori(r.end.y / 4) + 1):
				var c := Vector2i(cx, cz)
				if not grid.has(c): grid[c] = []
				grid[c].append(w)
	var n := 0
	for e in R:
		for i in e[1].size() - 1:
			var a := Vector2(e[1][i][0], e[1][i][1])
			var b := Vector2(e[1][i + 1][0], e[1][i + 1][1])
			for k in ceili(a.distance_to(b)) + 1:
				var q := a.lerp(b, minf(1.0, k / maxf(a.distance_to(b), .01)))  # not past the segment end: at a bend that lies beside the way
				for w in grid.get(Vector2i(floori(q.x / 4), floori(q.y / 4)), []):
					if G != null and w.size() > 3 and G.height(q.x, q.y) < w[3] - WorldGenerator.UNDER_ROOM: continue
					if q.distance_to(Geometry2D.get_closest_point_to_segment(q, w[0], w[1])) < w[2] + body:
						n += 1
						break
	return n


# plot fences: two of them never cross, and every section meets another (within the metre in which _drawn_along takes two lines for one)
func _fence_faults(G: WorldGenerator) -> int:
	var grid := {}
	for f in G.plot_fence: for c in G._cells(Rect2(f[0], Vector2.ZERO).expand(f[1]).grow(1)): grid.get_or_add(c, []).append(f)
	var bad := 0
	for f in G.plot_fence:
		var joined := false
		var across := false
		for c in G._cells(Rect2(f[0], Vector2.ZERO).expand(f[1])):
			for o in grid.get(c, []):
				if is_same(o, f): continue
				for q in f.slice(0, 2): joined = joined or WorldGenerator.seg_dist(q, o[0], o[1]) < 1.0
				var hit = Geometry2D.segment_intersects_segment(f[0], f[1], o[0], o[1])
				if hit == null or absf((f[1] - f[0]).normalized().cross((o[1] - o[0]).normalized())) < .05: continue  # end to end on one line
				across = across or [f[0], f[1], o[0], o[1]].all(func(q: Vector2) -> bool: return q.distance_to(hit) > .3)
		if across or not joined: bad += 1
	return bad
