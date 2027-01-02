# Terrain: the measured height grid, shaped where the map asks for it. Water sits below its banks; the railway runs on
# its own smooth bank, a little raised where a road dips under it (OSM tunnels here are underpasses). Shaped cells are split
# F x F so the shapes read. Plain data, no rendering; the generator builds meshes from it.
class_name Terrain
extends RefCounted

var F := 4  # a shaped cell is split F x F; _init sets it from the grid step, the fjäll tile overrides it before shape()
const BANK := 4.0  # from the water's edge to undisturbed ground
const WATER_DROP := .05  # water surface below the ground along the river's line (and a lake's below its lowest shore): half a metre
# down between 1:2 banks hid most streams behind their near bank from 20 m and more (2026-12-13)
const DATA_DROP := .5  # tools/build_world.py's WATER_DROP: the data's levels stand this far under the ground; raised to WATER_DROP here
const MAX_CUT := 1.0  # the water level may undercut the measured ground by at most this (the ~30 m model is noisy)
const RIVER_HW := 5.5  # half width of the drawn river and stream (generator.gd draws them this wide; 3.8 and 1.3 until 2026-12-18 read as thin ditches)
const STREAM_HW := 2.0
const SOUND_CELL := 128.0
const SOUND_REACH := 40.0  # running water is heard this many of its half widths from its edge (water_sound)
const TUCK := .9  # the water's mesh reaches this far past its edge, under the bank (generator.gd): the ground draws the shore line
const BED := .5  # the bed's depth below the surface 2.5 m in from the edge; it rises to just under the waterline at the edge
const SHORE_K := .15  # the ground's rise per metre through the waterline (shaped)
const BANK_RISE := .5  # the bank climbs from the waterline at about this per metre (its steepness wanders 30 % either way)
const RAIL_HALF := 2.6  # flat formation each side of the track centre
const RAIL_REACH := 22.0  # embankment and cutting slopes end within this of the track centre
const RAIL_LIFT := 1.2  # railway formation above the measured ground at an underpass: a low bank; the road dips the rest
const GRADE := .015  # railway gradient up to an underpass
const DECK := .9  # rail bridge depth under the formation
const DECK_HALF := 3.5  # the flat bottom of an underpass reaches this far past the outermost track (the deck is ~3 m each side)
const WALK_VERGE := .75  # a foot or cycle underpass is its way and this much each side (until 2026-12-18 a road's, so the path ran askew over a grass floor)
const ROAD_VERGE := 3.0  # and a road its sidewalks: with 2.6 m their outer edge stuck out over the wall in the bend by Växjövägen
const CLEAR := {"road": 3.8, "walk": 2.6}  # headroom under the deck; cycle and foot paths need less
const RAMP := {"road": .045, "walk": .1}  # gradient of the road dipping into an underpass
const BANK_SLOPE := 1.5  # grass banks of the cutting, 1:1.5
const WALL_MIN := 1.0  # where the cutting is deeper than this, concrete walls hold it at the road's verge; shallower, grass banks
const SIDE := 10.0  # how far beyond hw a bank can reach
# Roads that get their own level, the biggest first: a smaller one comes in at the bigger one's. And how long a wave in the ground such a road still half
# follows, in metres: what is shorter is filled out or cut away, for the road decides and the ground gives way (D-037)
const ROAD_CLASSES := {trunk = 250.0, primary = 250.0, secondary = 250.0, tertiary = 160.0, unclassified = 120.0, residential = 80.0, living_street = 80.0, service = 40.0, cycleway = 40.0, footway = 30.0, path = 30.0}
static func graded(e: Array) -> bool:  # gets a level of its own: all but the trails, which go up and down with the ground
	return e[0] in ROAD_CLASSES and (e[0] != "path" or (e.size() > 2 and e[2] not in ["", "unpaved"]))
const WALKS := ["cycleway", "footway", "path"]
const ROAD_BLUR := 4.0  # its ground is averaged over this radius, about its own width
const GCELL := 24.0  # lookup cells for water and rail segments
const SHORE := 6.0  # cells a water area's shore is looked up in, a whole share of GCELL
const NEAR := 8.0  # and for ways and ditches, which reach a few metres

var x0: float
var step: float
var n: int
var h: PackedFloat32Array  # measured heights
var split := {}  # fine cells an underpass wall line may cross: their triangles are cut along it (split_tri)
var split_pieces := {}  # [cell, triangle] -> its pieces, for height(): cutting one takes 0.1 ms, and the roads through an underpass ask thousands of times
var fine := {}  # Vector2i cell -> PackedFloat32Array((F+1)^2) shaped heights
var ditched := {}  # the shaped cells a ditch runs through: their grid is twice as fine, 2F x 2F (a ditch is hardly wider than a plain fine cell)
var water := {}  # Vector2i lookup cell -> Array of [a, b, half_width, surface_a, surface_b, and for a river or stream whether a bridge may narrow it]
var org := Vector2.ZERO  # the tile's centre in the world: noise that shapes the water is asked at world positions, so tiles agree
var edge := 0.0  # the tile's half width: water does not bend near it, so neighbouring tiles' clipped copies of a stream meet (meander)
var joints := {}  # Vector2 -> true: the nodes where a waterway starts or ends, as in the data
var sound_cells := {}  # cell -> [a, b, half width] of each stretch of running water audible there
var water_lines := []  # [points, half width, levels] of each river and stream, as bent by meander()
var isles := []  # the same for the islands in the lakes (tools/lake_islands.py)
var wpolys := []  # [polygon, bounds, lookup cell -> 1 inside / 2 the shore crosses it (absent: outside)] water areas
var rail_segs := {}  # Vector2i lookup cell -> Array of [a, b, formation_a, formation_b]
var tunnels := []  # [line, kind, half width, direction]: OSM tunnel ways, before they become underpasses
var under := []  # {p, arc, hw, level, sc, ramp, rect, a, b}: an underpass road along its own line (ramps follow the roads leading in), the gap
# through the bank half-width hw, its level under the deck at arc length sc; a-b is the straight crossing line for the deck
const BRIDGE_OPEN := 7.0
var bridge_lines := []  # the line of each OSM bridge
var bridge_spans := []  # [end, end, the widest water half width that passes between its abutments (wobble included)]
var bridge_mid := {}  # where bridges for walking meet out over the water: Vector2 -> the decks' level there (_meeting_bridges, _mid_levels)
var bridge_ends := {}  # Vector2i lookup cell -> Array of [end, direction away from the bridge, level, half width, level at the far end, abut()]: where a road meets a bridge (_bridges)
var road_segs := {}  # Vector2i lookup cell -> Array of [a, b, level_a, level_b, half width incl. verge]
var ditch_segs := {}  # Vector2i lookup cell -> Array of [a, b, half width incl. verge, whether a ditch follows it]: every way, and the edges of car parks and yards (_ditches)
var field_lines := []  # [a, b, where the tractor crosses] of each ditch between two parcels of a field: set by the generator before shape() (generator.gd _parcels)
var field_segs := {}  # Vector2i lookup cell -> those
var house_pts := {}  # Vector2i lookup cell -> corners of houses: no open ditch near one
var rails := []  # {p: PackedVector2Array every ~4 m, f: PackedFloat32Array formation height}


func _init(H: Dictionary) -> void:
	x0 = float(H.x0)
	step = float(H.step)
	n = int(H.n)
	F = maxi(1, roundi(step / 2.5))  # shaped cells come out about 2.5 m
	for v in H.dm: h.append(v / 10.0)


# measured height, on the coarse ground triangles
func h0(x: float, z: float) -> float:
	var gx := clampf((x - x0) / step, 0, n - 1.001)
	var gz := clampf((z - x0) / step, 0, n - 1.001)
	var i := int(gx)
	var j := int(gz)
	var k := j * n + i
	return _tri(h[k], h[k + 1], h[k + n], h[k + n + 1], gx - i, gz - j)


static func _tri(c00: float, c10: float, c01: float, c11: float, fx: float, fz: float) -> float:  # the diagonal runs from (0,0) to (1,1)
	if fx >= fz: return c00 + fx * (c10 - c00) + fz * (c11 - c10)
	return c00 + fz * (c01 - c00) + fx * (c11 - c01)


# the ground as built: shaped cells on their fine grid, the rest on the coarse grid
func height(x: float, z: float) -> float:
	var gx := clampf((x - x0) / step, 0, n - 1.001)
	var gz := clampf((z - x0) / step, 0, n - 1.001)
	var i := int(gx)
	var j := int(gz)
	var c := Vector2i(i, j)
	var cell: Variant = fine.get(c)
	if cell == null:
		var k := j * n + i
		var fx := gx - i
		var fz := gz - j
		var c00 := h[k]  # _tri, written out: this is asked millions of times
		if fx >= fz: return c00 + fx * (h[k + 1] - c00) + fz * (h[k + n + 1] - h[k + 1])
		return c00 + fz * (h[k + n] - c00) + fx * (h[k + n + 1] - h[k + n])
	var f: PackedFloat32Array = cell
	var F := self.F
	if f.size() != (F + 1) * (F + 1): F *= 2  # a ditched cell
	var sx := minf((gx - i) * F, F - .001)
	var sz := minf((gz - j) * F, F - .001)
	var a := int(sx)
	var b := int(sz)
	var k := b * (F + 1) + a
	if split.has(c):  # the triangle as cut along an underpass wall: the piece the point is in
		var key := Vector4i(i, j, k, int(sx - a >= sz - b))
		if not split_pieces.has(key):
			var s := step / F
			var o := Vector2(x0 + i * step + a * s, x0 + j * step + b * s)
			var tri := [[0, 0], [1, 0], [1, 1]] if sx - a >= sz - b else [[0, 0], [1, 1], [0, 1]]
			var P := []
			var H := []
			for t in tri:
				P.append(o + Vector2(t[0], t[1]) * s)
				H.append(f[(b + t[1]) * (F + 1) + a + t[0]])
			split_pieces[key] = split_tri(P, H).pieces
		var p := Vector2(x, z)
		var best := [-INF, NAN]  # the piece the point lies deepest in: next to a thin sliver along the wall, the first piece's tolerance used to win
		for piece in split_pieces[key]:
			var r := _in_piece(piece, p)
			if r[0] > best[0]: best = r
		if not is_nan(best[1]): return best[1]
	var fx := sx - a
	var fz := sz - b
	var c00 := f[k]
	if fx >= fz: return c00 + fx * (f[k + 1] - c00) + fz * (f[k + F + 2] - f[k + 1])
	return c00 + fz * (f[k + F + 1] - c00) + fx * (f[k + F + 2] - f[k + F + 1])


static func _in_piece(piece: Array, p: Vector2) -> Array:  # [how deep p lies in the (convex) piece, as its least barycentric weight; height there], NAN if outside
	var best := [-INF, NAN]
	for t in range(1, piece.size() - 1):
		var A: Vector3 = piece[0]
		var B: Vector3 = piece[t]
		var C: Vector3 = piece[t + 1]
		var v0 := Vector2(B.x - A.x, B.z - A.z)
		var v1 := Vector2(C.x - A.x, C.z - A.z)
		var v2 := p - Vector2(A.x, A.z)
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-9: continue
		var bu := (v2.x * v1.y - v1.x * v2.y) / den
		var bv := (v0.x * v2.y - v2.x * v0.y) / den
		var m := minf(minf(bu, bv), 1 - bu - bv)
		if m >= -1e-4 and m > best[0]: best = [m, A.y + bu * (B.y - A.y) + bv * (C.y - A.y)]
	return best


# a fine ground triangle cut along an underpass wall line: {pieces: [[Vector3]], wall: [bottom a, bottom b, top a, top b] or []}
# The cut point on an edge depends only on that edge, so neighbouring triangles meet; the wall fills the step between them.
func split_tri(P: Array, H: Array) -> Dictionary:
	var ins := []
	for q in P: ins.append(_inside(q))
	if ins[0] == ins[1] and ins[1] == ins[2]: return {pieces = [[Vector3(P[0].x, H[0], P[0].y), Vector3(P[1].x, H[1], P[1].y), Vector3(P[2].x, H[2], P[2].y)]], wall = []}
	var pin := []
	var pout := []
	var cuts := []
	for k in 3:
		var a: Vector2 = P[k]
		var b: Vector2 = P[(k + 1) % 3]
		var here := Vector3(a.x, H[k], a.y)
		(pin if ins[k] else pout).append(here)
		if ins[k] == ins[(k + 1) % 3]: continue
		var lo: Vector2 = a if ins[k] else b  # always from the inside end, so both triangles on this edge find the same point
		var hi: Vector2 = b if ins[k] else a
		for _n in 12:
			var m := (lo + hi) / 2
			if _inside(m): lo = m
			else: hi = m
		var x := (lo + hi) / 2
		var hin := shaped(x, false, -1)
		var hout := shaped(x, false, 1)
		pin.append(Vector3(x.x, hin, x.y))
		pout.append(Vector3(x.x, hout, x.y))
		cuts.append([x, hin, hout])
	var wall := []
	if cuts.size() == 2 and maxf(cuts[0][2] - cuts[0][1], cuts[1][2] - cuts[1][1]) > .05:
		wall = [Vector3(cuts[0][0].x, cuts[0][1], cuts[0][0].y), Vector3(cuts[1][0].x, cuts[1][1], cuts[1][0].y), Vector3(cuts[0][0].x, cuts[0][2], cuts[0][0].y), Vector3(cuts[1][0].x, cuts[1][2], cuts[1][0].y)]
	return {pieces = [pin, pout], wall = wall}


func _inside(p: Vector2) -> bool:  # within an underpass road's verge (half width hw)
	var u := under_at(p)
	return not u.is_empty()


func cell_f(c: Vector2i) -> int: return F * 2 if ditched.has(c) else F  # a shaped cell is split this many times each way


# the ground triangles of one coarse cell, in plan (for laying flat things on the ground); with r, hardly more than those by it
func cell_tris(i: int, j: int, coarse := false, r := Rect2()) -> Array:
	var c := Vector2i(i, j)
	var k := 1 if coarse or not fine.has(c) else cell_f(c)
	var s := step / k
	var a := Vector2i.ZERO
	var b := Vector2i(k, k)
	if r != Rect2() and k > 1:
		var o0 := Vector2(x0 + i * step, x0 + j * step)
		a = Vector2i(((r.position - o0) / s - Vector2(.02, .02)).floor()).clampi(0, k)
		b = Vector2i(((r.end - o0) / s + Vector2(.02, .02)).floor()).clampi(-1, k - 1) + Vector2i.ONE
	var o := []
	for v in range(a.y, b.y):
		for u in range(a.x, b.x):
			var p := Vector2(x0 + i * step + u * s, x0 + j * step + v * s)
			o.append(PackedVector2Array([p, p + Vector2(s, 0), p + Vector2(s, s)]))
			o.append(PackedVector2Array([p, p + Vector2(s, s), p + Vector2(0, s)]))
	return o


var only := Rect2()  # the editor's piece of a town: a road through it is not shaped to its far end


const PAVED := ["parking", "asphalt", "sett", "sett_square", "cobble"]
const PAVED_SIDE := 4.0  # at most so wide is the slope from a yard's edge down to the bank
var paved := []  # [outline, box]: laid level, so a river's bank begins outside it (the owner, 2026-12-28: the ground yields to what is built)
func off_paved(p: Vector2) -> float:  # metres to the nearest one, 0 on it, INF beyond PAVED_SIDE
	var best := INF
	for e in paved:
		if not e[1].has_point(p): continue
		if WorldGenerator.in_poly(p, e[0]): return 0.0
		for i in e[0].size(): best = minf(best, WorldGenerator.seg_dist(p, e[0][i], e[0][(i + 1) % e[0].size()]))
	return best


func shape(D: Dictionary) -> void:
	edge = D.height.get("half", -x0)
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	org = Vector2(oa[0], oa[1])
	split_pieces.clear()
	joints = {}  # where a waterway starts or ends: the one it meets there keeps that node (rounded off, the two stood up to 16 m apart)
	for raw in D.river + D.stream: for q in [raw[0], raw[-1]]: joints[Vector2(q[0], q[1])] = true
	D.river = D.river.map(func(raw): return meander(raw, 6.0, edge, org, joints))  # everything after (water, banks, reeds, the drawn water) follows these lines
	D.stream = D.stream.map(func(raw): return meander(raw, 2.5, edge, org, joints))
	D.r = _meeting_bridges(_over_tunnels(D))
	for e in D.r:  # before the water, which narrows to pass between a bridge's abutments
		if e.size() < 4 or e[3] != "bridge": continue
		var bp := WorldGenerator.pts(e[1])
		if bp.size() > 1: bridge_spans.append([bp[0], bp[bp.size() - 1], maxf(.8, (bp[0].distance_to(bp[bp.size() - 1]) / 2 - abut(e)[1] - .5) / 1.3)])
	_water(D)
	paved = D.get("areas", []).filter(func(e: Array) -> bool: return e[0] in PAVED).map(func(e: Array) -> Array:
		var q := WorldGenerator.pts(e[1])
		var box := Rect2(q[0], Vector2.ZERO)
		for k in q: box = box.expand(k)
		return [q, box.grow(PAVED_SIDE)])
	tunnels = []
	for e in D.r:
		if e.size() < 4 or e[3] != "tunnel": continue
		var p := WorldGenerator.pts(e[1])
		var d := (p[p.size() - 1] - p[0]).normalized()
		var walk: bool = e[0] in ["cycleway", "footway", "path"]
		tunnels.append([p, "walk" if walk else "road", float(WorldGenerator.RW.get(e[0], 3.0)) / 2 + (WALK_VERGE if walk else ROAD_VERGE), d, e[7] if e.size() > 7 and e[7] is Array else []])  # a road has room for sidewalks
	_rail(D)
	_roads(D)
	_bridges(D)
	for t in tunnels:  # the road under the highest track, dipping at RAMP from undisturbed ground
		var p: PackedVector2Array = t[0]
		var d: Vector2 = t[3]
		var a := p[0] - d * (RAIL_REACH + 6)
		var b := p[p.size() - 1] + d * (RAIL_REACH + 6)
		var ra := p[0] - d * 2.0 if t[4].size() else a  # a tunnel under roads ends where the map says: the railway past its mouth is not over it (Jönköping: a flat bottom 16 m too long)
		var rb := p[p.size() - 1] + d * 2.0 if t[4].size() else b
		var top := INF  # the lowest track over the road sets the level: flat under every track, so there is headroom under each
		var c := (a + b) / 2
		var hits := []
		for r in rails:
			for i in r.p.size() - 1:
				var q := Geometry2D.get_closest_points_between_segments(r.p[i], r.p[i + 1], ra, rb)
				var f := lerpf(r.f[i], r.f[i + 1], q[0].distance_to(r.p[i]) / maxf(r.p[i].distance_to(r.p[i + 1]), .01))
				if q[0].distance_to(q[1]) < .01:
					hits.append(q[1])
					if f < top:
						top = f
						c = q[1]
		if top == INF: top = -INF
		var kind: String = t[1]
		var level: float = (top if top > -INF else h0(c.x, c.y) + RAIL_LIFT) - DECK - CLEAR[kind]
		var half := DECK_HALF  # the flat bottom reaches this far either side of what passes over
		if hits.size() and t[4].size():  # and roads beside the railway
			for top_: Array in t[4]:
				hits.append(top_[0])
				half = maxf(half, top_[3])
				level = minf(level, minf(shaped(top_[1]), shaped(top_[2])) - ROAD_DECK - CLEAR[kind])
		elif t[4].size():  # under a road: its deck (_over_tunnels) sets the level
			c = t[4][0][0]
			half = 0.0
			level = INF
			for top_: Array in t[4]:
				hits.append(top_[0])
				half = maxf(half, top_[3])
				level = minf(level, minf(shaped(top_[1]), shaped(top_[2])) - ROAD_DECK - CLEAR[kind])
		elif hits.is_empty(): continue  # nothing passes over it (Bräcke: a 4.5 m footway "tunnel" under no rail and no road dug a 7 m trench whose branches spread over half the town)
		var spread := half
		for q in hits: spread = maxf(spread, c.distance_to(q) + half)
		var reach: float = maxf(RAIL_REACH, (h0(c.x, c.y) - level) / RAMP[kind]) + 6 + spread  # the ramp starts past the outermost track
		var line := _follow(_follow(p, D.r, reach + c.distance_to(p[0])), D.r, reach + c.distance_to(p[p.size() - 1]), true)
		var arc := PackedFloat32Array([0.0])
		var rect := Rect2(line[0], Vector2.ZERO)
		for i in range(1, line.size()):
			arc.append(arc[i - 1] + line[i].distance_to(line[i - 1]))
			rect = rect.expand(line[i])
		var u := {p = line, arc = arc, hw = t[2], level = level, ramp = RAMP[kind], rect = rect.grow(t[2] + SIDE), a = a, b = b, s0 = INF, s1 = -INF}
		for q in (hits if hits.size() else [c]):  # flat from the first track's deck to the last's (a deck reaches ~3 m either side)
			var sq: float = _hit(u, q)[1]
			u.s0 = minf(u.s0, sq - half)
			u.s1 = maxf(u.s1, sq + half)
		under.append(u)
	_branches(D)
	_mid_levels(D)
	_ditches(D)
	# split every cell the shaping can reach (one cell of margin), then shape the fine grid
	var cells := {}
	var marked := {}  # a segment is listed in every lookup cell it reaches
	var mark := func(a: Vector2, b: Vector2, reach: float) -> void:
		if marked.has([a, b, reach]): return
		marked[[a, b, reach]] = true
		var r := Rect2(a, Vector2.ZERO).expand(b).grow(reach + step)
		for j in range(maxi(floori((r.position.y - x0) / step), 0), mini(floori((r.end.y - x0) / step), n - 2) + 1):
			for i in range(maxi(floori((r.position.x - x0) / step), 0), mini(floori((r.end.x - x0) / step), n - 2) + 1):
				var cc := Vector2(x0 + (i + .5) * step, x0 + (j + .5) * step)
				if Geometry2D.get_closest_point_to_segment(cc, a, b).distance_to(cc) < reach + step: cells[Vector2i(i, j)] = true
	for list in water.values():
		for s in list: mark.call(s[0], s[1], s[2] * 1.3 + BANK + 1)
	for wp in wpolys:
		var r: Rect2 = wp[1]
		for j in range(maxi(floori((r.position.y - x0) / step), 0), mini(floori((r.end.y - x0) / step), n - 2) + 1):
			for i in range(maxi(floori((r.position.x - x0) / step), 0), mini(floori((r.end.x - x0) / step), n - 2) + 1):
				if _in_wpoly(Vector2(x0 + (i + .5) * step, x0 + (j + .5) * step), wp): cells[Vector2i(i, j)] = true
	for list in rail_segs.values():
		for s in list: mark.call(s[0], s[1], RAIL_REACH)
	for list in road_segs.values():
		for s in list: mark.call(s[0], s[1], s[4] + ROAD_SHOULDER + GRIP)
	for u in under:
		for i in u.p.size() - 1: mark.call(u.p[i], u.p[i + 1], u.hw + SIDE)
	for list in bridge_ends.values():  # the whole embankment, not only where the water's banks reach: past them it fell back to the coarse grid in a step
		for ab in list: mark.call(ab[0] - ab[1] * ab[5][1], ab[0] + ab[1] * ab[5][0], ab[3] + ABUT_SIDE)
	for l in field_lines: mark.call(l[0], l[1], FIELD_DITCH)
	_ditch_cells(cells)
	var done := {}  # neighbouring cells share their edge points
	for c in cells:
		if only.has_area() and not only.has_point(Vector2(x0 + (c.x + .5) * step, x0 + (c.y + .5) * step)): continue
		var f := PackedFloat32Array()
		var K := cell_f(c)
		var m := 2 * F / K
		for b in K + 1:
			for a in K + 1:
				var key := Vector2i(c.x * 2 * F + a * m, c.y * 2 * F + b * m)
				if not done.has(key): done[key] = shaped(Vector2(x0 + (c.x + float(a) / K) * step, x0 + (c.y + float(b) / K) * step), false, 0, K > F, 0.0 if K > F and not _by_plain(c, a, b, K) else GRIP)
				f.append(done[key])
		if K > F:  # beside a plain cell, whose edge runs straight between every second of these points
			for e in 4:
				if ditched.has(c + [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)][e]): continue
				var o: int = [0, K * (K + 1), 0, K][e]
				var d := 1 if e < 2 else K + 1
				for i in range(1, K, 2): f[o + i * d] = (f[o + (i - 1) * d] + f[o + (i + 1) * d]) / 2
		fine[c] = f
		for u in under:
			if u.rect.intersects(Rect2(x0 + c.x * step, x0 + c.y * step, step, step)): split[c] = true


func _by_plain(c: Vector2i, a: int, b: int, K: int) -> bool:  # whether that corner of a ditched cell is a plain one's too
	var i := -1 if a == 0 else 1 if a == K else 0
	var j := -1 if b == 0 else 1 if b == K else 0
	return i != 0 and not ditched.has(c + Vector2i(i, 0)) or j != 0 and not ditched.has(c + Vector2i(0, j)) or i != 0 and j != 0 and not ditched.has(c + Vector2i(i, j))


func _at_bridge(p: Vector2) -> bool:  # under or beside a bridge, where the water stays open
	for l in bridge_lines:
		for i in l.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_to(p) < BRIDGE_OPEN: return true
	return false


func shaped(p: Vector2, ignore_under := false, side := 0, keep := false, grip := 0.0) -> float:  # side: -1 / 1 takes a point on a wall line as inside / outside
	var g := h0(p.x, p.y)
	var rd := near_road(p)
	if rd.size():  # flat across the road, level along it; the verge blends back into the measured ground
		g = lerpf(rd[1], g, smoothstep(0, clampf(absf(rd[1] - g) * 1.5, 1.5, ROAD_SHOULDER), rd[0] - grip))
	var dip := ditch(p) if rd.is_empty() or rd[0] <= 0.0 or rd[0] >= grip else 0.0
	if keep: dug[p] = dip
	g -= dip
	var r := near_rail(p)
	if r.size():
		var span := clampf(absf(r[1] - g) * 1.5, 3, RAIL_REACH - RAIL_HALF)
		var bank := lerpf(r[1], g, smoothstep(RAIL_HALF, RAIL_HALF + span, r[0]))
		g = bank if r[0] <= RAIL_HALF or rd.is_empty() or rd[2] >= 800000 else lerpf(bank, g, smoothstep(.5, 1.0, absf(r[1] - rd[1])) * (1.0 - smoothstep(0.0, GRIP, rd[0])))  # its slope stops at a street's asphalt, but for a level crossing: it took a metre and a half off a street's edge (Växjö)
	var u := [] if ignore_under else under_at(p, SIDE)
	if u.size():  # the road's dip: the natural ground lowered by the ramp's depth under the centre line (keeping its cross slope)
		var q: Vector2 = u[3]
		var lv: float = u[0].level + u[0].ramp * maxf(0.0, maxf(u[0].s0 - u[1], u[1] - u[0].s1))
		var out: float = u[2] - u[0].hw
		if side < 0 or (side == 0 and out < 0):  # flat across: the measured cross slope is noise at this scale
			g = minf(g, lv)
			if rd.size() and rd[0] <= 0.0: g = minf(g, rd[1])  # the track's bank does not lift the road
		elif u[1] < u[0].s0 or u[1] > u[0].s1:  # past the deck: deep, walls at the verge hold the ground beside (split_tri); shallow, grass banks.
			# Judged by the ground at the point itself, the railway's bank included: by the natural ground at the road's centre the cut through
			# the bank at a mouth read as shallow, and a grass bank sliced the bank into steep facets either side of the deck
			var wall := smoothstep(WALL_MIN * .5, WALL_MIN * 1.5, g - lv)  # in between, the wall falls to nothing over half a metre of depth
			g = lerpf(minf(g, lv + maxf(out, 0) / BANK_SLOPE), g, wall)
	var culvert: bool = ((rd.size() > 0 and rd[0] <= (GRIP if rd[2] < 300000 else 0.0)) or (r.size() > 0 and r[0] <= RAIL_HALF)) and not _at_bridge(p)  # a main road's reaches past its edge, or the water beside it takes the asphalt down
	var w: Array = [] if culvert else near_water(p)
	if w.size():  # a channel: the bed rises to just under the waterline at the edge and the bank climbs from it, cutting high ground
		# and raising low ground so it holds the water. The water's mesh reaches TUCK under the bank, so the shore is wherever the
		# ground meets the surface (its bumps and knolls make it irregular), not a drawn line
		var d: float = w[0]
		var lv: float = w[1]
		var laid := g
		if d < 0 and rd.size() and h0(p.x, p.y) > lv + .05: pass  # a way out on a pier or mole that the map has as lake (Jönköping's harbour): the measured ground is its sides
		elif (rd.size() or r.size()) and d >= 0: g = minf(g, lerpf(lv + .15, g, smoothstep(0, BANK, d)))  # a road or the railway beside the water keeps its level
		# Through the waterline the ground is one ramp, SHORE_K per metre: the fine grid's points are 1-2.5 m apart, and the shore is where its
		# triangles cross the surface. With a step there (until 2026-12-19: -4 cm in the water, +12 cm on land) every crossing fell at the same
		# share between two points, wherever the edge really ran: shores in 2.5 m stairs
		elif d < 0: g = minf(g, minf(lv + SHORE_K * d, lv - BED * smoothstep(0, -2.5, d)))
		else:
			var bank := lv + d * BANK_RISE * (1 + .3 * (wobble((p + org) * .25, 9.0) - 1) / .3)
			g = bank if g > bank else maxf(g, lerpf(lv + minf(SHORE_K * d, .06), g, smoothstep(TUCK + .5, BANK, d)))  # low ground is raised only to hold the water, never into a levee
			g += knoll(p + org) * smoothstep(.5, 2.0, d) * smoothstep(BANK + 1, BANK * .6, d)
		if d >= 0: g = maxf(g, lerpf(lv + minf(SHORE_K * d, .25), g, smoothstep(TUCK + 2, BANK + 1, d)))  # the shore clears the mirror's 10 cm (post.gdshader)
		# within ~0.7 m: with the water at the brim, flat ground beside it mirrored in stripes
		if d > 0 and laid > g: g = lerpf(laid, g, smoothstep(.3, clampf(laid - g, 1.0, PAVED_SIDE), off_paved(p)))
	for ab in bridge_ends.get(_gc(p), []):  # the road up to a bridge's end: its level climbs to the deck's
		var rel: Vector2 = p - ab[0]
		var along: float = rel.dot(ab[1])
		var lat: float = absf(rel.cross(ab[1]))
		if along < -ab[5][1] or along > ab[5][0]: continue
		var top: float = lerpf(ab[2], ab[4], smoothstep(0.0, 1.0, maxf(along, 0.0) / ab[5][0]))
		var low := near_road(p, top - UNDER_BY)
		if low and low[0] < GRIP: continue  # a road that passes under, close by the bridge's end: the bank stops short of it
		if rd and rd[0] <= 0.0: top = rd[1]
		var slope := maxf(.8, absf(top - g) * BANK_SLOPE)
		if lat > ab[3] + slope: continue
		g = lerpf(g, top, 1.0 - smoothstep(ab[3] - .4, ab[3] + slope, lat))
		if w.size() and w[0] >= 0: g = maxf(g, w[1] + .12)  # an embankment's side slope never takes the shore under the water
	return g


# how far a river's or stream's edge strays from its drawn half width, by place and side (-1/+1): OSM's straight lines would
# otherwise make dead-straight banks. Three incommensurate waves read as irregular; generator.gd draws the water with the same
static func wobble(c: Vector2, side: float) -> float:
	var k := side * 3.7
	return 1.0 + .3 * (sin(c.x * .21 + c.y * .13 + k) * .45 + sin(c.x * -.087 + c.y * .19 + k * 1.9) * .35 + sin(c.x * .051 - c.y * .043 + k * .7) * .2)


# OSM's waterways are straight between nodes tens of metres apart: bend each run sideways, most mid-run and not at all at the
# nodes (so junctions and lakes still meet), on points 3 m apart. raw: [[x, z], ...] as in the data; returns [[x, z, place along the nodes], ...]
static func meander(raw: Array, most: float, half := INF, o := Vector2.ZERO, joints := {}) -> Array:
	var r := WorldGenerator.pts(raw)
	var f := PackedFloat32Array()  # each point's place along the OSM nodes (2.5: halfway from the third to the fourth), for the data's levels
	for i in r.size(): f.append(i)
	for it in 2:  # Chaikin: round the corners at the nodes; the ends stay put
		var sm := PackedVector2Array([r[0]])
		var sf := PackedFloat32Array([f[0]])
		for i in range(1, r.size() - 1):  # each inner node's corner cut at 1/4 of its two segments, unless it lies near the tile's edge or another waterway joins there
			if bend_share(r[i], half) < 1 or joints.has(r[i]):
				sm.append(r[i])
				sf.append(f[i])
				continue
			sm.append(r[i - 1].lerp(r[i], .75))
			sf.append(lerpf(f[i - 1], f[i], .75))
			sm.append(r[i].lerp(r[i + 1], .25))
			sf.append(lerpf(f[i], f[i + 1], .25))
		sm.append(r[-1])
		sf.append(f[-1])
		r = sm
		f = sf
	var out := []
	for i in r.size() - 1:
		var a := r[i]
		var b := r[i + 1]
		var l := a.distance_to(b)
		var nrm := (b - a).orthogonal() / maxf(l, .01)
		var k := maxi(1, ceili(l / 3.0))
		for s in k:
			var t := float(s) / k
			var c := a.lerp(b, t)
			var q := c + nrm * minf(l * .1, most) * sin(PI * t) * (wobble(c + o, 0) - 1) / .3 * bend_share(c, half)
			out.append([q.x, q.y, lerpf(f[i], f[i + 1], t)])
	out.append([r[-1].x, r[-1].y, f[-1]])
	return out


# 1 inside the tile, 0 within 60 m of its edge: a stream or shore clipped at the tile's edge is a different polyline in each tile, so
# it is left as OSM draws it there and both tiles shape the same channel at their seam (tests/test_fjall_tiles.gd)
static func bend_share(c: Vector2, half: float) -> float: return 1.0 - smoothstep(half - 140, half - 60, maxf(absf(c.x), absf(c.y)))


static func knoll(p: Vector2) -> float:  # knolls on the banks, up to 0.5 m, 5-12 m across, here and there
	var v := (wobble(p * 1.6, 5.0) - 1) / .3
	return pow(maxf(v - .4, 0) / .6, 1.5) * .5  # single hummocks, not a levee along the bank


func blurred(p: Vector2, r: float) -> float:  # the measured ground averaged over a disc
	var sum := h0(p.x, p.y)
	for a in 8: sum += h0(p.x + cos(a * TAU / 8) * r, p.y + sin(a * TAU / 8) * r)
	return sum / 9.0


func under_at(p: Vector2, side := 0.0) -> Array:  # [underpass, arc length along its road, distance from it] or []: the one whose verge is nearest
	var best := []
	for u in under:
		if u.rect.has_point(p):
			var h := _hit(u, p)
			if h[0] < u.hw + side and (best.is_empty() or h[0] - u.hw < best[2] - best[0].hw): best = [u, h[1], h[0], h[2]]
	return best


func _hit(u: Dictionary, p: Vector2) -> Array:  # [distance to the underpass road, arc length of the nearest point, that point]
	var line: PackedVector2Array = u.p
	var bd := INF
	var bi := 0
	var at := p
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			bi = i
			at = q
	return [bd, u.arc[bi] + at.distance_to(line[bi]) if bd < INF else 0.0, at]


# A tunnel way under a road rather than the railway (Jokkmokk: cycleways under the trunk road): the road is split where it crosses, and the piece
# over the cut becomes a short bridge, spanning the walls with an abutment of ground at the road's level at each end. The tunnel way gets a sixth field,
# a list of [crossing, deck end, deck end, flat half length along the tunnel], which sets its level and flat bottom. Before this the cut sliced the road open.
const ROAD_DECK := .7  # the deck's depth under the road (_bridge draws its underside .6 down) and a margin
func _over_tunnels(D: Dictionary) -> Array:
	var out: Array = D.r.duplicate()
	for t in D.r:
		if t.size() < 4 or t[3] != "tunnel": continue
		var p := WorldGenerator.pts(t[1])
		var d := (p[p.size() - 1] - p[0]).normalized()
		var ta := p[0] - d * 2.0
		var tb := p[p.size() - 1] + d * 2.0
		var walk: bool = t[0] in ["cycleway", "footway", "path"]
		var thw: float = float(WorldGenerator.RW.get(t[0], 3.0)) / 2 + (WALK_VERGE if walk else ROAD_VERGE)
		var tops := []  # of each road over it: a street with two carriageways has two (Jönköping: the second lay cut open)
		for k in range(out.size() - 1, -1, -1):
			var e: Array = out[k]
			if not ROAD_CLASSES.has(e[0]) or (e.size() > 3 and e[3] in ["bridge", "tunnel"]): continue
			var q := WorldGenerator.pts(e[1])
			if WALKS.has(e[0]) and (q.has(p[0]) or q.has(p[-1])): continue  # the way that leads through it
			if not walk and (q[0] in [p[0], p[-1]] or q[-1] in [p[0], p[-1]]): continue  # the street itself, going on past the mouth in a bend: it counted as one over it, and each of four side by side was dug deeper than the last (Värnamo)
			var arc := 0.0
			var hit = null
			for i in q.size() - 1:
				var x = Geometry2D.segment_intersects_segment(q[i], q[i + 1], ta, tb)
				if x != null:
					hit = [x, arc + q[i].distance_to(x), (q[i + 1] - q[i]).normalized()]
					break
				arc += q[i].distance_to(q[i + 1])
			if hit == null: continue
			var skew := maxf(absf(d.cross(hit[2])), .3)
			var rhw: float = WorldGenerator.width(e) / 2 + WorldGenerator.shoulder(e)
			var span: float = thw / skew + ABUT_IN + 1.0  # half the deck: past the walls, then the abutment under its end
			var cut := _cut_line(q, [hit[1] - span, hit[1] + span])
			if cut[1].size() < 2: continue
			var rest := e.slice(2)
			var pieces := []
			for j in 3:
				if cut[j].size() < 2: continue
				var piece: Array = [e[0], Array(cut[j]).map(func(v: Vector2) -> Array: return [v.x, v.y])] + rest
				if j == 1:
					while piece.size() < 4: piece.append("")
					piece[3] = "bridge"
				pieces.append(piece)
			out.remove_at(k)
			for j in pieces.size(): out.insert(k + j, pieces[j])
			var b: PackedVector2Array = cut[1]
			tops.append([hit[0], b[0], b[b.size() - 1], (rhw + .2) / skew + 1.0])
		if tops.is_empty(): continue
		var tt: Array = t.slice(0, 7)
		while tt.size() < 5: tt.append("")
		while tt.size() < 7: tt.append(0)  # the limit and huvudled fields (build_world.py); the crossings go after them
		tt.append(tops)
		out[out.find(t)] = tt
	return out


static func _cut_line(q: PackedVector2Array, at: Array) -> Array:  # the line split at two arc lengths: [before, between, after]
	var o := [[q[0]], [], []]
	var arc := 0.0
	var part := 0
	for i in q.size() - 1:
		var l := q[i].distance_to(q[i + 1])
		while part < 2 and at[part] < arc + l:
			var x := q[i].lerp(q[i + 1], clampf((at[part] - arc) / maxf(l, .001), 0, 1))
			if part > 0 or at[0] > 0: o[part].append(x)
			part += 1
			o[part].append(x)
		o[part].append(q[i + 1])
		arc += l
	return o.map(func(v: Array) -> PackedVector2Array: return PackedVector2Array(v))


# Extend a road line at its end (or start) along the roads that meet it there, taking at each junction the way that
# carries on straightest, until it runs `need` metres from that end, or straight on where no road continues.
func _follow(p: PackedVector2Array, R: Array, need: float, at_start := false, off := INF) -> PackedVector2Array:
	var line := p.duplicate()
	if at_start: line.reverse()
	var got := 0.0
	for _guard in 20:
		var e := line[line.size() - 1]
		var dir := (e - line[line.size() - 2]).normalized()
		var best := PackedVector2Array()
		var score := .3  # at most ~70 degrees off straight
		for w in R:
			var q := WorldGenerator.pts(w[1])
			for i in q.size():
				if q[i].distance_to(e) > .05: continue
				for run in [q.slice(i), q.slice(0, i + 1)]:
					if run.size() < 2: continue
					if run[0].distance_to(e) > .05: run.reverse()
					var k := dir.dot((run[1] - run[0]).normalized())
					if k > score and run[1].distance_to(line[line.size() - 2]) > .05:
						score = k
						best = run
		if best.is_empty(): break
		for i in range(1, best.size()):
			got += best[i].distance_to(best[i - 1])
			line.append(best[i])
			if got >= need: break
		if got >= need: break
	if got < need:
		var e := line[line.size() - 1]
		var far := minf(need - got, off)  # off: how far on it may go where no way does
		for w in R:  # at a T it ends with the road it comes out on, whose own dip goes on from there (_branches): it cut on through what lay behind (Jönköping: the walk along Vättern)
			if w[1].size() > 2 and w[0] in DITCH_ROADS and WorldGenerator.pts(w[1].slice(1, -1)).has(e): far = minf(far, WorldGenerator.width(w) / 2)
		line.append(e + (e - line[line.size() - 2]).normalized() * far)
	if at_start: line.reverse()
	return line


# A way that joins an underpass road down in its cut (Moheda: a cycleway turning off at the mouth, a path on the bank) gets a ramp of its own
# from the road's level there up along its line, walled like the road's: the walls used to slice it off, or it lay across the bank
func _branches(D: Dictionary) -> void:
	var n_done := 0
	while n_done < under.size():  # a branch's own branches too (Moheda: the roads meeting Växjövägen's branch where its way ends, still 1.2 m down)
		var u: Dictionary = under[n_done]
		n_done += 1
		for e in D.r:
			var q := WorldGenerator.pts(e[1])
			for i in q.size():
				var h := _hit(u, q[i])
				if h[0] > .1 or (h[1] >= u.s0 and h[1] <= u.s1): continue  # not on the road, or under the deck
				var lv: float = u.level + u.ramp * maxf(0.0, maxf(u.s0 - h[1], h[1] - u.s1))
				var last: bool = h[1] < .1 or h[1] > u.arc[-1] - .1  # where the ramp's own line ends the road has to go on up, however little is left: it broke off in a step
				if shaped(q[i], true) - lv < (.1 if last else WALL_MIN): continue  # shallow there: the grass bank lets it down
				for run: PackedVector2Array in [q.slice(i), q.slice(0, i + 1)]:
					if run.size() < 2: continue
					if run[0].distance_to(q[i]) > .01: run.reverse()
					var ahead := run[-1]  # not simply the next point, which is close by in a rounded bend
					for r in run: if r.distance_to(run[0]) > u.hw * 1.5: ahead = r; break
					if under.any(func(o: Dictionary) -> bool:  # the road's own line, which the dip follows, or that of another as deep here: in a town's net of paths they led to each other without end
						if _hit(o, ahead)[0] >= o.hw: return false
						var at := _hit(o, q[i])
						return at[0] < .1 and (is_same(o, u) or o.level + o.ramp * maxf(0.0, maxf(o.s0 - at[1], at[1] - o.s1)) < lv + .05)): continue
					var kind := "walk" if e[0] in ["cycleway", "footway", "path", "track", "bridleway"] else "road"
					var ramp: float = RAMP[kind]
					for guard in 4:  # on along the roads that carry on until the ramp is up, as the road's own dip does: the way ending short of the top left a step (Moheda: 1.2 m where Växjövägen's branch way ends)
						var got := 0.0
						for k in range(1, run.size()): got += run[k].distance_to(run[k - 1])
						var short: float = shaped(run[run.size() - 1], true) - (lv + ramp * got)
						if short <= 0: break
						if guard == 3: ramp += short / got; break  # a street up a hill steeper than the ramp, or one that ends: it lay in a trench all the way, and on through the hill behind (Jönköping: 12 m deep)
						run = _follow(run, D.r, short / ramp + 6.0, false, 1.0)
					var up := 0.0  # and no further than where it is up: past that the whole way counted as underpass (lamps, crossings left out)
					var walked := 0.0
					for k in range(1, run.size()):
						var l := run[k].distance_to(run[k - 1])
						var stop := false
						for j in ceili(l / 2.0):
							var x := walked + minf(l, (j + 1) * 2.0)
							if lv + ramp * x >= shaped(run[k - 1].lerp(run[k], (x - walked) / maxf(l, .001)), true): up = x; stop = true; break
						if stop: break
						walked += l
					if up > 0: run = _cut_line(run, [up + 6.0, INF])[0]
					var hw: float = WorldGenerator.width(e) / 2 + (WALK_VERGE if kind == "walk" else ROAD_VERGE)
					var arc := PackedFloat32Array([0.0])
					var rect := Rect2(run[0], Vector2.ZERO)
					for k in range(1, run.size()):
						arc.append(arc[k - 1] + run[k].distance_to(run[k - 1]))
						rect = rect.expand(run[k])
					under.append({p = run, arc = arc, hw = hw, level = lv, ramp = ramp, rect = rect.grow(hw + SIDE), a = run[0], b = run[0], s0 = 0.0, s1 = 0.0})


func in_underpass(p: Vector2) -> bool: return not under_at(p).is_empty()


func _gc(p: Vector2) -> Vector2i: return Vector2i(floori(p.x / GCELL), floori(p.y / GCELL))


# ---------- ditches ----------
# Along both sides of a road out in the country runs a shallow ditch (Experiment, 2026-12-25, build 56). It follows the outside of all such roads
# taken together, so it goes round a junction's corners; it stops at every other way, which crosses on filled ground, and fades out by houses, whose
# drives the ground does not know of, by water, the railway, underpasses, bus stops and the tile's edge (a neighbour knows other houses).
const DITCH := .6  # metres deep
const DITCH_AT := 1.15  # its middle, from the edge of the road's verge
const DITCH_ROADS := ["unclassified", "residential", "tertiary", "secondary"]
const DITCH_HOUSE := 32.0  # none this near a house, whole 8 m further off
const FIELD_DITCH := 1.5  # half the width of a ditch between fields
const FIELD_WAY := 2.2  # and of the tractor's way over it
const DITCH_WALK := 62.0  # the same along a road that has sidewalks by houses (generator.gd _built_up): they reach out this far

func _ditches(D: Dictionary) -> void:
	var met := {}  # a road's end -> how many ways have a point there: a dead end may get a turning circle (generator.gd _turning_circle)
	for e in D.r: for q in e[1]: met[Vector2(q[0], q[1])] = met.get(Vector2(q[0], q[1]), 0) + 1
	for e in WorldGenerator._main_street(D.r):  # Storgatan is wider than its class, and has none
		var p := WorldGenerator.pts(e[1])
		var plain: bool = e.size() < 4 or e[3] not in ["bridge", "tunnel"]
		var hw: float = WorldGenerator.width(e) / 2 + (WorldGenerator.verge(e) if e[0] in DITCH_ROADS else WorldGenerator.shoulder(e) if graded(e) else .3)
		if e[0] == "secondary": hw = maxf(hw, WorldGenerator.width(e) / 2 + 1.2)  # a main road has a wider shoulder; nearer, the ditched cells (1.25 m) drew its asphalt's edge down with them
		for i in p.size() - 1: _add(ditch_segs, p[i], p[i + 1], [p[i], p[i + 1], hw, plain and e[0] in DITCH_ROADS and WorldGenerator.reach(e) < 6.0, DITCH_WALK if WorldGenerator.reach(e) > 0.0 else DITCH_HOUSE, maxf(WorldGenerator.CORNER_R.get(e[0], 4.0) - .9, ROAD_SHOULDER)], hw + ROAD_SHOULDER + 2.0, NEAR)
		for q: Vector2 in [p[0], p[-1]]:
			var turn: float = WorldGenerator.TURN_R.get(e[0], 0.0)
			if turn > 0.0 and met.get(q, 0) == 1: _add(ditch_segs, q, q, [q, q, turn, false], turn + 3.0, NEAR)
	for l in field_lines: _add(field_segs, l[0], l[1], l, FIELD_DITCH)
	for e in D.areas:
		if e[0] != "parking" and not WorldGenerator.YARDS.has(e[0]): continue
		var p := WorldGenerator.pts(e[1])
		for i in p.size() - 1: _add(ditch_segs, p[i], p[i + 1], [p[i], p[i + 1], 1.0, false], ROAD_SHOULDER + 3.0, NEAR)
	for s in D.get("stops", []): _add(ditch_segs, Vector2(s[2], s[3]), Vector2(s[2], s[3]), [Vector2(s[2], s[3]), Vector2(s[2], s[3]), 9.0, false], 12.0, NEAR)
	for b in D.get("b", []):
		for q in WorldGenerator.pts(b[1]):
			_add(house_pts, q, q, [q], DITCH_WALK + 8.0)


func _ditch_cells(cells: Dictionary) -> void:  # the shaped cells a ditch runs through
	var dig := func(q: Vector2) -> void:
		var c := Vector2i(((q - Vector2(x0, x0)) / step).floor())
		if cells.has(c) and not under.any(func(u: Dictionary) -> bool: return u.rect.intersects(Rect2(x0 + c.x * step, x0 + c.y * step, step, step))): ditched[c] = true
	for l in field_lines:
		var n: Vector2 = l[0].direction_to(l[1]).orthogonal() * FIELD_DITCH
		for i in ceili(l[0].distance_to(l[1])) + 1:
			var q: Vector2 = l[0].move_toward(l[1], i)
			if ditch(q) > .05: for off in [-1.0, 0.0, 1.0]: dig.call(q + n * off)
	var seen := {}
	for list in ditch_segs.values():
		for s in list:
			if not s[3] or seen.has(s): continue
			seen[s] = true
			var l: float = s[0].distance_to(s[1])
			var out: Vector2 = (s[1] - s[0]).orthogonal() / maxf(l, .01)
			for i in ceili(l / 2.0) + 1:
				var q: Vector2 = s[0].move_toward(s[1], i * 2.0)
				for side in [-1.0, 1.0]:
					if ditch(q + out * side * (s[2] + DITCH_AT)) < .05: continue
					for off in [.1, 1.5, 2.9]: dig.call(q + out * side * (s[2] + off))


var dug := {}  # Vector2 -> ditch() at the points of the ditched cells: the ground's colours and water ask for the same again (_ground clears it)


func ditch(p: Vector2) -> float:  # how much a ditch lowers the ground at p
	return dug[p] if dug.has(p) else _ditch(p)


func _ditch(p: Vector2) -> float:
	var d := INF  # to the edge of the nearest road with ditches, and of the nearest way without
	var other := INF
	var room := 0.0  # to the houses
	var near := []  # [distance, direction, radius, way out from it] of the roads close by
	for s in ditch_segs.get(Vector2i((p / NEAR).floor()), []):
		var on := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var l: float = p.distance_to(on) - s[2]
		if s[3]:
			if l < s[5]: room = maxf(room, s[4])
			if l < s[5]:
				var u: Vector2 = s[0].direction_to(s[1])
				for o in near:  # round the corner where two roads meet, as their asphalt goes
					var r: float = minf(s[5], o[2])
					if absf(u.cross(o[1])) <= .4 or maxf(l, o[0]) >= r: continue
					var c: float = on.direction_to(p).dot(o[3])  # 0 where they meet at right angles
					var a: float = r - l
					var b: float = r - o[0]
					if a > b * c and b > a * c and absf(c) < .95: d = minf(d, r - sqrt((a * a + b * b - 2.0 * a * b * c) / (1.0 - c * c)))
				near.append([l, u, s[5], on.direction_to(p)])
			d = minf(d, l)
		else: other = minf(other, l)
	var k := 0.0
	var mid := INF  # to the middle of the nearest ditch between fields
	var over := 1.0  # 0 on a tractor's way over it
	for l in field_segs.get(_gc(p), []):
		mid = minf(mid, p.distance_to(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])))
		over = minf(over, smoothstep(FIELD_WAY - .4, FIELD_WAY + .6, p.distance_to(l[2])))
	if other < .3 or ((d < .05 or d > ROAD_SHOULDER) and mid > FIELD_DITCH): return 0.0
	var wide := wobble(p + org, 1.0) / 1.3  # .54..1: dug by hand and long since grown over, nowhere quite as wide or as deep
	if d > .05 and d < ROAD_SHOULDER: k = minf(smoothstep(.05, 1.0, d), smoothstep(lerpf(1.6, 2.6, wide), 1.3, d))
	if mid < FIELD_DITCH and d > .05:  # runs out into the road's own ditch
		k = maxf(k, smoothstep(FIELD_DITCH, .2, mid) * smoothstep(.05, 1.0, d) * over)
		room = maxf(room, DITCH_HOUSE)
	k *= (.6 + .4 * wide) * smoothstep(.3, 1.4, other)
	for q in house_pts.get(_gc(p), []):
		k *= smoothstep(room, room + 8.0, p.distance_to(q[0]))
		if k < .01: return 0.0
	if k < .01: return 0.0
	k *= smoothstep(edge - 40.0, edge - 60.0, maxf(absf(p.x), absf(p.y)))
	var r := near_rail(p)
	if r.size(): k *= smoothstep(9.0, 14.0, r[0])
	var w := near_water(p)
	if w.size(): k *= smoothstep(1.0, BANK, w[0])
	for ab in bridge_ends.get(_gc(p), []): k *= smoothstep(ab[5][0], ab[5][0] + 8.0, p.distance_to(ab[0]))
	if under_at(p, SIDE).size(): return 0.0
	var rd := near_road(p)
	if rd.size() and rd[0] < ROAD_SHOULDER: k *= 1.0 - smoothstep(.25, .7, rd[1] - h0(p.x, p.y))  # a road on a bank drains by itself
	return DITCH * k


func _add(grid: Dictionary, a: Vector2, b: Vector2, item: Array, reach: float, cell := GCELL) -> void:
	var r := Rect2(a, Vector2.ZERO).expand(b).grow(reach)
	for x in range(floori(r.position.x / cell), floori(r.end.x / cell) + 1):
		for y in range(floori(r.position.y / cell), floori(r.end.y / cell) + 1):
			var c := Vector2i(x, y)
			if not grid.has(c): grid[c] = []
			grid[c].append(item)


# ---------- water ----------
func _water(D: Dictionary) -> void:
	var lines := water_lines  # [points, half width, levels: given by the data or worked out here]
	var LV: Dictionary = D.get("levels", {})  # worked out by tools/build_world.py over whole waterways (m a.s.l.), so tiles agree at their seams
	var base: float = D.height.get("base_masl", 0.0)
	var given := func(raw: Array, lv: Array) -> Array:  # the data's levels are per OSM node; meander() kept each point's place along them
		if lv.is_empty(): return []
		return raw.map(func(q: Array) -> float:
			var f: float = q[2] if q.size() > 2 else 0.0
			var i := mini(floori(f), lv.size() - 1)
			return lerpf(lv[i], lv[mini(i + 1, lv.size() - 1)], f - i) - base + DATA_DROP - WATER_DROP)
	for k in D.river.size(): lines.append([WorldGenerator.pts(D.river[k]), RIVER_HW, given.call(D.river[k], LV.river[k] if LV else [])])
	for k in D.stream.size(): lines.append([WorldGenerator.pts(D.stream[k]), STREAM_HW, given.call(D.stream[k], LV.stream[k] if LV else [])])
	for L in lines:  # OSM draws waterways downstream, so the level only falls; it never undercuts the ground by more than MAX_CUT
		var p: PackedVector2Array = L[0]
		var lev := INF
		var levs := PackedFloat32Array()
		for i in p.size():
			var q := p[i]
			var hw: float = L[1]
			var nrm := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal() * (hw * 1.3 + 1.5)
			var low := minf(blurred(q + nrm, 1.0), blurred(q - nrm, 1.0))  # the lower bank: along a slope the downhill bank would otherwise
			# have to be raised into a levee to hold the water; blurred, as one low pixel would drop the river
			if L[2]:
				levs.append(minf(L[2][i], low - WATER_DROP))  # the data's level, lowered only where a bank needs it (both tiles see the same ground)
				continue
			var g := minf(blurred(q, hw * .5), low)
			lev = minf(lev, g)
			levs.append(maxf(lev, g - MAX_CUT) - WATER_DROP)
		L[2] = levs
	for L in lines: _join(L)
	for L in lines:
		var p: PackedVector2Array = L[0]
		var levs: PackedFloat32Array = L[2]
		for i in p.size() - 1:
			var bridged := bridge_spans.any(func(bs: Array) -> bool:
				var pq := Geometry2D.get_closest_points_between_segments(p[i], p[i + 1], bs[0], bs[1])
				return pq[0].distance_to(pq[1]) < 17.0)
			_add(sound_cells, p[i], p[i + 1], [p[i], p[i + 1], L[1]], L[1] * (1.0 + SOUND_REACH), SOUND_CELL)
			_add(water, p[i], p[i + 1], [p[i], p[i + 1], L[1], levs[i], levs[i + 1], bridged], L[1] * 1.3 + BANK + 1)
	for wk in D.water.size():
		var poly := WorldGenerator.pts(D.water[wk])
		poly.remove_at(poly.size() - 1)
		if poly.size() < 3: continue
		if LV:
			var glev := PackedFloat32Array()
			for v in LV.water[wk]: glev.append(v - base + DATA_DROP - WATER_DROP)
			_lake(poly, glev, D, wk)
			for raw: Array in D.get("islands", []):  # an island's shore lies at its lake's level
				var isle := WorldGenerator.pts(raw)
				isle.remove_at(isle.size() - 1)
				if not WorldGenerator.in_poly(isle[0], poly): continue
				var ilev := PackedFloat32Array()
				ilev.resize(isle.size())
				ilev.fill(glev[range(poly.size()).reduce(func(a: int, b: int) -> int: return a if poly[a].distance_squared_to(isle[0]) <= poly[b].distance_squared_to(isle[0]) else b)])
				_lake(isle, ilev, D, -1)
			continue
		var lo := INF
		for q in poly: lo = minf(lo, h0(q.x, q.y))
		var levs := PackedFloat32Array()  # a river area takes the river's level where it runs nearby, a lake its lowest shore
		for q in poly:
			var best := 80.0
			var lev := lo - WATER_DROP
			for L in lines:
				var p: PackedVector2Array = L[0]
				for i in p.size() - 1:
					var c := Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])
					if c.distance_to(q) < best:
						best = c.distance_to(q)
						var t := c.distance_to(p[i]) / maxf(p[i].distance_to(p[i + 1]), .01)
						lev = lerpf(L[2][i], L[2][i + 1], t)
			levs.append(lev)
		_lake(poly, levs, D, wk)


func _join(L: Array) -> void:  # a waterway's last 15 m, at either end, runs to the level of the one it meets: each had its own, up to 0.7 m apart, a step in the water
	var p: PackedVector2Array = L[0]
	for e in [0, p.size() - 1]:
		var best := 3.0
		var off := 0.0
		for M in water_lines:
			if M == L: continue
			var q: PackedVector2Array = M[0]
			for i in q.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(p[e], q[i], q[i + 1])
				if c.distance_to(p[e]) >= best: continue
				best = c.distance_to(p[e])
				off = lerpf(M[2][i], M[2][i + 1], c.distance_to(q[i]) / maxf(q[i].distance_to(q[i + 1]), .01)) - L[2][e]
		if best >= 3.0: continue
		var arc := 0.0
		var i: int = e
		while arc < 15.0 and i >= 0 and i < p.size():
			L[2][i] += off * (1.0 - arc / 15.0)
			var k := i + (1 if e == 0 else -1)
			if k < 0 or k >= p.size(): break
			arc += p[i].distance_to(p[k])
			i = k


func _lake(poly: PackedVector2Array, levs: PackedFloat32Array, D: Dictionary, wk: int) -> void:  # wk: which of D.water, -1 an island
	for n in 2:  # OSM's corners rounded off, at most 4 m back along each side (not at the tile's edge, where the neighbour's must meet)
		var rp := PackedVector2Array()
		var rl := PackedFloat32Array()
		for i in poly.size():
			var a := poly[i - 1]
			var p := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var cut := minf(minf(a.distance_to(p), p.distance_to(b)) * .25, 4.0) * (0.0 if joints.has(p) else bend_share(p, edge))
			if cut < .1:
				rp.append(p)
				rl.append(levs[i])
				continue
			rp.append_array([p + (a - p).normalized() * cut, p + (b - p).normalized() * cut])
			rl.append_array([lerpf(levs[i], levs[i - 1], cut / a.distance_to(p)), lerpf(levs[i], levs[(i + 1) % poly.size()], cut / p.distance_to(b))])
		poly = rp
		levs = rl
	var bent := PackedVector2Array()  # the shore bends a little between OSM's nodes, as the streams do (meander); generator.gd draws this one
	var blev := PackedFloat32Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var l := a.distance_to(b)
		var nrm := (b - a).orthogonal() / maxf(l, .01)
		var k := maxi(1, ceili(l / 3.0))
		for s in k:
			var t := float(s) / k
			var c := a.lerp(b, t)
			bent.append(c + nrm * minf(l * .06, 1.5) * sin(PI * t) * (wobble(c + org, 0) - 1) / .3 * bend_share(c, edge))
			blev.append(lerpf(levs[i], levs[(i + 1) % poly.size()], t))
	if wk >= 0: D.water[wk] = Array(bent).map(func(q: Vector2) -> Array: return [q.x, q.y]) + [[bent[0].x, bent[0].y]]
	var r := Rect2(bent[0], Vector2.ZERO)
	for q in bent: r = r.expand(q)
	var side := {}  # whole cells inside answer without a polygon test (near_water runs for every shaped point and water vertex)
	for i in bent.size():
		var ca := _gc(bent[i])
		var cb := _gc(bent[(i + 1) % bent.size()])
		for c in [ca, cb, Vector2i(ca.x, cb.y), Vector2i(cb.x, ca.y)]: side[c] = 2  # an edge (~3 m) spans its ends' cells, or clips a corner cell
	for x in range(floori(r.position.x / GCELL), floori(r.end.x / GCELL) + 1):
		for y in range(floori(r.position.y / GCELL), floori(r.end.y / GCELL) + 1):
			var c := Vector2i(x, y)
			if not side.has(c) and WorldGenerator.in_poly((Vector2(c) + Vector2(.5, .5)) * GCELL, bent): side[c] = 1
	(wpolys if wk >= 0 else isles).append([bent, r, side, {}])
	for i in bent.size():
		var k := (i + 1) % bent.size()
		_add(water, bent[i], bent[k], [bent[i], bent[k], 0.0, blev[i], blev[k]], 30.0)  # wide reach: inside a river area the nearest edge may be far
	if wk < 0: return
	for x in range(floori(r.position.x / GCELL), floori(r.end.x / GCELL) + 1):  # farther in than that (a wide river area, a lake's middle):
		for y in range(floori(r.position.y / GCELL), floori(r.end.y / GCELL) + 1):  # the cell's nearest edge. Without, the water there lay on the ground
			var c := Vector2i(x, y)
			var m := (Vector2(c) + Vector2(.5, .5)) * GCELL
			if water.has(c) or not WorldGenerator.in_poly(m, bent): continue
			var best := 0
			var bd := INF
			for i in bent.size():
				var d := Geometry2D.get_closest_point_to_segment(m, bent[i], bent[(i + 1) % bent.size()]).distance_squared_to(m)
				if d < bd:
					bd = d
					best = i
			var k := (best + 1) % bent.size()
			water[c] = [[bent[best], bent[k], 0.0, blev[best], blev[k]]]


func flow_segs(o: Vector2) -> Array:  # [a, b, half width, speed m/s] of each stretch of river and stream, a to b downstream (OSM's order), moved by o: WorldView's flow grid
	var out := []
	for L in water_lines:  # a slow ~0.3 m/s in the flat, faster where the level falls (rapids ~1 m/s); streams run a little quicker
		var p: PackedVector2Array = L[0]
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			if l > .01: out.append([p[i] + o, p[i + 1] + o, L[1], clampf((.3 if L[1] >= RIVER_HW else .45) + 40.0 * (L[2][i] - L[2][i + 1]) / l, .2, 1.4)])
	return out


# [signed distance to the water's edge (negative in the water), water surface there], or [] away from water
# a river's or stream's half width at a point of its line: narrowed under a bridge so the water passes between the abutments
# (terrain ABUT_IN reaches in under each end), back to full width 16 m away
func water_hw(c: Vector2, hw: float) -> float:
	var w := hw
	for bs in bridge_spans:
		var d := Geometry2D.get_closest_point_to_segment(c, bs[0], bs[1]).distance_to(c)
		if d < 16.0: w = minf(w, lerpf(minf(hw, bs[2]), hw, smoothstep(5.0, 16.0, d)))
	return w


func in_water_area(p: Vector2) -> bool:  # inside a lake or a mapped river area (OSM's water polygons)
	for wp in isles: if _in_wpoly(p, wp): return false
	for wp in wpolys: if _in_wpoly(p, wp): return true
	return false


func _in_wpoly(p: Vector2, wp: Array) -> bool:
	var st: int = wp[2].get(_gc(p), 0)
	if st != 2: return st == 1
	var c := Vector2i((p / SHORE).floor())  # where a shore passes, the same again in smaller cells, as they are asked for
	if not wp[3].has(c):
		var box := Rect2(Vector2(c) * SHORE, Vector2.ONE * SHORE).grow(.1)
		var crossed: bool = water.get(_gc(p), []).any(func(s: Array) -> bool: return s[2] == 0.0 and box.intersects(Rect2(s[0], Vector2.ZERO).expand(s[1]).grow(.01)))
		wp[3][c] = 2 if crossed else int(WorldGenerator.in_poly(box.get_center(), wp[0]))
	return wp[3][c] == 1 or (wp[3][c] == 2 and WorldGenerator.in_poly(p, wp[0]))


func near_water(p: Vector2) -> Array:
	var best := INF
	var surf := 0.0
	var cell := _gc(p)
	for s in water.get(cell, []):
		var c := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d: float = p.distance_to(c)
		if s[2] > 0:
			if d - s[2] * 1.31 >= best: continue  # too far off to win at its widest (wobble), so spare working out how wide it is
			d -= (water_hw(c, s[2]) if s[5] else s[2]) * wobble(c + org, signf((s[1] - s[0]).cross(p - c)))
		if d < best:
			best = d
			surf = lerpf(s[3], s[4], c.distance_to(s[0]) / maxf(s[0].distance_to(s[1]), .01))
	if best == INF: return []
	for wp in wpolys:
		if wp[2].has(cell) and _in_wpoly(p, wp): best = -absf(best)
	for wp in isles:
		if wp[2].has(cell) and _in_wpoly(p, wp): best = absf(best)
	return [best, surf]


# how loud running water is here, 0..1, for the river's sound (main.gd): rivers and streams by their width, louder and heard farther
# the wider (a stream ~0.6 from 50 m, a river 1 from 150 m), swelling as the square of the nearness; lakes and pools are still.
# near_water would not do: it only knows water within a bank's width
func water_sound(p: Vector2) -> float:
	var best := 0.0
	# Each stretch reaches one half width to its bank and SOUND_REACH more beyond it. Count it once, even on a bend across many shore cells.
	for s: Array in sound_cells.get(Vector2i((p / SOUND_CELL).floor()), []):
		var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1])) - s[2]
		best = maxf(best, sqrt(s[2] / RIVER_HW) * pow(clampf(1 - maxf(d, 0) / (s[2] * SOUND_REACH), 0, 1), 2))
	return best


# ---------- a town's ground ----------
# The 1 m model keeps every kerb, parked car and heap of snow of the day it was flown, and a town read as lumpy (Jönköping, the owner, 2027-01-01). So among the
# houses the heights are evened out to what a ~20 m model would tell, and laid ground (car parks, yards, squares, a city's middle) to the slope it has as a whole.
# Steps stay steps: a height counts less the further it is from the point's own, so quays and retaining walls are not smeared into slopes.
const TOWN_R := 3  # grid points each way
const LAID_R := 4
const STEP_H := 1.5  # metres: heights this far apart hardly count together
const HOUSES := 50.0  # so near a house counts towards a town; it takes three or so

func even_town(D: Dictionary, in_city: Callable) -> void:  # before shape(): all the rest builds on these heights
	var half: float = D.height.get("half", -x0)
	var near := PackedFloat32Array()  # how many houses are close by
	near.resize(n * n)
	var r := ceili(HOUSES / step)
	for c: Vector2 in D.get("b0", D.b.map(func(b: Array) -> Vector2: return Vector2(b[1][0][0], b[1][0][1]))):
		var o := ((c - Vector2(x0, x0)) / step).round()
		for j in range(maxi(int(o.y) - r, 0), mini(int(o.y) + r + 1, n)):
			for i in range(maxi(int(o.x) - r, 0), mini(int(o.x) + r + 1, n)):
				near[j * n + i] += maxf(0.0, 1.0 - Vector2(i - o.x, j - o.y).length() / r)
	var laid := PackedInt32Array()  # which laid surface a point is on, 0 for none
	laid.resize(n * n)
	if in_city.is_valid():
		for j in n: for i in n: if near[j * n + i] > 0.0 and in_city.call(Vector2(x0 + i * step, x0 + j * step)): laid[j * n + i] = 1
	var nr := 1
	for e: Array in D.areas:
		if e[0] not in PAVED: continue
		nr += 1
		for k in _points_in(WorldGenerator.pts(e[1])): laid[k] = nr
	var wet := PackedByteArray()  # the water's own level is left alone, and says nothing of the land's
	wet.resize(n * n)
	for raw: Array in D.water: for k in _points_in(WorldGenerator.pts(raw)): wet[k] = 1
	var free := func(i: int, j: int) -> float:  # none at the sides, where the next square has to come to the same
		return 1.0 - smoothstep(half - 80.0, half - 35.0, maxf(absf(x0 + i * step), absf(x0 + j * step)))
	for along: int in [1, n]:  # a blur each way
		var was := h.duplicate()
		for j in range(TOWN_R, n - TOWN_R):
			for i in range(TOWN_R, n - TOWN_R):
				var k := j * n + i
				if near[k] < 1.0 or wet[k]: continue
				var at := was[k]
				var sum := at
				var all := 1.0
				for d in range(-TOWN_R, TOWN_R + 1):
					var o := k + d * along
					if d == 0 or wet[o]: continue
					var u := (was[o] - at) / STEP_H
					var w := exp(-u * u - d * d * .125)
					sum += was[o] * w
					all += w
				h[k] = lerpf(at, sum / all, smoothstep(1.0, 2.5, near[k]) * free.call(i, j))
	var was := h.duplicate()
	for j in range(LAID_R, n - LAID_R):
		for i in range(LAID_R, n - LAID_R):
			var k := j * n + i
			if wet[k]: continue
			var id := laid[k]
			if id < 2: for o: int in [k - 1, k + 1, k - n, k + n, k - n - 1, k - n + 1, k + n - 1, k + n + 1]: id = maxi(id, laid[o])  # and the points round it: its edge lies between the two
			if id == 0: continue
			# the plane through the same surface's points about it, by least squares
			var at := was[k]
			var S := PackedFloat64Array([1e-9, 0, 0, 0, 0, 0, 0, 0, 0])  # w, wx, wy, wxx, wxy, wyy, wh, wxh, wyh
			for y in range(-LAID_R, LAID_R + 1):
				for x in range(-LAID_R, LAID_R + 1):
					var o := k + y * n + x
					if laid[o] != id: continue
					var v := was[o] - at
					var w := exp(-v * v / (STEP_H * STEP_H))
					S[0] += w; S[1] += w * x; S[2] += w * y; S[3] += w * x * x; S[4] += w * x * y; S[5] += w * y * y
					S[6] += w * v; S[7] += w * x * v; S[8] += w * y * v
			if S[0] < 1.0: continue
			var mx := S[1] / S[0]
			var my := S[2] / S[0]
			var xx := S[3] / S[0] - mx * mx + .1  # .1: a strip one point wide is level across
			var yy := S[5] / S[0] - my * my + .1
			var xy := S[4] / S[0] - mx * my
			var xh := S[7] / S[0] - mx * S[6] / S[0]
			var yh := S[8] / S[0] - my * S[6] / S[0]
			var det := xx * yy - xy * xy
			h[k] = at + (S[6] / S[0] - mx * (xh * yy - yh * xy) / det - my * (yh * xx - xh * xy) / det) * free.call(i, j)


func _points_in(p: PackedVector2Array) -> PackedInt32Array:  # the grid's points inside an outline, row by row
	var out := PackedInt32Array()
	var box := Rect2(p[0], Vector2.ZERO)
	for q in p: box = box.expand(q)
	for j in range(maxi(ceili((box.position.y - x0) / step), 0), mini(floori((box.end.y - x0) / step) + 1, n)):
		var z := x0 + j * step
		var cut := []
		for i in p.size():
			var a := p[i - 1]
			var b := p[i]
			if (a.y > z) != (b.y > z): cut.append((a.x + (z - a.y) / (b.y - a.y) * (b.x - a.x) - x0) / step)
		cut.sort()
		for c in range(0, cut.size() - 1, 2): for i in range(maxi(ceili(cut[c]), 0), mini(floori(cut[c + 1]) + 1, n)): out.append(j * n + i)
	return out


# ---------- roads ----------
const ROAD_SHOULDER := 3.0  # most the verge takes to blend back into the ground
const GRIP := 3.0  # the ground's 2.5 m triangles reach this far: what a corner of one outside the road stands on, the road's edge leans to

func _roads(D: Dictionary) -> void:
	var at := {}  # a way's end, in decimetres -> the ways that end there
	var way := {}  # index in D.r -> its points
	for wi in D.r.size():
		var e: Array = D.r[wi]
		if not graded(e) or (e.size() > 3 and e[3] == "tunnel"): continue
		if e[1].size() < 2: continue
		way[wi] = WorldGenerator.pts(e[1])
		for q: Vector2 in [way[wi][0], way[wi][-1]]: at.get_or_add(Vector2i((q * 10.0).round()), []).append(wi)
	var used := {}
	for rank in ROAD_CLASSES.size():
		for wi: int in way:
			if used.has(wi) or D.r[wi][0] != ROAD_CLASSES.keys()[rank]: continue
			used[wi] = true
			var run := [[wi, way[wi]]]  # OSM breaks a road into many ways: put together again, or it would follow the ground at each break
			for back in [true, false]:
				while true:
					var last: PackedVector2Array = run[0 if back else -1][1]
					var end := last[0] if back else last[-1]
					var dir := (end - last[1 if back else -2]).normalized()
					var best := []
					var on := .5
					for o: int in at[Vector2i((end * 10.0).round())]:
						if used.has(o) or D.r[o][0] != D.r[wi][0]: continue
						var q: PackedVector2Array = way[o].duplicate()
						if (q[0].distance_to(end) < .1) == back: q.reverse()
						var d := dir.dot((q[-2] - q[-1]).normalized() if back else (q[1] - q[0]).normalized())
						if d > on: on = d; best = [o, q]
					if best.is_empty(): break
					used[best[0]] = true
					if back: run.push_front(best)
					else: run.append(best)
			_grade(D, run, rank * 100000 + wi)


const UNDER_RUN := 60.0  # this near an underpass a road keeps to the ground, which the ramp is dug from
const UNDER_BY := 1.5  # this far below a bridge's banks a road passes under it; less, and they meet
static func _apart(a: float, b: float) -> float: return smoothstep(UNDER_BY, 2.0 * UNDER_BY, absf(a - b))  # 1: one road goes over the other
const LEVELS := 3.0  # metres between a road's levels
const SEAM_RUN := 27.0  # at a square's side a road's level and slope are the ground's over this far each way: the next square knows that much too, and comes to the same

func _grade(D: Dictionary, run: Array, order: int) -> void:  # one road's own even line: as near the ground as it comes without following its bumps
	var p := PackedVector2Array()
	var s := PackedFloat32Array()
	var bridges := []  # [from, to] along it, and the lower of the two banks it stands on
	for w: Array in run:
		var from := s[-1] if s else 0.0
		for q: Vector2 in w[1]:
			s.append(s[-1] + p[-1].distance_to(q) if p else 0.0)
			p.append(q)
		if D.r[w[0]].size() > 3 and D.r[w[0]][3] == "bridge":
			var q: PackedVector2Array = w[1]
			bridges.append([from - 6.0, s[-1] + 6.0, minf(blurred(q[0] + q[1].direction_to(q[0]) * 12.0, 2.0), blurred(q[-1] + q[-2].direction_to(q[-1]) * 12.0, 2.0))])
	var n := maxi(3, ceili(s[-1] / LEVELS) + 1)
	var h := s[-1] / (n - 1)
	var spot := func(x: float) -> Vector2:
		var k := clampi(s.bsearch(x), 1, s.size() - 1)
		return p[k - 1].lerp(p[k], clampf((x - s[k - 1]) / maxf(s[k] - s[k - 1], .001), 0.0, 1.0))
	var walk: bool = D.r[run[0][0]][0] in ["footway", "path"]
	var half := WorldGenerator.width(D.r[run[0][0]]) / 2
	var f := PackedFloat64Array()
	var w := PackedFloat64Array()  # how much each counts
	for i in n:
		var x := i * h
		var q: Vector2 = spot.call(x)
		var big := near_road(q)
		var rail := near_rail(q)
		var over: bool = bridges.any(func(b: Array) -> bool: return x > b[0] and x < b[1])
		var above: bool = big and bridges.any(func(b: Array) -> bool: return x > b[0] and x < b[1] and big[1] < b[2] - UNDER_BY)  # or the bridge's ends were pulled down to the road it goes over, by up to 5 m
		if big and big[0] <= 0.0 and not above: f.append(big[1]); w.append(1e6)  # on a bigger road, or one already laid
		elif rail and rail[0] <= RAIL_HALF and not over: f.append(rail[1]); w.append(1e6)  # a level crossing
		else:
			var dips := tunnels.any(func(t: Array) -> bool: return (t[1] == "road" or walk) and Geometry2D.get_closest_point_to_segment(q, t[0][0], t[0][-1]).distance_to(q) < UNDER_RUN)
			f.append(blurred(q, 9.0 if dips else ROAD_BLUR))  # with the banks of the real cutting it comes to about where the ramp starts
			w.append(0.0 if over else 1e4 if dips else 1.0)
			if walk or over or dips: continue
			var across: Vector2 = (spot.call(x + 1.0) - spot.call(x - 1.0)).orthogonal().normalized() * half
			for rim: Vector2 in [q + across, q - across]:  # close beside another road (a road's other carriageway, or a street by a main road): at its level, or one leans over to the other
				var twin := near_road(rim)
				if twin.is_empty(): continue
				var near := 1e4 * (1.0 - smoothstep(0.0, ROAD_SHOULDER + GRIP if twin[2] / 100000 == order / 100000 else GRIP, twin[0])) * (1.0 - _apart(twin[1], f[i]))  # or a ramp under a bridge climbs up to the road on it
				f[i] = (f[i] * w[i] + twin[1] * near) / (w[i] + near)
				w[i] += near
	for i in p.size() - 1:
		var a := maxf(absf(p[i].x), absf(p[i].y)) - edge
		var b := maxf(absf(p[i + 1].x), absf(p[i + 1].y)) - edge
		if a * b >= 0.0: continue
		var c := lerpf(s[i], s[i + 1], a / (a - b))
		var reach := minf(SEAM_RUN, minf(c, s[-1] - c))
		if reach < 6.0: continue
		var mean := 0.0
		var slope := 0.0
		var sq := 0.0
		for k in range(-9, 10):
			var x := k / 9.0 * reach
			var g := blurred(spot.call(c + x), ROAD_BLUR)
			mean += g / 19.0
			slope += g * x
			sq += x * x
		for k in range(maxi(0, floori((c - 6.0) / h)), mini(n, ceili((c + 6.0) / h) + 1)):
			f[k] = mean + slope / sq * (k * h - c)
			w[k] = 1e6
	if w.count(0.0) > n - 2: w.fill(1.0)
	var g := even(f, w, pow(ROAD_CLASSES[D.r[run[0][0]][0]] / (TAU * h), 4))
	var along := 0.0
	for o in run.size():
		var one: Array = run[o]
		var e: Array = D.r[one[0]]
		var hw: float = WorldGenerator.width(e) / 2 + WorldGenerator.shoulder(e)
		for i in one[1].size() - 1:
			var a: Vector2 = one[1][i]
			var b: Vector2 = one[1][i + 1]
			var l := a.distance_to(b)
			var parts := maxi(1, ceili(l / LEVELS))
			for k in parts if e.size() < 4 or e[3] != "bridge" else 0:
				var lv := []
				for j in [k, k + 1]:
					var x: float = (along + l * j / parts) / h
					var t := clampi(int(x), 0, n - 2)
					lv.append(lerpf(g[t], g[t + 1], x - t))
				var c := a.lerp(b, float(k) / parts)
				var d := a.lerp(b, float(k + 1) / parts)
				var seg := [c, d, lv[0], lv[1], hw, order]
				for j: int in [o - 1, o + 1]:  # up to a bridge it ends straight across: round, it lay over a road that passes under close by
					if j < 0 or j == run.size() or D.r[run[j][0]].size() < 4 or D.r[run[j][0]][3] != "bridge": continue
					if j < o and one[1][0].distance_to(c) < hw: seg.append([one[1][0], one[1][1].direction_to(one[1][0])])
					if j > o and one[1][-1].distance_to(d) < hw: seg.append([one[1][-1], one[1][-2].direction_to(one[1][-1])])
				_add(road_segs, c, d, seg, hw + ROAD_SHOULDER + GRIP, NEAR)
			along += l


# The evenest line near f: least squares, w how much each point counts and k how much a bend costs (Whittaker's smoother). Two passes over a five-wide band.
static func even(f: PackedFloat64Array, w: PackedFloat64Array, k: float) -> PackedFloat64Array:
	var n := f.size()
	var d := w.duplicate()  # the band: on the middle, one and two to the right
	var e := PackedFloat64Array(); e.resize(n + 2)
	var c := PackedFloat64Array(); c.resize(n + 2)
	for i in n - 2:
		d[i] += k; d[i + 1] += 4.0 * k; d[i + 2] += k
		e[i] -= 2.0 * k; e[i + 1] -= 2.0 * k
		c[i] += k
	var g := PackedFloat64Array(); g.resize(n + 2)
	for i in n: g[i] = w[i] * f[i]
	for i in n:
		var a := e[i] / d[i]
		var b := c[i] / d[i]
		if i + 1 < n: d[i + 1] -= a * e[i]; e[i + 1] -= a * c[i]; g[i + 1] -= a * g[i]
		if i + 2 < n: d[i + 2] -= b * c[i]; g[i + 2] -= b * g[i]
	for i in range(n - 1, -1, -1): g[i] = (g[i] - e[i] * g[i + 1] - c[i] * g[i + 2]) / d[i]
	return g


# A bridge stands on its roads, not in the valley (D-008). The water's channel and the banks lower the ground at a bridge's end, and the roads used to
# follow the valley down to it and the deck with them. Now each end is held at the higher of the road's own level there and a straight line between the
# two roads' levels ABUT_LEN further out, and the road climbs to it over ABUT_LEN on an embankment, so the deck stands level with the roads on both sides.
const ABUT_LEN := 24.0
const ABUT_IN := 4.0  # the abutment reaches this far in under the deck's end, so every ground vertex round the end is at the deck's level
# (with 2.5 m cells the ground used to slope into the valley within the last cell, and the road met the deck up to 0.8 m below it)
const PATH_ABUT := 5.0  # ABUT_LEN for a path's footbridge, which lies on its banks: a road's embankment filled the stream under it
const ABUT_SIDE := 4.0  # lookup reach for the embankment's side slopes
func abut(e: Array) -> Array:  # [length of a bridge's embankment, how far it reaches in under the deck: for a path no more than a ground cell's diagonal]
	return [PATH_ABUT, step / F * 1.45] if e[0] == "path" and step / F < 2 else [ABUT_LEN, ABUT_IN]  # the towns' 2.5 m cells cannot hold it: steps up to 45 cm at the decks' ends


# Boardwalks and footbridges that meet out over the water (Jönköping: Munksjön, Rocksjön) each had a bank of its own there, an islet under every joint.
# They are split where they meet, and the decks run from shore to shore.
func _meeting_bridges(R: Array) -> Array:
	var on := func(e: Array) -> bool: return e.size() > 3 and e[3] == "bridge" and e[0] in WALKS and e[1].size() > 1
	var met := {}
	for e: Array in R: if on.call(e): for q in e[1]: met[Vector2(q[0], q[1])] = met.get(Vector2(q[0], q[1]), 0) + 1
	var out := []
	for e: Array in R:
		if not on.call(e): out.append(e); continue
		var from := 0
		for i in range(1, e[1].size()):
			var q := Vector2(e[1][i][0], e[1][i][1])
			if met[q] > 1: bridge_mid[q] = 0.0
			if met[q] < 2 and i < e[1].size() - 1: continue
			out.append([e[0], e[1].slice(from, i + 1)] + e.slice(2))
			from = i
		if met[Vector2(e[1][0][0], e[1][0][1])] > 1: bridge_mid[Vector2(e[1][0][0], e[1][0][1])] = 0.0
	return out


func _mid_levels(D: Dictionary) -> void:  # evenly from the shores' levels, by how far off each is
	var to := {}
	for e: Array in D.r:
		if e.size() < 4 or e[3] != "bridge": continue
		var p := WorldGenerator.pts(e[1])
		for k in 2:
			var q := p[0] if k else p[-1]
			if bridge_mid.has(q): to.get_or_add(q, []).append([p[-1] if k else p[0], 1.0 / maxf(WorldGenerator._length(p), .1)])
	var shore := {}
	for l: Array in to.values(): for t: Array in l: if not bridge_mid.has(t[0]): shore[t[0]] = shaped(t[0])
	for q: Vector2 in bridge_mid: bridge_mid[q] = shore.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxf(shore.size(), 1)
	for _it in 300:
		for q: Vector2 in to:
			var sum := 0.0
			var all := 0.0
			for t: Array in to[q]: sum += t[1] * shore.get(t[0], bridge_mid.get(t[0], 0.0)); all += t[1]
			bridge_mid[q] = sum / all


func _bridges(D: Dictionary) -> void:
	for e in D.r:
		if e.size() < 4 or e[3] != "bridge": continue
		var p := WorldGenerator.pts(e[1])
		if p.size() < 2: continue
		bridge_lines.append(p)
		var hw: float = WorldGenerator.width(e) / 2 + WorldGenerator.shoulder(e) + 1.5  # the crest: the way and a shoulder
		var ab := abut(e)
		var q := [p[0], p[p.size() - 1]]
		var d := [(p[0] - p[1]).normalized(), (p[p.size() - 1] - p[p.size() - 2]).normalized()]
		var far := []  # the road's level ab[0] beyond each end
		var own := []  # and at the end itself
		for k in 2:
			var rf := near_road(q[k] + d[k] * ab[0])
			far.append(rf[1] if rf.size() and rf[0] <= 0 else blurred(q[k] + d[k] * ab[0], 2.0))
			var ro := near_road(q[k])
			own.append(ro[1] if ro.size() and ro[0] <= 0 else blurred(q[k] + d[k] * 6.0, 2.0))
		var span: float = q[0].distance_to(q[1]) + 2 * ab[0]
		for k in 2:
			if bridge_mid.has(q[k]): continue  # no bank out in the water
			var line := lerpf(far[0], far[1], (ab[0] if k == 0 else span - ab[0]) / span)
			_add(bridge_ends, q[k] - d[k] * ab[1], q[k] + d[k] * ab[0], [q[k], d[k], own[k] if graded(e) else maxf(own[k], line), hw, far[k], ab], hw + ABUT_SIDE)


# [distance beyond the road's verge (<= 0 on it), its level there], or [] away from roads. Where roads overlap the biggest one's counts, or a drive would make
# a bump in it; the smaller one goes over into its level just before it.
func near_road(p: Vector2, below := INF) -> Array:  # [how far outside its edge, its level, its order], or []; below: only roads lower than that
	var on := 1 << 30  # the biggest road p lies on, how far inside its edge, and its level
	var ond := 0.0
	var onf := 0.0
	var by := 1 << 30  # the biggest it lies beside
	var byd := 0.0
	var byf := 0.0
	var best := INF  # the nearest
	var f := 0.0
	var o := 0
	for s in road_segs.get(Vector2i((p / NEAR).floor()), []):
		var c := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d: float = p.distance_to(c) - s[4]
		if d > ROAD_SHOULDER + GRIP or (d > 0.0 and d >= best and s[5] > by): continue
		if s.size() > 6 and range(6, s.size()).any(func(i: int) -> bool: return (p - s[i][0]).dot(s[i][1]) > .01): continue
		var lv := lerpf(s[2], s[3], c.distance_to(s[0]) / maxf(s[0].distance_to(s[1]), .01))
		if lv > below: continue
		if d <= 0.0:
			if s[5] < on or (s[5] == on and d < ond): on = s[5]; ond = d; onf = lv
		elif s[5] < by or (s[5] == by and d < byd): by = s[5]; byd = d; byf = lv
		if d < best: best = d; f = lv; o = s[5]
	if on < 1 << 30: return [ond, lerpf(byf, onf, maxf(smoothstep(0.0, ROAD_SHOULDER + GRIP, byd), _apart(byf, onf))) if by < on else onf, on]
	return [best, f, o] if best < INF else []


# ---------- railway ----------
static func one_track(raw: Array) -> Array:  # the map breaks a track at every bridge: joined end to end, or a 14 m bridge got a level of its own, down in the road's cutting (Nybro)
	# shortcut: where three ends meet (a switch) they stay apart, each with its own level there. Pair the two that run straight on when a step shows at one
	var out := raw.map(func(r: Array) -> PackedVector2Array: return WorldGenerator.pts(r))
	var ends := {}  # point -> how many tracks end there
	for p: PackedVector2Array in out: for q: Vector2 in [p[0], p[-1]]: ends[q] = ends.get(q, 0) + 1
	var i := 0
	while i < out.size():
		var a: PackedVector2Array = out[i].duplicate()
		var on := -1
		for k in range(i + 1, out.size()):
			var b: PackedVector2Array = out[k]
			for turn in 4:  # any end to any end: a as it lies with b's start last
				if turn == 2: a.reverse()
				b.reverse()
				if a[-1] == b[0] and ends[b[0]] == 2 and a[-2].direction_to(a[-1]).dot(b[0].direction_to(b[1])) > .7: on = k; break
			if on > 0: a.append_array(b.slice(1)); break
		if on < 0: i += 1; continue
		out[i] = a
		out.remove_at(on)
	return out


func _rail(D: Dictionary) -> void:
	for src: PackedVector2Array in one_track(D.rail):
		var p := PackedVector2Array([src[0]])  # resampled every ~4 m
		for i in src.size() - 1:
			var k := maxi(1, ceili(src[i].distance_to(src[i + 1]) / 4))
			for s in k: p.append(src[i].lerp(src[i + 1], float(s + 1) / k))
		var s := PackedFloat32Array([0.0])
		for i in range(1, p.size()): s.append(s[i - 1] + p[i].distance_to(p[i - 1]))
		var g := PackedFloat32Array()
		for q in p: g.append(h0(q.x, q.y))
		var f := PackedFloat32Array()  # a railway is smooth: the ground averaged over ±76 m
		for i in p.size():
			var sum := 0.0
			var cnt := 0
			for k in range(maxi(0, i - 19), mini(p.size(), i + 20)):
				sum += g[k]
				cnt += 1
			f.append(sum / cnt)
		for t in tunnels:  # lift it over each underpass, with a steady gradient either side
			var a: Vector2 = t[0][0] - t[3] * (RAIL_REACH + 6)
			var b: Vector2 = t[0][t[0].size() - 1] + t[3] * (RAIL_REACH + 6)
			for i in p.size():
				if Geometry2D.get_closest_point_to_segment(p[i], a, b).distance_to(p[i]) > t[2]: continue
				var need: float = g[i] + RAIL_LIFT
				for k in p.size(): f[k] = maxf(f[k], need - GRADE * absf(s[k] - s[i]))
		rails.append({p = p, f = f})
		for i in p.size() - 1: _add(rail_segs, p[i], p[i + 1], [p[i], p[i + 1], f[i], f[i + 1]], RAIL_REACH)


# [distance to the track centre, formation height there], or [] away from the railway
func near_rail(p: Vector2) -> Array:
	var best := INF
	var f := 0.0
	for s in rail_segs.get(_gc(p), []):
		var c := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d := p.distance_to(c)
		if d < best:
			best = d
			f = lerpf(s[2], s[3], c.distance_to(s[0]) / maxf(s[0].distance_to(s[1]), .01))
	return [best, f] if best < RAIL_REACH else []
