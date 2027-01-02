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

# The owner's models by Munksjön (assets/munksjon): OSM way -> a point in the house on Jönköping's map
const MODELS := {
	atollen = {310249113: Vector2(312, -191), 310249114: Vector2(365, -143), 310249115: Vector2(292, -143), 319307947: Vector2(186, -273), 319307948: Vector2(220, -255), 319307949: Vector2(253, -237)},
	rattscentrum = {137461556: Vector2(-8, -116), 152482274: Vector2(4, -32), 1172653883: Vector2(25, -87), 137461564: Vector2(-65, -111), 840259047: Vector2(-57, -44), 840259049: Vector2(-99, -2)},
	campus = {23118740: Vector2(-397, 243), 137540886: Vector2(-384, 216), 99189274: Vector2(-330, -24), 99189275: Vector2(-346, 47), 168352973: Vector2(-184, 58), 269011464: Vector2(-259, 16), 269011467: Vector2(-295, 91), 269011472: Vector2(-163, 17),
		269011475: Vector2(-238, 102), 307173763: Vector2(-335, 180), 577538755: Vector2(-369, -43), 1239941013: Vector2(-395, -10), 1252112083: Vector2(-413, -16), 1252112084: Vector2(-396, -30), 1252112085: Vector2(-401, -38), 1252112086: Vector2(-391, -51)}}
const MODEL_O := Vector2(-119.25, -111.7)  # their shared origin on that map, within 2.5 m; each is then moved onto its own outline
# what the models have as pictures of a bay and a storey: [class, colour, window from, to, sill, head (shares of the bay and the storey), bars between its panes, frame]
const BAYS := {PoliceBrick = [WorldGenerator.BRICK, "#70463a", .34, .66, .29, .73, 1, "#2f3537"], Faculty = [WorldGenerator.PLASTER, "#d3953a", 0.0, 1.0, .36, .73, 3, "#a9aeac"], Pavilion = [WorldGenerator.WOOD, "#a34a22", .07, .93, .22, .89, 3, "#2f3537"],
	Atrium = [WorldGenerator.PLASTER, "#aca999", .01, .99, .09, .96, 3, "#70777a"], Cladding = [WorldGenerator.PLASTER, "#bcb5a4", .21, .79, .23, .83, 1, "#2f3537"], LightWall = [WorldGenerator.PLASTER, "#d2cdba", .28, .72, .23, .81, 1, "#2f3537"],
	RustWall = [WorldGenerator.BRICK, "#a05840", .28, .72, .23, .81, 1, "#2f3537"], DarkWall = [WorldGenerator.PLASTER, "#6c6c66", 0.0, 1.0, .36, .73, 3, "#a9aeac"], CampusWhite = [WorldGenerator.PLASTER, "#dad8cb", 0.0, 1.0, .36, .73, 3, "#a9aeac"],
	BlueWall = [WorldGenerator.PLASTER, "#495868", .21, .79, .23, .83, 1, "#2f3537"]}
const PAINTS := {ballast = "#645c57", cement = "#a09b91", coal = "#3c4244", tar = "#4a4b4c", zinc = "#919b99", iron = "#36312c", silver = "#a8b2b8", light = "#d3d3c6", oak = "#8a6a45", bronze = "#7b6747", cafe = "#a85127", wood = "#75604a", grass = "#65703a",
	granite = "#8b8780", violet = "#734989", glassblue = "", office = ""}  # "": glass

var _parts := {}  # file -> {way, or the name of what belongs to none: [[material, corners, uv]]}
var _more: Array[PackedVector2Array] = []


func _init(gen: WorldGenerator, D: Dictionary) -> void:
	super(gen, {b = [], poi = []})
	for q in D.poi:
		var name := String(q[1]).to_lower()
		var p: Vector2 = PLACE.get(name, Vector2(q[2], q[3]))
		if not DRAWN.has(name) or p.distance_to(Vector2(q[2], q[3])) > 40.0: continue
		for i in D.b.size(): if WorldGenerator.in_poly(p, WorldGenerator.pts(D.b[i][1])): at[i] = {name = q[1], draw = DRAWN[name]}
	var area := String(D.get("area", {}).get("name", ""))
	for row in Houses.AT.get(area, []):
		for i in D.b.size(): if WorldGenerator.in_poly(row.at, WorldGenerator.pts(D.b[i][1])): at[i] = {name = row.name, draw = row.get("draw", "_house"), row = row}
	if area == "jonkoping":
		for f: String in MODELS: for way: int in MODELS[f]:
			for i in D.b.size(): if WorldGenerator.in_poly(MODELS[f][way], WorldGenerator.pts(D.b[i][1])): at[i] = {name = "Way%d" % way, draw = "_model", file = f, way = way, outline = WorldGenerator.pts(D.b[i][1])}
	if area == "vj08":
		for i in D.b.size(): if D.b[i][0] == "apartments" and D.b[i][2] == 8 and D.b[i][1].size() == 5: at[i] = {name = "Råslätt", draw = "_slab", levels = 8}


func _draw(s: Dictionary, poly: PackedVector2Array, _by: float, low: float) -> void:  # the floor lies level with the lowest ground (low: .3 m under it), where the way in is; a slope covers the wall's foot
	var top: float = call(s.draw, {o = Vector2.ZERO, u = Vector2(1, 0), v = Vector2(0, 1), by = low + .3, low = -.3, s = s}, poly)
	g.out.solid_h[g.out.solids.size() - 1] = [low + .3, low + .3 + top]  # the sky-light map (world_view.gd)
	for p: PackedVector2Array in _more:  # a house that stands on two feet, with a way through between them
		g.solid_look.append({})
		g.solid_edit.append({})
		g.solid_kind.append("")
		var r := Rect2(p[0], Vector2.ZERO)
		for q in p: r = r.expand(q)
		for c in g._cells(r.grow(3)): g.solid_grid.get_or_add(c, []).append(g.out.solids.size())
		g.out.solids.append(p)
		g.out.solid_h[g.out.solids.size() - 1] = [low + .3, low + .3 + top]
	_more.clear()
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



func _text(F: Dictionary, text: String, q: Vector2, n: Vector2, y: float, cap: float, face: String, col: Color, lit := false) -> void:  # its middle at q, facing n
	var right: Vector2 = F.u * n.orthogonal().x + F.v * n.orthogonal().y
	var out: Vector2 = F.u * n.x + F.v * n.y
	var o := _w(F, q)
	var t := Transform3D(Basis(Vector3(right.x, 0, right.y), Vector3.UP, Vector3(out.x, 0, out.y)), Vector3(o.x, F.by, o.y))
	g.tri(WorldGenerator.NEON if lit else SOLID, Color(col, Signs.BOX) if lit else col, Array(MeshKit.xf(Signs.type(text, face, cap, y, 0.0), t)))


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


func _panes(F: Dictionary, q: Vector2, n: Vector2, x0: float, x1: float, y0: float, y1: float, w: float, frame: Color, grocery := false) -> void:  # a row of panes in a frame
	_panel(F, q, n, x0, x1, y0, y1, .05, SOLID, frame)
	var k := maxi(1, roundi((x1 - x0) / w))
	for i in k:
		var l := x0 + (x1 - x0) * i / k + .06
		var r := x0 + (x1 - x0) * (i + 1) / k - .06
		if grocery:
			var start := q + n * .08
			g.shop_glass(_p(F, start + n.orthogonal() * l, y0 + .07), _p(F, start + n.orthogonal() * r, y0 + .07), y1 - y0 - .14, l, r, F.by, 3)
		else: _panel(F, q, n, l, r, y0 + .07, y1 - .07, .08, 1, Color(Color("#46545e"), WorldGenerator._hash(q.x + F.o.x + x0 + i, q.y + F.o.y + y0, 176)))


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
			if P.get("grocery", false):
				var r: Array = d[2]
				_panes(H, q[0], q[1], -r[1] / 2, r[1] / 2, r[0], r[0] + r[2], r[1] / 2, d[3], true)
			else: _portal(H, q[0], q[1], d[2], d[3])
		for p in P.get("panes", []):
			var q: Array = side.call(p[0], 0.0, p[7] if p.size() > 7 else 0.0)
			_panes(H, q[0], q[1], p[1], p[2], p[3], p[4], p[5], p[6], P.get("grocery", false))
		for t in P.get("text", []):
			var q: Array = side.call(t[1], t[2], t[6] if t.size() > 6 else .1)
			var lit: bool = P.get("lit_text", false)
			_text(H, t[0], q[0], q[1], t[3], t[4], "arimo", t[5], lit)
			if lit:
				var y: float = t[3] + t[4] * .5
				g.out.signs.append([_p(H, q[0] + q[1], y), y, t[5] * 1.4, 10.0, [], Vector3.ZERO])
		for a in P.get("arcs", []):
			var q: Array = side.call(a[0], a[1], a[2])
			_hole(H, q[0], q[1], a[4], a[3], a[5], 1.0, 0.0, cls[a[6]], _aged(H, cls[a[6]], a[7]))
		for t in P.get("turrets", []):
			_rings(H, Vector2(t[0], t[1]), [[t[2], t[3]], [t[2], t[4]]], 14, _aged(H, B.cls, P.col), 1.0, B.cls)
			_rings(H, Vector2(t[0], t[1]), [[t[2] + .25, t[4] - .1], [t[2] + .2, t[4] + .25], [t[2] * .75, t[4] + t[5] * .3], [.03, t[4] + t[5]]], 14, t[6])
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
	var pane := func(H: Dictionary, q: Vector2, m: Vector2, x0: float, x1: float, y0: float, y1: float, w: float, frame: Color, grocery := false) -> void:  # a row of panes in a frame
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


# --- Halls and offices of our own time in Växjö, after one or two photographs each on Wikimedia Commons ---

func _sheer(F: Dictionary, ring: Array, y0: float, y1: float, cls: int, col: Color, lid := Color("#54585a")) -> void:  # plain walls round an outline, and its flat roof
	var r := PackedVector2Array(ring)
	if Geometry2D.is_point_in_polygon((r[0] + r[1]) / 2 + (r[1] - r[0]).orthogonal().normalized() * .05, r): r.reverse()
	for i in r.size():
		var a := r[i]
		var b := r[(i + 1) % r.size()]
		g.quad(cls, _aged(F, cls, col), _p(F, a, y0), _p(F, b, y0), _p(F, b, y1), _p(F, a, y1))
	_lid(F, r, y1, lid)


func _local(F: Dictionary, poly: PackedVector2Array) -> Array:
	return Array(poly).map(func(q: Vector2) -> Vector2: return Vector2((q - F.o).dot(F.u), (q - F.o).dot(F.v)))


func _solid(F: Dictionary, ring: Array) -> PackedVector2Array: return PackedVector2Array(ring.map(func(q: Vector2) -> Vector2: return _w(F, q)))


func _lit(F: Dictionary, q: Vector2, n: Vector2, x: float, y: float) -> Color:  # glass, its room lit or not
	return Color(Color("#46545e"), WorldGenerator._hash(q.x * 3.1 + F.o.x + x + n.x * 7, q.y * 1.7 + F.o.y + y, 182))


# a red frame of four bands with dark strips of windows between them: up a leg `w` broad, over the top `beam` high to `span`, and out from the leg's foot along
# a wing `wing` long, `h` high and standing `out` from it. a: the leg's outer edge, metres right of q; s: 1 where the frame goes on to the right
func _nest(F: Dictionary, q: Vector2, n: Vector2, a: float, s: float, w: float, top: float, beam: float, span: float, wing: float, h: float, out: float) -> void:
	var red := Color("#c01a2e")
	var dark := Color("#23262a")
	var foot := h - 4.2
	var strip := func(x0: float, x1: float, y0: float, y1: float, red_one: bool, o := 0.0) -> void:
		var l := minf(a + s * x0, a + s * x1)
		var r := maxf(a + s * x0, a + s * x1)
		_panel(F, q, n, l, r, y0, y1, o + (.12 if red_one else .04), SOLID, red if red_one else dark)
		if red_one: return
		var up := y1 - y0 > r - l
		var k := roundi((y1 - y0) / 3.5) if up else roundi((r - l) / 1.5)
		for i in k:  # up the leg a pair of panes on each floor, along the rest a row of them; some are dark sheets
			if up: for e in 2:
				var c := lerpf(l, r, (e + .5) / 2)
				_panel(F, q, n, c - (r - l) * .21, c + (r - l) * .21, y0 + (i + .2) * (y1 - y0) / k, y0 + (i + .8) * (y1 - y0) / k, o + .07, 1, _lit(F, q, n, c, y0 + i))
			elif WorldGenerator._hash(l + i * 3.7, y0 + F.o.x, 183) > .22: _panel(F, q, n, l + (r - l) * i / k + .06, l + (r - l) * (i + 1) / k - .06, y0 + .1, y1 - .1, o + .07, 1, _lit(F, q, n, l + i, y0))
	var f := 0.0
	for i in 7:
		var e: float = f + (.178 if i % 2 else .117)
		strip.call(f * w, e * w, h - f * foot, top - f * beam, i % 2 == 0)
		strip.call(e * w, span, top - e * beam, top - f * beam, i % 2 == 0)
		if out: strip.call(e * w, 0.0, h - e * foot, h - f * foot, i % 2 == 0)
		strip.call(0.0 if out else e * w, -wing, h - e * foot, h - f * foot, i % 2 == 0, out)
		f = e


# ICON (2018), 67 metres: the gate of red bands with its gilt niche in the corner towards the street. The parts and their storeys are OSM's. Our guesses:
# the west and north sides, how the bands end, and how high the niche is.
func _icon(F: Dictionary, poly: PackedVector2Array) -> float:
	F.o = Vector2(755.1, 780.5)  # the corner of the niche
	F.u = Vector2(1, .0207).normalized()
	F.v = Vector2(-F.u.y, F.u.x)
	F.worn = 1
	var dark := Color("#23262a")
	var gold := Color("#b8863a")
	var top := 67.0
	var under := 56.0
	var h := 17.8
	var solid := poly.duplicate()
	for i in solid.size(): if solid[i].distance_to(F.o) < 1.0: solid[i] = _w(F, Vector2(-28.9, -14.7))  # one walks in under the gate
	g.out.solids[-1] = solid
	_bx(F, SOLID, dark, -43.5, -28.9, F.low, top, -29, 0)
	_bx(F, SOLID, dark, -28.9, 0, F.low, top, -29, -14.7)
	_bx(F, SOLID, dark, -28.9, 0, under, top, -14.7, 0)
	var low := [Vector2(-43.5, .4), Vector2(-43.5, -29), Vector2(0, -29)]  # the five-storey house round its back
	for q: Vector2 in _local(F, poly): if q.x < -43.6 or q.y < -30.0: low.append(Vector2(minf(q.x, 0), q.y))
	low.sort_custom(func(p: Vector2, q: Vector2) -> bool: return (p - Vector2(-45, -40)).angle() < (q - Vector2(-45, -40)).angle())
	_sheer(F, low, F.low, h, SOLID, dark)
	for i in low.size():
		var p: Vector2 = low[i]
		var q: Vector2 = low[(i + 1) % low.size()]
		var n := (p - q).orthogonal().normalized()
		if n.dot((p + q) / 2 - Vector2(-45, -40)) < 0: n = -n
		var hw := p.distance_to(q) / 2 - .1
		if n.x > .5 or (n.y > .5 and p.x > -84) or hw < 2: continue  # the sides nobody has a picture of
		for k in 4:
			_panel(F, (p + q) / 2, n, -hw, hw, 4.2 + k * 3.9, 5.8 + k * 3.9, .1, SOLID, Color("#c01a2e"))
			if k < 3: _panes(F, (p + q) / 2, n, -hw, hw, 5.9 + k * 3.9, 8.0 + k * 3.9, 1.5, dark)
	_nest(F, Vector2.ZERO, Vector2(0, 1), -43.5, 1, 14.6, top, 11.0, 43.5, 42.2, h, .55)
	_nest(F, Vector2.ZERO, Vector2(1, 0), 29.0, -1, 14.3, top, 11.0, 29.0, 46.6, h, 0.0)
	for e in [[Vector2(-43.5, 0), Vector2(-1, 0), 0.0, 29.0], [Vector2(0, -29), Vector2(0, -1), 0.0, 43.5]]: for k in 14:  # the sides away from the street
		var x0: float = -e[3] if e[1].x < 0 else e[2]
		_panel(F, e[0], e[1], x0, x0 + e[3], h + k * 3.5, h + k * 3.5 + 1.5, .1, SOLID, Color("#c01a2e"))
		_panes(F, e[0], e[1], x0, x0 + e[3], h + k * 3.5 + 1.6, h + k * 3.5 + 3.4, 1.5, dark)
	# the niche: gilt tiles, some darker, and small windows strewn over them; a strip of pale glass in its corner
	_bx(F, SOLID, gold, -28.9, -.1, under - .15, under, -14.7, -.1)
	for w in [[Vector2(-28.9, 0), Vector2(1, 0), .1, 14.7, .3], [Vector2(0, -14.7), Vector2(0, 1), -20.4, -.1, 4.4]]:
		_panel(F, w[0], w[1], w[2], w[3], w[4], under, .05, SOLID, gold)
		for i in floori((w[3] - w[2]) / 1.2): for j in floori((under - w[4]) / .6):
			var k := WorldGenerator._hash(i * 1.3 + w[2], j * 2.1, 184)
			if k < .24: _panel(F, w[0], w[1], w[2] + i * 1.2, w[2] + i * 1.2 + 1.2, w[4] + j * .6, w[4] + j * .6 + .6, .06, SOLID, gold.darkened(.3) if k < .14 else gold.lightened(.16))
		for j in 15: for i in floori((w[3] - w[2]) / 2.6):
			var k := WorldGenerator._hash(i * 5.3 + w[3], j * 3.9, 185)
			if k > .8: continue
			var x: float = w[2] + (i + .25 + k * .6) * 2.6
			var y: float = 4.9 + j * 3.4 + fposmod(k * 7.0, 1.0) * 1.2
			var r := .45 if fposmod(k * 13.0, 1.0) < .6 else .62
			_panel(F, w[0], w[1], x - r - .08, x + r + .08, y - .08, y + r * 2 + .08, .07, SOLID, Color("#d9d4c6"))
			_panel(F, w[0], w[1], x - r, x + r, y, y + r * 2, .09, 1, _lit(F, w[0], w[1], x, y))
	_panel(F, Vector2(0, -14.7), Vector2(0, 1), -28.9, -20.4, 4.4, under, .04, SOLID, Color("#a9c4b8"))
	for k in 15: _panes(F, Vector2(0, -14.7), Vector2(0, 1), -28.6, -20.7, 5.6 + k * 3.42, 5.6 + k * 3.42 + 1.9, 1.3, Color("#c3d8cd"))
	_panes(F, Vector2(0, -14.7), Vector2(0, 1), -28.8, -.2, .1, 4.2, 2.0, dark)
	_bx(F, SOLID, dark, -27.5, -19.5, 3.5, 4.1, -14.7, -11.2)
	_text(F, "TOPPEN", Vector2(-23.5, -11.15), Vector2(0, 1), 3.55, .45, "arimo", Color("#e8e6e0"))
	for x in [-14.0, -7.0, -.6]: _bx(F, SOLID, dark, x - .25, x + .25, F.low, 4.4, -14.4, -13.9)
	_bx(F, PLASTER, Color(Color("#9b978f"), .5), -28.9, 0, F.low, .05, -14.7, 0)
	_panes(F, Vector2(0, .5), Vector2(0, 1), -85.6, -43.7, .1, 4.1, 2.0, dark)
	_panes(F, Vector2(0, 0), Vector2(1, 0), 29.2, 75.6, .1, 4.1, 2.0, dark)
	# the upper box over the north wing, white triangles in its end
	_bx(F, SOLID, Color("#a9c4b8"), -48, -1.5, h, 25.0, -75, -58.5)
	_bx(F, SOLID, dark, -49, 5, 24.5, 34.0, -75.8, -57.5)
	for s in [[Vector2(-22, -57.5), Vector2(0, 1), 27.0], [Vector2(-22, -75.8), Vector2(0, -1), 27.0]]: for k in 3:
		_panel(F, s[0], s[1], -s[2], s[2], 24.5 + k * 3.5, 24.5 + k * 3.5 + (1.5 if k < 2 else 2.5), .1, SOLID, Color("#c01a2e"))
		if k < 2: _panes(F, s[0], s[1], -s[2], s[2], 26.1 + k * 3.5, 27.9 + k * 3.5, 1.5, dark)
	for j in 3: for i in 5:
		var x := -9.0 + i * 3.6
		var y := 24.8 + j * 3.0
		_panel(F, Vector2(5, -66.65), Vector2(1, 0), x, x + 3.6, y, y + 3.0, .04, 1, _lit(F, Vector2(5, 0), Vector2(1, 0), x, y))
		for t in [[x, y, x + 3.6, y, x, y + 3.0]] if (i + j) % 2 else [[x + 3.6, y, x + 3.6, y + 3.0, x, y]]:
			g.tri(SOLID, Color("#dfe0dd"), [_p(F, Vector2(5.25, -66.65 - t[0]), t[1]), _p(F, Vector2(5.25, -66.65 - t[2]), t[3]), _p(F, Vector2(5.25, -66.65 - t[4]), t[5])])
	return h


# Vida Arena (2011), after the user's three photographs by day: white sheet metal over grey, two towers of red lying boards on the long side to
# the south, a glass front to the east under a balcony on thin posts. Heights are measured in the photograph taken straight on. Our guesses: the west and north sides.
func _vida(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(0, 1))
	F.worn = 1
	F.trim = Color("#d9dad8")
	F.sash = Color("#d9dad8")
	var red := Color(Color("#a5321f"), .5)
	var white := Color("#dcdddb")
	var grey := Color("#5a5b62")
	var dark := Color("#3a3f45")
	var steel := Color("#aeb3b5")
	var wood := WorldGenerator.WOOD
	var front := 48.2  # the wall behind the balcony; the corner house stands out to the outline
	var corner := -12.8
	var ring := [Vector2(50.3, -68.5), Vector2(50.3, -56.6), Vector2(front, -56.6), Vector2(front, corner), Vector2(50.0, corner), Vector2(50.0, 0), Vector2(-49.9, 0), Vector2(-49.8, -68.5)]
	g.out.solids[-1] = _solid(F, ring)  # one walks in under the balcony
	_sheer(F, ring, F.low, 13.2, SOLID, white)
	_bx(F, SOLID, white, -49.85, front, 13.2, 20.0, -68.4, -.05)
	_lid(F, PackedVector2Array([Vector2(-49.8, -68.3), Vector2(front, -68.3), Vector2(front, -.1), Vector2(-49.8, -.1)]), 20.02, Color("#8b8e90"))
	for x in [-20.0, 6.0, 30.0]: _bx(F, SOLID, steel, x, x + 4, 20, 21.3, -40, -36)
	# the long sides: grey sheets with small windows over a strip of glass
	for e in [[Vector2(0, 0), Vector2(0, 1), 49.8], [Vector2(-49.9, -34.2), Vector2(-1, 0), 34.2]]:
		var q: Vector2 = e[0]
		var n: Vector2 = e[1]
		var hw: float = e[2]
		_panel(F, q, n, -hw, hw, F.low, 13.2, .06, SOLID, grey)
		for k in ceili(hw / 2): _panel(F, q, n, -hw + k * 4 - .02, -hw + k * 4 + .02, 4.2, 13.2, .07, SOLID, grey.darkened(.3))
		for y in [7.2, 10.2]: _panel(F, q, n, -hw, hw, y - .02, y + .02, .07, SOLID, grey.darkened(.3))
		_panes(F, q + n * .04, n, -hw + 5, hw - 5, .2, 4.0, 1.9, dark)
		for k in floori((hw - 5) / 2.4):
			var x := -hw + 6 + k * 4.8
			for w in [[5.0, 2.2, 1.1], [8.1, 1.0, 1.2], [11.3, 1.0, 1.2]]:
				if WorldGenerator._hash(k * 2.3 + q.x, w[0], 188) < .2: continue
				_panel(F, q, n, x - .08, x + w[1] + .08, w[0] - .08, w[0] + w[2] + .08, .09, SOLID, white)
				for i in 2: _panel(F, q, n, x + i * w[1] / 2 + .04, x + (i + 1) * w[1] / 2 - .04, w[0], w[0] + w[2], .11, 1, _lit(F, q, n, x + i, w[0]))
	for x in [-38.0, 28.0]:  # the towers
		_bx(F, wood, red, x, x + 6, F.low, 14.4, -1, .8)
		_bx(F, SOLID, dark, x - .05, x + 6.05, 14.4, 14.5, -1.05, .85)
		_portal(F, Vector2(x + 4.6, .8), Vector2(0, 1), [.05, 1.1, 2.2, 0.0], Color("#7a2a1e"))
		_win(F, Vector2(x + 2, .8), Vector2(0, 1), [11.6, .9, 1.2, 0.0])
	# the corner house: red boards, two floors of glass round the corner, white sheets on top
	_bx(F, SOLID, white, front - 3, 50.1, 13.2, 16.4, corner, .1)
	_bx(F, wood, red, 45.2, 50.2, F.low, 8.4, corner, -.05)
	_panes(F, Vector2(50.05, 0), Vector2(1, 0), .3, -corner, 8.9, 13.2, 1.9, dark)
	for k in 3: _panes(F, Vector2(47.6, .13), Vector2(0, 1), -2.4, 2.1, .2 + k * 4.35, 4.45 + k * 4.35, 1.5, dark)
	_bx(F, wood, Color(Color("#c49a5c"), 1.0), 49.75, 50.25, 0, 13.2, -.1, .25)
	# the front behind the balcony, measured from the south corner
	var q := Vector2(front, 0)
	var n := Vector2(1, 0)
	for y in [.15, 4.3]: _panes(F, q, n, 13.0, 50.6, y, y + 4.0, 1.9, dark)
	_panes(F, q, n, 13.0, 50.6, 9.3, 13.0, 1.9, dark)
	_bx(F, wood, red, front, front + 2.2, F.low, 4.6, -41.2, -35.2)
	_panes(F, Vector2(front + 2.2, 0), n, 35.9, 40.5, .15, 2.8, 1.15, Color("#d9dad8"))
	_panes(F, q, n, 53.0, 54.6, 1.2, 2.2, .8, dark)
	_bx(F, wood, red, front, 51.9, 8.3, 8.42, -53, -1.5)  # the balcony's underside
	_bx(F, SOLID, steel, front, 52.0, 8.42, 8.8, -53.1, -1.4)
	_bx(F, SOLID, steel, 51.88, 51.95, 9.75, 9.82, -53, -1.5)
	for i in 28: _bx(F, SOLID, steel, 51.9, 51.94, 8.8, 9.78, -1.52 - i * 1.906, -1.48 - i * 1.906)
	for i in 8:
		_bx(F, SOLID, steel, 51.5, 51.72, F.low, 8.4, -3.1 - i * 7.05, -2.88 - i * 7.05)
	var sign_red := Color("#a01c2c")
	_text(F, "FURA ARENA", Vector2(front + .2, -14.2), n, 17.6, 1.4, "arimo", sign_red)  # its real name and emblem are a firm's (D-033)
	return 13.2


# A canopy the map has as a house of its own, where the landmark beside it has one drawn: nothing here, and its walls moved out of the way, into that house.
func _gone(F: Dictionary, _poly: PackedVector2Array) -> float:
	var q: Vector2 = F.s.row.into
	g.out.solids[-1] = PackedVector2Array([q, q + Vector2(.2, 0), q + Vector2(0, .2)])
	if g.solid_kind: g.solid_kind[-1] = ""  # no hedge or letter box either
	return 0.0


# Kalmar slott, after one photograph from the air over the sea on Wikimedia Commons and OSM's outline, towers and ramparts: pink render, dark roofs round a yard, a great
# square tower and four round ones under green copper, two stepped gables to the sea; outside the grass banks a pale wall and four low round bastions.
# Our guesses: the heights, the windows and all that looks to the town. shortcut: the yard is shut, until someone wants to walk in there
const CASTLE_TOWERS := [[-251.5, 513.6, 5.9], [-217.7, 539.9, 6.6], [-181.9, 487.0, 5.9], [-226.8, 451.8, 6.3]]
const CASTLE_OUT := [Vector2(-251.0, 513.5), Vector2(-218.0, 540.0), Vector2(-194.0, 523.4), Vector2(-180.6, 506.7), Vector2(-178.5, 489.0), Vector2(-202.5, 459.5), Vector2(-226.5, 452.0)]
const CASTLE_IN := [Vector2(-237.2, 513.9), Vector2(-219.5, 526.6), Vector2(-205.6, 513.7), Vector2(-199.8, 505.8), Vector2(-193.0, 496.7), Vector2(-207.0, 485.1), Vector2(-217.9, 476.1)]
const CASTLE_WALLS := [[Vector2(-211.8, 578.7), Vector2(-303.6, 558.0)], [Vector2(-142.7, 463.7), Vector2(-230.5, 403.2)], [Vector2(-249.4, 408.1), Vector2(-308.8, 543.6)], [Vector2(-140.2, 476.8), Vector2(-145.4, 486.6), Vector2(-198.7, 572.7)]]
const VERDIGRIS := Color(.36, .55, .48, .5)
func _castle(F: Dictionary, poly: PackedVector2Array) -> float:
	F.worn = 3
	F.trim = Color("#b9aa94")
	F.sash = Color("#6b5a48")
	var wall := Color("#c6a58e")
	var h := 14.0
	var ring := poly.duplicate()
	if Geometry2D.is_polygon_clockwise(ring): ring.reverse()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		var n := (b - a).orthogonal().normalized()
		g.quad(PLASTER, _aged(F, PLASTER, wall), _p(F, b, F.low), _p(F, a, F.low), _p(F, a, h), _p(F, b, h))
		var k := floori(a.distance_to(b) / 4.6)
		for j in k: for w in [[3.4, .8, 1.1, 0.0], [6.6, 1.3, 2.0, 0.0], [10.6, 1.3, 1.9, 0.0]]: _win(F, a.lerp(b, (j + .5) / k), n, w)
	var m := CASTLE_OUT.size()
	for i in m:
		var j := (i + 1) % m
		var a: Vector2 = CASTLE_IN[i]
		var b: Vector2 = CASTLE_IN[j]
		_face(F, a, b, F.low, h, _aged(F, PLASTER, wall.lightened(.08)))
		for e in [[CASTLE_OUT[j] + (CASTLE_OUT[j] - b).normalized() * .6, CASTLE_OUT[i] + (CASTLE_OUT[i] - a).normalized() * .6], [a, b]]:
			g.quad(ROOF, SHEET, _p(F, e[0], h - .1), _p(F, e[1], h - .1), _p(F, a.lerp(CASTLE_OUT[i], .5) if e[1] != b else b.lerp(CASTLE_OUT[j], .5), h + 6.0), _p(F, b.lerp(CASTLE_OUT[j], .5) if e[1] != b else a.lerp(CASTLE_OUT[i], .5), h + 6.0))
	for gable in [[Vector2(-191.5, 525.0), Vector2(.68, .73), 7.6], [Vector2(-176.0, 504.2), Vector2(.93, .37), 7.8]]:  # the two to the sea, in five steps
		var G := F.duplicate()
		G.o = gable[0]
		G.v = gable[1].normalized()
		G.u = G.v.orthogonal()
		G.u = -G.u if G.u.orthogonal().dot(G.v) > 0 else G.u
		for k in 5:
			var w: float = gable[2] / 2 * (1.0 - k * .19)
			_bx(G, PLASTER, wall, -w, w, h - .2 + k * 1.7, h + 1.5 + k * 1.7, -1.2, .05)
			_bx(G, SOLID, F.trim, -w - .1, w + .1, h + 1.5 + k * 1.7, h + 1.68 + k * 1.7, -1.3, .15)
		for k in 2: _win(G, Vector2(0, .05), Vector2(0, 1), [h + .8 + k * 3.2, 1.1, 1.7, 0.0])
	for t in CASTLE_TOWERS:
		var c := Vector2(t[0], t[1])
		var r: float = t[2]
		_rings(F, c, [[r, F.low], [r, 18.0]], 16, _aged(F, PLASTER, wall), 1.0, PLASTER)
		_rings(F, c, [[r + .35, 17.6], [r + .35, 18.1]], 16, F.trim, 1.0, SOLID)
		for i in 8: for y in [6.6, 10.6, 14.6]: _win(F, c + Vector2.from_angle((i + .5) * TAU / 8) * (r + .02), Vector2.from_angle((i + .5) * TAU / 8), [y, 1.0, 1.5, 0.0])
		_rings(F, c, [[r + .5, 18.0], [r * .82, 19.6], [r * .46, 22.6], [r * .36, 23.6], [r * .36, 27.2]], 8, VERDIGRIS)
		_rings(F, c, [[r * .5, 27.1], [r * .42, 28.4], [r * .15, 30.2], [r * .15, 31.6], [r * .21, 31.9], [.08, 33.2], [0.0, 37.0]], 8, VERDIGRIS)
		for i in 4: _arch(F, c + Vector2.from_angle((i + .5) * TAU / 4) * r * .36, Vector2.from_angle((i + .5) * TAU / 4), r * .1, 24.2, 26.8, .05, DARK)
	# the great tower
	var K := F.duplicate()
	K.o = Vector2(-236.4, 482.9)
	K.u = Vector2(.945, .328).normalized()
	K.v = -K.u.orthogonal()
	K.worn = 4
	var stone := Color("#b9a48c")
	_block(K, -7.9, 7.9, -8.3, 8.3, {h = 32.0, col = stone, bands = [[21.0, 21.3, .15], [31.4, 32.0, .45]], step = 4.6, rows = [[7.0, 1.2, 1.9, 0.0], [12.0, 1.2, 1.9, 0.0], [24.0, 1.5, 3.0, .3]]})
	_rings(K, Vector2.ZERO, [[8.5, 32.0], [6.8, 33.6], [4.9, 36.4], [4.0, 37.2]], 4, VERDIGRIS)
	_rings(K, Vector2.ZERO, [[3.8, 37.0], [3.8, 41.2]], 8, VERDIGRIS)
	_rings(K, Vector2.ZERO, [[4.6, 41.0], [4.0, 42.8], [2.3, 44.8], [1.5, 45.4], [1.5, 48.0], [1.9, 48.1], [1.2, 49.6], [.3, 50.4], [0.0, 56.0]], 8, VERDIGRIS)
	for i in 8: _arch(K, Vector2.from_angle(i * TAU / 8) * 3.8, Vector2.from_angle(i * TAU / 8), .8, 37.7, 40.6, .05, DARK)
	for d: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]: _clock(K, d * (7.9 if d.x else 8.3), d, 29.3, 1.1)
	# the wall round the banks, and its bastions are houses of their own
	var ground := func(q: Vector2) -> float: return g.height(q.x, q.y) if g.terrain else F.by  # the test draws without a map
	for w: Array in CASTLE_WALLS: for i in w.size() - 1:
		var k := ceili(w[i].distance_to(w[i + 1]) / 6)
		for j in k:
			var a: Vector2 = w[i].lerp(w[i + 1], float(j) / k)
			var b: Vector2 = w[i].lerp(w[i + 1], float(j + 1) / k)
			var inner := (b - a).orthogonal().normalized()
			inner = inner if inner.dot(Vector2(-217, 502) - a) > 0 else -inner
			var top: float = maxf(ground.call(a + inner * 6), ground.call(b + inner * 6)) + .7
			var A := F.duplicate()
			A.by = 0.0
			A.o = (a + b) / 2
			A.v = -inner
			A.u = A.v.orthogonal()
			A.u = -A.u if A.u.orthogonal().dot(A.v) > 0 else A.u
			var l := a.distance_to(b) / 2 + .02
			var foot: float = minf(ground.call(a - inner * 4), ground.call(b - inner * 4)) - 1.5
			_bx(A, PLASTER, Color("#c9bfae"), -l, l, foot, top, -1.0, 3.2)  # the ground model slopes up to the wall some 3 m before it
			_bx(A, PLASTER, Color("#a79c8b"), -l, l, top, top + .15, -1.1, 3.35)
	return h


func _bastion(F: Dictionary, poly: PackedVector2Array) -> float:  # one of the castle's four, round, of grey limestone under a low copper roof
	var c := g._centre(poly)
	var r := 0.0
	for q in poly: r = maxf(r, q.distance_to(c))
	F.trim = Color("#a89d8c")
	F.worn = 4
	_rings(F, c, [[r + .3, F.low - 1.5], [r, 8.5]], 20, _aged(F, PLASTER, Color("#b5a794")), 1.0, PLASTER)
	_rings(F, c, [[r + .5, 8.4], [r + .5, 8.7], [0.0, 11.0]], 20, Color(.5, .58, .55, .5))
	for i in 8: _arch(F, c + Vector2.from_angle((i + .5) * TAU / 8) * (r * .99), Vector2.from_angle((i + .5) * TAU / 8), .5, 3.4, 4.6, .12, DARK)
	return 8.5


# Kalmar domkyrka (Tessin the elder, 1660-1703), after one photograph from the air over the square on Wikimedia Commons: a cross of ochre render and grey stone on rough
# granite, an apse at each end, four towers in its corners under green copper lanterns. Our guesses: the side away from the square, as the one to it
func _baroque(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(.469, .883))
	F.worn = 2
	F.trim = Color("#a89682")
	F.sash = Color("#d8d2c2")
	var ochre := Color("#d39a45")
	var stone := Color("#a08f7c")
	var black := Color(.19, .18, .2, .5)
	var gold := Color("#d8b04a")
	var mid := -18.58
	var low := 14.5
	var high := 24.0
	var foot := [2.2, Color("#75655b")]
	var cornice := [[low - .9, low - .5, .25], [low - .5, low, .6]]
	var tall := [[3.6, 1.7, 5.4, 0.0], [10.6, 1.8, 1.6, 0.0]]
	# the long arm with its apses, and the short one to the square and away from it
	_block(F, -25.3, 25.3, mid - 9.7, mid + 9.7, {h = low, col = ochre, foot = foot, bands = cornice, rows = tall, sides = [0, 2], step = 5.6, roof = [black, 12.0, .3], gable = true})
	_block(F, -11.0, 11.0, mid * 2, 0.0, {h = high, col = ochre, foot = foot, bands = cornice + [[high - .9, high - .5, .2], [high - .5, high, .55]], rows = [], roof = [black, 4.2, .4], gable = true, ridge = "v"})
	var pillar := func(x: float, v: float, y0: float, y1: float, w: float, d: float) -> void: _bx(F, PLASTER, stone, x - w, x + w, y0, y1, v - d, v + d)
	var urn := func(c: Vector2, y: float) -> void:
		_rings(F, c, [[.5, y], [.4, y + 1.6], [.65, y + 1.7], [.2, y + 2.0]], 4, VERDIGRIS)
		_rings(F, c, [[.15, y + 1.9], [.38, y + 2.5], [.1, y + 3.0], [0.0, y + 3.6]], 8, gold, 1.0, SOLID)
	for sd: int in [1, -1]:  # towards the square, and away
		var v := 0.0 if sd == 1 else mid * 2
		var n := Vector2(0, sd)
		for x in [-10.3, -6.6, -3.0, 3.0, 6.6, 10.3]:
			pillar.call(x, v, 2.2, low - .9, .6, .35)
			if absf(x) < 10: pillar.call(x, v, low + 1.0, high - .9, .55, .3)
		for x in [-4.8, 4.8]:
			_win(F, Vector2(x, v), n, tall[0])
			_win(F, Vector2(x, v), n, tall[1])
			_win(F, Vector2(x, v), n, [low + 2.2, 1.9, 5.0, 1.0])
			_disc(F, Vector2(x * 1.78, v), n, low + 2.0, 1.5, .25, stone)  # the scrolls beside the upper storey
		_win(F, Vector2(0, v), n, [low + 2.0, 2.8, 5.6, .2])
		_disc(F, Vector2(0, v), n, 11.2, 1.35, .05, F.trim)
		_disc(F, Vector2(0, v), n, 11.2, 1.05, .07, Color("#3a444a"))
		for e in [[-1.0, 1.0, -.05, .05], [-.05, .05, -1.0, 1.0]]: _panel(F, Vector2(0, v), n, e[0], e[1], 11.2 + e[2], 11.2 + e[3], .09, SOLID, F.sash)
		_portal(F, Vector2(0, v), n, [.9, 2.1, 4.6, 0.0], Color("#2f4038"))
		for x in [-1.75, 1.75]: _bx(F, PLASTER, stone, x - .32, x + .32, .7, 6.2, v - .7, v + .7)
		_bx(F, SOLID, Color(.36, .55, .48), -2.5, 2.5, 6.2, 6.75, v - .95, v + .95)
		for k in 4: _tread(F, -3.6 - k * .35, 3.6 + k * .35, v if sd == 1 else v - 2.4 - k * .36, v + 2.4 + k * .36 if sd == 1 else v, .88 - k * .2, Color("#958d84"))
		for x in [-11.0, 0.0, 11.0]: urn.call(Vector2(x * .98, v - sd * .5), high + (4.0 if x == 0.0 else .1))
		# the towers
		for x: float in [-14.4, 14.4]:
			var w := 3.35
			var c := Vector2(x, mid + sd * (mid * -1 - 5.55))
			_block(F, x - w, x + w, c.y - w, c.y + w, {h = 25.0, col = ochre, foot = foot, bands = cornice + [[24.0, 24.4, .2], [24.4, 25.0, .6]], rows = [], sides = []})
			for d: Vector2 in [Vector2(0, sd), Vector2(signf(x), 0)]:
				_win(F, c + d * w, d, tall[0])
				_win(F, c + d * w, d, tall[1])
				_win(F, c + d * w, d, [16.4, 1.6, 3.4, 0.0])
				if d.y and x < 0: _clock(F, c + d * w, d, 21.9, .95)
				else:
					_disc(F, c + d * w, d, 21.9, .95, .05, F.trim)
					_disc(F, c + d * w, d, 21.9, .7, .07, Color("#3a444a"))
			for a: float in [-1.0, 1.0]: for b: float in [-1.0, 1.0]: for y in [[2.2, low - .9], [low + .7, 24.0]]: pillar.call(c.x + a * (w - .45), c.y + b * (w - .45), y[0], y[1], .6, .6)
			_rings(F, c, [[w + .7, 24.95], [w * .95, 25.8], [w * .74, 26.3]], 4, VERDIGRIS)
			_rings(F, c, [[w * .78, 25.9], [w * .78, 29.0]], 8, VERDIGRIS)
			_rings(F, c, [[w * .98, 28.9], [w * .96, 29.5], [w * .8, 31.0], [w * .45, 32.3], [w * .24, 32.7], [w * .24, 34.3], [w * .32, 34.4], [w * .1, 35.2]], 8, VERDIGRIS)
			_rings(F, c, [[.1, 35.1], [.42, 35.7], [.12, 36.3], [0.0, 37.2]], 8, gold, 1.0, SOLID)
			for i in 8: _arch(F, c + Vector2.from_angle(i * TAU / 8) * w * .78, Vector2.from_angle(i * TAU / 8), .6, 26.5, 28.5, .05, DARK)
	for sx: float in [-1.0, 1.0]:  # the ends: an apse, and over it a narrower front with a gable
		var x := sx * 25.3
		_bx(F, PLASTER, ochre, minf(x, x - sx * 1.4), maxf(x, x - sx * 1.4), low, high, mid - 5.6, mid + 5.6)
		_bx(F, SOLID, F.trim, minf(x + sx * .3, x - sx * 1.7), maxf(x + sx * .3, x - sx * 1.7), high - .5, high, mid - 6, mid + 6)
		var tip := [Vector2(x + sx * .2, mid - 6), Vector2(x + sx * .2, mid + 6), Vector2(x + sx * .2, mid)]
		g.tri(PLASTER, ochre, [_p(F, tip[0 if sx < 0 else 1], high), _p(F, tip[1 if sx < 0 else 0], high), _p(F, tip[2], high + 3.2)])
		for v in [-4.9, -1.9, 1.9, 4.9]: pillar.call(x, mid + v, low + .7, high - .5, .35, .5)
		for v in [-8.6, -5.6, 0.0, 5.6, 8.6]: urn.call(Vector2(x - sx * .4, mid + v), high + 3.0 if v == 0.0 else high if absf(v) < 6 else low)
		for v in [-9.2, -7.0, 7.0, 9.2]: pillar.call(x, mid + v, 2.2, low - .9, .35, .6)
		var at := func(a: float, r: float) -> Vector2: return Vector2(x + sx * cos(a) * 4.2 * r, mid + sin(a) * 6.5 * r)
		for i in 10:
			var a := PI * (i / 10.0 - .5)
			var b := PI * ((i + 1) / 10.0 - .5)
			if sx < 0:
				var t := a
				a = b
				b = t
			for y in [[F.low, 2.2, 1.02, foot[1]], [2.2, low - .9, 1.0, ochre], [low - .9, low, 1.08, F.trim]]:
				g.quad(PLASTER, _aged(F, PLASTER, y[3]), _p(F, at.call(b, y[2]), y[0]), _p(F, at.call(a, y[2]), y[0]), _p(F, at.call(a, y[2]), y[1]), _p(F, at.call(b, y[2]), y[1]))
			for k in 5: g.quad(ROOF, VERDIGRIS, _p(F, at.call(b, 1.1 * cos(k * PI / 10)), low + 6.4 * sin(k * PI / 10)), _p(F, at.call(a, 1.1 * cos(k * PI / 10)), low + 6.4 * sin(k * PI / 10)),
				_p(F, at.call(a, 1.1 * cos((k + 1) * PI / 10)), low + 6.4 * sin((k + 1) * PI / 10)), _p(F, at.call(b, 1.1 * cos((k + 1) * PI / 10)), low + 6.4 * sin((k + 1) * PI / 10)))
			if i in [1, 3, 6, 8]: pillar.call(at.call(PI * ((i + .5) / 10.0 - .5), 1.0).x, at.call(PI * ((i + .5) / 10.0 - .5), 1.0).y, 2.2, low - .9, .4, .5)
		for a in [-.95, 0.0, .95]:
			var d := Vector2(sx * cos(a) / 4.2, sin(a) / 6.5).normalized()
			for w in tall: _win(F, at.call(a, 1.0) + d * .05, d, w)
	return 20.0


# a hall under a barrel roof: its ridge runs along v, over a wall `foot` high of another make
func _barrel(F: Dictionary, x0: float, x1: float, v0: float, v1: float, eaves: float, rise: float, wall: Color, roof: Color, foot: Array) -> void:
	_bx(F, foot[1], foot[2], x0, x1, F.low, foot[0], v0, v1)
	var n := 18
	var hw := (x1 - x0) / 2
	var c := (x0 + x1) / 2
	var y := func(t: float) -> float: return eaves + rise * (1.0 - pow(absf(t), 2.2))
	for i in n:
		var a := -1.0 + 2.0 * i / n
		var b := -1.0 + 2.0 * (i + 1) / n
		for v in [v0, v1]:
			g.quad(SOLID, wall, _p(F, Vector2(c + a * hw, v), foot[0]), _p(F, Vector2(c + b * hw, v), foot[0]), _p(F, Vector2(c + b * hw, v), y.call(b)), _p(F, Vector2(c + a * hw, v), y.call(a)))
			if i % 3 == 0 and i: _panel(F, Vector2(c + a * hw, v), Vector2(0, 1 if v == v1 else -1), -.04, .04, foot[0], y.call(a), .02, SOLID, wall.darkened(.25))
		g.quad(ROOF, _aged(F, ROOF, roof), _p(F, Vector2(c + a * hw, v0 - .4), y.call(a) + .1), _p(F, Vector2(c + b * hw, v0 - .4), y.call(b) + .1), _p(F, Vector2(c + b * hw, v1 + .4), y.call(b) + .1), _p(F, Vector2(c + a * hw, v1 + .4), y.call(a) + .1))
		for v in [v0 - .4, v1 + .4]: g.quad(SOLID, wall.darkened(.35), _p(F, Vector2(c + a * hw, v), y.call(a) - .3), _p(F, Vector2(c + b * hw, v), y.call(b) - .3), _p(F, Vector2(c + b * hw, v), y.call(b) + .1), _p(F, Vector2(c + a * hw, v), y.call(a) + .1))
	for x in [x0, x1]: _panel(F, Vector2(x, (v0 + v1) / 2), Vector2(signf(x - c), 0), (v0 - v1) / 2, (v1 - v0) / 2, foot[0], eaves + .1, 0.0, SOLID, wall)


# Telekonsult Arena (2012), the athletics hall: white sheets over concrete, dark red posts, the way in under a low roof at the east end. Guessed: the other two sides.
func _telekonsult(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(1, 0))
	F.worn = 2
	var red := Color("#6e2622")
	var white := Color("#cfd2d1")
	_barrel(F, -32.9, 32.9, -97.7, 0, 9.0, 6.5, white, Color(Color("#9ba1a2"), .5), [3.8, PLASTER, Color("#a39b8d")])
	for s in [-1, 1]: for i in 17:
		var v := -.6 - i * 6.03
		_bx(F, SOLID, red, s * 32.9 - .25, s * 32.9 + .25, 3.8, 9.0, v - .22, v + .22)
		if i and i < 16: _panes(F, Vector2(s * 32.9, v - 3.0), Vector2(s, 0), -2.3, 2.3, 6.6, 7.9, 1.15, Color("#dfe1df"))
	var n := Vector2(0, 1)
	_bx(F, WorldGenerator.WOOD, red, -31, 8, F.low, 4.4, 0, .5)
	_panes(F, Vector2(0, .5), n, -16, -1, .15, 2.7, 1.5, Color("#dcdcd8"))
	_panes(F, Vector2(0, .5), n, 2, 7.5, 1.0, 2.9, 1.8, Color("#dcdcd8"))
	g.quad(ROOF, Color(Color("#3a3c3e"), .5), _p(F, Vector2(-31.5, 4.4), 3.6), _p(F, Vector2(8.8, 4.4), 3.6), _p(F, Vector2(8.8, 0), 4.9), _p(F, Vector2(-31.5, 0), 4.9))
	_bx(F, WorldGenerator.WOOD, red, -31.5, 8.8, 3.3, 3.62, 4.25, 4.42)
	for x in [-31.5, 8.6]: g.tri(WorldGenerator.WOOD, red, [_p(F, Vector2(x, 4.4), 3.4), _p(F, Vector2(x, 0), 3.4), _p(F, Vector2(x, 0), 4.9)])
	for i in 7: _bx(F, SOLID, Color("#b9bbba"), -31.2 + i * 6.6 - .1, -31.2 + i * 6.6 + .1, F.low, 3.4, 4.1, 4.3)
	var side := Vector2(1, 0)
	_bx(F, SOLID, Color("#d8742a"), 33.05, 33.3, 6.3, 8.6, -4.6, -4.0)
	for t in [["språng", 8.0], ["& kast", 7.2], ["ARENA", 6.3]]: _text(F, t[0], Vector2(33.35, -6.6), side, t[1], .62, "arimo", Color("#2a2c2f"))
	return 9.0


# Tipshallen, the football hall beside it: glued arches under a sheet roof. The photograph is from inside; the red and white outside is a guess after a glimpse of it.
func _tipshall(F: Dictionary, poly: PackedVector2Array) -> float:
	F.o = Vector2(713, 686)
	F.u = Vector2(1, .028).normalized()
	F.v = Vector2(-F.u.y, F.u.x)
	F.worn = 3
	F.trim = Color("#c9ccca")
	_sheer(F, _local(F, poly), F.low, 4.6, SOLID, Color("#7a2d28"))
	var ring := _local(F, poly)
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		var n := (a - b).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) / 2 + n * .1, PackedVector2Array(ring)): n = -n
		var hw := a.distance_to(b) / 2
		_panel(F, (a + b) / 2, n, -hw, hw, F.low, .5, .04, PLASTER, Color(Color("#8f8c86"), .5))
		_panel(F, (a + b) / 2, n, -hw, hw, 4.35, 4.65, .05, SOLID, Color("#c9ccca"))
		if hw < 7: continue
		for k in floori(hw / 4): _panes(F, a.lerp(b, (k + .5) / floori(hw / 4)), n, -1.8, 1.8, 2.6, 3.6, 1.2, Color("#d9dad6"))
		_portal(F, a.lerp(b, .5) + (b - a).normalized() * 3.4, n, [.05, 2.0, 2.3, 0.0], Color("#3a4146"))
	_barrel(F, -37, 37, -125, -.3, 6.0, 10.5, Color("#c9ccca"), Color(Color("#7d8486"), .5), [4.6, SOLID, Color("#7a2d28")])
	for i in 11: for s in [-1, 1]: _panes(F, Vector2(s * 37, -8 - i * 11.0), Vector2(s, 0), -3.5, 3.5, 4.8, 5.8, 1.4, Color("#7a2d28"))
	for x in [-22.0, 0.0, 22.0]: _panel(F, Vector2(x, -.3), Vector2(0, 1), -2.2, 2.2, 4.7, 6.4, .06, 1, _lit(F, Vector2(x, 0), Vector2(0, 1), x, 4))
	return 4.6


# Fortnox Arena (2012), floorball: unpainted boards that have greyed a little, thin rails along them, the names in black. Guessed: that it is the corner
# to the north-west, and the lower hall to the south.
func _fortnox_arena(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(-1, 0))
	F.worn = 3
	var board := Color("#a98f55")
	var grey := Color("#45484a")
	_sheer(F, _local(F, poly), F.low, 7.0, SOLID, grey)
	_bx(F, WorldGenerator.WOOD, board, -29.35, 29.35, .5, 11.6, -62.4, .05)
	_bx(F, PLASTER, Color(Color("#8f8c86"), .5), -29.4, 29.4, F.low, .5, -62.45, .1)
	_bx(F, SOLID, Color("#c8cac8"), -29.6, 29.6, 11.6, 11.85, -62.6, .3)
	for y in [3.2, 5.9, 8.6]: _bx(F, SOLID, Color("#c8cac8"), -29.45, 29.45, y, y + .1, -62.5, .15)
	for x in [-29.4, 29.4]: _bx(F, SOLID, Color("#c8cac8"), x - .1, x + .1, .3, 11.7, .02, .2)
	for e in [[Vector2(-9, .17), Vector2(0, 1), 2.0], [Vector2(-29.47, -11), Vector2(-1, 0), 1.6]]:
		_text(F, "SIFFRAN", e[0], e[1], 7.6, e[2], "arimo", Color("#1f2122"))
		_panel(F, e[0], e[1], -e[2] * 3, e[2] * 3, 7.2, 7.35, .12, SOLID, Color("#1f2122"))
		_text(F, "ARENA", e[0], e[1], 5.55 if e[2] == 2.0 else 5.7, e[2] * .72, "arimo", Color("#1f2122"))
	_bx(F, SOLID, grey, 7, 32, 3.3, 4.7, -.1, 4.5)  # the canopy
	_panes(F, Vector2(0, .1), Vector2(0, 1), 8, 29, .15, 3.2, 1.9, Color("#5b2a28"))
	for x in [12.0, 20.0, 28.0]: _bx(F, SOLID, Color("#8c8f8f"), x - .1, x + .1, F.low, 3.3, 3.9, 4.1)
	_bx(F, SOLID, grey.lightened(.08), -32, -29.3, 4.4, 9.0, -50, -41)  # a box on legs
	for v in [-49.0, -42.0]: _bx(F, SOLID, grey, -31.7, -31.4, F.low, 4.5, v - .15, v + .15)
	_panes(F, Vector2(-32, -45.5), Vector2(-1, 0), -2.0, 2.0, 6.4, 6.9, 1.0, grey)
	_panes(F, Vector2(-29.35, -30), Vector2(-1, 0), -10, 9, .9, 3.0, 1.9, grey)
	return 7.0


# Fortnox's head office (2020): two houses of glass and sheets in greys, and between them, high over the way through, a red bridge. Guessed: the ends and the back.
func _fortnox(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(0, 1))
	var dark := Color("#2b2f33")
	var h := 29.6
	var west := [Vector2(-53.4, -26.1), Vector2(-28.1, -26.1), Vector2(-28.1, -.3), Vector2(-53.4, -.3)]
	var east := [Vector2(-12.7, -25.8), Vector2(12.7, -25.8), Vector2(12.7, 0), Vector2(-12.7, 0)]
	g.out.solids[-1] = _solid(F, west)
	_more.append(_solid(F, east))
	for b in [[-53.4, -28.1, -26.1, -.3], [-12.7, 12.7, -25.8, 0.0]]:
		_bx(F, SOLID, dark, b[0], b[1], F.low, h, b[2], b[3])
		var c := Vector2(b[0] + b[1], b[2] + b[3]) / 2
		for n: Vector2 in [Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0)]:
			var q := c + n * (12.66 if n.x else 12.9)
			var hw := 12.9 if n.x else 12.66
			_panes(F, q, n, -hw + .1, hw - .1, .1, 4.0, 1.7, dark)
			for k in 7: for i in 9:  # sheets of three lengths, shifted from floor to floor
				var x := -hw + (i + .5 * (k % 2)) * hw * 2 / 9.0
				var r := WorldGenerator._hash(i * 3.1 + q.x + n.y, k * 1.9 + q.y + n.x, 187)
				var x1 := minf(x + hw * 2 / 9.0, hw) - .06
				var y := 4.2 + k * 3.62
				_panel(F, q, n, x, x1, y, y + 1.2, .05, SOLID, [Color("#8f918a"), Color("#54595c"), Color("#3b4044")][int(r * 3)])
				_panel(F, q, n, x, x1, y + 1.26, y + 3.56, .05, 1, _lit(F, q, n, x, y))
				if r > .62: _panel(F, q, n, x, x + (x1 - x) * .3, y + 1.26, y + 3.56, .07, SOLID, Color("#a5a598") if r > .8 else Color("#4a4f53"))
	var red := Color("#a34a38")
	_bx(F, SOLID, red, -28.1, -12.7, 7.8, 19.0, -18.9, -5.9)
	_bx(F, SOLID, Color("#5a2620"), -28.1, -12.7, 7.65, 7.8, -18.9, -5.9)
	for e in [[Vector2(-20.4, -5.9), Vector2(0, 1)], [Vector2(-20.4, -18.9), Vector2(0, -1)]]:
		for y in [9.9, 14.6]: _panes(F, e[0], e[1], -5.9, 5.9, y, y + 3.4, 1.95, Color("#7a3427"))
		for i in 5: _panel(F, e[0], e[1], -7.7, 7.7, 7.8 + i * 2.3, 7.84 + i * 2.3, .03, SOLID, red.darkened(.35))
	_text(F, "Siffran", Vector2(-17.0, -5.75), Vector2(0, 1), 8.4, .85, "arimo", Color("#e6e6e2"))
	_text(F, "Siffran", Vector2(6.5, .1), Vector2(0, 1), 27.6, 1.3, "arimo", Color("#e6e6e2"))
	return h


# The football ground of 2012 (Myresjöhus Arena, later Visma Arena): red seats round the pitch under a pale roof that hangs from masts, dark slats below. The wall outside after a night picture.
func _stadium(F: Dictionary, poly: PackedVector2Array) -> float:
	F.o = g._centre(poly)
	F.u = Vector2(1, .018).normalized()  # the pitch lies along v
	F.v = Vector2(-F.u.y, F.u.x)
	F.worn = 1
	var ring := _ring(poly, 14.0, 4.2)
	var loc := _local(F, ring)
	var m := loc.size()
	var at := func(i: int, d: float) -> Vector2:  # d metres in from the wall
		var t: Vector2 = (loc[(i + 1) % m] - loc[i - 1]).normalized()
		return loc[posmod(i, m)] + Vector2(-t.y, t.x) * d
	var band := func(d0: float, y0: float, d1: float, y1: float, cls: int, col: Callable) -> void:
		for i in m: g.quad(cls, col.call(i), _p(F, at.call(i, d0), y0), _p(F, at.call((i + 1) % m, d0), y0), _p(F, at.call((i + 1) % m, d1), y1), _p(F, at.call(i, d1), y1))
	var plain := func(c: Color) -> Callable: return func(_i: int) -> Color: return c
	band.call(0.0, F.low, 0.0, 4.4, SOLID, plain.call(Color("#33292a")))
	for k in 9: band.call(-.06, .4 + k * .45, -.06, .6 + k * .45, SOLID, plain.call(Color("#4a332e")))
	band.call(0.0, 4.4, 4.0, 4.4, SOLID, plain.call(Color("#8f8f8c")))
	band.call(4.0, 4.4, 4.0, 10.2, SOLID, plain.call(Color("#c9cac6")))
	for i in m: if i % 2:
		var a: Vector2 = at.call(i, 4.0)
		var b: Vector2 = at.call((i + 1) % m, 4.0)
		_panes(F, (a + b) / 2, (b - a).orthogonal().normalized(), -a.distance_to(b) / 2 + .1, a.distance_to(b) / 2 - .1, 5.0, 7.8, 2.0, Color("#5a5f62"))
	var seat := func(i: int) -> Color: return Color("#a8262a") if i % 6 else Color("#b9b7b2")  # every sixth a stair
	for k in 12:  # the upper stand, a gangway, the lower one
		var d := 4.3 + k * .95 + (2.0 if k > 6 else 0.0)
		var y := 9.6 - k * .62 - (1.2 if k > 6 else 0.0)
		band.call(d, y, d + .95, y, SOLID, plain.call(Color("#a4a29d")))
		band.call(d + .3, y + .42, d + .36, y, SOLID, seat)
		band.call(d + .95, y, d + .95, y - (.62 if k != 6 else 1.82), SOLID, plain.call(Color("#8b8985")))
	band.call(17.8, F.low, 17.8, 1.5, SOLID, plain.call(Color("#d3d2cd")))
	# the roof: pale, with a wooden underside on cantilevers, and masts with stays
	band.call(-1.5, 12.4, 14.0, 13.6, ROOF, plain.call(Color(.72, .73, .71, .5)))
	band.call(-1.5, 12.2, 14.0, 13.3, SOLID, plain.call(Color("#a88a5c")))
	band.call(14.0, 13.3, 14.0, 13.6, SOLID, plain.call(Color("#c8c9c5")))
	band.call(-1.5, 12.2, -1.5, 12.4, SOLID, plain.call(Color("#c8c9c5")))
	var bar := func(a: Vector2, ya: float, b: Vector2, yb: float, r: float, col: Color) -> void:
		var s := (b - a).orthogonal().normalized() * r
		g.quad(SOLID, col, _p(F, a - s, ya), _p(F, a + s, ya), _p(F, b + s, yb), _p(F, b - s, yb))
		g.quad(SOLID, col, _p(F, a, ya - r), _p(F, a, ya + r), _p(F, b, yb + r), _p(F, b, yb - r))
	for i in range(0, m, 3):
		var q: Vector2 = at.call(i, 1.2)
		_bx(F, SOLID, Color("#2d3033"), q.x - .18, q.x + .18, 4.4, 18.5, q.y - .18, q.y + .18)
		bar.call(q, 18.2, at.call(i, 12.5), 13.5, .05, Color("#2d3033"))
		bar.call(q, 18.2, at.call(i, -1.4), 12.4, .05, Color("#2d3033"))
		bar.call(q, 11.2, at.call(i, 13.0), 13.0, .22, Color("#97774a"))
	# the pitch, 105 x 68
	_bx(F, WorldGenerator.SOLID, Color("#4b7a34"), -40, 40, F.low, .1, -58, 58)
	for k in 10: _panel_flat(F, -34, 34, -52.5 + k * 10.5, -47.25 + k * 10.5, .11, Color("#56883c"))
	var line := Color("#e6e8e2")
	for r in [[-34, 34, -52.5, 52.5], [-20.16, 20.16, -52.5, -36], [-20.16, 20.16, 36, 52.5], [-34, 34, -52.5, 0]]:
		for x in [r[0], r[1]]: _panel_flat(F, x - .07, x + .07, r[2], r[3], .125, line)
		for v in [r[2], r[3]]: _panel_flat(F, r[0], r[1], v - .07, v + .07, .125, line)
	for v in [-52.5, 52.5]:
		for x in [-3.7, 3.7]: _bx(F, SOLID, line, x - .06, x + .06, .1, 2.5, v - .06, v + .06)
		_bx(F, SOLID, line, -3.7, 3.7, 2.44, 2.56, v - .06, v + .06)
	return 4.4


func _panel_flat(F: Dictionary, x0: float, x1: float, v0: float, v1: float, y: float, col: Color) -> void:
	g.quad(SOLID, col, _p(F, Vector2(x0, v0), y), _p(F, Vector2(x1, v0), y), _p(F, Vector2(x1, v1), y), _p(F, Vector2(x0, v1), y))


# The post mill in the park at Smålands museum: grey standing boards, turf on the foot, a rounded roof, a ladder at the back. Guessed: its size, by the people's doors, and which way it is turned.
func _mill(F: Dictionary, poly: PackedVector2Array) -> float:
	F.o = g._centre(poly)
	F.v = Vector2(.9, -.43).normalized()  # the ladder's side
	F.u = F.v.orthogonal() * -1.0
	F.worn = 5
	var wood := Color("#77716a")
	var c := Vector2.ZERO
	var foot := []
	for i in 10: foot.append(Vector2.from_angle((i + .5) * TAU / 10) * 3.55)
	g.out.solids[-1] = _solid(F, foot)
	_rings(F, c, [[3.3, F.low - 1.2], [3.3, 2.7]], 10, _aged(F, WorldGenerator.WOOD, wood), 1.0, WorldGenerator.WOOD)
	_rings(F, c, [[3.42, 2.62], [3.42, 2.76]], 10, Color("#5c564d"), 1.0, SOLID)
	_rings(F, c, [[3.46, 2.74], [3.0, 3.1], [1.2, 3.75]], 10, Color("#6d7040"), 1.0, SOLID)
	var hw := 1.55
	var d := 2.0
	for x in [-hw, hw]: _panel(F, Vector2(x, 0), Vector2(signf(x), 0), -d, d, 3.7, 6.7, 0.0, WorldGenerator.WOOD, _aged(F, WorldGenerator.WOOD, wood))
	_bx(F, SOLID, Color("#4a453f"), -hw, hw, 3.6, 3.72, -d, d)
	for n: Vector2 in [Vector2(0, 1), Vector2(0, -1)]:
		_hole(F, n * d, n, hw * 2, 3.7, 4.6, 1.0, 0.0, WorldGenerator.WOOD, _aged(F, WorldGenerator.WOOD, wood))
	for i in 10:
		var a := Vector2.from_angle(PI * i / 10) * (hw + .15)
		var b := Vector2.from_angle(PI * (i + 1) / 10) * (hw + .15)
		g.quad(ROOF, _aged(F, ROOF, Color("#4b4842")), _p(F, Vector2(a.x, -d - .2), 6.7 + a.y), _p(F, Vector2(b.x, -d - .2), 6.7 + b.y), _p(F, Vector2(b.x, d + .2), 6.7 + b.y), _p(F, Vector2(a.x, d + .2), 6.7 + a.y))
	_panel(F, Vector2(0, d), Vector2(0, 1), -.95, .35, 3.75, 5.9, .05, WorldGenerator.WOOD, Color("#2f2b27"))
	var beam := func(p0: Vector3, p1: Vector3, r: float) -> void:  # x, y, v
		var dir := (p1 - p0).normalized()
		var side := dir.cross(Vector3.UP if absf(dir.y) < .9 else Vector3.RIGHT).normalized() * r
		var up := side.cross(dir).normalized() * r
		for e in [[side, up], [up, -side], [-side, -up], [-up, side]]:
			var o: Vector3 = e[0] + e[1]
			var w: Vector3 = e[0] - e[1]
			g.quad(SOLID, wood.darkened(.1), _p(F, Vector2(p0.x + w.x, p0.z + w.z), p0.y + w.y), _p(F, Vector2(p1.x + w.x, p1.z + w.z), p1.y + w.y), _p(F, Vector2(p1.x + o.x, p1.z + o.z), p1.y + o.y), _p(F, Vector2(p0.x + o.x, p0.z + o.z), p0.y + o.y))
	for x in [-.95, .35]: beam.call(Vector3(x, 4.0, d + .05), Vector3(x, .75, 5.5), .07)
	for i in 10: beam.call(Vector3(-.95, 3.7 - i * .3, 2.37 + i * .318), Vector3(.35, 3.7 - i * .3, 2.37 + i * .318), .035)
	beam.call(Vector3(.75, 4.5, d + .05), Vector3(.75, .75, 5.55), .06)
	beam.call(Vector3(-1.3, .75, 5.55), Vector3(1.1, .75, 5.55), .09)
	for x in [-1.3, 1.1]: for e in [-.6, .5]: beam.call(Vector3(x, .75, 5.55), Vector3(x + signf(x) * .5, F.low - .5, 5.55 + e), .07)
	beam.call(Vector3(0, 6.4, -d + .3), Vector3(0, 6.4, -d - .75), .2)  # the axle and four sails, bare lattice
	for k in 4:
		var t := Vector2.from_angle(.22 + k * PI / 2)
		var s := t.orthogonal()
		var pt := func(r: float, w: float) -> Vector3: return Vector3(t.x * r + s.x * w, 6.4 + t.y * r + s.y * w, -d - .7)
		beam.call(pt.call(0.0, 0.0), pt.call(5.6, 0.0), .08)
		for w in [-.55, .55]: beam.call(pt.call(1.7, w), pt.call(5.5, w), .025)
		for i in 6: beam.call(pt.call(1.7 + i * .76, -.55), pt.call(1.7 + i * .76, .55), .025)
	return 6.6


# Katedralskolan's hall in Växjö, after one photograph on Wikimedia Commons (looked at 2026-12-27) that fits the outline: the row of seats seen from the side, as a
# lens of glass and concrete that rises over the way in; a clock on the wall and a bell between two posts on the yard. Our guesses: everything but this front.
const LENS := [[0.0, 1.5, 6.8], [.08, 1.4, 7.5], [.2, 1.6, 8.6], [.32, 1.9, 9.4], [.45, 2.3, 10.1], [.58, 2.7, 10.5], [.7, 3.2, 10.8], [.82, 3.9, 11.0], [.92, 4.8, 11.05], [1.0, 5.5, 11.0]]  # how far along, its underside, its top
func _aula(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(0, 1))
	F.worn = 4
	F.trim = Color("#d6d6d0")
	F.sash = Color("#d6d6d0")
	var concrete := Color("#aeaba1")
	var white := Color("#dcdcd6")
	var glass := Color("#3f4642")
	var post := Color("#3f5566")
	var n := Vector2(0, 1)
	var ring := _local(F, poly).filter(func(q: Vector2) -> bool: return absf(q.y) > .5)
	var gap := 0  # between the west side and the way in, where the hall's front was: one walks in under it
	for i in ring.size(): if ring[i].distance_to(ring[(i + 1) % ring.size()]) > 15.0 and maxf(ring[i].y, ring[(i + 1) % ring.size()].y) > -7.0: gap = i + 1
	var under := [Vector2(-8.9, -1.2), Vector2(-5.6, -1.2), Vector2(-5.6, -5.9)]
	if ring[gap - 1].x > 0: under.reverse()
	ring = ring.slice(0, gap) + under + ring.slice(gap)
	g.out.solids[-1] = _solid(F, ring)
	_sheer(F, ring, F.low, 7.2, PLASTER, concrete)
	var at := func(t: float, k: int) -> float:
		for i in LENS.size() - 1: if t <= LENS[i + 1][0]: return lerpf(LENS[i][k], LENS[i + 1][k], (t - LENS[i][0]) / (LENS[i + 1][0] - LENS[i][0]))
		return LENS[-1][k]
	var back := -17.0
	var cols := 26
	for i in cols:
		var a := float(i) / cols
		var b := float(i + 1) / cols
		var xa := lerpf(-8.9, 8.9, a)
		var xb := lerpf(-8.9, 8.9, b)
		var ya := [at.call(a, 1), at.call(a, 2)]
		var yb := [at.call(b, 1), at.call(b, 2)]
		var lit := _lit(F, Vector2.ZERO, n, floorf(i / 4.0), 3)  # one big room: the same light behind several panes
		g.quad(1, Color(glass, lit.a), _p(F, Vector2(xa, -.25), ya[0]), _p(F, Vector2(xb, -.25), yb[0]), _p(F, Vector2(xb, -.25), yb[1]), _p(F, Vector2(xa, -.25), ya[1]))
		for k in 2:  # the rim, and the shell's under and upper side
			var o: float = [-.28, .28][k]
			g.quad(PLASTER, _aged(F, PLASTER, concrete), _p(F, Vector2(xa, 0), ya[k]), _p(F, Vector2(xb, 0), yb[k]), _p(F, Vector2(xb, 0), yb[k] + o), _p(F, Vector2(xa, 0), ya[k] + o))
			g.quad(PLASTER, _aged(F, PLASTER, concrete), _p(F, Vector2(xa, 0), ya[k]), _p(F, Vector2(xb, 0), yb[k]), _p(F, Vector2(xb, -.3), yb[k]), _p(F, Vector2(xa, -.3), ya[k]))
			g.quad([PLASTER, ROOF][k], [_aged(F, PLASTER, concrete), Color(Color("#3a3c3d"), .5)][k], _p(F, Vector2(xa, 0), ya[k] + o), _p(F, Vector2(xb, 0), yb[k] + o), _p(F, Vector2(xb, back), yb[k] + o), _p(F, Vector2(xa, back), ya[k] + o))
		g.quad(PLASTER, _aged(F, PLASTER, concrete), _p(F, Vector2(xa, back), ya[0] - .28), _p(F, Vector2(xb, back), yb[0] - .28), _p(F, Vector2(xb, back), yb[1] + .28), _p(F, Vector2(xa, back), ya[1] + .28))
		if i: _panel(F, Vector2(xa, -.25), n, -.035, .035, ya[0], ya[1], .05, SOLID, white)
		for r in 8:  # the cross bars, level
			var y := 2.7 + r * 1.2
			if y > maxf(ya[0], yb[0]) and y < minf(ya[1], yb[1]): _panel(F, Vector2((xa + xb) / 2, -.25), n, (xa - xb) / 2, (xb - xa) / 2, y - .035, y + .035, .05, SOLID, white)
	for x in [-8.9, 8.9]:
		var e: Array = LENS[0 if x < 0 else -1]
		_panel(F, Vector2(x, back / 2), Vector2(signf(x), 0), back / 2, -back / 2, e[1] - .28, e[2] + .28, .05, PLASTER, concrete)
		for k in 4: _panel(F, Vector2(x, back / 2), Vector2(signf(x), 0), -back / 2 * (k / 2.0 - 1) - .015, -back / 2 * (k / 2.0 - 1) + .015, e[1], e[2], .07, SOLID, Color("#807d75"))
	for x in [-2.5, 3.2]: _rings(F, Vector2(x, -2.2), [[.14, F.low], [.14, at.call((x + 8.9) / 17.8, 1) - .1]], 8, post, 1.0, SOLID)
	_rings(F, Vector2(14.0, -13.5), [[2.9, 7.0], [2.9, 11.6]], 14, Color("#2f302f"), 1.0, SOLID)
	_lid(F, PackedVector2Array(range(14).map(func(i: int) -> Vector2: return Vector2(14.0, -13.5) + Vector2.from_angle(i * TAU / 14) * 2.9)), 11.6, Color("#3a3b3a"))
	# the wall with the way in
	var q := Vector2(16.4, -5.45)
	var w := Vector2(-.058, 1).normalized()
	_panes(F, Vector2(2.4, -5.9), n, -7.6, 7.6, .15, 2.7, 1.9, white)
	_panes(F, q, w, -5.0, -.7, .1, 2.25, 1.1, white)
	_bx(F, SOLID, Color("#33383a"), 11.2, 15.9, 2.35, 2.65, -5.6, -4.1)
	for x in [-5.6, -3.4, -1.1]: _win(F, q + w.orthogonal() * -x, w, [4.7, .6, .6, 0.0])
	for x in [-3.0, 0.0, 3.0]: _panel(F, q, w, x - .015, x + .015, 2.8, 7.2, .02, SOLID, Color("#807d75"))
	_panel(F, q, w, -6.0, 6.0, 4.0, 4.03, .02, SOLID, Color("#807d75"))
	var c := q + w.orthogonal() * -1.8
	_disc(F, c, w, 6.3, 1.22, .1, Color("#55585a"))
	_disc(F, c, w, 6.3, 1.12, .13, Color("#f0f0ec"))
	for h in [[2.05, .95], [-1.2, .7]]:  # the hands: ten past eight, as in the photograph
		var d := Vector2(sin(h[0]), cos(h[0]))
		var r := w.orthogonal() * -1.0
		var tip: Vector2 = d * h[1]
		var s := Vector2(-d.y, d.x) * .045
		var hand := [-d * .15 - s, tip - s, tip + s, -d * .15 + s].map(func(m: Vector2) -> Vector3: return _p(F, c + w * .16 + r * m.x, 6.3 + m.y))
		g.quad(SOLID, Color("#222426"), hand[0], hand[1], hand[2], hand[3])
	# the other sides: rows of windows where a wall is long enough
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		if a.distance_to(b) < 7.0 or (maxf(a.y, b.y) > -7.0 and (a.x < 0 or minf(a.y, b.y) > -7.0)): continue  # not the front, nor the hall's own side
		var out := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) / 2 + out * .05, PackedVector2Array(ring)): out = -out
		var hw := a.distance_to(b) / 2 - .6
		for y in [1.0, 4.3]: _panes(F, (a + b) / 2, out, -hw, hw, y, y + 1.6, 1.4, white)
	# the bell on the yard
	var bell := _own_floor(F, Vector2(12.5, 34))
	for x in [12.05, 12.95]:
		_bx(bell, PLASTER, Color("#8f8a80"), x - .09, x + .09, F.low, 4.7, 33.8, 34.2)
		g.block(_w(F, Vector2(x, 33.8)), _w(F, Vector2(x, 34.2)), .1)
	_bx(bell, SOLID, Color("#4d6a5c"), 11.9, 13.1, 4.7, 4.78, 33.7, 34.3)
	_bx(bell, SOLID, Color("#4a4d4a"), 12.1, 12.9, 4.4, 4.5, 33.95, 34.05)
	_rings(bell, Vector2(12.5, 34), [[.3, 3.75], [.24, 3.85], [.17, 4.15], [.12, 4.33], [0.0, 4.4]], 10, Color("#5b7566"), 1.0, SOLID)
	return 7.2


# ---------- Moheda, by the station: the food shop and the old goods house, after the user's street photographs (2026) ----------

func _tube(F: Dictionary, a: Vector3, b: Vector3, r0: float, r1: float, col: Color) -> void:  # a round limb from a to b, in the house's directions (x, height, out)
	var d := (b - a).normalized()
	var s := d.cross(Vector3(0, 0, 1) if absf(d.z) < .8 else Vector3(1, 0, 0)).normalized()
	var t := d.cross(s)
	var at := func(c: Vector3, r: float, i: int) -> Vector3:
		var q := c + (s * cos(TAU * i / 7) + t * sin(TAU * i / 7)) * r
		return _p(F, Vector2(q.x, q.z), q.y)
	for i in 7: g.quad(WorldGenerator.WOOD, col, at.call(a, r0, i), at.call(a, r0, i + 1), at.call(b, r1, i + 1), at.call(b, r1, i))
	for i in 7: g.tri(WorldGenerator.WOOD, col.lightened(.25), [_p(F, Vector2(b.x, b.z), b.y), at.call(b, r1, i), at.call(b, r1, i + 1)])


func _kerb(line: Array) -> void:  # granite, along points on the map, following the ground
	for i in line.size() - 1:
		var n := ceili(line[i].distance_to(line[i + 1]) / 1.0)
		for k in n:
			var a: Vector2 = line[i].lerp(line[i + 1], float(k) / n)
			var b: Vector2 = line[i].lerp(line[i + 1], (k + .97) / n)
			var s := (b - a).orthogonal().normalized() * .08
			var y := func(q: Vector2, up: float) -> Vector3: return Vector3(q.x, g.height(q.x, q.y) + up, q.y)
			var col := Color("#8d8780").darkened(WorldGenerator._hash(a.x, a.y, 190) * .15)
			g.quad(SOLID, col, y.call(a - s, .13), y.call(b - s, .13), y.call(b + s, .13), y.call(a + s, .13))
			for e in [-s, s]: g.quad(SOLID, col.darkened(.12), y.call(a + e, -.05), y.call(b + e, -.05), y.call(b + e, .13), y.call(a + e, .13))


# The food shop: a low hall behind a grey sheet-metal fascia on brick piers, the way in under a barrel vault at the corner, the north side's roof folded up and
# down, a red band set back over it, and the wing for returned bottles, which the map has not. In the photographs: the east and north sides. Guessed: the south and the back.
func _food_hall(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(1, 0))  # x to the north, y out to the street
	F = _own_floor(F, Vector2(12, 5))
	F.worn = 2
	F.trim = Color("#34373a")
	F.sash = Color("#d9d8d3")
	var brick := Color("#8f4632")
	var panel := Color("#c9c6bc")
	var grey := Color("#787c85")
	var red := Color("#cf3527")
	var n := Vector2(0, 1)
	g.out.solids[-1] = _solid(F, [Vector2(20.3, -.7), Vector2(20.3, -24.3), Vector2(15.4, -24.3), Vector2(15.4, -34.4), Vector2(-16.5, -34.4), Vector2(-16.5, -24.3), Vector2(-26, -24.3), Vector2(-26, 3.3),
		Vector2(-15.9, 3.3), Vector2(-15.9, 0), Vector2(-7.3, 0), Vector2(-7.3, 2.1), Vector2(9.5, 2.1), Vector2(9.5, 0), Vector2(15.9, 0), Vector2(15.9, -.7)])  # one walks in under the canopy
	g.solid_kind[-1] = ""  # no hedge
	var mass := func(x0: float, x1: float, v0: float, v1: float, h: float) -> void:  # light sheets over brick, and its flat roof
		_bx(F, PLASTER, panel, x0, x1, F.low, h, v0, v1)
		_bx(F, WorldGenerator.BRICK, brick, x0 - .05, x1 + .05, F.low, .95, v0 - .05, v1 + .05)
		_lid(F, PackedVector2Array([Vector2(x0, v0), Vector2(x1, v0), Vector2(x1, v1), Vector2(x0, v1)]), h + .02, Color("#5c5f61"))
	var fascia := func(x0: float, x1: float, v0: float, v1: float) -> void:
		_bx(F, SOLID, grey, x0, x1, 2.55, 3.45, v0, v1)
		_bx(F, SOLID, Color("#c4c6c8"), x0 - .03, x1 + .03, 3.45, 3.5, v0 - .03, v1 + .03)
		for k in floori(x1 - x0): _panel(F, Vector2(x0 + k + .5, v1), n, -.02, .02, 2.55, 3.45, .02, SOLID, grey.darkened(.22))
		for k in floori(v1 - v0): for s in [[x0, -1], [x1, 1]]: _panel(F, Vector2(s[0], v0 + k + .5), Vector2(s[1], 0), -.02, .02, 2.55, 3.45, .02, SOLID, grey.darkened(.22))
	var pier := func(x: float, v0: float, v1: float) -> void: _bx(F, WorldGenerator.BRICK, brick, x - .25, x + .25, F.low, 2.56, v0, v1)
	mass.call(-19.1, 15.9, -24.3, 0, 4.25)
	mass.call(-16.5, 15.4, -34.4, -24.3, 3.3)
	mass.call(-26, -15.9, -7.4, 3.3, 3.3)
	mass.call(-26, -19.1, -24.3, -7.4, 3.0)
	mass.call(-7.3, 9.5, -.1, 2.1, 2.6)
	# the band over it all
	_bx(F, SOLID, Color("#26282b"), -15.9, 9.6, 3.3, 3.55, 0, .1)
	_bx(F, SOLID, red, -15.9, 5.0, 3.55, 4.25, 0, .12)
	_bx(F, SOLID, red, 15.9, 16.02, 3.5, 4.25, -2.8, .12)
	_bx(F, SOLID, grey, 15.9, 16.0, 3.4, 4.25, -24.3, -2.8)
	_bx(F, SOLID, Color("#dcdddb"), -19.2, 16.05, 4.25, 4.33, -24.4, .16)
	_lid(F, PackedVector2Array([Vector2(-19, -24.2), Vector2(15.8, -24.2), Vector2(15.8, 0), Vector2(-19, 0)]), 4.34, Color("#5c5f61"))
	_bx(F, SOLID, Color("#e9e8e3"), 5.0, 9.7, 3.5, 4.4, 0, .2)
	_text(F, "Torghallen", Vector2(7.2, .22), n, 3.76, .42, "arimo", red, true)  # its real name and emblem are a firm's (D-033)
	_text(F, "alla dagar 8-21", Vector2(1.6, .14), n, 3.74, .3, "arimo", Color("#f0ece6"), true)
	for v in [-6.0, -13.0]: for x in [-9.0, 2.0]: _bx(F, SOLID, Color("#8b8f92"), x, x + 1.6, 4.3, 5.0, v, v + 1.2)
	# the wall with the lettering, between brick piers
	for k in 6: pier.call(-7.05 + k * 3.26, 2.0, 2.28)
	fascia.call(-7.6, 9.6, -.1, 2.6)
	for t in [["Frukt & grönt", 0, .26], ["Alltid nybakat", 2, .26], ["8-21", 3, .5], ["TORGHALLEN", 4, .28]]:
		_text(F, t[0], Vector2(-5.42 + t[1] * 3.26, 2.14), n, 1.62, t[2], "arimo", red, true)
	for k in 4: _panel(F, Vector2(-3.2 + k * .68, 2.1), n, -.28, .28, 1.3, 2.1, .03, SOLID, [Color("#2f7fb5"), Color("#5f9e3a"), Color("#d8d2c0"), red][k])
	# the high wall set back, with three windows
	for x in [-14.6, -12.4, -10.2]: _win(F, Vector2(x, 0), n, [1.2, .9, 1.1, 0.0])
	# the way in: an open corner on piers, glass doors in red frames, flowers for sale
	for x in [9.75, 15.0, 20.05]: pier.call(x, 3.45, 3.95)
	for v in [1.5, -.75]: pier.call(20.05, v, v + .5)
	_bx(F, WorldGenerator.BRICK, brick, 19.9, 20.25, F.low, .95, -.7, 3.6)
	_bx(F, PLASTER, panel, 15.9, 20.3, F.low, 2.6, -.9, -.7)
	fascia.call(9.4, 20.6, -.9, 4.25)
	_lid(F, PackedVector2Array([Vector2(9.4, -.9), Vector2(20.6, -.9), Vector2(20.6, 4.25), Vector2(9.4, 4.25)]), 3.51, Color("#5c5f61"))
	_panes(F, Vector2(12.4, .06), n, -2.4, 2.4, .02, 2.5, 1.2, red, true)
	var arc := func(t: float) -> float: return 3.5 + 1.1 * (1.0 - t * t)
	for i in 12:
		var a := -1.0 + i / 6.0
		var b := a + 1 / 6.0
		var qa := 12.4 + a * 2.6
		var qb := 12.4 + b * 2.6
		g.quad(SOLID, grey.darkened(.12), _p(F, Vector2(qa, 4.2), 3.5), _p(F, Vector2(qb, 4.2), 3.5), _p(F, Vector2(qb, 4.2), arc.call(b)), _p(F, Vector2(qa, 4.2), arc.call(a)))
		g.quad(ROOF, Color(Color("#565a60"), .5), _p(F, Vector2(qa, 4.3), arc.call(a) + .04), _p(F, Vector2(qb, 4.3), arc.call(b) + .04), _p(F, Vector2(qb, -1.5), arc.call(b) + .04), _p(F, Vector2(qa, -1.5), arc.call(a) + .04))
	_text(F, "TORG", Vector2(12.4, 4.24), n, 3.68, .52, "arimo", red, true)
	for q in [Vector2(7.2, 1.0), Vector2(12.4, 5.0)]:
		g.out.signs.append([_p(F, q, 3.9), 3.9, red * 1.4, 10.0, [], Vector3.ZERO])
	for k in 5:  # trolleys of flowers
		var x: float = [10.6, 15.9, 17.0, 18.1, 19.1][k]
		for y in [.25, .8, 1.35]:
			_bx(F, SOLID, Color("#8f9598"), x - .45, x + .45, y, y + .04, 2.7, 3.3)
			for i in 4: _bx(F, SOLID, Color("#3f7a35").lerp([Color("#d8452f"), Color("#e8c23a"), Color("#e6e2ea"), Color("#b04a8c")][(k + i) % 4], .15 + .6 * WorldGenerator._hash(k, i, 191)), x - .42 + i * .21, x - .25 + i * .21, y + .04, y + .3, 2.76, 3.24)
		for s in [-.45, .42]: _bx(F, SOLID, Color("#8f9598"), x + s, x + s + .03, 0, 1.75, 2.98, 3.02)
	_bx(F, SOLID, Color("#e3bb2c"), 20.26, 20.6, 1.05, 1.75, 2.4, 2.9)  # a letter box
	_rings(F, Vector2(19.2, 4.6), [[.28, 0], [.3, .95], [.02, 1.1]], 10, red, 1.0, SOLID)
	# the north side: its fascia climbs to a gable and folds up again at the far corner
	var fold := [Vector2(-.7, 3.45), Vector2(-4.4, 3.45), Vector2(-9.7, 4.3), Vector2(-16.0, 3.5), Vector2(-24.4, 4.2)]  # out, height
	for i in 4:
		var a: Vector2 = fold[i]
		var b: Vector2 = fold[i + 1]
		g.quad(PLASTER, _aged(F, PLASTER, panel), _p(F, Vector2(20.3, a.x), F.low), _p(F, Vector2(20.3, b.x), F.low), _p(F, Vector2(20.3, b.x), b.y - .7), _p(F, Vector2(20.3, a.x), a.y - .7))
		g.quad(SOLID, grey, _p(F, Vector2(20.6, a.x), a.y - .85), _p(F, Vector2(20.6, b.x), b.y - .85), _p(F, Vector2(20.6, b.x), b.y), _p(F, Vector2(20.6, a.x), a.y))
		g.quad(SOLID, grey.darkened(.4), _p(F, Vector2(20.6, a.x), a.y - .85), _p(F, Vector2(20.6, b.x), b.y - .85), _p(F, Vector2(20.3, b.x), b.y - .85), _p(F, Vector2(20.3, a.x), a.y - .85))
		g.quad(ROOF, Color(Color("#5c5f61"), .5), _p(F, Vector2(20.6, a.x), a.y), _p(F, Vector2(20.6, b.x), b.y), _p(F, Vector2(15.9, b.x), b.y), _p(F, Vector2(15.9, a.x), a.y))
		for k in floori(a.x - b.x):
			var q := a.lerp(b, (k + .5) / (a.x - b.x))
			_panel(F, Vector2(20.6, q.x), Vector2(1, 0), -.02, .02, q.y - .85, q.y, .02, SOLID, grey.darkened(.22))
			_panel(F, Vector2(20.3, q.x), Vector2(1, 0), -.015, .015, .95, q.y - .8, .015, SOLID, panel.darkened(.14))
	g.quad(PLASTER, _aged(F, PLASTER, panel), _p(F, Vector2(15.9, -24.3), F.low), _p(F, Vector2(20.3, -24.3), F.low), _p(F, Vector2(20.3, -24.3), 4.2), _p(F, Vector2(15.9, -24.3), 4.2))
	_bx(F, WorldGenerator.BRICK, brick, 15.9, 20.36, F.low, .95, -24.36, -.7)
	# the wing for returned bottles
	for x in [-16.15, -17.55, -20.95, -25.75]: pier.call(x, 3.2, 3.48)
	_panes(F, Vector2(-19.25, 3.36), n, -1.42, 1.42, .02, 2.15, .72, red)
	_text(F, "Returstation", Vector2(-23.35, 3.34), n, 1.55, .32, "arimo", red, true)
	fascia.call(-26.3, -15.1, -7.5, 3.75)
	_lid(F, PackedVector2Array([Vector2(-26.3, -7.5), Vector2(-15.1, -7.5), Vector2(-15.1, 3.75), Vector2(-26.3, 3.75)]), 3.51, Color("#5c5f61"))
	_bx(F, SOLID, grey, -24.5, -17.0, 3.5, 4.4, -6.5, -2.0)
	_bx(F, WorldGenerator.BRICK, brick, -17.0, -16.6, 3.5, 4.4, -6.5, -2.0)
	# the bicycle shelter by the north wall
	var steel := Color("#23262a")
	for x in [21.3, 23.6, 25.9]: for v in [-5.9, -3.6]: _bx(F, SOLID, steel, x - .06, x + .06, F.low, 2.3, v - .06, v + .06)
	for i in 6:
		var a := -1.0 + i / 3.0
		var b := a + 1 / 3.0
		g.quad(SOLID, Color("#cfcdb8"), _p(F, Vector2(20.9, -4.75 + a * 1.5), 2.65 - a * a * .35), _p(F, Vector2(26.5, -4.75 + a * 1.5), 2.65 - a * a * .35), _p(F, Vector2(26.5, -4.75 + b * 1.5), 2.65 - b * b * .35), _p(F, Vector2(20.9, -4.75 + b * 1.5), 2.65 - b * b * .35))
	for k in 4: _panel(F, Vector2(22.0 + k * 1.15, -3.55), n, -.5, .5, .7, 1.6, 0.0, SOLID, Color("#b9bdba"))
	for k in 2: _panel(F, Vector2(25.95, -5.3 + k * 1.1), Vector2(1, 0), -.48, .48, .7, 1.6, 0.0, SOLID, Color("#b9bdba"))
	for y in [.6, 1.65]: _bx(F, SOLID, steel, 21.3, 25.95, y, y + .07, -3.62, -3.56)
	# painted on the asphalt: two bays by the north wall, and an arrow for the way through
	for l in [[Vector2(147, 115.8), Vector2(147, 120.8)], [Vector2(150.4, 115.4), Vector2(150.4, 120.8)], [Vector2(153.8, 115), Vector2(153.8, 120.8)], [Vector2(158.6, 124), Vector2(158.6, 128)], [Vector2(158, 127.2), Vector2(158.6, 128.3)], [Vector2(159.2, 127.2), Vector2(158.6, 128.3)]]:
		g._ribbon(PackedVector2Array(l), .12, .05, WorldGenerator.ROAD, Color("#d0d0c8"))
	# the street's side of the car park: planted beds within granite kerbs
	for r in [Rect2(166.9, 121, 1.9, 31), Rect2(166.9, 159.5, 1.9, 9)]:
		var mid: float = r.position.x + .95
		g._ribbon(PackedVector2Array([Vector2(mid, r.position.y), Vector2(mid, r.end.y)]), 1.8, .05, WorldGenerator.GRAVEL, Color("#8a8478"))
		g._ribbon(PackedVector2Array([Vector2(170.1, r.position.y - (7.5 if r.position.y < 130 else 0.0)), Vector2(170.4, r.end.y)]), 2.3, .045, WorldGenerator.ROAD, Color("#5c5d5f"))  # the pavement
		var e := Vector2(r.end.x, r.position.y)
		_kerb([r.position, e, r.end, Vector2(r.position.x, r.end.y), r.position])
		for k in floori(r.size.y / 1.9):  # tufts of tall grass
			var c := Vector2(r.position.x + .95 + (WorldGenerator._hash(k, r.position.y, 192) - .5) * .5, r.position.y + 1.2 + k * 1.9)
			var y0: float = g.height(c.x, c.y)
			for i in 34:
				var d := Vector2.from_angle(i * 2.4) * (.2 + .5 * WorldGenerator._hash(i, k, 193))
				var s := d.orthogonal().normalized() * .05
				var h := .45 + .3 * WorldGenerator._hash(i, k, 194)
				var o := c + d * .45
				g.tri(SOLID, Color("#5f8a3a").lerp(Color("#8fae55"), WorldGenerator._hash(i, k, 195)), [Vector3(o.x - s.x, y0, o.y - s.y), Vector3(o.x + s.x, y0, o.y + s.y), Vector3(c.x + d.x * 1.25, y0 + h, c.y + d.y * 1.25)])
	return 3.45


# The old goods house by the railway: red brick under a low roof, a loading dock towards the street, a gate up a ramp in the north gable. Guessed: the south gable and the back.
func _goods_house(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(-1, 0))  # x to the south, y out to the street
	F = _own_floor(F, Vector2(-8, 3))
	F.worn = 3
	F.trim = Color("#22252a")
	F.sash = Color("#e8e6df")
	g.solid_kind[-1] = ""
	var brick := Color("#9a4a34")
	var stone := Color("#8f9690")
	var n := Vector2(0, 1)
	_block(F, -15.45, 15.45, -10.1, 0, {h = 3.9, cls = WorldGenerator.BRICK, col = brick, foot = [.6, stone], roof = [Color("#55504c"), 1.55, .45], gable = true, ridge = "x", eaves = true, verge = true, sides = []})
	F.trim = Color("#dedcd4")
	for w in [[-13.1, 1.9, .95, 1.15], [-11.4, 1.9, .95, 1.15], [-1.25, 1.9, .95, 1.15], [2.25, 1.85, .85, 1.2], [4.05, 1.85, .85, 1.2], [5.75, 1.85, .85, 1.2]]: _win(F, Vector2(w[0], 0), n, [w[1], w[2], w[3], 0.0])
	_bx(F, SOLID, Color("#dfded8"), 7.45, 12.75, .5, 3.65, 0, .12)  # the white bay
	_panes(F, Vector2(10.1, .12), n, -2.5, 2.5, 1.35, 2.95, .84, Color("#e8e7e2"))
	# the dock under its roof
	_panel(F, Vector2(-6.9, 0), n, -2.7, 2.7, .95, 3.2, .03, WorldGenerator.BRICK, brick.darkened(.18))
	_portal(F, Vector2(-3.7, 0), n, [.95, 1.05, 2.15, 0.0], Color("#3a2320"))
	for x in [-9.75, -4.4, -2.95]: _bx(F, PLASTER, Color("#9a978b"), x - .13, x + .13, .6, 3.3, 0, .16)
	_bx(F, SOLID, Color("#2a2c2e"), -10.1, -2.4, 3.3, 3.52, 0, 1.7)
	_tread(F, -9.9, -.4, .05, 1.6, .95, Color("#8d8f8b"))
	for i in 4: _tread(F, -.4 + i * .3, -.1 + i * .3, .05, 1.3, .76 - i * .19, Color("#6f716e"))
	for x in [-9.95, .5]: _bx(F, SOLID, Color("#1d2023"), x - .05, x + .05, F.low, 3.8, .06, .16)
	_bx(F, SOLID, Color("#c9a62e"), -15.05, -14.05, 2.05, 2.65, 0, .05)  # a firm's board, without its name (D-033)
	_bx(F, SOLID, Color("#15171a"), -15.0, -14.1, 2.1, 2.6, 0, .07)
	_text(F, "VERKSTAD", Vector2(-14.55, .08), n, 2.29, .12, "arimo", Color("#d9b63a"))
	_bx(F, SOLID, Color("#a9aca8"), -15.1, -13.8, 3.1, 3.3, 0, .2)
	# the gate in the gable, and the ramp up to it
	var gable := Vector2(-15.45, -5.05)
	var w := Vector2(-1, 0)
	_panel(F, gable, w, -1.8, 1.8, 0, 4.7, .04, PLASTER, Color("#8c8a76"))
	_panel(F, gable, w, -1.35, 1.35, .95, 3.7, .07, WorldGenerator.WOOD, Color("#7c6a5e"))
	for s in [-1.3, .05]: _panes(F, gable + w * .05, w, s, s + 1.25, 2.2, 3.55, .62, Color("#8d8578"))
	for i in 14: _tread(F, -15.5 - (i + 1) * .42, -15.5 - i * .42, -7.3, -2.8, .93 - i * .066, Color("#77756f"))
	# the chimneys on the ridge
	_bx(F, WorldGenerator.BRICK, brick, 4.0, 5.1, 4.6, 6.9, -5.7, -4.8)
	_bx(F, SOLID, Color("#2a2c2e"), 3.9, 5.2, 6.9, 7.05, -5.8, -4.7)
	_bx(F, SOLID, Color("#1d2023"), 1.2, 1.8, 5.0, 6.1, -5.3, -4.8)
	# two old street trees cut back to their stumps
	for t in [[Vector2(180.4, 116.3), 1.0, 1.0], [Vector2(179.2, 127.3), .92, -1.0]]:
		var q := Vector2((t[0] - F.o).dot(F.u), (t[0] - F.o).dot(F.v))
		var y: float = g.height(t[0].x, t[0].y) - F.by
		var s: float = t[1]
		var bark := Color("#6b6350")
		var top := Vector3(q.x + .1 * t[2], y + 2.7 * s, q.y)
		_tube(F, Vector3(q.x, y - .1, q.y), Vector3(q.x, y + .5, q.y), .55 * s, .4 * s, bark.lerp(Color("#5f6b3a"), .4))
		_tube(F, Vector3(q.x, y + .45, q.y), top, .4 * s, .36 * s, bark.lerp(Color("#5f6b3a"), .2))
		for l in [[.75, 1.9, .1], [-.5, 1.1, -.25], [-.1, 1.5, .35]]:
			var end := top + Vector3(l[0] * t[2], l[1], l[2]) * s
			_tube(F, top - Vector3(0, .25, 0), end, .27 * s, .17 * s, bark)
			_tube(F, end - Vector3(0, .12, 0), end + Vector3(0, .16, 0), .24 * s, .2 * s, bark.darkened(.1))
		g.block(t[0], t[0], .45 * s)
	return 3.9


# The workshop with the filling station by the bridge in Moheda, after the owner's street photographs of 2026: red brick, a flat roof behind a ribbed brown band, the shop's
# red-framed glass, the workshop's gate to the right, and on the grass in front the gas tank's cage and concrete blocks. Guessed: the back and the gables. The roof over the
# pumps, their yard and the price pylon are the generator's (_fuel_canopies).
func _workshop(F: Dictionary, poly: PackedVector2Array) -> float:
	_frame(F, poly, Vector2(-.6, -.8))  # x to the west, y out to the street
	F = _own_floor(F, Vector2(0, 2))
	F.worn = 3
	F.trim = Color("#3a3634")
	F.sash = Color("#2b2a2a")
	g.solid_kind[-1] = ""
	var n := Vector2(0, 1)
	var brick := Color("#9c4630")
	var band := Color("#4c3029")
	var red := Color("#c22f2a")
	var L := 12.5
	var D := -12.25
	_bx(F, WorldGenerator.BRICK, brick, -L, L, F.low, 3.05, D, 0)
	_bx(F, SOLID, Color("#5f5a55"), -L - .03, L + .03, F.low, .12, D - .03, .03)
	for i in 3: _bx(F, SOLID, band.darkened(i * .07), -L - .1 - i * .05, L + .1 + i * .05, 3.0 + i * .29, 3.27 + i * .29, D - .1 - i * .05, .1 + i * .05)
	_bx(F, SOLID, Color("#2e2522"), -L - .23, L + .23, 3.85, 3.92, D - .23, .23)
	_lid(F, PackedVector2Array([Vector2(-L, D), Vector2(L, D), Vector2(L, 0), Vector2(-L, 0)]), 3.93, Color("#55524e"))
	for x in [-6.95, 8.05]: _panel(F, Vector2(x, 0), n, -.02, .02, .12, 3.0, .01, SOLID, brick.darkened(.45))  # joints in the brick
	for x in [-10.6, -8.3, -5.6, -3.5, 4.3, 6.6]: _win(F, Vector2(x, 0), n, [.95, 1.0, 1.15, 0.0])
	for x in [-8.0, -4.0, 0.0, 4.0, 8.0]: _win(F, Vector2(x, D), Vector2(0, -1), [1.7, 1.2, .6, 0.0])
	# the shop: glass in red frames under a dark lintel, a white door with a chequered foot
	_panel(F, Vector2(.55, 0), n, -2.45, 2.45, 0, 2.55, .02, SOLID, Color("#4a1d1a"))
	_panes(F, Vector2(-.95, .02), n, -.9, .9, .5, 2.3, .9, red)
	_panes(F, Vector2(2.2, .02), n, -.75, .75, .5, 2.3, .75, red)
	_bx(F, SOLID, red.darkened(.15), -1.9, 0.0, .08, .5, 0, .06)
	_bx(F, SOLID, red.darkened(.15), 1.4, 3.0, .08, .5, 0, .06)
	_bx(F, SOLID, Color("#e6e4dc"), .15, 1.25, .04, 2.2, 0, .09)
	_panel(F, Vector2(.7, .09), n, -.4, .4, 1.0, 2.05, .02, 1, Color(Color("#46545e"), .7))
	for i in 5: for k in 4: _panel(F, Vector2(.7, .09), n, -.4 + i * .16, -.24 + i * .16, .15 + k * .16, .31 + k * .16, .02, SOLID, Color("#1c1c1e") if (i + k) % 2 else Color("#e6e4dc"))
	for t in [[-1.4, 1.5, Color("#2a48b0")], [2.55, 1.35, Color("#d8d4c4")]]: _panel(F, Vector2(t[0], .1), n, -.3, .3, t[1], t[1] + .45, .04, SOLID, t[2])  # posters
	# the workshop's gate, dark, with a row of small panes and a door in it
	_panel(F, Vector2(10.2, 0), n, -1.55, 1.55, 0, 2.85, .02, SOLID, Color("#241f1d"))
	for i in 4: _bx(F, WorldGenerator.WOOD, Color("#3a3330"), 8.75 + i * .73, 9.45 + i * .73, .03, 2.75, 0, .08)
	for i in 4: _panel(F, Vector2(9.1 + i * .73, .08), n, -.24, .24, 1.75, 2.25, .02, 1, Color(Color("#46545e"), .4))
	# the workshop's board, without the firm's name and emblem (D-033)
	_bx(F, SOLID, Color("#2f7a4a"), -12.6, -11.5, 2.95, 4.05, .2, .32)
	_text(F, "OLJA", Vector2(-12.05, .33), n, 3.38, .26, "arimo", Color("#f0ece6"))
	_bx(F, SOLID, Color("#b5403a"), -11.45, -7.4, 2.95, 4.05, .2, .32)
	_text(F, "BILVERKSTAD", Vector2(-9.42, .33), n, 3.55, .34, "arimo", Color("#efe6d6"))
	_text(F, "SERVICE  BILDIAGNOS  REPARATIONER", Vector2(-9.42, .33), n, 3.2, .14, "arimo", Color("#efe6d6"))
	_bx(F, SOLID, red, -10.8, -8.1, 2.45, 2.8, 0, .1)
	_text(F, "DÄCK OCH BROMSAR", Vector2(-9.45, .11), n, 2.55, .15, "arimo", Color("#f0ece6"))
	# the yard is one sheet of asphalt: what is left between the drawn yard (data/edits/moheda.json) and the pumps' own, which look for free ground
	for r: Array in [[-12.6, -10.45, 13.1, 27.3], [-11.25, -10.45, 2.2, 13.2], [-11.25, 15.2, 2.2, 3.0], [14.45, 15.2, 2.9, 27.0]]:
		var gap := PackedVector2Array([_w(F, Vector2(r[0], r[2])), _w(F, Vector2(r[1], r[2])), _w(F, Vector2(r[1], r[3])), _w(F, Vector2(r[0], r[3]))])
		g._drape(gap, WorldGenerator.ROAD, g._yard_asphalt(gap[0], F.u), .02)
		g.yards.append(gap)  # no grass through it
	# a freight container by the river
	var y := func(x: float, v: float) -> float:
		var w := _w(F, Vector2(x, v))
		return g.height(w.x, w.y) - F.by
	var grey := Color("#9aa0a2")
	_bx(F, SOLID, Color("#6d6a64"), -20.0, -14.0, -1.6, y.call(-14.0, 2.0) + .06, .9, 3.3)  # a footing out over the slope
	var c0: float = y.call(-14.0, 2.0) + .06
	_bx(F, SOLID, grey, -20.0, -14.0, c0, c0 + 2.55, .9, 3.3)
	_bx(F, SOLID, Color("#8a4a3a"), -20.05, -13.95, c0 + 2.45, c0 + 2.62, .85, 3.35)
	for i in 24: for v in [3.3, .9]: _bx(F, SOLID, grey.darkened(.16), -19.93 + i * .25, -19.82 + i * .25, c0 + .12, c0 + 2.42, v - .03, v + .03)
	for v in [1.35, 1.75, 2.45, 2.85]: _bx(F, SOLID, Color("#d5d7d6"), -14.0, -13.94, c0 + .1, c0 + 2.4, v - .025, v + .025)
	_bx(F, SOLID, Color("#5c6163"), -14.0, -13.97, c0 + .05, c0 + 2.45, 2.08, 2.12)
	for v in [.95, 3.25]: g.block(_w(F, Vector2(-20, v)), _w(F, Vector2(-14, v)), .1)
	for x in [-19.9, -14.1]: g.block(_w(F, Vector2(x, .95)), _w(F, Vector2(x, 3.25)), .1)
	# the island of grass: the gas tank's cage with its pipes, blocks of concrete, a planter and two flags
	var steel := Color("#8f9496")
	var e: float = y.call(4.6, 15.0)
	_bx(F, PLASTER, Color("#c9c6bc"), 3.2, 3.6, e - .3, e + .95, 14.4, 15.5)
	_bx(F, SOLID, steel, 3.6, 6.0, e, e + 1.0, 14.5, 15.4)
	for i in 11: _bx(F, SOLID, steel.darkened(.25), 3.68 + i * .21, 3.72 + i * .21, e + .06, e + .94, 14.48, 15.42)
	for x in [3.75, 5.85]: _bx(F, SOLID, steel, x - .04, x + .04, e + 1.0, e + 3.2, 14.9, 14.98)
	_bx(F, SOLID, steel, 3.75, 5.85, e + 3.12, e + 3.2, 14.9, 14.98)
	for x in [4.3, 4.85]:
		_bx(F, SOLID, steel, x - .035, x + .035, e + 1.0, e + 6.4, 14.75, 14.82)
		_bx(F, SOLID, Color("#1d2023"), x - .1, x + .1, e + 6.4, e + 6.55, 14.68, 14.89)
	g.block(_w(F, Vector2(3.4, 14.95)), _w(F, Vector2(5.8, 14.95)), .5)
	for b in [[-1.6, 20.4, .5], [.1, 21.6, -.35], [4.4, 18.6, .3], [6.2, 17.2, -.2]]:
		var q := Vector2(b[0], b[1])
		var a := Vector2.from_angle(b[2])
		var o := a.orthogonal()
		var h: float = y.call(q.x, q.y)
		var foot := [q - a * .65 - o * .38, q + a * .65 - o * .38, q + a * .65 + o * .38, q - a * .65 + o * .38]
		var top := [q - a * .5 - o * .1, q + a * .5 - o * .1, q + a * .5 + o * .1, q - a * .5 + o * .1]
		var cc := Color("#cfccc2").darkened(.08 * WorldGenerator._hash(q.x, q.y, 196))
		for i in 4: g.quad(PLASTER, _aged(F, PLASTER, cc), _p(F, foot[i], h - .1), _p(F, foot[(i + 1) % 4], h - .1), _p(F, top[(i + 1) % 4], h + .62), _p(F, top[i], h + .62))
		_lid(F, PackedVector2Array(top), h + .62, cc)
		g.block(_w(F, q - a * .4), _w(F, q + a * .4), .35)
	var p: float = y.call(6.4, 21.5)
	_bx(F, WorldGenerator.WOOD, Color("#6a4a3c"), 5.7, 7.1, p - .05, p + .62, 21.0, 22.0)
	_bx(F, SOLID, Color("#40352a"), 5.76, 7.04, p + .6, p + .64, 21.06, 21.94)
	g.block(_w(F, Vector2(6.1, 21.5)), _w(F, Vector2(6.7, 21.5)), .5)
	for x in [-3.4, 7.8]:
		var f: float = y.call(x, 21.0)
		_rings(F, Vector2(x, 21.0), [[.05, f - .1], [.04, f + 7.0], [.02, f + 7.1]], 8, Color("#dcdad2"), 1.0, SOLID)
		for s in [-.02, .02]: _panel(F, Vector2(x + .5, 21.0 + s), Vector2(0, signf(s)), -.45, .45, f + 5.6, f + 6.9, 0.0, SOLID, Color("#ec7420"))
		g.block(_w(F, Vector2(x, 21.0)), _w(F, Vector2(x, 21.0)), .1)
	return 3.9


# ---------- the owner's models by Munksjön ----------
func _load_parts(f: String) -> Dictionary:
	if _parts.has(f): return _parts[f]
	var res := {}
	var model: Node = load("res://assets/munksjon/%s.glb" % f).instantiate()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).split("_")
		for si in mi.mesh.get_surface_count():
			var A := mi.mesh.surface_get_arrays(si)
			var v := PackedVector3Array()
			var uv := PackedVector2Array()
			for k: int in A[Mesh.ARRAY_INDEX]:
				v.append(mi.transform * A[Mesh.ARRAY_VERTEX][k])
				if BAYS.has(n[1]): uv.append(A[Mesh.ARRAY_TEX_UV][k])
			res.get_or_add(n[0], []).append([n[1], v, uv])
	model.free()
	_parts[f] = res
	return res


func _model(F: Dictionary, poly: PackedVector2Array) -> float:
	var P := _load_parts(F.s.file)
	var own: Array = P[F.s.name]
	var box := AABB(own[0][1][0], Vector3.ZERO)
	for m: Array in own: if m[0] == "ballast": for q: Vector3 in m[1]: box = box.expand(q)  # the foot: on the outline itself
	var r := Rect2(poly[0], Vector2.ZERO)
	for q in poly: r = r.expand(q)
	var mid := box.get_center()
	F.move = r.get_center() - Vector2(mid.x, mid.z)
	var top := 0.0
	for m: Array in own:
		if BAYS.has(m[0]): _bay_walls(F, m[1], m[2], BAYS[m[0]])
		else: _painted(F, m[0], m[1])
		for q: Vector3 in m[1]: top = maxf(top, q.y)
	for i in poly.size(): g.quad(SOLID, Color(PAINTS.ballast), _p(F, poly[i], F.low), _p(F, poly[(i + 1) % poly.size()], F.low), _p(F, poly[(i + 1) % poly.size()], .02), _p(F, poly[i], .02))
	# what stands outside (tables, seats, the link between two houses) goes with the nearest house
	for what: String in ["OutdoorDining", "JusticePlaza"]:
		for m: Array in P.get(what, []):
			if not PAINTS.has(m[0]) or what == "JusticePlaza" and m[0] in ["iron", "grass"]: continue  # its trees: the map has them
			var mine := PackedVector3Array()
			for k in range(0, m[1].size(), 3):
				var c: Vector3 = (m[1][k] + m[1][k + 1] + m[1][k + 2]) / 3
				if _nearest(Vector2(c.x, c.z) + MODEL_O, F.s.file) == F.s.way: for j in 3: mine.append(m[1][k + j])
			_painted(F, m[0], mine, true)
	if F.s.way == 840259047: return top  # the car park
	var at_ := g._front(poly, {}, false)
	if at_ < 0: return top
	var q := (poly[at_] + poly[(at_ + 1) % poly.size()]) / 2
	var n: Vector2 = g._out(poly, at_)
	_panel(F, q, n, -1.7, 1.7, 0, 2.75, .24, SOLID, Color("#2f3537"))
	for x: float in [-1.6, .04]: _panel(F, q, n, x, x + 1.56, .1, 2.6, .27, 1, _lit(F, q, n, x, 1.0))
	_bx(F.merged({o = q, u = n.orthogonal(), v = n}, true), SOLID, Color("#4a4e50"), -2.2, 2.2, 2.85, 3.0, 0.0, 1.6)
	return top


var _feet := {}  # way -> its outline in the models' own measures
func _nearest(c: Vector2, f: String) -> int:
	if _feet.is_empty():
		for file: String in MODELS: for way: int in MODELS[file]:
			for i: int in at: if at[i].get("way", 0) == way: _feet[way] = at[i].get("outline", PackedVector2Array())
	var best := 0
	var bd := INF
	for way: int in MODELS[f]:
		var d := _away(c, _feet[way])
		if d < bd: bd = d; best = way
	return best


func _painted(F: Dictionary, what: String, v: PackedVector3Array, outside := false) -> void:
	if not PAINTS.has(what) or v.is_empty(): return
	var at_ := PackedVector3Array()
	var hit := {}
	var move: Vector2 = F.move
	for q in v:
		var w := Vector2(q.x, q.z) + move
		at_.append(Vector3(w.x, q.y + (g.height(w.x, w.y) if outside and q.y < 9.0 and g.terrain else F.by), w.y))
		if outside and q.y > .3 and q.y < 1.2: hit[Vector2i(w.round())] = true
	for c: Vector2i in hit: if not g._on_way(Vector2(c), Vector2(c), .45): g.block(Vector2(c), Vector2(c), .45)
	if PAINTS[what] != "": g._lay(SOLID, Color(PAINTS[what]), at_); return
	for k in range(0, at_.size(), 6):  # a pane is two triangles
		g._lay(1, Color(Color("#46545e"), WorldGenerator._hash(at_[k].x, at_[k].z + at_[k].y, 183)), at_.slice(k, k + 6))


# A wall the model has as one picture over so many bays and storeys: the wall, and its windows
func _bay_walls(F: Dictionary, v: PackedVector3Array, uv: PackedVector2Array, B: Array) -> void:
	var move: Vector2 = F.move
	for k in range(0, v.size(), 3):
		var foot := minf(v[k].y, minf(v[k + 1].y, v[k + 2].y))
		var low := [0, 1, 2].filter(func(j: int) -> bool: return v[k + j].y < foot + .01)
		if low.size() != 2: continue  # the other half of the same wall
		var up: int = [0, 1, 2].filter(func(j: int) -> bool: return not low.has(j))[0]
		if uv[k + low[0]].x > uv[k + low[1]].x: low.reverse()
		var a := Vector2(v[k + low[0]].x, v[k + low[0]].z) + move
		var b := Vector2(v[k + low[1]].x, v[k + low[1]].z) + move
		var bays := maxi(1, roundi(uv[k + low[1]].x - uv[k + low[0]].x))
		var floors := maxi(1, roundi(absf(uv[k + up].y - uv[k + low[0]].y)))
		var y1 := v[k + up].y
		var n := (b - a).normalized().orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) / 2 + n * .3, g.out.solids[-1]): n = -n
		var q := (a + b) / 2
		var t := n.orthogonal()
		var hl := a.distance_to(b) / 2
		_panel(F, q, n, -hl, hl, foot, y1, 0.0, B[0], Color(B[1]))
		var bw := hl * 2 / bays
		var fh := (y1 - foot) / floors
		for j in floors:
			var s0: float = foot + (j + B[4]) * fh
			var s1: float = foot + (j + B[5]) * fh
			var whole: bool = B[3] - B[2] > .95  # a band of windows
			if whole: _panel(F, q, n, -hl + .05, hl - .05, s0, s1, .03, SOLID, Color(B[7]))
			for i in bays:
				var x0: float = -hl + (i + B[2]) * bw
				var x1: float = -hl + (i + B[3]) * bw
				if not whole: _panel(F, q, n, x0 - .07, x1 + .07, s0 - .07, s1 + .07, .03, SOLID, Color(B[7]))
				var lit := _lit(F, q + t * x0, n, x0, s0)
				for p in B[6] + 1: _panel(F, q, n, x0 + (x1 - x0) * p / (B[6] + 1) + .05, x0 + (x1 - x0) * (p + 1) / (B[6] + 1) - .05, s0 + .07, s1 - .07, .06, 1, lit)
