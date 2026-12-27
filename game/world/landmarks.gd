# Landmarks drawn one by one from photographs (#120, Experiment), each on its own outline from OSM: found by name, taken out and drawn again the way
# churches.gd does it, whose drawing helpers it uses.
extends "res://world/churches.gd"

const Houses := preload("res://world/known_houses.gd")
const PLASTER := WorldGenerator.PLASTER

# name in OSM -> the function that draws it
const DRAWN := {"kulturhuset spira": "_spira", "växjö teater": "_theatre", "göta hovrätt": "_court", "rådhuset": "_town_hall", "tändsticksmuseet": "_match_museum",
	"växjö stations- och kommunhus": "_station", "smålands museum": "_museum"}
# the point in the building, where the map has several of the name or puts it beside the house
const PLACE := {"göta hovrätt": Vector2(531, -261),  # the house of 1650, not its annexe or the court of 2023
	"smålands museum": Vector2(115.5, 535)}


func _init(gen: WorldGenerator, D: Dictionary) -> void:
	super(gen, {b = [], poi = []})
	for q in D.poi:
		var name := String(q[1]).to_lower()
		var p: Vector2 = PLACE.get(name, Vector2(q[2], q[3]))
		if not DRAWN.has(name) or p.distance_to(Vector2(q[2], q[3])) > 40.0: continue
		for i in D.b.size(): if WorldGenerator.in_poly(p, WorldGenerator.pts(D.b[i][1])): at[i] = {name = q[1], draw = DRAWN[name]}
	var area := String(D.get("area", {}).get("name", ""))
	for row in Houses.AT.get(area, []):
		for i in D.b.size(): if WorldGenerator.in_poly(row.at, WorldGenerator.pts(D.b[i][1])): at[i] = {name = row.name, draw = "_house", row = row}
	if area == "vj08":
		for i in D.b.size(): if D.b[i][0] == "apartments" and D.b[i][2] == 8 and D.b[i][1].size() == 5: at[i] = {name = "Råslätt", draw = "_slab", levels = 8}


func _draw(s: Dictionary, poly: PackedVector2Array, _by: float, low: float) -> void:  # the floor lies level with the lowest ground (low: .3 m under it), where the way in is; a slope covers the wall's foot
	var top: float = call(s.draw, {o = Vector2.ZERO, u = Vector2(1, 0), v = Vector2(0, 1), by = low + .3, low = -.3, s = s}, poly)
	g.out.solid_h[g.out.solids.size() - 1] = [low + .3, low + .3 + top]  # the sky-light map (world_view.gd)
	built.append({name = s.name, c = g._centre(poly)})


# The outline with its corners rounded, wound so that the outside is on the left of its way round, and cut into chords of about `step` metres. A corner the
# map already cuts off in short pieces (under 3 m) is made sharp first.
static func _ring(poly: PackedVector2Array, r: float, step: float) -> PackedVector2Array:
	var p := poly.duplicate()
	if Geometry2D.is_polygon_clockwise(p): p.reverse()
	while p.size() > 4:
		var e := 0  # the shortest side
		for i in p.size(): if p[i].distance_to(p[(i + 1) % p.size()]) < p[e].distance_to(p[(e + 1) % p.size()]): e = i
		var f := (e + 1) % p.size()
		if p[e].distance_to(p[f]) >= 3.0: break
		var x: Variant = Geometry2D.line_intersects_line(p[e], p[e] - p[e - 1], p[f], p[f] - p[(f + 1) % p.size()])
		p[e] = x if x != null and x.distance_to(p[e]) < 6.0 else p[e].lerp(p[f], .5)
		p.remove_at(f)
	var c := PackedVector2Array()
	for i in p.size():
		var a := p[i - 1]
		var b := p[(i + 1) % p.size()]
		a = p[i].move_toward(a, minf(r, p[i].distance_to(a) / 2))
		b = p[i].move_toward(b, minf(r, p[i].distance_to(b) / 2))
		for k in 5: c.append(a.lerp(p[i], k / 4.0).lerp(p[i].lerp(b, k / 4.0), k / 4.0))
	var total := 0.0
	for i in c.size(): total += c[i].distance_to(c[(i + 1) % c.size()])
	var n := roundi(total / step)
	var res := PackedVector2Array()
	var s := 0.0
	for i in c.size():
		var l := c[i].distance_to(c[(i + 1) % c.size()])
		while res.size() < n and res.size() * total / n < s + l: res.append(c[i].lerp(c[(i + 1) % c.size()], (res.size() * total / n - s) / l))
		s += l
	return res


# A wall of glass sheets with dark joints: one sheet per chord of the ring and per band of heights. sheet(chord, band, outward) gives [class, colour],
# or [] for a hole.
func _sheets(F: Dictionary, ring: PackedVector2Array, bands: Array, sheet: Callable) -> void:
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var t := (b - a).normalized()
		var n := Vector2(t.y, -t.x)
		for k in bands.size() - 1:
			var c: Array = sheet.call(i, k, n)
			if c.is_empty(): continue
			g.quad(SOLID, Color("#2b3034") if c[0] != SOLID else Color("#a2a8a8"), _p(F, a, bands[k]), _p(F, b, bands[k]), _p(F, b, bands[k + 1]), _p(F, a, bands[k + 1]))
			_panel(F, a.lerp(b, .5), n, -a.distance_to(b) / 2 + .03, a.distance_to(b) / 2 - .03, bands[k] + .03, bands[k + 1] - .03, .05, c[0], c[1])


func _lid(F: Dictionary, ring: PackedVector2Array, y: float, col: Color, cls := SOLID) -> void:
	var ix := Geometry2D.triangulate_polygon(ring)
	for k in range(0, ix.size(), 3): g.tri(cls, col, [_p(F, ring[ix[k]], y), _p(F, ring[ix[k + 1]], y), _p(F, ring[ix[k + 2]], y)])


# Kulturhuset Spira, Jönköping (Wingårdhs, 2011), after five photographs on Wikimedia Commons (looked at 2026-12-27, nothing taken from them). The heights
# are worked out from two of them, whose camera places are known or follow from the outline; the two agree within a metre. Our guesses: the order of the
# coloured sheets, the north and east walls, and what the upper storeys look like from there. The paved square in front is an area in the map data
# (tools/build_world.py).
const SPIRA_H := [17.2, 23.0, 28.0]  # the glass front, the storey behind it, the stage towers
func _spira(F: Dictionary, poly: PackedVector2Array) -> float:  # how high the walls on the outline are
	F.worn = 1
	var W := [SOLID, Color("#e6eaea")]
	var O := [SOLID, Color("#e4501c")]
	var ring := _ring(poly, 7.0, .9)
	var nw := 0  # the corner the way in is cut out of
	for i in ring.size(): if ring[i].x + ring[i].y < ring[nw].x + ring[nw].y: nw = i
	var cut := func(i: int) -> bool: return wrapi(i - nw, -ring.size() / 2, ring.size() / 2) in range(-12, 5)
	var pane := func(i: int, k: int) -> Array:  # clear glass, some of it lit after dark
		return [1, Color(Color("#5f717d"), WorldGenerator._hash(i, k, 170))]
	var amber := func(i: int, k: int) -> Array: return [1, Color(Color("#c08434"), WorldGenerator._hash(i, k, 171) * .6)]
	var open := "WGGOWGWAGGWGOWGGWGOOWGWGAWGG"  # towards the square and the lake: glass from floor to roof
	var pale := "WWGWWGWOWWGWGWWOWGWWWGWWAWGW"  # the north wall
	var shut := "WNWNOWNWNWNOWNWWNWNWWOOWNWNOAAWNWWNWNWNNWOWWNWNWNNWNWWONW"  # the south and east walls: white, with windows
	var sheet := func(i: int, k: int, n: Vector2) -> Array:
		if k == 0 and cut.call(i): return []
		if n.y > .8 or n.x > .8:
			match shut[i % shut.length()]:
				"O": return O
				"A": return amber.call(i, k)
				"N": return pane.call(i, k) if k in [1, 3] else W
			return W
		if k == 0 and n.x < 0 and n.y < -.3: return W  # behind the lawn the glass stands on a white foot
		match open[i % open.length()] if n.y > -.8 else pale[i % pale.length()]:
			"O": return O
			"A": return amber.call(i, k)
			"G": return pane.call(i, k)
		return W
	_sheets(F, ring, [.0, 3.1, 7.8, 9.8, 12.8, SPIRA_H[0]], sheet)
	_lid(F, ring, SPIRA_H[0] - .3, Color("#a9adac"))
	for i in ring.size(): if not cut.call(i): g.quad(SOLID, Color("#77797a"), _p(F, ring[i], F.low), _p(F, ring[(i + 1) % ring.size()], F.low), _p(F, ring[(i + 1) % ring.size()], 0), _p(F, ring[i], 0))
	var under := PackedVector2Array()  # the way in: a ceiling, a glazed wall set back under it, and one round column
	for k in range(-12, 6): under.append(ring[wrapi(nw + k, 0, ring.size())])
	_lid(F, under, 3.1, Color("#a2a5a4"))
	var q := (under[0] + under[-1]) / 2
	var out := (under[-1] - under[0]).orthogonal().normalized()
	if out.dot(ring[nw] - q) < 0: out = -out
	var hw := under[0].distance_to(under[-1]) / 2
	_panel(F, q, out, -hw, hw, F.low, 3.1, 0.0, SOLID, Color("#3a3c3c"))
	for k in 8: _panel(F, q, out, -hw + (k + .06) * hw / 4, -hw + (k + .94) * hw / 4, .1, 2.9, .05, 1, Color(Color("#5a5648"), .1))
	var col := _w(F, ring[nw].move_toward(q, 1.6))
	g.tri(SOLID, Color("#c4c6c2"), Array(MeshKit.xf(MeshKit.box(-.25, .25, F.low, 3.1, -.25, .25), Transform3D(Basis(), Vector3(col.x, F.by, col.y)))))
	# the storey set back behind the front, and the two towers over the stages
	var few := "WWWWWWWOWWWWWWWWWAWWWWWWWWOOWWWWWW"
	var plain := func(i: int, _k: int, _n: Vector2) -> Array: return {"O": O, "A": amber.call(i, 0), "W": W}[few[i % few.length()]]
	var tiers := []
	for p in Geometry2D.intersect_polygons(Geometry2D.offset_polygon(ring, -4.5)[0], PackedVector2Array([Vector2(230, 111), Vector2(303, 111), Vector2(303, 178), Vector2(230, 178)])): tiers.append([p, SPIRA_H[0] - .3, SPIRA_H[1], plain])
	tiers.append([PackedVector2Array([Vector2(268, 127), Vector2(302, 127), Vector2(302, 150), Vector2(268, 150)]), SPIRA_H[1] - .3, SPIRA_H[2], func(_i: int, _k: int, _n: Vector2) -> Array: return W])
	tiers.append([PackedVector2Array([Vector2(278, 112), Vector2(300, 112), Vector2(300, 126.9), Vector2(278, 126.9)]), SPIRA_H[1] - .3, SPIRA_H[2] - 1.0, func(_i: int, _k: int, _n: Vector2) -> Array: return W])
	for t in tiers:
		var r := _ring(t[0], 2.5, 1.2)
		_sheets(F, r, [t[1], (t[1] + t[2]) / 2, t[2]], t[3])
		_lid(F, r, t[2] - .3, Color("#b4b8b6"))
	# the sign by the street: where a drone picture's line of sight meets the ground
	var foot := Vector2(270, 79)
	var y: float = g.height(foot.x, foot.y) if g.terrain else F.by  # the test draws without a map
	for e in [0.0, PI]:
		var T := Transform3D(Basis(Vector3.UP, -PI / 2 + e), Vector3(foot.x, y, foot.y))
		if e == 0.0: g._box(SOLID, W[1], T, [-1.55, 1.55, -1.0, 23.0, -.4, .4])
		for i in 5: g.tri(SOLID, O[1], Array(MeshKit.xf(Signs.type("SPIRA"[i], "poppins", 1.15, 20.6 - i * 1.5, .43), T)))
	g.block(foot - Vector2(0, 1.5), foot + Vector2(0, 1.5), .4)
	_spira_terrace(F.merged({by = 0.0}, true))
	return SPIRA_H[0]


# The terrace on the lake side and the broad steps from it to the shore path and on to the water. The measured ground already has the terrace (6.0 m) and
# the path (4.4 m); the lines are read off it. Our guesses: how many steps there are, and where they end in the south.
const TERRACE := 6.05
func _spira_terrace(F: Dictionary) -> void:  # F: heights over the map's zero
	var col := Color("#8b867b")  # concrete; the sun makes it pale
	var edge := PackedVector2Array([Vector2(230.6, 146.2), Vector2(232, 153.5), Vector2(234.5, 160.6), Vector2(240, 167), Vector2(246, 173.5), Vector2(253, 180.5)])
	var brink := _beside(edge, 3.0)
	var top := brink.duplicate()
	top.append_array([Vector2(256.5, 176), Vector2(252, 160), Vector2(258, 140.5)])
	_lid(F, top, TERRACE, WorldGenerator._stones("sett_square", brink[3] - brink[2]), WorldGenerator.GRAVEL)
	for e in [[Vector2(258, 140.5), brink[0]], [brink[-1], Vector2(256.5, 176)]]: _face(F, e[0], e[1], 2.0, TERRACE, Color("#84888a"))
	g.decks.append([PackedVector2Array([Vector2(249, 144.9), Vector2(233.5, 148.2)]), 2.0, WorldGenerator.deck_y.bind({y = TERRACE}, g.terrain)])
	g.decks.append([_beside(edge, -1.0).slice(1), 4.0, WorldGenerator.deck_y.bind({y = TERRACE}, g.terrain)])
	_steps(F, brink, 5, 1.0, TERRACE - .3, .3, col)
	_steps(F, PackedVector2Array([Vector2(218.2, 154.5), Vector2(220, 160.2), Vector2(223.7, 165.7), Vector2(228.2, 171.6), Vector2(235, 180.7), Vector2(241, 186.6)]), 9, .8, 4.43, .33, col)
	# the wall towards the lawn, with a railing
	var a := brink[0]
	var b := Vector2(253, 141.6)
	var T := Transform3D(Basis(Vector3.UP, -(b - a).angle()), Vector3(a.x, TERRACE, a.y))
	var l := a.distance_to(b)
	for y in [.5, 1.0]: g._box(SOLID, Color("#555b5e"), T, [0, l, y, y + .04, .08, .12])
	for i in ceili(l / 1.5) + 1: g._box(SOLID, Color("#555b5e"), T, [minf(i * 1.5, l) - .02, minf(i * 1.5, l) + .02, 0, 1.0, .08, .12])
	g.block(a, b, .3)


# The line moved d to its right (x right, z down), its corners kept
static func _beside(line: PackedVector2Array, d: float) -> PackedVector2Array:
	var res := PackedVector2Array()
	for i in line.size():
		var n0 := (line[maxi(i, 1)] - line[maxi(i, 1) - 1]).normalized().orthogonal()
		var n1 := (line[mini(i + 1, line.size() - 1)] - line[mini(i, line.size() - 2)]).normalized().orthogonal()
		res.append(line[i] - (n0 + n1) * d / (1.0 + n0.dot(n1)))
	return res


func _face(F: Dictionary, a: Vector2, b: Vector2, y0: float, y1: float, col: Color) -> void:  # upright, seen from the left of a-b
	g.quad(PLASTER, col, _p(F, a, y0), _p(F, b, y0), _p(F, b, y1), _p(F, a, y1))


# n steps down from a line on its right, each `deep` and `rise` lower than the one before, the first at height y; one can walk on them
func _steps(F: Dictionary, line: PackedVector2Array, n: int, deep: float, y: float, rise: float, col: Color) -> void:
	for k in n:
		var a := _beside(line, k * deep)
		var b := _beside(line, (k + 1) * deep)
		var h := y - k * rise
		for i in line.size() - 1:
			g.quad(PLASTER, col, _p(F, a[i], h), _p(F, a[i + 1], h), _p(F, b[i + 1], h), _p(F, b[i], h))
			_face(F, a[i + 1], a[i], h, h + rise, col.darkened(.12))
			if k == n - 1: _face(F, b[i + 1], b[i], h - 1.0, h, col.darkened(.12))
		_face(F, b[0], a[0], h - 2.0, h, col)
		_face(F, a[-1], b[-1], h - 2.0, h, col)
		g.decks.append([_beside(line, (k + .5) * deep), deep / 2 + .02, WorldGenerator.deck_y.bind({y = h}, g.terrain)])


# ---------- old houses of straight blocks (the theatre, the court, the town hall, the match museum) ----------
# In the house's own directions: x to the right as one faces the front, y out from the front, the front's middle at 0, 0.

func _frame(F: Dictionary, poly: PackedVector2Array, out: Vector2, dx := 0.0) -> void:  # the front is the longest side that faces out; dx: its middle lies that far to the right of that side's
	var p := poly.duplicate()
	if Geometry2D.is_polygon_clockwise(p): p.reverse()
	var e := 0
	var far := func(i: int) -> float: return (p[(i + 1) % p.size()] - p[i]).orthogonal().dot(out)
	for i in p.size(): if far.call(i) > far.call(e): e = i
	F.u = (p[e] - p[(e + 1) % p.size()]).normalized()
	F.v = -F.u.orthogonal()
	F.o = (p[e] + p[(e + 1) % p.size()]) / 2 + F.u * dx


# the same colour with the house's wear in its alpha, F.worn of five steps (generator.gd _weathered): soot runs down render and brick, render and paint come off low
# down, algae climb from the ground, moss and lichen grow on tiles
func _aged(F: Dictionary, cls: int, col: Color) -> Color:
	return Color(col, col.a - .04 * F.get("worn", 2)) if cls in [WorldGenerator.WOOD, WorldGenerator.BRICK, PLASTER, ROOF] and (col.a == 1.0 or col.a == .5) else col


func _bx(F: Dictionary, cls: int, col: Color, x0: float, x1: float, y0: float, y1: float, v0: float, v1: float) -> void:  # a box; y is up, v out from the front
	g._box(cls, _aged(F, cls, col), Transform3D(Basis(Vector3(F.u.x, 0, F.u.y), Vector3.UP, Vector3(F.v.x, 0, F.v.y)), Vector3(F.o.x, F.by, F.o.y)), [x0, x1, y0, y1, v0, v1])


# An opening's face: arc is how much its top is rounded, 0 straight to 1 a half circle.
func _hole(F: Dictionary, q: Vector2, n: Vector2, w: float, y: float, h: float, arc: float, off: float, cls: int, col: Color) -> void:
	var rise := w / 2 * arc
	_panel(F, q, n, -w / 2, w / 2, y, y + h - rise, off, cls, col)
	if arc == 0.0: return
	var t := n.orthogonal() * w / 2
	for i in 8:
		var a := PI * i / 8
		var b := PI * (i + 1) / 8
		g.tri(cls, col, [_p(F, q + n * off, y + h - rise), _p(F, q + n * off + t * cos(a), y + h - rise + sin(a) * rise), _p(F, q + n * off + t * cos(b), y + h - rise + sin(b) * rise)])


func _win(F: Dictionary, q: Vector2, n: Vector2, r: Array) -> void:  # r: [y, width, height, arc]; F.trim round it, F.sash its bars; some are lit after dark
	_hole(F, q, n, r[1] + .3, r[0] - .15, r[2] + .3, r[3], .04, SOLID, F.trim)
	_hole(F, q, n, r[1], r[0], r[2], r[3], .06, SOLID, F.sash)
	_hole(F, q, n, r[1] - .14, r[0] + .07, r[2] - .14, r[3], .07, 1, Color(Color("#46545e"), WorldGenerator._hash(q.x + F.o.x, r[0] + q.y, 172)))
	if r[3] == 0.0: _panel(F, q, n, -r[1] / 2 + .07, r[1] / 2 - .07, r[0] + r[2] - .2, r[0] + r[2] - .07, .075, SOLID, Color("#20272c"))  # the shadow its head throws on the glass
	if r[1] > .5:  # a sill of sheet metal under it
		var at := _w(F, q)
		var right: Vector2 = F.u * n.orthogonal().x + F.v * n.orthogonal().y
		var out: Vector2 = F.u * n.x + F.v * n.y
		g._box(SOLID, F.trim.darkened(.3), Transform3D(Basis(Vector3(right.x, 0, right.y), Vector3.UP, Vector3(out.x, 0, out.y)), Vector3(at.x, F.by, at.y)), [-r[1] / 2 - .08, r[1] / 2 + .08, r[0] - .05, r[0], 0, .17])
	_panel(F, q, n, -.04, .04, r[0], r[0] + r[2] - .05, .09, SOLID, F.sash)
	var k := roundi(r[2] / .75)
	for i in range(1, k): _panel(F, q, n, -r[1] / 2, r[1] / 2, r[0] + r[2] * i / k - .025, r[0] + r[2] * i / k + .025, .09, SOLID, F.sash)


func _portal(F: Dictionary, q: Vector2, n: Vector2, r: Array, col: Color) -> void:
	_hole(F, q, n, r[1] + .4, r[0], r[2] + .2, r[3], .04, SOLID, F.trim)
	_hole(F, q, n, r[1], r[0], r[2], r[3], .07, WorldGenerator.WOOD, col)
	_panel(F, q, n, -.02, .02, r[0], r[0] + r[2] - .05, .09, SOLID, col.darkened(.5))


# One block x0..x1, back..front. P: h its height, col, cls (plaster), foot [height, colour], rows of windows [y, width, height, arc] with `step` metres between
# them on the `sides` (0 front, 1 left, 2 back, 3 right), bands [y0, y1, how far out] round it, roof [colour, rise, over] hipped, or gabled with `gable`.
func _block(F: Dictionary, x0: float, x1: float, back: float, front: float, P: Dictionary) -> void:
	var cls: int = P.get("cls", PLASTER)
	var ring := [Vector2(x1, front), Vector2(x0, front), Vector2(x0, back), Vector2(x1, back)]
	for i in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % 4]
		var n: Vector2 = (b - a).orthogonal().normalized()
		g.quad(cls, _aged(F, cls, P.col), _p(F, a, F.low), _p(F, b, F.low), _p(F, b, P.h), _p(F, a, P.h))
		if not i in P.get("sides", [0, 1, 2, 3]): continue
		var k := maxi(1, floori((a.distance_to(b) - 1.2) / P.get("step", 3.3)))
		for j in k: for w in P.get("rows", []): _win(F, a.lerp(b, (j + .5) / k) + n * P.get("over", 0.0), n, w)
	if P.has("foot"): _bx(F, PLASTER, Color(P.foot[1], .5), x0 - .07, x1 + .07, F.low, P.foot[0], back - .07, front + .07)
	for b in P.get("bands", []): _bx(F, SOLID, F.trim, x0 - b[2], x1 + b[2], b[0], b[1], back - b[2], front + b[2])
	if not P.has("roof"): return
	_gutters(F, x0, x1, back, front, P.h, P.roof[2], P.roof[1] > 0 and (x1 - x0 > front - back or P.get("ridge", "") == "x") or not P.has("gable"), x1 - x0 <= front - back and P.get("ridge", "") != "x" or not P.has("gable"))
	var o: float = P.roof[2]
	var hw := Vector2(x1 - x0, front - back) / 2 + Vector2(o, o)
	var c := Vector2(x0 + x1, back + front) / 2
	var l := Vector2(hw.x - (0.0 if P.has("gable") else hw.y), 0) if hw.x > hw.y or P.get("ridge", "") == "x" else Vector2(0, hw.y - (0.0 if P.has("gable") else hw.x))
	var top := func(q: Vector2) -> Vector2: return c + (q - c).clamp(-l, l)
	for i in 4:
		var a: Vector2 = c + (ring[i] - c).sign() * hw
		var b: Vector2 = c + (ring[(i + 1) % 4] - c).sign() * hw
		if P.has("gable") and top.call(a) == top.call(b):
			g.tri(cls, _aged(F, cls, P.col), [_p(F, ring[i], P.h), _p(F, ring[(i + 1) % 4], P.h), _p(F, (ring[i] + ring[(i + 1) % 4]) / 2, P.h + P.roof[1])])
			continue
		g.quad(ROOF, _aged(F, ROOF, P.roof[0]), _p(F, a, P.h), _p(F, b, P.h), _p(F, top.call(b), P.h + P.roof[1]), _p(F, top.call(a), P.h + P.roof[1]))
		if P.has("eaves"): g.quad(SOLID, F.trim, _p(F, a, P.h - .18), _p(F, b, P.h - .18), _p(F, b, P.h + .02), _p(F, a, P.h + .02))
		if P.has("verge"): for e in [[a, top.call(a)], [top.call(b), b]]: g.quad(SOLID, F.trim, _p(F, e[0], P.h - .24 + (P.roof[1] if e[0] == top.call(b) else 0.0)), _p(F, e[1], P.h - .24 + (P.roof[1] if e[1] == top.call(a) else 0.0)),
			_p(F, e[1], P.h + .04 + (P.roof[1] if e[1] == top.call(a) else 0.0)), _p(F, e[0], P.h + .04 + (P.roof[1] if e[0] == top.call(b) else 0.0)))


func _gutters(F: Dictionary, x0: float, x1: float, back: float, front: float, h: float, o: float, along: bool, across: bool) -> void:  # under the eaves, and a pipe down each corner
	if h < 2.4: return
	var tin := Color("#5d6163") if F.trim.v < .75 else Color("#b9bab6")
	for v in [front + o, back - o] if along else []: _bx(F, SOLID, tin, x0 - o, x1 + o, h - .1, h + .02, v - .02, v + .1)
	for x in [x0 - o, x1 + o] if across else []: _bx(F, SOLID, tin, x - .06, x + .06, h - .1, h + .02, back - o, front + o)
	for x in [x0 + .22, x1 - .22]:
		for v in [front + .1, back - .1]: _bx(F, SOLID, tin, x - .05, x + .05, F.low, h - .12, v - .05, v + .05)



func _text(F: Dictionary, text: String, q: Vector2, n: Vector2, y: float, cap: float, face: String, col: Color) -> void:  # its middle at q, facing n
	var right: Vector2 = F.u * n.orthogonal().x + F.v * n.orthogonal().y
	var out: Vector2 = F.u * n.x + F.v * n.y
	var o := _w(F, q)
	g.tri(SOLID, col, Array(MeshKit.xf(Signs.type(text, face, cap, y, 0.0), Transform3D(Basis(Vector3(right.x, 0, right.y), Vector3.UP, Vector3(out.x, 0, out.y)), Vector3(o.x, F.by, o.y)))))


func _tread(F: Dictionary, x0: float, x1: float, v0: float, v1: float, y: float, col: Color) -> void:  # one step or landing in front of the house, to walk on
	_bx(F, PLASTER, Color(col, .5), x0, x1, F.low - .6, y, v0, v1)
	var along := x1 - x0 > v1 - v0
	var w := v1 - v0 if along else x1 - x0
	var k := ceili(w / .45)  # in narrow strips: a deck's ends are round, and one broad one would reach half its width out over the steps beside it
	for i in k:
		var c := (v0 if along else x0) + (i + .5) * w / k
		g.decks.append([PackedVector2Array([_w(F, Vector2(x0, c) if along else Vector2(c, v0)), _w(F, Vector2(x1, c) if along else Vector2(c, v1))]), w / k / 2, WorldGenerator.deck_y.bind({y = F.by + y}, g.terrain)])


# Växjö teater (1849), after three photographs. Our guesses: the long sides beyond the middle, and the back.
func _theatre(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(1, 0))
	F.trim = Color("#e6d8ba")
	F.sash = Color("#46584c")
	var col := Color("#d9b878")
	_block(F, -8.2, 8.2, -46.8, 0, {h = 10.6, col = col, foot = [1.0, Color("#6f6b65")], bands = [[5.3, 5.6, .1], [10.0, 10.6, .4]], sides = [2], step = 3.8,
		rows = [[1.7, 1.3, 2.5, 1.0], [6.2, 1.3, 2.5, 0.0]], roof = [Color("#b0532f"), 3.6, .5]})
	_bx(F, PLASTER, col, -4.1, 4.1, F.low, 10.0, -.1, .25)
	var n := Vector2(0, 1)
	for x in [-6.1, 6.1]:
		_win(F, Vector2(x, 0), n, [1.7, 1.35, 2.5, 1.0])
		_win(F, Vector2(x, 0), n, [6.2, 1.35, 2.5, 0.0])
	for x in [-2.6, 0.0, 2.6]:
		_portal(F, Vector2(x, .25), n, [.9, 1.6, 3.4, 1.0], Color("#4a6a58"))
		_win(F, Vector2(x, .25), n, [6.0, 1.5, 3.3, 1.0])
	for x in [-3.85, -1.3, 1.3, 3.85]: _bx(F, SOLID, F.trim, x - .18, x + .18, 5.6, 10.0, 0, .36)
	_bx(F, PLASTER, F.trim, -4.1, 4.1, 10.6, 12.3, -.7, .4)
	_bx(F, SOLID, F.trim.darkened(.1), -4.3, 4.3, 12.3, 12.5, -.8, .55)
	_text(F, "THEATER", Vector2(0, .43), n, 11.05, .8, "abril-fatface", Color("#2c2a28"))
	for sx in [-1, 1]:
		for k in 13:  # b: a blind arch and a blind window, w: windows, d: the middle's tall ones over doors
			var q := Vector2(sx * 8.2, -1.95 - k * 3.57)
			var m := Vector2(sx, 0)
			match "bbwdddwbwbwbw"[k]:
				"b":
					for e in [[.3, F.trim, .03], [0.0, col.lightened(.12), .05]]:
						_hole(F, q, m, 1.3 + e[0], 1.7 - e[0] / 2, 2.6 + e[0], 1.0, e[2], PLASTER, e[1])
						_hole(F, q, m, 1.3 + e[0], 6.2 - e[0] / 2, 2.5 + e[0], 0.0, e[2], PLASTER, e[1])
				"d":
					_portal(F, q, m, [.5, 1.4, 3.4, 1.0], Color("#4a6a58"))
					_win(F, q, m, [6.0, 1.3, 3.2, 1.0])
				_:
					_win(F, q, m, [1.7, 1.3, 2.5, 1.0])
					_win(F, q, m, [6.2, 1.3, 2.5, 0.0])
	_tread(F, -4.6, 4.6, 0, 1.6, .88, Color("#8d8a84"))
	for k in 4: _tread(F, -4.6, 4.6, 1.6 + k * .36, 1.96 + k * .36, .7 - k * .18, Color("#8d8a84"))
	return 10.6


# Göta hovrätt, Jönköping (1650), after four photographs, all of the front. Our guesses: the ends and the back.
func _court(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(0, -1))
	var stone := Color("#ad9478")
	F.trim = Color("#96806a")
	F.sash = Color("#5d7264")
	_block(F, -15.1, 15.1, -15.2, 0, {h = 12.2, col = Color(stone, .5), foot = [2.7, Color("#94806c")], bands = [[2.65, 2.85, .12], [7.1, 7.3, .1], [11.8, 12.2, .4]],
		sides = [1, 2, 3], step = 3.3, rows = [[3.7, 1.6, 2.4, .2], [8.0, 1.7, 2.9, .4]], roof = [Color(Color("#7f9c8b"), .5), 4.6, .5]})
	var n := Vector2(0, 1)
	for x in [2.65, 5.9, 9.2, 12.5]: for sx in [-1, 1]:
		_win(F, Vector2(sx * x, 0), n, [3.7, 1.65, 2.4, .2])
		_win(F, Vector2(sx * x, 0), n, [8.0, 1.75, 2.9, .4])
	for x in [-14.7, -4.3, 4.3, 14.7]: for k in 13:  # strips of cut stone, every other one longer
		_bx(F, PLASTER, Color(stone.darkened(.12), .5), x - (.45 if k % 2 else .33), x + (.45 if k % 2 else .33), 2.85 + k * .68, 2.85 + k * .68 + .64, -.1, .1)
	_portal(F, Vector2.ZERO, n, [2.8, 1.7, 2.9, 1.0], Color("#40574a"))
	_bx(F, PLASTER, stone.lightened(.15), -.65, .65, 7.7, 10.5, 0, .3)  # the arms
	_bx(F, PLASTER, stone.lightened(.3), -.4, .4, 8.1, 9.4, .3, .42)
	# the dormer over the middle
	var dark := Color("#4f483c")
	_bx(F, SOLID, dark, -3.2, 3.2, 12.2, 12.8, -2.5, .2)
	_bx(F, WorldGenerator.WOOD, dark, -2.1, 2.1, 12.8, 15.1, -5.5, .1)
	_bx(F, SOLID, dark.darkened(.15), -2.4, 2.4, 15.1, 15.35, -5.5, .35)
	_win(F, Vector2(0, .1), n, [13.0, 1.6, 1.8, .4])
	g.tri(SOLID, dark, [_p(F, Vector2(2.4, .3), 15.35), _p(F, Vector2(-2.4, .3), 15.35), _p(F, Vector2(0, .3), 16.5)])
	for sx in [1, -1]:
		var a := Vector2(sx * 2.4, .35)
		var b := Vector2(sx * 2.4, -5.5)
		if sx < 0: g.quad(ROOF, SHEET, _p(F, a, 15.35), _p(F, b, 15.35), _p(F, Vector2(0, -5.5), 16.5), _p(F, Vector2(0, .35), 16.5))
		else: g.quad(ROOF, SHEET, _p(F, b, 15.35), _p(F, a, 15.35), _p(F, Vector2(0, .35), 16.5), _p(F, Vector2(0, -5.5), 16.5))
		_bx(F, PLASTER, Color("#5e4a3c"), sx * 3.5 - .5, sx * 3.5 + .5, 13.5, 18.0, -8.3, -7.4)
	_bx(F, SOLID, Color("#d8d8d4"), -.05, .05, 16.4, 22.0, -2.05, -1.95)
	# the double stair up to the door, with its railing, and the cellar door under it
	_tread(F, -1.8, 1.8, 0, 2.2, 2.75, Color("#a39486"))
	_panel(F, Vector2(0, 2.2), n, -.6, .6, 0, 1.9, .03, WorldGenerator.WOOD, Color("#4b3c30"))
	var rail := Color("#50685a")
	for sx in [-1, 1]:
		for k in 15:
			var x: float = sx * (1.8 + k * .42)
			var y := 2.75 - (k + 1) * .17
			_tread(F, minf(x, x + sx * .42), maxf(x, x + sx * .42), .3, 2.2, y, Color("#a39486"))
			for i in 2: _bx(F, SOLID, rail, x + sx * (.1 + i * .2) - .015, x + sx * (.1 + i * .2) + .015, y, y + .98, 2.08, 2.12)
			_bx(F, SOLID, rail, minf(x, x + sx * .42), maxf(x, x + sx * .42), y + .92, y + 1.02, 2.06, 2.14)
	for i in 19: _bx(F, SOLID, rail, -1.8 + i * .2 - .015, -1.8 + i * .2 + .015, 2.75, 3.72, 2.08, 2.12)
	_bx(F, SOLID, rail, -1.8, 1.8, 3.67, 3.77, 2.06, 2.14)
	return 12.2


# Jönköpings rådhus (1860, built as a school), after four photographs, all from the park. Our guesses: the ends and the back.
func _town_hall(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(.94, .34), -15.2)
	var white := Color("#cfd2d0")
	F.trim = Color("#dfe1de")
	F.sash = Color("#5a4f45")
	var sheet := Color(Color("#55595a"), .5)
	var foot := [.8, Color("#77746e")]
	var low := {h = 13.6, col = white, foot = foot, bands = [[5.2, 5.5, .12], [10.7, 10.95, .12], [13.0, 13.6, .5]], sides = [0, 2], step = 3.2,
		rows = [[1.6, 1.25, 2.6, 1.0], [6.6, 1.3, 2.7, 0.0], [11.4, 1.0, .9, 0.0]], roof = [sheet, 1.9, .55]}
	_block(F, -23.9, -7.5, -18.7, -.35, low)
	_block(F, 7.5, 23.8, -18.8, 0, low)
	var tall := {h = 17.0, col = white, foot = foot, bands = [[5.2, 5.5, .15], [10.7, 10.95, .15], [14.9, 15.1, .12], [16.2, 17.0, .7]], step = 2.7,
		rows = [[1.6, 1.2, 2.6, 1.0], [6.6, 1.25, 3.1, 1.0], [11.8, 1.1, 2.5, 1.0]], roof = [sheet, 1.5, .75]}
	_block(F, -33.3, -23.9, -20.7, 1.3, tall.merged({sides = [0, 1, 2]}))
	_block(F, 23.8, 33.2, -20.8, 1.35, tall.merged({sides = [0, 2, 3]}))
	_block(F, -7.5, 7.5, -21.9, 1.9, tall.merged({h = 17.6, sides = [2], bands = [[5.2, 5.5, .15], [10.7, 10.95, .15], [14.8, 15.0, .12], [16.8, 17.6, .75]]}, true))
	var n := Vector2(0, 1)
	for x in [-3.8, -1.9, 0.0, 1.9, 3.8]: _win(F, Vector2(x, 1.9), n, [11.7, 1.1, 2.5, 1.0])
	for x in [-2.9, 0.0, 2.9]: _win(F, Vector2(x, 1.9), n, [6.8, 1.7, 3.5, 1.0])
	for x in [-3.1, 3.1]: _win(F, Vector2(x, 1.9), n, [1.6, 1.4, 2.9, 1.0])
	for x in [-7.0, -5.3, 5.3, 7.0]: _bx(F, PLASTER, F.trim, x - .35, x + .35, 5.5, 14.8, 1.8, 2.02)
	_portal(F, Vector2(0, 1.9), n, [.55, 2.2, 3.9, 1.0], Color("#7a4d2c"))
	_bx(F, PLASTER, Color("#b9ab93"), -2.0, 2.0, 5.3, 5.55, 1.9, 3.1)  # the balcony
	_bx(F, PLASTER, Color("#b9ab93"), -2.0, 2.0, 5.55, 6.5, 2.95, 3.1)
	for sx in [-1, 1]:
		_bx(F, PLASTER, Color("#b9ab93"), minf(sx * 1.85, sx * 2.0), maxf(sx * 1.85, sx * 2.0), 5.55, 6.5, 1.9, 2.95)
		_bx(F, PLASTER, Color("#b9ab93"), sx * 1.7 - .15, sx * 1.7 + .15, 4.5, 5.3, 1.9, 2.8)
	_text(F, "RÅDHUS", Vector2(0, 1.95), n, 15.45, .75, "arimo", Color("#3a3631"))
	for k in 3: _tread(F, -2.6 - k * .35, 2.6 + k * .35, 1.9, 3.1 + k * .35, .52 - k * .17, Color("#8d8a84"))
	_bx(F, SOLID, Color("#dcdcd8"), -.06, .06, 18.5, 27.0, -5.06, -4.94)
	return 13.6


# Tändsticksmuseet, Jönköping (the match factory of 1848), after two photographs of the front. Our guesses: the ends and the back.
func _match_museum(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(-.41, .91), 13.4)
	var white := Color("#d4d5cf")
	var red := Color("#9c2a1d")
	F.trim = Color("#e4e4de")
	F.sash = red
	var WOOD: int = WorldGenerator.WOOD
	var n := Vector2(0, 1)
	for sx in [-1, 1]:
		_block(F, -22.4 if sx < 0 else 4.35, -4.35 if sx < 0 else 22.4, -9.4, 0, {h = 4.2, cls = WOOD, col = white, foot = [.35, Color("#77736c")], bands = [[4.0, 4.2, .3]],
			sides = [2, 1 if sx < 0 else 3], step = 2.5, rows = [[1.35, 1.25, 1.35, 0.0]], roof = [Color("#a5391f"), 2.9, .45], gable = true})
		for x in [6.0, 8.45, 10.9, 15.7, 18.1, 20.5]: _win(F, Vector2(sx * x, 0), n, [1.35, 1.25, 1.35, 0.0])
		_portal(F, Vector2(sx * 13.3, 0), n, [.1, 1.2, 2.3, 0.0], red if sx < 0 else Color("#cf7f22"))
		_bx(F, WOOD, white, sx * 13.4 - .75, sx * 13.4 + .75, 4.2, 5.9, -2.6, -.5)  # the dormers
		_win(F, Vector2(sx * 13.4, -.5), n, [4.5, .9, 1.15, 0.0])
		_bx(F, SOLID, F.trim, sx * 13.4 - .95, sx * 13.4 + .95, 5.9, 6.05, -3.0, -.3)
		_bx(F, WorldGenerator.BRICK, Color("#9a3527"), sx * 14.7 - .4, sx * 14.7 + .4, 6.0, 8.4, -5.2, -4.4)
		for y in [1.35, 4.55]: _win(F, Vector2(sx * 2.45, 1.2), n, [y, 1.25, 1.35, 0.0])
	_block(F, -4.35, 4.35, -9.4, 1.2, {h = 7.6, cls = WOOD, col = white, foot = [.35, Color("#77736c")], bands = [[3.9, 4.05, .06], [7.1, 7.6, .4]], sides = []})
	_block(F, -4.45, 4.3, -14.0, -9.4, {h = 4.2, cls = WOOD, col = white, foot = [.35, Color("#77736c")], bands = [[4.0, 4.2, .3]], sides = [2], step = 2.5,
		rows = [[1.35, 1.25, 1.35, 0.0]], roof = [Color("#a5391f"), 1.8, .45]})
	_portal(F, Vector2(0, 1.2), n, [.1, 1.9, 2.5, 0.0], red)
	_clock(F, Vector2(0, 1.2), n, 5.45, .7, Color("#24221f"), Color("#f2f1ea"))
	_bx(F, SOLID, Color("#dcdcd8"), -.05, .05, 7.6, 15.0, -4.05, -3.95)
	return 4.2


# Växjö's station and town hall (White, 2021), after five photographs: two dark storeys, and on them four of coloured glass sheets whose north side leans
# in 11 m. The measures are worked out from the view down the tracks. Our guesses: the order of the sheets and the ground floor of the ends and the south side.
func _station(F: Dictionary, poly: PackedVector2Array) -> float:
	F.worn = 1
	_frame(F, poly, Vector2(.12, -.99), -27.6)
	var L := 53.5
	var D := -24.0
	var notch := [-10.4, 3.1]  # the glazed way in
	var dark := Color("#2d2b2a")
	var wood := Color("#5d483e")
	var pane := func(a: Vector2, b: Vector2, y0: float, y1: float, w: float, tint: Color) -> void:  # a row of panes along a wall, seen from the left of a-b
		var k := maxi(1, roundi(a.distance_to(b) / w))
		var n := (b - a).orthogonal().normalized()
		for i in k:
			var q := a.lerp(b, (i + .5) / k)
			var hw := a.distance_to(b) / k / 2 - .06
			_panel(F, q, n, -hw, hw, y0, y1, .05, 1, Color(tint, WorldGenerator._hash(q.x + y0, q.y, 173)))
	var glass := Color("#51626c")
	for b in [[notch[1], L, 0.0], [-L, notch[0], 0.0], [notch[0], notch[1], -1.8]]:
		var mid: bool = b[2] < 0
		_bx(F, WorldGenerator.WOOD, dark, b[0] + (0.0 if mid else .5 if b[0] < 0 else 0.0), b[1] - (.5 if b[1] == L else 0.0), F.low, 4.2, D + .5, b[2] - (0.0 if mid else .5))
		_bx(F, WorldGenerator.WOOD, wood, b[0], b[1], 4.2, 5.4, D, b[2])
		_bx(F, SOLID, dark, b[0], b[1], 5.4, 8.6, D, b[2])
		var out: float = b[2] - (0.0 if mid else .5)
		pane.call(Vector2(b[1] - (.6 if mid else 1.0), out), Vector2(b[0] + (.6 if mid else 1.0), out), .15 if mid else .5, 3.9, 2.4 if mid else 3.0, glass)
		pane.call(Vector2(b[1], b[2]), Vector2(b[0], b[2]), 5.45, 8.5, 2.6, glass)
	pane.call(Vector2(-L + 1.5, D + .5), Vector2(L - 1.5, D + .5), .5, 3.9, 3.4, glass)
	pane.call(Vector2(-L, D), Vector2(L, D), 5.45, 8.5, 2.6, Color("#4a4340"))
	for sx in [-1, 1]:
		var a := Vector2(sx * (L - .5), -1.5 if sx < 0 else D + 1.5)
		pane.call(a, Vector2(a.x, D + 1.5 if sx < 0 else -1.5), .3, 3.9, 2.6, glass)
		pane.call(Vector2(sx * L, 0.0 if sx < 0 else D), Vector2(sx * L, D if sx < 0 else 0.0), 5.45, 8.5, 2.6, Color("#33343a"))
	var n := Vector2(0, 1)
	var pale := Color("#dcdcd6")
	_text(F, "STATION", Vector2((notch[0] + notch[1]) / 2, -1.7), n, 4.45, .75, "arimo", pale)
	_text(F, "VÄXJÖ KOMMUNHUS", Vector2(-L - .1, -11), Vector2(-1, 0), 4.4, .8, "arimo", pale)
	_text(F, "STATION", Vector2(L + .1, -12), Vector2(1, 0), 4.45, .75, "arimo", pale)
	# the sheets: from the foot's corners up to the top's, each side in four rows
	var foot := [Vector2(L, 0), Vector2(-L, 0), Vector2(-L, D), Vector2(L, D)]
	var top := [Vector2(L - .8, -11.2), Vector2(3.5 - L, -11.2), Vector2(3.5 - L, D), Vector2(L - .8, D)]
	var kinds := [Color("#b9beb4"), Color("#8f9a97"), Color("#bfb284"), Color("#a9aea0"), Color("#d0d1c8"), Color("#98402a")]
	for i in 4:
		var j := (i + 1) % 4
		g.quad(SOLID, Color("#3b4144"), _p(F, foot[i], 8.6), _p(F, foot[j], 8.6), _p(F, top[j], 22.8), _p(F, top[i], 22.8))
		var up := (_p(F, foot[j], 8.6) - _p(F, foot[i], 8.6)).cross(_p(F, top[i], 22.8) - _p(F, foot[i], 8.6)).normalized() * .06
		if up.dot(_p(F, foot[i], 8.6) - _p(F, (foot[i] + foot[(i + 2) % 4]) / 2, 8.6)) < 0: up = -up
		var k := roundi(foot[i].distance_to(foot[j]) / 1.25)
		for row in 4:
			var at := func(s: float, t: float) -> Vector3: return _p(F, foot[i].lerp(foot[j], s).lerp(top[i].lerp(top[j], s), t), 8.6 + 14.2 * t) + up
			var t0 := row / 4.0 + .006
			var t1 := (row + 1) / 4.0 - .006
			for c in k:
				var x: float = lerpf(foot[i].x, foot[j].x, (c + .5) / k)
				var h := WorldGenerator._hash(c, row + i * 4, 174)
				var open: bool = i == 0 and x > notch[0] and x < notch[1]  # above the way in it is all glass
				var cls := 1 if open or h < .36 else SOLID
				var col: Color = Color(glass, WorldGenerator._hash(c, row + i * 4, 175)) if cls == 1 else kinds[5] if h > .93 else kinds[int((h - .36) / .57 * 4.99)]
				if i == 3 and cls == SOLID and h < .8: col = col.lerp(kinds[2], .6)  # the west end is the yellow one
				g.quad(cls, col, at.call((c + .03) / k, t0), at.call((c + .97) / k, t0), at.call((c + .97) / k, t1), at.call((c + .03) / k, t1))
	_lid(F, PackedVector2Array(top), 22.8, Color("#8d9190"))
	_bx(F, SOLID, Color("#6d7274"), -20, 12, 22.8, 24.0, D + 2.5, D + 7.5)  # machines on the roof
	return 8.6


# ---------- the well-known houses of the towns, by their rows in known_houses.gd ----------

func _own_floor(F: Dictionary, q: Vector2) -> Dictionary:  # the same directions, the floor level with the ground at q
	var H := F.duplicate()
	var w := _w(F, q)
	if g.terrain: H.by = maxf(F.by, g.height(w.x, w.y) + .1)
	H.low = F.by - H.by - .3
	return H


func _panes(F: Dictionary, q: Vector2, n: Vector2, x0: float, x1: float, y0: float, y1: float, w: float, frame: Color) -> void:  # a row of panes in a frame
	_panel(F, q, n, x0, x1, y0, y1, .05, SOLID, frame)
	var k := maxi(1, roundi((x1 - x0) / w))
	for i in k: _panel(F, q, n, x0 + (x1 - x0) * i / k + .06, x0 + (x1 - x0) * (i + 1) / k - .06, y0 + .07, y1 - .07, .08, 1, Color(Color("#46545e"), WorldGenerator._hash(q.x + F.o.x + x0 + i, q.y + F.o.y + y0, 176)))


func _house(F: Dictionary, poly: PackedVector2Array) -> float:
	var row: Dictionary = F.s.row
	var cls := {"solid": SOLID, "roof": ROOF, "wood": WorldGenerator.WOOD, "brick": WorldGenerator.BRICK, "plaster": PLASTER}
	var top := 0.0
	_frame(F, poly, row.out)
	F.worn = row.get("worn", 2)
	for P: Dictionary in row.parts:
		var c := Vector2(P.x[0] + P.x[1], P.v[0] + P.v[1]) / 2
		var H := _own_floor(F, P.get("floor", Vector2(c.x, P.v[1])))
		H.trim = P.get("trim", Color.WHITE)
		H.sash = P.get("sash", H.trim)
		var B := P.duplicate()
		B.cls = cls[P.get("cls", "plaster")]
		_block(H, P.x[0], P.x[1], P.v[0], P.v[1], B)
		top = maxf(top, H.by - F.by + P.h)
		for b in P.get("boxes", []): _bx(H, cls[b[0]], b[1], b[2], b[3], b[4], b[5], b[6], b[7])
		var side := func(i: int, right: float, off: float) -> Array:  # the point, its wall's outside
			var n: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][i]
			return [Vector2(P.x[1 if n.x > 0 else 0] if n.x else c.x, P.v[1 if n.y > 0 else 0] if n.y else c.y) + n.orthogonal() * right + n * off, n]
		for t in P.get("treads", []): _tread(H, t[0], t[1], t[2], t[3], t[4], Color("#a39e94"))
		for p in P.get("posts", []):
			var n: Vector2 = side.call(p[0], 0.0, 0.0)[1]
			var hw: float = ((P.v[1] - P.v[0]) if n.x else (P.x[1] - P.x[0])) / 2 - p[4] / 2
			var k := maxi(1, roundi(hw * 2 / p[1]))
			for i in k + 1:
				var q: Vector2 = side.call(p[0], -hw + hw * 2 * i / k, 0.0)[0]
				var r := Vector2(p[5], p[4] / 2) if n.x else Vector2(p[4] / 2, p[5])
				_bx(H, PLASTER, p[6], q.x - r.x, q.x + r.x, p[2], p[3], q.y - r.y, q.y + r.y)
		if P.has("mansard"):  # steep up to its bend, a low hipped roof over that
			var m: Array = P.mansard
			var foot := Vector2(P.x[1] - P.x[0], P.v[1] - P.v[0]) / 2 + Vector2(.3, .3)
			var bend := foot - Vector2(m[2], m[2])
			var s := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
			for i in 4: g.quad(ROOF, _aged(H, ROOF, m[0]), _p(H, c + s[i] * foot, P.h), _p(H, c + s[(i + 1) % 4] * foot, P.h), _p(H, c + s[(i + 1) % 4] * bend, P.h + m[1]), _p(H, c + s[i] * bend, P.h + m[1]))
			_block(H, c.x - bend.x, c.x + bend.x, c.y - bend.y, c.y + bend.y, {h = P.h + m[1], col = m[0], cls = ROOF, sides = [], roof = [m[0], m[3] if m.size() > 3 else 1.6, .05]})
		for w in P.get("wins", []):
			var q: Array = side.call(w[0], w[1], w[3] if w.size() > 3 else 0.0)
			_win(H, q[0], q[1], w[2])
		for d in P.get("doors", []):
			var q: Array = side.call(d[0], d[1], d[4] if d.size() > 4 else 0.0)
			_portal(H, q[0], q[1], d[2], d[3])
		for p in P.get("panes", []):
			var q: Array = side.call(p[0], 0.0, p[7] if p.size() > 7 else 0.0)
			_panes(H, q[0], q[1], p[1], p[2], p[3], p[4], p[5], p[6])
		for t in P.get("text", []):
			var q: Array = side.call(t[1], t[2], t[6] if t.size() > 6 else .1)
			_text(H, t[0], q[0], q[1], t[3], t[4], "arimo", t[5])
	for P: Dictionary in row.get("shapes", []):
		var H := _own_floor(F, Vector2(P.floor[0], P.floor[1]))
		var ring := PackedVector2Array()
		if not P.has("ring"): for q in poly: ring.append(Vector2((q - F.o).dot(F.u), (q - F.o).dot(F.v)))
		elif P.ring is String: for i in 32: ring.append(Vector2(P.floor[0], P.floor[1]) + Vector2.from_angle(TAU * i / 32) * 21.0)
		else: for q in P.ring: ring.append(Vector2(q[0], q[1]))
		if ring[0] == ring[-1]: ring.remove_at(ring.size() - 1)
		if Geometry2D.is_point_in_polygon((ring[0] + ring[1]) / 2 + (ring[1] - ring[0]).orthogonal().normalized() * .1, ring): ring.reverse()
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			g.quad(cls[P.get("cls", "plaster")], _aged(H, cls[P.get("cls", "plaster")], P.col), _p(H, a, H.low), _p(H, b, H.low), _p(H, b, P.h), _p(H, a, P.h))
			var hw: float = a.distance_to(b) / 2 - P.get("inset", 0.0)
			if hw > .8 and (a.y + b.y) / 2 > P.get("open", 0.0): for w in P.get("glass", []): for k in w[2]:
				_panes(H, (a + b) / 2, (b - a).orthogonal().normalized(), -hw, hw, w[0] + k * w[1], w[0] + k * w[1] + w[3], w[4], P.col)
		_lid(H, ring, P.h, Color("#54585a"))
		top = maxf(top, H.by - F.by + P.h)
	return top


# Råslätt, Jönköping (1966-72), the long eight-storey blocks painted in fields of colour, after one photograph (peach, white and lilac over grey concrete, glazed
# balconies in stacks). Our guesses: the other blocks' colours, which side the balconies are on and the ground floor.
const SLABS := [["#e2ac8c", "#d9d2cc", "#a9a6bd"], ["#8fa9bd", "#dcd9cf", "#5f7f9c"], ["#e0c27a", "#dcd5c4", "#cf8f5c"], ["#9db59a", "#dbd8c8", "#c9b26c"], ["#c98f86", "#ded6cd", "#b9b3b0"]]

func _slab(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(-.6, .8))
	F.worn = 2 + int(WorldGenerator._hash(F.o.x, F.o.y, 181) * 3)  # some blocks repainted later than others
	var fl := 2.75
	var h: float = F.s.levels * fl + .6
	var hl := poly[0].distance_to(poly[1]) / 2
	var hd := poly[1].distance_to(poly[2]) / 2
	if hd > hl: hl = hd; hd = poly[0].distance_to(poly[1]) / 2
	var pal: Array = SLABS[int(WorldGenerator._hash(F.o.x, F.o.y, 178) * SLABS.size())]
	var lean := 1.0 if WorldGenerator._hash(F.o.x, F.o.y, 179) < .5 else -1.0
	var grey := Color(Color("#a29c8c"), .5)
	var units := maxi(1, roundi(hl * 2 / 21.5))
	_bx(F, PLASTER, grey, -hl, hl, F.low, h, -hd * 2, 0)
	_bx(F, SOLID, Color("#4f5254"), -hl - .05, hl + .05, h, h + .25, -hd * 2 - .05, .05)
	for s in 4:
		var n: Vector2 = [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)][s]
		var q := Vector2(n.x * hl, -hd + n.y * hd)
		var w := hl if n.x == 0 else hd
		var cols := units * 6 if n.x == 0 else 3
		var dx := w * 2 / cols
		for k in int(F.s.levels):
			var y := .5 + k * fl
			for c in cols:
				var x := -w + c * dx
				var field := int(posmod(floori((c + lean * k * .8 + s * 2) / 5.0), 3))
				_panel(F, q, n, x, x + dx, y + 2.15, y + fl + .75, .04, PLASTER, _aged(F, PLASTER, Color(pal[field])))  # the painted band under the windows above
				if n.x and c == 1: continue
				_panel(F, q, n, x + dx / 2 - .85, x + dx / 2 + .85, y + .75, y + 2.1, .05, SOLID, Color("#e6e4de"))
				for e in [-.8, .04]: _panel(F, q, n, x + dx / 2 + e, x + dx / 2 + e + .76, y + .82, y + 2.03, .07, 1, Color(Color("#46545e"), WorldGenerator._hash(q.x + F.o.x + c * 2 + e, y + F.o.y + s, 180)))
	for u in units:
		var x := -hl + (u + .5) * hl * 2 / units
		_bx(F, PLASTER, Color("#8d8f8f"), x - 2, x + 2, h, h + 2.3, -hd - 2, -hd + 2)
		_bx(F, SOLID, Color("#5a4a42"), x - .8, x + .8, 0, 2.3, -hd * 2 - .1, -hd * 2 + .1)
		_bx(F, SOLID, Color("#c9c6bd"), x - 1.4, x + 1.4, 2.45, 2.6, -hd * 2 - 1.4, -hd * 2)
		for e in [-6.0, 6.0]:
			var paint := Color(pal[(u + (1 if e > 0 else 0)) % 3])
			_bx(F, PLASTER, paint, x + e - 2.1, x + e + 2.1, F.low, h - .3, 0, 1.5)
			for k in int(F.s.levels): _panes(F, Vector2(x + e, 1.5), Vector2(0, 1), -1.9, 1.9, .5 + k * fl + 1.0, .5 + k * fl + 2.5, .95, Color("#e6e4de"))
	return h


# Smålands museum, Växjö, after five photographs and its article on Swedish Wikipedia: the white hall of 1885 on the hill, its way in to the east; joined to
# its west side the red house of 1935; along the street the long house of 1995, black and brown boards on a pale frame; a glass way between them. Each has
# its own floor, as the ground falls four metres. Our guesses: all heights, the red house's windows and most of the long house's north side.
func _museum(F: Dictionary, _poly: PackedVector2Array) -> float:
	var part := func(o: Vector2, u: Vector2, at_: Vector2) -> Dictionary:  # directions as _frame's, the floor level with the ground at at_
		var by: float = maxf(F.by, g.height(at_.x, at_.y) + .1) if g.terrain else F.by
		return {o = o, u = u, v = -u.orthogonal(), by = by, low = F.by - by - .3, s = F.s}
	var n := Vector2(0, 1)
	var red := Color("#97503f")
	var glass := Color("#46545e")
	var granite := Color("#55575a")
	var sheet := Color(Color("#87928f"), .5)
	var pane := func(H: Dictionary, q: Vector2, m: Vector2, x0: float, x1: float, y0: float, y1: float, w: float, frame: Color) -> void:  # a row of panes in a frame
		_panel(H, q, m, x0, x1, y0, y1, .05, SOLID, frame)
		var k := maxi(1, roundi((x1 - x0) / w))
		for i in k: _panel(H, q, m, x0 + (x1 - x0) * i / k + .06, x0 + (x1 - x0) * (i + 1) / k - .06, y0 + .07, y1 - .07, .08, 1, Color(glass, WorldGenerator._hash(q.x + i, q.y + y0, 176)))

	# the hall of 1885: low galleries with arcades round a higher middle, and the portal
	var W: Dictionary = part.call(Vector2(127.5, 500.6), Vector2(.1657, -.9862), Vector2(129.5, 488.7))
	var white := Color("#dcdbd6")
	W.trim = Color("#e8e7e2")
	W.sash = Color("#34383a")
	_block(W, -12.1, 12.1, -15.2, 0, {h = 4.6, col = white, foot = [.3, granite], bands = [[1.98, 2.1, .07], [4.15, 4.28, .08], [4.4, 4.6, .22]], sides = []})
	_bx(W, ROOF, sheet, -12.3, 12.3, 4.6, 4.68, -15.2, .2)
	_block(W, -10.4, 10.4, -15.2, -2.2, {h = 6.0, col = white, bands = [[5.75, 6.0, .25]], sides = [], roof = [sheet, 2.3, .3], gable = true})
	for sx in [-1, 1]:
		for b in [[11.35, .85, 6.0, -1.6, .14], [10.0, .7, 7.3, -3.7, -2.0]]:  # the corners' piers
			_bx(W, PLASTER, white, sx * b[0] - b[1], sx * b[0] + b[1], W.low, b[2], b[3], b[4])
			_bx(W, SOLID, W.trim, sx * b[0] - b[1] - .1, sx * b[0] + b[1] + .1, b[2] - .18, b[2], b[3] - .1, b[4] + .1)
		_panel(W, Vector2(sx * 6.75, 0), n, -3.7, 3.7, 3.0, 4.15, .02, WorldGenerator.BRICK, red)
		for k in 5: _win(W, Vector2(sx * (4.05 + k * 1.35), 0), n, [2.25, .95, 1.5, 1.0])
		for k in 11: _panel(W, Vector2(sx * (3.4 + k * .68), 0), n, -.03, .03, .45, 1.85, .02, PLASTER, white.darkened(.16))
		_panel(W, Vector2(sx * 12.1, -8.3), Vector2(sx, 0), -6.6, 6.6, 3.0, 4.15, .02, WorldGenerator.BRICK, red)
		for k in 9: _win(W, Vector2(sx * 12.1, -2.9 - k * 1.35), Vector2(sx, 0), [2.25, .95, 1.5, 1.0])
		for x in [3.75, 6.05, 8.35]: _panel(W, Vector2(sx * x, -2.2), n, -.4, .4, 4.95, 5.45, .03, WorldGenerator.BRICK, red)
		for x in [4.9, 7.2]: _win(W, Vector2(sx * x, -2.2), n, [4.95, .8, .5, 0.0])
		for k in 2: _win(W, Vector2(sx * 3.05, .9 + k * 1.2), Vector2(sx, 0), [2.25, .6, 1.5, 1.0])
	_bx(W, PLASTER, white, -3.05, 3.05, W.low, 5.8, -2.2, 3.1)
	_bx(W, SOLID, W.trim, -3.35, 3.35, 5.8, 6.1, -2.2, 3.4)
	_bx(W, PLASTER, white, -1.95, 1.95, 6.1, 7.0, 1.9, 2.9)
	_bx(W, SOLID, W.trim, -2.1, 2.1, 7.0, 7.12, 1.75, 3.05)
	_text(W, "MUSEUM", Vector2(0, 2.93), n, 6.36, .42, "arimo", Color("#c39a3e"))
	for sx in [-1, 1]:
		_bx(W, PLASTER, granite, sx * 2.35 - .8, sx * 2.35 + .8, W.low, .5, 3.0, 3.25)
		_bx(W, SOLID, W.trim, sx * 2.5 - .3, sx * 2.5 + .3, .5, 5.8, 3.0, 3.22)
	_hole(W, Vector2(0, 3.1), n, 3.2, .5, 4.6, 1.0, .03, SOLID, W.trim)
	_portal(W, Vector2(0, 3.1), n, [.5, 2.2, 4.0, 1.0], Color("#3c4044"))
	_hole(W, Vector2(0, 3.1), n, 1.96, 3.42, .98, 1.0, .1, 1, Color(glass, .5))
	for x in [-.52, .52]: _panel(W, Vector2(x, 3.1), n, -.36, .36, 2.3, 3.1, .1, 1, Color(glass, .5))
	_tread(W, -1.9, 1.9, 3.1, 4.3, .5, Color("#8f8580"))
	for k in 3: _tread(W, -1.9, 1.9, 4.3 + k * .4, 4.7 + k * .4, .35 - k * .15, Color("#8f8580"))

	# the red house of 1935
	var R: Dictionary = part.call(W.o, W.u, Vector2(99.2, 521.5))
	R.trim = Color("#d8cfb6")
	R.sash = Color("#4e5a58")
	var rows := [[1.4, 1.2, 1.7, 0.0], [4.6, 1.3, 1.7, 0.0]]
	var hip := Color(Color("#66757c"), .5)
	_block(R, -12.6, 12.0, -45.2, -23.2, {h = 7.4, col = red, foot = [.7, Color("#b5ae9d")], bands = [[7.1, 7.4, .35]], sides = [1, 2, 3], step = 4.2, rows = rows, roof = [hip, 2.8, .6]})
	_block(R, -7.2, 6.5, -49.0, -45.0, {h = 6.8, col = red, foot = [.7, Color("#b5ae9d")], bands = [[6.6, 6.8, .2]], sides = [1, 2, 3], step = 4.2, rows = rows})
	_bx(R, ROOF, hip, -7.4, 6.7, 6.8, 6.9, -49.2, -45.0)
	_block(R, -11.6, 11.0, -23.4, -15.1, {h = 6.6, col = red, sides = [1, 3], step = 3.5, rows = [[4.4, 1.2, 1.5, 0.0]]})
	_bx(R, ROOF, hip, -11.8, 11.2, 6.6, 6.7, -23.2, -15.1)

	# the long house of 1995: its roof rises to the street in two slopes, its east end leans
	var L: Dictionary = part.call(Vector2(115.5, 536.75), Vector2(.9865, .1636), Vector2(77.8, 530.5))
	var pale := Color("#d0c6a8")
	var boards := Color("#392e29")
	var line := [Vector2(0, 9.0), Vector2(-5.6, 8.6), Vector2(-12.5, 7.4)]  # the roof from the street: [v, height]
	var w0 := -38.2
	var e0 := 36.6
	g.quad(PLASTER, pale, _p(L, Vector2(e0, 0), L.low), _p(L, Vector2(w0, 0), L.low), _p(L, Vector2(w0, 0), 9.0), _p(L, Vector2(e0, 0), 9.0))
	g.quad(PLASTER, pale, _p(L, Vector2(w0, -12.5), L.low), _p(L, Vector2(e0, -12.5), L.low), _p(L, Vector2(e0, -12.5), 7.4), _p(L, Vector2(w0, -12.5), 7.4))
	for k in 2:
		var a: Vector2 = line[k]
		var b: Vector2 = line[k + 1]
		for x in [w0, e0]: g.quad(PLASTER, pale, _p(L, Vector2(x, a.x), L.low), _p(L, Vector2(x, b.x), L.low), _p(L, Vector2(x, b.x), b.y), _p(L, Vector2(x, a.x), a.y))
		var o: float = .3 if k else 0.0
		var i: float = 0.0 if k else .3
		g.quad(ROOF, sheet, _p(L, Vector2(e0 + .2, a.x + i), a.y + .06), _p(L, Vector2(w0 - .2, a.x + i), a.y + .06), _p(L, Vector2(w0 - .2, b.x - o), b.y + .06), _p(L, Vector2(e0 + .2, b.x - o), b.y + .06))
	for b in [[-38.0, -7.0], [4.5, 36.5]]:
		var c := Vector2((b[0] + b[1]) / 2, 0)
		var hw: float = (b[1] - b[0]) / 2
		_panel(L, c, n, -hw, hw, L.low, 7.0, .06, WorldGenerator.WOOD, boards)
		for k in 9: _panel(L, c, n, -hw, hw, 6.9 - k * .95, 6.96 - k * .95, .12, SOLID, boards.lightened(.25))
	pane.call(L, Vector2((w0 + e0) / 2, 0), n, -37.0, 37.0, 7.45, 8.6, 1.65, Color("#bdb698"))
	pane.call(L, Vector2(9.0, -12.5), -n, -27.4, 27.4, 6.0, 7.1, 1.65, Color("#bdb698"))
	pane.call(L, Vector2(25.5, -12.5), -n, -7.5, 7.5, .1, 5.3, 1.9, Color("#3b4144"))
	for x in [-26.0, -22.5]: pane.call(L, Vector2(x, .1), n, -.7, .7, 0.0, 2.9, .7, Color("#6f8478"))
	_text(L, "SMÅLANDS", Vector2(-33.4, .14), n, 5.5, .62, "arimo", Color("#ddd6c4"))
	_text(L, "MUSEUM", Vector2(-33.4, .14), n, 4.5, .62, "arimo", Color("#ddd6c4"))
	var west := Vector2(-1, 0)
	_disc(L, Vector2(w0, -6.9), west, 6.7, .72, .03, Color("#8a8a78"))
	_disc(L, Vector2(w0, -6.9), west, 6.7, .58, .05, Color("#3a444a"))
	pane.call(L, Vector2(w0, -6.7), west, -.2, .2, 3.9, 5.6, .4, Color("#8a8a78"))
	pane.call(L, Vector2(w0, -9.6), west, -1.3, 1.3, .1, 3.3, 1.3, Color("#4e6458"))
	var lean := func(v: float, y: float) -> Vector3: return _p(L, Vector2(lerpf(38.2, 36.9, (y - L.low) / (8.4 - L.low)), v), y)
	g.quad(WorldGenerator.WOOD, boards.darkened(.45), lean.call(-10.4, L.low), lean.call(-.1, L.low), lean.call(-.1, 8.4), lean.call(-10.4, 8.4))
	for v in [-.1, -10.4]: g.quad(SOLID, pale.darkened(.2), _p(L, Vector2(e0, v), L.low), lean.call(v, L.low), lean.call(v, 8.4), _p(L, Vector2(e0, v), 8.4))
	g.quad(ROOF, sheet, _p(L, Vector2(e0, -.1), 8.4), lean.call(-.1, 8.4), lean.call(-10.4, 8.4), _p(L, Vector2(e0, -10.4), 8.4))
	for k in 10:
		var y := 7.9 - k * .95
		if y > L.low: g.quad(SOLID, Color("#6b6864"), lean.call(-10.4, y) + Vector3(L.u.x, 0, L.u.y) * .04, lean.call(-.1, y) + Vector3(L.u.x, 0, L.u.y) * .04, lean.call(-.1, y + .06) + Vector3(L.u.x, 0, L.u.y) * .04, lean.call(-10.4, y + .06) + Vector3(L.u.x, 0, L.u.y) * .04)
	pane.call(L, Vector2(e0, -11.4), Vector2(1, 0), -.8, .8, 0.0, 6.2, .8, Color("#8a8f8c"))
	_block(L, -7.0, 4.5, -.2, 5.9, {h = 6.7, col = pale, sides = []})  # out towards the street: pale slats before glass
	_bx(L, ROOF, sheet, -7.1, 4.6, 6.7, 6.85, -.1, 6.0)
	_panel(L, Vector2(-1.25, 5.9), n, -5.2, 5.2, .3, 6.3, .04, 1, Color(glass, .7))
	for k in 20: _panel(L, Vector2(-6.4 + k * .54, 5.9), n, -.09, .09, .2, 6.4, .14, SOLID, Color("#ddd8c8"))
	_bx(L, 1, Color(glass, .2), 27.5, 30.5, 8.4, 10.4, -8.5, -5.5)  # the lift's glass box
	_bx(L, SOLID, pale, 27.3, 30.7, 10.4, 10.6, -8.7, -5.3)

	# the glass way between them, bent on its east side
	var way := PackedVector2Array()
	var corners := [Vector2(99.2, 521.5), Vector2(99.7, 517.1), Vector2(100.1, 512.3), Vector2(101.7, 512.3), Vector2(102.3, 508.6), Vector2(105.7, 509.0), Vector2(105.5, 511.6), Vector2(108.8, 514.0),
		Vector2(110.9, 516.3), Vector2(112.6, 519.7), Vector2(112.9, 523.1)]
	for i in corners.size():
		var b: Vector2 = corners[(i + 1) % corners.size()]
		var k := maxi(1, roundi(corners[i].distance_to(b) / 1.3))
		for j in k: way.append(corners[i].lerp(b, float(j) / k))
	if Geometry2D.is_polygon_clockwise(way): way.reverse()
	var G := {o = Vector2.ZERO, u = Vector2(1, 0), v = Vector2(0, 1), by = R.by}
	_sheets(G, way, [R.low, 0.0, 2.6, 4.3, 4.6], func(i: int, k: int, _m: Vector2) -> Array: return [SOLID, granite] if k == 0 else [SOLID, pale] if k == 3 else [1, Color(glass, WorldGenerator._hash(i, k, 177))])
	_lid(G, way, 4.6, Color("#8d9190"))
	return L.by - F.by + 8.4
