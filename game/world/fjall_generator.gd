# Sälka: the Kungsleden tile above the tree line (data/salka.json). Same plain-data output as WorldGenerator, which it extends for
# the mesh helpers, the terrain shaping, the water and the footbridges; the rest is its own: ground by altitude, slope and wet,
# a coarse ring of far mountains, the STF huts, the trail with its cairns, dwarf birch, willow and boulders. No streets, plots,
# cars or lamps. Status: Experiment, like the rest of game/; the world model is still a hypothesis, so this stays one concrete place.
class_name FjallGenerator
extends WorldGenerator

var near := 1200.0  # half width of the measured tile (tools/build_world.py)
var base_masl := 0.0
var far := []  # the coarse rings, inner first: x0, step, n, dm
var rings := []  # the rings as drawn (crags and seams included), inner first: x0, st, n, H, outer half width, hole half width (-1: none)
var origin := Vector2.ZERO  # this tile's centre in the place's metres (data area.origin): noise that runs across a seam reads place metres


var force_f := 4

func build(D: Dictionary) -> Dictionary:
	_lap("")
	base_masl = D.height.base_masl
	far = D.get("far", [])
	var o: Array = D.area.get("origin", [0, 0])
	origin = Vector2(o[0], o[1])
	terrain = Terrain.new(D.height)
	near = D.height.get("half", -terrain.x0)  # the grid reaches a little past the tile (tools/build_world.py MARGIN)
	water_col = Color("#3e6670")  # clear fjäll water: muted blue-green, greener and lighter over the stones of the shallows
	water_shallow = Color("#5e8072")
	water_edge = Color("#9aa284")
	water_mirror = .12  # clear: you see into it at your feet, the sky toward the far bank
	terrain.F = force_f  # 1.5 m round water: a 2-3 m stream needs cells narrower than itself, or a cell's corners on both banks lift its middle out of the water
	if D.height.get("src", "") != "lm": _sharpen()  # measured 1 m ground has its own crags; the rings still get them
	terrain.shape(D)
	_lap("shape terrain")
	cover = D.get("cover", {})
	prng.seed = 20261207
	_index_roads(D.r)
	_band(D.r)
	_huts(D.b)
	_trail(D.r)
	_lap("huts, trail")
	var R: Array = D.r
	D.r = []  # the street code would draw the paths as roads; from it we only want the water
	_roads(D)
	D.r = R
	_lap("water")
	_mat_grid()
	_turf_edges()
	_ground(D)
	var g: Dictionary = out.meshes.back()  # the grid reaches 30 m past the tile (MARGIN): that strip is the neighbour's or the far ring's, drawn twice it hides the trail
	var kept := _clip_tris([g.verts, g.cols], func(q: Vector3) -> bool: return absf(q.x) <= near and absf(q.z) <= near)
	g.verts = kept[0]
	g.cols = kept[1]
	g.ground = true
	_lap("ground")
	_far_ground()
	_lap("far rings")
	_scrub()
	_lap("scrub")
	_boulders()
	_lap("boulders")
	_cairns(R)
	_boards(R)
	_pois(D.poi)
	_life()
	_spawn(R)
	_lap("cairns, boards, life")
	_clear_ways()
	_clip()
	_lap("clear ways, clip")
	for cls in geo: out.meshes.append({cls = cls, verts = geo[cls][0], cols = geo[cls][1]})
	_near_meshes()
	out.meshes.append_array(mat_meshes)
	_skirt()
	return out


# ---------- the tile's edge ----------
# Each tile draws only what stands on its own square (a triangle by its middle, an instance by its origin, a wall by either end): paths, water
# and banks that the data carries past the edge belong to the neighbour, which draws its own
func _clip() -> void:
	var keep := func(q: Vector3) -> bool: return absf(q.x) <= near and absf(q.z) <= near
	for cls in geo: geo[cls] = _clip_tris(geo[cls], keep)
	for c in near_geo: near_geo[c] = _clip_tris(near_geo[c], keep)
	for g in out.inst:
		var xs: Array[Transform3D] = []
		var cs := PackedColorArray()
		for i in g.xforms.size():
			if keep.call(g.xforms[i].origin):
				xs.append(g.xforms[i])
				cs.append(g.cols[i])
		g.xforms = xs
		g.cols = cs
	out.inst = out.inst.filter(func(g: Dictionary) -> bool: return not g.xforms.is_empty())
	out.walls = out.walls.filter(func(w: Array) -> bool: return keep.call(Vector3(w[0].x, 0, w[0].y)) or keep.call(Vector3(w[1].x, 0, w[1].y)))


static func _clip_tris(vc: Array, keep: Callable) -> Array:
	var v: PackedVector3Array = vc[0]
	var c: PackedColorArray = vc[1]
	var ov := PackedVector3Array()
	var oc := PackedColorArray()
	for i in range(0, v.size(), 3):
		if not keep.call((v[i] + v[i + 1] + v[i + 2]) / 3): continue
		ov.append_array(v.slice(i, i + 3))
		oc.append_array(c.slice(i, i + 3))
	return [ov, oc]


# a curtain hanging 40 m down from the tile's edge: where the neighbour is the coarse far ring (every 30 m, this grid every 6 m) or the
# neighbour's water and banks are shaped differently, no gap shows through
func _skirt() -> void:
	var v := PackedVector3Array()
	var st := terrain.step
	var m := roundi(2 * near / st)
	var edge := []
	for s in m: edge.append(Vector2(-near + s * st, -near))
	for s in m: edge.append(Vector2(near, -near + s * st))
	for s in m: edge.append(Vector2(near - s * st, near))
	for s in m: edge.append(Vector2(-near, near - s * st))
	for q in edge.size():
		var a: Vector2 = edge[q]
		var b: Vector2 = edge[(q + 1) % edge.size()]
		var ya := height(a.x, a.y)
		var yb := height(b.x, b.y)
		v.append_array([Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(b.x, yb - 40, b.y), Vector3(a.x, ya, a.y), Vector3(b.x, yb - 40, b.y), Vector3(a.x, ya - 40, a.y)])
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(Color("#5e5c58"))
	out.meshes.append({cls = GRASS, verts = v, cols = c})


# ---------- ground ----------
static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


# Crags: what the 30 m height model smooths away. Mostly ridged noise (1 - |2n - 1| makes crests) blended with plain noise (rounded knolls): the
# Scandinavian fjäll are worn-down massifs, not Alpine needles. Octaves from 600 m down, scaled by altitude so the valley floor stays as
# measured; a ring only takes the octaves its grid can show (two grid steps per wavelength)
static func _crag(x: float, z: float, alt: float, step: float, strength := 1.0) -> float:
	var e := _smooth(930, 1400, alt)
	if e <= 0: return 0.0
	var sum := 0.0
	var lam := 600.0
	var amp := 210.0
	for k in 5:
		if lam >= 2 * step:
			var nv := _vn(x / lam + k * 7.3, z / lam - k * 3.1, 20 + k)
			var r := 1.0 - absf(2 * nv - 1)
			sum += (.65 * r * r + .35 * nv - .39) * amp
		lam *= .45
		amp *= .5
	return sum * e * strength


func _sharpen() -> void:  # the tile's own heights get the crags too, so the rings meet it
	for j in terrain.n:
		for i in terrain.n:
			var k := j * terrain.n + i
			terrain.h[k] += _crag(terrain.x0 + i * terrain.step, terrain.x0 + j * terrain.step, base_masl + terrain.h[k], 60.0, .6)  # the 2 m model has the small shapes; only the big octaves are added


# the ground colour from altitude (m a.s.l.), slope (rise over run) and wetness (0..1); alpha is how much the season's grass tint may take over
# (world.gdshader): rock keeps its own colour all year
func _alpine(x: float, z: float, alt: float, slope: float, wet: float, facing := 0.0, gravel := 0.0, step := 0.0) -> Color:
	x += origin.x  # place metres: the patches run on across a seam
	z += origin.y
	# step: the ground grid's spacing, for the far rings (#53). An octave whose period is under twice the step cannot be sampled, only aliased
	# into a different colour per triangle, which shimmers as the view moves: it settles at its mean instead (0 = the near tiles, untouched).
	var r1 := 1.0 - _smooth(22.0, 45.0, step)
	var r2 := 1.0 - _smooth(8.5, 17.0, step)
	var r3 := 1.0 - _smooth(4.5, 9.0, step)
	var n1r := _vn(x / 45, z / 45, 1)
	var n2r := _vn(x / 17, z / 17, 2)
	var n3r := _vn(x / 9, z / 9, 3)
	var n1 := n1r if r1 >= 1.0 else lerpf(.5, n1r, r1)
	var n2 := n2r if r2 >= 1.0 else lerpf(.5, n2r, r2)
	var n3 := n3r if r3 >= 1.0 else lerpf(.5, n3r, r3)
	# the two thresholded terms keep their average strength rather than their value at the mean (.57 and .62 give smooth()'s expectation over value noise)
	var brown_n := n2r if r2 >= 1.0 else lerpf(.57, n2r, r2)
	var lichen_n := n1r * .5 + n3r * .5 if minf(r1, r3) >= 1.0 else lerpf(.62, n1r * .5 + n3r * .5, minf(r1, r3))
	var c := Color("#947e56").lerp(Color("#7e8452"), clampf(n1 + .25 * _smooth(850, 1150, alt), 0, 1))  # heath and dwarf birch
	c = c.lerp(Color("#a08648"), _smooth(.45, .75, brown_n) * .8)  # dry brown patches
	c = c.lerp(Color("#6e8654"), wet * .85)  # sedge and moss where it is wet
	c = c.lerp(Color("#b4b09a"), _smooth(.55, .85, lichen_n) * _smooth(950, 1150, alt) * .5 * (1 - wet))  # reindeer lichen on the drier high ground
	var scree := _smooth(1.2, 2.2, slope) * _smooth(1100, 1300, alt)
	c = c.lerp(Color("#6c7270").lerp(Color("#5c6260"), n3), scree * .7)  # dark schist and amphibolite (Lantmäteriet's 2024 orthophoto of Sälka)
	var rock := _smooth(1.7, 2.8, slope) * _smooth(1100, 1300, alt) + _smooth(1350, 1600, alt) * .6
	rock = clampf(rock, 0, 1) * (.75 + .25 * n2)
	c = c.lerp(Color("#52595a").lerp(Color("#3e4446"), n3), rock)
	c = c.lerp(Color("#a8a08a").lerp(Color("#8e8878"), n3), clampf(gravel, 0, 1) * (.55 + .45 * n2))  # bare gravel on knolls and river banks
	var snow := _smooth(0, 1, (_smooth(1200, 1550, alt - 200 * facing + (n1 - .5) * 320) + _smooth(1800, 2050, alt) * .5) * _smooth(1.1, .5, slope) * (.4 + 1.0 * n2 * n3) - .22)  # summer snow: scattered patches in north-facing hollows; the orthophoto of mid-July shows 1-2 % snow
	c = c.lerp(Color("#eaf0f6"), snow)
	c.a = clampf(1.0 - rock * .85 - scree * .4 - gravel * .5, .1, 1.0) * (1 - snow)
	return c


func _ground_colour(x: float, z: float, _tint: Array) -> Color:
	var d := terrain.step
	var sx := (terrain.h0(x + d, z) - terrain.h0(x - d, z)) / (2 * d)
	var sz := (terrain.h0(x, z + d) - terrain.h0(x, z - d)) / (2 * d)
	var slope := Vector2(sx, sz).length()
	var wet := 0.0
	var w := terrain.near_water(Vector2(x, z))
	if w.size(): wet = clampf(1.0 - maxf(w[0], 0.0) / 28.0, 0, 1)
	var alt := base_masl + terrain.h0(x, z)
	var k := cover_at(x, z)
	if cover.is_empty(): wet = maxf(wet, _smooth(.1, .03, slope) * _smooth(870, 790, alt) * _smooth(.45, .7, _vn((x + origin.x) / 60, (z + origin.y) / 60, 4)) * .8)  # flat low ground holds water
	elif k >= 200 and k < 300: wet = maxf(wet, .85)  # NMD's mires and wet ground
	var curv := (terrain.h0(x + d, z) + terrain.h0(x - d, z) + terrain.h0(x, z + d) + terrain.h0(x, z - d) - 4 * terrain.h0(x, z)) / (d * d)
	var gravel := _smooth(.012, .07, -curv) * .8 * (1 - wet)  # knoll tops dry out
	if w.size() and w[0] > -1 and w[0] < 9: gravel = maxf(gravel, (1 - w[0] / 9) * .7)  # a gravel bank along the water
	if k == 411: gravel = maxf(gravel, .85)  # open ground without vegetation: boulder fields, bare gravel
	var c := _alpine(x, z, alt, slope, wet, clampf(sz / maxf(slope, .01), -1, 1), gravel)
	if w.size() and w[0] > -1 and w[0] < 9:  # the bank along the water: sand and earth by stretch, not the knolls' grey gravel
		var bank := Color("#8a6a46").lerp(Color("#c4a472"), _smooth(.4, .65, _vn((x + origin.x) / 7, (z + origin.y) / 7, 5)))
		c = Color(c.lerp(bank, 1.0 - _smooth(3.0, 9.0, w[0])), c.a)
	if k == 412 or k == 413: return Color("#eaf0f6", 0.0)  # glacier, lasting snowfield
	if k >= 4231 and k <= 4233: c = Color(c.lerp(Color("#868a4e"), .45), c.a)  # grass heath
	elif (k >= 4211 and k <= 4213) or k == 23 or k == 43 or k == 230: c = Color(c.lerp(Color("#5e6a3a"), .4), c.a)  # willow and birch scrub, low mountain birch
	return Color(c.lerp(Color("#56602f"), _smooth(.1, .5, _mat_at(x, z)) * .55), c.a)  # under and beyond the dwarf birch carpet (_scrub): its colour far off


# the rings beyond the measured tile: each its own coarse grid with the cells inside the previous one left out, the seam taking the inner
# ring's height; the inner edge drops a skirt so no gap shows where two resolutions meet. The crags give the rings the tile's sharp look.
# A ring from Lantmäteriet's model (src "lm", the first) is measured like the tiles, so it gets no crags and no hole: it is cut into
# meshes per tile square (chunk), and WorldView leaves out those under a loaded tile; the tiles' own edges meet its points exactly
func _far_ground() -> void:
	var inner := near
	var prev: Dictionary = {}
	for ring in far:
		var n := int(ring.n)
		var x0 := float(ring.x0)
		var st := float(ring.step)
		var H := PackedFloat32Array()
		for v in ring.dm: H.append(v / 10.0)
		var lm: bool = ring.get("src", "") == "lm"
		var edge := inner if not lm else -1.0  # no hole
		var below := func(x: float, z: float) -> float:  # the ground the seam must meet
			if prev.is_empty(): return terrain.h0(x, z)
			var gx := clampf((x - prev.x0) / prev.st, 0, prev.n - 1.001)
			var gz := clampf((z - prev.x0) / prev.st, 0, prev.n - 1.001)
			var i := int(gx)
			var j := int(gz)
			var P: PackedFloat32Array = prev.H
			var fx := gx - i
			var fz := gz - j
			return lerpf(lerpf(P[j * prev.n + i], P[j * prev.n + i + 1], fx), lerpf(P[(j + 1) * prev.n + i], P[(j + 1) * prev.n + i + 1], fx), fz)
		var at := func(i: int, j: int) -> Vector3:
			var x := x0 + i * st
			var z := x0 + j * st
			var y: float = H[j * n + i]
			if lm: return Vector3(x, y, z)
			if maxf(absf(x), absf(z)) <= edge + .1: y = below.call(x, z)
			else: y += _crag(x, z, base_masl + y, st, .7 if st <= 30 else 1.0) - 1.2
			return Vector3(x, y, z)
		var col := func(p: Vector3, i: int, j: int) -> Color:
			var sx := (H[j * n + mini(i + 1, n - 1)] - H[j * n + maxi(i - 1, 0)]) / (2 * st)
			var sz := (H[mini(j + 1, n - 1) * n + i] - H[maxi(j - 1, 0) * n + i]) / (2 * st)
			var sl := Vector2(sx, sz).length()
			return _alpine(p.x, p.z, base_masl + p.y, sl * 1.0, 0.0, clampf(sz / maxf(sl, .01), -1, 1), 0.0, st)  # crags make it steeper than the smoothed grid says
		var gp := PackedVector3Array()  # each grid point once: a point is a corner of up to six triangles
		var gc := PackedColorArray()
		for j in n:
			for i in n:
				var p: Vector3 = at.call(i, j)
				gp.append(p)
				gc.append(col.call(p, i, j))
		var chunks := {}  # tile square -> [verts, colours]; one square for a ring with a hole
		var k := int(edge / st) if edge > 0 else 0
		var c0 := n / 2 - k
		var c1 := n / 2 + k
		for j in n - 1:
			for i in n - 1:
				if i >= c0 and i < c1 and j >= c0 and j < c1: continue
				var key := Vector2i(floori((x0 + (i + .5) * st + near) / (2 * near)), floori((x0 + (j + .5) * st + near) / (2 * near))) if lm else Vector2i(1 << 20, 0)
				if not chunks.has(key): chunks[key] = [PackedVector3Array(), PackedColorArray()]
				var q := j * n + i
				for idx in [q, q + 1, q + n + 1, q, q + n + 1, q + n]:
					chunks[key][0].append(gp[idx])
					chunks[key][1].append(gc[idx])
		for key in chunks:
			var mesh := {cls = GRASS, verts = chunks[key][0], cols = chunks[key][1], ring = true}  # ring: WorldView lifts the tiles, never these
			if lm: mesh.chunk = key
			out.meshes.append(mesh)
		if not lm:  # a hole has an inner edge; the lm ring has none, the tiles hang their own skirts
			var sv := PackedVector3Array()  # the skirt round the inner edge
			var sc := PackedColorArray()
			var m := int(2 * edge / st)
			var ring_pts := []
			for s in m + 1: ring_pts.append(Vector2(-edge + s * st, -edge))
			for s in m + 1: ring_pts.append(Vector2(edge, -edge + s * st))
			for s in m + 1: ring_pts.append(Vector2(edge - s * st, edge))
			for s in m + 1: ring_pts.append(Vector2(-edge, edge - s * st))
			for q in ring_pts.size():
				if q % (m + 1) == m: continue
				var a2: Vector2 = ring_pts[q]
				var b2: Vector2 = ring_pts[q + 1]
				var ya: float = below.call(a2.x, a2.y)
				var yb: float = below.call(b2.x, b2.y)
				for p in [Vector3(a2.x, ya, a2.y), Vector3(b2.x, yb, b2.y), Vector3(b2.x, yb - 80, b2.y), Vector3(a2.x, ya, a2.y), Vector3(b2.x, yb - 80, b2.y), Vector3(a2.x, ya - 80, a2.y)]:
					sv.append(p)
					sc.append(Color("#5e5c58"))
			out.meshes.append({cls = GRASS, verts = sv, cols = sc, ring = true})
		var Hc := PackedFloat32Array()  # the heights this ring's outer neighbour must meet: the ring as drawn, crags included
		Hc.resize(H.size())
		for q in n * n: Hc[q] = gp[q].y
		prev = {x0 = x0, st = st, n = n, H = Hc}
		rings.append({x0 = x0, st = st, n = n, H = Hc, outer = -x0, hole = edge})
		inner = -x0


# the far rings' ground as drawn at p (place metres), NAN past them. On a ring's edge, out says which side is meant: a tile's open side
# meets the ring beyond it (WorldView._lift)
func far_height(p: Vector2, out := Vector2.ZERO) -> float:
	var q := p - origin
	var r := maxf(absf(q.x + out.x * .5), absf(q.y + out.y * .5))
	for R in rings:
		if r > R.outer or r < R.hole: continue
		var n: int = R.n
		var gx := clampf((q.x - R.x0) / R.st, 0, n - 1.001)
		var gz := clampf((q.y - R.x0) / R.st, 0, n - 1.001)
		var i := int(gx)
		var j := int(gz)
		var fx := gx - i
		var fz := gz - j
		var H: PackedFloat32Array = R.H
		var k := j * n + i
		if fx >= fz: return H[k] + fx * (H[k + 1] - H[k]) + fz * (H[k + n + 1] - H[k + 1])  # the ring's two triangles per cell, split corner to corner
		return H[k] + fz * (H[k + n] - H[k]) + fx * (H[k + n + 1] - H[k + n])
	return NAN


# ---------- huts ----------
func _huts(B: Array) -> void:
	for e in B:
		var poly := pts(e[1])
		if poly.size() > 1 and poly[0] == poly[poly.size() - 1]: poly.remove_at(poly.size() - 1)
		if poly.size() < 3: continue
		var A := area(poly)
		out.solids.append(poly)
		var r := Rect2(poly[0], Vector2.ZERO)
		for q in poly: r = r.expand(q)
		for c in _cells(r.grow(3)):
			if not solid_grid.has(c): solid_grid[c] = []
			solid_grid[c].append(out.solids.size() - 1)
		var u := Vector2.RIGHT  # the longest edge gives the axis; the hut is its bounding rectangle in that frame
		var best := 0.0
		for i in poly.size():
			var d := poly[(i + 1) % poly.size()] - poly[i]
			if d.length() > best:
				best = d.length()
				u = d / d.length()
		var v := Vector2(-u.y, u.x)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in poly:
			lo = Vector2(minf(lo.x, q.dot(u)), minf(lo.y, q.dot(v)))
			hi = Vector2(maxf(hi.x, q.dot(u)), maxf(hi.y, q.dot(v)))
		var L := hi.x - lo.x
		var W := hi.y - lo.y
		var mid := u * (lo.x + hi.x) / 2 + v * (lo.y + hi.y) / 2
		if L < W:  # the long side lies along u
			var t := u
			u = v
			v = -t
			var tl := L
			L = W
			W = tl
		_hut(mid, u, v, L, W, A, e[0] == "alpine_hut")


func _hut(c: Vector2, u: Vector2, v: Vector2, L: float, W: float, A: float, is_main: bool) -> void:
	var low := INF
	var high := -INF
	for s in [-1, 1]:
		for t in [-1, 1]:
			var q: Vector2 = c + u * s * L / 2 + v * t * W / 2
			low = minf(low, height(q.x, q.y))
			high = maxf(high, height(q.x, q.y))
	var tarred := _hash(c.x, c.y, 1) < .25 and not is_main  # most of the huts are Falu red; some are tarred brown
	var col := Color("#4a3426") if tarred else Color("#8a3a30").lerp(Color("#7a2e28"), _hash(c.x, c.y, 2))
	var fc := {col = col, cls = "wood", y = high, low = low - .3, plinth = .4, found = Color("#6a6862"), trim = Color("#e8e4da"), door = Color("#3a4a3a") if is_main else Color("#4a3a2a")}
	var win := A >= 14
	var G2 := func(s: float, t: float) -> Vector2: return c + u * s + v * t
	var P := func(s: float, t: float, y: float) -> Vector3: return Vector3(c.x + u.x * s + v.x * t, y + high, c.y + u.y * s + v.y * t)
	var hl := L / 2
	var hw := W / 2
	var h := FH  # _wall draws one storey of FH
	open_wins.clear()
	_wall(G2.call(-hl, -hw), G2.call(hl, -hw), 1, fc, win, c.x, c.y, win)
	_wall(G2.call(hl, hw), G2.call(-hl, hw), 1, fc, win, c.x, c.y)
	_wall(G2.call(hl, -hw), G2.call(hl, hw), 1, fc, win and W > 4, c.x, c.y)
	_wall(G2.call(-hl, hw), G2.call(-hl, -hw), 1, fc, win and W > 4, c.x, c.y)
	if win: _rooms([G2.call(-hl, -hw), G2.call(hl, -hw), G2.call(hl, hw), G2.call(-hl, hw)], high, c.x, c.y)
	var rise := W / 2 * .42
	var roof := Color("#3a3a3e") if tarred else Color("#2e3236")
	for s in [-hl, hl]: tri(WOOD, col, [P.call(s, -hw, h), P.call(s, hw, h), P.call(s, 0, h + rise)])
	var o := .4
	for sd in [-1, 1]:
		quad(ROOF, roof, P.call(-hl - .3, sd * (hw + o), h - o * .42), P.call(hl + .3, sd * (hw + o), h - o * .42), P.call(hl + .3, 0, h + rise), P.call(-hl - .3, 0, h + rise))
	for s in [-hl - .3, hl + .3]:
		for sd in [-1, 1]:
			var r0: Vector3 = P.call(s, sd * (hw + o), h - o * .42)
			var r1: Vector3 = P.call(s, 0, h + rise)
			quad(SOLID, fc.trim, r0, r1, r1 - Vector3(0, .14, 0), r0 - Vector3(0, .14, 0))
	if win and A > 40:  # a stove pipe
		var q: Vector2 = G2.call(hl * .3, 0)
		tri(SOLID, Color("#2a2c30"), Array(MeshKit.cbox(.28, 1.2, .28, Vector3(q.x, high + h + rise + .1, q.y))))
	if win:  # door step: a plank tread and a stone in front of the door bay
		var nb := maxi(1, roundi(L / 3))
		var s0 := -hl + (nb / 2 + .5) * L / nb
		var dp: Vector2 = G2.call(s0, -hw)
		var dt := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(-v.x, 0, -v.y)), Vector3(dp.x, high, dp.y))
		_box(WOOD, Color("#6a5238"), dt, [-.8, .8, -.1, .08, 0, .8])
		_box(SOLID, Color("#6a6862"), dt, [-.6, .6, -.5, -.1, .15, .55])


# ---------- trail ----------
const TIMBER := [Vector2(12.7, -89.1)]  # middles, in place metres, of the bridges that are high timber ones (the owner's knowledge, 2026-12-22): Sälka's nearest from the north
func _trail(R: Array) -> void:
	for wi in R.size():
		var e: Array = R[wi]
		var p := pts(e[1])
		if _is_bridge(e):
			_footbridge(p, TIMBER.any(func(q: Vector2) -> bool: return q.distance_to((p[0] + p[-1]) / 2 + origin) < 5.0))
			for i in p.size() - 1: _mark_planks(p[i], p[i + 1])
		else: _path(wi, p, Color(0.69, 0.6, 0.41, 0.0) if e[2] == "unpaved" else Color(0.63, 0.55, 0.4, 0.0))
	inst(MeshKit.boulder(1, true), trail_stones, func(it: Array, _i: int) -> Transform3D:
		var sc: float = it[2]
		return Transform3D(Basis(Vector3.UP, _hash(it[0], it[1], 41) * 6.283).scaled(Vector3(sc * 1.3, sc * .65, sc)), Vector3(it[0], .02, it[1])),
		func(it) -> Color: return _rock_colour(_rock_at(it[0], it[1]), int(_hash(it[0], it[1], 42) * 3), _hash(it[0], it[1], 43))).far = 120.0


var turf := []  # along each side of the paths, every metre: [the path's edge, unit vector out from it, depth, the path's colour, width of the worn slope, width of the grass slope]; [] between runs
var trail_stones := []  # [x, z, size]: stones trodden into the path and rocks at its edge

# a worn path: each edge wanders on its own (0.25-1.1 m, ragged, from a centre line that itself drifts a little), the soil goes lighter where
# it is gravelly, stones lie in it and rocks at its sides. Noise along the arc length and _hash, so the random streams do not move
func _path(wi: int, p: PackedVector2Array, col: Color) -> void:
	var at := func(q: Vector2) -> Vector3: return Vector3(q.x, height(q.x, q.y) + .04, q.y)
	var gravel := Color(.76, .71, .6, 0.0)
	var s0 := 0.0  # arc length at the start of the segment
	var total := 0.0
	for i in p.size() - 1: total += p[i].distance_to(p[i + 1])
	var prev := []
	var sides := [[], []]
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		var l := a.distance_to(b)
		if l < .01: continue
		var u := (b - a) / l
		var n := Vector2(-u.y, u.x)
		var k := maxi(1, ceili(l / .7))
		for j in k + (1 if i == p.size() - 2 else 0):
			var s := s0 + l * j / k
			var c := a + u * (l * j / k)
			var free := minf(_smooth(1, 9, s), _smooth(1, 9, total - s)) * _smooth(.5, .3, _wetness(c.x, c.y))  # it winds, but not off its ends (bridges, forks) nor off the duckboards
			c += n * ((_vn(s / 13, wi * 7.1, 30) - .5) * 1.8 + (_vn(s / 4.5, wi * 2.3, 47) - .5) * .7) * free
			var hl := .25 + .75 * _vn(s / 5, wi * 3.3, 31) * _vn(s / 19, wi * 5.7, 32) + (_hash(c.x, c.y, 44) - .5) * .2  # the last term: a ragged edge
			var hr := .25 + .75 * _vn(s / 6, wi * 4.1, 33) * _vn(s / 23, wi * 6.3, 34) + (_hash(c.x, c.y, 45) - .5) * .2
			var cur := [c + n * hl, c - n * hr, col.lerp(gravel, _smooth(.5, .8, _vn(s / 9, wi * 2.9, 35)))]
			if prev.size(): quad(GRASS, cur[2], at.call(prev[0]), at.call(cur[0]), at.call(cur[1]), at.call(prev[1]))
			prev = cur
			var worn := _worn(wi, c)
			for sd in 2:  # each side on its own: here a hand's depth, there nothing
				var depth := .13 * _smooth(.3, .8, _vn(s / 6, wi * 5.3 + sd * 40, 46)) * worn
				sides[sd].append([cur[sd], n if sd == 0 else -n, depth, cur[2], .25 + .6 * _vn(s / 1.7, wi * 3.9 + sd * 40, 48), .7 + 1.1 * _vn(s / 3.1, wi * 6.7 + sd * 40, 49)])
			var hv := _hash(c.x, c.y, 36)
			if hv < .24:  # a stone in the tread
				var q: Vector2 = c + n * (_hash(c.x, c.y, 37) - .5) * (hl + hr) * .9
				trail_stones.append([q.x, q.y, .1 + _hash(c.x, c.y, 38) * .15])
			elif hv > .95:  # a rock at the side
				var sd := 1.0 if _hash(c.x, c.y, 39) < .5 else -1.0
				var r := .25 + pow(_hash(c.x, c.y, 40), 2) * .6
				var q: Vector2 = c + n * sd * ((hl if sd > 0 else hr) + r * .8)
				trail_stones.append([q.x, q.y, r])
				if r > .35: block(q, q, r)
		s0 += l
	for side in sides: turf.append_array(side + [[]])


func _worn(wi: int, q: Vector2) -> float:  # 0..1: how much of its depth a path has here: none at a bridge, in the water or where another path joins
	var k := 1.0
	var w := terrain.near_water(q)
	if w.size(): k = _smooth(1.0, 3.0, w[0])
	for s in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
		if s[3] != wi: k = minf(k, _smooth(1.5, 3.0, seg_dist(q, s[0], s[1])))
	return k


# thousands of feet have worn the paths into the ground: along each side the soil climbs softly into a low edge of turf, which slopes out into the
# grass. The ground's own cells (6 m) are far too wide to dig a path into, so its edges rise up to 13 cm instead
func _turf_edges() -> void:
	if not geo.has(GRASS): geo[GRASS] = [PackedVector3Array(), PackedColorArray()]
	var strip := func(a: Array, b: Array) -> void:  # a, b: [inner point, its colour, outer point, its colour] at two places along the path
		for v in [a[0], b[0], b[2], a[0], b[2], a[2]]: geo[GRASS][0].append(v)
		for c in [a[1], b[1], b[3], a[1], b[3], a[3]]: geo[GRASS][1].append(c)
	var was := []
	for t in turf:
		if t.is_empty() or t[2] < .012 or maxf(absf(t[0].x), absf(t[0].y)) > near:
			was = []
			continue
		var crest: Vector2 = t[0] + t[1] * t[4]
		var o: Vector2 = crest + t[1] * t[5]
		var g := _ground_colour(crest.x, crest.y, [])
		var now := [[_on(t[0] - t[1] * .12, .045), t[3], _on(crest, .04 + t[2]), g], [_on(crest, .04 + t[2]), g, _on(o, -.05), _ground_colour(o.x, o.y, [])]]
		if was: for k in 2: strip.call(was[k], now[k])
		was = now


# a cairn with a painted top stone every ~70 m along Kungsleden, a metre or so to the side
func _cairns(R: Array) -> void:
	var stones := []
	for e in R:
		if e.size() < 5 or e[4] != "Kungsleden" or _is_bridge(e): continue
		var p := pts(e[1])
		var carry := 35.0
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			var s := carry
			while s < l:
				var d := (p[i + 1] - p[i]) / l
				var q := p[i] + d * s + Vector2(-d.y, d.x) * (1.4 if (stones.size() % 2) else -1.4)
				if absf(q.x) < near and absf(q.y) < near and not _wet(q.x, q.y):
					stones.append([q.x, q.y])
					block(q, q, .5)
				s += 70.0
			carry = s - l
	var parts := []
	var n := 0
	for layer in [[7, .0, .42, .25], [6, .2, .31, .23], [4, .4, .2, .2], [3, .57, .1, .17]]:  # stones in a ring, height, the ring's radius, a stone's size
		for i in layer[0]:
			n += 1
			var a: float = TAU * i / layer[0] + layer[1] * 5.0
			var sz: float = layer[3] * (.85 + .4 * _hash(n, 0, 60))
			parts.append([MeshKit.boulder(n % 4, true), _m4(cos(a) * layer[2], layer[1] + .06, sin(a) * layer[2], sz * 1.15, sz * .75, sz, n * 2.4)])
	var at := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, _hash(it[0], it[1], 5) * 6), Vector3(it[0], 0, it[1]))
	inst(_merge(parts), stones, at, func(it) -> Color: return _rock_colour(_rock_at(it[0], it[1]), 0, .5))
	inst(MeshKit.xf(MeshKit.icosphere(true), Transform3D(Basis().scaled(Vector3(.17, .11, .17)), Vector3(0, .86, 0))), stones, at, func(_it) -> Color: return Color("#a83a2c"))


# duckboards (spänger) where the trail crosses wet ground: 55 cm of planks on two beams, a few cm above the moss
func _wetness(x: float, z: float) -> float:
	var w := terrain.near_water(Vector2(x, z))
	var wet := clampf(1.0 - maxf(w[0], 0.0) / 6.0, 0, 1) if w.size() else 0.0
	if not cover.is_empty(): return maxf(wet, 1.0 if cover_at(x, z) >= 200 and cover_at(x, z) < 300 else 0.0)  # NMD's wetland classes
	var flat := _smooth(.1, .03, _slope(x, z)) * _smooth(870, 790, base_masl + terrain.h0(x, z)) * _smooth(.45, .7, _vn((x + origin.x) / 60, (z + origin.y) / 60, 4))
	return maxf(wet, flat)


func _boards(R: Array) -> void:
	var made := 0
	for e in R:
		if _is_bridge(e): continue
		var p := pts(e[1])
		var run := []  # points of the current wet stretch, every 1.5 m
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			var s := 0.0
			while s <= l:
				var q := p[i].lerp(p[i + 1], s / maxf(l, .01))
				if absf(q.x) < near and absf(q.y) < near and _wetness(q.x, q.y) > .55: run.append(q)
				else:
					made += _board_run(run)
					run = []
				s += 1.5
		made += _board_run(run)
	print("duckboards: ", made, " m")


var plank_cells := {}  # 2 m cells that hold duckboards or a bridge, for the sound of the steps


func _mark_planks(a: Vector2, b: Vector2) -> void:
	var l := a.distance_to(b)
	var s := 0.0
	while s <= l:
		var q := a.lerp(b, s / maxf(l, .01))
		plank_cells[Vector2i(floori(q.x / 2.0), floori(q.y / 2.0))] = true
		s += 1.0


func ground_kind(x: float, z: float) -> String:
	if plank_cells.has(Vector2i(floori(x / 2.0), floori(z / 2.0))) and near_road(x, z, 1.2): return "boards"
	if _slope(x, z) > 1.0 or base_masl + terrain.h0(x, z) > 1350.0: return "rock"
	if near_road(x, z, 1.0) or _smooth(.012, .07, -(terrain.h0(x + 6, z) + terrain.h0(x - 6, z) + terrain.h0(x, z + 6) + terrain.h0(x, z - 6) - 4 * terrain.h0(x, z)) / 36.0) > .5: return "gravel"
	return "grass"


func _board_run(run: Array) -> int:
	if run.size() < 5: return 0  # under ~6 m: not worth planks
	for i in run.size() - 1: _mark_planks(run[i], run[i + 1])
	var n := 0
	for i in run.size() - 1:
		var a: Vector2 = run[i]
		var b: Vector2 = run[i + 1]
		var d := (b - a).normalized()
		var nv := Vector2(-d.y, d.x) * .28
		var y := .16
		for k in 3:  # three planks per 1.5 m step
			var c0 := a.lerp(b, k / 3.0)
			var c1 := a.lerp(b, (k + .85) / 3.0)
			var col := Color("#c8b078").lerp(Color("#a89060"), _hash(c0.x, c0.y, 12))
			quad(SOLID, col, _on(c0 + nv, y), _on(c1 + nv, y), _on(c1 - nv, y), _on(c0 - nv, y))
		for sd in [-1.0, 1.0]:  # side beams
			tri(SOLID, Color("#6a5238"), Array(MeshKit.bar(_on(a + nv * sd * .8, y - .06), _on(b + nv * sd * .8, y - .06), .09)))
		n += 1
	return int(run.size() * 1.5)


# ---------- the places OSM marks: picnic table, information board, tents on the camp sites ----------
func _pois(P: Array) -> void:
	var tents := []
	for q in P:
		var at := Vector2(q[2], q[3])
		if absf(at.x) > near or absf(at.y) > near: continue
		match q[0]:
			"camp_site":
				for k in 3:  # a few dome tents on the pitches round the point
					var a := _hash(at.x, at.y, 20 + k) * 6.283
					var r := 4.0 + _hash(at.x, at.y, 30 + k) * 6.0
					var t := at + Vector2(cos(a), sin(a)) * r
					if not near_road(t.x, t.y, 2.0) and not near_building(t.x, t.y, 3.0) and not _wet(t.x, t.y): tents.append([t.x, t.y, _hash(t.x, t.y, 21)]); block(t, t, 1.3)
			"picnic_site":
				var yaw := _hash(at.x, at.y, 22) * 3.14
				var tf := Transform3D(Basis(Vector3.UP, yaw), _on(at, 0))
				block(at, at, 1.0)
				_box(WOOD, Color("#a08658"), tf, [-.9, .9, .72, .78, -.4, .4])
				for sd in [-1.0, 1.0]:
					_box(WOOD, Color("#a08658"), tf, [-.9, .9, .42, .47, sd * .75 - .17, sd * .75 + .17])
					for sx in [-.7, .7]: _box(WOOD, Color("#6a5238"), tf, [sx - .04, sx + .04, 0, .72, sd * .15 - .04 + 0.0, sd * .15 + .04])
			"information":
				var tf2 := Transform3D(Basis(Vector3.UP, _hash(at.x, at.y, 23) * 6.283), _on(at, 0))
				var ax := tf2.basis.x * .7
				block(at - Vector2(ax.x, ax.z), at + Vector2(ax.x, ax.z), .1)
				for sx in [-.55, .55]: _box(WOOD, Color("#6a5238"), tf2, [sx - .06, sx + .06, 0, 1.9, -.06, .06])
				_box(WOOD, Color("#5a4630"), tf2, [-.75, .75, 1.0, 1.75, -.04, .04])
				_box(SOLID, Color("#e8e4da"), tf2, [-.6, .6, 1.12, 1.62, .04, .06])  # the notice
	var dome := MeshKit.xf(MeshKit.icosphere(), Transform3D(Basis().scaled(Vector3(1.0, .62, 1.0)), Vector3(0, 0, 0)))
	inst(dome, tents, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2] * 6.283).scaled(Vector3(1.05, 1.0, 1.7)), Vector3(it[0], .0, it[1])),
		func(it) -> Color: return Color(["#b88a5c", "#4e82d0", "#8a4c38", "#94a058", "#e0c08a"][int(it[2] * 5) % 5]))


# ---------- plants and stones ----------
func _slope(x: float, z: float) -> float:
	var d := terrain.step
	return Vector2(terrain.h0(x + d, z) - terrain.h0(x - d, z), terrain.h0(x, z + d) - terrain.h0(x, z - d)).length() / (2 * d)


static func _scrub_share(k: int) -> float:  # how much more or less scrub an NMD class carries than the heath; 1 without land cover
	if (k >= 4211 and k <= 4213) or k == 23 or k == 43 or k == 230 or k == 211 or k == 221: return 2.5  # bush heath, low birch, bushy mire
	if k == 411 or k == 412 or k == 413 or k == 61 or k == 62: return 0.0
	if k >= 4231 and k <= 4233: return .4  # grass heath
	return 1.0


# What grows where on a low-alpine valley floor (Tjäktjavagge, 800-950 m): dwarf birch and willow grow as low, continuous mats that follow the
# ground, knee-high, with ragged edges: in patches on sheltered ground (hollows, lee slopes, the foot of slopes), thinning out on wind-blown
# knolls and ridges where crowberry and lichen keep low; grey willow taller in belts along the streams. Drawn as a draped, lumpy carpet, not
# as bushes standing on the ground (Experiment, 2026-12-18; before: round clumps every ~17 m, nearly at random, which read as generic
# bushes). Past the carpet's range the ground carries its colour (`_ground_colour`). NMD 2018 calls nearly the whole tile "vegetated open
# ground", so the ground's shape decides. No random numbers: by place (_vn, _hash), so nothing else moves when it changes.
const MAT_CELL := 12.0  # the thicket field's grid; the carpet is drawn on a MAT_STEP grid inside the cells it reaches
const MAT_STEP := 3.0
const MAT_H := .55  # dwarf birch, metres at its thickest
const MAT_FROM := .5  # the field (times the ragged edge's noise) where a mat begins
const WILLOW_H := 1.1
const MAT_RANGE := 260.0  # drawn within this of a 64 m tile's middle
const BIRCH_A := Color(.30, .345, .19, .9)  # alpha .9: the shader draws it as a carpet, red in autumn (willow .92: yellow)
const BIRCH_B := Color(.37, .39, .2, .9)
const WILLOW_A := Color(.35, .4, .28, .92)  # about as bright as the birch: the season's leaf tint scales by brightness
const WILLOW_B := Color(.4, .44, .32, .92)
const MAT_EDGE := Color(.4, .4, .25, .9)
var mat_field := PackedFloat32Array()  # _thicket on the MAT_CELL grid from -near
var mat_n := 0
var mat_meshes := []


func _shelter(x: float, z: float) -> float:  # -1 on a knoll or ridge .. +1 in a hollow: the ground's curvature over 15 m (Sälka: 5-95 % -.015..+.013)
	var d := 15.0
	var c := (terrain.h0(x + d, z) + terrain.h0(x - d, z) + terrain.h0(x, z + d) + terrain.h0(x, z - d) - 4 * terrain.h0(x, z)) / (d * d)
	return clampf(c / .012, -1, 1)


func _thicket(x: float, z: float) -> float:  # 0..1: how thick the dwarf birch stands here, before its ragged edge
	var alt := base_masl + terrain.h0(x, z)
	var k := cover_at(x, z)
	var hab := _smooth(1150, 950, alt) * _smooth(.65, .3, _slope(x, z)) * _scrub_share(k) * (.1 + .9 * _smooth(-.6, .6, _shelter(x, z)))
	if hab <= 0: return 0.0
	if not cover.is_empty() and k >= 200 and k < 300: hab *= .3  # open mire: sedge and cottongrass
	var px := x + origin.x
	var pz := z + origin.y
	return hab * _smooth(.5, .72, _vn(px / 60, pz / 60, 31) * .6 + _vn(px / 20, pz / 20, 37) * .4)


func _mat_grid() -> void:  # before the ground: its colour reads the field
	mat_n = ceili(2 * near / MAT_CELL) + 1
	mat_field.resize(mat_n * mat_n)
	for j in mat_n:
		for i in mat_n: mat_field[j * mat_n + i] = _thicket(-near + i * MAT_CELL, -near + j * MAT_CELL)


func _mat_at(x: float, z: float) -> float:  # the field between its grid points
	if mat_n == 0: return 0.0
	var fx := clampf((x + near) / MAT_CELL, 0, mat_n - 1.001)
	var fz := clampf((z + near) / MAT_CELL, 0, mat_n - 1.001)
	var i := floori(fx)
	var j := floori(fz)
	fx -= i
	fz -= j
	var k := j * mat_n + i
	return lerpf(lerpf(mat_field[k], mat_field[k + 1], fx), lerpf(mat_field[k + mat_n], mat_field[k + mat_n + 1], fx), fz)


func _scrub() -> void:
	var sub := roundi(MAT_CELL / MAT_STEP)
	var tiles := {}  # 64 m tile -> [verts, colours]
	for j in mat_n - 1:
		for i in mat_n - 1:
			var k := j * mat_n + i
			var x0 := -near + i * MAT_CELL
			var z0 := -near + j * MAT_CELL
			var c := Vector2(x0, z0) + Vector2.ONE * MAT_CELL / 2
			var wc := terrain.near_water(c)
			var wet_near: bool = wc.size() > 0 and wc[0] < 13.0 and base_masl + terrain.h0(c.x, c.y) < 1050
			if maxf(maxf(mat_field[k], mat_field[k + 1]), maxf(mat_field[k + mat_n], mat_field[k + mat_n + 1])) < MAT_FROM / 1.25 and not wet_near: continue  # (.5 + rag): value noise seldom passes .75
			var tight := near_road(c.x, c.y, MAT_CELL) or near_building(c.x, c.y, MAT_CELL)  # the trail and the huts stay clear
			var vs := PackedVector3Array()
			var cs := PackedColorArray()
			var hs := PackedFloat32Array()
			for b in sub + 1:
				for a in sub + 1:
					var x := x0 + a * MAT_STEP
					var z := z0 + b * MAT_STEP
					var px := x + origin.x
					var pz := z + origin.y
					var t := lerpf(lerpf(mat_field[k], mat_field[k + 1], float(a) / sub), lerpf(mat_field[k + mat_n], mat_field[k + mat_n + 1], float(a) / sub), float(b) / sub)
					var h := 0.0
					var wl := 0.0
					var rag := .5
					var lump := .8
					if t * 1.25 >= MAT_FROM or wet_near:
						rag = _vn(px / 5, pz / 5, 38)
						lump = .3 + .7 * _hash(px, pz, 39)  # uneven at the grid's scale: hummocks, not a smooth quilt
						h = MAT_H * _smooth(MAT_FROM, MAT_FROM + .2, t * (.5 + rag)) * lump
					if wet_near:
						var w := terrain.near_water(Vector2(x, z))
						if w.size() and w[0] < .8: h = 0.0
						elif w.size(): wl = WILLOW_H * _smooth(.8, 2.0, w[0]) * _smooth(9.0, 3.0, w[0]) * _smooth(.35, .55, _vn(px / 25, pz / 25, 40) * (.6 + .8 * rag)) * lump
					if tight and (near_road(x, z, 1.2) or near_building(x, z, 2.0)):
						h = 0.0
						wl = 0.0
					var top := maxf(h, wl)
					hs.append(top)
					vs.append(Vector3(x, height(x, z) + (top if top > 0 else -.08), z))  # the edge sinks under the ground
					if top <= 0:
						cs.append(MAT_EDGE)
						continue
					var col := WILLOW_A.lerp(WILLOW_B, lump) if wl > h else BIRCH_A.lerp(BIRCH_B, rag)  # grey willow; dwarf birch
					cs.append(col.lerp(MAT_EDGE, _smooth(.25, 0.0, top)))  # lighter towards the edge, into the heath
			for b in sub:
				for a in sub:
					var q0 := b * (sub + 1) + a
					var q1 := q0 + 1
					var q3 := q0 + sub + 1
					var q2 := q3 + 1
					if hs[q0] <= 0 and hs[q1] <= 0 and hs[q2] <= 0 and hs[q3] <= 0: continue
					var tk := Vector2i(floori((x0 + a * MAT_STEP) / 64.0), floori((z0 + b * MAT_STEP) / 64.0))
					if not tiles.has(tk): tiles[tk] = [PackedVector3Array(), PackedColorArray()]
					var tl: Array = tiles[tk]
					for e in [q0, q1, q2, q0, q2, q3]:
						tl[0].append(vs[e])
						tl[1].append(cs[e])
	for tk in tiles: mat_meshes.append({cls = LEAF, verts = tiles[tk][0], cols = tiles[tk][1], near = MAT_RANGE})


const TRAIL_BAND := 200.0  # loose stones, cottongrass and flowers (seen within 45-90 m) only about this near the paths, where one walks
var band := {}  # 50 m cells within about TRAIL_BAND of a way (the segment's box, grown)


func _band(R: Array) -> void:
	for e in R:
		var p := pts(e[1])
		for i in p.size() - 1:
			var r := Rect2(p[i], Vector2.ZERO).expand(p[i + 1]).grow(TRAIL_BAND)
			for cx in range(floori(r.position.x / 50), floori(r.end.x / 50) + 1):
				for cz in range(floori(r.position.y / 50), floori(r.end.y / 50) + 1): band[Vector2i(cx, cz)] = true


func _boulders() -> void:  # glacial till: boulder fields in patches, a few big erratics, loose stones everywhere near
	var rocks := []
	var stones := []
	for i in roundi(30000 * near * near / 1150.0 / 1150.0):
		var x := (prng.randf() - .5) * 2 * near
		var z := (prng.randf() - .5) * 2 * near
		var alt := base_masl + terrain.h0(x, z)
		var field := _smooth(.56, .7, _vn((x + origin.x) / 38, (z + origin.y) / 38, 7))
		var keep := .05 + _smooth(.15, .6, _slope(x, z)) * .6 + _smooth(1000, 1200, alt) * .3 + field * 1.2 + (1.0 if cover_at(x, z) == 411 else 0.0)  # NMD's bare ground: boulder fields
		if prng.randf() > keep or near_road(x, z, 2.2) or near_building(x, z, 2.5): continue
		var w := terrain.near_water(Vector2(x, z))
		if w.size() and w[0] < .5: continue
		var s := .3 + pow(prng.randf(), 3) * 1.8 + (2.0 + prng.randf() * 2.5 if prng.randf() < .008 else 0.0)
		rocks.append([x, z, s])
		if s > .6: block(Vector2(x, z), Vector2(x, z), s * 1.1)  # smaller ones are stepped over
	for i in roundi(24000 * near * near / 450.0 / 450.0):  # over the tile as thick as round the huts before, kept within TRAIL_BAND of a way
		var x := (prng.randf() - .5) * 2 * near
		var z := (prng.randf() - .5) * 2 * near
		if not band.has(Vector2i(floori(x / 50), floori(z / 50))): continue
		var field := _smooth(.45, .65, _vn((x + origin.x) / 25, (z + origin.y) / 25, 8))
		if prng.randf() > .12 + field * .7 or near_road(x, z, 1.8) or near_building(x, z, 2.0): continue
		var w := terrain.near_water(Vector2(x, z))
		if w.size() and w[0] < .3: continue
		stones.append([x, z, .12 + prng.randf() * .25])
	for L in terrain.water_lines:  # stones along the banks in clusters, some half in the water, washed darker
		var p: PackedVector2Array = L[0]
		var hw: float = L[1]
		for i in p.size() - 1:
			var d := p[i + 1] - p[i]
			var l := d.length()
			var nrm := d.orthogonal() / maxf(l, .01)
			var t := 0.0
			while t < l:
				var c := p[i].lerp(p[i + 1], t / l)
				t += .8
				if maxf(absf(c.x), absf(c.y)) > near - 50 or prng.randf() > .2 + _smooth(.4, .7, _vn(c.x / 14, c.y / 14, 12)) * .8: continue
				var side := 1.0 if prng.randf() < .5 else -1.0
				var q := c + nrm * side * (terrain.water_hw(c, hw) * Terrain.wobble(c + terrain.org, side) + prng.randf_range(-.7, .9))
				if near_road(q.x, q.y, .8) or near_building(q.x, q.y, 2.0): continue
				var sz := .15 + pow(prng.randf(), 2.5) * .7
				(rocks if sz > .45 else stones).append([q.x, q.y, sz])
	var tilt := func(it: Array) -> Basis: return Basis(Vector3.UP, _hash(it[0], it[1], 9) * 6.283) * Basis(Vector3.RIGHT, (_hash(it[0], it[1], 10) - .5) * .5)
	for k in 4:
		var of_kind := func(it: Array) -> bool: return _rock_at(it[0], it[1]) == k
		var grey := func(_it) -> Color: return _rock_colour(k, prng.randi() % 3, prng.randf())
		var big := inst(MeshKit.boulder(k), rocks.filter(of_kind), func(it: Array, _i: int) -> Transform3D:
			var s: float = it[2]
			return Transform3D(tilt.call(it) * Basis.from_scale(Vector3(s * (1.0 + _hash(it[0], it[1], 11) * .5), s * .8, s)), Vector3(it[0], s * .1, it[1])), grey)
		if big:
			big.far = 450.0
			big.lod = MeshKit.boulder(k, true)
			big.lod_near = 90.0
		var small := inst(MeshKit.boulder(k, true), stones.filter(of_kind), func(it: Array, _i: int) -> Transform3D:
			var s: float = it[2]
			return Transform3D(tilt.call(it) * Basis.from_scale(Vector3(s * 1.3, s * .7, s)), Vector3(it[0], 0, it[1])), grey)
		if small: small.far = 90.0


# What a loose stone is made of: MeshKit.boulder's shapes and world.gdshader's rock(). The Kebnekaise massif is sheets of dolerite, with amphibolite, gneiss and
# schists round it (Frontiers in Earth Science 2024, 1426525; EGU23-13021); here belts of a few hundred metres, and a third carried in from elsewhere by the ice.
# shortcut: the belts are noise, not SGU's map; read its bedrock if where each rock lies should be true
const ROCK := 30.0  # colour alpha from here on: one of the rocks
func _rock_at(x: float, z: float) -> int:
	if _hash(x, z, 50) < .33: return int(_hash(x, z, 51) * 4)
	var n := _vn((x + origin.x) / 260, (z + origin.y) / 260, 14)
	return 1 if n < .38 else 0 if n < .55 else 2 if n < .68 else 3


func _rock_colour(kind: int, shade: int, n: float) -> Color:  # rgb: how light the stone is, its own colours are the shader's
	var c := _offset_l(Color(["#8c8f92", "#7a7d80", "#9a9da0"][shade]), (n - .5) * .1)
	c.a = ROCK + kind
	return c


# ---------- life: reindeer herds, cottongrass and flowers ----------
func _reindeer_shape() -> PackedVector3Array:  # grazing, facing +z, ~1.2 m long
	var ico := MeshKit.icosphere(true)
	var parts := [[ico, _m4(0, .85, 0, .26, .27, .62, 0)], [ico, _m4(0, .62, .95, .09, .1, .2, 0)], [ico, _m4(0, .95, -.55, .12, .14, .12, 0)]]
	var bars := [[Vector3(0, .98, .4), Vector3(0, .66, .85), .13]]  # neck dips to the grass
	for sx in [-.14, .14]:
		for sz in [-.4, .4]: bars.append([Vector3(sx, .75, sz), Vector3(sx, 0, sz + (.04 if sz > 0 else -.04)), .07])
		bars.append([Vector3(sx * .6, .72, .98), Vector3(sx * 2.2, 1.0, .9), .035])  # antlers
		bars.append([Vector3(sx * 2.2, 1.0, .9), Vector3(sx * 3.0, 1.2, .75), .03])
	var v := _merge(parts)
	for b in bars: v.append_array(MeshKit.bar(b[0], b[1], b[2]))
	return v


func _life() -> void:
	var seeds := []
	for i in 900:
		var x := (prng.randf() - .5) * 2 * 1000
		var z := (prng.randf() - .5) * 2 * 1000
		var alt := base_masl + terrain.h0(x, z)
		if alt > 880 and alt < 1250 and _slope(x, z) < .45 and not _wet(x, z) and not near_road(x, z, 120.0) and not near_building(x, z, 150.0): seeds.append(Vector2(x, z))
	var herd := []
	seeds.sort_custom(func(a: Vector2, b: Vector2) -> bool: return _hash(a.x, a.y, 61) < _hash(b.x, b.y, 61))  # shuffled by place: shuffle() drew from the global random numbers, so the herds moved every start
	for q in seeds.slice(0, 9):
		var yaw := prng.randf() * 6.283
		for k in 4 + prng.randi() % 6:
			var a := prng.randf() * 6.283
			var r := prng.randf() * 14.0
			var at: Vector2 = q + Vector2(cos(a), sin(a)) * r
			if not _wet(at.x, at.y): herd.append([at.x, at.y, yaw + (prng.randf() - .5) * 1.2, .9 + prng.randf() * .25, prng.randf()])
	inst(_reindeer_shape(), herd, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]).scaled(Vector3.ONE * it[3]), Vector3(it[0], 0, it[1])),
		func(it) -> Color: return Color(["#7a6a58", "#6a5c4c", "#8a7c68", "#a49a88"][int(it[4] * 4) % 4])).far = 700.0
	var cotton := []  # fjällull where it is wet: white tufts on thin stems
	var flowers := []
	for i in roundi(40000 * near * near / 400.0 / 400.0):
		var x := (prng.randf() - .5) * 2 * near
		var z := (prng.randf() - .5) * 2 * near
		if not band.has(Vector2i(floori(x / 50), floori(z / 50))): continue
		var wet := _wetness(x, z)
		var alt := base_masl + terrain.h0(x, z)
		if near_road(x, z, .5) or near_building(x, z, 2.0): continue
		if wet > .3 and prng.randf() < wet * .5: cotton.append([x, z, .7 + prng.randf() * .6])
		elif alt < 1250 and _slope(x, z) < .6 and prng.randf() < .05 * _smooth(.4, .7, _vn((x + origin.x) / 14, (z + origin.y) / 14, 12)) * 4: flowers.append([x, z, prng.randf()])
	var tuft := MeshKit.xf(MeshKit.icosphere(true), _m4(0, .28, 0, .05, .06, .05, 0))
	var gc := inst(tuft, cotton, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis.from_scale(Vector3.ONE * it[2]), Vector3(it[0], 0, it[1])), func(_it) -> Color: return Color("#eeeadc"))
	gc.far = 70.0
	gc.tile = 32.0  # in 128 m tiles a short range is measured to a middle up to 90 m off: you stood among flowers that were not drawn
	var bloom := MeshKit.xf(MeshKit.icosphere(true), _m4(0, .08, 0, .05, .035, .05, 0))
	var gf := inst(bloom, flowers, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis.from_scale(Vector3.ONE * (.8 + it[2] * .6)), Vector3(it[0], 0, it[1])),
		func(it) -> Color: return Color(["#e0c030", "#e8e4da", "#9a6ab8", "#d8d040", "#c86a8a"][int(it[2] * 5) % 5]))
	gf.far = 45.0
	gf.tile = 32.0


# ---------- where you start ----------
func _spawn(R: Array) -> void:  # on Kungsleden north of the huts, walking south towards them, ~250 m out
	for e in R:
		if e.size() < 5 or e[4] != "Kungsleden": continue
		var p := pts(e[1])
		if p.size() < 5 or p[0].y > -300: continue
		for i in p.size() - 1:
			if p[i].length() < 260:
				var d := p[i + 1] - p[i]
				out.spawn = Vector3(p[i].x, p[i].y, atan2(-d.x, -d.y))
				return
	out.spawn = Vector3(0, 40, 0)
