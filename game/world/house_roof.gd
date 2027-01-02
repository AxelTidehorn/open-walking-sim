class_name HouseRoof
# Roofs for detached villas, and gable roofs on irregular footprints (Experiment, D-008). An irregular footprint is cut into rectangles: the largest carries the main
# roof along its length, every other a lower or equal one at right angles, running into the roof it is built against, as on a real L-shaped house. A part
# over twice as wide as it is deep has the slope it leans on drawn out over it instead.
const OUT := .5  # the eaves' overhang
const DROP := .3  # how far the eave lies under the wall's top
const END := .4  # the overhang at a gable
const THIN := 1.25


# Rectangular detached houses. The map gives the footprint and use, the age and these proportions are guesses.
enum {GABLE, BROKEN, HIP, LOW}
const EAVE := .45


static func villa(age: int, length: float, width: float, floors: int, wood: bool, roll: float) -> int:
	if width < 7 or width > 12 or length > 19: return GABLE
	if age == Region.OLD and wood and floors == 1 and roll < .35: return BROKEN
	if age == Region.MID and floors == 2 and length < 1.5 * width and roll < .4: return HIP
	if age == Region.LATE and floors == 1 and length >= 1.25 * width and roll < .6: return LOW
	return GABLE


# P runs along the ridge, across it, then up from the house floor. Return the eave level for the gutters.
static func villa_roof(g: WorldGenerator, kind: int, P: Callable, hl: float, hw: float, h: float, rise: float, fc: Dictionary, roof: Color) -> float:
	var edge := h - EAVE * rise / hw
	var top := h + rise
	var end := hl + EAVE
	var w := hw + EAVE
	if kind == HIP:  # four equal pitches, meeting at a point on a square house
		var ridge := hl - hw
		for s: float in [-1.0, 1.0]:
			var a: Vector3 = P.call(-end, s * w, edge)
			var b: Vector3 = P.call(end, s * w, edge)
			var peak: Vector3 = P.call(s * ridge, 0, top)
			if ridge < .001: g.tri(g.ROOF, roof, [a, b, peak])
			else: g.quad(g.ROOF, roof, a, b, P.call(ridge, 0, top), P.call(-ridge, 0, top))
			var c: Vector3 = P.call(s * end, -w, edge)
			var d: Vector3 = P.call(s * end, w, edge)
			g.tri(g.ROOF, roof, [c, d, peak])
			_board(g, fc.trim, a, b)
			_board(g, fc.trim, c, d)
		return edge

	var broken := kind == BROKEN
	var trim := Color("#ede6d7") if broken else Color("#513d32")
	var profile := [Vector2(w, edge)]
	if broken:  # a flared foot below the steep lower pitch
		profile.append(Vector2(hw, h))
		profile.append(Vector2(hw * .64, h + rise * .7))
	profile.append(Vector2(0, top))
	for s: float in [-1.0, 1.0]:
		var x := s * hl
		for i in profile.size() - 1:
			var a: Vector2 = profile[i]
			var b: Vector2 = profile[i + 1]
			var p: Vector3 = P.call(-end, s * a.x, a.y)
			var q: Vector3 = P.call(end, s * a.x, a.y)
			g.quad(g.ROOF, roof, p, q, P.call(end, s * b.x, b.y), P.call(-end, s * b.x, b.y))
			if i == 0: _board(g, trim, p, q)
			for e: float in [-end, end]:
				_board(g, trim, P.call(e, s * a.x, a.y), P.call(e, s * b.x, b.y))
		if broken:
			# White boards on both faces of each corner, just below the eave.
			for side: float in [-1.0, 1.0]:
				_panel(g, P, x + s * .025, side * (hw - .06), .085, fc.plinth, h - .03, trim)
				var z := side * (hw + .025)
				var x0 := x - s * .145
				var x1 := x + s * .025
				g.quad(g.SOLID, trim, P.call(x0, z, fc.plinth), P.call(x1, z, fc.plinth), P.call(x1, z, h - .03), P.call(x0, z, h - .03))
			var bend: Vector2 = profile[2]
			g.quad(g.WOOD, fc.col, P.call(x, -hw, h), P.call(x, hw, h), P.call(x, bend.x, bend.y), P.call(x, -bend.x, bend.y))
			g.tri(g.WOOD, fc.col, [P.call(x, -bend.x, bend.y), P.call(x, bend.x, bend.y), P.call(x, 0, top)])
			for off: float in [-hw * .32, hw * .32]:
				var lit := WorldGenerator._hash(fc.x + s, fc.z + off, 8)
				_panel(g, P, x + s * .03, off, .59, h + .14, h + 1.49, fc.get("frame", trim))
				_panel(g, P, x + s * .05, off, .49, h + .24, h + 1.39, Color("#dfd9cf", lit), g.WIN)
				_panel(g, P, x + s * .07, off, .035, h + .24, h + 1.39, trim)
				_panel(g, P, x + s * .07, off, .49, h + .91, h + .97, trim)
		else:  # dark timber above the masonry, with a louvred attic vent
			g.tri(g.WOOD, trim, [P.call(x, -hw, h), P.call(x, hw, h), P.call(x, 0, top)])
			_panel(g, P, x + s * .02, 0, hw, h - .18, h, trim)
			for i in 3:
				var y := h + .21 + i * .11
				_panel(g, P, x + s * .03, 0, .48, y, y + .065, Color("#211f20"))
	return edge


static func _board(g: WorldGenerator, col: Color, a: Vector3, b: Vector3) -> void:
	g.quad(g.SOLID, col, a, b, b - Vector3.UP * .17, a - Vector3.UP * .17)


static func _panel(g: WorldGenerator, P: Callable, x: float, z: float, w: float, low: float, high: float, col: Color, cls := WorldGenerator.SOLID) -> void:
	g.quad(cls, col, P.call(x, z - w, low), P.call(x, z + w, low), P.call(x, z + w, high), P.call(x, z - w, high))


static func draw(g: WorldGenerator, poly: PackedVector2Array, h: float, fc: Dictionary, look: Dictionary, roof: Color, steep: float) -> void:
	var b := g._obb(poly)
	var o: Vector2 = b[0]
	var U: Vector2 = b[1]
	var V := Vector2(-U.y, U.x)
	var loc := PackedVector2Array()
	for q in poly: loc.append(Vector2((q - o).dot(U), (q - o).dot(V)))
	var rs := parts(loc)
	var ridge := []  # per part: [along x, rise]
	for i in rs.size():
		var r: Rect2 = rs[i]
		var soffit := func(q: Vector2) -> Vector3: return Vector3((o + U * q.x + V * q.y).x, h - .06, (o + U * q.x + V * q.y).y)
		g.quad(WorldGenerator.SOLID, fc.trim, soffit.call(r.position), soffit.call(Vector2(r.end.x, r.position.y)), soffit.call(r.end), soffit.call(Vector2(r.position.x, r.end.y)))  # where the roof goes on over a wall set back, no view up into the attic
		var host := -1  # the earlier part it leans on, by the longest shared side
		var best := .3
		var side := 0
		for j in i:
			for s in 4:
				var iv := _shared(r, s, rs[j])
				if iv.y - iv.x > best: best = iv.y - iv.x; host = j; side = s
		var ax: bool = r.size.x >= r.size.y if host < 0 else side < 2  # the ridge runs out from the host's wall
		var half: float = (r.size.y if ax else r.size.x) / 2
		if host >= 0 and ridge[host][0] != ax and half > (r.size.x if ax else r.size.y):
			ridge.append([not ax, ridge[host][1]])
			_drawn_out(g, r, rs[host], side, o, U, V, h, ridge[host][1], fc, look, roof)
			continue
		var rise := minf((half + OUT) * steep, 7.0)
		if host >= 0: rise = minf(rise, ridge[host][1])
		ridge.append([ax, rise])
		var k := (rise + DROP) / (half + OUT)
		var yw := h - DROP + OUT * k  # the roof over the wall's line
		var mid := r.get_center()
		var a0 := r.position.x if ax else r.position.y
		var a1 := r.end.x if ax else r.end.y
		var m := mid.y if ax else mid.x
		var P := func(a: float, t: float, y: float) -> Vector3:
			var q := o + (U * a + V * (m + t) if ax else U * (m + t) + V * a)
			return Vector3(q.x, y, q.y)
		var ends := [a0 - END, a1 + END]
		var into: bool = host >= 0 and ridge[host][0] != ax  # its roof runs into the host's; against a gable it keeps its own, or the space behind a wider part's would stand open
		var joined := [into and side % 2 == 0, into and side % 2 == 1]
		for e in 2: if joined[e]:  # up to the host's ridge
			var c: Vector2 = rs[host].get_center()
			ends[e] = c.x if ax else c.y
		for sd: float in [-1.0, 1.0]:
			g.quad(WorldGenerator.ROOF, roof, P.call(ends[0], sd * half, yw), P.call(ends[1], sd * half, yw), P.call(ends[1], 0, h + rise), P.call(ends[0], 0, h + rise))
			for iv in _free(rs, i, (2 if ax else 0) + (1 if sd > 0 else 0)):  # the eave, not where another part joins on
				var s0: float = iv.x - (END if iv.x < a0 + .01 and not joined[0] else 0.0)
				var s1: float = iv.y + (END if iv.y > a1 - .01 and not joined[1] else 0.0)
				g.quad(WorldGenerator.ROOF, roof, P.call(s0, sd * (half + OUT), h - DROP), P.call(s1, sd * (half + OUT), h - DROP), P.call(s1, sd * half, yw), P.call(s0, sd * half, yw))
				if s1 - s0 < 1.0: continue
				var c := (s0 + s1) / 2
				Gutters.add(g, P.call(c, sd * half, h - DROP), U if ax else V, (V if ax else U) * sd, OUT, (s1 - s0) / 2, [iv.x - c, iv.y - c], fc, look)
		for e in 2:
			if joined[e]: continue
			var w: float = [a0, a1][e]
			g.tri(WorldGenerator.CLS[fc.cls], fc.col, [P.call(w, -half, h), P.call(w, half, h), P.call(w, 0, h + rise - .02)])
			for sd: float in [-1.0, 1.0]:  # boards along the gable edges, as on the gabled houses
				var r0: Vector3 = P.call(ends[e], sd * (half + OUT), h - DROP)
				var r1: Vector3 = P.call(ends[e], 0, h + rise)
				g.quad(WorldGenerator.SOLID, Color("#e8e4da") if fc.cls == "wood" else fc.trim, r0, r1, r1 - Vector3(0, .16, 0), r0 - Vector3(0, .16, 0))


# A flatter slope from r's outer wall up to the host's ridge, with a cheek at each end where it stands above the host's own slope
static func _drawn_out(g: WorldGenerator, r: Rect2, host: Rect2, side: int, o: Vector2, U: Vector2, V: Vector2, h: float, rise: float, fc: Dictionary, look: Dictionary, roof: Color) -> void:
	var ax := side < 2  # the way out from the host
	var c := host.get_center()
	var top: float = c.x if ax else c.y
	var far: float = [r.end.x, r.position.x, r.end.y, r.position.y][side]
	var wall: float = [r.position.x, r.end.x, r.position.y, r.end.y][side]  # the host's
	var out := signf(far - top)
	var a := r.position.y if ax else r.position.x
	var b := r.end.y if ax else r.end.x
	var P := func(along: float, t: float, y: float) -> Vector3:
		var q := o + (U * t + V * along if ax else U * along + V * t)
		return Vector3(q.x, y, q.y)
	var lip := h - DROP * .5  # flatter than the host's, so it drops less over the same overhang
	g.quad(WorldGenerator.ROOF, roof, P.call(a - .15, far + out * OUT, lip), P.call(b + .15, far + out * OUT, lip), P.call(b + .15, top, h + rise), P.call(a - .15, top, h + rise))
	for e in [a, b]: g.tri(WorldGenerator.CLS[fc.cls], fc.col, [P.call(e, far, h), P.call(e, wall, h - DROP), P.call(e, top, h + rise - .03)])
	Gutters.add(g, P.call((a + b) / 2, far, lip), V if ax else U, (U if ax else V) * out, OUT, (b - a) / 2 + .15, [(a - b) / 2, (b - a) / 2], fc, look)


# The rectangles its roofs cover, for a footprint given along its own axes, the largest first. Steps under .3 m are evened out and strips up to the overhang left to it.
static func parts(p: PackedVector2Array) -> Array[Rect2]:
	var xs := _cuts(Array(p).map(func(q: Vector2) -> float: return q.x))
	var ys := _cuts(Array(p).map(func(q: Vector2) -> float: return q.y))
	var on := {}
	for i in xs.size() - 1: for j in ys.size() - 1:
		var cell := PackedVector2Array([Vector2(xs[i], ys[j]), Vector2(xs[i + 1], ys[j]), Vector2(xs[i + 1], ys[j + 1]), Vector2(xs[i], ys[j + 1])])
		var a := 0.0
		for c in Geometry2D.intersect_polygons(cell, p): a += WorldGenerator.area(c)
		if a > .2 * WorldGenerator.area(cell): on[Vector2i(i, j)] = true  # a slanting wall's cell too, or the wall would stand without a roof
	for s in 2:  # a wall set back or out less than THIN along most of a side: one roof over both, not a second one just under the first
		var across: Array[float] = ys if s == 0 else xs
		var along: Array[float] = xs if s == 0 else ys
		for j in across.size() - 1:
			if across[j + 1] - across[j] >= THIN: continue
			var there := 0.0
			var gap := {}
			var open := 0.0
			for i in along.size() - 1:
				var c := Vector2i(i, j) if s == 0 else Vector2i(j, i)
				var step := Vector2i(0, 1) if s == 0 else Vector2i(1, 0)
				if on.has(c): there += along[i + 1] - along[i]
				elif on.has(c - step) or on.has(c + step):
					gap[c] = true
					open += along[i + 1] - along[i]
			if there >= open: on.merge(gap)
	var res: Array[Rect2] = []
	while not on.is_empty():
		var best := Rect2()
		var at := Rect2i()
		for c: Vector2i in on:
			var top := ys.size()
			for i in range(c.x, xs.size() - 1):
				var j := c.y
				while j < top and on.has(Vector2i(i, j)): j += 1
				top = j
				if top == c.y: break
				var r := Rect2(xs[c.x], ys[c.y], xs[i + 1] - xs[c.x], ys[top] - ys[c.y])
				if r.get_area() > best.get_area(): best = r; at = Rect2i(c.x, c.y, i + 1 - c.x, top - c.y)
		for i in range(at.position.x, at.end.x): for j in range(at.position.y, at.end.y): on.erase(Vector2i(i, j))
		if res.is_empty() or minf(best.size.x, best.size.y) > OUT: res.append(best)
	return res


static func _cuts(v: Array) -> Array[float]:
	v.sort()
	var res: Array[float] = [v[0]]
	for x in v: if x - res[-1] > .3: res.append(x)
	if res.size() > 1: res[-1] = v[-1]
	return res


# Where r's side s (0 low x, 1 high x, 2 low y, 3 high y) lies against q: from and to along the side, empty (x >= y) when it does not
static func _shared(r: Rect2, s: int, q: Rect2) -> Vector2:
	var gap: float = [r.position.x - q.end.x, r.end.x - q.position.x, r.position.y - q.end.y, r.end.y - q.position.y][s]
	if absf(gap) > .01: return Vector2.ZERO
	if s < 2: return Vector2(maxf(r.position.y, q.position.y), minf(r.end.y, q.end.y))
	return Vector2(maxf(r.position.x, q.position.x), minf(r.end.x, q.end.x))


# The stretches of part i's side s that no other part lies against
static func _free(rs: Array[Rect2], i: int, s: int) -> Array[Vector2]:
	var r := rs[i]
	var res: Array[Vector2] = [Vector2(r.position.y, r.end.y) if s < 2 else Vector2(r.position.x, r.end.x)]
	for j in rs.size():
		if j == i: continue
		var c := _shared(r, s, rs[j])
		if c.y - c.x < .01: continue
		var left: Array[Vector2] = []
		for iv in res:
			if minf(iv.y, c.x) - iv.x > .01: left.append(Vector2(iv.x, minf(iv.y, c.x)))
			if iv.y - maxf(iv.x, c.y) > .01: left.append(Vector2(maxf(iv.x, c.y), iv.y))
		res = left
	return res
