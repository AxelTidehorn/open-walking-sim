extends SceneTree
# A sweep for visual glitches in a generated place, from the generator's own data (no renderer): straight-down rays every S metres
# through every near-horizontal surface it built, and every instance against what it stands on. It looks for kinds of glitch, not
# known bugs, so a new place is checked for what nobody has seen yet:
#   zfight   two surfaces that can be seen within 3 mm of each other (different classes or colours): they flicker
#   poke     the ground 2-20 cm over the surface meant to be on top there (a road, paving, a deck): grass through it
#   hole     no ground under a 1 m cell, outside houses; double: two layers of the ground mesh (the largest grass mesh) over one cell
#   float    a thing standing on the ground (its mesh starts at its origin) with a corner of its base 20 cm over all under it
#   sunk     such a thing, over 0.5 m tall, with a corner of its base 40 cm under the ground (a car half in a slope)
# Each finding is gathered into 10 m cells; a cell counts when the glitch covers at least MIN_AREA there (thin crossings of a
# ribbon into the ground are not a glitch). Prints counts and the worst cells; --out=path writes them as JSON (x, z per finding, for
# review shots: main.gd --shot=out.png --at=x,z,heading --pitch=-35 --rise=4). Exits 1 when a count is over its pin (PINS), so a new kind of glitch in a known place fails.
#   godot --headless --path game --script res://tests/sweep.gd [-- moheda vrigstad ...] [--out=user://sweep.json]

const S := .5  # sample spacing of the rays, metres
const OX := .37  # the rays stand off the grid by these shares of a step: the ground's cell corners and diagonals lie on whole metres,
const OZ := .71  # and a ray on a triangle's edge is in neither triangle (only insides count, so a shared edge is not two layers)
const FIGHT := .003  # nearer than this, two surfaces flicker even far off (cam.near .3, 24-bit depth in Compatibility: ~2 mm at 100 m)
const SINKS := [WorldGenerator.WATER, WorldGenerator.LEAF]  # meant to go under the ground at their edges: water under its banks, the fjäll's scrub carpet
const CELL := 10.0  # findings gathered per cell
const MIN_AREA := 1.0  # m² of a glitch in a cell before it counts
const SKIP := [WorldGenerator.WIN, WorldGenerator.INTERIOR, WorldGenerator.SHOPGLASS, WorldGenerator.CARGLASS, WorldGenerator.SNOWBANK, WorldGenerator.TAIL]
# windows and rooms are seen through glass; snowbanks are sunk by the shader until there is snow
# place -> {kind: most 10 m cells allowed}; a kind left out must be 0. Measured 2026-12-19 after the first fixes; what is left is mostly
# small: water/water and water/ground lines where a stream meets a river or a lake's shore, bushes and reeds over a stream's edge,
# fences and hedges stepping down slopes, the railway's ballast edges. Lower a pin when a fix brings its count down
const PINS := {
	"moheda": {zfight = 325, poke = 19, float = 322, sunk = 49},
	"vrigstad": {zfight = 123, float = 353, sunk = 40},
	"jokkmokk": {zfight = 137, poke = 29, float = 466, sunk = 32},
	"bracke": {zfight = 87, poke = 26, float = 643, sunk = 93},
	"salka": {zfight = 65, float = 7},  # 2026-12-22 44 -> 65: the trail's turf edge against the scrub, the wider river, and waterways that meet at one level (the same water twice, seen clean in stills); 2026-12-19 the shore ramp (terrain.gd SHORE_K): the moss carpet meets the water at a shallower angle, so a
	"salka_0_-1": {zfight = 17, float = 21},  # wider 3 mm band along the shore (~2 cm); the herd moved with the dry ground (_wet), a hoof up on a slope
}

var out_rows := []


func _initialize() -> void:
	var places := []
	var out_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_path = a.substr(6)
		else: places.append(a)
	if places.is_empty(): places = ["moheda", "vrigstad", "jokkmokk", "bracke", "salka", "salka_0_-1"]
	var bad := 0
	for place: String in places:
		var D: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % place))
		var G: WorldGenerator = FjallGenerator.new() if place.begins_with("salka") else WorldGenerator.new()
		var W: Dictionary = G.build(D)
		var t := Time.get_ticks_msec()
		var found := sweep(G, W)
		var pins: Dictionary = PINS.get(place, {})
		var line := []
		for kind in found:
			var n: int = found[kind].size()
			line.append("%s %d" % [kind, n])
			if n > int(pins.get(kind, 0)): bad += 1
			found[kind].sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.area > b.area)
			for f in found[kind].slice(0, 6): print("     %-7s %-11s at %7.1f %7.1f (y %5.1f)  %5.1f m², worst %.2f  %s" % [kind, place, f.x, f.z, f.y, f.area, f.worst, f.what])
			for f in found[kind]: out_rows.append({place = place, kind = kind, x = f.x, y = f.y, z = f.z, area = f.area, worst = f.worst, what = f.what})
		print("%s %s: %s  (%d ms)" % ["ok  " if line.all(func(s: String) -> bool: return s.ends_with(" 0")) else "SEEN", place, ", ".join(line), Time.get_ticks_msec() - t])
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out_rows, " "))
	print("PASS" if bad == 0 else "FAIL: %d counts over their pins" % bad)
	quit(1 if bad else 0)


static func _differ(a: int, b: int) -> bool:  # another class, or a colour more than 4 % off in a channel: the flicker shows
	if a >> 24 != b >> 24: return true
	for sh in [16, 8, 0]: if absi((a >> sh & 255) - (b >> sh & 255)) > 10: return true
	return false


static func _key(ix: int, iz: int) -> int:
	return (ix + 32768) * 65536 + (iz + 32768)


func sweep(G: WorldGenerator, W: Dictionary) -> Dictionary:
	var found := {zfight = [], poke = [], hole = [], double = [], float = [], sunk = []}
	var cells := {}  # kind -> cell -> [area m², what -> m²]
	for k in found: cells[k] = {}
	var map := Rect2(G.terrain.x0, G.terrain.x0, (G.terrain.n - 1) * G.terrain.step, (G.terrain.n - 1) * G.terrain.step).grow(-10)  # past the ground's edge nothing is meant to be seen
	var add := func(kind: String, x: float, z: float, area: float, what: String, worst := 0.0, y := 0.0) -> void:  # worst: how bad it is there (cm, m)
		if not map.has_point(Vector2(x, z)): return
		var c := Vector2i(floori(x / CELL), floori(z / CELL))
		var cc: Dictionary = cells[kind]
		if not cc.has(c): cc[c] = [0.0, {}, -INF, Vector3.ZERO]
		cc[c][0] += area
		cc[c][1][what] = cc[c][1].get(what, 0.0) + area
		if worst > cc[c][2]:
			cc[c][2] = worst
			cc[c][3] = Vector3(x, y, z)
	# every near-horizontal surface but the ground, sampled every S m: E sorts the samples by cell, H and C hold height and class
	var E := PackedInt64Array()
	var H := PackedFloat32Array()
	var C := PackedInt32Array()  # class << 24 | the colour's r8 g8 b8
	var T := G.terrain
	var lo := Vector2(T.x0, T.x0)
	var hi := lo + Vector2.ONE * (T.n - 1) * T.step
	var gn := ceili((hi.x - lo.x) / 1.0)
	var cover := PackedByteArray()  # ground layers over each 1 m cell
	cover.resize(gn * gn)
	var other := PackedByteArray()  # 1: some other surface over the cell (paving drawn where the ground is cut away)
	other.resize(gn * gn)
	var the_ground: Dictionary = {}  # the ground is the largest grass mesh; others (the fjäll's trail, grass steps) are surfaces on it
	for m in W.meshes: if m.cls == WorldGenerator.GRASS and not m.get("ring", false) and m.verts.size() > the_ground.get("verts", []).size(): the_ground = m
	for m in W.meshes:
		if m.cls in SKIP or m.get("ring", false): continue
		var ground := is_same(m, the_ground)
		var v: PackedVector3Array = m.verts
		var cl: PackedColorArray = m.cols
		var step := 1.0 if ground else S
		for i in range(0, v.size(), 3):
			var a := v[i]
			var b := v[i + 1]
			var c := v[i + 2]
			var a2 := (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
			if absf(a2) < 1e-6: continue
			if not ground and absf(a2) / (b - a).cross(c - a).length() < .5: continue  # steeper than 60°: a wall, a kerb's face (the ground counts however steep)
			var has_col := not ground and cl.size() > i
			for iz in range(ceili(minf(a.z, minf(b.z, c.z)) / step - OZ), floori(maxf(a.z, maxf(b.z, c.z)) / step - OZ) + 1):
				var pz := (iz + OZ) * step
				for ix in range(ceili(minf(a.x, minf(b.x, c.x)) / step - OX), floori(maxf(a.x, maxf(b.x, c.x)) / step - OX) + 1):
					var px := (ix + OX) * step
					var w1 := ((px - a.x) * (c.z - a.z) - (c.x - a.x) * (pz - a.z)) / a2
					var w2 := ((b.x - a.x) * (pz - a.z) - (px - a.x) * (b.z - a.z)) / a2
					if w1 <= 1e-5 or w2 <= 1e-5 or w1 + w2 >= 1 - 1e-5: continue  # inside only: a shared edge is not two layers
					if ground:
						var gi := floori(px - lo.x) + floori(pz - lo.y) * gn
						if gi >= 0 and gi < cover.size(): cover[gi] = mini(cover[gi] + 1, 9)
						continue
					var oi := floori(px - lo.x) + floori(pz - lo.y) * gn
					if oi >= 0 and oi < other.size(): other[oi] = 1
					var col := cl[i] * (1 - w1 - w2) + cl[i + 1] * w1 + cl[i + 2] * w2 if has_col else Color.BLACK  # as drawn: shades vary across a triangle
					if m.cls == WorldGenerator.ROAD and col.a < .95: col = WorldGenerator._asphalt(col.r)  # a carriageway carries its age, not a colour (_wear)
					var q: int = m.cls << 24 | int(col.r8) << 16 | int(col.g8) << 8 | int(col.b8)
					E.append((_key(ix, iz) << 23) | H.size())
					H.append(a.y + w1 * (b.y - a.y) + w2 * (c.y - a.y))
					C.append(q)
	assert(H.size() < 1 << 23, "too many samples for the sort key")
	E.sort()
	var A := S * S
	var names := {}
	for k in ["WIN", "ROAD", "WATER", "SOLID", "VEG", "WOOD", "BRICK", "PLASTER", "ROOF", "GRASS", "GRAVEL", "LEAF", "MESH", "SNOWBANK"]: names[G.get(k)] = k.to_lower()
	var cname := func(q: int) -> String: return names.get(q >> 24, str(q >> 24))
	var i := 0
	while i < E.size():
		var key := E[i] >> 23
		var j := i
		while j < E.size() and E[j] >> 23 == key: j += 1
		var ix := key / 65536 - 32768
		var iz := key % 65536 - 32768
		var px := (ix + OX) * S
		var pz := (iz + OZ) * S
		var g := G.height(px, pz)
		var gi := floori(px - lo.x) + floori(pz - lo.y) * gn
		if gi < 0 or gi >= cover.size() or cover[gi] == 0: g = -INF  # no ground drawn here (cut away under paving, a deck, a house)
		var top := g
		for u in range(i, j): top = maxf(top, H[E[u] & 0x7FFFFF])
		for u in range(i, j):  # only what can be seen counts: a surface under the ground is hidden, however it overlaps
			var hu := H[E[u] & 0x7FFFFF]
			var qu := C[E[u] & 0x7FFFFF]
			var sinks: bool = (qu >> 24) in SINKS or (qu >> 24 == WorldGenerator.GRASS and G is FjallGenerator and G.near_road(px, pz, 4.0))  # a trail's turf edge slopes into the ground, in its colour (_turf_edges)
			if hu < g - .01:
				if g - hu > .02 and g - hu < .2 and top <= g + .005 and not sinks: add.call("poke", px, pz, A, cname.call(qu), g - hu, g)  # the top surface, just under the ground: grass through it (SINKS go under on purpose)
				continue
			var lid := false  # a surface 1-30 cm over it hides it: a road that dips under the one it meets
			for w in range(i, j): lid = lid or (H[E[w] & 0x7FFFFF] > hu + .01 and H[E[w] & 0x7FFFFF] < hu + .3)
			if lid: continue
			var housed := hu < top - .5 and G.near_building(px, pz, 0.0)  # under a house's floor: walled in
			if absf(hu - g) < FIGHT and not housed and not sinks: add.call("zfight", px, pz, A, cname.call(qu) + "/ground", FIGHT - absf(hu - g), hu)
			for w in range(u + 1, j):
				var qw := C[E[w] & 0x7FFFFF]
				var hw := H[E[w] & 0x7FFFFF]
				if _differ(qu, qw) and hw >= g - .01 and absf(hu - hw) < FIGHT and not housed: add.call("zfight", px, pz, A, cname.call(mini(qu, qw)) + "/" + cname.call(maxi(qu, qw)), FIGHT - absf(hu - hw), hu)
		i = j
	# ground: holes and double layers, on 1 m cells inside the measured grid, not under houses (a plinth or floor is drawn there)
	var margin := 40.0
	for gz in gn:
		for gx in gn:
			var n: int = cover[gx + gz * gn]
			if n == 1: continue
			var x := lo.x + gx + .5
			var z := lo.y + gz + .5
			if x < lo.x + margin or x > hi.x - margin or z < lo.y + margin or z > hi.y - margin: continue
			if n == 0:
				if other[gx + gz * gn] or G.near_building(x, z, 0.0): continue
				add.call("hole", x, z, 1.0, "nothing", 0.0, G.height(x, z))
			else: add.call("double", x, z, 1.0, "%d layers" % n, n, G.height(x, z))
	# instances: the lowest point against the highest thing under its footprint (ground or a surface no higher than the point)
	var support := func(x: float, z: float, below: float) -> float:
		var best := G.height(x, z)
		var k0 := _key(roundi(x / S - OX), roundi(z / S - OZ)) << 23
		var e := E.bsearch(k0)
		while e < E.size() and E[e] >> 23 == k0 >> 23:
			var h := H[E[e] & 0x7FFFFF]
			if h <= below + .05: best = maxf(best, h)
			e += 1
		return best
	for grp in W.inst:
		var vs: PackedVector3Array = grp.get("stem", grp.verts)  # a tree stands on its trunk
		if vs.is_empty() or grp.cls in SKIP: continue
		var bmin := vs[0]
		var bmax := vs[0]
		for p in vs:
			bmin = bmin.min(p)
			bmax = bmax.max(p)
		if absf(bmin.y) > .05 and not grp.has("stem"): continue  # a part held up by another (a crown on its trunk, a sign on its post, a stone on a stone): not standing on the ground
		var tall := bmax.y - bmin.y
		var what: String = "%s (%s)" % [grp.get("src", "?"), cname.call(grp.cls << 24)]
		for xf: Transform3D in grp.xforms:
			if xf.origin.y + (xf.basis * bmin).y - G.height(xf.origin.x, xf.origin.z) > .05: continue  # raised on purpose (a spruce's tiers over its trunk)
			var hang := -INF  # the most any corner of the base hangs over what is under it
			var dug := INF  # the most a corner is under the ground (negative)
			for cx in [bmin.x, bmax.x]:
				for cz in [bmin.z, bmax.z]:
					var p := xf * Vector3(cx, bmin.y, cz)
					hang = maxf(hang, p.y - support.call(p.x, p.z, p.y))
					dug = minf(dug, p.y - G.height(p.x, p.z))
			if hang > .2: add.call("float", xf.origin.x, xf.origin.z, MIN_AREA, what, hang, xf.origin.y)
			elif dug < -.4 and tall * xf.basis.get_scale().y > .5: add.call("sunk", xf.origin.x, xf.origin.z, MIN_AREA, what, -dug, xf.origin.y)
	for kind in cells:
		var tot := {}
		for c: Vector2i in cells[kind]:
			for w2: String in cells[kind][c][1]: tot[w2] = tot.get(w2, 0.0) + cells[kind][c][1][w2]
		if not tot.is_empty(): print("   ", kind, " by what (m²): ", tot)
		for c: Vector2i in cells[kind]:
			var cc: Array = cells[kind][c]
			if cc[0] < MIN_AREA: continue
			var whats: Dictionary = cc[1]
			var top_what: String = whats.keys().reduce(func(a: String, b: String) -> String: return a if whats[a] >= whats[b] else b)
			var at: Vector3 = cc[3]
			found[kind].append({x = at.x, y = at.y, z = at.z, area = cc[0], worst = cc[2], what = top_what})
	return found
