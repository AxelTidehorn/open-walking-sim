# Landmarks drawn one by one from photographs (#120, Experiment), each on its own outline from OSM: found by name, taken out and drawn again the way
# churches.gd does it, whose drawing helpers it uses.
extends "res://world/churches.gd"

const PLASTER := WorldGenerator.PLASTER

# name in OSM -> the function that draws it
const DRAWN := {"kulturhuset spira": "_spira"}


func _init(gen: WorldGenerator, D: Dictionary) -> void:
	super(gen, {b = [], poi = []})
	for q in D.poi:
		if not DRAWN.has(String(q[1]).to_lower()): continue
		for i in D.b.size(): if WorldGenerator.in_poly(Vector2(q[2], q[3]), WorldGenerator.pts(D.b[i][1])): at[i] = {name = q[1], draw = DRAWN[String(q[1]).to_lower()]}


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
