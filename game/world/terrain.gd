# Terrain: the measured height grid, shaped where the map asks for it. Water sits below its banks; the railway runs on
# its own smooth bank, a little raised where a road dips under it (OSM tunnels here are underpasses). Shaped cells are split
# F x F so the shapes read. Plain data, no rendering; the generator builds meshes from it.
class_name Terrain
extends RefCounted

const F := 4  # a shaped cell is split F x F
const BANK := 4.0  # from the water's edge to undisturbed ground
const WATER_DROP := .5  # water surface below the ground along the river's line
const MAX_CUT := 1.0  # the water level may undercut the measured ground by at most this (the ~30 m model is noisy)
const RAIL_HALF := 2.6  # flat formation each side of the track centre
const RAIL_REACH := 22.0  # embankment and cutting slopes end within this of the track centre
const RAIL_LIFT := 1.2  # railway formation above the measured ground at an underpass: a low bank; the road dips the rest
const GRADE := .015  # railway gradient up to an underpass
const DECK := .9  # rail bridge depth under the formation
const CLEAR := {"road": 3.8, "walk": 2.6}  # headroom under the deck; cycle and foot paths need less
const RAMP := {"road": .07, "walk": .1}  # gradient of the road dipping into an underpass
const GCELL := 24.0  # lookup cells for water and rail segments

var x0: float
var step: float
var n: int
var h: PackedFloat32Array  # measured heights
var fine := {}  # Vector2i cell -> PackedFloat32Array((F+1)^2) shaped heights
var water := {}  # Vector2i lookup cell -> Array of [a, b, half_width, surface_a, surface_b]
var wpolys := []  # [polygon, bounds] water areas
var rail_segs := {}  # Vector2i lookup cell -> Array of [a, b, formation_a, formation_b]
var under := []  # [a, b, half_width, road level at the crossing, centre, direction, gradient]: underpass roads, the gap through the bank and its ramps
var rails := []  # {p: PackedVector2Array every ~4 m, f: PackedFloat32Array formation height}


func _init(H: Dictionary) -> void:
	x0 = float(H.x0)
	step = float(H.step)
	n = int(H.n)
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
	if not fine.has(c):
		var k := j * n + i
		return _tri(h[k], h[k + 1], h[k + n], h[k + n + 1], gx - i, gz - j)
	var f: PackedFloat32Array = fine[c]
	var sx := minf((gx - i) * F, F - .001)
	var sz := minf((gz - j) * F, F - .001)
	var a := int(sx)
	var b := int(sz)
	var k := b * (F + 1) + a
	return _tri(f[k], f[k + 1], f[k + F + 1], f[k + F + 2], sx - a, sz - b)


# the ground triangles of one coarse cell, in plan (for laying flat things on the ground)
func cell_tris(i: int, j: int, coarse := false) -> Array:
	var c := Vector2i(i, j)
	var k := 1 if coarse or not fine.has(c) else F
	var s := step / k
	var o := []
	for b in k:
		for a in k:
			var p := Vector2(x0 + i * step + a * s, x0 + j * step + b * s)
			o.append(PackedVector2Array([p, p + Vector2(s, 0), p + Vector2(s, s)]))
			o.append(PackedVector2Array([p, p + Vector2(s, s), p + Vector2(0, s)]))
	return o


func shape(D: Dictionary) -> void:
	_water(D)
	for e in D.r:
		if e.size() < 4 or e[3] != "tunnel": continue
		var p := WorldGenerator.pts(e[1])
		var d := (p[p.size() - 1] - p[0]).normalized()
		var kind := "walk" if e[0] in ["cycleway", "footway", "path"] else "road"
		under.append([p[0] - d * (RAIL_REACH + 6), p[p.size() - 1] + d * (RAIL_REACH + 6), float(WorldGenerator.RW.get(e[0], 3.0)) / 2 + 2.6, kind])  # room for sidewalks
	_rail(D)
	for u in under:  # the road under the highest track, dipping at RAMP from undisturbed ground; the gap reaches as far as the ramps
		var a: Vector2 = u[0]
		var b: Vector2 = u[1]
		var d := (b - a).normalized()
		var top := -INF
		var c := (a + b) / 2
		for r in rails:
			for i in r.p.size() - 1:
				var q := Geometry2D.get_closest_points_between_segments(r.p[i], r.p[i + 1], a, b)
				if q[0].distance_to(q[1]) < .01 and lerpf(r.f[i], r.f[i + 1], q[0].distance_to(r.p[i]) / maxf(r.p[i].distance_to(r.p[i + 1]), .01)) > top:
					top = lerpf(r.f[i], r.f[i + 1], q[0].distance_to(r.p[i]) / maxf(r.p[i].distance_to(r.p[i + 1]), .01))
					c = q[1]
		var kind: String = u[3]
		var level: float = (top if top > -INF else h0(c.x, c.y) + RAIL_LIFT) - DECK - CLEAR[kind]
		var reach: float = maxf(RAIL_REACH, (h0(c.x, c.y) - level) / RAMP[kind]) + 6
		u[0] = c - d * reach
		u[1] = c + d * reach
		u[3] = level
		u.append_array([c, d, RAMP[kind]])
	# split every cell the shaping can reach (one cell of margin), then shape the fine grid
	var cells := {}
	var mark := func(a: Vector2, b: Vector2, reach: float) -> void:
		var r := Rect2(a, Vector2.ZERO).expand(b).grow(reach + step)
		for j in range(maxi(floori((r.position.y - x0) / step), 0), mini(floori((r.end.y - x0) / step), n - 2) + 1):
			for i in range(maxi(floori((r.position.x - x0) / step), 0), mini(floori((r.end.x - x0) / step), n - 2) + 1):
				var cc := Vector2(x0 + (i + .5) * step, x0 + (j + .5) * step)
				if Geometry2D.get_closest_point_to_segment(cc, a, b).distance_to(cc) < reach + step: cells[Vector2i(i, j)] = true
	for list in water.values():
		for s in list: mark.call(s[0], s[1], s[2] + BANK)
	for wp in wpolys:
		var r: Rect2 = wp[1]
		for j in range(maxi(floori((r.position.y - x0) / step), 0), mini(floori((r.end.y - x0) / step), n - 2) + 1):
			for i in range(maxi(floori((r.position.x - x0) / step), 0), mini(floori((r.end.x - x0) / step), n - 2) + 1):
				if Geometry2D.is_point_in_polygon(Vector2(x0 + (i + .5) * step, x0 + (j + .5) * step), wp[0]): cells[Vector2i(i, j)] = true
	for list in rail_segs.values():
		for s in list: mark.call(s[0], s[1], RAIL_REACH)
	for u in under: mark.call(u[0], u[1], u[2])
	var done := {}  # neighbouring cells share their edge points
	for c in cells:
		var f := PackedFloat32Array()
		for b in F + 1:
			for a in F + 1:
				var key := Vector2i(c.x * F + a, c.y * F + b)
				if not done.has(key): done[key] = shaped(Vector2(x0 + (c.x + float(a) / F) * step, x0 + (c.y + float(b) / F) * step))
				f.append(done[key])
		fine[c] = f


func shaped(p: Vector2, ignore_under := false) -> float:
	var g := h0(p.x, p.y)
	var r := near_rail(p)
	var u := [] if ignore_under else under_at(p)
	if u.size(): g = minf(g, u[3] + u[6] * absf((p - u[4]).dot(u[5])))  # the road's dip
	elif r.size():
		var span := clampf(absf(r[1] - g) * 1.5, 3, RAIL_REACH - RAIL_HALF)
		g = lerpf(r[1], g, smoothstep(RAIL_HALF, RAIL_HALF + span, r[0]))
	var w := near_water(p)
	if w.size():
		var t: float = w[1] - lerpf(.3, 1.2, smoothstep(0, -3, w[0])) if w[0] < 0 else lerpf(w[1] + .15, g, smoothstep(0, BANK, w[0]))
		g = minf(g, t)
	return g


func under_at(p: Vector2) -> Array:
	for u in under:
		if Geometry2D.get_closest_point_to_segment(p, u[0], u[1]).distance_to(p) < u[2]: return u
	return []


func in_underpass(p: Vector2) -> bool: return not under_at(p).is_empty()


func _gc(p: Vector2) -> Vector2i: return Vector2i(floori(p.x / GCELL), floori(p.y / GCELL))


func _add(grid: Dictionary, a: Vector2, b: Vector2, item: Array, reach: float) -> void:
	var r := Rect2(a, Vector2.ZERO).expand(b).grow(reach)
	for x in range(floori(r.position.x / GCELL), floori(r.end.x / GCELL) + 1):
		for y in range(floori(r.position.y / GCELL), floori(r.end.y / GCELL) + 1):
			var c := Vector2i(x, y)
			if not grid.has(c): grid[c] = []
			grid[c].append(item)


# ---------- water ----------
func _water(D: Dictionary) -> void:
	var lines := []  # [points, half width, levels]
	for raw in D.river: lines.append([WorldGenerator.pts(raw), 3.5])
	for raw in D.stream: lines.append([WorldGenerator.pts(raw), 1.0])
	for L in lines:  # OSM draws waterways downstream, so the level only falls; it never undercuts the ground by more than MAX_CUT
		var p: PackedVector2Array = L[0]
		var lev := INF
		var levs := PackedFloat32Array()
		for q in p:
			var g := h0(q.x, q.y)
			lev = minf(lev, g)
			levs.append(maxf(lev, g - MAX_CUT) - WATER_DROP)
		L.append(levs)
		for i in p.size() - 1: _add(water, p[i], p[i + 1], [p[i], p[i + 1], L[1], levs[i], levs[i + 1]], L[1] + BANK)
	for raw in D.water:
		var poly := WorldGenerator.pts(raw)
		poly.remove_at(poly.size() - 1)
		if poly.size() < 3: continue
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
		var r := Rect2(poly[0], Vector2.ZERO)
		for q in poly: r = r.expand(q)
		wpolys.append([poly, r])
		for i in poly.size():
			var k := (i + 1) % poly.size()
			_add(water, poly[i], poly[k], [poly[i], poly[k], 0.0, levs[i], levs[k]], 30.0)  # wide reach: inside a river area the nearest edge may be far


# [signed distance to the water's edge (negative in the water), water surface there], or [] away from water
func near_water(p: Vector2) -> Array:
	var best := INF
	var surf := 0.0
	for s in water.get(_gc(p), []):
		var c := Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d: float = p.distance_to(c) - s[2]
		if d < best:
			best = d
			surf = lerpf(s[3], s[4], c.distance_to(s[0]) / maxf(s[0].distance_to(s[1]), .01))
	if best == INF: return []
	for wp in wpolys:
		if wp[1].has_point(p) and Geometry2D.is_point_in_polygon(p, wp[0]): best = -absf(best)
	return [best, surf]


# ---------- railway ----------
func _rail(D: Dictionary) -> void:
	for raw in D.rail:
		var src := WorldGenerator.pts(raw)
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
		for u in under:  # lift it over each underpass, with a steady gradient either side
			for i in p.size():
				if Geometry2D.get_closest_point_to_segment(p[i], u[0], u[1]).distance_to(p[i]) > u[2]: continue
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
