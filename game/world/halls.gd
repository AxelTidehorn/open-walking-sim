class_name Halls
# What an industrial building looks like (#120, Experiment). OSM and Lantmäteriet say that it is industry, never what it looks like. Traits: r6_commercial_19
# (brick ranges with a chimney), r7_fringe_1 (red cladding), r7_fringe_7 (brick, steel or timber, flat or gabled roof), single cases. Every share is our
# guess: brick and plaster are commonest near a church or station, sheet metal further out, and the buildings of one site mostly match.
const CORE := 400.0
const NEAR := {brick = .45, plaster = .7, wood = .8, sheet = 1.0}  # running shares within CORE of a church or station
const OUTER := {brick = .14, plaster = .28, wood = .42, sheet = 1.0}
const COLS := {
	brick = ["#8c5040", "#7a4436", "#8c5040", "#c8b070"],
	plaster = ["#d8d4c8", "#cfc3a4", "#a8a49a"],
	wood = ["#8a3a30", "#8a3a30", "#6a4a34"],
	sheet = ["#c9ccca", "#8d9498", "#78a6dc", "#4a4f55", "#8a3a30", "#5f7360", "#d0c3a0"]}
const CLS := {brick = "brick", plaster = "plaster", wood = "wood", sheet = "wood"}  # the board pattern reads as the metal's ribs
const STEEP := {brick = .5, plaster = .3, wood = .6, sheet = .2}
const KNOWN := {"moheda": [Vector2(125, -90), "sheet", 2]}  # Svensk Målningsteknik on Storgatan, light blue (photo, May 2026)
const GLASS := Color("#2c3846")
const FENCED := .3  # of the one-firm areas, and of the big halls outside those; nothing in our data says which

var g: WorldGenerator
var place := ""
var cores: Array[Vector2] = []
var stations: Array[Vector2] = []  # filling stations
var centres: Array[Vector2] = []  # of the industrial buildings
var at := {}  # solid -> {kind, col, cls, gable, low, fence}


func _init(gen: WorldGenerator, D: Dictionary) -> void:
	g = gen
	place = String(D.get("area", {}).get("name", "")).to_lower()
	for e in D.b: if e[0] == "industrial": centres.append(g._centre(WorldGenerator.pts(e[1])))
	for e in D.b: if e[0] in ["church", "train_station"]: cores.append(g._centre(WorldGenerator.pts(e[1])))
	for q in D.get("poi", []): if q[0] == "station": cores.append(Vector2(q[2], q[3]))
	for q in D.get("poi", []): if q[0] == "fuel": stations.append(Vector2(q[2], q[3]))


func add(i: int, poly: PackedVector2Array, use: String) -> Dictionary:
	var c := g._centre(poly)
	var A := WorldGenerator.area(poly)
	var site := (c / 120.0).floor() * 120.0
	var inside := false  # a fenced area
	for ia in g.industrial: if WorldGenerator.in_poly(c, ia[0]): site = ia[0][0]; inside = area_fenced(ia[0])
	var own := WorldGenerator._hash(c.x, c.y, 160) < .3  # built at another time than its neighbours
	var s := c if own else site
	var core := cores.any(func(q: Vector2) -> bool: return q.distance_to(c) < CORE)
	var kind := ""
	var k := WorldGenerator._hash(s.x, s.y, 161)
	for n in ["brick", "plaster", "wood", "sheet"]: if kind == "" and k < (NEAR if core else OUTER)[n]: kind = n
	if kind == "wood" and A > 1200.0: kind = "sheet"
	var col := int(WorldGenerator._hash(s.x, s.y, 162) * COLS[kind].size())
	if KNOWN.has(place) and (KNOWN[place][0].distance_to(c) < 30.0 or WorldGenerator.in_poly(KNOWN[place][0], poly)): kind = KNOWN[place][1]; col = KNOWN[place][2]
	# a filling station's own house: one flat storey of light plaster, shop and workshop, never the two-storey hall the lot may give (guess; the owner, 2026-12-28)
	var pumps := A < 1000.0 and stations.any(func(q: Vector2) -> bool: return range(poly.size()).any(func(j: int) -> bool: return WorldGenerator.seg_dist(q, poly[j], poly[(j + 1) % poly.size()]) < 25.0))
	if pumps: kind = "plaster"; col = int(WorldGenerator._hash(c.x, c.y, 162) * 2)
	var ob := g._obb(poly)
	at[i] = {kind = kind, col = COLS[kind][col], cls = CLS[kind], core = core,
		gable = not pumps and minf(ob[2], ob[3]) < 13.0 and (kind == "wood" or WorldGenerator._hash(s.x, s.y, 163) < .5),
		low = pumps or not use in ["", "industry"],  # Lantmäteriet calls it a store, an office or the like: it only stands on industrial land
		fence = not inside and A >= 800.0 and use in ["", "industry"] and WorldGenerator._hash(c.x, c.y, 164) < FENCED}
	return at[i]


# One firm's land, at most three halls, may have a fence round it all; an estate of many firms has none
func area_fenced(poly: PackedVector2Array) -> bool: return centres.filter(func(c: Vector2) -> bool: return WorldGenerator.in_poly(c, poly)).size() <= 3 and WorldGenerator._hash(poly[0].x, poly[0].y, 165) < FENCED


# The windows of brick and plaster halls, clear of the doors: tall ones with glazing bars, or a long low band. And a chimney on some old brick works.
func windows() -> void:
	for f in g.facades:
		if not at.has(f.i): continue
		var kind: String = at[f.i].kind
		if not kind in ["brick", "plaster"]: continue
		var brick := kind == "brick"
		var hw := .85 if brick else 1.5
		var rows := 0
		for w in f.walls:
			rows = maxi(rows, 1 if w[5] < 5.0 else 2)
			var n := int(w[3] / (3.4 if brick else 4.2))
			for j in n:
				var s: float = (j + .5) * w[3] / n
				var q: Vector2 = w[0] + w[1] * s
				if g.near_building(q.x + w[2].x * .5, q.y + w[2].y * .5, 0.0): continue
				var door := 0.0  # how high a door reaches here
				for d in g.doors:
					if d[0] != f.i or absf((d[1] - w[0]).dot(w[2])) > .1: continue
					if absf((d[1] - w[0]).dot(w[1]) - s) < hw + d[4] + .7: door = 4.9 if d[5] == "loading" else 2.8
				if w[5] < 5.0:
					if door == 0.0: _window(w, s, hw, 1.0, w[5] - .5, brick)
				elif brick and door == 0.0: _window(w, s, hw, 1.2, w[5] - 1.0, brick)  # one tall opening past both floors
				elif not brick:
					for y in [1.2, 1.2 + WorldGenerator.FH]: if y > door: _window(w, s, hw, y, y + 1.1, brick)
		var poly: PackedVector2Array = g.out.solids[f.i]
		var c := g._centre(poly)
		if brick and at[f.i].core and f.area >= 600.0 and WorldGenerator._hash(c.x, c.y, 166) < .4 and WorldGenerator.in_poly(c, poly):
			var y: float = f.walls[0][4]
			for b in [[1.0, 0.0, 11.0], [.8, 11.0, 17.0], [.95, 17.0, 17.6]]:
				g._box(WorldGenerator.BRICK, Color("#7a4436"), Transform3D(Basis(), Vector3(c.x, y, c.y)), [-b[0], b[0], b[1], b[2], -b[0], b[0]])


func _window(w: Array, s: float, hw: float, y0: float, y1: float, bars: bool) -> void:
	var pane := func(a: float, b: float, lo: float, hi: float, out: float, col: Color) -> void:
		var p: Vector2 = w[0] + w[1] * a + w[2] * out
		var q: Vector2 = w[0] + w[1] * b + w[2] * out
		g.quad(WorldGenerator.SOLID, col, Vector3(p.x, w[4] + lo, p.y), Vector3(q.x, w[4] + lo, q.y), Vector3(q.x, w[4] + hi, q.y), Vector3(p.x, w[4] + hi, p.y))
	var frame := Color("#b4b8b0") if bars else Color("#dcd8cc")
	pane.call(s - hw - .08, s + hw + .08, y0 - .08, y1 + .08, .03, frame)
	pane.call(s - hw, s + hw, y0, y1, .05, GLASS)
	var across := 3 if bars else 2
	for i in range(1, across): pane.call(s - hw + 2 * hw * i / across - .04, s - hw + 2 * hw * i / across + .04, y0, y1, .07, frame)
	if not bars: return
	var up := maxi(2, roundi((y1 - y0) / .9))
	for i in range(1, up): pane.call(s - hw, s + hw, lerpf(y0, y1, float(i) / up) - .04, lerpf(y0, y1, float(i) / up) + .04, .07, frame)
