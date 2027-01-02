# Builds Moheda from OSM-derived data (data/moheda.json, local metres) into plain data: no nodes, no rendering.
# A port of experiment 04's generator. Same rules and the same random sequence (Park-Miller, seed 4242421, calls in the
# same order), so it should reproduce the scene of experiments 04 and 08; tests/test_generator.gd checks the counts.
# Output (build()):
#   meshes:    [{cls, verts: PackedVector3Array, cols: PackedColorArray}]   triangle lists, colour.a = per-window random for glass
#   lines:     [{cls, verts}]                                                line segments (power lines)
#   inst:      [{cls, verts, xforms: Array[Transform3D], cols: PackedColorArray}]  one mesh, many instances
#   lamps:     Array[Vector3]  lamp heads;  tails: Array[Vector3]  lit tail lamps
#   solids:    Array[PackedVector2Array] building footprints;  obstacles: [{x, z, r, hl, hw}] parked cars
#   walls:     [a: Vector2, b: Vector2, r] what else the walker cannot pass: fences, hedges, railings (lines), trees, posts, props (a == b)
#   spawn:     Vector3(x, z, yaw)
class_name WorldGenerator
extends RefCounted

const Birds := preload("res://world/birds.gd")
const StreetWear := preload("res://world/street_wear.gd")

# material classes (world.gdshader reads them as `cls`)
const WIN := 1
const ROAD := 2
const WATER := 3
const SOLID := 4
const COAT := 20  # skinned animals do not accumulate snow
const VEG := 5
const WOOD := 6
const BRICK := 7
const PLASTER := 8
const ROOF := 9
const GRASS := 10
const GRAVEL := 11
const LEAF := 12
const TAIL := 13
const INTERIOR := 18  # rooms behind the see-through windows: their own class so the shader dims daylight inside
const SHOPGLASS := 19  # shop windows: the shader draws a lit shop behind the pane (interior mapping); vertex alpha = the floor's height mod 8 m, / 8
const SNOWBANK := 16  # plough ridges: always built, the shader sinks them under the ground until there is snow (world.gdshader); vertex alpha = height above the ground
const CARGLASS := 15  # car windows: the shader draws a cabin behind them; the instance colour is the seat colour
const CARBODY := 23  # a car's paint: like SOLID, but the instance alpha is how dirty this car is (car_dirt), scaled by the season (g_dirt)
const SEATS := ["#3a3a3e", "#5a4a3a", "#2e3a52", "#6a6a66", "#4a2a2a"]
const BIRD := 21  # feather colours on the mesh, head pivot, tempo and swimming radius in instance data
const MESH := 14  # chain-link fence: the shader cuts the wire pattern out of a quad
const Churches := preload("res://world/churches.gd")
const Landmarks := preload("res://world/landmarks.gd")
const Crops := preload("res://world/crops.gd")
const SWARD := 24  # the standing crop round the walker (sward.gd)
const CROP := 22  # what grows on a field (_fields): the crop's side at a parcel's edge, its top raised by the crop's height on the day (world.gdshader); wrapped bales (instanced) shown only in their months
const STAKE := 25  # a snow stake: like SOLID, out from October to May (world.gdshader, g_stakes)
const YULE := 26  # Christmas lights (yule.gd): shown in winter (world.gdshader, g_yule)
const NEON := 27  # lit signs (signs.gd): lit day and night; the vertex alpha says how
const BED := 29  # summer flowers (gardens.gd): like SOLID, in the ground from June to September (world.gdshader, g_stakes)
const CABIN := 28  # inside the player's own car (cabin.gd): an INTERIOR that moves
const CLS := {"wood": WOOD, "brick": BRICK, "plaster": PLASTER}

const FH := 2.8  # floor height
const CURTAINS := ["#f2eee4", "#ece6d6", "#f4f2ee", "#e4dccb", "#dcdcd6", "#cdbfac", "#9eabb6", "#c0a6a2", "#a9b29c"]  # drawn curtains and blinds: glass with these colours behind it (world.gdshader)
const FAC := [["#8a3a30", "wood"], ["#8a3a30", "wood"], ["#b58a4c", "wood"], ["#d6d2c6", "wood"], ["#cbb882", "wood"], ["#7c8c98", "wood"], ["#8c5040", "brick"], ["#a8a49a", "plaster"]]
const RW := {storgata = 7.5, tertiary = 7.0, secondary = 8.0, residential = 5.5, unclassified = 5.0, living_street = 4.5, service = 3.5, footway = 2.0, cycleway = 2.5, path = 1.4, track = 3.0, bridleway = 1.6}
const PAINT := {sedan240 = ["#2a3a5c", "#c8b48a", "#8a2a24", "#e0ddd2", "#2e4a3a", "#6a7078", "#3a2e2a"],
	estate90 = ["#9aa0a4", "#2a2e36", "#1e2a40", "#5a1e22", "#3e4a3e", "#d8d4ca"],
	hatch00 = ["#a8adb0", "#20242a", "#2e4c78", "#9a2a24", "#c8c8c2"],
	coupe = ["#8a2a24", "#1e2a40", "#c8c8c2", "#2a2e36", "#e0ddd2", "#2e4a3a"],
	estate00 = ["#a4a8aa", "#22262c", "#24304a", "#4a1c22", "#5a5e58", "#c6bea8"],
	sedan90 = ["#2e4a3a", "#5a1e22", "#9aa0a4", "#1e2a40", "#d8d4ca"],
	suv00 = ["#a8adb0", "#1c1e22", "#4a4e52", "#26324a", "#bcb4a0"],
	svep90 = ["#34645c", "#5d1e34", "#374555"]}
# Storgatan in Moheda is wider (RW.storgata) from the junction with Prästkvarnsvägen down to Växjövägen
const MAIN_FROM := Vector2(79.5, -172.6)
const BAY_W := 2.5
const BAY_D := 5.0
const BAY_AISLE := 6.0
const BAY_TAKEN := .33  # of the bays _cars fills (55 %): about one bay in six is taken
const GOLDEN_SUN_AZ := 250.0  # the spawn faces the golden-hour sun, as in 04

var seed := 4242421
var water_col := Color("#3a3430")  # open water: peat-brown in Moheda; FjallGenerator makes it a muted blue-green
var water_shallow := Color("#4a4236")  # the shallows, out to ~6 m from the shore
var water_edge := Color("#6e6650")  # the line where the ground meets the water
var water_mirror := .72  # how much still water mirrors looking straight down (post.gdshader): dark peat-brown water nearly all
var canopy_posts := {}  # where the posts of the filling stations' roofs stand, on their own yard
var yards := []  # ground laid with stones, asphalt or gravel (YARDS) and the forecourts of filling stations, as polygons
var park_polys := []  # OSM parking areas as polygons (amenity=parking)
var drive_ways := []  # [class, polyline, width, its row in the data] of the roads cars can use (traffic.gd)
var leafy_at := PackedVector2Array()  # where the broadleaf trees stand: falling leaves follow them (leaves.gd)
var local_draws := false  # inst() starts the streams over for every plant (here)
var prng := RandomNumberGenerator.new()  # props and parking draw from this one, so adding them never moves the trees and cars the main stream placed
var graveyards := []  # grave_yard polygons for the town lanterns
var industrial := []  # [polygon, bounds] of landuse=industrial
var open_wins := []
var facades := []  # #70: the halls, shops and large untyped blocks, {i = solid, kind, area, walls = [[a, u, outward, length, floor y, wall height, ground-floor window centres, windows above]]}
var shop_fronts := {}  # solid -> [tall fascia, name of shop], for the sign over fronts[solid]
var facade_on := false  # _wall records its wall in facades[-1]
var doors := []  # [solid, sill middle on the wall, outward normal, depth kept clear, half width, kind]: _facade_doors, for the tests
var gates := {}  # solid -> the gate in a hall's yard fence (_plots)
var door_grid := {}  # Vector2i cell -> doors whose fronts reach it, so plants keep out of them (_door_front)
var street_wear := StreetWear.new()
var near_geo := {}  # Vector2i cell -> [verts, colours]: furniture and inner walls, in tiles that world_view stops drawing past NEAR_RANGE
var to_near := false
const NEAR_CELL := 24.0
const NEAR_RANGE := 70.0  # from the tile's centre: furniture shows within some 55 m, beyond that only the rooms' floors, ceilings and walls  # the current building's open ground-floor windows (world xz), so _rooms knows which rooms are seen
var region_plan := {}  # how plots are laid out here (Region.plan), {} where nothing is known
var solid_edit := []  # per solid: what has been changed by hand (edits.gd), {} for nothing
var fronts := {}  # solid -> [its door's sill, the way it faces]
var openings := {}  # solid -> [the way into its plot, half width]
var foot_grid := {}  # Vector2i cell -> the map's footprints there, for _front
var sketch := false  # only what stands on the plots, for the map editor (outline)
var solid_look := []  # per solid: what Region.looks made of the building, {} without
var yard := {}  # house -> [its plot, the nearest point on a road], for what stands in the garden (Places.outhouses)
var solid_kind := []  # per solid: "house" (gets a plot), "industrial" (a fenced yard) or ""
var perches := {}  # species -> positions on actual fence posts and street furniture
var pole_src := []  # [x, z, yaw] per power pole
var town_tree: Variant = null  # where the town's Christmas spruce stands in winter (YuleTown): nothing else is put there
var lamp_src := []  # [x, z, yaw] per street lamp, and the instance groups and head positions built from it (moved by _nudge_lamps once the hedges exist)
var lamp_groups := []
var lamp_heads := []
var hedge_grid := {}  # Vector2i cell -> hedge segments [a, b] there, for keeping lamps out of them
var poi := []  # OSM's named places, [kind, name, x, z]: _archetype reads them before the buildings are drawn
var gardens := []  # parks mapped tree by tree (gardens.gd)
var fountains: Array[Vector3] = []  # where a fountain stands
var plot_bushes := []  # bushes inside front fences (_plots), planted with the others in _vegetation
var geo := {}  # cls -> [PackedVector3Array, PackedColorArray]
var out := {meshes = [], lines = [], inst = [], lamps = [], tails = [], windows = [], shop_windows = [], posts = [], glows = [], signs = [], pumps = [], solids = [], obstacles = [], walls = [], spawn = Vector3.ZERO, ducks = [], stops = [], bus_lines = [], bus_network = "", solid_h = {}, chimneys = []}  # solid_h: solid index -> [lowest ground, wall top] (_wall), for world_view.gd's sky-light map
var solid_grid := {}  # Vector2i cell -> Array of solid indices, for fast proximity tests
var seg_grid := {}  # Vector2i cell -> Array of [a, b, cls, way index, sidewalk width]
var decks := []  # [line, half width, deck] per bridge, for walk_height()
var cover := {}  # NMD land cover on a 10 m grid (data "cover"): x0, step, n, c (class codes); empty where the data has none
const TREES_PER_CELL := .5  # forest trees per 10 m land cover cell (OSM forests had one per 40 m²; leafy crowns are 560 triangles)
# NMD forest classes -> the conifer share of their trees (pine or spruce by PINE_OF)
const CONIFER := {111: .9, 112: .95, 113: .9, 114: .6, 115: .1, 116: .05, 117: .1, 121: .9, 122: .95, 123: .9, 124: .6, 125: .1, 126: .05, 127: .1}
var tunnel_heads := []  # ceiling lamps in the underpasses
var terrain: Terrain
const CELL := 24.0
const LAMP_H := 5.95  # lamp head above its ground; the shaders find the ground under a lamp from this (L.y - LAMP_H)
const TAIL_H := .72
const WALK := 1.8  # sidewalk width
const OPEN_ROAD := 70  # km/h: from here up it is a country road, houses or not: no kerb, and lamps only where _lit says
const SIDEWALK := {"storgata": true, "tertiary": true, "secondary": true}  # OSM has no sidewalk tags here: through roads get them where there are houses
const PARK_W := 2.2  # roadside bays, between the carriageway and the rest (by hand: world/edits.gd)
const PARK_L := 6.0
const TREE_W := 2.0  # the strip of grass with a row of trees
const KERB_H := .16  # sidewalk top above the ground
const KERB_LOW := .06  # a lowered kerb: 2 cm above the carriageway (.04)
const RAMP := 1.2  # metres from a lowered kerb up to full height
const BEND_CUT := 12.0  # metres from the map's point a road's turn begins at most (_round_bends): the road moves up to a third of it inwards
const CORNER_R := {service = 2.0, living_street = 3.0, residential = 4.0, unclassified = 4.0, tertiary = 6.0, secondary = 7.0, storgata = 6.0}  # kerb radius at a junction corner; the smaller arm's wins
const CROSS := {"service": true, "footway": true, "path": true, "cycleway": true, "track": true, "bridleway": true}  # ways a sidewalk runs on across, its kerb lowered
const WALK_A := .36  # a sidewalk is its street's asphalt, at a place across it with no wheel tracks (_wear)
const KERB := Color("#7e7c75")  # granite
const KERB_W := .15
const RAIL_PAINT := Color("#5c636a")
const WALK_MIN := 1.2  # a narrower strip of sidewalk is left out
var PAVED := RegEx.create_from_string("storgata|tertiary|secondary|residential|unclassified|living_street|service|cycleway")
var roads := []  # D.r, to look a way up from seg_grid
var stops := {}  # way index -> [[node, direction away from it, toward the corner, distance, wrapped]]: its sidewalk on that corner's side stops short of the node (_junctions)
var fillets := []  # the junction in hand's rounded corners: [polygon, arm, how far along it, the other arm, how far] (_corner to _junction)
var cuts := {}  # way index -> [[vertex, step, reach, node]]: from that vertex on (step 1) or back (-1), so many metres of a junction's own surface instead of its carriageway
var street_area := []  # polygons of the junction corners: fillets of carriageway and the sidewalks round them
var squares := []  # those of them that are paved squares: a sign may stand there, nothing grows
var corner_grid := {}  # Vector2i cell -> the street_area polygons there
const TURN_R := {residential = 6.5, living_street = 5.5, unclassified = 6.0}  # turning circle radius at a dead end, where houses allow
var zebras := 0
var zebra_at := []  # [middle, along the side street, across it, way index]: where _traffic_signs puts the crossing signs
var junction_arms := []  # [node, arms] where two or more level car ways meet (_junctions); an arm is [angle, direction, way, first length, index, step]
var pedestrian_edges := []  # [centre, centre, surface offsets, marked crossing]
var turning_circles := 0
var moved_houses := 0  # stepped back off a carriageway (_off_road)
const SIGHT := 10.0  # a sight triangle at each street corner: this far along both streets from where their edges meet
var sight := []  # the triangles, kept clear of hedges, fences, bushes and spruce (anything over ~80 cm that hides traffic)
var sight_grid := {}
var walk_later := []  # [way index, line, width, class, colour]: roads whose sidewalks _walks() builds once the driveways exist
var cars := {}  # car type -> parked cars [x, z, yaw, paint, lit, its obstacle if it waits for a driveway] (_cars)
var car_grid := {}  # 8 m cell -> [centre, length axis] of the parked cars standing where they stay (_cars, _to_drives): nothing grows or is fenced there
var drive_grid := {}  # Vector2i cell -> [a, b, half width] of the plots' driveways (_plots), and with a fourth entry a filling station's ways in, where nobody parks
var drive_list := []  # each driveway once: [road end, inner end, gravel]
const CARS := {"storgata": true, "tertiary": true, "secondary": true, "residential": true, "unclassified": true, "living_street": true, "service": true}


# Starts both streams over from a place in the world, so what is drawn next depends on that spot only: taking away one house by hand
# (edits.gd) then moves nothing further off. Called wherever a loop comes to its next house, stretch of road, tree or prop.
# k: which loop, as several come to the same spot. The fjäll's generator never calls it (inst: local_draws), its draws are one sequence.
func here(x: float, z: float, k: int) -> void:
	seed = 1 + Pick.u32(0x5bd1e995, roundi(x * 10), roundi(z * 10), k) % 2147483645
	prng.seed = seed


func rnd() -> float:
	seed = (seed * 16807) % 2147483647
	return float(seed) / 2147483647.0


func pick(a: Array) -> Variant: return a[int(rnd() * a.size())]


func vary(h: String, k := .08) -> Color: return _offset_l(Color(h), (rnd() - .5) * k)


static func _offset_l(c: Color, dl: float, dh := 0.0) -> Color:  # three's Color.offsetHSL (hue, lightness)
	var mx := maxf(c.r, maxf(c.g, c.b))
	var mn := minf(c.r, minf(c.g, c.b))
	var l := (mx + mn) / 2
	var h := 0.0
	var s := 0.0
	if mx != mn:
		var d := mx - mn
		s = d / (2 - mx - mn) if l > .5 else d / (mx + mn)
		if mx == c.r: h = (c.g - c.b) / d + (6.0 if c.g < c.b else 0.0)
		elif mx == c.g: h = (c.b - c.r) / d + 2
		else: h = (c.r - c.g) / d + 4
		h /= 6
	h = fposmod(h + dh, 1.0)
	l = clampf(l + dl, 0, 1)
	if s == 0: return Color(l, l, l)
	var q := l * (1 + s) if l < .5 else l + s - l * s
	var p := 2 * l - q
	return Color(_hue(p, q, h + 1.0 / 3), _hue(p, q, h), _hue(p, q, h - 1.0 / 3))


static func _hue(p: float, q: float, t: float) -> float:
	t = fposmod(t, 1.0)
	if t < 1.0 / 6: return p + (q - p) * 6 * t
	if t < .5: return q
	if t < 2.0 / 3: return p + (q - p) * (2.0 / 3 - t) * 6
	return p


func tri(cls: int, col: Color, vs: Array) -> void:
	if to_near and cls == INTERIOR:
		var c := Vector2i(floori(vs[0].x / NEAR_CELL), floori(vs[0].z / NEAR_CELL))
		if not near_geo.has(c): near_geo[c] = [PackedVector3Array(), PackedColorArray()]
		for v in vs:
			near_geo[c][0].append(v)
			near_geo[c][1].append(col)
		return
	_lay(cls, col, PackedVector3Array(vs))


func quad(cls: int, col: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if to_near and cls == INTERIOR: tri(cls, col, [a, b, c, a, c, d])
	else: _lay(cls, col, PackedVector3Array([a, b, c, a, c, d]))


func _lay(cls: int, col: Color, v: PackedVector3Array) -> void:  # triangles of one colour, all at once
	if not geo.has(cls): geo[cls] = [PackedVector3Array(), PackedColorArray()]
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(col)
	geo[cls][0].append_array(v)
	geo[cls][1].append_array(c)


static func area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size(): s += p[i].x * p[(i + 1) % p.size()].y - p[(i + 1) % p.size()].x * p[i].y
	return absf(s) / 2


static func seg_dist(q: Vector2, a: Vector2, b: Vector2) -> float: return q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b))


# Geometry2D.is_point_in_polygon casts one ray to a fixed far point and counts a crossing within its tolerance of a vertex twice:
# about one point in 3000 of a 5 m grid came out wrong (Moheda: 25 m² water squares on a road and in the town, 2026-12-19).
# A point 1 mm off sends the ray elsewhere; where the two disagree a third decides
static func in_poly(q: Vector2, poly: PackedVector2Array) -> bool:
	var a := Geometry2D.is_point_in_polygon(q, poly)
	if a == Geometry2D.is_point_in_polygon(q + Vector2(.0011, .0007), poly): return a
	return Geometry2D.is_point_in_polygon(q + Vector2(-.0007, .0013), poly)


static func pts(raw: Array) -> PackedVector2Array:
	var p := PackedVector2Array()
	for q in raw: p.append(Vector2(q[0], q[1]))
	return p


func _cells(r: Rect2) -> Array:
	var o := []
	for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
		for y in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1): o.append(Vector2i(x, y))
	return o


func near_building(x: float, z: float, d: float) -> bool:
	var q := Vector2(x, z)
	for i in solid_grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		var p: PackedVector2Array = out.solids[i]
		if in_poly(q, p): return true
		for j in p.size():
			if seg_dist(q, p[j], p[(j + 1) % p.size()]) < d: return true
	return false


# a lamp that ended up inside a hedge or a garden bush steps up to 1.2 m towards the road, but not out onto the street (pole, arm, lantern and head follow)
func _nudge_lamps() -> void:
	var bush_at := {}
	for b in plot_bushes:
		var bc := Vector2i(floori(b[0] / CELL), floori(b[1] / CELL))
		if not bush_at.has(bc): bush_at[bc] = []
		bush_at[bc].append(b)
	var blocked := func(q: Vector2) -> bool:
		var g := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for h in hedge_grid.get(g + Vector2i(dx, dz), []):
					if seg_dist(q, h[0], h[1]) < .6: return true
				for b in bush_at.get(g + Vector2i(dx, dz), []):
					if Vector2(b[0], b[1]).distance_to(q) < b[2] * .9 + .1: return true
		return false
	for i in lamp_src.size():
		var l: Array = lamp_src[i]
		var q := Vector2(l[0], l[1])
		var toward_road := Vector2(sin(l[2]), cos(l[2]))
		for step in [0.0, .4, .8, 1.2]:
			var m: Vector2 = q + toward_road * step
			if step > 0.0 and in_street(m, .2): break  # never onto the sidewalk: then it stays in the hedge
			if blocked.call(m): continue
			if step > 0.0:
				for g in lamp_groups:
					var t: Transform3D = g.xforms[i]
					t.origin = Vector3(m.x, height(m.x, m.y), m.y)
					g.xforms[i] = t
				lamp_heads[i] = Vector3(m.x + sin(l[2]) * 1.35, LAMP_H + height(m.x, m.y), m.y + cos(l[2]) * 1.35)
			break


static func broad(e: Array) -> bool: return e.size() > 7 and e[3] == "bridge" and e[7] > 9 and e[0] in ["pedestrian", "footway"]  # one deck under several walks (tools/build_world.py broad_bridges), as wide as it is
static func _is_bridge(e: Array) -> bool: return e.size() > 3 and e[3] == "bridge"


func _wet(x: float, z: float) -> bool:  # in the water or on its bank
	var w := terrain.near_water(Vector2(x, z))
	return w.size() > 0 and w[0] < 1.5


func on_gravel(q: Vector2) -> bool:  # on the carriageway of a car road that is not paved (and not on a paved one that crosses it)
	var gravel := false
	for s in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
		if not CARS.has(s[2]) or seg_dist(q, s[0], s[1]) > seg_w(s) / 2: continue
		if _paved(roads[s[3]]): return false
		gravel = true
	return gravel


func ground_kind(x: float, z: float) -> String:  # what the feet meet, for the sound of the steps
	var q := Vector2(x, z)  # the whole carriageway and the sidewalk (s[4]) sound alike
	for s in seg_grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		if seg_dist(q, s[0], s[1]) < maxf(1.5, seg_w(s) / 2) + s[4]: return "road"
	return "road" if in_city(q) or yards.any(func(p: PackedVector2Array) -> bool: return in_poly(q, p)) else "grass"


# on a carriageway, a sidewalk (where its road may have one), a path or a junction corner, or within m of the ways' edges:
# where nothing may stand that does not belong to the street
func in_street(q: Vector2, m: float, drives := true, walks := true, paved := true) -> bool:  # drives: plot driveways count; walks: and the room for sidewalks, built or not; paved: and squares
	var g := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
	for s in seg_grid.get(g, []):
		if seg_dist(q, s[0], s[1]) < seg_w(s) / 2 + (s[4] if walks or s[3] >= roads.size() or not hand(roads[s[3]]).is_empty() else 0.0) + m: return true
	for poly in corner_grid.get(g, []):
		if in_poly(q, poly) and (paved or not squares.has(poly)): return true
	return drives and _on_drive(q, m)


# the distance from a way's centre line to where street furniture stands: behind the sidewalk, if the road has one, plus x
static func _verge(e: Array, x: float) -> float: return width(e) / 2 + reach(e) + x


static func hand(e: Array) -> Dictionary: return e[10] if e.size() > 10 else {}  # what the map editor says of a road (world/edits.gd): {walk, walk_surface, trees, parking, islands}


# what lies beside the carriageway, from its edge out: [parking bays, a strip for trees, the sidewalk], in metres. j 0: on the right along the way, 1: on the left
static func flank(e: Array, j: int) -> Array:
	var h := hand(e)
	if h.is_empty(): return [0.0, 0.0, WALK if SIDEWALK.has(e[0]) and _speed(e) < OPEN_ROAD else 0.0]
	if not CARS.has(e[0]): return [0.0, 0.0, 0.0]
	var on := func(f: String) -> bool: return h.get(f, "none") in ["both", ["right", "left"][j]]
	var level := _level(e)
	return [PARK_W if on.call("parking") and level and not h.has("islands") else 0.0, TREE_W if on.call("trees") and level else 0.0,
		WALK if (on.call("walk") if h.has("walk") else SIDEWALK.has(e[0])) else 0.0]


static func verge(e: Array) -> float: return .4 if hand(e).is_empty() else shoulder(e)  # the same out in the country, where the road has no sidewalk (built only by houses): a ditch begins there
static func shoulder(e: Array) -> float: return reach(e) + .2 if reach(e) > 0.0 else .4  # the level ground beside the carriageway (terrain.gd)


# how far beyond the carriageway a road keeps the ground for itself. shortcut: the wider side's for both, so a fence opposite a lone sidewalk
# stands as far back; give seg_grid one per side if that shows
static func reach(e: Array) -> float:
	var a := flank(e, 0)
	var b := flank(e, 1)
	return maxf(a[0] + a[1] + a[2], b[0] + b[1] + b[2])


func near_road(x: float, z: float, d: float) -> bool:
	var q := Vector2(x, z)
	for s in seg_grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		if seg_dist(q, s[0], s[1]) < d + s[4]: return true
	return false


static func _main_street(R: Array) -> Array:  # the wide stretch of Storgatan becomes a road class of its own
	var o := []
	for e in R:
		var k := -1
		if e.size() > 4 and e[4] == "Storgatan":
			for i in e[1].size(): if Vector2(e[1][i][0], e[1][i][1]).distance_to(MAIN_FROM) < .5: k = i
		if k < 0: o.append(e); continue
		if k > 0: o.append([e[0], e[1].slice(0, k + 1)] + e.slice(2))
		o.append(["storgata", e[1].slice(k)] + e.slice(2))
	return o


# The map has one point where a road turns, and drawn straight between the points it broke in an angle. Here each such corner of a car road becomes an
# arc, before anything is laid out by the road, also where one way ends and the next begins: each takes its half of the arc. Not where another way
# joins or near the tile's edge, where the neighbour has its own copy.
static func _round_bends(R: Array, half: float) -> Array:
	var used := {}
	var on := {}  # an end of a car road -> the next point along each that ends there
	var bends := func(e: Array) -> bool: return e[0] != "service" and CARS.has(e[0]) and _level(e)
	for e in R:
		var p := pts(e[1])
		for q in p: used[q] = used.get(q, 0) + 1
		if bends.call(e) and p.size() > 1:
			on.get_or_add(p[0], []).append(p[1])
			on.get_or_add(p[-1], []).append(p[-2])
	var joint := func(q: Vector2) -> bool: return used[q] == 2 and on.get(q, []).size() == 2
	var ends := {}
	for q in on: if not joint.call(q): ends[q] = true  # a dead end too: a car turns there
	return R.map(func(e: Array) -> Array:
		if not bends.call(e) or e[1].size() < 2: return e
		var p := pts(e[1])
		var o := []
		for i in p.size():
			var tied: bool = joint.call(p[i])
			var u := Vector2.ZERO
			var v := Vector2.ZERO
			var legs := []
			if i > 0: legs.append(p[i - 1])
			elif tied: legs.append(on[p[i]][int(on[p[i]][0] == p[1])])
			if i < p.size() - 1: legs.append(p[i + 1])
			elif tied: legs.append(on[p[i]][int(on[p[i]][0] == p[-2])])
			var t := BEND_CUT if legs.size() == 2 and (used[p[i]] == 1 or tied) and maxf(absf(p[i].x), absf(p[i].y)) <= half - 60.0 else 0.0
			if t > 0.0:
				u = legs[0].direction_to(p[i])
				v = p[i].direction_to(legs[1])
				for q: Vector2 in legs:  # as gentle as there is room for: nearly half way to the next point
					var l := q.distance_to(p[i])
					t = minf(t, minf(.48 * l, maxf(l - 14.0, .25 * l)) if ends.has(q) or (used[q] > 1 and not joint.call(q)) else .48 * l)  # straight up to a junction: its crossings and signs need the room, as does a car turning at a dead end
			var turn := absf(u.angle_to(v))
			if turn < .05 or t < .5:
				o.append(e[1][i])
				continue
			var n := ceili(turn / .28) * 2  # even: the middle of the arc is a point, where two ways meet
			for k in range(n / 2 if i == 0 else 0, n / 2 + 1 if i == p.size() - 1 else n + 1):
				var f := float(k) / n
				var q := p[i] + (v - u) * t * .25 if k * 2 == n else (p[i] - u * t).lerp(p[i], f).lerp(p[i].lerp(p[i] + v * t, f), f)
				if i == p.size() - 1 and k * 2 == n:
					while o.size() > 1 and q.distance_to(Vector2(o[-1][0], o[-1][1])) < 1.0: o.pop_back()
				if o.is_empty() or q.distance_to(Vector2(o[-1][0], o[-1][1])) >= 1.0: o.append([q.x, q.y])  # no stumps between two bends: a car hopped over them
		return [e[0], o] + e.slice(2))


# a road's width: the national road database's where build data carries it (tools/road_widths.py, the eighth field), else its class's
static func width(e: Array) -> float:
	if e.size() == 4: return e[2]  # a drive_ways entry: [class, polyline, width, road]
	if broad(e): return e[7]
	if motorway(e): return clampf(float(e[7]), 9.0, 12.0) if e[7] > 0 else 11.0
	if e.size() > 7 and e[3] != "tunnel" and e[7] > 0: return clampf(float(e[7]), 2.5, 9.0)  # 9: a 10 m stretch left a face over its junction (Moheda); a tunnel's eighth field is its crossing (terrain.gd)
	if e[0] == "path" and e.size() > 3 and (e[2] == "paved" or e[3] == "bridge" and e[2] != "unpaved"): return RW.cycleway  # a path laid with asphalt is a foot and cycle way
	return minf(RW.get(e[0], 3.0), 6.0 if one_way(e) else INF)  # one lane, as a motorway's ramps


func seg_w(s: Array) -> float:  # the width of the road a seg_grid entry is a piece of
	return width(roads[s[3]]) if s[3] < roads.size() else float(RW.get(s[2], 3.0))


func _index_roads(R: Array) -> void:
	roads = R  # before the houses, which step back by each road's own width
	for wi in R.size():
		var e: Array = R[wi]
		var p := pts(e[1])
		var walk := reach(e)
		for i in p.size() - 1:
			for c in _cells(Rect2(p[i], Vector2.ZERO).expand(p[i + 1]).grow(5 + walk)):
				if not seg_grid.has(c): seg_grid[c] = []
				seg_grid[c].append([p[i], p[i + 1], e[0], wi, walk])


func _in_tunnel(s: Array) -> bool: return s[3] < roads.size() and roads[s[3]].size() > 3 and roads[s[3]][3] == "tunnel"  # a seg_grid entry of a way under ground or through a house: it takes nothing of the house above


# how far a footprint reaches into the nearest carriageway (plus a 30 cm verge): [depth, the way out], out towards the house's side
func _road_overlap(poly: PackedVector2Array) -> Array:
	var c := _centre(poly)
	var best := [0.0, Vector2.ZERO]
	for j in poly.size():
		var a := poly[j]
		var b := poly[(j + 1) % poly.size()]
		var k := maxi(1, ceili(a.distance_to(b) / .5))
		for i in k:
			var q := a.lerp(b, float(i) / k)
			for s in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
				if not CARS.has(s[2]) or s[2] == "service" or _in_tunnel(s): continue  # a service road runs right up to halls
				var on := Geometry2D.get_closest_point_to_segment(q, s[0], s[1])
				if on.distance_to(s[0]) < .01 or on.distance_to(s[1]) < .01: continue  # past the end: the next piece has it
				var n: Vector2 = (s[1] - s[0]).normalized().orthogonal()
				if n.dot(c - s[0]) < 0: n = -n
				var deep: float = seg_w(s) / 2 + .3 - n.dot(q - on)
				if deep > best[0] and deep < seg_w(s) + .3: best = [deep, n]
	return best


# OSM's footprints and our road widths disagree by up to a few metres: the whole house steps back off the carriageway.
# It stays where it was if that takes more than 3.5 m or puts it into a neighbour (_extents then narrows the road).
func _off_road(poly: PackedVector2Array, bi: int, raw: Array) -> PackedVector2Array:
	if poly.size() < 3: return poly
	var moved := poly
	var shift := Vector2.ZERO
	for i in 4:
		var o := _road_overlap(moved)
		if o[0] < .05: break
		shift += o[1] * o[0]
		moved = Transform2D(0.0, shift) * poly
	if shift == Vector2.ZERO or shift.length() > 3.5 or _road_overlap(moved)[0] > .3: return poly
	for j in raw.size():
		if j == bi or raw[j].size() < 3 or raw[j][0].distance_squared_to(poly[0]) > 14400.0: continue
		if not Geometry2D.intersect_polygons(moved, raw[j]).is_empty() and Geometry2D.intersect_polygons(poly, raw[j]).is_empty(): return poly
	moved_houses += 1
	return moved


# where a road's centre line runs into a footprint, one of them is mapped wrong and the road wins: the carriageway is cut
# out of the house, and a house left with under 40 % of itself goes. Grazing walls only narrow the road (see _extents)
func _clear_of_roads(poly: PackedVector2Array) -> PackedVector2Array:
	var r := Rect2(poly[0], Vector2.ZERO)
	for q in poly: r = r.expand(q)
	var a0 := area(poly)
	var seen := {}
	for c in _cells(r):
		for s in seg_grid.get(c, []):
			if not CARS.has(s[2]) or seen.has(s) or _in_tunnel(s): continue
			seen[s] = true
			if Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([s[0], s[1]]), poly).is_empty(): continue
			var u: Vector2 = (s[1] - s[0]).normalized()
			var nv := Vector2(-u.y, u.x) * (seg_w(s) / 2 + .3)
			var a: Vector2 = s[0] - u * .5
			var b: Vector2 = s[1] + u * .5
			var best := PackedVector2Array()
			for part in Geometry2D.clip_polygons(poly, PackedVector2Array([a + nv, b + nv, b - nv, a - nv])):
				if not Geometry2D.is_polygon_clockwise(part) and area(part) > area(best): best = part
			poly = best
			if poly.size() < 3: return poly
	return poly if area(poly) >= .4 * a0 else PackedVector2Array()


# free distance from c along dir to the nearest building wall (0 inside one), up to far
func _room(c: Vector2, dir: Vector2, far: float) -> float:
	var best := far
	var seen := {}
	for cell in [Vector2i(floori(c.x / CELL), floori(c.y / CELL)), Vector2i(floori((c.x + dir.x * far) / CELL), floori((c.y + dir.y * far) / CELL))]:
		for i in solid_grid.get(cell, []):
			if seen.has(i): continue
			seen[i] = true
			var p: PackedVector2Array = out.solids[i]
			if in_poly(c, p): return 0.0
			for j in p.size():
				var hit = Geometry2D.segment_intersects_segment(c, c + dir * far, p[j], p[(j + 1) % p.size()])
				if hit != null: best = minf(best, c.distance_to(hit))
	return best


func _built_up(c: Vector2) -> bool:  # houses within about 30 m
	var g := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			if not solid_grid.get(g + Vector2i(dx, dz), []).is_empty(): return true
	return false


func _in_other_road(m: Vector2, wi: int, through := false) -> bool:  # sidewalks stop at junctions; through: not at paths and driveways
	for s in seg_grid.get(Vector2i(floori(m.x / CELL), floori(m.y / CELL)), []):
		if through and CROSS.has(s[2]): continue
		if s[3] != wi and seg_dist(m, s[0], s[1]) < seg_w(s) / 2 + .5: return true
	return false


# the ground as built (see terrain.gd); whatever is placed with it meets the ground mesh exactly
func height(x: float, z: float) -> float: return terrain.height(x, z)


# what the feet stand on: the ground, or a bridge deck where one spans it. Where there is room to walk under the deck (a road over an
# underpass), `from`, the feet's height a moment ago, picks the level: from below, the ground. The default is the deck.
# shortcut: cars take the deck (traffic passes no `from`), wrong for a car road under a road, which no place has yet
const UNDER_ROOM := 2.0  # deck over ground by more than this: a passage under it
func walk_height(x: float, z: float, from := INF) -> float:
	var h := height(x, z)
	var q := Vector2(x, z)
	for pl in platforms: if pl[1].has_point(q) and in_poly(q, pl[0]): return maxf(h, platform_y(q))
	for b in decks:
		var p: PackedVector2Array = b[0]
		for i in p.size() - 1:
			if seg_dist(q, p[i], p[i + 1]) <= b[1]:
				var dk: float = b[2].call(q)
				return h if dk - h > UNDER_ROOM and from < dk - 1.0 else maxf(h, dk)
	return h


func add_dock(start: Vector2, end: Vector2, y: float) -> void:
	decks.append([PackedVector2Array([start, end]), .945, WorldGenerator.deck_y.bind({y = y}, terrain)])


func on_deck(q: Vector2, m := 0.0) -> bool:  # on a bridge deck, or within m of its railings
	for b in decks:
		var p: PackedVector2Array = b[0]
		for i in p.size() - 1: if seg_dist(q, p[i], p[i + 1]) <= b[1] + m: return true
	return false


# the walker stays r away from the line a-b (a point when a == b). shortcut: 2D only, so nothing can be stepped over or walked under,
# except a wall given its foot y (a bridge railing): it stops only feet within UNDER_ROOM below that
func block(a: Vector2, b: Vector2, r: float, y := -INF) -> void: out.walls.append([a, b, r] if y == -INF else [a, b, r, y])


# every way stays walkable: a wall that reaches within a body (.3 m) of a road or path centre line is dropped, so a bush,
# boulder or lamp that overhangs a way can be walked through
func _on_way(a: Vector2, b: Vector2, r: float) -> bool:  # would a wall a-b of radius r stand on a way (_clear_ways would take it off: draw nothing there)
	for c in _cells(Rect2(a, Vector2.ZERO).expand(b).grow(r + .3)):
		for sg in seg_grid.get(c, []):
			var pq := Geometry2D.get_closest_points_between_segments(a, b, sg[0], sg[1])
			if pq[0].distance_to(pq[1]) < r + .3: return true
	return false


var cleared := {}  # wall radius -> where _clear_ways took one off a way (tests: a fence drawn across a path is still drawn)
func _clear_ways() -> void:
	out.walls = out.walls.filter(func(w: Array) -> bool:
		var r := Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2] + .3)
		for c in _cells(r):
			for sg in seg_grid.get(c, []):
				var pq := Geometry2D.get_closest_points_between_segments(w[0], w[1], sg[0], sg[1])
				if w.size() > 3 and height(pq[1].x, pq[1].y) < w[3] - UNDER_ROOM: continue  # the way passes under it
				if pq[0].distance_to(pq[1]) < w[2] + .3:
					if not cleared.has(snappedf(w[2], .01)): cleared[snappedf(w[2], .01)] = []
					cleared[snappedf(w[2], .01)].append(w[0])
					return false
		return true)


var weeds := []  # [x, z, height]: along the roads (_vegetation) and what the mower leaves (_rough_grass)


# Longer grass where a mower does not reach: along fences, hedges and house walls by how well that house is kept (_shabby, as its roof and paint), and
# round posts, signs and trunks by who mows there, the same over a stretch of 90 m. By place, no draws from the random stream
func _rough_grass() -> void:
	var lots := {}  # cell -> parking areas there
	for pp in park_polys:
		var r := Rect2(pp[0], Vector2.ZERO)
		for q in pp: r = r.expand(q)
		for c in _cells(r): lots.get_or_add(c, []).append(pp)
	var put := func(q: Vector2, much: float) -> void:
		for pp in lots.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []): if in_poly(q, pp): return
		if in_street(q, .08) or _door_front(q, .1) or _wet(q.x, q.y) or on_deck(q, .3) or in_city(q) or yards.any(func(p: PackedVector2Array) -> bool: return in_poly(q, p)): return
		weeds.append([q.x, q.y, (.16 + .4 * much) * (.6 + .8 * _hash(q.x, q.y, 122))])
	var along := func(a: Vector2, b: Vector2, n: Vector2, off: float, much: float) -> void:  # tufts on the side n of a-b, thick in some places and gone in others
		var steps := ceili(a.distance_to(b) / .5)
		for k in steps:
			var q := a.lerp(b, (k + _hash(a.x + k, a.y, 120)) / steps)
			if _hash(roundf(q.x / 1.5), roundf(q.y / 1.5), 121) < .05 + much * .75: put.call(q + n * (off + .2 * _hash(q.x, q.y, 123)), much)
	var kept := {}
	for i in plots:
		var c := _centre(out.solids[i])
		kept[i] = _shabby(c.x, c.y)
		var poly: PackedVector2Array = out.solids[i]
		if kept[i] > .25: for k in poly.size(): along.call(poly[k], poly[(k + 1) % poly.size()], _out(poly, k), .12, kept[i] * .8)
	var fenced := {}
	for f in plot_fence:
		fenced[f[0]] = true
		if kept.get(f[2], 0.0) < .25: continue
		var n: Vector2 = (f[1] - f[0]).orthogonal().normalized()
		for sd in [-1.0, 1.0]: along.call(f[0], f[1], n * sd, f[3], kept[f[2]])
	for w in out.walls:
		if w.size() > 3 or w[2] > .35 or fenced.has(w[0]): continue  # a bridge's railing, a bush or a statue, a plot's fence
		var mid: Vector2 = (w[0] + w[1]) / 2
		var much := _shabby(roundf(mid.x / 90) + .5, roundf(mid.y / 90) - 7)
		if much < .15: continue
		if w[0] != w[1]:
			var n: Vector2 = (w[1] - w[0]).orthogonal().normalized()
			for sd in [-1.0, 1.0]: along.call(w[0], w[1], n * sd, w[2], much)
		elif _built_up(mid) or near_road(mid.x, mid.y, 5.0):  # not every trunk in the wood
			for k in 2 + int(much * 3): put.call(mid + Vector2.from_angle(k * 2.4 + _hash(mid.x, mid.y, 124) * 6) * (w[2] + .03 + .14 * _hash(mid.x + k, mid.y, 125)), much)
	weeds = weeds.filter(func(w: Array) -> bool: return not _door_front(Vector2(w[0], w[1]), .1) and not in_city(Vector2(w[0], w[1])))  # the roadside ones came before anything asked
	var tuft := PackedVector3Array()
	for k in 7:
		var a := k * 2.4
		var foot := Vector3(cos(a), 0, sin(a)) * (.05 + .05 * k)
		var side := Vector3(-sin(a * 1.7), 0, cos(a * 1.7)) * .055
		tuft.append_array([foot - side * .4, foot + side + Vector3(0, .1 + .05 * (k % 3), 0), foot * 1.9 + Vector3(0, .65 + .35 * absf(sin(k * 1.9)), 0)])
	inst(tuft, weeds, func(it: Array, _i: int) -> Transform3D:
		var rot := rnd() * 6
		return Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(maxf(it[2], .55), it[2], maxf(it[2], .55))), Vector3(it[0], 0, it[1])),
		func(_it) -> Color: return Color(vary(pick(["#66783c", "#7a8646", "#708040", "#8e8a52", "#a08c5c"]), .1), .8), LEAF).far = 160.0  # alpha .8, world.gdshader: grass, which withers and is laid down by snow


func cover_at(x: float, z: float) -> int:  # the NMD class at a point, 0 without data
	if cover.is_empty(): return 0
	var i := roundi((x - cover.x0) / cover.step)
	var j := roundi((z - cover.x0) / cover.step)
	return cover.c[j * cover.n + i] if i >= 0 and j >= 0 and i < cover.n and j < cover.n else 0


func _on(p: Vector2, dy: float) -> Vector3: return Vector3(p.x, height(p.x, p.y) + dy, p.y)


# a flat polygon laid on the ground, clipped to every ground triangle so it bends exactly where the ground does;
# yf, if given, sets its height instead (water surfaces)
func _drape(poly: PackedVector2Array, cls: int, col: Color, dy: float, yf := Callable(), dyf := Callable()) -> void:  # dyf: an extra offset per point
	var r := Rect2(poly[0], Vector2.ZERO)
	for q in poly: r = r.expand(q)
	var s := terrain.step
	var x0 := terrain.x0
	var lim := terrain.n - 2
	var own := yf.is_valid()
	var T := terrain
	var more := dyf.is_valid()
	var laid := PackedVector3Array()
	var i0 := floori((r.position.x - x0) / s)
	var i1 := floori((r.end.x - x0) / s)
	var j0 := floori((r.position.y - x0) / s)
	var j1 := floori((r.end.y - x0) / s)
	var known := {}  # corner -> where it lies
	var small := i1 - i0 < 2 and j1 - j0 < 2  # all its cells are on its outline or beside it
	var edge := {}  # the cells the outline passes (and their neighbours): only there is it cut; the cells inside are taken whole, the ones outside skipped
	for n in 0 if small else poly.size():
		var p0 := poly[n]
		var p1 := poly[(n + 1) % poly.size()]
		for m in ceili(p0.distance_to(p1) / (s * .5)) + 1:
			var q := p0.lerp(p1, float(m) / maxf(ceilf(p0.distance_to(p1) / (s * .5)), 1.0))
			var ci := floori((q.x - x0) / s)
			var cj := floori((q.y - x0) / s)
			for dj in 3: for di in 3: edge[Vector2i(ci + di - 1, cj + dj - 1)] = true
	for j in range(clampi(j0, 0, lim), clampi(j1, 0, lim) + 1):
		var inside := -1  # of the cell before, which holds until the outline is crossed; -1: ask
		for i in range(clampi(i0, 0, lim), clampi(i1, 0, lim) + 1):
			var c0 := Vector2(x0 + i * s, x0 + j * s)
			var parts: Array
			if small or edge.has(Vector2i(i, j)):
				var cell := PackedVector2Array([c0 - Vector2(.01, .01), c0 + Vector2(s + .01, -.01), c0 + Vector2(s + .01, s + .01), c0 + Vector2(-.01, s + .01)])
				parts = Geometry2D.intersect_polygons(poly, cell)
				inside = -1
			else:
				if inside < 0: inside = int(in_poly(c0 + Vector2(s, s) / 2, poly))
				if inside == 0: continue
				parts = [null]
			for part in parts:
				var pr := Rect2()
				if part != null:
					pr.position = part[0]
					for q in part: pr = pr.expand(q)
				for t in terrain.cell_tris(i, j, own, pr):  # a set height needn't follow the fine ground
					if part != null and (t[0].x > pr.end.x + .01 or t[1].x < pr.position.x - .01 or t[0].y > pr.end.y + .01 or t[2].y < pr.position.y - .01): continue  # beside it: nothing to cut
					for piece in ([t] if part == null else Geometry2D.intersect_polygons(part, t)):
						var ix := Geometry2D.triangulate_polygon(Transform2D(0, -piece[0]) * piece)  # near its own corner: a kilometre from the origin 32-bit floats made pieces under 0.06 m² flat, and they were dropped (thin lines of grass)
						if ix.is_empty(): continue
						var v := PackedVector3Array()  # each corner once
						for q in piece:  # the pieces round it share it
							var o: Variant = known.get(q)
							if o == null:
								o = Vector3(q.x, (yf.call(q) if own else T.height(q.x, q.y)) + dy + (dyf.call(q) if more else 0.0), q.y)
								known[q] = o
							v.append(o)
						for k in ix: laid.append(v[k])
	if laid.size(): _lay(cls, col, laid)


var bell_nodes := []  # D.towers
var panes := []  # every window: [the middle of its sill, outward, whether one sees in, floor, building], for what stands in it (Yule)
var eaves := []  # where gutters hang (Gutters)
var halls: Halls
var graves := []  # churches.gd graves, for the lanterns (town/places.gd)
var churches: RefCounted  # Churches: what each church looks like, and the churchyard walls
var landmarks: RefCounted  # Landmarks: the buildings drawn one by one
var timings := {}  # phase -> ms of the last build(), for the bench (tests/bench.sh) and tests/test_generator.gd
var _lap_t := 0


func _lap(phase: String) -> void:
	var t := Time.get_ticks_usec()
	if _lap_t: timings[phase] = (t - _lap_t) / 1000
	_lap_t = t


# OSM road classes Moheda has none of, drawn as the nearest class the rules know (Experiment, D-008): a through road is a secondary, a pedestrian street
# or steps a footway, a race track a track. Without it every rule that looks a class up (RW, plots, sidewalks) fails on a town with a primary road.
const CLASS_AS := {primary = "secondary", trunk = "secondary", motorway = "secondary", motorway_link = "secondary", trunk_link = "secondary", primary_link = "secondary", secondary_link = "tertiary", tertiary_link = "tertiary", pedestrian = "footway", steps = "footway", raceway = "track"}


# The buildings, plots, fences and ways in around a point, by the same rules as the town itself, for the map editor: a second or less.
# edits: as Edits.read gives them. solid_edit[i].id is the building's index in D.b, .new where a drawn one was drawn
static func outline(D: Dictionary, edits: Dictionary, at: Vector2, wet := false) -> WorldGenerator:
	var box := Rect2(at, Vector2.ZERO).grow(120)  # shortcut: what depends on more of the town than this (islands along a street that goes on, a tree in 175) can differ, a wider box if it bothers anyone
	var near := func(raw: Array) -> bool:
		var p := pts(raw)
		for k in p.size() - 1: if Rect2(p[k], Vector2.ZERO).expand(p[k + 1]).grow(.1).intersects(box.grow(20)): return true
		return false
	var C := D.duplicate()
	C.b = []
	var hither: Array = edits.houses.filter(func(e: Dictionary) -> bool: return e.has("to") and not e.has("new") and box.grow(-20).has_point(Vector2(e.to[0], e.to[1])))  # moved here, perhaps from far off
	var keys: Array = D.b.map(Edits.key) if hither.size() else []
	hither = hither.map(func(e: Dictionary) -> int: return Edits.find(keys, e))
	for i in D.b.size():
		if not box.has_point(Vector2(D.b[i][1][0][0], D.b[i][1][0][1])) and not i in hither: continue
		var b: Array = D.b[i].duplicate(true)
		while b.size() < 5: b.append("" if b.size() == 3 else 0.0 if b.size() < 4 else {id = i})
		C.b.append(b)
	C.r = D.r.filter(func(e: Array) -> bool: return near.call(e[1])).duplicate(true)
	C.areas = D.areas.filter(func(e: Array) -> bool: return near.call(e[1])).duplicate(true)
	C.poi = D.poi.filter(func(q: Array) -> bool: return box.has_point(Vector2(q[2], q[3])))
	for f in ["water", "river", "stream"]: C[f] = D[f].filter(near) if wet else []  # slow to shape, and only the trees follow them
	C.forest = []
	Edits.lay(C, edits.merged({houses = edits.houses.filter(func(e: Dictionary) -> bool: return box.grow(-20).has_point(Vector2(e.at[0], e.at[1])) or e.has("to") and box.grow(-20).has_point(Vector2(e.to[0], e.to[1])))}, true), true)
	var g := WorldGenerator.new()
	g.sketch = true
	g.within = box
	g.build(C)
	return g


func replant(list: Array) -> void:  # a sketch's trees anew, a few hundredths of a second instead of all of it
	tree_grid.clear()
	_place_trees({trees = list, forest = [], area = {lat = lat}})


func release_build_buffers() -> void:  # once WorldView has made its meshes and instances: the arrays they came from, about half a town's memory (#60)
	out.meshes.clear()
	out.lines.clear()
	out.inst.clear()
	geo.clear()
	near_geo.clear()
	lamp_groups.clear()
	panes.clear()
	eaves.clear()


func build(D: Dictionary) -> Dictionary:
	_lap("")
	D.main = {}  # where the primary roads start: the paper map draws them red (map.gd)
	for e in D.r:
		if e[0] in ["primary", "trunk", "motorway"]: D.main[WorldGenerator.pts(e[1])[0]] = true
		if e[0] == "motorway" and one_way(e): e[11] = 2
		e[0] = CLASS_AS.get(e[0], e[0])
	terrain = Terrain.new(D.height)
	D.r = _round_bends(D.r, float(D.height.get("half", INF)))
	cover = D.get("cover", {})
	_find_city(D)
	_parcels(D)
	if sketch: terrain.only = within.grow(40)
	terrain.even_town(D, in_city if not city.is_empty() else Callable())
	terrain.shape(D)
	_city_slopes()
	_lap("shape terrain")
	local_draws = true
	bell_nodes = D.towers
	D.r = _main_street(D.r)
	for e in D.r:
		if CARS.has(e[0]): drive_ways.append([e[0], pts(e[1]), width(e), e])
	for e in D.areas: if e[0] == "parking": park_polys.append(pts(e[1]).slice(0, -1))
	for e in D.areas: if YARDS.has(e[0]): yards.append(pts(e[1]).slice(0, -1))
	for e in D.areas: if e.size() == 2 and STONES.has(e[0]): squares.append(pts(e[1]).slice(0, -1))
	for e in D.areas: if e.size() > 2 or STONES.has(e[0]): street_area.append(pts(e[1]).slice(0, -1))  # a car park drawn by hand is street: nothing grows or stands on it
	_index_roads(D.r)
	for e in D.areas:
		if e[0] == "grave_yard": graveyards.append(pts(e[1]))
		if e[0] != "industrial": continue
		var poly := pts(e[1])
		var r := Rect2(poly[0], Vector2.ZERO)
		for q in poly: r = r.expand(q)
		industrial.append([poly, r])
	_lap("index ways")
	poi = D.poi
	limits = D.get("limits", [])
	gardens = D.get("gardens", [])
	bus_stops = D.get("stops", [])
	churches = Churches.new(self, D)
	landmarks = Landmarks.new(self, D)
	for i in landmarks.at: churches.at.erase(i)  # a church drawn there
	halls = Halls.new(self, D)
	_buildings(D)
	_lap("buildings")
	_roads(D)
	_lap("roads")
	here(0, 0, 2)
	if not sketch: _ground(D)
	_lap("ground")
	var lamps := _street_furniture(D.r)
	_landmarks(D)
	_cars(D.r, lamps[1])
	_lap("lamps, landmarks, cars")
	_fuel_canopies(D.platform)
	_plots()  # after the cars: its random draws would move them
	_to_drives(D)
	_drive_wear(D)
	_lap("plots")
	_walks()
	for wi in D.r.size(): if not hand(D.r[wi]).is_empty() and CARS.has(D.r[wi][0]) and _level(D.r[wi]): _street_sides(wi)
	_lap("walks")
	_nudge_lamps()
	for t in lamp_groups[0].get("xforms", []): block(Vector2(t.origin.x, t.origin.z), Vector2(t.origin.x, t.origin.z), .1)
	_industrial_fences()
	_rail_fences()
	_facade_doors(D)  # before the plants, which keep out of the doors' fronts
	if sketch:
		_place_trees(D)
		return out
	halls.windows()
	Gardens.draw(self)
	_vegetation(D)
	_lap("fences, vegetation")
	_stone_walls()
	churches.yards()
	graves = churches.graves
	Gutters.draw(self)
	_fields(D)
	_lap("walls, fields")
	_snowbanks(D)
	_props(D, lamps[0])  # last, and from prng: nothing the main random stream placed moves
	_traffic_signs(D)
	_road_posts()
	_culverts()
	_name_signs(D)
	_school_yards()
	_free_cars()
	_draw_cars()
	Yule.draw(self)
	_lap("snow, props, signs")
	_clear_ways()
	_rough_grass()
	_ducks()
	for species in perches:
		_bird_group(species, perches[species])
	perches.clear()
	_lap("clear ways, birds")
	for cls in geo:
		var m := {cls = cls, verts = geo[cls][0], cols = geo[cls][1]}
		out.meshes.append(m)
	_near_meshes()
	out.lamps = lamps[0] + tunnel_heads
	return out


# Perches use the supporting prop's ground sample. No draws from the town's random stream.
func _perch(items: Array, top: float, chance: float, species: Array) -> void:
	for it in items:
		var x: float = it[0]
		var z: float = it[1]
		if _hash(x, z, 401) >= chance: continue
		var kind: String = species[int(_hash(x, z, 402) * species.size())]
		if not perches.has(kind): perches[kind] = []
		perches[kind].append(Vector3(x, height(x, z) + top, z))


func _bird_group(species: String, points: Array) -> void:
	if points.is_empty(): return
	var model := Birds.new()
	model.build(species)
	var swims := species == "knolsvan"
	var place := func(p: Vector3, _i: int) -> Transform3D:
		var yaw := 0.0 if swims else TAU * _hash(p.x, p.z, 403)
		return Transform3D(Basis(Vector3.UP, yaw), p)
	var data := Color(model.neck.x, model.neck.y, model.tempo, 1.5 / 4.0 if swims else 0)
	var colour := func(_p: Vector3) -> Color: return data
	var group := inst(model.verts, points, place, colour, BIRD, false)
	group.vertex_colors = model.colors
	group.species = species
	group.far = 250.0 if swims else 85.0
	if not swims: group.tile = 32.0


# ---------- life on the water: ducks and swans ----------
func _near_bridge(p: Vector2, gap: float) -> bool:
	for span in terrain.bridge_spans:
		if Geometry2D.get_closest_point_to_segment(p, span[0], span[1]).distance_to(p) < gap: return true
	return false



# mallards in twos to fives on rivers and lakes, as plain surroundings (nothing counts them). Picked by place (_hash) and built last,
# so nothing else moves: [x, z, water level, loop radius, drake, group] each in out.ducks, for ducks.gd, which swims and flies them
func _ducks() -> void:
	var spots := []
	for L in terrain.water_lines:  # a spot every ~120 m along the wider waters
		if L[1] < 2.5: continue
		var p: PackedVector2Array = L[0]
		var run := 60.0
		for i in p.size() - 1:
			run += p[i].distance_to(p[i + 1])
			if run > 120.0:
				run = 0.0
				spots.append(p[i + 1])
	for wp in terrain.wpolys:  # and on a 60 m grid over lakes
		var r: Rect2 = wp[1]
		for x in range(ceili(r.position.x / 60), floori(r.end.x / 60) + 1):
			for z in range(ceili(r.position.y / 60), floori(r.end.y / 60) + 1): spots.append(Vector2(x * 60, z * 60))
	var ducks := []
	var swans := []
	for c in spots:
		var roll := _hash(c.x, c.y, 71)
		if roll > .3:  # swans take unused stretches with room for a 1.5 m loop and the long neck
			if roll < .49:
				var water := terrain.near_water(c)
				if not water.is_empty() and water[0] < -3.2 and not _near_bridge(c, 10.0):
					swans.append(Vector3(c.x, water[1], c.y))
			continue
		for k in 2 + int(_hash(c.x, c.y, 72) * 4):
			var at: Vector2 = c + Vector2(_hash(c.x, c.y, 73 + k) - .5, _hash(c.x, c.y, 83 + k) - .5) * 8.0
			var nw := terrain.near_water(at)
			if nw.is_empty() or nw[0] > -1.7 or _near_bridge(at, 8.0): continue
			ducks.append([at.x, at.y, nw[1], clampf(-nw[0] - 1.2, .5, 3.0), _hash(at.x, at.y, 74) < .5, spots.find(c)])
	out.ducks = ducks
	_bird_group("knolsvan", swans)  # swans stay instanced: the shader paddles them (world.gdshader, BIRD)


# ---------- buildings ----------
static func _vn(x: float, z: float, k: int) -> float:  # value noise on a 1-unit lattice
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	fx = fx * fx * (3 - 2 * fx)
	fz = fz * fz * (3 - 2 * fz)
	return lerpf(lerpf(_hash(ix, iz, k), _hash(ix + 1, iz, k), fx), lerpf(_hash(ix, iz + 1, k), _hash(ix + 1, iz + 1, k), fx), fz)


static func _hash(x: float, z: float, k: int) -> float: return fposmod(sin(x * 12.9898 + z * 78.233 + k * 37.719) * 43758.5453, 1.0)  # a repeatable 0..1 per place, so house variants do not touch the random stream


# how long since the house at x, z had its roof scrubbed and its fence painted, 0..1, the same for both: most are kept well, some let go. By place, so nothing else moves
static func _shabby(x: float, z: float) -> float:
	return pow(clampf((_hash(roundf(x), roundf(z), 33) - .4) / .6, 0.0, 1.0), 1.3)


# the same upkeep on a wall, but only the worse half shows: about three houses in four look sound. In its colour's alpha: .04 for each of five
# steps off 1 (standing boards, brick, plaster) or .5 (lying boards). The .02 that marks a façade (_wall) fits between; world.gdshader takes them apart
static func _weathered(col: Color, much: float) -> Color: return Color(col, col.a - .04 * roundf(maxf(much * 2.0 - 1.0, 0.0) * 5.0))


func _box(cls: int, col: Color, t: Transform3D, b: Array) -> void:  # b: x0, x1, y0, y1, z0, z1 in the transform's space
	tri(cls, col, Array(MeshKit.xf(MeshKit.box(b[0], b[1], b[2], b[3], b[4], b[5]), t)))


# Green interpolates the distance along the facade from the door. The aisle stays behind the entrance as one walks past.
func shop_glass(a: Vector3, b: Vector3, height_m: float, left: float, right: float, floor_y: float, kind: int) -> void:
	var up := Vector3.UP * height_m
	var retail := kind in [0, 2, 3, 5]  # general shop, pharmacy, grocery or florist. Blue ties the room and its light on the pavement to the same hours.
	if retail:
		var count := ceili((right - left) / 2.0)
		for i in count:
			var centre := a.lerp(b, (i + .5) / count) + up * .5
			out.shop_windows.append([centre, atan2(b.x - a.x, a.z - b.z)])
	var l := Color(kind / 16.0, .5 + left / 32.0, float(retail), fposmod(floor_y / 8.0, 1.0))
	var r := Color(l.r, .5 + right / 32.0, l.b, l.a)
	if not geo.has(SHOPGLASS): geo[SHOPGLASS] = [PackedVector3Array(), PackedColorArray()]
	geo[SHOPGLASS][0].append_array(PackedVector3Array([a, b, b + up, a, b + up, a + up]))
	geo[SHOPGLASS][1].append_array(PackedColorArray([l, r, r, l, r, l]))


# The frame stands proud of the glass. The door gets a clear aisle in the room drawn by world.gdshader.
func _shopfront(at: Vector2, n: Vector2, length: float, fc: Dictionary) -> void:
	var t := Transform3D(Basis(Vector3(n.y, 0, -n.x), Vector3.UP, Vector3(n.x, 0, n.y)), Vector3(at.x, fc.y, at.y))
	var food: bool = fc.gk == 3 and length >= 7.0
	var large: bool = food and fc.get("hall", false)
	var frame := Color("#343c41") if food else Color("#344d46") if fc.gk == 5 else Color("#433e39")
	var rail := Color("#c7c7b9")
	var span := minf(length / 2 - .35, 10.5 if large else 8.5)
	var door := 1.8 if food else .97
	var head := 2.64 if large else 2.28
	var panel := func(cls: int, col: Color, l: float, r: float, bottom: float, top: float, z: float) -> void:
		quad(cls, col, t * Vector3(l, bottom, z), t * Vector3(r, bottom, z), t * Vector3(r, top, z), t * Vector3(l, top, z))
	var sill := .32 if food else .53
	var count := maxi(1, roundi((span - door) / 4.8))
	for s: float in [-1.0, 1.0]:
		for i in count:
			var width := (span - door) / count
			var x := s * (door + (i + .5) * width)
			var half := width * .5 - (.19 if food else .13)
			if half < .38: continue
			var l := x - half
			var r := x + half
			shop_glass(t * Vector3(l, sill, .055), t * Vector3(r, sill, .055), head - sill, l, r, fc.y, fc.gk)
			for edge in [l, r]: _box(SOLID, frame, t, [edge - .05, edge + .05, sill - .09, head + .06, 0, .13])
			_box(SOLID, frame, t, [l - .06, r + .06, sill - .1, sill + .025, 0, .18])
			_box(SOLID, frame, t, [l, r, head - .045, head + .06, 0, .13])
			var panes := maxi(1, roundi(half * 2.0 / 1.85))
			for j in range(1, panes):
				var bar := l + (r - l) * j / panes
				_box(SOLID, frame, t, [bar - .035, bar + .035, sill, head, .05, .115])
			if not food: panel.call(SOLID, frame, l, r, head - .38, head - .32, .09)
	# Automatic sliding doors have fixed side lights, a sensor and two rows of safety markings.
	_box(SOLID, frame, t, [-door - .07, door + .07, 0, head + .06, 0, .08])
	shop_glass(t * Vector3(-door, .06, .09), t * Vector3(door, .06, .09), 2.08, -door, door, fc.y, fc.gk)
	var leaf := door / 2 if food else door
	for x in [-leaf, 0, leaf]: _box(SOLID, frame, t, [x - .035, x + .035, .04, 2.17, .08, .14])
	for s: float in [-1.0, 1.0]:
		if food:
			for y in [.91, 1.48]:
				for i in 7:
					var x := s * (.12 + i * .24)
					panel.call(SOLID, rail, x - .064, x + .064, y, y + .055, .105)
		else: _box(SOLID, rail, t, [s * .14 - .022, s * .14 + .022, .82, 1.37, .1, .2])
	_box(SOLID, frame, t, [-door - .09, door + .09, 2.14, 2.29, .08, .2])
	if food: _box(SOLID, Color("#1e2428"), t, [-.14, .14, 2.17, 2.25, .2, .28])
	if large:
		var band: Color = fc.band
		_box(SOLID, frame, t, [-span - .2, span + .2, 2.72, 4.0, 0, .18])
		for x in [-door - .1, door + .1]: _box(SOLID, band, t, [x - .11, x + .11, 0, 2.72, 0, .25])
		_box(SOLID, frame, t, [-door - .5, door + .5, 2.46, 2.67, .06, 1.5])
		_box(SOLID, band, t, [-door - .51, door + .51, 2.6, 2.73, 1.49, 1.53])
		for s: float in [-1.0, 1.0]:
			var x := s * (span + length / 2) * .5
			var w := (length / 2 - span) * .5 - .14
			if w > .4:
				panel.call(WOOD, Color("#95694a"), x - w, x + w, .54, 4.0, .04)
				for i in range(1, ceili(w * 2 / .32)):
					var bar := x - w + i * .32
					panel.call(SOLID, Color("#684937"), bar - .018, bar + .018, .54, 4.0, .065)
	var si: int = out.solids.size() - 1
	fronts[si] = [at, n]
	shop_fronts[si] = [large, fc.shop_name]
	var clear := Rect2(at, Vector2.ZERO).expand(at + n * 2.4).grow(door + .5)
	for cx in range(floori(clear.position.x / 8), floori(clear.end.x / 8) + 1):
		for cz in range(floori(clear.position.y / 8), floori(clear.end.y / 8) + 1): door_grid.get_or_add(Vector2i(cx, cz), []).append([si, at, n, 2.4, door, "shop"])


func _wall(a: Vector2, b: Vector2, floors: int, fc: Dictionary, win: bool, cx: float, cz: float, door := false, shop := false, one := false, bigdoors := false) -> void:
	var d := b - a
	var len := d.length()
	if len < .3: return
	var by: float = fc.y  # floor level
	var si: int = out.solids.size() - 1  # _wall draws the building last added
	var up: int = fc.get("floors", 1 if one else floors)  # storeys built; floors is how many make draws
	var knee: float = fc.get("knee", 0.0)
	out.solid_h[si] = [fc.low + .3, maxf(by + up * FH + knee, out.solid_h.get(si, [0.0, -INF])[1])]
	var nrm := Vector2(d.y, -d.x) / len
	if ((a + b) / 2 - Vector2(cx, cz)).dot(nrm) < 0: nrm = -nrm
	var u := d / len
	var at := func(s: float, o: float, y: float) -> Vector3: return Vector3(a.x + u.x * s + nrm.x * o, y + by, a.y + u.y * s + nrm.y * o)
	var panel := func(cls: int, col: Color, s: float, hw: float, y0: float, y1: float, o: float) -> void:
		quad(cls, col, at.call(s - hw, o, y0), at.call(s + hw, o, y0), at.call(s + hw, o, y1), at.call(s - hw, o, y1))
	var rect := func(cls: int, col: Color, s0: float, s1: float, y0: float, y1: float, o: float) -> void:
		if s1 - s0 > .001 and y1 - y0 > .001: quad(cls, col, at.call(s0, o, y0), at.call(s1, o, y0), at.call(s1, o, y1), at.call(s0, o, y1))
	quad(SOLID, fc.found, at.call(0, .02, fc.low - by), at.call(len, .02, fc.low - by), at.call(len, .02, fc.plinth), at.call(0, .02, fc.plinth))  # foundation, down to the lowest ground under the house
	# the windows first, drawing the random numbers in the same order as before; each becomes a hole through the wall into a room (INTERIOR)
	var holes := []  # [floor, s, y0, y1, lit]
	var n := maxi(1, roundi(len / 3))
	var door_bay := n / 2 if door else -1
	var villa: int = fc.get("villa", HouseRoof.GABLE)
	if win:
		for f in maxi(floors, up):
			for i in n:
				if f == 0 and i == door_bay: continue
				var sw := (i + .5) * len / n
				var c0 := at.call(sw, 0, 0) as Vector3
				var drawn := f < floors  # a storey the region adds picks by place, so the random stream is as before
				if (rnd() if drawn else _hash(c0.x, c0.z, 142 + f)) < .15: continue
				var open := f == 0 and _hash(c0.x, c0.z, 35) > .25  # upper floors and some downstairs have curtains drawn: no hole and no room to draw
				holes.append([f, sw, f * FH + .9, f * FH + 2.15, rnd() if drawn else _hash(c0.x, c0.z, 152 + f), open, _hash(c0.x, c0.z, 36)])
	if fc.get("bare", false): holes.clear()  # a barn or a shed: a door, no window rows
	elif fc.has("floors"): holes = holes.filter(func(h: Array) -> bool: return h[0] < up)
	elif one: holes.clear()  # a one-storey shop: one floor of wall, no window rows (the draws above are still made, so the random stream is as before)
	elif shop or bigdoors: holes = holes.filter(func(h: Array) -> bool: return h[0] > 0)  # a shop front: windows only above the ground floor
	var inner := Color("#e6e2d8")
	var fcol: Color = fc.col
	fcol.a -= .02  # marks the façade: world.gdshader draws its back face as the room's wall
	var out_ccw := nrm.dot(Vector2(u.y, -u.x)) > 0  # façade quads wound one way, so the shader knows inside from outside
	var face := func(s0: float, s1: float, y0: float, y1: float) -> void:
		if s1 - s0 < .001 or y1 - y0 < .001: return
		if out_ccw: quad(CLS[fc.cls], fcol, at.call(s0, 0, y0), at.call(s1, 0, y0), at.call(s1, 0, y1), at.call(s0, 0, y1))
		else: quad(CLS[fc.cls], fcol, at.call(s1, 0, y0), at.call(s0, 0, y0), at.call(s0, 0, y1), at.call(s1, 0, y1))
	for f in up:
		var y0 := f * FH
		var y1 := y0 + FH + (knee if f == up - 1 else 0.0)
		var cur := 0.0
		for h in holes:
			if h[0] != f or not h[5]: continue
			var s: float = h[1]
			face.call(cur, s - .5, y0, y1)
			face.call(s - .5, s + .5, y0, h[2])
			face.call(s - .5, s + .5, h[3], y1)
			for e in [s - .5, s + .5]: quad(INTERIOR, inner, at.call(e, 0, h[2]), at.call(e, -.15, h[2]), at.call(e, -.15, h[3]), at.call(e, 0, h[3]))  # reveals: the wall's thickness
			for y in [h[2], h[3]]: quad(INTERIOR, inner if y == h[3] else fc.trim, at.call(s - .5, 0, y), at.call(s + .5, 0, y), at.call(s + .5, -.15, y), at.call(s - .5, -.15, y))
			cur = s + .5
		face.call(cur, len, y0, y1)
	if facade_on and not (shop and len >= 4.0) and not (bigdoors and len >= 6.0):  # #70: a wall a door may go on, and where its ground-floor windows are
		facades[-1].walls.append([a, u, nrm, len, by, up * FH, holes.filter(func(h: Array) -> bool: return h[0] == 0).map(func(h: Array) -> float: return h[1]), holes.any(func(h: Array) -> bool: return h[0] > 0)])
	if not win: return
	var town: bool = up >= 2 and (fc.has("hotel") or fc.has("rental"))
	if town:
		var pale := Color("#ded7c6")
		rect.call(SOLID, pale, 0, len, FH - .14, FH + .02, .073)
		rect.call(SOLID, pale, 0, len, up * FH - .47, up * FH - .33, .07)
		if fc.has("hotel") and len > 4.0:
			for x in [.2, len - .2]: panel.call(SOLID, pale, x, .16, .15, up * FH - .36, .08)
	var trim: Color = fc.get("frame", fc.trim)  # the windows and door may have their own colour
	if bigdoors and len >= 6.0:  # big doors in a row: slatted, in the building's door colour, in a dark frame
		var nd := clampi(int(len / 5.0), 1, 4)
		var dc: Color = fc.get("doorc", Color("#b8261f"))
		for k in nd:
			var sd := (k + .5) * len / nd
			panel.call(SOLID, Color("#3a3e44"), sd, 1.85, 0, 3.6, .03)
			panel.call(SOLID, dc, sd, 1.7, 0, 3.45, .05)
			for j in 8: rect.call(SOLID, dc * Color(.8, .8, .8), sd - 1.7, sd + 1.7, .42 + j * .42, .46 + j * .42, .06)
	if shop and len >= 4.0:
		_shopfront((a + b) / 2, nrm, len, fc)
	elif door_bay >= 0 and not bigdoors and not (fc.has("hotel") or fc.has("rental")):
		var s := (door_bay + .5) * len / n
		panel.call(SOLID, trim, s, .6, 0, 2.3, .03)
		panel.call(SOLID, fc.door, s, .48, 0, 2.15, .05)
		if villa == HouseRoof.BROKEN:
			for dx in [-.17, .17]: panel.call(WIN, Color("#cdc8bd", .55), s + dx, .14, 1.17, 1.93, .07)
		elif villa == HouseRoof.HIP:
			panel.call(WIN, Color("#cbd0d1", .55), s, .36, 1.54, 1.97, .07)
		elif villa == HouseRoof.LOW:
			panel.call(WIN, Color("#cbd0d1", .55), s + .28, .09, .47, 1.94, .07)
		if villa != HouseRoof.GABLE: panel.call(SOLID, Color("#bbb9ad"), s - .32, .08, .99, 1.04, .09)
	for h in holes:
		var s: float = h[1]
		var y0: float = h[2]
		var y1: float = h[3]
		var lit: float = h[4]
		if h[5]:  # frame round the hole
			rect.call(SOLID, trim, s - .6, s - .5, y0 - .08, y1 + .08, .03)
			rect.call(SOLID, trim, s + .5, s + .6, y0 - .08, y1 + .08, .03)
			rect.call(SOLID, trim, s - .5, s + .5, y0 - .08, y0, .03)
			rect.call(SOLID, trim, s - .5, s + .5, y1, y1 + .08, .03)
		else: panel.call(SOLID, trim, s, .6, y0 - .08, y1 + .08, .03)  # curtains drawn: the frame is one panel behind the glass
		# Only a few ground-floor windows. Leave the plinth and adjacent openings clear.
		if h[0] == 0 and not shop and minf(s, len - s) > .68:
			var corner: Vector3 = at.call(s, 0, 0)
			var drip := _hash(corner.x, corner.z, 111)
			if drip < .08:
				var pos: Vector3 = at.call(s + (-.58 if drip < .04 else .50), 0, y0 - .084)
				var axes := Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(nrm.x, 0, nrm.y))
				street_wear.runoff(Transform3D(axes, pos), fc.col, minf(y0 - .12 - fc.plinth, .18 + 3.0 * drip))
		var hk: float = h[6]
		panel.call(WIN, Color(0, 0, 0, lit) if h[5] else Color(CURTAINS[int(hk * CURTAINS.size())], lit), s, .5, y0, y1, .05)  # glass, see-through (black) or with curtains (their colour); alpha decides lit/dark per preset
		if h[5] and fposmod(hk * 13.0, 1.0) < .9:  # side curtains drawn back, on some a valance (gardinkappa): almost every Swedish window has curtains
			var cc := Color(CURTAINS[int(fposmod(hk * 29.0, 1.0) * CURTAINS.size())], .5) * Color(.88, .88, .88, 1)  # alpha .5: folds (world.gdshader); a shade darker, or white fabric in the sun burns out
			var cw := .16 + .1 * fposmod(hk * 17.0, 1.0)
			var pleat := func(s0: float, s1: float, ya: float, yb: float, o: float, k: int) -> void:  # gathered fabric: a zigzag in and out, so the light itself draws the folds
				for j in k:
					var sa := s0 + (s1 - s0) * j / k
					var sb := s0 + (s1 - s0) * (j + 1) / k
					var oa := o - (.035 if j % 2 == 1 else 0.0)
					var ob := o - (.035 if j % 2 == 0 else 0.0)
					quad(INTERIOR, cc, at.call(sa, oa, ya), at.call(sb, ob, ya), at.call(sb, ob, yb), at.call(sa, oa, yb))
			to_near = true  # near only: far off a window is a few pixels
			pleat.call(s - .5, s - .5 + cw, y0 - .02, y1, -.06, 4)
			pleat.call(s + .5 - cw, s + .5, y0 - .02, y1, -.06, 4)
			if fposmod(hk * 41.0, 1.0) < .4: pleat.call(s - .5, s + .5, y1 - .24, y1, -.05, 10)  # a valance on some
			to_near = false
		if h[5]:
			to_near = true
			_sill(Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(nrm.x, 0, nrm.y)), at.call(s, 0, 0)), hk, lit)
			to_near = false
			open_wins.append(Vector3(at.call(s, 0, 0).x, at.call(s, 0, 0).z, lit))  # where, and its lit share: the room's lamps go on with it
		if not h[5] or hk >= .6: panes.append([at.call(s, 0, y0), nrm, h[5], h[0], si])
		if h[0] == 0: out.windows.append([at.call(s, 0, y0 + .6), atan2(nrm.y, nrm.x), roundf(lit * 255) / 255, h[5] and hk >= .6])  # and whether you see in over an empty sill (_sill). Ground floor: lit ones light the ground (world.gdshader); 8-bit like the glass alpha
		panel.call(SOLID, trim, s + (.26 if villa == HouseRoof.LOW else 0.0), .035, y0, y1, .07)
		if villa == HouseRoof.BROKEN:  # six panes in an older sash, two leaves on the post-war houses
			for dy in [.41, .83]: panel.call(SOLID, trim, s, .5, y0 + dy - .02, y0 + dy + .02, .07)
		elif villa == HouseRoof.GABLE: panel.call(SOLID, trim, s, .5, y0 + .72, y0 + .78, .07)
		quad(SOLID, trim, at.call(s - .62, .03, y0 - .08), at.call(s + .62, .03, y0 - .08), at.call(s + .62, .16, y0 - .12), at.call(s - .62, .16, y0 - .12))  # sill
		if town and h[0] > 0 and n >= 4 and absf(s - len * .5) > len * .28:
			# French balconies on the end bays. The sill stays behind the ironwork.
			var iron := Color("#373d3c")
			panel.call(SOLID, trim, s, .6, y0 - .78, y0 - .07, .035)
			panel.call(WIN, Color("#515d62", lit), s, .5, y0 - .68, y0 - .1, .05)
			for dy in [-.7, .22]: panel.call(SOLID, iron, s, .71, y0 + dy, y0 + dy + .065, .24)
			for j in range(-4, 5): panel.call(SOLID, iron, s + j * .168, .018, y0 - .66, y0 + .22, .24)
			for dx in [-.68, .68]: quad(SOLID, iron, at.call(s + dx, 0, y0 + .22), at.call(s + dx, .25, y0 + .22), at.call(s + dx, .25, y0 + .29), at.call(s + dx, 0, y0 + .29))
		if fc.get("mexi", false): panel.call(WOOD, trim.lightened(.05), s, .6, y0 - .62, y0 - .13, .03)  # the brown panel under the window


func _near_meshes() -> void:
	for c in near_geo: out.meshes.append({cls = INTERIOR, verts = near_geo[c][0], cols = near_geo[c][1], near = NEAR_RANGE})


static func _lamp(c: Color, lit: float, shade := false) -> Color:  # a room's colour with its lamps' switch in alpha: .76+ surfaces, .87+ lamp shades, then the window's lit share (world.gdshader)
	c.a = (.87 if shade else .76) + .1 * clampf(lit, 0.0, .99)
	return c


func _sill(t: Transform3D, k: float, lit: float) -> void:  # on the inside sill of an open window: a pot plant, a window lamp, or nothing; x along the wall, z out of the house
	var v := fposmod(k * 7.0, 1.0)
	if k < .35:
		_box(INTERIOR, Color("#a0583a"), t, [-.09, .09, .9, 1.04, -.24, -.08])
		_box(INTERIOR, Color("#3e6a34").lerp(Color("#5a7a3a"), v), t, [-.16, .16, 1.04, 1.36, -.3, -.02])
	elif k < .6:  # fönsterlampa
		_box(INTERIOR, Color("#d8d0c0"), t, [-.05, .05, .9, 1.12, -.2, -.1])
		_box(INTERIOR, _lamp(Color(["#f0e6d0", "#e8d8b0", "#c8b8a0", "#e0c8a8"][int(v * 4)]), lit, true), t, [-.13, .13, 1.12, 1.32, -.28, -.02])


const PAINTS := ["#e8e4da", "#cdb56c", "#93a873", "#8199b6", "#c98f7e", "#d8c79a", "#6f8c79", "#b8c4cc", "#e0d2b0", "#5f7896"]  # room walls: white, ochre, sage, dove blue, rose, straw, dark green, pale grey-blue, linen, a deeper blue; saturated enough to stay apart in the palette


# The doors of the halls, shops and large untyped blocks (#70), once the fences, hedges and posts stand. Each gets one door, and a
# hall or a big shop a row of loading doors with a worn apron, on the wall whose front is nearest a road: the plot's gate faces it.
# A door opens onto ground one can stand on, never into a building, fence, hedge, post, parked car or water, nor onto a carriageway
# (a sidewalk or path is fine); a loading door's whole apron is off every way, and a lorry reaches it. A sill up to 1 m above the
# ground gets a stoop and steps; a loading door's sill is at the ground.
# Choices by Pick at the wall's middle in world metres (no rnd(), no prng): nothing else moves.
const DOOR_FRONT := {staff = [.6, 2.1], entrance = [1.0, 2.1], loading = [3.2, 6.0]}  # half width, depth kept clear in front (rule 3: 1.2 m past the swing; a lorry backs up to a loading door)


func _facade_doors(D: Dictionary) -> void:
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	var org := Vector2(oa[0], oa[1])
	var pk := Pick.key(String(D.get("area", {}).get("name", "")), "facade doors")
	var walls := {}  # what blocks the way now, on a 4 m grid
	for w in out.walls:
		var r := Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2] + .3)
		for cx in range(floori(r.position.x / 4), floori(r.end.x / 4) + 1):
			for cz in range(floori(r.position.y / 4), floori(r.end.y / 4) + 1):
				if not walls.has(Vector2i(cx, cz)): walls[Vector2i(cx, cz)] = []
				walls[Vector2i(cx, cz)].append(w)
	var to_road := func(q: Vector2, gate: Variant) -> float:  # to the yard's gate, else to the nearest way's centre line, up to 40 m
		if gate != null: return q.distance_to(gate)
		var best := 40.0
		for cell in _cells(Rect2(q, Vector2.ZERO).grow(40)):
			for sg in seg_grid.get(cell, []): best = minf(best, seg_dist(q, sg[0], sg[1]))
		return best
	var car_road := func(q: Vector2) -> Variant:  # the nearest point on a car road's centre line within 16 m, or null
		var best := [16.0, null]
		for cell in _cells(Rect2(q, Vector2.ZERO).grow(16)):
			for sg in seg_grid.get(cell, []):
				var c := Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1])
				if CARS.has(sg[2]) and c.distance_to(q) < best[0]: best = [c.distance_to(q), c]
		return best[1]
	for f in facades:
		var wl: Array = f.walls.filter(func(w: Array) -> bool: return w[3] >= 2.6)
		var front := func(w: Array, depth: float) -> float: return to_road.call(w[0] + w[1] * w[3] / 2 + w[2] * depth, gates.get(f.i))
		if solid_edit[f.i].has("front"): front = func(w: Array, _depth: float) -> float: return seg_dist(solid_edit[f.i].front, w[0], w[0] + w[1] * w[3])
		wl.sort_custom(func(x: Array, y: Array) -> bool: return front.call(x, 4.0) < front.call(y, 4.0))
		var taken := {}  # wall (index in wl) -> the loading door centres on it
		if f.kind == "works" or (f.kind == "shop" and f.area >= 400):
			for wi in wl.size():
				var w: Array = wl[wi]
				var cap := minf(4.2, w[5] - .5)  # under the roof edge, and under the windows of a floor above: on a one-storey wall a garage door
				if w[7]: cap = minf(cap, FH + .55)
				if w[3] < 8.0 or cap < 2.2 or not w[6].is_empty(): continue
				var fr: Vector2 = w[0] + w[1] * w[3] / 2 + w[2] * 6.0
				if not gates.has(f.i) and not _lorry_way(fr, car_road.call(fr), walls): continue  # a lorry gets there: through the yard's gate, else straight from a car road close by (rule 11.1)
				var nd: int = clampi(int(w[3] / 16.0), 1, 3) if f.kind == "works" else 1
				var cell := Vector2i(Pick.cell(w[0].x + w[1].x * w[3] / 2 + org.x, 1.0), Pick.cell(w[0].y + w[1].y * w[3] / 2 + org.y, 1.0))
				var at := []
				for j in nd:
					var sc: float = w[3] * (j + 1) / (nd + 1) + (Pick.unit(pk, cell.x, cell.y, 10 + j) - .5) * w[3] * .08
					if nd == 1 and gates.has(f.i): sc = (gates[f.i] - w[0]).dot(w[1])  # straight in from the gate
					sc = clampf(sc, 3.3, w[3] - 3.3)
					if _door_ok(w[0] + w[1] * sc, w[2], w[4], 3.2, true, walls) > 0.0: at.append(sc)
				if at.is_empty(): continue
				taken[wi] = at
				var dcol: Color = [Color("#d8d6cf"), Color("#6c7a86"), Color("#4a5a4a"), Color("#a8a49a")][int(Pick.unit(pk, cell.x, cell.y, 2) * 4)]
				var asphalt := Pick.unit(pk, cell.x, cell.y, 3) < .5
				for j in at.size():
					_door(f.i, w, at[j], "loading", dcol, cap, 3.2, 6.0)
					_apron(w, at[j], asphalt, Pick.unit(pk, cell.x, cell.y, 20 + j))
				break
		# one way in: on a hall a staff door by a corner; on a shop with a glazed front one at the back; else an entrance under a
		# canopy, a double door in a bay without a window, or a single one between two windows
		var kind := "staff" if f.kind == "works" or f.front else "entrance"
		var done := false
		for wi in wl.size():
			var w: Array = wl[wi]
			var L: float = w[3]
			var cell := Vector2i(Pick.cell(w[0].x + w[1].x * L / 2 + org.x, 1.0), Pick.cell(w[0].y + w[1].y * L / 2 + org.y, 1.0))
			var spots := []  # [along, half width]
			if kind == "staff":
				for s: float in ([1.8, L - 1.8] if Pick.unit(pk, cell.x, cell.y, 0) < .5 else [L - 1.8, 1.8]) + [L / 2]: spots.append([s, .6])
			else:
				var n := maxi(1, roundi(L / 3))
				for i in n: spots.append([(i + .5) * L / n, 1.0])
				for i in range(1, n): spots.append([i * L / n, .6])
				spots.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1] or (x[1] == y[1] and absf(x[0] - L / 2) < absf(y[0] - L / 2)))
			for sp: Array in spots:
				var s: float = sp[0]
				var hw: float = sp[1]
				if s < hw + .5 or s > L - hw - .5: continue
				if w[6].any(func(h: float) -> bool: return absf(h - s) < hw + .65): continue  # clear of a window's frame
				if taken.get(wi, []).any(func(sc: float) -> bool: return absf(sc - s) < 2.35 + hw + .3): continue
				var depth := _door_ok(w[0] + w[1] * s, w[2], w[4], hw, false, walls)
				if depth < 0.0: continue
				var dc: Color = [Color("#8a8e92"), Color("#5a3a2a"), Color("#2e3a48"), Color("#3a4a3a")][int(Pick.unit(pk, cell.x, cell.y, 1) * 4)]
				_door(f.i, w, s, kind, dc, 2.15, hw, depth)
				done = true
				break
			if done: break


func _lorry_way(a: Vector2, b: Variant, walls: Dictionary) -> bool:  # a 3 m wide way from a to b with no building, fence, post, plant or water on it
	if b == null: return false
	var d: Vector2 = b - a
	var t := d.normalized().orthogonal() * 1.5
	for i in ceili(d.length() / .5) + 1:
		for j in 3:
			var q: Vector2 = a.lerp(b, i / maxf(ceilf(d.length() / .5), 1.0)) + t * (j - 1)
			if near_building(q.x, q.y, .3) or _wet(q.x, q.y): return false
			for w in walls.get(Vector2i(floori(q.x / 4), floori(q.y / 4)), []):
				if seg_dist(q, w[0], w[1]) < w[2] + .2: return false
	return true


func _car_road(q: Vector2, m: float) -> bool:  # on a car road's carriageway; a sidewalk, path or driveway is somewhere to step out onto
	for sg in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
		if CARS.has(sg[2]) and seg_dist(q, sg[0], sg[1]) < seg_w(sg) / 2 + m: return true
	return false


static func _steps(rise: float) -> int: return 0 if rise <= .1 else ceili(rise / .18)  # steps down from a sill this far above the ground


# How deep the clear ground in front of a door must be, or -1 where it cannot go. p: the sill's middle on the wall, n: out.
# A loading door's sill is at the ground (.25 m); a door may be up to .55 m above it, with a stoop and steps down (0.3 m a step).
func _door_ok(p: Vector2, n: Vector2, by: float, hw: float, loading: bool, walls: Dictionary) -> float:
	var g := height(p.x + n.x * .4, p.y + n.y * .4)
	if by - g > (.25 if loading else .55) or g - by > .1: return -1.0
	var depth := 6.0 if loading else 2.1 + .3 * _steps(by - g)
	var t := n.orthogonal()
	var k := ceili(depth / .5)
	for i in k + 1:
		for j in 3:
			var q := p + n * lerpf(.35, depth, float(i) / k) + t * hw * (j - 1)
			if near_building(q.x, q.y, .25) or _wet(q.x, q.y) or _near_car(q, .3) or terrain.in_underpass(q): return -1.0
			if (in_street(q, .3) if loading else _car_road(q, .3)): return -1.0
			for w in walls.get(Vector2i(floori(q.x / 4), floori(q.y / 4)), []):
				if seg_dist(q, w[0], w[1]) < w[2] + .2: return -1.0
	return depth


func _door_front(q: Vector2, m: float) -> bool:  # within m of the ground kept clear in front of a door (_facade_doors)
	for d in door_grid.get(Vector2i(floori(q.x / 8), floori(q.y / 8)), []):
		var o: Vector2 = q - d[1]
		var along: float = o.dot(d[2])
		if along > -m and along < d[3] + m and absf(o.dot(d[2].orthogonal())) < d[4] + m: return true
	return false


func _door(si: int, w: Array, s: float, kind: String, col: Color, tall: float, hw: float, depth: float) -> void:  # w: a wall _wall recorded; s: along it
	var a: Vector2 = w[0]
	var u: Vector2 = w[1]
	var nrm: Vector2 = w[2]
	var by: float = w[4]
	var at := func(x: float, o: float, y: float) -> Vector3: return Vector3(a.x + u.x * x + nrm.x * o, y + by, a.y + u.y * x + nrm.y * o)
	var rect := func(c: Color, s0: float, s1: float, y0: float, y1: float, o: float) -> void:
		quad(SOLID, c, at.call(s0, o, y0), at.call(s1, o, y0), at.call(s1, o, y1), at.call(s0, o, y1))
	var steel := Color("#3a3e44")
	var p := a + u * s
	doors.append([si, p, nrm, depth, hw, kind])
	if not fronts.has(si): fronts[si] = [p, nrm]
	var r := Rect2(p, Vector2.ZERO).expand(p + nrm * depth).grow(hw + 1.0)
	for cx in range(floori(r.position.x / 8), floori(r.end.x / 8) + 1):
		for cz in range(floori(r.position.y / 8), floori(r.end.y / 8) + 1):
			if not door_grid.has(Vector2i(cx, cz)): door_grid[Vector2i(cx, cz)] = []
			door_grid[Vector2i(cx, cz)].append(doors[-1])
	if kind == "loading":  # a sectional door in a steel frame, its panel joints across
		var dw := 2.1
		rect.call(steel, s - dw - .15, s + dw + .15, 0, tall + .15, .05)
		rect.call(col, s - dw, s + dw, 0, tall, .07)
		for j in int((tall - .3) / .44): rect.call(col * Color(.82, .82, .82), s - dw, s + dw, .4 + j * .44, .44 + j * .44, .09)
		return
	var leaf := hw - .1  # a steel staff door, or an entrance under a flat canopy: double in a bay of its own, single between windows
	rect.call(steel, s - leaf - .1, s + leaf + .1, 0, tall + .1, .05)
	rect.call(col, s - leaf, s + leaf, 0, tall, .07)
	var t := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(nrm.x, 0, nrm.y)), at.call(s, 0, 0))
	if kind == "entrance":
		if hw > .8: rect.call(steel, s - .03, s + .03, 0, tall, .08)
		_box(SOLID, steel, t, [-leaf - .5, leaf + .5, tall + .35, tall + .5, 0, 1.1])
	var rise := by - height(p.x + nrm.x * .4, p.y + nrm.y * .4)
	var m := _steps(rise)
	for k in m:  # a concrete stoop at the sill, and steps down from it
		_box(SOLID, Color("#8a8680"), t, [-leaf - .3, leaf + .3, -rise - .15, -rise * k / m, 0, .9 + .3 * k])


func _apron(w: Array, s: float, asphalt: bool, k: float) -> void:  # worn ground in front of a loading door: asphalt or gravel, darker where the wheels run (rule 18.3)
	var a: Vector2 = w[0]
	var u: Vector2 = w[1]
	var nrm: Vector2 = w[2]
	var c := a + u * s
	var col := Color("#4e5054") if asphalt else Color("#9a9588").lerp(Color("#6e6a60"), k * .4)
	_drape(PackedVector2Array([c - u * 3.2 + nrm * .02, c + u * 3.2 + nrm * .02, c + u * 3.2 + nrm * 5.0, c - u * 3.2 + nrm * 5.0]), ROAD if asphalt else GRAVEL, col, .04)
	for side: float in [-.95, .95]:
		_ribbon(PackedVector2Array([c + u * side + nrm * .3, c + u * side + nrm * 4.8]), .45, .05, ROAD if asphalt else GRAVEL, col * Color(.86, .86, .86))


func _coping(poly: PackedVector2Array, h: float, col: Color) -> void:  # #70: sheet-metal flashing round a flat roof's edge, one unbroken line: each side runs on past the corner by its own depth
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var l := a.distance_to(b)
		if l < .5: continue
		var u := (b - a) / l
		var n := _out(poly, i)
		var a0 := a - u * .07 + n * .07
		var b0 := b + u * .07 + n * .07
		quad(SOLID, col, Vector3(a0.x, h - .3, a0.y), Vector3(b0.x, h - .3, b0.y), Vector3(b0.x, h + .1, b0.y), Vector3(a0.x, h + .1, a0.y))
		quad(SOLID, col, Vector3(a0.x, h + .1, a0.y), Vector3(b0.x, h + .1, b0.y), Vector3(b.x - n.x * .3, h + .02, b.y - n.y * .3), Vector3(a.x - n.x * .3, h + .02, a.y - n.y * .3))


func _pwall(p: Vector2, q: Vector2, by: float, ca: Color, cb: Color, door: float) -> void:  # an inner wall p->q, 10 cm thick, side a on the left; door: where along it (0..1), < 0 none
	var d := q - p
	var len := d.length()
	if len < .3: return
	var u := d / len
	var n := Vector2(-u.y, u.x) * .05
	var W := func(s: float, o: Vector2, y: float) -> Vector3: return Vector3(p.x + u.x * s + o.x, by + y, p.y + u.y * s + o.y)
	var spans := [[0.0, len, .01, FH - .01]]
	if door >= 0.0 and len > 1.6:
		var dc := clampf(door * len, .7, len - .7)
		spans = [[0.0, dc - .45, .01, FH - .01], [dc + .45, len, .01, FH - .01], [dc - .45, dc + .45, 2.05, FH - .01]]
		for sd in [-.45, .45]: quad(INTERIOR, ca, W.call(dc + sd, n, .01), W.call(dc + sd, -n, .01), W.call(dc + sd, -n, 2.05), W.call(dc + sd, n, 2.05))  # jambs
		quad(INTERIOR, ca, W.call(dc - .45, n, 2.05), W.call(dc + .45, n, 2.05), W.call(dc + .45, -n, 2.05), W.call(dc - .45, -n, 2.05))
	for sp in spans:
		if sp[1] - sp[0] < .02: continue
		quad(INTERIOR, ca, W.call(sp[0], n, sp[2]), W.call(sp[1], n, sp[2]), W.call(sp[1], n, sp[3]), W.call(sp[0], n, sp[3]))
		quad(INTERIOR, cb, W.call(sp[0], -n, sp[2]), W.call(sp[1], -n, sp[2]), W.call(sp[1], -n, sp[3]), W.call(sp[0], -n, sp[3]))


func _rooms(poly: Array, by: float, cx: float, cz: float) -> void:  # the ground floor, the only one with open windows: floor, ceiling, inner walls and furnished rooms
	var ins := Geometry2D.offset_polygon(PackedVector2Array(poly), -.01)
	if ins.is_empty(): return
	var q: PackedVector2Array = ins[0]
	var ix := Geometry2D.triangulate_polygon(q)
	var fl := Color(["#8a6440", "#a07a50", "#6e5038", "#b09a78"][int(_hash(cx, cz, 34) * 4)])
	for k in range(0, ix.size(), 3):
		var t := [q[ix[k]], q[ix[k + 1]], q[ix[k + 2]]]
		tri(INTERIOR, fl, [Vector3(t[0].x, by + .01, t[0].y), Vector3(t[1].x, by + .01, t[1].y), Vector3(t[2].x, by + .01, t[2].y)])
		tri(INTERIOR, Color("#ecebe6"), [Vector3(t[0].x, by + FH - .01, t[0].y), Vector3(t[1].x, by + FH - .01, t[1].y), Vector3(t[2].x, by + FH - .01, t[2].y)])
	if open_wins.is_empty(): return
	# the plan: the longest wall gives the axis; rooms are runs of 3 m window bays along it, so no inner wall meets a window; deep buildings get a wall down the middle and two rows
	var u := Vector2.RIGHT
	var best := 0.0
	for i in poly.size():
		var e: Vector2 = poly[(i + 1) % poly.size()] - poly[i]
		if e.length() > best:
			best = e.length()
			u = e / best
	var v := Vector2(-u.y, u.x)
	var o := Vector2(cx, cz)
	var s0 := INF
	var s1 := -INF
	var t0 := INF
	var t1 := -INF
	for p in poly:
		var d: Vector2 = p - o
		s0 = minf(s0, d.dot(u)); s1 = maxf(s1, d.dot(u)); t0 = minf(t0, d.dot(v)); t1 = maxf(t1, d.dot(v))
	var L := s1 - s0
	var G := func(s: float, t: float) -> Vector2: return o + u * s + v * t
	var nb := maxi(1, roundi(L / 3))
	var cuts := [s0]
	var b := 0
	while b < nb:
		b += 1 if _hash(cx + b, cz, 42) < .45 or nb - b < 2 else 2  # one bay (3 m) or two (6 m) to a room
		b = mini(b, nb)
		var c := s0 + b * L / nb
		for w in open_wins:  # odd footprints: their windows do not sit on this grid, so step a cut off a window
			var ws: float = (Vector2(w.x, w.y) - o).dot(u)
			if absf(ws - c) < .65 and b < nb: c = ws + (.7 if c > ws else -.7)
		cuts.append(c)
	var rows := [[t0, (t0 + t1) / 2], [(t0 + t1) / 2, t1]] if t1 - t0 > 7.5 else [[t0, t1]]
	var n := cuts.size() - 1
	var room := []  # per row, per room: [paint, seen]
	for r in rows.size():
		room.append([])
		for i in n:
			var seen := false
			var lit := 1.0
			for w in open_wins:
				var d: Vector2 = Vector2(w.x, w.y) - o
				var ws := d.dot(u)
				var wt := d.dot(v)
				if ws > cuts[i] - (.5 if i == 0 else 0.0) and ws < cuts[i + 1] + (.5 if i == n - 1 else 0.0) and wt > rows[r][0] - .5 and wt < rows[r][1] + .5:
					seen = true
					lit = minf(lit, w.z)
			var ok := true  # the room's corners inside the footprint: odd shapes get walls but no furniture where they would poke out
			for cs in [cuts[i] + .3, cuts[i + 1] - .3]:
				for ct in [rows[r][0] + .3, rows[r][1] - .3]: ok = ok and in_poly(G.call(cs, ct), PackedVector2Array(poly))
			room[r].append([_lamp(Color(PAINTS[int(_hash(cx + i, cz + r, 41) * PAINTS.size())]), lit), seen, ok, lit])
	var pp := PackedVector2Array(poly)
	to_near = true
	for r in rows.size():  # cross walls, clipped to the footprint
		for i in range(1, n):
			if not (room[r][i - 1][1] or room[r][i][1]): continue
			for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([G.call(cuts[i], rows[r][0]), G.call(cuts[i], rows[r][1])]), pp):
				_pwall(seg[0], seg[seg.size() - 1], by, room[r][i - 1][0], room[r][i][0], _hash(cx + i, cz + r, 43))
	if absf(area(poly)) > .97 * L * (t1 - t0):  # a rectangle: line the outer walls of the rooms in view in their paint, with holes for the open windows
		for r in rows.size():
			for i in n:
				if not room[r][i][1]: continue
				var sides := []  # [p, q] along an outer wall, inside the 15 cm reveals
				if r == 0: sides.append([G.call(cuts[i + 1], t0 + .16), G.call(cuts[i], t0 + .16)])
				if r == rows.size() - 1: sides.append([G.call(cuts[i], t1 - .16), G.call(cuts[i + 1], t1 - .16)])
				if i == 0: sides.append([G.call(s0 + .16, rows[r][0]), G.call(s0 + .16, rows[r][1])])
				if i == n - 1: sides.append([G.call(s1 - .16, rows[r][1]), G.call(s1 - .16, rows[r][0])])
				for sd in sides: _lining(sd[0], sd[1], by, room[r][i][0])
	if rows.size() == 2:  # the wall down the middle, a door into each room
		for i in n:
			if not (room[0][i][1] or room[1][i][1]): continue
			for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([G.call(cuts[i], rows[0][1]), G.call(cuts[i + 1], rows[0][1])]), pp):
				_pwall(seg[0], seg[seg.size() - 1], by, room[1][i][0], room[0][i][0], _hash(cx + i, cz, 44))
	# what each room is: a kitchen at one end, the biggest room the living room, the rest bedrooms; long blocks repeat it flat by flat
	var flat := n > 4
	var kend := 0 if _hash(cx, cz, 45) < .5 else n - 1
	var big := 0
	for i in n: if cuts[i + 1] - cuts[i] > cuts[big + 1] - cuts[big] and i != kend: big = i
	for r in rows.size():
		for i in n:
			if not (room[r][i][1] and room[r][i][2]): continue
			var kind := "kitchen" if n == 1 and rows.size() == 1 else ("kitchen" if i == kend else "living" if i == big else "bed")
			if flat: kind = ["kitchen", "living", "bed"][(i + r + int(_hash(cx, cz, 45) * 3)) % 3]
			if rows.size() == 2 and r == 1 and not flat: kind = "bed" if kind != "bed" else "living"
			# the back wall: the middle wall in two rows, else an inner cross wall; only a back wall with no window can take tall things
			var xa: float = cuts[i]
			var xb: float = cuts[i + 1]
			var ta: float = rows[r][0]
			var tb: float = rows[r][1]
			var m: Vector2
			var zd: Vector2
			var w: float
			var dd: float
			var tall := true
			if rows.size() == 2:
				m = G.call((xa + xb) / 2, rows[0][1]); zd = -v if r == 0 else v; w = xb - xa; dd = tb - ta
			else:
				var left := i > 0 and (i == n - 1 or _hash(cx + i, cz, 46) < .5)
				tall = n > 1
				m = G.call(xa if left else xb, (ta + tb) / 2); zd = u if left else -u; w = tb - ta; dd = xb - xa
			var xd := Vector2(zd.y, -zd.x)
			_fit(Transform3D(Basis(Vector3(xd.x, 0, xd.y), Vector3.UP, Vector3(zd.x, 0, zd.y)), Vector3(m.x, by, m.y) + Vector3(zd.x, 0, zd.y) * .05), w - .1, dd - .25, kind, _hash(cx + i, cz + r, 47), tall, room[r][i][3])
	to_near = false


func _lining(p: Vector2, q: Vector2, by: float, col: Color) -> void:  # an outer wall's inside in the room's paint, cut round the open windows on it (holes .9-2.15 m, 1 m wide, as _wall makes them)
	var d := q - p
	var len := d.length()
	if len < .2: return
	var u := d / len
	var W := func(s: float, y: float) -> Vector3: return Vector3(p.x + u.x * s, by + y, p.y + u.y * s)
	var holes := []
	for w in open_wins:
		var e := Vector2(w.x, w.y) - p
		if absf(e.dot(Vector2(-u.y, u.x))) < .3 and e.dot(u) > -.5 and e.dot(u) < len + .5: holes.append(e.dot(u))
	holes.sort()
	quad(INTERIOR, col, W.call(0, .01), W.call(len, .01), W.call(len, .9), W.call(0, .9))
	quad(INTERIOR, col, W.call(0, 2.15), W.call(len, 2.15), W.call(len, FH - .01), W.call(0, FH - .01))
	var s := 0.0
	for hs in holes + [len + .5]:
		var e := minf(hs - .5, len)
		if e > s: quad(INTERIOR, col, W.call(s, .9), W.call(e, .9), W.call(e, 2.15), W.call(s, 2.15))
		s = maxf(s, hs + .5)


func _fit(t: Transform3D, w: float, d: float, kind: String, k: float, tall: bool, lit: float) -> void:  # furnish a room from its back wall: x along the wall (-w/2..w/2), z into the room (0..d), y up from the floor
	var B := func(col: Color, b: Array) -> void:  # no bottom on the floor and no back against the wall: they are never seen
		if col.a > .99: col = _lamp(col, lit)
		var f := []
		for i in 6: if not (i == 0 and b[2] < .02 or i == 2 and b[4] < .001): f.append(MeshKit.BOX_FACES[i])
		var c := [Vector3(b[0], b[2], b[4]), Vector3(b[1], b[2], b[4]), Vector3(b[1], b[2], b[5]), Vector3(b[0], b[2], b[5]),
			Vector3(b[0], b[3], b[4]), Vector3(b[1], b[3], b[4]), Vector3(b[1], b[3], b[5]), Vector3(b[0], b[3], b[5])]
		tri(INTERIOR, col, Array(MeshKit.xf(MeshKit.quads(c, f), t)))
	var h := func(j: int) -> float: return fposmod(k * (7.0 + j * 3.1), 1.0)
	var S := func(col: Color, b: Array) -> void: B.call(_lamp(col, lit, true), b)  # a lamp shade: it glows when the lamps are on
	var ceiling := func(pendant: bool) -> void:  # a ceiling lamp in the middle of the room
		if pendant: B.call(Color("#2a2a2a"), [-.005, .005, FH - .5, FH - .02, d / 2 - .005, d / 2 + .005])
		S.call(Color(["#f0ece4", "#e8dcc0", "#d8c8a8", "#f4f0e8"][int(h.call(20) * 4)]), [-.22, .22, FH - (.7 if pendant else .12), FH - (.5 if pendant else .02), d / 2 - .22, d / 2 + .22])
	var wood := Color(["#b08a60", "#8a6440", "#d8c8a8", "#5a4030"][int(h.call(1) * 4)])
	var art := func(x: float, y: float) -> void:  # a framed picture on the back wall
		B.call(Color(["#6a8aa0", "#c89a5a", "#7a9a6a", "#b86a5a", "#2a2622"][int(h.call(10) * 5)]), [x - .35, x + .35, y, y + .5, 0, .03])
	if kind == "kitchen":
		var fr := Color(["#f2f0ea", "#e8e2d0", "#8a9a8a", "#c8b090", "#5a6a78"][int(h.call(2) * 5)])
		var top := Color(["#3a3a3a", "#b8a888", "#d8d4cc", "#6a5a48"][int(h.call(3) * 4)])
		var x0 := -w / 2
		var x1 := minf(w / 2, x0 + 3.2)
		if tall and x1 - x0 > 1.6:  # fridge at the end of the run
			B.call(Color("#ecece8"), [x1 - .6, x1, .01, 1.85, 0, .62])
			x1 -= .62
		B.call(fr, [x0, x1, .01, .86, 0, .58])
		B.call(top, [x0, x1, .86, .9, 0, .62])
		if tall: B.call(fr, [x0, x1, 1.45, 2.15, 0, .34])  # wall cupboards
		if d > 2.2:  # table and chairs
			var tz := minf(.62 + (d - .62) / 2 + .2, d - .7)
			var tx := 0.0
			B.call(wood, [tx - .6, tx + .6, .72, .76, tz - .4, tz + .4])
			B.call(wood * Color(.85, .85, .85), [tx - .06, tx + .06, .01, .72, tz - .06, tz + .06])  # one pedestal: four legs cost four boxes
			var ch := wood.lightened(.15) if h.call(4) < .5 else Color("#e8e4da")
			for sd in ([-1.0, 1.0] if w > 2.5 else [-1.0]):  # at the table's ends, side-on to the window, not their backs to it
				var chx: float = tx + sd * .82
				B.call(ch, [chx - .2, chx + .2, .44, .48, tz - .2, tz + .2])
				B.call(ch, [chx + sd * .18 - .02, chx + sd * .18 + .02, .01, .92, tz - .2, tz + .2])  # back and back legs in one
			B.call(Color("#2a2a2a"), [tx - .005, tx + .005, 1.95, FH - .02, tz - .005, tz + .005])  # pendant over the table
			S.call(Color(["#e8e0c8", "#3a4a3a", "#c84a3a", "#f0ece4"][int(h.call(5) * 4)]), [tx - .2, tx + .2, 1.78, 1.95, tz - .2, tz + .2])
		else: ceiling.call(false)
	elif kind == "living":
		var sc := Color(["#5a6a7a", "#7a4a3a", "#6a7a5a", "#8a8070", "#3e4a5a", "#b0a08a"][int(h.call(2) * 6)])
		var sw := minf(2.2, w - .8)
		if sw > 1.2:
			B.call(sc, [-sw / 2, sw / 2, .01, .44, .02, .9])
			B.call(sc * Color(.9, .9, .9), [-sw / 2, sw / 2, .44, .86, .02, .24])
			for ax in [-sw / 2, sw / 2 - .16]: B.call(sc * Color(.95, .95, .95), [ax, ax + .16, .44, .64, .02, .9])
			art.call(0.0, 1.35)
		var rz := minf(2.6, d - .3)
		if rz > 1.4:
			B.call(Color(["#c8b8a0", "#8a4a3a", "#5a6a7a", "#e0d8c8", "#6a7a5a"][int(h.call(3) * 5)]), [-1.1, 1.1, .01, .02, 1.0, rz])  # rug
			B.call(wood, [-.55, .55, .01, .44, 1.25, minf(1.85, rz - .1)])  # coffee table
		if w > 3.4 and rz > 1.8:  # an armchair at the side, turned to the room
			var ax2 := sw / 2 + .45
			B.call(sc.lerp(Color("#c8b8a0"), .5), [ax2, ax2 + .8, .1, .44, 1.2, 2.0])
			B.call(sc.lerp(Color("#c8b8a0"), .5) * Color(.9, .9, .9), [ax2 + .62, ax2 + .8, .44, .95, 1.2, 2.0])
		if sw > 1.2:  # floor lamp by the sofa
			var lx := -sw / 2 - .3
			B.call(Color("#2a2a2a"), [lx - .015, lx + .015, .01, 1.45, .25, .28])
			S.call(Color("#ece2c8"), [lx - .2, lx + .2, 1.4, 1.7, .07, .47])
		ceiling.call(true)
		if tall and w - sw > 2.0:  # bookcase on the back wall
			var bx := sw / 2 + .15
			var bc := Color("#e8e4da") if h.call(6) < .5 else wood
			B.call(bc, [bx, bx + .8, .01, 2.0, 0, .32])
			B.call(Color(["#7a3a2a", "#3a4a5a", "#5a6a3a", "#8a7050", "#4a4440"][int(h.call(11) * 5)]), [bx + .04, bx + .76, .1, 1.9, .3, .33])  # the books, as one face
	else:  # bedroom
		var bw := 1.6 if w >= 2.8 else .9
		var bx := 0.0 if w >= 3.4 or bw < 1.0 else -w / 2 + bw / 2 + .5
		if d < 2.3: return
		B.call(wood, [bx - bw / 2, bx + bw / 2, .01, .3, .06, 2.06])
		B.call(wood, [bx - bw / 2, bx + bw / 2, .01, 1.0, 0, .06])  # headboard
		B.call(Color("#f2f0ea"), [bx - bw / 2 + .03, bx + bw / 2 - .03, .3, .48, .08, 2.04])
		B.call(Color(["#c8d0d8", "#e0d0b0", "#a85a4a", "#e8e4dc", "#7a8a9a", "#d8b8b0"][int(h.call(2) * 6)]), [bx - bw / 2, bx + bw / 2, .48, .56, .62, 2.1])
		B.call(Color("#f6f4ee"), [bx - bw / 2 + .1, bx + bw / 2 - .1, .48, .62, .12, .5])  # pillows
		for sd in [-1.0, 1.0]:  # bedside tables and lamps
			var nx: float = bx + sd * (bw / 2 + .28)
			if absf(nx) + .25 > w / 2: continue
			B.call(wood, [nx - .23, nx + .23, .01, .5, 0, .4])
			S.call(Color(["#f0e6d0", "#e8d8b0", "#c8b8a0"][int(h.call(3) * 3)]), [nx - .12, nx + .12, .5, .78, .08, .32])  # a lamp
		art.call(bx, 1.2)
		ceiling.call(false)
		var free := w / 2 - (absf(bx) + bw / 2 + .6)
		if tall and free > 1.0:  # wardrobe
			var wx := w / 2 - 1.0 if bx <= 0 else -w / 2
			B.call(Color("#ecebe6") if h.call(4) < .6 else wood, [wx, wx + 1.0, .01, 2.1, 0, .6])


# ---------- building archetypes for named places (Experiment, D-008) ----------
# A shop, pharmacy, filling station, pizzeria or school that OSM names gets the look such a building has in a Swedish town, picked from a few variants by
# place (_hash, never the random stream), so the generator needs no hand-modelled building: a big supermarket is concrete panels or corrugated sheet,
# a small-town pharmacy or corner shop is brick, a school brick or yellow plaster. Only facade, roof colour and a parapet band: the shape stays the
# footprint's own. [facade colour, facade class, roof colour, parapet band colour (flat roofs)]
const ARCH := {
	store = [["#c9b894", "plaster", "#55433b", "#e7dfca"], ["#914e39", "brick", "#473733", "#e2daca"]],
	grocery_big = [["#b9b7ae", "plaster", "#55585c", "#c8202a"], ["#8e969c", "wood", "#4a4e52", "#2a5aa0"], ["#a8a498", "plaster", "#5a5c5e", "#2e7a44"]],
	grocery = [["#8c4a3a", "brick", "#3a3a40", "#e8e4da"], ["#9a6048", "brick", "#4a2e2c", "#e8e4da"], ["#7a4034", "brick", "#2e3236", "#d8c070"]],
	pharmacy = [["#8c4a3a", "brick", "#3a3a40", "#2e5a3e"], ["#a06a4c", "brick", "#56443a", "#2e5a3e"]],
	fuel = [["#e4e0d4", "plaster", "#6a6e72", "#c8202a"], ["#d8d8d4", "plaster", "#4a4e52", "#2a5aa0"], ["#c8c4b8", "plaster", "#6a3a30", "#d8a020"]],
	food = [["#d6b24e", "plaster", "#4a2e2c", "#c8202a"], ["#8c4a3a", "brick", "#3a3a40", "#e8e4da"], ["#a83a30", "wood", "#2e3236", "#e8e4da"]],
	school = [["#8c4a3a", "brick", "#4a4e52", "#e8e4da"], ["#d8bc6a", "plaster", "#6a3a30", "#e8e4da"], ["#a8523c", "brick", "#3a3a40", "#d8d4c8"]],
	kindergarten = [["#a83a30", "wood", "#2e3236", "#e8e4da"], ["#d8bc6a", "wood", "#4a2e2c", "#e8e4da"]],
	fire = [["#9a3a2e", "brick", "#3a3a40", "#e8e4da", "#b8261f"], ["#c8c0a8", "plaster", "#6a3a30", "#b8261f", "#b8261f"]],
	care = [["#d8d4c8", "plaster", "#5a5c5e", "#2e5a3e"], ["#a8603f", "brick", "#3a3a40", "#e8e4da"], ["#c9b88a", "plaster", "#6a3a30", "#3a5a8a"]],
	civic = [["#c8b48a", "plaster", "#5a3a30", "#e8e4da"], ["#8c4a3a", "brick", "#3a3a40", "#e8e4da"], ["#d8d4c8", "plaster", "#4a4e52", "#3a5a8a"]],
	library = [["#8c4a3a", "brick", "#3a3a40", "#e8e4da"], ["#d8d4c8", "plaster", "#5a5c5e", "#6a3a30"]],
	hotel = [["#d8d4c8", "plaster", "#6a3a30", "#e8e4da"], ["#8c4a3a", "brick", "#3a3a40", "#e8e4da"], ["#c8b080", "wood", "#4a2e2c", "#e8e4da"]],
	carwash = [["#b8b8b4", "plaster", "#55585c", "#2a5aa0", "#2a2e32"], ["#a8a498", "plaster", "#4a4e52", "#c8202a", "#2a2e32"]],
	sports = [["#8e969c", "wood", "#4a4e52", "#2a5aa0"], ["#b9b7ae", "plaster", "#55585c", "#2e7a44"]],
}
const GLASS_KIND := {food = 1, pharmacy = 2, grocery = 3, grocery_big = 3, fuel = 4, library = 6}  # the shop glass shader's interior (world.gdshader); 0 is a general shop
const ONE_STOREY := ["fuel", "grocery_big", "grocery", "food", "carwash", "sports"]
const SHOPFRONT := ["store", "fuel", "grocery_big", "grocery", "food", "pharmacy", "library"]
const SHOPS := ["store", "fuel", "grocery_big", "grocery", "food", "pharmacy"]  # what counts as a shop for doors, plinth and roof edge (#70)
# a chain's colour (the parapet, blade sign and canopy)
func _chain_col(name: String) -> String:
	var c := Signs.chain_of(name)
	return "" if c.is_empty() else c[1]


const CHAIN_FUEL := "circle k|okq8|preem|shell|st1|qstar|ingo|tanka|oil"
const CHAIN_FOOD := "direkten| ica | coop | hemk| willys|city gross|lidl|netto|maxi|konsum|livs|mataffär|matbutik|supermarket"


func _archetype_of(kind: String, name: String) -> String:
	var n := name.to_lower()
	if kind == "fuel" or (kind == "shop" and _has_word(n, CHAIN_FUEL)): return "fuel"
	if kind == "pharmacy" or n.begins_with("apotek"): return "pharmacy"
	if kind == "school": return "school"
	if kind == "kindergarten": return "kindergarten"
	if kind == "fire_station": return "fire"
	if kind == "clinic" or kind == "doctors" or kind == "dentist" or kind == "hospital": return "care"
	if kind == "library": return "library"
	if kind in ["community_centre", "bank", "post_office", "police", "townhall", "courthouse"] or (kind == "information" and n.contains("kommun")): return "civic"
	if kind == "hotel" or kind == "hostel" or kind == "guest_house": return "hotel"
	if kind == "car_wash": return "carwash"
	if kind != "shop" and _has_word(n, "simhall|idrottshall|sporthall|badhus|sportcentrum"): return "sports"
	if kind == "shop" and _has_word(n, "systembolaget|pressbyr|posten|sportringen|intersport"): return "store"
	if kind == "fast_food" or kind == "restaurant" or kind == "cafe" or n.contains("pizz"): return "food"
	if kind == "shop" and _has_word(" " + n + " ", CHAIN_FOOD): return "grocery"
	if kind == "shop" and not n.is_empty(): return "store"
	return ""


func _has_word(n: String, alts: String) -> bool:
	for a in alts.split("|"): if n.contains(a): return true
	return false


# Each named place's building: the one whose footprint holds its point, else the nearest within 4 m (a filling station's point, 12 m: it stands on the
# forecourt). One building per place, so a house beside a petrol pump is not taken for the station. -> {index in B: archetype}
func _match_pois(B: Array) -> Dictionary:
	var res := {}
	var polys := []
	for e in B: polys.append(pts(e[1]))
	for q in poi:
		var k := _archetype_of(q[0], q[1])
		if k == "": continue
		var at := Vector2(q[2], q[3])
		var best := -1
		var bd := 12.0 if k == "fuel" else 4.0
		for i in polys.size():
			var poly: PackedVector2Array = polys[i]
			if poly.size() < 4: continue
			if in_poly(at, poly): best = i; break
			for j in poly.size():
				var d := seg_dist(at, poly[j], poly[(j + 1) % poly.size()])
				if d < bd: bd = d; best = i
		if best >= 0 and (not res.has(best) or (res[best][0] == "store" and k != "store")): res[best] = [k, q[1], q[0]]
	return res


func _out(poly: PackedVector2Array, i: int) -> Vector2:  # the outward normal of edge i
	var a := poly[i]
	var b := poly[(i + 1) % poly.size()]
	var n := Vector2(b.y - a.y, a.x - b.x).normalized()
	return -n if in_poly((a + b) / 2 + n * .05, poly) else n  # a close look: half a metre out can be inside another wing


func _buildings(D: Dictionary) -> void:
	region_plan = Region.plan(String(D.get("area", {}).get("name", "")).to_lower())
	var B: Array = D.b
	var looks := Region.looks(self, D)
	var no_region: bool = looks.all(func(l: Dictionary) -> bool: return l.is_empty())
	var poi_of := _match_pois(B)
	var raw := B.map(func(e: Array) -> PackedVector2Array: return pts(e[1]))  # every footprint, as moved so far
	for p: PackedVector2Array in raw:
		var r := Rect2(p[0], Vector2.ZERO)
		for q in p: r = r.expand(q)
		for c in _cells(r): foot_grid.get_or_add(c, []).append(p)
	var big_re := RegEx.create_from_string("industrial|retail|supermarket|commercial|school")
	for bi in B.size():
		var e: Array = B[bi]
		open_wins.clear()
		var hand: Dictionary = e[4] if e.size() > 4 else {}
		var mapped: Array = hand.get("raw", e[1])  # a house turned round keeps its looks: they follow from where it stood on the map
		here(mapped[0][0], mapped[0][1], 1)
		var type: String = e[0]
		var poly := pts(e[1])
		if poly.size() > 1 and poly[0] == poly[poly.size() - 1]: poly.remove_at(poly.size() - 1)
		if type in ["roof", "carport"] and poly.size() > 2 and hand.is_empty():
			if not D.poi.any(func(q: Array) -> bool: return _archetype_of(q[0], q[1]) == "fuel" and _centre(poly).distance_to(Vector2(q[2], q[3])) < 40.0): _open_roof(poly)  # a filling station gets its own (_fuel_canopies)
			raw[bi] = PackedVector2Array()
			continue
		poly = _clear_of_roads(_off_road(poly, bi, raw))
		raw[bi] = poly
		if poly.size() < 3: continue
		var A := area(poly)
		out.solids.append(poly)
		var own: RefCounted = churches if churches.at.has(bi) else landmarks if landmarks.at.has(bi) else null
		if own: own.mark()
		var pm: Array = poi_of.get(bi, ["", "", ""])
		if pm[0] == "store" and (A < 30 or type in ["shed", "garage"] or looks[bi].get("kind", "") in ["shed", "barn"]): pm = ["", "", ""]
		var look: Dictionary = looks[bi] if pm[0] == "" else {}  # what the region and the block's age make of an untyped house (Region)
		var outhouse: bool = look.get("known", false) and (look.kind in ["shed", "barn"] or look.has("museum"))  # it stands on its house's plot: no fence, drive or letter box of its own
		solid_look.append(look)
		solid_edit.append(hand)
		solid_kind.append("industrial" if type == "industrial" else "" if outhouse or (churches.at.has(bi) and not churches.at[bi].free) else "house" if A >= 25 and A <= 300 and type in ["yes", "house", "detached", "residential", "semidetached_house", "farm"] else "")
		var r := Rect2(poly[0], Vector2.ZERO)
		for q in poly: r = r.expand(q)
		for c in _cells(r.grow(3)):  # grown so near_building(.., d <= 2) finds it from neighbouring cells
			if not solid_grid.has(c): solid_grid[c] = []
			solid_grid[c].append(out.solids.size() - 1)
		var big := A > 380 or big_re.search(type) != null
		var church := type == "church"
		var works := type == "industrial"  # OSM's type, or LOCAL knowledge in build_world.py
		var fh: Array = ["#d8d4c8", "plaster"] if church else (pick([["#8c5040", "brick"], ["#a8a49a", "plaster"], ["#7c8c98", "plaster"]]) if big else pick(FAC))
		var hall: Dictionary = halls.add(out.solids.size() - 1, poly, e[3] if e.size() > 3 else "") if works else {}
		if works: fh = [hall.col, hall.cls]  # after pick() so the random sequence stays
		var plain: bool = look.get("kind", "house") == "house"
		var flats: bool = look.get("kind", "") == "flats"
		var barn: bool = look.get("kind", "") == "barn"
		var shed: bool = look.get("kind", "") == "shed"
		if barn: fh = Region.facade(look, 0.0)
		elif not look.is_empty() and (flats or shed or not big):
			fh = Region.facade(look, _hash(look.x, look.z, 46))
			if shed and fh[1] != "wood": fh = ["#6a4a34", "wood"]  # a brick house's garage is brown boards
		var painted := hand.has("paint")  # by hand (edits.gd): wins over the region's, the shop's and the house type's own colours
		if painted: fh = hand.paint
		var fc := {col = vary(fh[0]), cls = fh[1], bare = barn or shed}
		var lo := INF
		var hi := -INF
		for q in poly:
			lo = minf(lo, height(q.x, q.y))
			hi = maxf(hi, height(q.x, q.y))
		for way in D.r:
			if not broad(way) or seg_dist(_centre(poly), pts(way[1])[0], pts(way[1])[-1]) > way[7] / 2: continue
			lo = _deck(pts(way[1]), .15).call(_centre(poly))  # it stands on the bridge
			hi = lo + .05
		fc.y = hi  # the floor sits at the highest ground; the downhill side shows foundation
		fc.low = lo - .3
		fc.plinth = {"wood": .45, "plaster": .4}.get(fh[1], 0.0)  # visible plinth above the floor level, as 04's shader drew it
		fc.found = fc.col.lerp(Color(.36, .36, .36), .75) if fh[1] == "wood" else fc.col * Color(.7, .7, .7)
		var levels: int = e[2] if e.size() > 2 else 0
		var by := hi
		var roof := vary(pick(["#3a3a40", "#4a2e2c", "#2e3236", "#56443a", "#6a3a30"]))
		fc.trim = Color("#e8e4da") if fh[1] == "wood" and fh[0] != "#d6d2c6" else Color("#3a3a3c")
		fc.door = vary(pick(["#5a3a2a", "#2e3a48", "#6a5a3a", "#3a4a3a"]))
		var cx := 0.0
		var cz := 0.0
		for q in poly:
			cx += q.x / poly.size()
			cz += q.y / poly.size()
		var hx := cx  # what its looks are drawn from: where it stood on the map, for a house turned or moved by hand
		var hz := cz
		if hand.has("raw"):
			var was := pts(mapped).slice(0, -1)
			hx = 0.0
			hz = 0.0
			for q in was:
				hx += q.x / was.size()
				hz += q.y / was.size()
		fc.x = hx
		fc.z = hz
		var arche: String = pm[0] if not church and not works else ""
		if type == "supermarket" and arche in ["", "store"]: arche = "grocery"
		if arche == "grocery" and A > 700: arche = "grocery_big"
		if arche != "":
			var av: Array = ARCH[arche][int(_hash(hx, hz, 40) * ARCH[arche].size())]
			fc.col = _offset_l(Color(av[0]), (_hash(hx, hz, 41) - .5) * .06); fc.cls = av[1]; fc.plinth = .2 if av[1] != "wood" else .45
			var bandc := Color(av[3])
			var chain := _chain_col(pm[1])
			if chain != "" and arche in ["fuel", "grocery", "grocery_big", "pharmacy", "food"]: bandc = Color(chain)
			fc.found = fc.col * Color(.7, .7, .7); fc.trim = bandc if A > 380 else Color("#e8e4da"); fc.band = bandc; fc.mexi = false
			fc.gk = GLASS_KIND.get(arche, 0)
			fc.shop_name = pm[1]
			if arche == "store" and Signs.trade_of(pm[1]) == "flower": fc.gk = 5
			if arche == "hotel" and pm[2] == "hotel" and not own and A >= 60: fc.hotel = true
			fc.doorc = Color(av[4]) if av.size() > 4 else Color("#b8261f")
			roof = Color(av[2])
			if painted: fc.col = Color(fh[0]); fc.cls = fh[1]; fc.found = fc.col * Color(.7, .7, .7)
		if not look.is_empty() and (barn or shed or flats or not big):
			var kr := _hash(look.x, look.z, 30)
			var metal: bool = _hash(hx, hz, 30) < look.region.barn_metal if barn else kr >= look.region.black[look.age]
			roof = Color("#8a3c2c") if barn or kr < look.region.tile[look.age] else Color("#2e3034")
			if metal: roof = Color(["#5c6166", "#70757a", "#7a2e28"][int(_hash(look.x, look.z, 32) * 3)])
			roof = _offset_l(roof, (_hash(hx, hz, 31) - .5) * .08)
			if metal: roof.a = .5  # world.gdshader: sheet metal
			if look.age == Region.MID and plain: fc.plinth = .75  # a raised basement
		var display: bool = arche in SHOPFRONT and own == null and A >= 30
		var shop_wall := _front(poly, hand, false, true) if display else -1
		if flats and look.age != Region.LATE and not own and A >= 60 and levels != 1: fc.rental = true
		if poly.size() == 4 and not big:  # gabled house on the footprint's long axis
			var p0 := poly[0]
			var p1 := poly[1]
			var p2 := poly[2]
			var p3 := poly[3]
			var L0 := p0.distance_to(p1)
			var L1 := p1.distance_to(p2)
			var L2 := p2.distance_to(p3)
			var L3 := p3.distance_to(p0)
			var along0 := L0 + L2 >= L1 + L3
			var ev := (p1 - p0) if along0 else (p2 - p1)
			var u := ev.normalized()
			var v := Vector2(-u.y, u.x)
			# the door goes on the -v side: turn the house so that is the long wall by the street, or the wall chosen by hand (which may be a gable)
			var fi := -1 if church else shop_wall if shop_wall >= 0 else _front(poly, hand, true)
			var gable := 0.0  # -1 or 1: the door is in the gable at that end
			if fi >= 0:
				var nf := _out(poly, fi)
				if absf(nf.dot(v)) < .7: gable = signf(nf.dot(u))
				elif nf.dot(v) > 0: u = -u; v = -v
			var L := ((L0 + L2) if along0 else (L1 + L3)) / 2
			var W := ((L1 + L3) if along0 else (L0 + L2)) / 2
			var floors := 3 if church else (1 if A < 30 else (2 if A > 140 or rnd() < .35 else 1))
			if levels > 0: floors = levels
			var drawnf := floors
			var shop1g: bool = arche in ["fuel", "grocery", "food", "carwash"] and levels == 0  # a kiosk or small shop is one storey; _wall still makes the draws of the floors above
			if not look.is_empty() and not barn and levels == 0 and (shed or (plain and look.age == Region.LATE and L < 2.2 * W and _hash(hx, hz, 47) < .8)):
				floors = 1
				fc.floors = 1
			if region_plan.has("storeys") and plain and levels == 0 and A >= 60 and look.get("kind", "") == "house" and look.age == Region.OLD:
				var s := Region.storeys(region_plan, Vector2(hx, hz))
				floors = int(s)
				fc.floors = floors
				if s > floors: fc.knee = .9
			if shop1g: floors = 1
			var mexi: bool = not painted and arche == "" and not church and A >= 60 and floors == 1 and plain and _hash(hx, hz, 1) < (.3 if look.is_empty() else look.region.brick[look.age])  # 60s-70s yellow brick with brown woodwork and a flat roof; one storey only, as the window draws per floor would move the random stream
			if mexi:
				var yb := Color("#e2cf8e").lerp(Color("#cdb06a"), _hash(hx, hz, 2))
				fc.col = yb
				fc.cls = "brick"
				fc.plinth = 0.0
				fc.found = yb * Color(.7, .7, .7)
				fc.trim = Color("#5a3b27")
				fc.door = Color("#4a2e1e")
				fc.mexi = true
				roof = Color("#3e4044")
			var h: float = floors * FH + fc.get("knee", 0.0)
			var rise: float = W / 2 * (1.25 if church else (.45 if A < 30 else .72 if look.is_empty() else Region.RISE[look.age]))
			# more Swedish types, all from the position hash: a long terrace of units, the brown 70s box with a mono-pitch roof, a 1.5-storey with a gable dormer
			var radhus: bool = arche == "" and not mexi and not church and (look.get("kind", "") == "row" or (plain and not look.get("known", false) and A >= 110 and L >= 2.2 * W))
			if radhus: gable = 0.0
			var box70: bool = not painted and arche == "" and not mexi and not radhus and not church and floors == 1 and A >= 60 and A <= 170 and plain and _hash(hx, hz, 5) < (.25 if look.is_empty() else look.region.box[look.age])
			var fronte: bool = arche == "" and not mexi and not radhus and not box70 and not church and floors == 1 and W >= 6.5 and plain and _hash(hx, hz, 6) < (.2 if look.is_empty() else Region.DORMER[look.age])
			var villa := HouseRoof.GABLE
			if e.size() > 3 and e[3] == "villa" and look.get("kind", "") == "house" and not (mexi or box70 or fronte or radhus or church) and own == null:
				villa = HouseRoof.villa(look.age, L, W, floors, fc.cls == "wood", _hash(hx, hz, 162))
				fc.villa = villa
				if villa == HouseRoof.HIP: rise = W * .17
				if villa == HouseRoof.LOW:
					rise = W * .14
					if not painted: fc.frame = Color("#593e2c")
			if box70:
				rise = 1.3
				fc.col = Color("#6a4a34").lerp(Color("#7e5c40"), _hash(hx, hz, 2))
				fc.cls = "wood"
				fc.plinth = .45
				fc.found = fc.col.lerp(Color(.36, .36, .36), .75)
				fc.trim = Color("#e2d8c0")
				fc.door = Color("#2e3a48")
			# the older wooden house, by place: horizontal boards on some (rarely on the red ones), window frames in green, blue or
			# brown on some, its roof red tile, black tile or sheet metal, and on some a gabled porch roof (farstukvist) over the door
			var trad: bool = arche == "" and not mexi and not box70 and not radhus and not church and fh[1] == "wood" and fh[0] != "#78a6dc"
			var kvist: bool = trad and plain and not fc.has("hotel") and villa != HouseRoof.HIP and _hash(hx, hz, 26) < (.45 if look.is_empty() else Region.PORCH[look.age])
			if trad:
				if _hash(hx, hz, 27) < (.1 if fh[0] == "#8a3a30" else .45): fc.col.a = .5  # world.gdshader: horizontal boards
				if fh[0] != "#8a3a30" and _hash(hx, hz, 28) < .35: fc.frame = Color(["#3e5a46", "#3a4e66", "#6a3a2a"][int(_hash(hx, hz, 29) * 3)])
				var rk := _hash(hx, hz, 30)
				var rl := (_hash(hx, hz, 31) - .5) * .08
				if not look.is_empty(): pass  # the region's roof, above
				elif rk < .35: roof = _offset_l(Color("#8a3c2c"), rl)  # red tile
				elif rk < .6: roof = _offset_l(Color("#2e3034"), rl)  # black tile
				elif rk < .85:  # sheet metal (alpha .5, world.gdshader): black, red or grey
					roof = _offset_l(Color(["#2a2d32", "#7a2e28", "#70757a"][int(_hash(hx, hz, 32) * 3)]), rl)
					roof.a = .5
			if not church:
				roof.a -= .2 * _shabby(hx, hz)  # world.gdshader reads it off: tile 1 .. .8, sheet metal .5 .. .3
				if arche == "": fc.col = _weathered(fc.col, _shabby(hx, hz))  # a chain keeps its shop painted
			var o := HouseRoof.EAVE
			var P := func(s: float, t: float, y: float) -> Vector3: return Vector3(cx + u.x * s + v.x * t, y + by, cz + u.y * s + v.y * t)
			var G2 := func(s: float, t: float) -> Vector2: return Vector2(cx + u.x * s + v.x * t, cz + u.y * s + v.y * t)
			var hl := L / 2
			var hw := W / 2
			var win := A >= 30
			var shopfront := shop_wall >= 0 and (W if gable != 0.0 else L) >= 4.0
			var bd := arche in ["fire", "carwash"]  # big doors on the street-facing long walls
			var sf0 := shopfront and gable == 0.0
			var bd0 := bd and in_street(G2.call(0, -hw) - v * 6.0, 14.0)
			var bd1 := bd and in_street(G2.call(0, hw) + v * 6.0, 14.0)
			_wall(G2.call(-hl, -hw), G2.call(hl, -hw), drawnf, fc, win, cx, cz, win and gable == 0.0, sf0, shop1g, bd0)  # the door bay draws no window and no random number, so a terrace keeps it and covers it below
			_wall(G2.call(hl, hw), G2.call(-hl, hw), drawnf, fc, win, cx, cz, false, false, shop1g, bd1)
			_wall(G2.call(hl, -hw), G2.call(hl, hw), drawnf, fc, win and (W > 5 or gable > 0), cx, cz, gable > 0, shopfront and gable > 0, shop1g)
			_wall(G2.call(-hl, hw), G2.call(-hl, -hw), drawnf, fc, win and (W > 5 or gable < 0), cx, cz, gable < 0, shopfront and gable < 0, shop1g)
			if win and not fc.bare: _rooms([G2.call(-hl, -hw), G2.call(hl, -hw), G2.call(hl, hw), G2.call(-hl, hw)], by, cx, cz)
			if box70:  # the gable ends of a mono-pitch roof are right triangles
				for s in [-hl, hl]: tri(CLS[fc.cls], fc.col, [P.call(s, -hw, h), P.call(s, hw, h), P.call(s, hw, h + rise)])
				quad(CLS[fc.cls], fc.col, P.call(-hl, hw, h), P.call(hl, hw, h), P.call(hl, hw, h + rise), P.call(-hl, hw, h + rise))
			elif not mexi and villa == HouseRoof.GABLE:
				for s in [-hl, hl]: tri(CLS[fh[1]], fc.col, [P.call(s, -hw, h), P.call(s, hw, h), P.call(s, 0, h + rise)])
			if win:  # chimney
				var cs := (rnd() - .5) * L * .5
				var c0 := .32
				var y0 := h if villa == HouseRoof.HIP else h + rise * .5
				var y1 := h + rise + .9
				var br := vary("#7a4a3a")
				if not fc.bare: out.chimneys.append(P.call(cs, 0, y1))  # smoke.gd
				if not fc.bare: for pr in [[[-c0, -c0], [c0, -c0]], [[c0, -c0], [c0, c0]], [[c0, c0], [-c0, c0]], [[-c0, c0], [-c0, -c0]]]:
					quad(BRICK, br, P.call(cs + pr[0][0], pr[0][1], y0), P.call(cs + pr[1][0], pr[1][1], y0), P.call(cs + pr[1][0], pr[1][1], y1), P.call(cs + pr[0][0], pr[0][1], y1))
			var edge := h - (.05 if box70 else o * .7)
			if villa != HouseRoof.GABLE:
				edge = HouseRoof.villa_roof(self, villa, P, hl, hw, h, rise, fc, roof)
			elif mexi:  # a flat roof slab with a deep brown fascia
				var ov := .55
				var ra := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(cx, by, cz))
				_box(SOLID, fc.trim, ra, [-hl - ov, hl + ov, h, h + .3, -hw - ov, hw + ov])
				quad(ROOF, roof, P.call(-hl - ov + .1, -hw - ov + .1, h + .31), P.call(hl + ov - .1, -hw - ov + .1, h + .31), P.call(hl + ov - .1, hw + ov - .1, h + .31), P.call(-hl - ov + .1, hw + ov - .1, h + .31))
			elif box70:
				quad(ROOF, roof, P.call(-hl - .4, -hw - .5, h - .05), P.call(hl + .4, -hw - .5, h - .05), P.call(hl + .4, hw + .5, h + rise + .1), P.call(-hl - .4, hw + .5, h + rise + .1))
				quad(SOLID, fc.trim, P.call(-hl - .4, -hw - .5, h - .05), P.call(hl + .4, -hw - .5, h - .05), P.call(hl + .4, -hw - .5, h - .27), P.call(-hl - .4, -hw - .5, h - .27))
				quad(SOLID, fc.trim, P.call(-hl - .4, hw + .5, h + rise + .1), P.call(hl + .4, hw + .5, h + rise + .1), P.call(hl + .4, hw + .5, h + rise - .12), P.call(-hl - .4, hw + .5, h + rise - .12))
			else:
				for sd in [-1, 1]:
					quad(ROOF, roof, P.call(-hl - .3, sd * (hw + o), h - o * .7), P.call(hl + .3, sd * (hw + o), h - o * .7), P.call(hl + .3, 0, h + rise), P.call(-hl - .3, 0, h + rise))
				for s in [-hl - .3, hl + .3]:  # barge boards along the gable edges
					for sd in [-1, 1]:
						var r0: Vector3 = P.call(s, sd * (hw + o), h - o * .7)
						var r1: Vector3 = P.call(s, 0, h + rise)
						quad(SOLID, fc.trim if fh[1] != "wood" else Color("#e8e4da"), r0, r1, r1 - Vector3(0, .16, 0), r0 - Vector3(0, .16, 0))
			if fc.has("knee") and villa != HouseRoof.BROKEN:  # the half storey's window in each gable
				for sg in [-1.0, 1.0]:
					var x: float = sg * hl
					quad(SOLID, fc.get("frame", fc.trim), P.call(x + sg * .03, -.6, h - .1), P.call(x + sg * .03, .6, h - .1), P.call(x + sg * .03, .6, h + 1.0), P.call(x + sg * .03, -.6, h + 1.0))
					quad(WIN, Color(CURTAINS[int(_hash(hx, hz, 37) * CURTAINS.size())], _hash(hx + sg, hz, 8)), P.call(x + sg * .05, -.5, h - .02), P.call(x + sg * .05, .5, h - .02), P.call(x + sg * .05, .5, h + .92), P.call(x + sg * .05, -.5, h + .92))
			if A >= 15 and not mexi and not church and not churches.at.has(bi):
				var over := o if villa != HouseRoof.GABLE else .4 if box70 else .3
				for sd in [-1.0] if box70 else [-1.0, 1.0]:
					Gutters.add(self, P.call(0, sd * hw, edge), u, v * sd, .5 if box70 else o, hl + over, [-hl, hl], fc, look)
					if villa == HouseRoof.HIP: Gutters.add(self, P.call(sd * hl, 0, edge), v, u * sd, o, hw + o, [], fc, look)
			if fronte and win:  # a gable dormer on the door side, flush with the wall
				var s0 := (_hash(hx, hz, 7) - .5) * L * .3
				var fw := 1.25
				var ya := h + 1.5
				var kk := (rise + o * .7) / (hw + o)
				var tm := hw + o - (ya - (h - o * .7)) / kk  # where the dormer ridge meets the main roof
				var te := hw + o - o * .7 / kk  # and where its eave does
				tri(CLS[fc.cls], fc.col, [P.call(s0 - fw, -hw, h), P.call(s0 + fw, -hw, h), P.call(s0, -hw, ya)])
				for sg in [-1.0, 1.0]: quad(ROOF, roof, P.call(s0 + sg * fw, -hw - .05, h), P.call(s0, -hw - .05, ya + .04), P.call(s0, -tm, ya + .04), P.call(s0 + sg * fw, -te, h))
				quad(SOLID, fc.trim, P.call(s0 - .5, -hw - .03, h + .25), P.call(s0 + .5, -hw - .03, h + .25), P.call(s0 + .5, -hw - .03, h + 1.05), P.call(s0 - .5, -hw - .03, h + 1.05))
				quad(WIN, Color(CURTAINS[int(_hash(hx, hz, 37) * CURTAINS.size())], _hash(hx, hz, 8)), P.call(s0 - .4, -hw - .05, h + .33), P.call(s0 + .4, -hw - .05, h + .33), P.call(s0 + .4, -hw - .05, h + .97), P.call(s0 - .4, -hw - .05, h + .97))
			var doors: Array = []
			if win and not church:
				var nb := maxi(1, roundi(L / 3))
				doors.append(-hl + (nb / 2 + .5) * L / nb)
			if radhus and win:  # every unit has its own colour, door and canopy
				var un := clampi(roundi(L / 5.5), 2, 8)
				var ul := L / un
				var pal := ["#8a3a30", "#cbb882", "#d6d2c6", "#7c8c98", "#b58a4c"]
				var rot := int(_hash(hx, hz, 9) * 5)
				doors.clear()
				for k in un:
					var sa := -hl + k * ul
					for sd in [-1.0, 1.0]:
						var tt: float = sd * (hw + .015)
						if not painted: quad(WOOD, Color(pal[(k + rot) % 5]), P.call(sa, tt, .45), P.call(sa + ul, tt, .45), P.call(sa + ul, tt, h), P.call(sa, tt, h))
					if k > 0: _box(SOLID, fc.trim, Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(cx, by, cz)), [sa - .06, sa + .06, 0, h, -hw - .15, hw + .15])
					doors.append(sa + ul / 2)
				var sd0 := -hl + (maxi(1, roundi(L / 3)) / 2 + .5) * L / maxi(1, roundi(L / 3))  # the door _wall drew: paint it over in its unit's colour
				var kd := clampi(int((sd0 + hl) / ul), 0, un - 1)
				quad(WOOD, Color(fh[0] if painted else pal[(kd + rot) % 5]), P.call(sd0 - .66, -hw - .06, .4), P.call(sd0 + .66, -hw - .06, .4), P.call(sd0 + .66, -hw - .06, 2.4), P.call(sd0 - .66, -hw - .06, 2.4))
			if gable != 0.0 and win:  # _wall's middle bay, counted from its own first corner
				var nw := maxi(1, roundi(W / 3))
				doors = [gable * (-hw + (nw / 2 + .5) * W / nw)]
			if shopfront: doors.clear()
			for s0 in doors:
				var dt := _porch(G2.call(s0, -hw) if gable == 0.0 else G2.call(gable * hl, s0), -v if gable == 0.0 else u * gable, by, fc)
				if kvist:  # its own little gable roof on the canopy, the ridge out from the wall, running into the main roof's eave
					var Q := func(x: float, y: float, z: float) -> Vector3: return dt * Vector3(x, y, z)
					for sx in [-1.0, 1.0]: quad(ROOF, roof, Q.call(sx * 1.12, 2.56, -.1), Q.call(sx * 1.12, 2.56, 1.32), Q.call(0, 3.25, 1.32), Q.call(0, 3.25, -.1))
					tri(CLS[fc.cls], fc.col, [Q.call(-.95, 2.6, 1.2), Q.call(.95, 2.6, 1.2), Q.call(0, 3.18, 1.2)])
					for sx in [-1.0, 1.0]: quad(SOLID, fc.trim, Q.call(sx * 1.12, 2.5, 1.33), Q.call(0, 3.2, 1.33), Q.call(0, 3.3, 1.33), Q.call(sx * 1.12, 2.6, 1.33))
				if radhus:
					_box(SOLID, fc.trim, dt, [-.55, .55, 0, 2.2, 0, .09])
					_box(SOLID, fc.door, dt, [-.45, .45, 0, 2.1, .09, .12])
			if win and not church and not shopfront and arche != "hotel" and not fc.has("rental"):
				if _hash(hx, hz, 3) < (.7 if mexi else .2):
					var sg := -1.0 if _hash(hx, hz, 4) < .5 else 1.0
					if gable != 0.0: sg = -gable
					var cp := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(cx, by, cz))
					var ends: Array = [G2.call(sg * (hl + 1.8), 0), G2.call(sg * (hl + 3.2), -hw + .5), G2.call(sg * (hl + 3.2), hw - .5)]
					var free := true
					for q in ends: free = free and not near_building(q.x, q.y, 0.0) and not near_road(q.x, q.y, 3.0) and not _wet(q.x, q.y)
					if free:
						var x0 := sg * hl
						var x1 := sg * (hl + 3.4)
						_box(SOLID, fc.trim, cp, [minf(x0, x1), maxf(x0, x1), 2.4, 2.55, -hw + .3, hw - .3])
						for pz in [-hw + .35, hw - .35]: _box(SOLID, fc.trim, cp, [x1 - .06, x1 + .06, 0, 2.4, pz - .06, pz + .06])
						var gq := [G2.call(sg * hl, -hw + .3), G2.call(sg * (hl + 3.4), -hw + .3), G2.call(sg * (hl + 3.4), hw - .3), G2.call(sg * hl, hw - .3)]
						_drape(PackedVector2Array(gq), GRAVEL, Color("#8a8478"), .04)
		else:  # flat-roofed block on the real footprint; a church on its real footprint is drawn by Churches
			var floors := (2 + (1 if rnd() < .4 else 0)) if big else 1
			if levels > 0: floors = levels
			var drawn := floors
			var shop1: bool = arche in ONE_STOREY and levels == 0  # a shop is one storey; _wall still makes the draws of the floors above
			if shed or (hall.get("low", false) and levels == 0): shop1 = true
			if shop1: floors = 1
			if arche == "grocery_big" and floors == 1 and shop_wall >= 0:
				fc.hall = true
				fc.knee = 1.35  # clear storey above the sliding doors
			var h: float = floors * FH + by + fc.get("knee", 0.0)
			# #70: a hall, a shop or a large untyped block reads as a building by a few working parts: a plinth in another tone, a door
			# (loading doors on a hall and a big shop) and an unbroken roof edge. The doors wait for the fences (_facade_doors).
			# a house or barn gets gable roofs by its parts (HouseRoof); where the place has no region, by OSM's type
			var pitched: bool = not church and ((not big or look.kind != "house" or look.known) if not look.is_empty() else no_region and arche == "" and not big and type in Region.HOUSE)
			if works: pitched = hall.gable
			var fk := "works" if works or barn else "shop" if arche in SHOPS or (arche == "" and type in ["retail", "supermarket"]) else "large" if arche == "" and not church and type == "yes" and A >= 250 and not shed and not flats else ""
			facade_on = fk != ""
			if facade_on:
				facades.append({i = out.solids.size() - 1, kind = fk, area = A, walls = [], front = false})
				fc.plinth = .6 if works else .5
				if not works: fc.found = fc.col.lerp(Color("#5e5c58"), .9 if barn else .6)  # concrete; a hall's sheet metal already stands on a dark band
			# a house of any other shape has a door too, on the wall by the street; halls, shops and large blocks get theirs in _facade_doors
			if not church and arche == "": fc.col = _weathered(fc.col, _shabby(hx, hz))
			var fw := -1 if church or works or barn or shed or fk != "" or arche in SHOPFRONT or A < 30 else _front(poly, hand, false, fc.has("hotel") or fc.has("rental"))
			for i in poly.size():  # sheet-metal halls: blank walls; a shop's street-facing walls get a shop front, a fire station's and car wash's big doors
				var mid := poly[i].lerp(poly[(i + 1) % poly.size()], .5)
				var street_side := in_street(mid + _out(poly, i) * 6.0, 14.0)
				var inside := mid - _out(poly, i)  # not the footprint's middle: from a wall in an L's notch that lies on the outside
				_wall(poly[i], poly[(i + 1) % poly.size()], drawn, fc, not (big and works), inside.x, inside.y, i == fw, i == shop_wall, shop1, arche in ["fire", "carwash"] and street_side)
				if i == fw:
					var a := poly[i]
					var b := poly[(i + 1) % poly.size()]
					var nw := maxi(1, roundi(a.distance_to(b) / 3))
					_porch(a.lerp(b, (nw / 2 + .5) / nw), _out(poly, i), by, fc)
				if facade_on and i == shop_wall: facades[-1].front = true  # its glazed door is the way in
			facade_on = false
			if not (big and works) and not barn and not shed: _rooms(poly, by, cx, cz)
			roof.a -= .2 * _shabby(hx, hz)
			if pitched:
				HouseRoof.draw(self, poly, h, fc, look, roof, Halls.STEEP[hall.kind] if works else .8 if barn else .72 if look.is_empty() else Region.RISE[look.age])
			else:
				if fc.has("band") and arche != "" and A > 150: _parapet(poly, h - .1, h + .55, {cls = "plaster", col = fc.band})  # a coloured parapet
				elif fk != "": _coping(poly, h, Color("#45484c"))
				var ix := Geometry2D.triangulate_polygon(poly)
				for k in range(0, ix.size(), 3):
					tri(ROOF, roof, [Vector3(poly[ix[k]].x, h, poly[ix[k]].y), Vector3(poly[ix[k + 1]].x, h, poly[ix[k + 1]].y), Vector3(poly[ix[k + 2]].x, h, poly[ix[k + 2]].y)])
		if own: own.replace(bi, poly, by, fc.low)


# A roof on posts, open all round: one walks and drives under it. It was built as a shed with four walls
func _open_roof(poly: PackedVector2Array) -> void:
	var y := -INF
	for q in poly: y = maxf(y, height(q.x, q.y))
	y += 4.6 if area(poly) > 90.0 or in_street(_centre(poly), 1.0, false, false, false) else 2.7
	var grey := Color("#6c7074")
	_parapet(poly, y, y + .35, {cls = "plaster", col = Color("#d6d6d2")})
	var ix := Geometry2D.triangulate_polygon(poly)
	for h: float in [y + .02, y + .3]:
		for k in range(0, ix.size(), 3): tri(ROOF, grey, range(3).map(func(j: int) -> Vector3: return Vector3(poly[ix[k + j]].x, h, poly[ix[k + j]].y)))
	for i in poly.size():
		var to := poly[(i + 1) % poly.size()]
		var n := maxi(1, roundi(poly[i].distance_to(to) / 7.0))
		for k in n:  # one at each corner, and every 7 m or so
			var q := poly[i].lerp(to, float(k) / n)
			q = q.move_toward(_centre(poly), .35)
			if (k == 0 and poly[i].distance_to(poly[i - 1]) < 1.5) or in_street(q, .4, false, false, false): continue
			var g := height(q.x, q.y)
			_box(SOLID, grey, Transform3D(Basis.IDENTITY, Vector3(q.x, g, q.y)), [-.08, .08, -.2, y - g + .1, -.08, .08])
			block(q, q, .12)


# The wall a house's door goes on: the one nearest the point chosen by hand, else the one closest to a street (a path counts less), longer ones
# first, and never one with another wall right in front of it. long_only: of a plain rectangle, one of the long sides
func _front(poly: PackedVector2Array, hand: Dictionary, long_only: bool, shop := false) -> int:
	var best := -1
	var cost := INF
	var longest := 0.0
	for i in poly.size(): longest = maxf(longest, poly[i].distance_to(poly[(i + 1) % poly.size()]))
	var ways := {}
	for c in _cells(Rect2(poly[0], Vector2.ZERO).grow(50)):
		for sg in seg_grid.get(c, []): ways[sg] = true
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var l := a.distance_to(b)
		if shop and l < 4.0: continue
		var d := 60.0
		if hand.has("front"):
			if l < 1.6: continue
			d = seg_dist(hand.front, a, b)
		else:
			if l < minf(2.6, longest) or (long_only and l < longest * .75): continue
			var n := _out(poly, i)
			for sg in ways: d = minf(d, seg_dist((a + b) / 2 + n * 2.0, sg[0], sg[1]) + (0.0 if CARS.has(sg[2]) else 12.0))
			d -= minf(l, 9.0) * .7
			for o: float in [.6, 1.6]:
				var q := (a + b) / 2 + n * o
				if foot_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []).any(func(p: PackedVector2Array) -> bool: return in_poly(q, p)):
					d += INF if shop else 100.0
		if d < cost: cost = d; best = i
	return best


# The existing doorstep and its clear approach stay in place. The entrance to a block or a small hotel has a shared glazed door.
func _town_entry(dt: Transform3D, hotel: bool) -> void:
	var surround := Color("#d6cdb9")
	var sash := Color("#24403e") if hotel else Color("#654331")
	var metal := Color("#c3a367") if hotel else Color("#a49b88")
	_box(SOLID, surround, dt, [-1.03, 1.03, 0, 2.48, 0, .08])
	_box(SOLID, sash, dt, [-.88, .88, .1, 2.36, .08, .11])
	for s in [-1.0, 1.0]:
		var x: float = s * .404
		_box(WIN, Color("#536265", .54), dt, [x - .35, x + .35, .58, 2.02, .11, .13])
		_box(SOLID, metal, dt, [s * .13 - .02, s * .13 + .02, .92, 1.35, .13, .2])
	_box(WIN, Color("#536265", .54), dt, [-.76, .76, 2.11, 2.28, .11, .13])
	_box(SOLID, sash, dt, [-1.14, 1.14, 2.46, 2.56, 0, 1.14])
	if hotel:
		_box(SOLID, sash, dt, [-1.6, 1.6, 2.42, 2.89, 1.11, 1.22])
		_box(SOLID, metal, dt, [-1.63, 1.63, 2.88, 2.93, 1.09, 1.23])
		_box(SOLID, sash, dt, [-1.6, 1.6, 2.5, 2.6, 0, 1.13])
		var facing := Transform3D(Basis(-dt.basis.x, Vector3.UP, dt.basis.z), dt.origin)
		tri(NEON, Color("#f1d599", Signs.BOX), Array(MeshKit.xf(Signs.type("HOTELL", "arimo", .3, 2.51, 1.24), facing)))
	else:
		_box(SOLID, metal, dt, [-1.16, 1.16, 2.56, 2.6, -.02, 1.16])


# A canopy on two posts and two steps at a house's door; returns its frame: x along the wall, z out. Plants and garden things keep out of its front
func _porch(at: Vector2, n: Vector2, by: float, fc: Dictionary) -> Transform3D:
	var dt := Transform3D(Basis(Vector3(-n.y, 0, n.x), Vector3.UP, Vector3(n.x, 0, n.y)), Vector3(at.x, by, at.y))
	if fc.has("hotel") or fc.has("rental"): _town_entry(dt, fc.has("hotel"))
	else:
		_box(SOLID, fc.trim, dt, [-.95, .95, 2.5, 2.6, 0, 1.2])
		for px in [-.88, .88]: _box(SOLID, fc.trim, dt, [px - .04, px + .04, 0, 2.5, 1.12, 1.2])
	_box(SOLID, Color("#8a8680"), dt, [-.8, .8, -.6, .16, 0, .45])
	_box(SOLID, Color("#8a8680"), dt, [-.8, .8, -.6, .08, .45, .85])
	var si: int = out.solids.size() - 1
	if not fronts.has(si): fronts[si] = [at, n]
	var r := Rect2(at, Vector2.ZERO).expand(at + n * 2.4).grow(1.8)
	for cx in range(floori(r.position.x / 8), floori(r.end.x / 8) + 1):
		for cz in range(floori(r.position.y / 8), floori(r.end.y / 8) + 1): door_grid.get_or_add(Vector2i(cx, cz), []).append([si, at, n, 2.4, .8, "house"])
	return dt


# A blank wall band from y0 to y1 on the footprint's edges: a parapet
func _parapet(poly: PackedVector2Array, y0: float, y1: float, fc: Dictionary) -> void:
	if y1 - y0 < .05: return
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var d := b - a
		if d.length() < .3: continue
		var nrm := _out(poly, i)
		var va := Vector3(a.x, y0, a.y)
		var vb := Vector3(b.x, y0, b.y)
		var up := Vector3(0, y1 - y0, 0)
		if nrm.dot(Vector2(d.normalized().y, -d.normalized().x)) > 0: quad(CLS[fc.cls], fc.col, va, vb, vb + up, va + up)
		else: quad(CLS[fc.cls], fc.col, vb, va, va + up, vb + up)


# A footprint's long axis and size: the longest edge's direction and the footprint's extent along and across it -> [centre, u, half length, half width]
func _obb(poly: PackedVector2Array) -> Array:
	var u := Vector2.RIGHT
	var best := 0.0
	for i in poly.size():
		var e := poly[(i + 1) % poly.size()] - poly[i]
		if e.length() > best: best = e.length(); u = e.normalized()
	var v := Vector2(-u.y, u.x)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for q in poly:
		lo = Vector2(minf(lo.x, q.dot(u)), minf(lo.y, q.dot(v)))
		hi = Vector2(maxf(hi.x, q.dot(u)), maxf(hi.y, q.dot(v)))
	return [u * (lo.x + hi.x) / 2 + v * (lo.y + hi.y) / 2, u, (hi.x - lo.x) / 2, (hi.y - lo.y) / 2]


# ---------- plots ----------
# Rules, as OSM has no plots here: every house gets a plot squared up to its street (_plot): all the way out to the road, to the line it
# shares with each neighbour, else 9 m of garden, its sheds inside. It is enclosed all the way round by a picket fence, a hedge or a low
# hedge, open for a driveway past a gable to the nearest car road (or a gate towards the nearest path). What is set by hand (solid_edit) wins. A few industrial buildings get an
# 8 m yard behind a tall panel fence. A shared line is drawn once, by the first of the two, and a stub under 3 m not at all.
func _plots() -> void:
	for type in cars:
		for it in cars[type]: if it[5] == null: _grid_car(Vector2(it[0], it[1]), it[2])
	var picket := PackedVector3Array()  # a 2 m section: a post, then rails and nine pickets as flat boards (drawn both sides)
	picket.append_array(MeshKit.box(-.045, .045, 0, 1.0, -.045, .045))
	var board := func(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
		picket.append_array([Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)])
	for y in [.22, .68]: board.call(0, 2, y, y + .07, -.015)
	for i in 9: board.call(.15 + i * .2, .22 + i * .2, 0, .9, .01)
	var fences := []  # [x, z, angle, length, colour]
	var hedges := [[], []]  # clipped and overgrown: [x, z, angle, length, colour, height, width, rise]
	_own_sheds()
	var enclosure: Array = region_plan.get("enclosure", [])
	var lamp_grid := {}
	for l in lamp_src:
		for c in _cells(Rect2(l[0], l[1], 0, 0).grow(3)):
			if not lamp_grid.has(c): lamp_grid[c] = []
			lamp_grid[c].append(Vector2(l[0], l[1]))
	var on_car_road := func(p: Vector2) -> bool:
		for cell in _cells(Rect2(p, Vector2.ZERO).grow(1)):
			for g in seg_grid.get(cell, []):
				if CARS.has(g[2]) and seg_dist(p, g[0], g[1]) < seg_w(g) / 2: return true
		return false
	var order := range(out.solids.size())  # a shared line is drawn by the first of the two: first the enclosures chosen by hand, of them the open ones last
	var rank := func(i: int) -> int: return 2 if not solid_edit[i].has("fence") else int(solid_edit[i].fence == "none")
	order.sort_custom(func(a: int, b: int) -> bool: return rank.call(a) < rank.call(b) or (rank.call(a) == rank.call(b) and a < b))
	for i: int in order:
		var hand: Dictionary = solid_edit[i]
		if solid_kind[i] == "" and not hand.has("plot"): continue
		var works: bool = solid_kind[i] == "industrial"
		var poly: PackedVector2Array = out.solids[i]
		var c := _centre(poly)
		var plot := _plot(i, 8.0 if works else 9.0)
		if plot.size() < 3: continue
		here(c.x, c.y, 18)
		# driveway past a gable to the nearest car road, or a gate towards the nearest road of any kind
		var near := [INF]
		var any := [INF]
		var reach := 30.0
		if works:  # a big hall's middle can lie far from every road: reach from its walls, or its yard fence had no gate (#70)
			for v in poly: reach = maxf(reach, 30.0 + v.distance_to(c))
		for cell in _cells(Rect2(c, Vector2.ZERO).grow(reach)):
			for sg in seg_grid.get(cell, []):
				var q := Geometry2D.get_closest_point_to_segment(c, sg[0], sg[1])
				if q.distance_to(c) < any[0]: any = [q.distance_to(c), q]
				if CARS.has(sg[2]) and q.distance_to(c) < near[0]: near = [q.distance_to(c), q, sg]
		if not works and any.size() > 1 and solid_kind[i] != "": yard[i] = [plot, any[1]]
		plots[i] = plot
		var gap := []  # [a, b, half width]: openings in the enclosure
		if hand.has("opening"):
			var g := Vector2(hand.opening.at[0], hand.opening.at[1])
			if hand.opening.kind == "gate": gap.append([g, g, .8])
			elif hand.opening.kind == "drive":
				gap.append([g, g, 1.8])
				var drive := _drive_through(g, plot)
				if drive.size():
					_add_drive(drive[0], drive[1])
					gap.append([drive[0], drive[1], 1.8])
			if works and gap.size(): gates[i] = g
			if gap.size(): openings[i] = [g, gap[0][2]]
		elif near[0] < 30 and not works:
			var sg: Array = near[2]
			var q: Vector2 = near[1]
			var t: Vector2 = (sg[1] - sg[0]).normalized()
			var n := (c - q).normalized()
			n = (n - t * n.dot(t)).normalized() if absf(n.dot(t)) < .95 else Vector2(-t.y, t.x)
			var a0 := INF
			var a1 := -INF
			var lo := INF
			for v in poly:
				a0 = minf(a0, (v - q).dot(t))
				a1 = maxf(a1, (v - q).dot(t))
				lo = minf(lo, (v - q).dot(n))
			for s in ([a1 + 2.0, a0 - 2.0] if rnd() < .5 else [a0 - 2.0, a1 + 2.0]):
				var p0: Vector2 = q + t * s + n * (seg_w(sg) / 2 - .2)
				var p1: Vector2 = q + t * s + n * (lo + 4)
				var ok: bool = (p1 - p0).dot(n) > float(sg[4]) + 1.5  # long enough to cross the sidewalk
				for k in range(3, 8):  # and on its own plot, not through the neighbour's fence
					for w in [-1.6, 1.6]: ok = ok and (in_poly(p0.lerp(p1, k / 7.0) + t * w, plot) or in_street(p0.lerp(p1, k / 7.0) + t * w, .6, false))
				for r in seg_grid.get(Vector2i(floori(p0.x / CELL), floori(p0.y / CELL)), []): ok = ok and not (_is_bridge(roads[r[3]]) and seg_dist(p0, r[0], r[1]) < seg_w(r) / 2 + r[4] + 1)  # not off a bridge deck
				ok = ok and on_car_road.call(p0)  # q + t * s runs straight on past a road's end or bend: a driveway must start on the road (#51)
				ok = ok and not (terrain.in_underpass(p0) and terrain.shaped(p0, true) - height(p0.x, p0.y) > .5)  # never down into an underpass cut
				for k in 8: ok = ok and not near_building(p0.lerp(p1, k / 7.0).x, p0.lerp(p1, k / 7.0).y, 1.4)
				for k in 8: ok = ok and not _on_drive(p0.lerp(p1, k / 7.0), 1.5)  # not over the neighbour's: two at one level flicker
				for l in lamp_grid.get(Vector2i(floori(p0.x / CELL), floori(p0.y / CELL)), []): ok = ok and seg_dist(l, p0, p1) > 2.0  # no lamp in the way in
				for pole in pole_src: ok = ok and seg_dist(Vector2(pole[0], pole[1]), p0, p1) > 1.7  # nor a power pole on the drive
				for k in 8:  # and not out of a junction corner
					var pk := p0.lerp(p1, k / 7.0)
					for corner in corner_grid.get(Vector2i(floori(pk.x / CELL), floori(pk.y / CELL)), []): ok = ok and not in_poly(pk, corner)
				if ok:
					_add_drive(p0, p1)
					gap.append([p0, p1, 1.8])
					for k in plot.size():
						var x = Geometry2D.segment_intersects_segment(p0, p1, plot[k], plot[(k + 1) % plot.size()])
						if x != null: openings[i] = [x, 1.8]
					break
		if gap.is_empty() and any[0] < reach and not hand.has("opening"):
			var g := c
			for k in plot.size():
				var q2 := Geometry2D.get_closest_point_to_segment(any[1], plot[k], plot[(k + 1) % plot.size()])
				if q2.distance_to(any[1]) < g.distance_to(any[1]): g = q2
			gap.append([g, g, 1.6 if works else .7])
			openings[i] = [g, gap[0][2]]
			if works: gates[i] = g  # a hall's loading doors face it (_facade_doors)
		if works and not halls.at[i].fence and not hand.has("fence"):  # the yard lies open; its way in (gates) still tells which side the doors face
			vary("#3e5a2e", .1)  # keeps the random sequence
			continue
		var face := INF  # houses in the street line: nothing stands between the house and the street
		var out_way: Vector2 = (any[1] - c).normalized() if any.size() > 1 else Vector2.ZERO
		if not works and not hand.has("fence") and region_plan.get("house", "") == "on_street":
			var wall := -INF
			for v in poly: wall = maxf(wall, (v - c).dot(out_way))
			if any[0] - wall < 8.0: face = wall - .5
		var kind := 3  # 0 picket, 1 hedge, 2 low hedge, 3 panel fence
		if not works:
			var u := rnd()
			kind = int(u * 3)
			for e in enclosure: if u < e[0]: kind = ["picket", "hedge", "low_hedge"].find(e[1]); break  # what is common here, else a third each
		var none: bool = hand.get("fence", "") == "none"
		if hand.has("fence") and not none: kind = ["picket", "hedge", "low_hedge", "panel"].find(hand.fence)
		var col := vary(pick(["#e4e0d6", "#e4e0d6", "#8a3a30", "#8a8478"]), .05) if kind == 0 else vary("#3e5a2e", .1)
		var H := _hedge_style(i, kind == 2)
		if kind == 1 or kind == 2: col = Color(_offset_l(Color(H.leaf), col.get_luminance() - Color("#3e5a2e").get_luminance()), .92 if H.evergreen else .93 if H.beech else .94)  # alpha: world.gdshader draws small leaves; .92 keeps them in winter, .93 half of them, withered
		var runs := [[]]  # sections [a, b] in unbroken stretches round the plot; a stretch the neighbour has drawn counts as [] (it carries on)
		for k in plot.size():
			var a: Vector2 = plot[k]
			var b: Vector2 = plot[(k + 1) % plot.size()]
			var from := 0.0
			for span in _drawn_along(a, b) + [[1.0, 1.0]]:
				var e := a.lerp(b, from)
				var f := a.lerp(b, maxf(from, span[0]))
				var m := maxi(1, roundi(e.distance_to(f) / 2.0)) if e.distance_to(f) > .3 else 0
				for j in m:
					var e0 := e.lerp(f, float(j) / m)
					var e1 := e.lerp(f, float(j + 1) / m)
					var mid := (e0 + e1) / 2
					var open := (mid - c).dot(out_way) > face
					for gp in gap: open = open or seg_dist(mid, gp[0], gp[1]) < gp[2]
					if open or _in_sight(mid) or _wet(mid.x, mid.y) or terrain.in_underpass(mid) or near_building(mid.x, mid.y, .35) or near_road(mid.x, mid.y, .1) or in_street(mid, -.3) or _near_car(mid, .3) or _near_car(e0, .1) or _near_car(e1, .1) or _on_way(e0, e1, .4): runs.append([])  # near_road only sees the centre line
					else: runs[-1].append([e0, e1])
				if span[1] > span[0]: runs[-1].append([])
				from = maxf(from, span[1])
		if runs.size() > 1: runs[0] = runs.pop_back() + runs[0]  # round the corner where the walk began
		for run in runs:
			var length := 0.0
			for e in run: length += e[0].distance_to(e[1]) if e.size() else 3.0
			if length < 3.0: continue
			for e in run:
				if e.is_empty(): continue
				var e0: Vector2 = e[0]
				var e1: Vector2 = e[1]
				for cell in _cells(Rect2(e0, Vector2.ZERO).expand(e1).grow(1)): fence_grid.get_or_add(cell, []).append(e)
				if none: continue  # open here, and the neighbour puts nothing on the line either
				plot_fence.append([e0, e1, i, H.width / 2 if kind in [1, 2] else .05, 1.0 if kind == 0 else 0.0])
				var ang := atan2(-(e1 - e0).y, (e1 - e0).x)
				match kind:
					0:
						fences.append([e0.x, e0.y, ang, e0.distance_to(e1), StreetWear.neglected(StreetWear.picket_colour(col, _hash(e0.x, e0.y, 112)), _shabby(c.x, c.y))])
						block(e0, e1, .08)
					1, 2:
						var h: float = H.height * (1.0 + (_hash(e0.x, e0.y, 114) - .5) * .25 if H.wild else 1.0)
						if _hash(e0.x, e0.y, 115) < .5: hedges[int(H.wild)].append([e0.x, e0.y, ang, e0.distance_to(e1), col, h, H.width, height(e1.x, e1.y) - height(e0.x, e0.y)])
						else: hedges[int(H.wild)].append([e1.x, e1.y, ang + PI, e0.distance_to(e1), col, h, H.width, height(e0.x, e0.y) - height(e1.x, e1.y)])  # turned round: a second shape for free
						block(e0, e1, .4)
						hedge_grid.get_or_add(Vector2i(floori((e0.x + e1.x) / 2 / CELL), floori((e0.y + e1.y) / 2 / CELL)), []).append([e0, e1])
					3: _panel(e0, e1)
		if not works: _beds(i, plot)
	var place := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]) * Basis.from_scale(Vector3(it[3] / 2, 1, 1)), Vector3(it[0], 0, it[1]))
	var colour := func(it: Array) -> Color: return it[4]
	inst(picket, fences, place, colour, WOOD).far = 220.0
	for it in fences: out.posts.append(Vector3(it[0], height(it[0], it[1]) + 1.0, it[1]))  # the tops of the fence posts (oddities.gd)
	_perch(fences, 1.0, .009, ["talgoxe", "blames", "domherre", "koltrast"])
	for k in 2: hedge_row(hedges[k], k == 1)


func hedge_row(list: Array, wild: bool, piece := PackedVector3Array()) -> void:  # pieces: [x, z, angle, length, colour, height, width, rise, how high up it starts (else 0)]
	var g := inst(piece if piece.size() else _hedge(wild), list, func(it: Array, _i: int) -> Transform3D:
		var b := Basis(Vector3.UP, it[2]) * Basis.from_scale(Vector3(it[3] / 2, it[5], it[6]))
		b.x.y = it[7] / 2  # leaning with the ground, so the top runs on down a slope
		return Transform3D(b, Vector3(it[0], it[8] if it.size() > 8 else 0.0, it[1])), func(it: Array) -> Color: return it[4], LEAF)
	if g.is_empty(): return
	g.holed = true  # one sees through it when its leaves are down (world.gdshader)
	g.far = 320.0
	g.lod = MeshKit.box(0, 2.0, 0, 1.0, -.38, .38)
	g.lod_near = 130.0


func _add_drive(p0: Vector2, p1: Vector2) -> void:
	var gravel := rnd() < .7
	_ribbon(PackedVector2Array([p0, p1]), 3, .03, GRAVEL if gravel else ROAD, Color("#8a8070") if rnd() < .7 else Color("#4e5054"))
	drive_list.append([p0, p1, gravel])
	for cell in _cells(Rect2(p0, Vector2.ZERO).expand(p1).grow(3)): drive_grid.get_or_add(cell, []).append([p0, p1, 1.5])


# [road end, inner end] of a driveway through an opening chosen by hand: straight in from the nearest car road, at most 8 m into the plot and
# not into a building; [] with no road within 25 m
func _drive_through(g: Vector2, plot: PackedVector2Array) -> Array:
	var bd := 25.0
	var q := Vector2.INF
	var half := 0.0
	for cell in _cells(Rect2(g, Vector2.ZERO).grow(25)):
		for sg in seg_grid.get(cell, []):
			var c := Geometry2D.get_closest_point_to_segment(g, sg[0], sg[1])
			if CARS.has(sg[2]) and c.distance_to(g) < bd: bd = c.distance_to(g); q = c; half = seg_w(sg) / 2
	if not q.is_finite() or bd <= half: return []
	var n := q.direction_to(g)
	var l := 0.0
	while l < 8.0 and in_poly(g + n * (l + .5), plot) and not near_building((g + n * (l + .5)).x, (g + n * (l + .5)).y, 1.4): l += .5
	return [q + n * (half - .2), g + n * l]


# how a household keeps its hedge: about one in three has let it go, one in four is evergreen (spruce or thuja), and a low one is
# knee to waist high. By _hash, so the random stream is as before
func _hedge_style(i: int, low: bool) -> Dictionary:
	var c := _centre(out.solids[i])
	var h := _hash(c.x, c.y, 113)
	var wild := _hash(c.x, c.y, 116) < .35
	var evergreen := not low and _hash(c.x, c.y, 117) < .3
	var leaf: String = "#3a5a3a" if evergreen else ["#3e5a2e", "#4a6430", "#36502c"][int(_hash(c.x, c.y, 118) * 3)]
	return {wild = wild, evergreen = evergreen, beech = _hash(c.x, c.y, 159) < .25, leaf = leaf, height = lerpf(.45, .8, h) if low else lerpf(.95, 1.45, h) * (1.1 if wild else 1.0), width = lerpf(.75, 1.05, _hash(c.x, c.y, 119)) * (1.1 if wild else 1.0)}


# a 2 m piece of hedge, 1 m high: six points round it at each of six stations along x. The two end stations are the same and
# symmetric, so pieces meet whichever way round they stand
func _hedge(wild: bool) -> PackedVector3Array:
	var ring := [[-.33, 0.0], [-.38, .5], [-.24, .97], [.24, .97], [.38, .5], [.33, 0.0]] if wild else [[-.35, 0.0], [-.38, .5], [-.33, 1.0], [.33, 1.0], [.38, .5], [.35, 0.0]]
	var o := []
	for k in 6:
		for j in 6:
			var end := k == 0 or k == 5
			var dy: float = 0.0 if end or ring[j][1] == 0.0 else (_hash(k, j, 120) - .5) * (.42 if wild else .07) * ring[j][1]
			var dz: float = 0.0 if end else (_hash(k, j, 121) - .35) * (.24 if wild else .05) * signf(ring[j][0])
			o.append(Vector3(k * .4, ring[j][1] + dy, ring[j][0] + dz))
	var faces := [[0, 1, 4, 5], [1, 2, 3, 4], [30, 31, 34, 35], [31, 32, 33, 34]]
	for k in 5: for j in 5: faces.append([k * 6 + j, k * 6 + j + 1, k * 6 + j + 7, k * 6 + j + 6])
	var tris := MeshKit.quads(o, faces)
	if wild:
		for k in 7:  # long shoots nobody has cut
			var foot := Vector3(.2 + k * .26, .8, (_hash(k, 0, 122) - .5) * .4)
			var turn := Vector3(.05, 0, 0).rotated(Vector3.UP, _hash(k, 1, 122) * PI)
			tris.append_array([foot - turn, foot + turn, foot + Vector3((_hash(k, 2, 122) - .5) * .25, .35 + _hash(k, 3, 122) * .3, (_hash(k, 4, 122) - .5) * .25)])
	return tris


# the stretches of a-b (as [from, to], 0..1, in order) that already have a fence on the same line
func _drawn_along(a: Vector2, b: Vector2) -> Array:
	var l := a.distance_to(b)
	if l < .01: return []
	var u := (b - a) / l
	var o := []
	for cell in _cells(Rect2(a, Vector2.ZERO).expand(b)):
		for e in fence_grid.get(cell, []):
			if absf((e[1] - e[0]).normalized().cross(u)) > .15 or absf((e[0] - a).cross(u)) > 1.0 or absf((e[1] - a).cross(u)) > 1.0: continue
			var s0 := clampf((e[0] - a).dot(u) / l, 0, 1)
			var s1 := clampf((e[1] - a).dot(u) / l, 0, 1)
			if absf(s1 - s0) > .001: o.append([minf(s0, s1), maxf(s0, s1)])
	o.sort_custom(func(x, y): return x[0] < y[0])
	return o


var plots := {}  # solid -> its plot
var fence_grid := {}  # cell -> the plot fence sections [a, b] there, so that a shared line is drawn once and no tree stands in one
var plot_fence := []  # every section of plot fence and hedge drawn: [a, b, building, half its thickness, a picket fence's height or 0]
var sheds := {}  # house -> the outbuildings on its plot: each belongs to the nearest house within 15 m
func _own_sheds() -> void:
	for j in out.solids.size():
		if not _is_shed(j): continue
		var c := _centre(out.solids[j])
		var best := 15.0
		var owner := -1
		for cell in _cells(Rect2(c, Vector2.ZERO).grow(15)):
			for i in solid_grid.get(cell, []):
				if solid_kind[i] != "house": continue
				var d := poly_dist(c, out.solids[i])
				if d < best: best = d; owner = i
		if owner >= 0: sheds.get_or_add(owner, []).append(j)


func _is_shed(j: int) -> bool: return solid_kind[j] == "" and area(out.solids[j]) < 90.0


static func poly_dist(q: Vector2, p: PackedVector2Array) -> float:
	var d := INF
	for k in p.size(): d = minf(d, seg_dist(q, p[k], p[(k + 1) % p.size()]))
	return d


# the line between buildings i and j as [normal from i to j, distance from i's middle]. Two houses: their power diagram's line, the bigger
# house a little more ground; it is the same line seen from both, and three plots meet in one point, so no fences cross.
func _divide(i: int, j: int) -> Array:
	var p: PackedVector2Array = out.solids[i]
	var q: PackedVector2Array = out.solids[j]
	var c := _centre(p)
	var d := _centre(q) - c
	var l := maxf(d.length(), .1)
	var n := d / l
	if solid_kind[i] == "house" and solid_kind[j] == "house": return [n, l / 2 + (area(p) - area(q)) / PI / (2 * l)]
	var mine := -INF
	var theirs := INF
	for v in p: mine = maxf(mine, (v - c).dot(n))
	for v in q: theirs = minf(theirs, (v - c).dot(n))
	return [n, (mine + theirs) / 2]


# a building's plot: a house's is a rectangle along its street, out to the road and to the lines it shares with its neighbours where they
# are near, else r beyond its walls (and round its sheds); an industrial yard is the footprint grown by r. Then clear of road and rail verges.
func _plot(i: int, r: float) -> PackedVector2Array:
	if solid_edit[i].has("plot"): return solid_edit[i].plot  # drawn by hand: as it is
	var poly: PackedVector2Array = out.solids[i]
	var c := _centre(poly)
	var house: bool = solid_kind[i] == "house"
	var lines := []
	var seen := {}
	var reach := Rect2(c, Vector2.ZERO)
	for v in poly: reach = reach.expand(v)
	for cell in _cells(reach.grow(45)):
		for j in solid_grid.get(cell, []):
			if j == i or seen.has(j) or _is_shed(j): continue
			seen[j] = true
			lines.append(_divide(i, j))
	var plot: PackedVector2Array
	if house: plot = _square(i, r, lines)
	else:
		var grown := Geometry2D.offset_polygon(poly, r, Geometry2D.JOIN_MITER)
		if grown.is_empty(): return PackedVector2Array()
		plot = grown[0]
	var keep := func(parts: Array) -> PackedVector2Array:  # the piece the house stands in
		for pp in parts:
			if not Geometry2D.is_polygon_clockwise(pp) and in_poly(c, pp): return pp
		for pp in parts:
			if in_poly(c, pp): return pp
		return PackedVector2Array()
	for l in lines:
		var o: Vector2 = c + l[0] * l[1]
		var t := Vector2(-l[0].y, l[0].x) * 400
		plot = keep.call(Geometry2D.intersect_polygons(plot, PackedVector2Array([o + t, o - t, o - t - l[0] * 400, o + t - l[0] * 400])))
		if plot.size() < 3: return PackedVector2Array()
	for j in solid_edit.size():  # a neighbour's plot drawn by hand is not ours
		if j == i or not solid_edit[j].has("plot"): continue
		plot = keep.call(Geometry2D.clip_polygons(plot, solid_edit[j].plot))
		if plot.size() < 3: return PackedVector2Array()
	var box := Rect2(plot[0], Vector2.ZERO)
	for q in plot: box = box.expand(q)
	var ways := []  # [a, b, half width with sidewalk and verge]
	for cell in _cells(box.grow(6)):
		for sg in seg_grid.get(cell, []): ways.append([sg[0], sg[1], seg_w(sg) / 2 + sg[4] + (.8 if house else .4)])
	for rail in terrain.rails:
		for k in rail.p.size() - 1:
			if box.grow(8).intersects(Rect2(rail.p[k], Vector2.ZERO).expand(rail.p[k + 1]).grow(.1)): ways.append([rail.p[k], rail.p[k + 1], Terrain.RAIL_HALF + 2.5])
	for w in ways:  # a strip with round ends, so a bend leaves no notches
		var d: Vector2 = (w[1] - w[0]).normalized()
		var strip := PackedVector2Array()
		for k in 7: strip.append(w[1] + d.rotated(-PI / 2 + PI * k / 6) * w[2])
		for k in 7: strip.append(w[0] + d.rotated(PI / 2 + PI * k / 6) * w[2])
		plot = keep.call(Geometry2D.clip_polygons(plot, strip))
		if plot.size() < 3: return PackedVector2Array()
	var cut := {}
	for cell in _cells(box.grow(2)):
		for corner in corner_grid.get(cell, []):  # and clear of the rounded junction corners
			if cut.has(corner): continue
			cut[corner] = true
			for grown_corner in Geometry2D.offset_polygon(corner, .4):
				plot = keep.call(Geometry2D.clip_polygons(plot, grown_corner))
				if plot.size() < 3: return PackedVector2Array()
	for cell in _cells(box):  # the fence turns off before a junction's sight triangle instead of ending at it
		for t in sight_grid.get(cell, []):
			if cut.has(t): continue
			cut[t] = true
			for grown_sight in Geometry2D.offset_polygon(PackedVector2Array([t[0], t[1], t[2]]), .3):
				plot = keep.call(Geometry2D.clip_polygons(plot, grown_sight))
				if plot.size() < 3: return PackedVector2Array()
	var k := 0  # corners that hardly bend the line only make short sections
	while plot.size() > 4 and k < plot.size():
		var before := plot[(k + plot.size() - 1) % plot.size()]
		if seg_dist(plot[k], before, plot[(k + 1) % plot.size()]) < .15: plot.remove_at(k)
		else: k += 1
	return plot


func _square(i: int, r: float, lines: Array) -> PackedVector2Array:
	var poly: PackedVector2Array = out.solids[i]
	var c := _centre(poly)
	var ways := []
	for cell in _cells(Rect2(c, Vector2.ZERO).grow(45)):
		for sg in seg_grid.get(cell, []): if CARS.has(sg[2]): ways.append(sg)
	var t := Vector2.ZERO  # along the street, or the longest wall with none near
	var near := 35.0
	for sg in ways:
		var d := seg_dist(c, sg[0], sg[1])
		if d < near and sg[0].distance_to(sg[1]) > .5: near = d; t = (sg[1] - sg[0]).normalized()
	if t == Vector2.ZERO:
		for k in poly.size():
			var e := poly[(k + 1) % poly.size()] - poly[k]
			if e.length() > t.length(): t = e
		t = t.normalized()
	var free := []
	var side := []  # how far the plot reaches from the house's middle: along t, across, and back
	for k in 4:
		var d := t.rotated(k * PI / 2)
		var wall := 0.0
		for v in poly: wall = maxf(wall, (v - c).dot(d))
		var reach := wall + r
		for j in sheds.get(i, []):
			for v in out.solids[j]: reach = maxf(reach, (v - c).dot(d) + 1.0)
		var stop := INF  # the nearest line or road that way takes over if there is less than 16 m (a neighbour) or 25 m (a road) to it
		for l in lines:
			var along: float = l[0].dot(d)
			if along > .5 and l[1] / along < wall + 16.0: stop = minf(stop, l[1] / along + 10.0)  # past it, so that the shared line cuts the whole side also where it slants
		for sg in ways:
			var hit = Geometry2D.segment_intersects_segment(c, c + d * (wall + 25.0), sg[0], sg[1])
			if hit != null: stop = minf(stop, c.distance_to(hit) + 3.0)
		side.append(stop if stop < INF else reach)
		if stop == INF: free.append(k)
	if region_plan.has("plot_m2") and solid_look[i].get("age", -1) == Region.OLD and solid_look[i].kind == "house":  # as large as they are here, on the sides where no neighbour or road sets the line
		var want := Region.plot_size(region_plan, c)
		for step in 30:
			if free.is_empty() or (side[0] + side[2]) * (side[1] + side[3]) >= want: break
			for k in free: side[k] += 1.0
	var n := t.rotated(PI / 2)
	return PackedVector2Array([c + t * side[0] + n * side[1], c - t * side[2] + n * side[1], c - t * side[2] - n * side[3], c + t * side[0] - n * side[3]])


# the garden's bushes: a bed of two to four along one wall and one in some corners of the plot, by place (_hash, not the stream)
func _beds(i: int, plot: PackedVector2Array) -> void:
	var poly: PackedVector2Array = out.solids[i]
	var c := _centre(poly)
	var wall := int(_hash(c.x, c.y, 131) * poly.size())
	var a := poly[wall]
	var b := poly[(wall + 1) % poly.size()]
	var spots := []
	if a.distance_to(b) > 4.0:
		var u := (b - a).normalized()
		var n := Vector2(-u.y, u.x)
		if in_poly((a + b) / 2 + n * .5, poly): n = -n
		var count := 2 + int(_hash(c.x, c.y, 132) * 3)
		for k in count: spots.append((a + b) / 2 + u * (k - (count - 1) / 2.0) * 1.25 + n * 1.2)
	for k in plot.size():
		var u := (plot[(k + plot.size() - 1) % plot.size()] - plot[k]).normalized() + (plot[(k + 1) % plot.size()] - plot[k]).normalized()
		if u.length() > .8 and _hash(plot[k].x, plot[k].y, 133) < .35: spots.append(plot[k] + u.normalized() * 2.0)
	for q in spots:
		if in_poly(q, plot) and not _door_front(q, .6) and not near_building(q.x, q.y, .8) and not _in_sight(q) and not _near_car(q, .8) and not _on_drive(q, .8) and not _wet(q.x, q.y): plot_bushes.append([q.x, q.y, .6 + _hash(q.x, q.y, 134) * .4])


# a panel fence section: 2.2 m of wire panel (cut out by world.gdshader) on posts, with a top rail
func _panel(p0: Vector2, p1: Vector2) -> void:
	var post := Color("#4a5450")
	var y0 := height(p0.x, p0.y)
	var y1 := height(p1.x, p1.y)
	block(p0, p1, .08)
	quad(MESH, Color("#5e6a64"), Vector3(p0.x, y0 + .05, p0.y), Vector3(p1.x, y1 + .05, p1.y), Vector3(p1.x, y1 + 2.2, p1.y), Vector3(p0.x, y0 + 2.2, p0.y))
	tri(SOLID, post, Array(MeshKit.bar(Vector3(p0.x, y0 + 2.2, p0.y), Vector3(p1.x, y1 + 2.2, p1.y), .05)))
	for q in [Vector3(p0.x, y0, p0.y), Vector3(p1.x, y1, p1.y)]: tri(SOLID, post, Array(MeshKit.cbox(.07, 2.3, .07, q + Vector3(0, 1.15, 0))))


# tall panel fences round industrial land, open where roads, houses, water or track cross
func _industrial_fences() -> void:
	for ia in industrial:
		var poly: PackedVector2Array = ia[0]
		if not halls.area_fenced(poly): continue
		for i in poly.size() - 1:
			var a := poly[i]
			var b := poly[i + 1]
			var k := maxi(1, ceili(a.distance_to(b) / 3))
			for j in k:
				var p0 := a.lerp(b, float(j) / k)
				var p1 := a.lerp(b, float(j + 1) / k)
				var m := (p0 + p1) / 2
				var rl := terrain.near_rail(m)
				if absf(m.x) > -terrain.x0 or absf(m.y) > -terrain.x0 or in_street(m, .3) or in_street(p0, .1) or in_street(p1, .1) or _near_car(m, .3) or _on_way(p0, p1, .08) or _in_sight(m) or near_building(m.x, m.y, .6) or _wet(m.x, m.y) or terrain.in_underpass(m) or (rl.size() and rl[0] < 4): continue
				_panel(p0, p1)


# Fences along the railway where it runs through the village: a noise barrier where houses stand close, a panel fence elsewhere.
# Open at the stations (round the platforms), where a way crosses or passes under (the whole cutting), over water and between tracks.
const RAIL_FENCE := 5.0  # from the outermost track's centre: clear of the formation and the masts (3.3 m)
const BARRIER_H := 2.4
var rail_fence_m := {barrier = 0.0, fence = 0.0}
var mail_rows := []  # boxes per shared letter-box row on country roads (_props), for tests
var bins_out := PackedVector2Array()  # bins out at the gate for today's collection (_props): where the refuse truck stops (traffic.gd)

func _rail_fences() -> void:
	for r in terrain.rails:
		var p: PackedVector2Array = r.p
		for sd: float in [-1.0, 1.0]:
			var kind := []  # per piece: "", "fence" or "barrier"
			for k in p.size() - 1:
				var nv := (p[k + 1] - p[k]).orthogonal().normalized() * sd
				var m := (p[k] + p[k + 1]) / 2 + nv * RAIL_FENCE
				var rl := terrain.near_rail(m)
				var open: bool = absf(m.x) > -terrain.x0 - 5 or absf(m.y) > -terrain.x0 - 5 or (rl.size() and rl[0] < RAIL_FENCE - .5) \
					or in_street(m, 1.0) or _on_way(p[k] + nv * RAIL_FENCE, p[k + 1] + nv * RAIL_FENCE, .3) or not terrain.under_at(m, Terrain.SIDE).is_empty() or _wet(m.x, m.y) or on_deck(m, 2.0) or near_building(m.x, m.y, .6) or _near_platform(m, 8.0)
				var house := 999.0 if open else _house_dist(m, 50.0)
				kind.append("" if open or house >= 50.0 else ("barrier" if house < 30.0 else "fence"))
			for k in kind.size():  # a short stretch of one kind between two of the other takes their kind
				if kind[k] == "": continue
				var other: String = "fence" if kind[k] == "barrier" else "barrier"
				if k > 0 and k < kind.size() - 1 and kind[k - 1] == other and (kind[k + 1] == other or (k < kind.size() - 2 and kind[k + 2] == other)): kind[k] = other
			for k in kind.size():
				if kind[k] == "": continue
				var nv := (p[k + 1] - p[k]).orthogonal().normalized() * sd
				var a := p[k] + nv * RAIL_FENCE
				var b := p[k + 1] + nv * RAIL_FENCE
				rail_fence_m[kind[k]] += a.distance_to(b)
				if kind[k] == "fence": _panel(a, b)
				else: _barrier(a, b)


func _near_platform(q: Vector2, m: float) -> bool:
	for pl in platforms:
		if not pl[1].grow(m).has_point(q): continue
		if in_poly(q, pl[0]): return true
		var poly: PackedVector2Array = pl[0]
		for i in poly.size(): if seg_dist(q, poly[i], poly[(i + 1) % poly.size()]) < m: return true
	return false


func _barrier(a: Vector2, b: Vector2) -> void:  # a noise barrier: weathered boards on steel posts, sunk 10 cm into the ground
	var ya := height(a.x, a.y)
	var yb := height(b.x, b.y)
	block(a, b, .1)
	quad(WOOD, Color("#b4a88e"), Vector3(a.x, ya - .1, a.y), Vector3(b.x, yb - .1, b.y), Vector3(b.x, yb + BARRIER_H, b.y), Vector3(a.x, ya + BARRIER_H, a.y))
	tri(SOLID, Color("#4a4e50"), Array(MeshKit.bar(Vector3(a.x, ya + BARRIER_H, a.y), Vector3(b.x, yb + BARRIER_H, b.y), .08)))  # a cap along the top
	for q in [Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y)]: tri(SOLID, Color("#4a4e50"), Array(MeshKit.cbox(.14, BARRIER_H + .15, .14, q + Vector3(0, BARRIER_H / 2, 0))))


# ---------- roads, rail, water ----------
# a strip along a line; it follows the ground in short pieces, or base(point) where given (bridge decks, water)
func _ribbon(p: PackedVector2Array, w: float, y: float, cls: int, col: Color, base := Callable()) -> void:
	var at := func(q: Vector2) -> Vector3: return Vector3(q.x, (base.call(q) if base.is_valid() else height(q.x, q.y)) + y, q.y)
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		var d := b - a
		var l := d.length() if d.length() > 0 else 1.0
		var n := Vector2(-d.y, d.x) / l * w / 2
		var e := d / l * w * .25  # overlap at joints
		var k := maxi(1, ceili((l + w * .5) / 2.5))  # pieces as short as the fine ground cells
		for s in k:
			var c0 := (a - e).lerp(b + e, float(s) / k)
			var c1 := (a - e).lerp(b + e, float(s + 1) / k)
			var q := PackedVector2Array([c0 + n, c1 + n, c1 - n, c0 - n])
			if not base.is_valid() and _bulges(q): _drape(q, cls, col, y)  # the ground would show through a flat quad
			else: quad(cls, col, at.call(q[0]), at.call(q[1]), at.call(q[2]), at.call(q[3]))


# a river or stream: rows across at the edges past the water (under the bank, terrain.gd), the waterline, just inside it and the
# middle; each side's width wanders (Terrain.wobble). Shaded by the distance to the shore: the edge's line, the shallows, open water
func _course(p: PackedVector2Array, hw: float, surface: Callable) -> void:
	var rows := []
	for i in p.size():
		var nrm := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized().orthogonal()
		var row := []
		for side in [1.0, -1.0]:
			var e := terrain.water_hw(p[i], hw) * Terrain.wobble(p[i] + terrain.org, side)
			for off in [e + Terrain.TUCK, e, maxf(e - .6, e * .5)]: row.append(p[i] + nrm * side * off)
		var at := func(q: Vector2) -> Vector3: return Vector3(q.x, surface.call(q), q.y)
		rows.append([at.call(row[0]), at.call(row[1]), at.call(row[2]), at.call(p[i]), at.call(row[5]), at.call(row[4]), at.call(row[3])])
	var shade := [water_edge, water_edge, water_shallow, water_shallow.lerp(water_col, smoothstep(.6, 6.0, hw)), water_shallow, water_edge, water_edge]
	var wet := rows.map(func(r: Array) -> Array: return r.map(func(q: Vector3) -> bool: return terrain.in_water_area(Vector2(q.x, q.z))))
	if not geo.has(WATER): geo[WATER] = [PackedVector3Array(), PackedColorArray()]
	for i in p.size() - 1:
		for k in 6:
			if wet[i][k] and wet[i + 1][k] and wet[i + 1][k + 1] and wet[i][k + 1]: continue  # inside a lake or a mapped river area: that is drawn already, at the same level (one surface, no flicker)
			for e in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				geo[WATER][0].append(rows[e[0]][e[1]])
				geo[WATER][1].append(shade[e[1]])


func _water_colour(from: int) -> void:  # the lakes' vertices (from this one on) by their distance to the shore, as _course shades by row
	var v: PackedVector3Array = geo[WATER][0]
	var c: PackedColorArray = geo[WATER][1]
	for i in range(from, v.size()):
		var w := _water_at(Vector2(v[i].x, v[i].z))
		var d: float = w[0] if w.size() else 0.0
		c[i] = water_edge if d >= 0 else water_edge.lerp(water_shallow, -d / .6) if d > -.6 else water_shallow.lerp(water_col, smoothstep(-.6, -6.0, d))
	geo[WATER][1] = c
	water_seen.clear()


var water_seen := {}  # point -> near_water there, while the water is drawn: its triangles share their corners, and the colour asks once more


func _water_at(q: Vector2) -> Array:
	if not water_seen.has(q): water_seen[q] = terrain.near_water(q)
	return water_seen[q]


# ---------- asphalt ----------
# How old a road's asphalt is, 0 newly laid to 1 bleached and cracked (Experiment, 2026-12-22). One street (a name; the unnamed ones by class) has one age,
# save for stretches relaid later. Upkeep decides how old it gets and whether it is patched or relaid whole: the state's through roads are
# relaid whole and often, a small place's streets wait and are mended bit by bit (Areas `people`). Our own guess, not data
var asphalt_key := 0
var asphalt_org := Vector2.ZERO
var neglect := .8  # 0 a city's streets, 1 a village's
const RELAID := 90.0  # metres: the cells a street's relaid stretches are drawn in


func _street(e: Array) -> String: return e[4] if e.size() > 4 and e[4] != "" else e[0]


func _neglect(e: Array) -> float: return .15 if e[0] == "secondary" else neglect * .7 if e[0] == "tertiary" or e[0] == "storgata" else neglect


func _age(wi: int, q: Vector2) -> float:
	var k := asphalt_key ^ hash(_street(roads[wi]))
	var n := _neglect(roads[wi])
	if Pick.at(k, q + asphalt_org, RELAID, 1) < .2 * n: return Pick.at(k, q + asphalt_org, RELAID, 2) * .25
	if Pick.unit(k, 0, 0, 3) < .35 * (1.0 - n): return .08
	return lerpf(.1 + .4 * n, .45 + .5 * n, Pick.unit(k, 0, 0, 4))


static func _asphalt(age: float) -> Color: return Color("#34363a").lerp(Color("#88857a"), age)  # as road_surface() in world.gdshader


# the carriageway's vertices from `from` on carry what the shader draws the surface from instead of a colour: r the age, g the road's direction (0..1 = 0..PI), b how patched,
# a the place across it: .025-.425 from edge to edge of a narrow road, .525-.925 of one with two lanes (WIDE). Alpha 1 is a plain colour
const WIDE := 5.5
func _wear(from: int, wi: int, a: Vector2, u: Vector2, w: float, mid: Vector2) -> void:
	var v: PackedVector3Array = geo[ROAD][0]
	var c: PackedColorArray = geo[ROAD][1]
	var col := Color(_age(wi, mid), fposmod(u.angle(), PI) / PI, _neglect(roads[wi]), .725 if w >= WIDE else .225)
	for i in range(from, v.size()):
		c[i] = Color(col, col.a + .2 * clampf((Vector2(v[i].x, v[i].z) - a).cross(u) / (w / 2), -1.0, 1.0))
	geo[ROAD][1] = c


# a gravel road's vertices from `from` on carry the place across it in the alpha, .77-.97 from edge to edge (world.gdshader gravel_road)
const SUPPORT := .55  # the gravel packed against the asphalt's edge, with the ragged part where it gives way to grass
const BEVEL := .05  # the slope the asphalt ends in
const FRINGE := .45  # metres a gravel road is drawn past its edge on each side: there the gravel gives way to the grass, raggedly (world.gdshader gravel_road)


func _wear_gravel(from: int, a: Vector2, u: Vector2, w: float) -> void:
	var v: PackedVector3Array = geo[GRAVEL][0]
	var c: PackedColorArray = geo[GRAVEL][1]
	for i in range(from, v.size()): c[i].a = .87 + .1 * clampf((Vector2(v[i].x, v[i].z) - a).cross(u) / (w / 2 + FRINGE), -1.0, 1.0)
	geo[GRAVEL][1] = c


# a gravel road's vertices carry the colour of the ground they lie on (col: _ground's grid of n x n points), which its edges fade into
func _verge_colours(col: Array, n: int) -> void:
	if not geo.has(GRAVEL): return
	var v: PackedVector3Array = geo[GRAVEL][0]
	var c: PackedColorArray = geo[GRAVEL][1]
	for i in v.size():
		if c[i].a < .765 or c[i].a > .975: continue
		var f := (Vector2(v[i].x, v[i].z) - Vector2(terrain.x0, terrain.x0)) / terrain.step
		var g := Vector2i(f).clampi(0, n - 2)
		f = (f - Vector2(g)).clampf(0.0, 1.0)
		var k := g.y * n + g.x
		var cc := (col[k] as Color).lerp(col[k + 1], f.x).lerp((col[k + n] as Color).lerp(col[k + n + 1], f.x), f.y)
		c[i] = Color(cc.r, cc.g, cc.b, c[i].a)
	geo[GRAVEL][1] = c


# a yard's asphalt (Edits.DRAWN), less worn than a street and with no wheel tracks: the place across a narrow road that _wear counts as between the tracks and the edge
func _yard_asphalt(q: Vector2, along: Vector2) -> Color:
	return Color(lerpf(.12, .5, Pick.at(asphalt_key, q + asphalt_org, RELAID, 5)), fposmod(along.angle(), PI) / PI, neglect * .4, .355)


# whether way o lies on top where it crosses way wi: both lie at one level, and two ages of asphalt would flicker through each other. The bigger road, then the
# first; not where one street simply runs on into its next way
func _on_top(o: int, wi: int, along: Vector2, dir: Vector2) -> bool:
	var a: Array = roads[o]
	var b: Array = roads[wi]
	if not (CARS.has(a[0]) and CARS.has(b[0]) and _paved(a) and _paved(b)): return false
	if _street(a) == _street(b) and absf(along.dot(dir)) > .95: return false
	return RW[a[0]] > RW[b[0]] or (RW[a[0]] == RW[b[0]] and o < wi)


func _roads(D: Dictionary) -> void:
	var place := String(D.get("area", {}).get("name", "")).to_lower()
	asphalt_key = Pick.key(place, "asphalt")
	asphalt_org = Vector2(D.get("area", {}).get("origin", [0, 0])[0], D.get("area", {}).get("origin", [0, 0])[1])
	neglect = clampf(1.0 - log(Areas.ALL.get(place, {}).get("people", 2000) / 1000.0) / log(20.0), 0.0, 1.0)
	modelled = _find_modelled(D.r, MODELLED[place]) if MODELLED.has(place) else []
	_lap("")
	_junctions(D.r)
	_lap("roads: junctions")
	for wi in D.r.size():
		var e: Array = D.r[wi]
		var cls: String = e[0]
		var p := pts(e[1])
		var w := width(e)
		if modelled.find(wi) > 0: continue  # a path on the bridge's own deck
		var own: bool = modelled.size() and modelled[0] == wi
		var deck := _deck(p, 0.0 if own else .15 if broad(e) else NAN) if _is_bridge(e) else Callable()
		var walk: bool = flank(e, 0)[2] + flank(e, 1)[2] > 0.0
		var later: bool = walk and not deck.is_valid()  # sidewalks wait for the driveways (_walks)
		var c: Array = [ROAD, _asphalt(_age(wi, p[0]) if CARS.has(cls) else .45)] if _paved(e) else [GRAVEL, _loose(e, Vector2.RIGHT)]
		if not (deck.is_valid() and planked(e)): _road(wi, p, w, c[0], c[1], deck, walk, 1 if later else 0)
		if later: walk_later.append([wi, p, w, c[0], c[1]])
		if own and place == "varnamo": _stone_bridge(p, w, deck)
		elif own: _modelled_bridge(p, deck)
		elif deck.is_valid(): _bridge(p, w + (2 * WALK if walk else 0.0), deck, wi)
		_road_lines(wi, p, w, deck)
	_lap("roads: ways")
	_railway()
	_lap("roads: railway")
	var surface := func(q: Vector2) -> float:
		var w := _water_at(q)
		return w[1] if w.size() else height(q.x, q.y)
	for raw in D.river: _course(pts(raw), Terrain.RIVER_HW, surface)
	for raw in D.stream: _course(pts(raw), Terrain.STREAM_HW, surface)
	_lap("roads: rivers")
	var flat := {"industrial": [GRAVEL, "#7a7468", .008], "parking": [ROAD, "#4a4c50", .011]}  # areas with their own surface; grassy ones tint the ground instead. A car park in a works area lies higher: at one level they flickered (Bräcke)
	var polys := []
	for raw in D.water: polys.append([raw, WATER, water_col, 0.0])
	var lakes_from: int = geo[WATER][0].size() if geo.has(WATER) else 0
	for e in D.areas: if flat.has(e[0]): polys.append([e[1], flat[e[0]][0], Color(flat[e[0]][1]), flat[e[0]][2]])
	for e in D.areas:
		if not YARDS.has(e[0]): continue
		var along := _long_side(pts(e[1]))
		var lies: float = YARDS[e[0]] + polys.size() % 5 * .0003  # two of a kind that overlap do not flicker
		if e[0] == "asphalt": polys.append([e[1], ROAD, _yard_asphalt(_centre(pts(e[1]).slice(0, -1)), along), lies])
		else: polys.append([e[1], GRAVEL, _stones(e[0], along) if STONES.has(e[0]) else _loose([], along), lies])
	for q in polys:
		var poly := pts(q[0])
		poly.remove_at(poly.size() - 1)
		if poly.size() < 3: continue
		if q[1] == WATER:  # the lake reaches under its banks; the ground draws its shore (terrain.gd)
			for grown in Geometry2D.offset_polygon(poly, Terrain.TUCK):  # the outline keeps its winding, a hole's turns the other way (until 2026-12-19 clockwise lakes were never drawn)
				if Geometry2D.is_polygon_clockwise(grown) == Geometry2D.is_polygon_clockwise(poly): _drape(grown, WATER, water_col, 0.0, surface)
			continue
		_drape(poly, q[1], q[2], q[3])
	_platforms(D.platform)
	_city_ground()
	_lap("roads: areas")
	if geo.has(WATER): _water_colour(lakes_from)
	_open_water(D)
	_lap("roads: water colour")


	var drawn := {}  # bay lines, once each
	for sl in _parking_slots():
		for sd in [-1.0, 1.0]:
			var m: Vector2 = sl[0] + sl[2] * sd * BAY_W / 2
			var key := Vector2i(roundi(m.x * 10), roundi(m.y * 10))
			if drawn.has(key): continue
			drawn[key] = true
			_ribbon(PackedVector2Array([m - sl[3] * BAY_D / 2, m + sl[3] * BAY_D / 2]), .1, .05, ROAD, Color("#d0d0c8"))
		var head: Vector2 = sl[0] + Vector2(sin(sl[1]), cos(sl[1])) * BAY_D / 2  # across its end: without it two rows back to back look like bays 10 m long
		var at := Vector2i(roundi(head.x * 10), roundi(head.y * 10))
		if drawn.has(at): continue
		drawn[at] = true
		_ribbon(PackedVector2Array([head - sl[2] * BAY_W / 2, head + sl[2] * BAY_W / 2]), .1, .05, ROAD, Color("#d0d0c8"))


# the bays of the OSM parking areas: rows of 2.5 x 5 m along the longest side, back to back with a 6 m aisle to the next pair;
# [centre, yaw of a car pulled in, across the bay, along the bay]. A bay needs its centre and corners inside the area
func _parking_slots() -> Array:
	var slots := []
	for poly in park_polys:
		var a: Vector2 = poly[0]
		var b: Vector2 = poly[1]
		for i in poly.size():
			if poly[i].distance_to(poly[(i + 1) % poly.size()]) > a.distance_to(b):
				a = poly[i]
				b = poly[(i + 1) % poly.size()]
		var u := (b - a).normalized()
		var v := Vector2(-u.y, u.x)
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in poly:
			lo = Vector2(minf(lo.x, q.dot(u)), minf(lo.y, q.dot(v)))
			hi = Vector2(maxf(hi.x, q.dot(u)), maxf(hi.y, q.dot(v)))
		var row := 0
		var vc := lo.y + BAY_D / 2
		while vc + BAY_D / 2 <= hi.y + .01:
			var dir := v if row % 2 == 0 else -v
			var uc := lo.x + BAY_W / 2
			while uc + BAY_W / 2 <= hi.x + .01:
				var c := u * uc + v * vc
				var ok := true
				for k in [Vector2(0, 0), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
					if not in_poly(c + u * k.x * (BAY_W / 2 - .1) + v * k.y * (BAY_D / 2 - .1), poly): ok = false
				if ok: slots.append([c, atan2(dir.x, dir.y), u, v])
				uc += BAY_W
			vc += BAY_D + (BAY_AISLE if row % 2 == 1 else 0.0)
			row += 1
	return slots


# a road: the carriageway narrows on a side where a house stands too close; sidewalks with kerbs where there is room.
# A sidewalk runs on across a path or a driveway with its kerb lowered, stops at a junction corner (where _junctions takes
# it round), and ramps down to the carriageway where it ends for any other reason
# part: 0 everything, 1 the carriageway only, 2 the sidewalks only (built after the plots, so they know the driveways)
func _road(wi: int, p: PackedVector2Array, w: float, cls: int, col: Color, deck: Callable, walk: bool, part := 0) -> void:
	var at := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, (maxf(deck.call(q), height(q.x, q.y)) if deck.is_valid() else height(q.x, q.y)) + y, q.y)  # a deck end never under the bank
	var kerbed := walk and not deck.is_valid()
	var y := _lift(roads[wi]) if wi < roads.size() else .04  # the fjäll's duckboard bridges keep theirs
	var worn := cls == ROAD and wi < roads.size() and CARS.has(roads[wi][0])
	var loose := cls == GRAVEL and wi < roads.size() and CARS.has(roads[wi][0]) and _loose(roads[wi], Vector2.RIGHT).a == 1.0  # a gravel road, not one laid with stones
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		var l := a.distance_to(b)
		if l < .01: continue
		var u := (b - a) / l
		var n := Vector2(-u.y, u.x)
		if cls == GRAVEL and wi < roads.size(): col = _loose(roads[wi], u)
		var dip := func(q: Vector2) -> float: return 0.0 if deck.is_valid() or wi >= roads.size() else _dip(q, y, wi, u)
		# a sidewalk ends on the bisector at each bend of its way (the mitre): run on past it, the inside of the bend would stick
		# out into the next piece's carriageway. The outside's wedge is _bend's fan
		var ma := Vector2.ZERO
		var mb := Vector2.ZERO
		if i > 0 and a.distance_to(p[i - 1]) > .01: ma = ((a - p[i - 1]).normalized() + u).normalized()
		if i < p.size() - 2 and p[i + 2].distance_to(b) > .01: mb = (u + (p[i + 2] - b).normalized()).normalized()
		for ct in cuts.get(wi, []):  # its other half stops here, so there is nothing to meet
			if ct[0] == i: ma = Vector2.ZERO
			if ct[0] == i + 1: mb = Vector2.ZERO
		if ma.dot(u) < .2: ma = Vector2.ZERO  # a hairpin: leave it
		if mb.dot(u) < .2: mb = Vector2.ZERO
		var mitre := func(q: Vector2) -> Vector2:
			if ma != Vector2.ZERO and (q - a).dot(ma) < 0: q += u * (-(q - a).dot(ma) / u.dot(ma))
			if mb != Vector2.ZERO and (q - b).dot(mb) > 0: q -= u * ((q - b).dot(mb) / u.dot(mb))
			return q
		var over := w * .25  # overlap at joints
		if loose: for m in [ma, mb]: if m != Vector2.ZERO: over = maxf(over, (w / 2 + FRINGE) * absf(m.cross(u)) / m.dot(u) + .05)  # as far as the bisector, on the outside too
		var e := u * over
		var k := maxi(1, ceili((l + over * 2.0) / 2.5))
		var a0 := a - e
		var le := l + over * 2.0
		var ts := []
		for s in k + 1: ts.append(float(s) / k)
		var low := [[], []]  # per side: [distance along, half width] where a path or driveway crosses the sidewalk
		if kerbed:
			for j in 2:
				var by := flank(roads[wi], j)
				if by[2] == 0.0: continue
				var off: Vector2 = n * (1.0 if j == 0 else -1.0) * (w / 2 + by[0] + by[1] + WALK / 2)
				for hit in _crossings(a0 + off - u * 4, b + e + off + u * 4, wi):  # past the ends too: the next piece overlaps this one
					var m: float = (hit[0] - a0 - off).dot(u)
					low[j].append([m, hit[1]])
					for dd in [-hit[1] - RAMP, -hit[1], hit[1], hit[1] + RAMP]: ts.append(clampf((m + dd) / le, 0, 1))
			for st in stops.get(wi, []):
				var m: float = (st[0] + st[1] * st[3] - a0).dot(u)
				if m > 0 and m < le: ts.append(m / le)
			ts.sort()
		var from_start := _arc_at(p, i) - over  # a0's place along the way
		var gone := []  # [from, to] along the way: a junction's own surface lies here (cuts)
		if part != 2:
			for ct in cuts.get(wi, []):
				var v := _arc_at(p, ct[0])
				gone.append([-INF if ct[0] == i else v, v + ct[2] - SEAM] if ct[1] > 0 else [v - ct[2] + SEAM, INF if ct[0] == i + 1 else v])  # with the end that runs on past the vertex
				for m in gone[-1]: if m > from_start and m < from_start + le: ts.append((m - from_start) / le)
			ts.sort()
		var cs := []
		var xs := []
		var wrapped := []  # the sample is where a sidewalk goes on round a corner: no ramp there
		for t in ts:
			if cs.size() and (t - ts[0]) * le - cs[-1][1] < .05: continue
			var c: Vector2 = a0.lerp(b + e, t)
			var x := _extents(c, n, w, walk, wi, deck.is_valid())  # [left road, right road, left walk outer, right walk outer]
			if loose and not deck.is_valid(): for j in 2: if x[j] == w / 2: x[j] += FRINGE
			var wr := false
			if kerbed:
				for st in stops.get(wi, []):
					var v: Vector2 = c - st[0]
					var al: float = v.dot(st[1])
					if absf(v.dot(st[2])) > w or al < -.01 or al > st[3] + .01: continue
					if al > st[3] - .01: wr = wr or st[4]; continue
					for j in 2: if (n * (1.0 if j == 0 else -1.0)).dot(st[2]) > 0: x[2 + j] = 0.0
			cs.append([c, (t - ts[0]) * le])
			xs.append(x)
			wrapped.append(wr)
		var kh := []  # sidewalk top per sample and side
		for s in cs.size():
			var h := [KERB_H, KERB_H]
			for j in 2:
				for lw in low[j]: h[j] = minf(h[j], _kerb(absf(cs[s][1] - lw[0]), lw[1]))
				if kerbed and xs[s][2 + j] > 0 and s > 0 and s < cs.size() - 1 and not wrapped[s] and (xs[s - 1][2 + j] <= 0 or xs[s + 1][2 + j] <= 0): h[j] = KERB_LOW
			kh.append(h)
		for s in range(1, cs.size()):
			var c0: Vector2 = cs[s - 1][0]
			var c: Vector2 = cs[s][0]
			var x0: Array = xs[s - 1]
			var x: Array = xs[s]
			var q := PackedVector2Array([c0 + n * x0[0], c + n * x[0], c - n * x[1], c0 - n * x0[1]])
			if (worn or loose) and not deck.is_valid(): for j in 4: q[j] = mitre.call(q[j])  # the pieces meet at a bend, so their wheel tracks do not cross
			var from: int = geo[cls][0].size() if geo.has(cls) else 0
			var mid: float = from_start + (cs[s - 1][1] + cs[s][1]) / 2
			if part == 2 or gone.any(func(g: Array) -> bool: return mid > g[0] and mid < g[1]) or ((q[1] - q[0]).dot(u) < .01 and (q[2] - q[3]).dot(u) < .01): pass
			elif not deck.is_valid() and (_sags(q[0], q[3]) or _sags(q[1], q[2]) or _bulges(q)):  # the ground would show through a flat quad (as grass)
				var lap := u * (.3 if (ma == Vector2.ZERO or ma.dot(u) > .99) and (mb == Vector2.ZERO or mb.dot(u) > .99) else 0.0)  # in over the flat ones beside it, which lie up to 1.5 cm off: the ground shone through the slit, seen from far off
				_drape(PackedVector2Array([q[0] - lap, q[1] + lap, q[2] + lap, q[3] - lap]), cls, col, y, Callable(), dip)
			elif deck.is_valid():  # ~1 m pieces, so a deck end follows the bank it rests on
				var g := ceili(q[0].distance_to(q[3]))
				var h := ceili(q[0].distance_to(q[1]))
				var pt := func(s2: float, t: float) -> Vector3: return at.call(q[0].lerp(q[1], s2).lerp(q[3].lerp(q[2], s2), t), y)
				for j in g:
					for i2 in h:
						quad(cls, col, pt.call(float(i2) / h, float(j) / g), pt.call(float(i2 + 1) / h, float(j) / g),
							pt.call(float(i2 + 1) / h, float(j + 1) / g), pt.call(float(i2) / h, float(j + 1) / g))
			else:  # both edges go down together where the middle does, or an end that meets another street askew stays half up
				var d0: float = dip.call(c0) if worn else 0.0
				var d1: float = dip.call(c) if worn else 0.0
				quad(cls, col, at.call(q[0], y + minf(d0, dip.call(q[0]))), at.call(q[1], y + minf(d1, dip.call(q[1]))), at.call(q[2], y + minf(d1, dip.call(q[2]))), at.call(q[3], y + minf(d0, dip.call(q[3]))))
			if worn and part != 2 and geo.has(ROAD): _wear(from, wi, a, u, w, (c0 + c) / 2)
			if loose and part != 2 and geo.has(GRAVEL): _wear_gravel(from, a, u, w)
			if loose and part != 2 and not deck.is_valid() and geo.has(GRAVEL) and geo[GRAVEL][0].size() > from:  # its grassy edge runs down into the ground: by a ditch it stood out as a ledge
				for sg in [[q[0], q[1]], [q[3], q[2]]]:
					if (sg[1] - sg[0]).dot(u) < .05: continue
					var out: Vector2 = u.orthogonal() * signf((sg[0] - a).dot(u.orthogonal())) * .15
					quad(GRAVEL, Color(1, 1, 1, .97), _on(sg[0], y), _on(sg[1], y), _on(sg[1] + out, -.02), _on(sg[0] + out, -.02))
			if worn and part != 2 and not deck.is_valid() and geo[ROAD][0].size() > from:
				for j in 2:
					if x0[2 + j] > 0 or x[2 + j] > 0 or (walk and flank(roads[wi], j)[0] + flank(roads[wi], j)[1] > 0.0): continue  # a kerb, bays or trees
					var out: Vector2 = n * (1.0 if j == 0 else -1.0) * SUPPORT
					var e0: Vector2 = q[0] if j == 0 else q[3]
					var e1: Vector2 = q[1] if j == 0 else q[2]
					if (e1 - e0).dot(u) < .05 or minf(dip.call(e0), dip.call(e1)) < 0.0: continue  # under another street
					_road_edge(e0, e1, mitre.call(e0 + out), mitre.call(e1 + out), y, _asphalt(_age(wi, e0)))
			for j in 2:
				if part == 1 or x0[2 + j] <= 0 or x[2 + j] <= 0: continue
				var sd := 1.0 if j == 0 else -1.0
				var h0: float = kh[s - 1][j]
				var h1: float = kh[s][j]
				var i0: Vector2 = mitre.call(c0 + n * sd * x0[4 + j])
				var i1: Vector2 = mitre.call(c + n * sd * x[4 + j])
				var o0: Vector2 = mitre.call(c0 + n * sd * x0[2 + j])
				var o1: Vector2 = mitre.call(c + n * sd * x[2 + j])
				if (i1 - i0).dot(u) < .01 and (o1 - o0).dot(u) < .01: continue  # wholly past the mitre
				if (i1 - i0).dot(u) < 0: i1 = i0
				if (o1 - o0).dot(u) < 0: o1 = o0
				pedestrian_edges.append([(i0 + o0) * .5, (i1 + o1) * .5, h0, h1, false])
				var span := maxf(c0.distance_to(c), .01)
				var on := _walk_on(wi, u, (c0 + c) / 2)
				var k0 := i0 + (o0 - i0).limit_length(KERB_W)
				var k1 := i1 + (o1 - i1).limit_length(KERB_W)
				for top in [[PackedVector2Array([i0, i1, k1, k0]), SOLID, KERB], [PackedVector2Array([k0, k1, o1, o0]), on[0], on[1]]]:  # the kerbstone, and the sidewalk behind it
					var sw: PackedVector2Array = top[0]
					if not deck.is_valid() and _bulges(sw): _drape(sw, top[1], top[2], 0, Callable(), func(q2: Vector2) -> float: return lerpf(h0, h1, clampf((q2 - c0).dot(u) / span, 0, 1)))
					else: quad(top[1], top[2], at.call(sw[0], h0), at.call(sw[1], h1), at.call(sw[2], h1), at.call(sw[3], h0))
				quad(SOLID, KERB, at.call(i0, .02), at.call(i1, .02), at.call(i1, h1), at.call(i0, h0))
				quad(SOLID, KERB, at.call(o0, -.05), at.call(o1, -.05), at.call(o1, h1), at.call(o0, h0))
				if not deck.is_valid() and minf(h0, h1) >= KERB_H and o0.distance_to(o1) > .65:
					var centre := (o0 + o1) * .5
					var tuft := _hash(centre.x, centre.y, 113)
					if tuft < .085:
						var edge := (o1 - o0).normalized()
						var origin: Vector3 = (at.call(o0, h0) + at.call(o1, h1)) * .5
						var axes := Basis(Vector3(edge.x, 0, edge.y), Vector3.UP, Vector3(-edge.y, 0, edge.x))
						street_wear.kerb_grass(Transform3D(axes, origin), tuft / .085)


const SEAM := .15  # metres a street runs in over the surface of the junction it stops at


func _walks() -> void:
	for r in walk_later: _road(r[0], r[1], r[2], r[3], r[4], Callable(), true, 2)


# --- what the map editor puts beside and on a carriageway (D-013): bays, a strip with trees, islands ---

const ISLE_L := 24.0  # an island's length along the street, and the way between it and the next, on the other side
const ISLE_GAP := 16.0
const ISLE_TIP := 5.0  # its ends round off over this
const ISLE_LEAD := 8  # metres before an island where cars are already past its side
var islands := []  # [[inner edge, outer edge], ...] of each island, as polylines (the editor's map)
var bays := []  # [middle, across, along] of each roadside bay
var street_trees := []  # [x, z, size, kind]
var island_bushes := []
var push_grid := {}  # 4 m cell -> [point on the centre line, how far and which way the lane is pushed there] (traffic.gd)


# points about a metre apart along a way: [point, normal to the right (longer in a bend, so an offset line keeps its distance), metres along]
static func _stations(p: PackedVector2Array) -> Array:
	var o := []
	var s := 0.0
	for i in p.size() - 1:
		var l := p[i].distance_to(p[i + 1])
		if l < .01: continue
		var u := p[i].direction_to(p[i + 1])
		var k := maxi(1, roundi(l))
		for m in k + (1 if i == p.size() - 2 else 0):
			var v := u
			if m == 0 and i > 0: v = (u + p[i - 1].direction_to(p[i])).normalized()
			if v.dot(u) < .5: v = u  # a hairpin
			o.append([p[i].lerp(p[i + 1], float(m) / k), v.rotated(PI / 2) / v.dot(u), s + l * m / k])
		s += l
	return o


func _pushed(q: Vector2) -> Vector2:  # from the centre line at q away from an island, as deep as the island is
	var best := [1.0, Vector2.ZERO]
	if push_grid.is_empty(): return best[1]
	var g := Vector2i((q / 4.0).floor())
	for dx in [-1, 0, 1]: for dz in [-1, 0, 1]:
		for v in push_grid.get(g + Vector2i(dx, dz), []): if v[0].distance_to(q) < best[0]: best = [v[0].distance_to(q), v[1]]
	return best[1]


# 0 free, 1 a driveway or a path crosses here (paved, nothing on it), 2 not this street's ground
func _beside(q: Vector2, wi: int) -> int:
	if near_building(q.x, q.y, .5) or terrain.in_underpass(q) or _wet(q.x, q.y) or _in_mouth(q, wi) or _in_other_road(q, wi, true): return 2
	return 1 if _on_drive(q, .5) or _in_other_road(q, wi) else 0


func _raised(a0: Vector2, a1: Vector2, b1: Vector2, b0: Vector2, col: Color, cls: int, y: float) -> void:
	if a0.distance_to(b0) + a1.distance_to(b1) > .02: _drape(PackedVector2Array([a0, a1, b1, b0]), cls, col, y)


func _kerb_stone(a: Vector2, b: Vector2, into: Vector2) -> void:  # a kerb's face towards the carriageway and its top, 14 cm wide
	quad(SOLID, KERB, _on(a, .0), _on(b, .0), _on(b, KERB_H + .01), _on(a, KERB_H + .01))
	quad(SOLID, KERB, _on(a, KERB_H + .01), _on(b, KERB_H + .01), _on(b + into, KERB_H + .01), _on(a + into, KERB_H + .01))


func _street_sides(wi: int) -> void:
	var e: Array = roads[wi]
	var st := _stations(pts(e[1]))
	if st.size() < 3: return
	var hw := width(e) / 2
	var total: float = st[-1][2]
	var lawn := Color("#5a7238")
	var tar := [ROAD, _asphalt(_age(wi, st[0][0]))] if _paved(e) else [GRAVEL, _loose(e, st[0][0].direction_to(st[-1][0]))]
	for j in 2:
		var sd := 1.0 if j == 0 else -1.0
		var by := flank(e, j)
		var at := func(i: int, off: float) -> Vector2: return st[i][0] + st[i][1] * sd * off
		if by[0] > 0.0:
			var run := 0
			for i in st.size():
				var state := 2 if i == st.size() - 1 else _beside(at.call(i, hw + by[0] / 2).lerp(at.call(i + 1, hw + by[0] / 2), .5), wi)
				if state < 2: _raised(at.call(i, hw - .05), at.call(i + 1, hw - .05), at.call(i + 1, hw + by[0]), at.call(i, hw + by[0]), tar[1], tar[0], .035)
				if state == 0: continue
				_bays(st, run, i, sd, hw, wi)
				run = i + 1
		if by[1] > 0.0:
			var a: float = hw + by[0]
			var next := 0.0
			var on := _walk_on(wi, st[0][0].direction_to(st[-1][0]), st[0][0])
			for i in st.size() - 1:
				var q: Vector2 = at.call(i, a + by[1] / 2)
				var state := maxi(_beside(q, wi), _beside(at.call(i + 1, a + by[1] / 2), wi))
				if by[2] > 0.0 and state < 2 and _extents(st[i][0], st[i][1].normalized(), hw * 2, true, wi, false)[2 + j] > 0.0:
					if state == 1: _raised(at.call(i, a - .05), at.call(i + 1, a - .05), at.call(i + 1, a + by[1]), at.call(i, a + by[1]), on[1], on[0], .05)
					else:
						_raised(at.call(i, a), at.call(i + 1, a), at.call(i + 1, a + by[1]), at.call(i, a + by[1]), lawn, GRASS, KERB_H)
						_kerb_stone(at.call(i, a), at.call(i + 1, a), st[i][1].normalized() * sd * .14)
				if state == 0 and st[i][2] >= next and st[i][2] > 6.0 and st[i][2] < total - 6.0 and not _on_drive(q, 1.5):
					street_trees.append([q.x, q.y, .5 + .12 * _hash(q.x, q.y, 131), LEAFY])
					next = st[i][2] + 9.0
	if hand(e).has("islands"): _islands(wi, st, 1.0 if e[10].islands == "right" else -1.0)


func _bays(st: Array, from: int, to: int, sd: float, hw: float, wi: int) -> void:  # the marked bays in a free stretch, about half of them taken
	var n := floori((st[to][2] - st[from][2]) / PARK_L)
	var line := func(q: Vector2, d: Vector2) -> void: _ribbon(PackedVector2Array([q, q + d * PARK_W]), .1, .05, ROAD, Color("#d0d0c8"))
	for b in n + 1:
		var i := from
		while i < to and st[i][2] < st[from][2] + b * PARK_L: i += 1
		var d: Vector2 = st[i][1].normalized() * sd
		if _paved(roads[wi]): line.call(st[i][0] + d * hw, d)
		if b == n: continue
		var m := mini(i + int(PARK_L / 2), to)
		d = st[m][1].normalized() * sd
		var q: Vector2 = st[m][0] + d * (hw + PARK_W / 2 + .05)
		bays.append([q, d, d.rotated(-PI / 2)])
		if _hash(q.x, q.y, 132) > BAY_TAKEN or _near_car(q, 2.6): continue
		var type := CarModels.pick(_hash(q.x, q.y, 133))
		var along := d.rotated(-PI / 2) * sd  # on the right one parks along the way, on the left against it
		var yaw := atan2(along.x, along.y)
		var o := {x = q.x, z = q.y, r = yaw, hl = 2.4, hw = 1.0}
		cars[type].append([q.x, q.y, yaw, PAINT[type][int(_hash(q.x, q.y, 134) * PAINT[type].size()) % PAINT[type].size()], false, null, null, o])
		out.obstacles.append(o)


# islands of grass within kerbs, from the right and the left by turns, that the carriageway winds between (as Villagatan in Moheda has).
# One gives way to driveways, side streets and bends: the longest free part of its place is built, or nothing where that is under 8 m
func _islands(wi: int, st: Array, first: float) -> void:
	var hw := width(roads[wi]) / 2
	var deep := clampf(hw * 2 - 5.0, 1.0, 4.0)  # 5 m of carriageway is left, on a narrow street less
	var total: float = st[-1][2]
	var count := floori((total - 24.0 + ISLE_GAP) / (ISLE_L + ISLE_GAP))
	var start := (total - count * (ISLE_L + ISLE_GAP) + ISLE_GAP) / 2
	for k in count:
		var sd := first if k % 2 == 0 else -first
		var s0 := start + k * (ISLE_L + ISLE_GAP)
		var best := [0, 0]
		var from := -1
		for i in st.size():
			var free: bool = st[i][2] >= s0 and st[i][2] <= s0 + ISLE_L \
				and absf(st[maxi(i - 6, 0)][1].angle_to(st[mini(i + 6, st.size() - 1)][1])) < .2  # not in a bend, where cars cut the corner
			for m in 6: free = free and _beside(st[i][0] + st[i][1] * sd * (hw + .3 - (deep + .3) * m / 5), wi) == 0
			if free and from < 0: from = i
			if free and i - from > best[1] - best[0]: best = [from, i]
			if not free: from = -1
		if st[best[1]][2] - st[best[0]][2] < 8.0: continue
		var len: float = st[best[1]][2] - st[best[0]][2]
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for i in range(best[0], best[1] + 1):
			var to_end := minf(st[i][2] - st[best[0]][2], st[best[1]][2] - st[i][2])
			var d := deep * sin(minf(to_end / ISLE_TIP, 1.0) * PI / 2)
			inner.append(st[i][0] + st[i][1] * sd * (hw - d))
			outer.append(st[i][0] + st[i][1] * sd * hw)
		islands.append([inner, outer])
		for i in range(maxi(best[0] - ISLE_LEAD, 0), mini(best[1] + ISLE_LEAD + 1, st.size())): push_grid.get_or_add(Vector2i((st[i][0] / 4.0).floor()), []).append([st[i][0], -st[i][1].normalized() * sd * deep])
		var planted := _hash(inner[0].x, inner[0].y, 135) < .6
		for i in inner.size() - 1:
			var o: Vector2 = (outer[i] - st[best[0] + i][0]).normalized()
			_raised(inner[i], inner[i + 1], outer[i + 1], outer[i], Color("#5a7238"), GRASS, KERB_H)
			_kerb_stone(inner[i], inner[i + 1], o * .14)
			quad(GRASS, Color("#5a7238"), _on(outer[i], KERB_H), _on(outer[i + 1], KERB_H), _on(outer[i + 1] + o * .6, -.03), _on(outer[i] + o * .6, -.03))
			var s: float = st[best[0] + i][2] - st[best[0]][2]
			var m := inner[i].lerp(outer[i], .55)
			if planted and s > 4.0 and s < len - 4.0 and deep > 1.5: island_bushes.append([m.x, m.y, .7 + .5 * _hash(m.x, m.y, 136)])
		if not planted and deep > 1.5:
			for f in [.3, .7]:
				var m := inner[int(inner.size() * f)].lerp(outer[int(inner.size() * f)], .55)
				street_trees.append([m.x, m.y, .5 + .15 * _hash(m.x, m.y, 137), BIRCH])


func _in_sight(q: Vector2) -> bool:
	for t in sight_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
		if Geometry2D.point_is_inside_triangle(q, t[0], t[1], t[2]): return true
	return false


func _on_drive(q: Vector2, m: float) -> bool:  # on a plot's driveway, or within m of it
	for d in drive_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
		if seg_dist(q, d[0], d[1]) < d[2] + m: return true
	return false


# a sidewalk's top at distance d from the middle of a crossing of half width hw: lowered across it, then up a ramp
static func _kerb(d: float, hw: float) -> float: return KERB_LOW if d <= hw else lerpf(KERB_LOW, KERB_H, minf((d - hw) / RAMP, 1.0))


# the paths, service roads and plot driveways that cross the line q0-q1 (a sidewalk's middle): [point, half width along the line]
func _crossings(q0: Vector2, q1: Vector2, wi: int) -> Array:
	var o := []
	var seen := {}
	for cell in _cells(Rect2(q0, Vector2.ZERO).expand(q1)):
		for s in seg_grid.get(cell, []):
			if s[3] == wi or not CROSS.has(s[2]) or seen.has(s): continue
			seen[s] = true
			if not _level(roads[s[3]]): continue
			var hit = Geometry2D.segment_intersects_segment(q0, q1, s[0], s[1])
			if hit == null or terrain.in_underpass(hit): continue
			var sn := absf((s[1] - s[0]).normalized().cross((q1 - q0).normalized()))
			o.append([hit, seg_w(s) / 2 / maxf(sn, .5) + (CORNER_R.service if s[2] == "service" else .2)])
	for cell in _cells(Rect2(q0, Vector2.ZERO).expand(q1)):
		for d in drive_grid.get(cell, []):
			if seen.has(d): continue
			seen[d] = true
			var hit = Geometry2D.segment_intersects_segment(q0, q1, d[0], d[1])
			if hit == null: continue
			var sn := absf((d[1] - d[0]).normalized().cross((q1 - q0).normalized()))
			o.append([hit, d[2] / maxf(sn, .5) + .3])
	return o


static func _level(e: Array) -> bool: return e.size() < 4 or e[3] == ""  # neither bridge nor tunnel


# how far a way's ribbon floats over the ground: where two overlap (a footway on a gravel road's end, paved meeting gravel at a
# node), the one drawn higher wins instead of both fighting at one depth: paved car roads, gravel ones, then paths
# where a way runs onto one that lies higher (a gravel road's or a path's end on a car road), it goes down to 5 mm over the ground
# under it: the higher one's flat quads sag to 3 cm over the ground between corners (_bulges), and the lower one showed through in patches
func _covers(s: Array, q: Vector2) -> bool:  # a piece of road ends square, a quarter of its width past its point (_road)
	var u: Vector2 = (s[1] - s[0]).normalized()
	return (q - s[0]).dot(u) > -seg_w(s) / 4 and (q - s[1]).dot(u) < seg_w(s) / 4


var _over := {}  # lookup cell -> the pieces of other ways that lie over the one asked about, mostly none
var _over_of := []


func _dip(q: Vector2, y: float, wi := -1, dir := Vector2.ZERO) -> float:
	if _over_of != [y, wi, dir]:
		_over_of = [y, wi, dir]
		_over.clear()
	var c := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
	if not _over.has(c):
		_over[c] = []
		for s in seg_grid.get(c, []):
			if s[3] == wi: continue
			var above := _lift(roads[s[3]]) > y + .001
			if above or (wi >= 0 and _on_top(s[3], wi, (s[1] - s[0]).normalized(), dir)): _over[c].append([s, above, seg_w(s) / 2])
	for o in _over[c]:
		var s: Array = o[0]
		if seg_dist(q, s[0], s[1]) < o[2] and not _stops_at(s[3], q) and (o[1] or _covers(s, q)): return minf(.005 - y, 0.0)
	return 0.0


func _stops_at(wi: int, q: Vector2) -> bool:  # q is by a junction way wi stops short of
	return cuts.get(wi, []).any(func(c: Array) -> bool: return q.distance_to(c[3]) < c[2])


func _lift(e: Array) -> float: return (.04 if CARS.has(e[0]) else .025) - (0.0 if _paved(e) else .005)


const STONES := {cobble = 0.0, sett = 1.0, sett_square = .5}  # a way's surface (e[2]) and an area's kind: rounded cobbles, or sawn setts, oblong or square. The green that tells the shader which

const YARDS := {gravel = .0135, asphalt = .016, cobble = .0185, sett = .0185, sett_square = .0185}  # an area's kind that is laid ground, and how high it lies: over a car park, under the ways


# gravel, or stones with their courses across dir: the shader lays them (world.gdshader laid) where the alpha is under .75, r is the direction
static func _loose(e: Array, dir: Vector2) -> Color:
	return _stones(e[2], dir) if e.size() > 2 and STONES.has(e[2]) else Color("#a38c6b")


func _walk_on(wi: int, along: Vector2, q: Vector2) -> Array:  # [class, colour] of way wi's sidewalks at q
	var kind: String = hand(roads[wi]).get("walk_surface", "") if wi < roads.size() else ""
	return [GRAVEL, _stones(kind, along)] if STONES.has(kind) else [ROAD, Color(_age(wi, q), fposmod(along.angle(), PI) / PI, _neglect(roads[wi]), WALK_A) if wi < roads.size() else _asphalt(.45)]


func _walk_round(A: Array, B: Array, q: Vector2) -> Array:  # round a corner or bend between two arms: stone if either has it, laid one way all along
	var on := _walk_on(A[2], A[1], q)
	return on if on[0] == GRAVEL else _walk_on(B[2], B[1], q)


static func _stones(kind: String, along: Vector2) -> Color: return Color(fposmod(along.angle(), PI) / PI, STONES[kind], 0, .5)


# The middle of a city (Experiment, D-038): where the land cover has little but houses, ways and other hard ground (NMD 51-53) for 250 m each way, what is not
# green there is laid ground between the houses, not lawn. No town smaller than Jönköping reaches CITY: Jokkmokk comes to .70, Moheda to .59.
const CITY := .72
const CITY_R := 25  # cells each way
var city := PackedFloat32Array()  # by the land cover's points, 0-1, laid from .5; empty in a place with none

func _find_city(D: Dictionary) -> void:
	city = PackedFloat32Array()
	if cover.is_empty() or sketch: return
	var n: int = cover.n
	var hard := PackedInt32Array()  # sums over all points north-west of each, so any square's is four look-ups
	var dry := PackedInt32Array()
	hard.resize((n + 1) * (n + 1))
	dry.resize((n + 1) * (n + 1))
	for j in n:
		for i in n:
			var k: int = cover.c[j * n + i]
			var at := (j + 1) * (n + 1) + i + 1
			hard[at] = hard[at - 1] + hard[at - n - 1] - hard[at - n - 2] + int(k >= 51 and k <= 53)
			dry[at] = dry[at - 1] + dry[at - n - 1] - dry[at - n - 2] + int(k != 61 and k != 62)
	var sum := func(S: PackedInt32Array, i: int, j: int, r: int) -> float:
		var a := maxi(i - r, 0)
		var b := mini(i + r + 1, n)
		var c := maxi(j - r, 0) * (n + 1)
		var d := mini(j + r + 1, n) * (n + 1)
		return S[d + b] - S[d + a] - S[c + b] + S[c + a]
	# The square next door sees only its own half, so on the side itself both go by the one row of points they share, and further in by more and more of the land round about
	# shortcut: in the last 250 m of a side, where one of the two ends, it sees less of that row, and grass may meet asphalt there. When someone walks such a corner: give the squares their neighbours' land cover
	var side := func(S: PackedInt32Array, i: int, j: int, r: int) -> float:  # along the nearest side, r points each way from the one closest
		var o := n + 1
		if mini(i, n - 1 - i) <= mini(j, n - 1 - j):
			var x := 0 if i * 2 < n else n - 1
			var c := maxi(j - r, 0) * o
			var d := mini(j + r + 1, n) * o
			return S[d + x + 1] - S[d + x] - S[c + x + 1] + S[c + x]
		var y := (0 if j * 2 < n else n - 1) * o
		var a := maxi(i - r, 0)
		var b := mini(i + r + 1, n)
		return S[y + o + b] - S[y + o + a] - S[y + b] + S[y + a]
	var any := false
	var out_ := PackedFloat32Array()
	out_.resize(n * n)
	for j in n:
		for i in n:
			var share: float = sum.call(hard, i, j, CITY_R) / maxf(sum.call(dry, i, j, CITY_R), 390.0)  # at least a seventh of the square is land
			var near: float = sum.call(hard, i, j, 1)
			var off := mini(mini(i, n - 1 - i), mini(j, n - 1 - j))
			if off < CITY_R: share = lerpf(side.call(hard, i, j, CITY_R) / maxf(side.call(dry, i, j, CITY_R), 8.0), share, off / float(CITY_R))
			if off == 0: near = 3.0 * side.call(hard, i, j, 1)
			if share < CITY: continue
			out_[j * n + i] = (near + 2.0 * sum.call(hard, i, j, 0)) / 11.0
			any = true
	if not any: return
	for e in D.areas:  # a park's paths and trees count as hard here and there
		if not e[0] in ["park", "grave_yard"]: continue
		var p := pts(e[1])
		var box := Rect2(p[0], Vector2.ZERO)
		for q in p: box = box.expand(q)
		for j in range(maxi(floori((box.position.y - cover.x0) / cover.step), 0), mini(ceili((box.end.y - cover.x0) / cover.step) + 1, n)):
			for i in range(maxi(floori((box.position.x - cover.x0) / cover.step), 0), mini(ceili((box.end.x - cover.x0) / cover.step) + 1, n)):
				if in_poly(Vector2(cover.x0 + i * cover.step, cover.x0 + j * cover.step), p): out_[j * n + i] = 0.0
	city = out_


const CITY_SLOPE := .22
func _city_slopes() -> void:  # nobody lays asphalt on a bank: where the ground is steeper than this it is grass
	for k in city.size():
		if city[k] <= 0.0: continue
		var x: float = cover.x0 + k % int(cover.n) * cover.step
		var z: float = cover.x0 + k / int(cover.n) * cover.step
		if Vector2(height(x + 4, z) - height(x - 4, z), height(x, z + 4) - height(x, z - 4)).length() / 8.0 > CITY_SLOPE: city[k] = 0.0


func in_city(q: Vector2) -> bool:  # on the laid ground of a city's middle
	if city.is_empty(): return false
	var u := (q - Vector2(cover.x0, cover.x0)) / float(cover.step)
	var i := clampi(floori(u.x), 0, cover.n - 2)
	var j := clampi(floori(u.y), 0, cover.n - 2)
	var k: int = j * cover.n + i
	var f := (u - Vector2(i, j)).clampf(0.0, 1.0)
	return lerpf(lerpf(city[k], city[k + 1], f.x), lerpf(city[k + cover.n], city[k + cover.n + 1], f.x), f.y) > .5


const OPEN_WATER := 300.0  # a lake this wide where the map ends goes on to the horizon
func _open_water(D: Dictionary) -> void:
	var half: float = D.height.get("half", -terrain.x0)
	for s: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var open := func(d: Vector2) -> bool: return not D.get("beside", []).any(func(b: Array) -> bool: return b[0] == d)
		if not open.call(s): continue
		var u := Vector2(absf(s.y), absf(s.x))
		var side := PackedVector2Array([s * (half - .5) - u * half, s * (half - .5) + u * half])
		for wp in terrain.wpolys:
			for part in Geometry2D.intersect_polyline_with_polygon(side, wp[0]):
				if part[0].distance_to(part[-1]) < OPEN_WATER: continue
				var y: float = terrain.near_water((part[0] + part[-1]) / 2.0)[1]
				var v := PackedVector3Array()
				for q: Vector2 in [part[0], part[-1], part[-1], part[0]]:
					if v.size() >= 2: q += s * 1900.0 + u * (signf(q.dot(u)) * 1900.0 if absf(q.dot(u)) > half - 1.0 and open.call(u * signf(q.dot(u))) else 0.0)  # past what the camera sees; at a corner the other side does its half, or the square there its own
					v.append(Vector3(q.x, y, q.y))
				if (part[-1] - part[0]).cross(s) < 0.0: v = PackedVector3Array([v[1], v[0], v[3], v[2]])
				quad(WATER, water_col, v[0], v[1], v[2], v[3])


func _city_ground() -> void:
	if city.is_empty(): return
	var n: int = cover.n
	var lay := func(p: PackedVector2Array) -> void:
		for i in p.size(): p[i] = Vector2(cover.x0, cover.x0) + p[i] * float(cover.step)
		_drape(p, ROAD, Color(.5, 0, neglect * .4, .355), .0065)  # under everything else that is laid
	for j in n - 1:
		var from := -1  # squares laid all over go together, along the row
		for i in n:
			var k := j * n + i
			var v := [0.0, 0.0, 0.0, 0.0] if i == n - 1 else [city[k], city[k + 1], city[k + n + 1], city[k + n]]
			if v.min() > .5:
				if from < 0: from = i
				continue
			if from >= 0: lay.call(PackedVector2Array([Vector2(from, j), Vector2(i, j), Vector2(i, j + 1), Vector2(from, j + 1)])); from = -1
			if v.max() <= .5: continue
			var p := PackedVector2Array()  # the part of the square where it is over .5
			for c in 4:
				var a := Vector2(i + int(c == 1 or c == 2), j + int(c > 1))
				var b := Vector2(i + int(c == 0 or c == 1), j + int(c == 1 or c == 2))
				if v[c] > .5: p.append(a)
				if (v[c] > .5) != (v[(c + 1) % 4] > .5): p.append(a.lerp(b, (.5 - v[c]) / (v[(c + 1) % 4] - v[c])))
			if p.size() > 2: lay.call(p)


static func _long_side(p: PackedVector2Array) -> Vector2:
	var best := Vector2.ZERO
	for i in p.size(): if p[i].distance_to(p[i - 1]) > best.length(): best = p[i] - p[i - 1]
	return best


func _paved(e: Array) -> bool:  # asphalt: it wears, and carries painted lines
	var surf: String = e[2] if e.size() > 2 else ""
	return surf == "paved" or (surf == "" and PAVED.search(e[0]) != null)


# ---------- road lines, delineator posts, snow stakes (#120, Experiment) ----------
# Trafikverket's rules for state roads, VGU 2024 (consultation version): tables 12.6 and 12.9, K237678 (centre line), 12.2.2.1 (posts).
static func _adt(e: Array) -> int: return int(e[8]) if e.size() > 8 else 0  # vehicles a day (NVDB); counted on the state's roads, so 0 is mostly a municipal or private one

# out of town: the signed limit, or without one no house within 40 m of its middle. That is a guess for the few NVDB does not know
func _rural(e: Array) -> bool:
	if e.size() > 5 and int(e[5]) > 0: return int(e[5]) >= 60
	var p := pts(e[1])
	var m := _along(p, 0, 1, _length(p) / 2)
	return not m.is_empty() and not near_building(m[0].x, m[0].y, 40.0)


static func _length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
	return l


# on another car road's carriageway or a junction's corner, where a line along road wi breaks off (beside that road, not past its end: a way
# that carries on, or the far side of a side road's mouth, breaks nothing)
func _in_mouth(q: Vector2, wi: int) -> bool:
	var g := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
	for s in seg_grid.get(g, []):
		if s[3] == wi or not CARS.has(s[2]): continue
		var d: Vector2 = s[1] - s[0]
		var t := (q - Vector2(s[0])).dot(d) / maxf(d.length_squared(), .01)
		if t > 0.0 and t < 1.0 and seg_dist(q, s[0], s[1]) < seg_w(s) / 2 + .3: return true
	for poly in corner_grid.get(g, []): if in_poly(q, poly): return true
	return false


func _road_lines(wi: int, p: PackedVector2Array, w: float, deck: Callable) -> void:
	var e: Array = roads[wi]
	var through: bool = e[0] in ["tertiary", "storgata", "secondary"]
	if not _paved(e) or not (through or _adt(e) > 0) or e[3] == "tunnel": return
	var rural := _rural(e)
	var broad: bool = rural and (_adt(e) >= 2000 or e[0] == "secondary")
	var lw := .15 if broad else .1
	var white := Color("#b8b8b0")
	var total := _length(p)
	var dash := func(s: float, l: float, off: float) -> void:
		var a := _along(p, 0, 1, s)
		var b := _along(p, 0, 1, s + l)
		if a.is_empty() or b.is_empty(): return
		var qa: Vector2 = a[0] + Vector2(-a[1].y, a[1].x) * off
		var qb: Vector2 = b[0] + Vector2(-b[1].y, b[1].x) * off
		if off != 0.0 and not deck.is_valid() and _walk_at(wi, a[0], Vector2(-a[1].y, a[1].x) * signf(off)): return  # a kerb there instead
		if qa.distance_to(qb) < l * .5 or _in_mouth(qa, wi) or _in_mouth(qb, wi): return
		line_m[wi] = line_m.get(wi, Vector2.ZERO) + (Vector2(l, 0) if off == 0.0 else Vector2(0, l))
		_ribbon(PackedVector2Array([qa, qb]), lw, .05, ROAD, white, deck)
	if motorway(e):  # two lanes of 3.75 m, a narrow shoulder on the left and a wide one on the right (_streets in traffic.gd drives there)
		var s := 0.0
		while s < total:
			for off: float in [-4.5, 3.0]: dash.call(s, minf(10.0, total - s), off)
			if fmod(s, 20.0) == 0.0 and s + 3 < total: dash.call(s, 3.0, -.75)
			s += 10.0
		return
	if w >= (7.0 if one_way(e) else 5.5):
		var s := 2.0
		while s + 3 < total:
			dash.call(s, 3.0, 0.0)
			s += 12.0 if rural else 6.0
	if _adt(e) > 0:
		for off in [w / 2 - .25, .25 - w / 2]:
			var s := .5
			while s + 1 < total:
				dash.call(s, 1.0, off)
				s += 3.0


# Posts where NVDB has them, else stakes along the state's country roads (that every such road is staked is our guess; the 60 m, the
# colours and the lean are Trafikverket's SBV: r4_se_snow_pole in experiments/09-regional-data/catalog.json). No random numbers.
func _road_posts() -> void:
	var posts := []
	var stakes := []
	var signs: Array = []
	for k in traffic_signs: signs.append_array(traffic_signs[k])
	for wi in roads.size():
		var e: Array = roads[wi]
		if _adt(e) == 0 or e[3] == "tunnel" or _is_bridge(e): continue
		var lined: bool = e.size() > 9 and int(e[9]) == 1
		if not lined and not _rural(e): continue
		var p := pts(e[1])
		var total := _length(p)
		var s := minf(12.0, total / 2)
		while s < total:
			var c := _along(p, 0, 1, s)
			if c.is_empty(): break
			var t: Vector2 = c[1]
			for side in [1.0, -1.0]:  # +1: right of the way's direction
				var q: Vector2 = c[0] + Vector2(-t.y, t.x) * side * (width(e) / 2 + (1.0 if lined else .3))
				if _in_mouth(q, wi) or _on_drive(q, .3) or _walk_at(wi, c[0], Vector2(-t.y, t.x) * side) or near_building(q.x, q.y, .5) or _wet(q.x, q.y) or on_deck(q, .5) or terrain.in_underpass(q) or _near_car(q, .3) or _on_way(q, q, .06): continue
				if signs.any(func(o: Array) -> bool: return Vector2(o[0], o[1]).distance_to(q) < .8): continue
				(posts if lined else stakes).append([q.x, q.y, atan2(-t.x * side, -t.y * side), side])  # its front meets the traffic on its own side
				if lined: block(q, q, .06)
			s += (25.0 if _bend_radius(p, s) < 700.0 else 100.0) if lined else 60.0
	road_posts = {posts = posts, stakes = stakes}
	var place := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]), Vector3(it[0], 0, it[1]))
	var P := StreetProps.delineator()
	for k in P:
		var c := Color({White = "#e8e8e0", Black = "#1c1e20", Glass = "#f4f4ee"}[k])
		var g := inst(P[k], posts, place, func(_it) -> Color: return c)
		if not g.is_empty(): g.far = 250.0
	var lean := func(it: Array, _i: int) -> Transform3D:  # 5-15 degrees out from the road
		var b := Basis(Vector3.UP, it[2])
		return Transform3D(Basis(b.z, -deg_to_rad(5.0 + 10.0 * _hash(it[0], it[1], 121))) * b, Vector3(it[0], 0, it[1]))
	var S := StreetProps.snow_stake()
	for k in S:
		var c := Color({Pole = "#d8541e", Glass = "#f4f4ee"}[k])
		var g := inst(S[k], stakes, lean, func(_it) -> Color: return c, STAKE)
		if not g.is_empty(): g.far = 200.0
	print("road posts: %d delineators, %d snow stakes" % [posts.size(), stakes.size()])


static func _bend_radius(p: PackedVector2Array, s: float) -> float:  # over 50 m
	var a := _along(p, 0, 1, maxf(s - 25.0, 0.0))
	var b := _along(p, 0, 1, minf(s + 25.0, _length(p) - .1))
	if a.is_empty() or b.is_empty(): return INF
	return Vector2(a[0]).distance_to(b[0]) / maxf(absf(Vector2(a[1]).angle_to(b[1])), .0001)


# ---------- junctions ----------
# At every node of the car roads: where roads meet, each corner between neighbouring arms is rounded with a fillet of
# carriageway, and a sidewalk follows the corner round to the side road, ending there at a lowered kerb (a crossing).
# A driveway (service) only gets a small fillet: the sidewalk runs on across it (see _road). Where a road bends, the
# outside of the bend is filled with a fan, sidewalk and all, so the joint shows no notch.
func _junctions(R: Array) -> void:
	var at := {}  # node (decimetres) -> [[way index, vertex index]]
	for wi in R.size():
		var e: Array = R[wi]
		if not CARS.has(e[0]) or not _level(e): continue
		for i in e[1].size():
			var key := Vector2i(roundi(e[1][i][0] * 10), roundi(e[1][i][1] * 10))
			if not at.has(key): at[key] = []
			at[key].append([wi, i])
	var used := {}  # how many ways of any kind (paths, bridges and tunnels too) touch each node: a dead end has one
	for e in R:
		for q in e[1]:
			var k := Vector2i(roundi(q[0] * 10), roundi(q[1] * 10))
			used[k] = used.get(k, 0) + 1
	for key in at:
		var node := Vector2(key) / 10.0
		var arms := []  # [angle, direction, way index, length of its first segment]
		for h in at[key]:
			var p := pts(R[h[0]][1])
			for nb in [h[1] - 1, h[1] + 1]:
				if nb < 0 or nb >= p.size(): continue
				var d := p[nb] - p[h[1]]
				var far := d.length()  # how far the arm runs straight on, over the points of a gentle bend
				var k: int = 2 * nb - h[1]
				while d.length() > .5 and k >= 0 and k < p.size() and absf((p[k] - p[h[1]]).cross(d.normalized())) < .3:
					far = p[h[1]].distance_to(p[k])
					k += nb - h[1]
				if d.length() > .5: arms.append([d.angle(), d.normalized(), h[0], d.length(), h[1], nb - h[1], far])  # ..., its node's index, the step along the way, how far it runs almost straight
		if arms.size() >= 2: junction_arms.append([node, arms])
		if arms.size() == 1 and used[key] == 1 and arms[0][4] in [0, roads[arms[0][2]][1].size() - 1]: _turning_circle(node, arms[0])  # a road's end, not two points of it close together
		if arms.size() == 2: _bend(node, arms[0], arms[1])
		if arms.size() < 3: continue
		arms.sort_custom(func(a, b): return a[0] < b[0])
		var ends := []
		fillets.clear()
		for i in arms.size():
			ends += _corner(node, arms[i], arms[(i + 1) % arms.size()])
		_junction(node, arms)
		for i in ends.size():  # two sidewalks ending either side of the same side street: a zebra crossing between them
			for j in range(i + 1, ends.size()):
				if ends[i][0] == ends[j][0] and ends[i][1].dot(ends[j][1]) > .99: _zebra(ends[i], ends[j])
	for tri_ in sight:
		var r := Rect2(tri_[0], Vector2.ZERO).expand(tri_[1]).expand(tri_[2])
		for c in _cells(r):
			if not sight_grid.has(c): sight_grid[c] = []
			sight_grid[c].append(tri_)
	for poly in street_area:
		var r := Rect2(poly[0], Vector2.ZERO)
		for q in poly: r = r.expand(q)
		for c in _cells(r):
			if not corner_grid.has(c): corner_grid[c] = []
			corner_grid[c].append(poly)


# One surface under the whole junction, so no grass shows between its pieces: every corner, and each street that ends here. The street that runs
# straight on through it is drawn on top as anywhere else, wheel tracks and all; the others stop in a straight seam where the corners' rounding ends.
# With no such street (a turn, or two of different asphalt meeting) all of them stop, and the middle is plain
func _junction(node: Vector2, arms: Array) -> void:
	var main := []
	var best := -INF
	for i in arms.size():
		for j in range(i + 1, arms.size()):
			var a: Array = roads[arms[i][2]]
			var b: Array = roads[arms[j][2]]
			var straight: float = -arms[i][1].dot(arms[j][1])
			if straight < .9 or _paved(a) != _paved(b) or (STONES.has(a[2]) or STONES.has(b[2])) and a[2] != b[2] or _street(a) != _street(b) or absf(width(a) - width(b)) > 1.0: continue
			var score: float = RW[a[0]] + straight + (10.0 if _paved(a) else 0.0)
			if score > best:
				best = score
				main = [arms[i], arms[j]]
	var lead: Array = main[0] if main.size() else arms[0]
	if main.is_empty(): for a in arms: if _paved(roads[a[2]]) and not _paved(roads[lead[2]]) or _paved(roads[a[2]]) == _paved(roads[lead[2]]) and width(roads[a[2]]) > width(roads[lead[2]]): lead = a
	var under := fillets.map(func(f: Array) -> PackedVector2Array: return f[0])
	for a in arms:
		if main.has(a): continue
		var hw := width(roads[a[2]]) / 2
		var reach := hw
		for f in fillets: for k in [1, 3]: if f[k] == a: reach = maxf(reach, f[k + 1])
		for b in arms:  # clear of its neighbours' edges, however sharp the angle
			var dot: float = a[1].dot(b[1])
			if b != a and dot > -.2 and dot < .995: reach = maxf(reach, (width(roads[b[2]]) / 2 + hw * absf(dot)) / sqrt(1.0 - dot * dot))
		reach = minf(reach, 25.0)
		var p := pts(roads[a[2]][1])
		var left := reach
		var i: int = a[4]
		while left > 0 and i + a[5] >= 0 and i + a[5] < p.size():
			var l := p[i].distance_to(p[i + a[5]])
			if l > .01:
				var u := (p[i + a[5]] - p[i]) / l
				var n := u.orthogonal() * hw
				var c0 := p[i] - (u * hw * .5 if i != a[4] else Vector2.ZERO)
				var c1 := p[i] + u * (left if left < l else l + hw * .5)
				under.append(PackedVector2Array([c0 + n, c1 + n, c1 - n, c0 - n]))
			left -= l
			i += a[5]
		cuts.get_or_add(a[2], []).append([a[4], a[5], reach, node])
	var bare: bool = not _paved(roads[lead[2]]) and _loose(roads[lead[2]], lead[1]).a == 1.0  # gravel meeting gravel
	if main.is_empty() or main[0][1].dot(main[1][1]) > -.999:  # the outside of a slight turn
		var disc := PackedVector2Array()
		for k in 16: disc.append(node + Vector2.from_angle(TAU * k / 16) * (width(roads[lead[2]]) / 2))
		under.append(disc)
	var y := (.028 if _paved(roads[lead[2]]) else .02) - .004 * (junction_arms.size() % 3)  # two junctions that reach each other lie at different levels, or their asphalts would flicker
	if bare: _gravel_junction(node, arms, main); return
	for poly in under: _plain(poly, lead[2], node, lead[1], y)


# Where gravel roads meet: one surface over them all in small squares, each point as far in from the nearest edge as the widest place there gives, so
# the wheel tracks run together and the edge is as ragged as the roads' (world.gdshader gravel_road). Without it one road's grassy edge lay across the other's mouth
func _gravel_junction(node: Vector2, arms: Array, main: Array) -> void:
	const CELL_M := .35  # no wider, or the ground shows through in its creases by a ditch
	var reach := []
	var far := 0.0
	for a in arms:
		var m := width(roads[a[2]]) / 2 + 1.0
		for f in fillets: for k in [1, 3]: if f[k] == a: m = maxf(m, f[k + 1])
		if not main.has(a): m = maxf(m, cuts[a[2]][-1][2] + 1.2)  # a few squares onto the road, which looks the same there
		reach.append(minf(m, a[3]))
		far = maxf(far, reach[-1])
	var inside := func(q: Vector2) -> float:  # 0 at the outer edge, 1 along a road's middle; NAN on a road further out
		var best := -1.0
		var out := false
		for n in arms.size():
			var hw := width(roads[arms[n][2]]) / 2 + FRINGE
			var along: float = (q - node).dot(arms[n][1])
			if along > reach[n]:
				out = out or absf((q - node).cross(arms[n][1])) < hw + CELL_M
				continue
			best = maxf(best, 1.0 - (absf((q - node).cross(arms[n][1])) if along > 0.0 else q.distance_to(node)) / hw)
		for f in fillets: if in_poly(q, f[5]): best = maxf(best, clampf((q.distance_to(f[6]) - f[7]) / 2.0, 0.0, .5))
		return NAN if out and best < 0.0 else best
	var at := {}
	var n := ceili((far + 3.0) / CELL_M)
	for z in range(-n, n + 1): for x in range(-n, n + 1): at[Vector2i(x, z)] = inside.call(node + Vector2(x, z) * CELL_M)
	if not geo.has(GRAVEL): geo[GRAVEL] = [PackedVector3Array(), PackedColorArray()]
	for z in range(-n, n):
		for x in range(-n, n):
			var c := Vector2i(x, z)
			var four := [at[c], at[c + Vector2i(1, 0)], at[c + Vector2i(0, 1)], at[c + Vector2i(1, 1)]]
			if four.any(is_nan) or four.max() <= 0.0: continue
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				geo[GRAVEL][0].append(_on(node + Vector2(c + o) * CELL_M, .046))
				geo[GRAVEL][1].append(Color(1, 1, 1, .97 - .1 * clampf(at[c + o], 0.0, 1.0)))


static func _arc_at(p: PackedVector2Array, i: int) -> float: return _length(p.slice(0, i + 1))


# The edge of the asphalt from a to b, as a road is built: the paving is a few centimetres thick and ends in a slope, and gravel is packed against it (stödremsa),
# out to ao-bo, where it gives way to the grass (as a gravel road's edge does). It lies under every other surface, so a drive or a side street covers it
func _road_edge(a: Vector2, b: Vector2, ao: Vector2, bo: Vector2, y: float, col: Color) -> void:
	var af := a.move_toward(ao, BEVEL)
	var bf := b.move_toward(bo, BEVEL)
	var k := 1 if not (_sags(a, b) or _bulges(PackedVector2Array([a, b, bf, af]))) else ceili(a.distance_to(b) / .4)  # over uneven ground in short pieces, as the road itself lies draped there
	for i in k:
		var f := float(i) / k
		var g := float(i + 1) / k
		quad(SOLID, col.darkened(.35), _on(a.lerp(b, f), y), _on(a.lerp(b, g), y), _on(af.lerp(bf, g), -.01), _on(af.lerp(bf, f), -.01))
	var from: int = geo[GRAVEL][0].size() if geo.has(GRAVEL) else 0
	_drape(PackedVector2Array([a, b, bo, ao]), GRAVEL, Color.WHITE, .0095)
	if not geo.has(GRAVEL): return
	var v: PackedVector3Array = geo[GRAVEL][0]
	var c: PackedColorArray = geo[GRAVEL][1]
	var u := a.direction_to(b)
	for i in range(from, v.size()): c[i].a = .87 + .1 * lerpf(.62, 1.0, clampf(absf((Vector2(v[i].x, v[i].z) - a).cross(u)) / SUPPORT, 0.0, 1.0))
	geo[GRAVEL][1] = c


# a piece of carriageway with way wi's surface but no wheel tracks (as _wear, at a place across it that has none)
func _plain(poly: PackedVector2Array, wi: int, q: Vector2, dir: Vector2, y: float) -> void:
	if not _paved(roads[wi]):
		_drape(poly, GRAVEL, _loose(roads[wi], dir), y)
		return
	_drape(poly, ROAD, Color(_age(wi, q), fposmod(dir.angle(), PI) / PI, _neglect(roads[wi]), .825), y)


# returns the crossings its sidewalk ends at: [way index, direction of the arm, distance along it, end point]
func _corner(node: Vector2, A: Array, B: Array) -> Array:
	var gap := fposmod(B[0] - A[0], TAU)
	if gap < deg_to_rad(20) or gap > deg_to_rad(150): return []  # a sharp wedge, or the far side of a road running straight on
	var ea: Array = roads[A[2]]
	var eb: Array = roads[B[2]]
	var dA: Vector2 = A[1]
	var dB: Vector2 = B[1]
	var nA := dA.rotated(PI / 2)  # A's side facing B
	var nB := dB.rotated(-PI / 2)
	var wA := width(ea)
	var wB := width(eb)
	var X = Geometry2D.line_intersects_line(node + nA * wA / 2, dA, node + nB * wB / 2, dB)
	if X == null: return []
	if ea[0] != "service" and eb[0] != "service": sight.append(PackedVector2Array([X, X + dA * SIGHT, X + dB * SIGHT]))
	var r: float = minf(CORNER_R.get(ea[0], 3.0), CORNER_R.get(eb[0], 3.0))
	var L := r / tan(gap / 2)
	L = minf(L, minf(A[6] * .9 - (X - node).dot(dA), B[6] * .9 - (X - node).dot(dB)))  # the fillet stays where the arms are as good as straight
	if L < .3: return []
	r = L * tan(gap / 2)
	var TA: Vector2 = X + dA * L
	var TB: Vector2 = X + dB * L
	var C: Vector2 = X + (dA + dB).normalized() * r / sin(gap / 2)
	var a0 := (TA - C).angle()
	var da := wrapf((TB - C).angle() - a0, -PI, PI)
	var nseg := maxi(2, ceili(absf(da) * r / .8))
	var arc := func(rad: float) -> PackedVector2Array:
		var o := PackedVector2Array()
		for s in nseg + 1: o.append(C + Vector2.from_angle(a0 + da * s / nseg) * rad)
		return o
	var fill: PackedVector2Array = PackedVector2Array([X]) + arc.call(r)
	fillets.append([PackedVector2Array([node]) + arc.call(r), A, (TA - node).dot(dA), B, (TB - node).dot(dB), PackedVector2Array([X, TA]) + arc.call(maxf(r - FRINGE, .1)) + PackedVector2Array([TB]), C, r - FRINGE])
	var edge := func() -> void:  # no kerb round this corner
		if not (_paved(ea) or _paved(eb)): return
		var on: PackedVector2Array = arc.call(r)
		var off: PackedVector2Array = arc.call(maxf(r - SUPPORT, .05))
		for s in nseg: _road_edge(on[s], on[s + 1], off[s], off[s + 1], .022, _asphalt(_age(A[2] if _paved(ea) else B[2], on[s])))
	if ea[0] == "service" or eb[0] == "service": edge.call(); street_area.append(fill); return []
	# the sidewalks: where does each arm have one on this corner's side, and is the corner free of houses?
	var walkA := _walk_at(A[2], node + dA * (TA - node).dot(dA), nA)
	var walkB := _walk_at(B[2], node + dB * (TB - node).dot(dB), nB)
	var wrap := (walkA or walkB) and r > WALK + .5
	for by in [_side_at(A[2], node + dA, nA), _side_at(B[2], node + dB, nB)]: if by[0] + by[1] > 0.0: wrap = false  # shortcut: beside bays or trees the sidewalk stops at the corner
	if wrap:
		for q in arc.call(r - WALK - .3): if near_building(q.x, q.y, .1) or terrain.in_underpass(q): wrap = false
	for st in [[A, dA, nA, TA], [B, dB, nB, TB]]:
		if not stops.has(st[0][2]): stops[st[0][2]] = []
		stops[st[0][2]].append([node, st[1], st[2], (st[3] - node).dot(st[1]), wrap])
	if not wrap:
		if not (walkA or walkB): edge.call()
		street_area.append(fill)
		return []
	var inner: PackedVector2Array = arc.call(r)
	var outer: PackedVector2Array = arc.call(r - WALK)
	var back: PackedVector2Array = arc.call(r - KERB_W)  # of the kerbstone
	street_area.append(PackedVector2Array([X]) + outer)
	var on := _walk_round(A if walkA else B, B if walkB else A, node)
	var len := absf(da) * r
	var top := func(f: float) -> float:  # f: 0 at TA, 1 at TB; an end without a sidewalk to meet is a lowered crossing
		var h := KERB_H
		if not walkA: h = minf(h, _kerb(f * len, 1.0))
		if not walkB: h = minf(h, _kerb((1 - f) * len, 1.0))
		return h
	for s in nseg:
		var h0: float = top.call(float(s) / nseg)
		var h1: float = top.call(float(s + 1) / nseg)
		pedestrian_edges.append([(inner[s] + outer[s]) * .5, (inner[s+1] + outer[s+1]) * .5, h0, h1, false])
		var up := func(q: Vector2) -> float: return lerpf(h0, h1, clampf(absf(wrapf((q - C).angle() - a0, -PI, PI)) / absf(da) * nseg - s, 0, 1))
		_drape(PackedVector2Array([inner[s], inner[s + 1], back[s + 1], back[s]]), SOLID, KERB, 0, Callable(), up)
		_drape(PackedVector2Array([back[s], back[s + 1], outer[s + 1], outer[s]]), on[0], on[1], 0, Callable(), up)
		quad(SOLID, KERB, _on(inner[s], .02), _on(inner[s + 1], .02), _on(inner[s + 1], h1), _on(inner[s], h0))
		quad(SOLID, KERB, _on(outer[s], -.05), _on(outer[s + 1], -.05), _on(outer[s + 1], h1), _on(outer[s], h0))
	var ends := []
	if not walkA: ends.append([A[2], dA, (TA - node).dot(dA), TA, (TA + outer[0]) * .5])
	if not walkB: ends.append([B[2], dB, (TB - node).dot(dB), TB, (TB + outer[-1]) * .5])
	return ends


func _zebra(e0: Array, e1: Array) -> void:  # stripes along the side street, 0.5 m wide and apart, 2.5 m long, at the sidewalks' ends
	var e: Array = roads[e0[0]]
	if not _paved(e): return
	var d: Vector2 = e0[1]
	var n := d.rotated(PI / 2)
	var c: Vector2 = (e0[3] + e1[3]) / 2 + d * .5  # where the lowered kerbs are
	var hw: float = (e1[3] - e0[3]).dot(n) / 2
	var k := floori((absf(hw) * 2 - .6) / 1.0)
	for s in k + 1:
		var x := (s - k / 2.0) * 1.0
		_ribbon(PackedVector2Array([c + n * x - d * 1.25, c + n * x + d * 1.25]), .5, .05, ROAD, Color("#d0d0c8"))
	# Only join lowered corners when the whole crossing stays within the stripes.
	zebra_at.append([c, d, n, e0[0]])
	if k >= 0 and maxf(absf((e0[4] - c).dot(d)), absf((e1[4] - c).dot(d))) <= 1.25:
		pedestrian_edges.append([e0[4], e1[4], .05, .05, true])
	zebras += 1


# a dead end in the village gets a round turning space, as big as the houses round it allow
func _turning_circle(node: Vector2, A: Array) -> void:
	var e: Array = roads[A[2]]
	if not TURN_R.has(e[0]) or absf(node.x) > -terrain.x0 - 60 or absf(node.y) > -terrain.x0 - 60 or not _built_up(node) or _wet(node.x, node.y): return
	var hw := width(e) / 2
	var r: float = TURN_R[e[0]]
	while r > hw + 1.0 and near_building(node.x, node.y, r + 1.5): r -= .5
	if r <= hw + 1.0: return
	var disc := PackedVector2Array()
	for s in 24: disc.append(node + Vector2.from_angle(TAU * s / 24) * r)
	_plain(disc, A[2], node, A[1], _lift(e) - .006)
	street_area.append(disc)
	turning_circles += 1


func _walk_at(wi: int, c: Vector2, out_: Vector2) -> bool:  # whether way wi has a sidewalk at c on the given side
	var e: Array = roads[wi]
	if flank(e, 0)[2] + flank(e, 1)[2] == 0.0: return false
	return _extents(c, out_, width(e), true, wi, false)[2] > 0


func _bend(node: Vector2, A: Array, B: Array) -> void:  # a round of carriageway under a bend, and outside it a fan of sidewalk where both arms have one there
	var dA: Vector2 = A[1]
	var dB: Vector2 = B[1]
	if dA.dot(dB) < -cos(deg_to_rad(8)): return  # nearly straight: the ribbons' overlap covers it
	var ea: Array = roads[A[2]]
	var nA := dA.rotated(PI / 2) if dA.rotated(PI / 2).dot(dB) < 0 else dA.rotated(-PI / 2)  # away from the other arm: the outside
	var nB := dB.rotated(PI / 2) if dB.rotated(PI / 2).dot(dA) < 0 else dB.rotated(-PI / 2)
	var a0 := nA.angle()
	var da := wrapf(nB.angle() - a0, -PI, PI)
	var hw: float = maxf(width(ea), width(roads[B[2]])) / 2
	var nseg := maxi(2, ceili(absf(da) * hw / .8))
	var disc := PackedVector2Array()  # all the way round: a sharp bend's pieces leave a gap inside it too
	for s in 24: disc.append(node + Vector2.from_angle(TAU * s / 24) * hw)
	var paved := _paved(ea) and _paved(roads[B[2]])
	if not _paved(ea) and not _paved(roads[B[2]]) and A[2] == B[2] and _loose(ea, dA).a == 1.0 and dA.dot(dB) < .8: return  # one gravel road, whose own pieces meet at the bend (_road's mitre)
	_plain(disc, A[2] if paved or not _paved(ea) else B[2], node, dA, .015 if paved else .01)
	if not (_walk_at(A[2], node, nA) and _walk_at(B[2], node, nB)): return
	var by := _side_at(A[2], node + dA, nA)
	hw += by[0] + by[1]
	var ro := hw + WALK
	var on := _walk_round(A, B, node)
	for s in nseg:
		var d0 := Vector2.from_angle(a0 + da * s / nseg)
		var d1 := Vector2.from_angle(a0 + da * (s + 1) / nseg)
		pedestrian_edges.append([node + d0 * (hw + WALK*.5), node + d1 * (hw + WALK*.5), KERB_H, KERB_H, false])
		_drape(PackedVector2Array([node + d0 * hw, node + d1 * hw, node + d1 * (hw + KERB_W), node + d0 * (hw + KERB_W)]), SOLID, KERB, KERB_H)
		_drape(PackedVector2Array([node + d0 * (hw + KERB_W), node + d1 * (hw + KERB_W), node + d1 * ro, node + d0 * ro]), on[0], on[1], KERB_H)
		quad(SOLID, KERB, _on(node + d0 * hw, .02), _on(node + d1 * hw, .02), _on(node + d1 * hw, KERB_H), _on(node + d0 * hw, KERB_H))
		quad(SOLID, KERB, _on(node + d0 * ro, -.05), _on(node + d1 * ro, -.05), _on(node + d1 * ro, KERB_H), _on(node + d0 * ro, KERB_H))


# whether the ground dips under a road between its two edges: a piece laid flat over that ends higher than the next one that follows it, and the grass shows in the slit
func _sags(a: Vector2, b: Vector2) -> bool:
	for q in [a, b]: if terrain.split.has(Vector2i(((q - Vector2.ONE * terrain.x0) / terrain.step).floor())): return false  # in an underpass the ground is cut finer than a drape can follow
	var ya := height(a.x, a.y)
	var yb := height(b.x, b.y)
	for k in [.25, .5, .75]:
		var q := a.lerp(b, k)
		if height(q.x, q.y) < lerpf(ya, yb, k) - .015: return true
	return false


# whether the ground rises more than 1 cm above the quad q laid flat on it (as quad() splits it), sampled every ~1/6 of it
func _bulges(q: PackedVector2Array) -> bool:  # would the ground show through the flat quad q (drawn as triangles 0-1-2 and 0-2-3)?
	var T := terrain
	var a := q[0]
	var b := q[1] - a
	var c := q[2] - a
	var e := q[3] - a
	var ya := T.height(a.x, a.y)
	var yb := T.height(q[1].x, q[1].y) - ya
	var yc := T.height(q[2].x, q[2].y) - ya
	var ye := T.height(q[3].x, q[3].y) - ya
	var den1 := b.x * c.y - c.x * b.y
	var den2 := c.x * e.y - e.x * c.y
	var flat1 := absf(den1) < 1e-9
	var flat2 := absf(den2) < 1e-9
	var r := Rect2(a, Vector2.ZERO)
	for p in q: r = r.expand(p)
	var g := terrain.step / terrain.F  # the fine grid; the coarse one's vertices are on it
	if not terrain.ditched.is_empty():
		for p in q:
			if terrain.ditched.has(Vector2i(((p - Vector2.ONE * terrain.x0) / terrain.step).floor())): g = terrain.step / terrain.F / 2; break
	var x0 := terrain.x0
	# most ground is plain enough: it is flat between its own vertices, so where none of those round the quad stands over either triangle's
	# plane, nothing between them does (an underpass's walls cut the ground finer, there the points below are asked)
	if not (flat1 or flat2):
		var clear := true
		if not terrain.split.is_empty():
			for i in range(floori((r.position.x - x0) / terrain.step), floori((r.end.x - x0) / terrain.step) + 1):
				for j in range(floori((r.position.y - x0) / terrain.step), floori((r.end.y - x0) / terrain.step) + 1): clear = clear and not terrain.split.has(Vector2i(i, j))
		var i1 := ceili((r.end.x - x0) / g)
		var j0 := floori((r.position.y - x0) / g)
		var j1 := ceili((r.end.y - x0) / g)
		var i := floori((r.position.x - x0) / g)
		while clear and i <= i1:
			for j in range(j0, j1 + 1):
				var px := x0 + i * g
				var pz := x0 + j * g
				var dx := px - a.x
				var dy := pz - a.y
				var over := T.height(px, pz) - ya - .0099
				if over > (dx * c.y - c.x * dy) / den1 * yb + (b.x * dy - dx * b.y) / den1 * yc or over > (dx * e.y - e.x * dy) / den2 * yc + (c.x * dy - dx * c.y) / den2 * ye:
					clear = false
					break
			i += 1
		if clear: return false
	# the ground stands highest over the quad at one of its vertices or where one of its edges
	# crosses the quad's outline (until 2026-12-18 a 7 x 7 sample, which missed a fold between samples: thin lines of grass across roads)
	var at := PackedVector2Array()
	for i in range(ceili((r.position.x - x0) / g), floori((r.end.x - x0) / g) + 1):
		for j in range(ceili((r.position.y - x0) / g), floori((r.end.y - x0) / g) + 1): at.append(Vector2(x0 + i * g, x0 + j * g))
	for k in 4:
		var l := q[k].distance_to(q[(k + 1) % 4])
		for m in ceili(l / .25) + 1: at.append(q[k].lerp(q[(k + 1) % 4], m / maxf(ceilf(l / .25), 1.0)))
	for p in at:
		var d := p - a
		if not flat1:
			var u := (d.x * c.y - c.x * d.y) / den1
			var v := (b.x * d.y - d.x * b.y) / den1
			if u >= -1e-4 and v >= -1e-4 and u + v <= 1 + 1e-4:
				if T.height(p.x, p.y) > ya + yb * u + yc * v + .01: return true
				continue
		if flat2: continue
		var u := (d.x * e.y - e.x * d.y) / den2
		var v := (c.x * d.y - d.x * c.y) / den2
		if u >= -1e-4 and v >= -1e-4 and u + v <= 1 + 1e-4 and T.height(p.x, p.y) > ya + yc * u + ye * v + .01: return true
	return false


func _side_at(wi: int, c: Vector2, n: Vector2) -> Array:  # flank() of way wi at c on the side n points to
	var e: Array = roads[wi]
	if hand(e).is_empty(): return flank(e, 0)
	var p := pts(e[1])
	var best := [INF, 0]
	for i in p.size() - 1:
		var d := seg_dist(c, p[i], p[i + 1])
		if d < best[0]: best = [d, 0 if (p[i + 1] - p[i]).rotated(PI / 2).dot(n) > 0.0 else 1]
	return flank(e, best[1])


# [road edge, road edge, sidewalk's outer edge, the same, its inner edge, the same], on the side n points to and the other
func _extents(c: Vector2, n: Vector2, w: float, walk: bool, wi: int, bridge: bool) -> Array:
	var hw := w / 2
	var by := [_side_at(wi, c, n), _side_at(wi, c, -n)] if walk else []
	if bridge: return [hw, hw, hw + WALK if walk and by[0][2] > 0.0 else 0.0, hw + WALK if walk and by[1][2] > 0.0 else 0.0, hw, hw]
	var built := walk and (hand(roads[wi]).has("walk") or _built_up(c))
	var far := hw + (reach(roads[wi]) + .5 if built else .5)
	var x := [hw, hw, 0.0, 0.0, 0.0, 0.0]
	var tight := near_building(c.x, c.y, far)
	for j in 2:
		var sd := 1.0 if j == 0 else -1.0
		var room := _room(c, n * sd, far) if tight else far
		x[j] = clampf(room - .3, minf(hw, .5), hw)
		if not built or by[j][2] == 0.0: continue
		x[4 + j] = x[j] + by[j][0] + by[j][1]
		var o := minf(x[4 + j] + WALK, room - .2)
		if o - x[4 + j] >= WALK_MIN and not _in_other_road(c + n * sd * (x[4 + j] + WALK / 2), wi, true): x[2 + j] = o
	return x


# a bridge deck runs straight between its two ends, which are at the level of the roads that reach them (terrain.gd _bridges), and is never under the ground
func _deck(p: PackedVector2Array, camber := NAN) -> Callable:
	var a := p[0]
	var b := p[p.size() - 1]
	var mid: bool = terrain.bridge_mid.has(a) or terrain.bridge_mid.has(b)
	var ha: float = terrain.bridge_mid[a] if terrain.bridge_mid.has(a) else terrain.shaped(a)  # the exact level, not height(): the ground mesh's 2.5 m cells slope down into the valley between the bank and the end
	var hb: float = terrain.bridge_mid[b] if terrain.bridge_mid.has(b) else terrain.shaped(b)
	var rise := clampf(a.distance_to(b) * .04, .2, .8) if is_nan(camber) else camber
	if mid: rise = 0.0  # a boardwalk, level from one joint to the next
	# camber: the middle stands higher than the straight line between the ends (a parabola, 0.2-0.8 m)
	return deck_y.bind({a = a, b = b, ha = ha, hb = hb, rise = rise}, terrain)


static func deck_y(q: Vector2, d: Dictionary, ground: Terrain) -> float:  # a deck's height at q. What it is made of is plain numbers, so it can be kept (kept.gd); static: the tile can be released
	if d.has("y"): return d.y
	var a: Vector2 = d.a
	var b: Vector2 = d.b
	var t := clampf((q - a).dot(b - a) / maxf((b - a).length_squared(), .01), 0, 1)
	var g := ground.height(q.x, q.y)  # never under the bank: nor under it within a ground cell round, where the deck's triangles span the ground's
	var inner := minf(t, 1 - t) * a.distance_to(b) > 2.0  # not at the ends, which stand on the abutment (and the bank of a short deck over a cut beside them)
	if inner: for o: Vector2 in [Vector2(1.25, 0), Vector2(-1.25, 0), Vector2(0, 1.25), Vector2(0, -1.25)]: g = maxf(g, ground.height(q.x + o.x, q.y + o.y))
	var y := maxf(lerpf(d.ha, d.hb, t) + d.rise * 4 * t * (1 - t), g)  # (Bräcke: a bridge's end over a rising bank had the grass through its road)
	if d.has("high"):
		var l := a.distance_to(b)
		var s := (q - a).dot((b - a) / l)
		y += HIGH * clampf(minf(s, l - s) / RAMP_IN, 0, 1)
	return y


const MODELLED := {jonkoping = [Vector2(-30.9, 37.0), Vector2(235.3, 59.6)], varnamo = [Vector2(165, 52), Vector2(253, 70)]}  # the bridges with a model of the owner's: the road's ends
const MUNKSJO_AT := 6.1  # the roadway's height in the model, whose 0 is the water
const MUNKSJO_COL := {cement = "#a09b91", salt = "#cac8bd", wet = "#514e42", zinc = "#919b99", coal = "#3c4244", oxide = "#86492b", green = "#1d4e4e", ballast = "#645c57"}
var modelled := []  # the modelled bridge's ways: the road, then the paths beside it

func _find_modelled(R: Array, ends: Array) -> Array:
	var found := []
	for wi in R.size():
		if not _is_bridge(R[wi]): continue
		var p := pts(R[wi][1])
		if CARS.has(R[wi][0]) and minf(p[0].distance_to(ends[0]) + p[-1].distance_to(ends[1]), p[0].distance_to(ends[1]) + p[-1].distance_to(ends[0])) < 4.0: found.push_front(wi)
		elif Terrain.WALKS.has(R[wi][0]) and _length(p) > .75 * ends[0].distance_to(ends[1]) and seg_dist((p[0] + p[-1]) / 2, ends[0], ends[1]) < 9.0: found.append(wi)
	return found if found.size() and CARS.has(R[found[0]][0]) else []


func _modelled_bridge(p: PackedVector2Array, deck: Callable) -> void:  # the owner's model (assets/bridges), cut off at the deck's ends
	var mid := (p[0] + p[-1]) / 2
	var u := p[0].direction_to(p[-1])
	var n := Vector2(-u.y, u.x)
	var half := p[0].distance_to(p[-1]) / 2
	var model: Node = load("res://assets/bridges/munksjobron.glb").instantiate()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var part := String(mi.name).split("_")
		if part[0] not in ["CarriagewayAndPaths", "Stays"] or not MUNKSJO_COL.has(part[1]): continue
		for si in mi.mesh.get_surface_count():
			var A := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
			var at := PackedVector3Array()
			var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]
			for k in range(0, ix.size(), 3):
				var t := [mi.transform * v[ix[k]], mi.transform * v[ix[k + 1]], mi.transform * v[ix[k + 2]]]
				if t.all(func(q: Vector3) -> bool: return q.x >= half) or t.all(func(q: Vector3) -> bool: return q.x <= -half): continue
				for q: Vector3 in t:
					var w := mid + u * clampf(q.x, -half, half) + n * q.z
					at.append(Vector3(w.x, deck.call(mid + u * clampf(q.x, -half, half)) + q.y - MUNKSJO_AT, w.y))
			_lay(SOLID, Color(MUNKSJO_COL[part[1]]), at)
	model.free()
	for sd: float in [-1.0, 1.0]:  # its paths, raised beside the road
		var l := PackedVector2Array([p[0] + n * sd * 5.87, p[-1] + n * sd * 5.87])
		var d: Dictionary = deck.get_bound_arguments()[0].duplicate()
		d.merge({a = l[0], b = l[1], ha = d.ha + .12, hb = d.hb + .12}, true)
		decks.append([l, 1.6, deck_y.bind(d, terrain)])
		block(p[0] + n * sd * 7.39, p[-1] + n * sd * 7.39, .2, minf(d.ha, d.hb))
		for x in range(-96, 97, 48): block(mid + u * x + n * sd * 6.86, mid + u * x + n * sd * 6.86, .45, minf(d.ha, d.hb))
	decks.append([p, 7.4, deck])


# Åbron in Värnamo, Storgatan over Lagan: the owner's model of its arches, drawn out to the width of the road and its paths and to the arches' places on a photograph
# (Wikimedia Commons, 2026-08-14). The model shows part of the stretch over the river, so two of its arches come again; on towards the ends the wall is whole, as it is there. Guessed: the far side.
const STONE_AT := 4.41  # the roadway's height in the model, whose 0 is the water
const STONE_X := 1.18  # the arches stand some 9.5 m apart, in the model 8
const STONE_MID := 201.0  # the middle arch, east of the town's middle
const STONE_COL := {wet = "#4c453f", pink = "#a98577", sand = "#b39a86", joint = "#8f766a", oxide = "#7d5c49", grass = "#5f7038", reed = "#7d7f45", sage = "#70794f", cement = "#a09b91", coal = "#2f3234", line = "#d8d8d0", poppy = "#b4568f", glassblue = "#2f7f86"}

func _stone_bridge(p: PackedVector2Array, w: float, deck: Callable) -> void:
	var u := p[0].direction_to(p[-1])
	if u.x < 0: u = -u
	var a := p[0] if p[0].x < p[-1].x else p[-1]
	var n := Vector2(-u.y, u.x)
	var far := p[0].distance_to(p[-1])
	var mid := (STONE_MID - a.x) / u.x  # along the bridge
	var edge := [w / 2, w / 2]  # how far out its north and south side are: past what lies beside the road, a path or the map's whole deck
	for wi: int in modelled.slice(1):
		var q := pts(roads[wi][1])
		var off := ((q[0] + q[-1]) / 2 - a).dot(n)
		edge = [maxf(edge[0], width(roads[wi]) / 2 - off), maxf(edge[1], width(roads[wi]) / 2 + off)]
	var wet := _water_at(a + u * mid)
	var tall: float = (deck.call(a + u * mid) - (wet[1] if wet.size() else height(a.x + u.x * mid, a.y + u.y * mid))) / STONE_AT
	var at := func(x: float, y: float, z: float) -> Vector3:  # y: from the roadway
		var o := a + u * x
		var q := o + n * z
		return Vector3(q.x, deck.call(o) + y, q.y)
	var model: Node = load("res://assets/bridges/abron.glb").instantiate()
	for mi: MeshInstance3D in model.find_children("Lagan_*", "MeshInstance3D", true, false):
		var col := String(mi.name).split("_")[1]
		if not STONE_COL.has(col): continue
		var A := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
		var out_ := PackedVector3Array()
		var ix: PackedInt32Array = A[Mesh.ARRAY_INDEX]
		for k in range(0, ix.size(), 3):
			var t := [mi.transform * v[ix[k]], mi.transform * v[ix[k + 1]], mi.transform * v[ix[k + 2]]]
			if t.all(func(q: Vector3) -> bool: return absf(q.z) < 4.6 and q.y > 4.3): continue  # its roadway and paving: the game's own
			for more: float in [0.0, 40.0]:  # its five arches, and the first two once more east of them: the river is wider than the model
				if more and t.all(func(q: Vector3) -> bool: return q.x >= -4.0): continue
				for q: Vector3 in t: out_.append(at.call(mid + (minf(q.x, -4.0) + more if more else minf(q.x, 20.0)) * STONE_X, (q.y - STONE_AT) * (tall if q.y < STONE_AT else 1.0), q.z / 5.1 * edge[int(q.z > 0)]))
		_lay(SOLID, Color(STONE_COL[col]), out_)
	model.free()
	for side in 2:
		var sd := side * 2.0 - 1.0
		var e: float = edge[side] * sd
		var k := ceili(far / 2.0)
		for i in k:
			var x0 := far * i / k
			var x1 := far * (i + 1) / k
			quad(ROAD, _asphalt(.45), at.call(x0, .12, w / 2 * sd), at.call(x1, .12, w / 2 * sd), at.call(x1, .12, e), at.call(x0, .12, e))
			quad(PLASTER, Color("#9a958a"), at.call(x0, -.03, w / 2 * sd), at.call(x1, -.03, w / 2 * sd), at.call(x1, .12, w / 2 * sd), at.call(x0, .12, w / 2 * sd))
			if x0 > mid - 21.5 * STONE_X and x1 < mid + 36.0 * STONE_X: continue
			quad(BRICK, Color(STONE_COL.pink), at.call(x0, -5.0, e), at.call(x1, -5.0, e), at.call(x1, -.1, e), at.call(x0, -.1, e))
			tri(SOLID, Color(STONE_COL.cement), Array(MeshKit.bar(at.call(x0, 0.0, e), at.call(x1, 0.0, e), .3)))
			for y: float in [.6, 1.15]: tri(SOLID, Color(STONE_COL.coal), Array(MeshKit.bar(at.call(x0, y, e * .98), at.call(x1, y, e * .98), .05)))
			tri(SOLID, Color(STONE_COL.coal), Array(MeshKit.cbox(.08, 1.1, .08, at.call(x0, .6, e * .98))))
		var l := PackedVector2Array([a + n * (w / 2 * sd + e) / 2, a + u * far + n * (w / 2 * sd + e) / 2])
		var d: Dictionary = deck.get_bound_arguments()[0].duplicate()
		var turned := a != p[0]
		d.merge({a = l[int(turned)], b = l[int(not turned)], ha = d.ha + .12, hb = d.hb + .12}, true)
		decks.append([l, absf(e) / 2 - w / 4, deck_y.bind(d, terrain)])
		block(a + n * e, a + u * far + n * e, .2, minf(d.ha, d.hb))
	decks.append([p, w / 2 + .1, deck])


static func planked(e: Array) -> bool: return e[0] in ["footway", "path"] and (e.size() < 3 or e[2] in ["", "unpaved"])  # a walking bridge the map gives no laid surface


func _bridge(p: PackedVector2Array, w: float, deck: Callable, wi: int) -> void:  # deck edge, railings with posts; of wood where its floor is planks
	decks.append([p, w / 2 + .1, deck])
	var wood := planked(roads[wi])
	var col := Color("#8a867c")
	var rail := Color("#8f8674") if wood else RAIL_PAINT
	var deep := .35 if wood else .6
	var at := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, deck.call(q) + y, q.y)
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		var l := a.distance_to(b)
		if l < .01: continue
		var nv := Vector2(-(b - a).y, (b - a).x).normalized() * (w / 2 + .1)
		if wood:
			var boards := ceili(l / .2)
			for k in boards:
				var c0 := a.lerp(b, float(k) / boards)
				var c1 := a.lerp(b, (k + .9) / boards)
				quad(SOLID, Color("#a39a86").lerp(Color("#80786a"), Pick.unit(hash(a), k, 0, 0)), at.call(c0 - nv, .03), at.call(c1 - nv, .03), at.call(c1 + nv, .03), at.call(c0 + nv, .03))
		var k := maxi(1, ceili(l / 2.0))
		var open := [[], []]  # per side: whether another bridge comes in there
		for n in k:
			var p0 := a.lerp(b, float(n) / k)
			var p1 := a.lerp(b, float(n + 1) / k)
			quad(PLASTER, Color("#6e6a62"), at.call(p0 - nv, -deep), at.call(p0 + nv, -deep), at.call(p1 + nv, -deep), at.call(p1 - nv, -deep))  # underside
			for j in 2:
				var sd := j * 2.0 - 1.0
				var a2: Vector2 = p0 + nv * sd
				var b2: Vector2 = p1 + nv * sd
				if wood: quad(SOLID, Color("#6e6455"), at.call(a2, -deep), at.call(b2, -deep), at.call(b2, .03), at.call(a2, .03))
				else: quad(PLASTER, col, at.call(a2, -.6), at.call(b2, -.6), at.call(b2, .2), at.call(a2, .2))  # edge beam
				open[j].append(_bridge_joins(a2, b2, wi))
				if open[j][-1]: continue
				for y: float in [.55, 1.1] if wood else [.32, 1.15]: tri(SOLID, rail, Array(MeshKit.bar(at.call(a2, y), at.call(b2, y), .09 if wood else .06)))
				tri(SOLID, rail, Array(MeshKit.cbox(.09, 1.05, .09, at.call(a2, .65))))  # post
				var pickets := 0 if wood else floori(a2.distance_to(b2) / .2)
				for s in range(1, pickets):
					tri(SOLID, RAIL_PAINT, Array(MeshKit.cbox(.025, .83, .025, at.call(a2.lerp(b2, float(s) / pickets), .73))))
			if wood and n % 2 == 1:  # posts down to the bed
				for sd: float in [-.8, .8]:
					var foot: Vector3 = at.call(p0 + nv * sd, -deep)
					var bed := height(foot.x, foot.z) - .3
					if foot.y - bed > .4: tri(SOLID, Color("#6e6455"), Array(MeshKit.cbox(.16, foot.y - bed, .16, Vector3(foot.x, (foot.y + bed) / 2, foot.z))))
		for j in 2:
			var side := nv * (j * 2.0 - 1.0)
			var from := 0
			for n in k + 1:  # the railing stops the walker all along, but for the openings
				if n < k and not open[j][n]: continue
				var a2 := a.lerp(b, float(from) / k) + side
				var b2 := a.lerp(b, float(n) / k) + side
				if n > from: block(a2, b2, .06, minf(deck.call(a2), deck.call(b2)))
				from = n + 1
			if not open[j][-1]: tri(SOLID, rail, Array(MeshKit.cbox(.09, 1.05, .09, at.call(b + side, .65))))  # end post


func _bridge_joins(a: Vector2, b: Vector2, wi: int) -> bool:  # another bridge for walking comes in over the railing a-b
	for s in seg_grid.get(Vector2i(floori(a.x / CELL), floori(a.y / CELL)), []):
		var e: Array = roads[s[3]]
		if s[3] == wi or not _is_bridge(e) or not Terrain.WALKS.has(e[0]): continue
		if not (terrain.bridge_mid.has(pts(e[1])[0]) or terrain.bridge_mid.has(pts(e[1])[-1])): continue
		var c := Geometry2D.get_closest_points_between_segments(a, b, s[0], s[1])
		if c[0].distance_to(c[1]) < width(e) / 2 - .05: return true
	return false


const SUSPENSION := 18.0  # a path's bridge longer than this hangs from cables, a shorter one is planks on logs
const FOOT_W := 1.2
# a path's footbridge, as on Kungsleden, for the fjäll only (fjall_generator.gd): planks on two logs with a plain rail, on trestles where it is long; or a suspension bridge with a
# floor of expanded metal you see the water through
const HIGH := 1.1  # how far a high timber bridge's deck lies over its banks, reached by a ramp RAMP_IN long at each end
const RAMP_IN := 4.5
func _footbridge(p: PackedVector2Array, high := false) -> void:  # high: a larger timber bridge, whatever its length
	var a := p[0]
	var b := p[p.size() - 1]
	var l := a.distance_to(b)
	var hung := l > SUSPENSION and not high
	var deck := _deck(PackedVector2Array([a, b]), .45 if hung else 0.0)
	var u := (b - a) / l
	if high: deck.get_bound_arguments()[0].high = true
	var w := 1.6 if high else FOOT_W
	decks.append([PackedVector2Array([a, b]), w / 2 + .1, deck])
	var n := Vector2(-u.y, u.x) * w / 2
	var at := func(s: float, side: float, y: float) -> Vector3:  # s along from a, side -1..1 across, y over the deck (the ends' level beyond them)
		var q := a + u * s + n * side
		return Vector3(q.x, deck.call(a + u * clampf(s, 0, l)) + y, q.y)
	var rod := func(cls: int, col: Color, p0: Vector3, p1: Vector3, w: float) -> void: tri(cls, col, Array(MeshKit.bar(p0, p1, w)))
	for sd in [-1.0, 1.0]: block(a + n * sd, b + n * sd, .06, minf(deck.call(a), deck.call(b)))
	if hung: _hang(l, at, rod)
	elif high: _timber(l, w, u, at, rod)
	else:
		var boards := ceili(l / .22)
		for k in boards:
			var c: Vector3 = at.call((k + .5) * l / boards, 0, 0)
			var col := Color("#a39a86").lerp(Color("#80786a"), Pick.unit(hash(a), k, 0, 0))  # weathered grey
			var t := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(-u.y, 0, u.x)), c)
			_box(SOLID, col, t, [-.1, .1, -.03, .03, -FOOT_W / 2 - .08, FOOT_W / 2 + .08])
		var bays := maxi(1, roundi(l / 2.0))
		for sd in [-1.0, 1.0]:
			for k in bays:
				var s0 := l * k / bays
				var s1 := l * (k + 1) / bays
				rod.call(SOLID, Color("#6e6455"), at.call(s0, sd * .75, -.15), at.call(s1, sd * .75, -.15), .24)  # the logs
				rod.call(SOLID, Color("#8f8674"), at.call(s0, sd, 1.0), at.call(s1, sd, 1.0), .08)
				rod.call(SOLID, Color("#8f8674"), at.call(s0, sd, .55), at.call(s1, sd, .55), .06)
			for k in bays + 1: rod.call(SOLID, Color("#7d7464"), at.call(l * k / bays, sd, -.25), at.call(l * k / bays, sd, 1.04), .09)
		for k in range(1, roundi(l / 5.0)):  # trestles down to the bed
			var s := l * k / roundi(l / 5.0)
			for sd in [-1.0, 1.0]:
				var foot: Vector3 = at.call(s, sd * 1.15, 0)
				foot.y = height(foot.x, foot.z) - .3
				rod.call(SOLID, Color("#6e6455"), at.call(s, sd * .75, -.2), foot, .16)
			rod.call(SOLID, Color("#6e6455"), at.call(s, -1.1, -.33), at.call(s, 1.1, -.33), .16)


# heavy beams on two log cribs filled with stones, planks across, and a railing braced as a truss
func _timber(l: float, w: float, u: Vector2, at: Callable, rod: Callable) -> void:
	var log := Color("#6e6455")
	var rail := Color("#8f8674")
	var turned := func(s: float) -> Transform3D:  # x along the bridge, tilted with the deck
		var x: Vector3 = (at.call(s + .1, 0, 0) - at.call(s - .1, 0, 0)).normalized()
		var z := Vector3(-u.y, 0, u.x)
		return Transform3D(Basis(x, z.cross(x), z), at.call(s, 0, 0))
	var boards := ceili(l / .22)
	for k in boards: _box(SOLID, Color("#a39a86").lerp(Color("#80786a"), Pick.unit(hash(l), k, 0, 0)), turned.call(clampf((k + .5) * l / boards, .1, l - .1)), [-.1, .1, -.03, .04, -w / 2 - .12, w / 2 + .12])
	var stops := [0.0, RAMP_IN]  # posts: a bay per ramp half, then even bays over the span
	stops.insert(1, RAMP_IN / 2)
	var mid := roundi((l - 2 * RAMP_IN) / 2.4)
	for k in range(1, mid + 1): stops.append(RAMP_IN + (l - 2 * RAMP_IN) * k / mid)
	stops.append_array([l - RAMP_IN / 2, l])
	for sd in [-1.0, 1.0]:
		for k in stops.size():
			var s1: float = stops[k]
			rod.call(SOLID, log, at.call(s1, sd, -.5), at.call(s1, sd, 1.2), .14)
			if k == 0: continue
			var s0: float = stops[k - 1]
			rod.call(SOLID, log, at.call(s0, sd * .8, -.22), at.call(s1, sd * .8, -.22), .36)
			rod.call(SOLID, rail, at.call(s0, sd, 1.15), at.call(s1, sd, 1.15), .14)
			rod.call(SOLID, rail, at.call(s0, sd, .6), at.call(s1, sd, .6), .08)
			var up := (s0 + s1) / 2 < l / 2  # the braces lean in towards the middle
			rod.call(SOLID, log, at.call(s0, sd, .05 if up else 1.1), at.call(s1, sd, 1.1 if up else .05), .1)
	for s: float in [RAMP_IN, l - RAMP_IN]:
		var c: Vector3 = at.call(s, 0, -.4)
		var foot := INF
		for k in 4: foot = minf(foot, height(at.call(s + (k % 2 - .5) * 1.8, k / 2 * 2.5 - 1.25, 0).x, at.call(s + (k % 2 - .5) * 1.8, k / 2 * 2.5 - 1.25, 0).z))
		var hw := w / 2 + .25
		var t := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(-u.y, 0, u.x)), c)
		var deep := c.y - foot + .3
		_box(SOLID, Color("#77786f"), t, [-.75, .75, -deep, -.1, -hw + .15, hw - .15])  # the stones inside
		for k in ceili(deep / .22):  # the logs, crossing at the corners
			var y := -.11 - k * .22
			for e in [-1.0, 1.0]:
				if k % 2: _box(SOLID, log, t, [e * .8 - .1, e * .8 + .1, y - .1, y + .1, -hw - .2, hw + .2])
				else: _box(SOLID, log, t, [-1.0, 1.0, y - .1, y + .1, e * hw - .1, e * hw + .1])


func _hang(l: float, at: Callable, rod: Callable) -> void:
	var steel := Color("#8d9396")
	var wire := Color("#5a5f62")
	var top := 1.1 + l * .07  # the pylons' height over the deck
	var bays := roundi(l / 1.5)
	var cable := func(s: float) -> float: return lerpf(top, .75, 4 * s / l * (1 - s / l))
	for e in [[0.0, -1.0], [l, 1.0]]:
		for sd in [-1.0, 1.0]:
			rod.call(SOLID, steel, at.call(e[0], sd * 1.25, -.8), at.call(e[0], sd * 1.25, top + .1), .2)
			var anchor: Vector3 = at.call(e[0] + e[1] * top * 1.5, sd * 1.6, 0)
			anchor.y = height(anchor.x, anchor.z)
			rod.call(SOLID, wire, at.call(e[0], sd * 1.25, top), anchor, .08)
			tri(SOLID, Color("#8a867c"), Array(MeshKit.cbox(.7, .5, .7, anchor)))  # the cable's concrete block
		rod.call(SOLID, steel, at.call(e[0], -1.25, top - .1), at.call(e[0], 1.25, top - .1), .16)
		rod.call(SOLID, steel, at.call(e[0], -1.25, -.12), at.call(e[0], 1.25, -.12), .2)
	for k in bays:
		var s0 := l * k / bays
		var s1 := l * (k + 1) / bays
		quad(MESH, Color("#8d9396"), at.call(s0, -1, .02), at.call(s1, -1, .02), at.call(s1, 1, .02), at.call(s0, 1, .02))
		rod.call(SOLID, steel, at.call(s0, -1.1, -.06), at.call(s0, 1.1, -.06), .07)  # cross beam
		for sd in [-1.0, 1.0]:
			rod.call(SOLID, wire, at.call(s0, sd * 1.25, cable.call(s0)), at.call(s1, sd * 1.25, cable.call(s1)), .08)
			rod.call(SOLID, steel, at.call(s0, sd * 1.05, -.03), at.call(s1, sd * 1.05, -.03), .07)  # the floor's edge
			for y in [.5, 1.0]: rod.call(SOLID, wire, at.call(s0, sd * 1.1, y), at.call(s1, sd * 1.1, y), .04)
			quad(MESH, wire, at.call(s0, sd * 1.1, .05), at.call(s1, sd * 1.1, .05), at.call(s1, sd * 1.1, 1), at.call(s0, sd * 1.1, 1))  # netting
			if k: rod.call(SOLID, wire, at.call(s0, sd * 1.1, -.06), at.call(s0, sd * 1.25, cable.call(s0)), .045)


# Station platforms, normalised to the track (OSM draws their edges anywhere from on the ballast to a metre short of the train):
# the edge along a track stands PLATFORM_EDGE from its centre, and the top is flat across, PLATFORM_H over the nearest track's rail head
const PLATFORM_EDGE := 1.7  # edge to track centre (a coach is ~3.1 m wide)
const PLATFORM_H := .73  # top over the rail head: Trafikverket's standard height for new platforms
const RAIL_HEAD := .57  # above the formation: the rail bar in _railway is centred .5 up and .14 high
var platforms := []  # [polygon, bounds] as built


func platform_y(q: Vector2) -> float:
	var r := terrain.near_rail(q)
	return (r[1] + RAIL_HEAD + PLATFORM_H) if r.size() else height(q.x, q.y) + PLATFORM_H


func _platforms(list: Array) -> void:
	var clear := []  # no platform within PLATFORM_EDGE of any track centre, even between snapped vertices on a curve
	for r in terrain.rails: clear.append_array(Geometry2D.offset_polyline(r.p, PLATFORM_EDGE - .02))
	for raw in list:
		var poly := pts(raw)
		poly.remove_at(poly.size() - 1)
		if poly.size() < 3: continue
		for i in poly.size():  # a vertex near a track goes to PLATFORM_EDGE from it, in or out
			var best := [INF, Vector2.ZERO]
			for r in terrain.rails:
				for k in r.p.size() - 1:
					var c := Geometry2D.get_closest_point_to_segment(poly[i], r.p[k], r.p[k + 1])
					if c.distance_to(poly[i]) < best[0]: best = [c.distance_to(poly[i]), c]
			if best[0] > .3 and best[0] < PLATFORM_EDGE + 1.5: poly[i] = best[1] + (poly[i] - best[1]).normalized() * PLATFORM_EDGE
		var shapes := [poly]
		for c in clear:
			var cut := []
			for sh in shapes: for piece in Geometry2D.clip_polygons(sh, c): if not Geometry2D.is_polygon_clockwise(piece): cut.append(piece)
			shapes = cut
		for sh: PackedVector2Array in shapes:
			if absf(area(sh)) < 4.0: continue
			var r := Rect2(sh[0], Vector2.ZERO)
			for q in sh: r = r.expand(q)
			platforms.append([sh, r])
			_drape(sh, SOLID, Color("#8a8680"), 0.0, platform_y)
			var top := func(q: Vector2, dy: float) -> Vector3: return Vector3(q.x, platform_y(q) + dy, q.y)
			for i in sh.size():  # the sides down to the ground, and a white line 0.8 m in from the edge along a track
				var a := sh[i]
				var b := sh[(i + 1) % sh.size()]
				var k := maxi(1, ceili(a.distance_to(b) / 2.5))
				for m in k:
					var p0 := a.lerp(b, float(m) / k)
					var p1 := a.lerp(b, float(m + 1) / k)
					quad(SOLID, Color("#6a6660"), _on(p0, -.05), _on(p1, -.05), top.call(p1, 0), top.call(p0, 0))
				var ra := terrain.near_rail(a)
				var rb := terrain.near_rail(b)
				if ra.size() and rb.size() and ra[0] < PLATFORM_EDGE + .1 and rb[0] < PLATFORM_EDGE + .1 and a.distance_to(b) > 2:
					var inward := (b - a).orthogonal().normalized()
					if not in_poly((a + b) / 2 + inward, sh): inward = -inward
					var u := (b - a).normalized() * .8
					quad(SOLID, Color("#e8e4d8"), top.call(a + u + inward * .8, .01), top.call(b - u + inward * .8, .01), top.call(b - u + inward * .9, .01), top.call(a + u + inward * .9, .01))


# the railway on its formation (terrain.gd): ballast bed, two rails, sleepers; a bridge and wing walls at each underpass
func _railway() -> void:
	var sleepers := []
	for r in terrain.rails:
		var p: PackedVector2Array = r.p
		var f: PackedFloat32Array = r.f
		for i in p.size() - 1:
			var d := (p[i + 1] - p[i]).normalized()
			var nv := Vector2(-d.y, d.x)
			var P := func(k: int, o: float, y: float) -> Vector3: return Vector3(p[k].x + nv.x * o, f[k] + y, p[k].y + nv.y * o)
			quad(GRAVEL, Color("#6a6258"), P.call(i, -1.5, .4), P.call(i + 1, -1.5, .4), P.call(i + 1, 1.5, .4), P.call(i, 1.5, .4))
			for sd in [-1.0, 1.0]:
				quad(GRAVEL, Color("#5e574e"), P.call(i, sd * 1.5, .4), P.call(i + 1, sd * 1.5, .4), P.call(i + 1, sd * 2.6, 0), P.call(i, sd * 2.6, 0))
				tri(SOLID, Color("#5a5650"), Array(MeshKit.bar(P.call(i, sd * .72, .5), P.call(i + 1, sd * .72, .5), .08, .14)))
			var l := p[i].distance_to(p[i + 1])
			var s := 0.0
			while s < l:
				var q := p[i].lerp(p[i + 1], s / l)
				sleepers.append([q.x, lerpf(f[i], f[i + 1], s / l) + .46, q.y, atan2(d.x, d.y)])
				s += .65
	# overhead line: a mast with a cantilever every ~55 m on one side, messenger wire sagging between masts, contact wire, droppers
	var masts := []
	var wire := PackedVector3Array()
	for r in terrain.rails:
		var p: PackedVector2Array = r.p
		var f: PackedFloat32Array = r.f
		var smp := []  # [point, rail top, direction] about every 5 m
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			var n := maxi(1, ceili(l / 5.0))
			for k in n + (1 if i == p.size() - 2 else 0):
				smp.append([p[i].lerp(p[i + 1], float(k) / n), lerpf(f[i], f[i + 1], float(k) / n) + .5, (p[i + 1] - p[i]) / l])
		var prev := []
		for k in smp.size():
			var sp: Array = smp[k]
			var t := float(k % 11) / 11.0
			var mw := Vector3(sp[0].x, sp[1] + 6.9 - 4 * .7 * t * (1 - t), sp[0].y)
			var cw := Vector3(sp[0].x, sp[1] + 5.6, sp[0].y)
			if prev.size(): wire.append_array([prev[0], mw, prev[1], cw])
			wire.append_array([mw, cw])
			prev = [mw, cw]
			if k % 11: continue
			for sd in [1.0, -1.0]:  # the first side free of another track, a road or an underpass
				var nv: Vector2 = Vector2(-sp[2].y, sp[2].x) * sd
				var q: Vector2 = sp[0] + nv * 3.3
				var other: Array = terrain.near_rail(q)
				if (other.size() and other[0] < 3.0) or near_road(q.x, q.y, .6) or in_street(q, 0.0) or terrain.in_underpass(q): continue
				masts.append([q.x, sp[1], q.y, atan2(nv.y, -nv.x)])
				block(q, q, .12)
				break
	var mast := PackedVector3Array()  # local x points at the track
	mast.append_array(MeshKit.box(-.1, .1, -3.0, 7.4, -.1, .1))
	mast.append_array(MeshKit.box(0, 3.6, 6.25, 6.35, -.04, .04))
	mast.append_array(MeshKit.bar(Vector3(0, 7.2, 0), Vector3(3.3, 6.35, 0), .05))
	mast.append_array(MeshKit.box(3.28, 3.32, 5.6, 6.3, -.02, .02))
	inst(mast, masts, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[3]), Vector3(it[0], it[1], it[2])),
		func(_it) -> Color: return Color("#5a5e60"), SOLID, false)
	out.lines.append({cls = SOLID, verts = wire})
	var top := PackedVector3Array([  # a sleeper's top: the sides hardly show above the ballast at this resolution
		Vector3(-1.2, 0, -.12), Vector3(1.2, 0, -.12), Vector3(1.2, 0, .12), Vector3(-1.2, 0, -.12), Vector3(1.2, 0, .12), Vector3(-1.2, 0, .12)])
	inst(top, sleepers, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[3]), Vector3(it[0], it[1], it[2])),
		func(_it) -> Color: return Color("#3a3028"), SOLID, false)
	var concrete := Color("#8c9094")
	for u in terrain.under:  # one deck under all the tracks, so no gap between them (the walls come with the ground, _ground)
		var a: Vector2 = u.a
		var b: Vector2 = u.b
		var ax := (b - a).normalized()
		var nv := Vector2(-ax.y, ax.x)
		var lo := INF
		var hi := -INF
		var fy := INF
		var skew := 1.0
		var mid := a
		for r in terrain.rails:
			var p: PackedVector2Array = r.p
			for i in p.size() - 1:
				var c := Geometry2D.get_closest_points_between_segments(p[i], p[i + 1], a, b)
				if c[0].distance_to(c[1]) > .01: continue
				var t := c[0].distance_to(p[i]) / maxf(p[i].distance_to(p[i + 1]), .01)
				var y := lerpf(r.f[i], r.f[i + 1], t)
				fy = minf(fy, y)
				lo = minf(lo, (c[1] - a).dot(ax))
				hi = maxf(hi, (c[1] - a).dot(ax))
				skew = minf(skew, maxf(absf((p[i + 1] - p[i]).normalized().dot(nv)), .3))
				mid = c[1]
				tri(SOLID, Color("#c8c6bc"), Array(MeshKit.cbox(.7, .1, .25, Vector3(c[1].x, y - .95, c[1].y))))  # a ceiling lamp under each track
				tunnel_heads.append(Vector3(c[1].x, y - 1.0, c[1].y))  # shortcut: the shaders take a lamp's ground as 5.95 m below it; here it is 2.5-3.7 m
		if fy == INF: continue
		var m := a + ax * ((lo + hi) / 2)
		var along := ax * ((hi - lo) / 2 + 2.8)
		var across: Vector2 = nv * (u.hw / skew + 1.0)
		var P := [m - along - across, m + along - across, m + along + across, m - along + across]
		var at := func(k: int, y: float) -> Vector3: return Vector3(P[k].x, fy + y, P[k].y)
		quad(PLASTER, concrete, at.call(0, -.9), at.call(1, -.9), at.call(2, -.9), at.call(3, -.9))  # soffit
		quad(GRAVEL, Color("#6a6258"), at.call(0, -.02), at.call(3, -.02), at.call(2, -.02), at.call(1, -.02))  # ballast between the tracks
		for k in 4: quad(PLASTER, concrete, at.call(k, -.9), at.call((k + 1) % 4, -.9), at.call((k + 1) % 4, .45), at.call(k, .45))


# ground: one big grid with mottled colour; the stroke pass turns the mottling into paint
# a concrete pipe under each way that crosses a ditch (terrain.gd ditch), its two mouths in the ditch's bottom
func _culverts() -> void:
	var nodes := {}  # the points of roads with ditches -> [[half width incl. verge, along, road]]
	for e in roads:
		if e[0] not in Terrain.DITCH_ROADS or not _level(e): continue
		var p := pts(e[1])
		for i in p.size(): nodes.get_or_add(p[i], []).append([width(e) / 2 + verge(e), p[maxi(i - 1, 0)].direction_to(p[mini(i + 1, p.size() - 1)]), e])
	for e in roads:
		if not _level(e): continue
		var p := pts(e[1])
		for i in p.size():
			if not nodes.has(p[i]): continue
			for j in [i - 1, i + 1]:
				if j < 0 or j >= p.size(): continue
				var v := p[i].direction_to(p[j])
				var own: bool = e[0] in Terrain.DITCH_ROADS
				if own and i > 0 and i < p.size() - 1: continue  # the road that runs on through has its ditches beside it
				var by: Array = nodes[p[i]].filter(func(o: Array) -> bool: return not is_same(o[2], e) and absf(v.cross(o[1])) > .5)
				if by.is_empty(): continue
				var u: Vector2 = by[0][1]
				var across := absf(v.cross(u))
				if across < .5 or p[i].distance_to(p[j]) < 3.0: continue
				var mid: Vector2 = p[i] + v * (by[0][0] + Terrain.DITCH_AT) / across
				var half: float = (width(e) / 2 + (verge(e) + 2.0 if own else 1.25)) / across  # just out of the bank: the mouth shows, not the pipe
				var ends := [mid - u * half, mid + u * half]
				if ends.any(func(q: Vector2) -> bool: return terrain.ditch(q) < Terrain.DITCH * .4): continue
				_pipe(mid, ends)
	for l in terrain.field_lines:  # and under the tractor's way over a ditch between two fields
		var u: Vector2 = l[0].direction_to(l[1]) * (Terrain.FIELD_WAY + .45)
		if terrain.ditch(l[2] - u * 1.4) < Terrain.DITCH * .4 or terrain.ditch(l[2] + u * 1.4) < Terrain.DITCH * .4: continue
		_pipe(l[2], [l[2] - u, l[2] + u])
		for sd in [-.9, .9]:  # where its wheels go
			var n: Vector2 = u.orthogonal().normalized()
			var c: Vector2 = l[2] + u.normalized() * sd
			for k in 9:  # worn, not drawn: each bit its own width, a little to the side of the last
				var q := c + n * (k - 4) * .5 + u.normalized() * (_hash(c.x, c.y, 50 + k) - .5) * .16
				_ribbon(PackedVector2Array([q - n * .22, q + n * .22]), lerpf(.3, .55, _hash(c.x, c.y, 60 + k)), .03, GRAVEL, Color("#5a4632").lightened(.12 * _hash(c.x, c.y, 70 + k)))


func _pipe(mid: Vector2, ends: Array) -> void:
	var foot := ends.map(func(q: Vector2) -> Vector3:  # level with the ditch's bottom a little further on
		var f: Vector2 = q + mid.direction_to(q) * .8
		return Vector3(q.x, height(f.x, f.y) + .06, q.y))
	var a: Vector3 = foot[0]
	var b: Vector3 = foot[1]
	var along := (b - a).normalized()
	var t := Transform3D(Basis(along.cross(Vector3.UP).normalized(), along, Vector3.UP).orthonormalized(), (a + b) / 2)
	tri(SOLID, Color("#8f8d86"), Array(MeshKit.xf(MeshKit.cylinder(.2, .2, a.distance_to(b), 10), t)))
	tri(SOLID, Color("#0c0c0a"), Array(MeshKit.xf(MeshKit.cylinder(.15, .15, a.distance_to(b) + .02, 10), t)))
	culverts.append([mid, a, b])


var ditch_rows := {}  # Vector2i cell of 4 m -> [[point in the middle of a ditch, water level in a wet spring, how readily it fills 0..1]]


# How high the water stands along the ditches in a wet spring. No surface of its own: the ground carries the depth and its shader draws the water,
# lower as the ditch dries, with a wet bank above it (world.gdshader, g_ditch). Some stretches stay dry, and where it slopes the water runs off
func _ditch_water() -> void:
	if terrain.ditched.is_empty(): return
	var row := func(q: Vector2, u: Vector2) -> void:  # q in the middle of a ditch running along u
		if terrain.ditch(q) < Terrain.DITCH * .5: return
		var n := u.orthogonal()
		var low := height(q.x, q.y)
		var top := minf(low + .13, minf(height(q.x + n.x, q.y + n.y), height(q.x - n.x, q.y - n.y)) - .05)
		if top < low + .03: return  # a bank, not a ditch
		var w := q + terrain.org
		var fills := clampf(.2 + .95 * _vn(w.x / 11.0, w.y / 11.0, 91) - 1.2 * absf(height(q.x + u.x * 2.5, q.y + u.y * 2.5) - height(q.x - u.x * 2.5, q.y - u.y * 2.5)), 0.0, 1.0)
		ditch_rows.get_or_add(Vector2i((q / 4.0).floor()), []).append([q, top, fills])
	for l in terrain.field_lines: for s in ceili(l[0].distance_to(l[1]) / 1.5) + 1: row.call(l[0].move_toward(l[1], s * 1.5), l[0].direction_to(l[1]))
	for e in roads:
		if e[0] not in Terrain.DITCH_ROADS or not _level(e): continue
		var p := pts(e[1])
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			if l < .3: continue
			var u := p[i].direction_to(p[i + 1])
			for sd in [-1.0, 1.0]:
				for s in ceili(l / 1.5) + 1: row.call(p[i].move_toward(p[i + 1], s * 1.5) + u.orthogonal() * sd * (width(e) / 2 + verge(e) + Terrain.DITCH_AT), u)


func _ditch_depth(q: Vector3) -> Vector2:  # [how deep under a wet spring's water the ground is at q, how readily it fills]; no ditch: (0, 0)
	var sum := 0.0
	var top := 0.0
	var fills := 0.0
	var at := Vector2(q.x, q.z)
	var c := Vector2i((at / 4.0).floor())
	for z in range(c.y - 1, c.y + 2):
		for x in range(c.x - 1, c.x + 2):
			for r in ditch_rows.get(Vector2i(x, z), []):
				var d: float = at.distance_squared_to(r[0])
				if d > 6.8: continue
				var k := 1.0 / (d + .05)
				sum += k
				top += r[1] * k
				fills += r[2] * k
	if sum == 0.0: return Vector2.ZERO
	var deep := minf(top / sum - q.y, .16)  # down a slope the next stretch's water would stand high over this one, dry summer or not
	return Vector2(deep if deep < 0.0 or terrain.ditch(at) > .02 else 0.0, fills / sum)  # none on a way that crosses lower down


var culverts := []  # [middle, end, end] of each, for the test
const LUSH := Color("#46552c")  # the bottom of a ditch: damp, so greener and darker than the field beside it


func _ground(D: Dictionary) -> void:
	_ditch_water()
	var tint := []  # [polygon, colour, bounds]: forest floor, and grassy land use that OSM maps
	if cover.is_empty(): for f in D.forest: tint.append([pts(f), "#3a4a30"])  # with land cover, the forest floor comes from it
	var TINT := {"grave_yard": "#4a5c36", "park": "#5e7244"}
	for e in D.areas: if TINT.has(e[0]): tint.append([pts(e[1]), TINT[e[0]]])
	for t in tint:
		var r := Rect2(t[0][0], Vector2.ZERO)
		for q in t[0]: r = r.expand(q)
		t.append(r)
	var N := terrain.n - 1
	var S := terrain.step * N
	var col := []
	for j in N + 1:
		for i in N + 1:
			var x := -S / 2 + S * i / N
			var z := -S / 2 + S * j / N
			col.append(_ground_colour(x, z, tint))
	_verge_colours(col, N + 1)
	var gp := PackedVector3Array()  # the coarse grid's points, each once: a point is a corner of six triangles
	var gc := PackedColorArray(col)
	for idx in (N + 1) * (N + 1): gp.append(Vector3(-S / 2 + S * (idx % (N + 1)) / N, terrain.h[idx], -S / 2 + S * (idx / (N + 1)) / N))
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var mud := Color("#3a3a2c")
	var uvs := PackedVector2Array()  # and there the water (_ditch_depth)
	var nrm := PackedVector3Array()  # only in the ditches; zero elsewhere, and the shader takes the facet's own
	var fp := PackedVector3Array()  # a shaped cell's fine points and their colours, each once
	var fc := PackedColorArray()
	for j in N:
		for i in N:
			var k := j * (N + 1) + i
			if not terrain.fine.has(Vector2i(i, j)):
				v.append(gp[k]); v.append(gp[k + 1]); v.append(gp[k + N + 2]); v.append(gp[k]); v.append(gp[k + N + 2]); v.append(gp[k + N + 1])
				c.append(gc[k]); c.append(gc[k + 1]); c.append(gc[k + N + 2]); c.append(gc[k]); c.append(gc[k + N + 2]); c.append(gc[k + N + 1])
				continue
			var F := terrain.cell_f(Vector2i(i, j))
			fp.resize((F + 1) * (F + 1))
			fc.resize((F + 1) * (F + 1))
			var f: PackedFloat32Array = terrain.fine[Vector2i(i, j)]  # a shaped cell on its fine grid; colour blends the coarse corners, mud below the water line
			var shade := func(q: Vector3) -> Color:
				var fx := clampf((q.x + S / 2) / terrain.step - i, 0, 1)
				var fz := clampf((q.z + S / 2) / terrain.step - j, 0, 1)
				var cc: Color = (col[k] as Color).lerp(col[k + 1], fx).lerp((col[k + N + 1] as Color).lerp(col[k + N + 2], fx), fz)
				if q.y < terrain.h0(q.x, q.z) - .45 and terrain.under_at(Vector2(q.x, q.z), Terrain.SIDE).is_empty(): cc = cc.lerp(mud, .6)
				return cc
			if terrain.split.has(Vector2i(i, j)):  # cut along an underpass wall line; the wall fills the step
				var s := terrain.step / F
				for b in F:
					for a in F:
						var o := Vector2(-S / 2 + i * terrain.step + a * s, -S / 2 + j * terrain.step + b * s)
						for tri3 in [[[0, 0], [1, 0], [1, 1]], [[0, 0], [1, 1], [0, 1]]]:
							var P := []
							var H := []
							for t in tri3:
								P.append(o + Vector2(t[0], t[1]) * s)
								H.append(f[(b + t[1]) * (F + 1) + a + t[0]])
							var cut := terrain.split_tri(P, H)
							for piece in cut.pieces:
								for t in range(1, piece.size() - 1):
									for q in [piece[0], piece[t], piece[t + 1]]:
										v.append(q)
										c.append(shade.call(q))
							if cut.wall.size():
								var w: Array = cut.wall
								quad(PLASTER, Color("#8c9094"), w[0] - Vector3(0, .3, 0), w[1] - Vector3(0, .3, 0), w[3] + Vector3(0, .3, 0), w[2] + Vector3(0, .3, 0))
								if w[2].y - w[0].y > .4 and w[3].y - w[1].y > .4: tri(SOLID, Color("#a4a8aa"), Array(MeshKit.bar(w[2] + Vector3(0, .3, 0), w[3] + Vector3(0, .3, 0), .3, .1)))  # coping
				continue
			for b in F + 1:
				for a in F + 1:
					var fx := float(a) / F
					var fz := float(b) / F
					var y := f[b * (F + 1) + a]
					var cc: Color = (col[k] as Color).lerp(col[k + 1], fx).lerp((col[k + N + 1] as Color).lerp(col[k + N + 2], fx), fz)
					var at := Vector2(-S / 2 + (i + fx) * terrain.step, -S / 2 + (j + fz) * terrain.step)
					var dug := terrain.ditch(at) if F > terrain.F else 0.0
					if dug > 0.0: cc = cc.lerp(LUSH, dug / Terrain.DITCH * .6)
					elif y < terrain.h0(at.x, at.y) - .45: cc = cc.lerp(mud, .6)
					fp[b * (F + 1) + a] = Vector3(-S / 2 + (i + fx) * terrain.step, y, -S / 2 + (j + fz) * terrain.step)
					fc[b * (F + 1) + a] = cc
			if F > terrain.F:  # a ditch: evened-out normals, or its sides are flat facets with a hard line along the road
				var s := terrain.step / F
				nrm.resize(v.size())
				uvs.resize(v.size())
				var fnr := PackedVector3Array()
				var fuv := PackedVector2Array()
				for b in F + 1:
					for a in F + 1:
						var q := fp[b * (F + 1) + a]
						var lo_x := f[b * (F + 1) + a - 1] if a > 0 else height(q.x - s, q.z)
						var hi_x := f[b * (F + 1) + a + 1] if a < F else height(q.x + s, q.z)
						var lo_z := f[(b - 1) * (F + 1) + a] if b > 0 else height(q.x, q.z - s)
						var hi_z := f[(b + 1) * (F + 1) + a] if b < F else height(q.x, q.z + s)
						fuv.append(_ditch_depth(q))
						fnr.append(Vector3(lo_x - hi_x, 2.0 * s, lo_z - hi_z).normalized())
				for b in F:
					for a in F:
						var q := b * (F + 1) + a
						for idx in [q, q + 1, q + F + 2, q, q + F + 2, q + F + 1]:
							nrm.append(fnr[idx])
							uvs.append(fuv[idx])
			for b in F:
				for a in F:
					var q := b * (F + 1) + a
					for idx in [q, q + 1, q + F + 2, q, q + F + 2, q + F + 1]:
						v.append(fp[idx])
						c.append(fc[idx])
	out.meshes.append({cls = GRASS, verts = v, cols = c})
	terrain.dug.clear()
	if nrm.size():
		nrm.resize(v.size())
		uvs.resize(v.size())
		out.meshes[-1].merge({normals = nrm, uvs = uvs})


func _ground_colour(x: float, z: float, tint: Array) -> Color:  # one ground-grid point: forest floor and grassy land use, else lawn; FjallGenerator overrides it
	var c := "#56683e"
	for t in tint:
		if t[2].has_point(Vector2(x, z)) and in_poly(Vector2(x, z), t[0]): c = t[1]; break
	if c == "#56683e": c = _cover_colour(cover_at(x, z), c)
	var dh := (rnd() - .5) * .03  # hue first, then lightness, as 04 draws them
	return _offset_l(Color(c), (rnd() - .5) * .07, dh)



static func _cover_colour(k: int, lawn: String) -> String:  # the ground under an NMD class
	if k == 3: return "#7c7a46"  # arable field
	if k == 118 or k == 128: return "#5e5a3a"  # clear-cut
	if CONIFER.has(k): return "#3a4a30"  # forest floor
	if k >= 200 and k < 300: return "#5a5c42"  # wetland
	if k >= 4211 and k <= 4213: return "#4e6036"  # bushy ground
	if k >= 4221 and k <= 4223: return "#5e5c3c"  # heath
	if k >= 4231 and k <= 4233: return "#64743e"  # grassland, pasture
	return lawn


# ---------- street lamps, power poles, wires ----------
func _street_furniture(R: Array) -> Array:
	var lamps := []
	var poles := []
	var spans := []
	var chain := {}  # where a street's OSM way ends: the lamp rhythm carries on into the way that starts there
	var lamp_cells := {}
	var lamp_free := func(q: Vector2) -> bool:  # no other lamp within 12 m
		for c in _cells(Rect2(q, Vector2.ZERO).grow(12)):
			for o in lamp_cells.get(c, []): if o.distance_to(q) < 12: return false
		return true
	for e in R:
		var cls: String = e[0]
		if _is_bridge(e): continue  # nothing stands on a bridge deck
		var p := pts(e[1])
		here(p[0].x + p[-1].x, p[0].y + p[-1].y, 4)
		var lamp := cls == "secondary" or cls == "tertiary" or cls == "residential" or cls == "living_street" or cls == "storgata"
		var power := cls == "unclassified" or cls == "track" or (cls == "residential" and rnd() < .5)
		if not lamp and not power: continue
		var step := 30.0 if lamp else 42.0
		var off: float = _verge(e, .4) if lamp and reach(e) > 0.0 else width(e) / 2 + reach(e) + (1.2 if lamp else 2.2)  # a lamp stands behind a sidewalk, not on it
		var carry := step * (.5 if cls == "storgata" else rnd())  # not rnd(): a new road class must not move what the stream places after it
		var key := [cls, e[4] if e.size() > 4 else "", Vector2i(roundi(p[0].x * 10), roundi(p[0].y * 10))]
		if lamp and chain.has(key): carry = chain[key]
		var prev = null
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var l := a.distance_to(b)
			if l == 0: continue
			var n := Vector2(-(b.y - a.y), b.x - a.x) / l
			var s := carry
			while s < l:
				var side := 1.0 if lamp else -1.0
				var q := a + (b - a) * s / l + n * off * side
				var bad := func(q2: Vector2) -> bool: return near_building(q2.x, q2.y, .8) or terrain.in_underpass(q2) or in_street(q2, .2)
				if lamp:  # a lamp in the way moves up to 6 m along the street before it is left out
					var found := false
					for sh in [0.0, 3.0, -3.0, 6.0, -6.0]:
						if s + sh < 0 or s + sh > l: continue
						var q2: Vector2 = a + (b - a) * (s + sh) / l + n * off * side
						if not bad.call(q2) and lamp_free.call(q2) and (_speed_at(e, q2) < OPEN_ROAD or _lit(q2)): q = q2; found = true; break
					if not found: s += step; continue
				elif bad.call(q): prev = null; s += step; continue
				if lamp:
					lamps.append([q.x, q.y, atan2(-n.x * side, -n.y * side)])
					var lc := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
					if not lamp_cells.has(lc): lamp_cells[lc] = []
					lamp_cells[lc].append(q)
				else:
					var pp := [q.x, q.y, atan2(b.x - a.x, b.y - a.y)]
					if prev != null: spans.append([prev, pp])
					poles.append(pp)
					block(q, q, .16)
					prev = pp
				s += step
			carry = fmod(carry - l, step)
			if carry < 0: carry += step
		if lamp: chain[[cls, e[4] if e.size() > 4 else "", Vector2i(roundi(p[-1].x * 10), roundi(p[-1].y * 10))]] = carry
	_road_line(R, poles, spans)
	# the spawn: on the tertiary road nearest the centre, facing the golden-hour sun, an estate in the first view
	var sp = null
	for e in R:
		if e[0] != "tertiary": continue
		for i in e[1].size() - 1:
			var d := Vector2(e[1][i][0], e[1][i][1]).length()
			if sp == null or d < sp.d: sp = {d = d, p = Vector2(e[1][i][0], e[1][i][1]), q = Vector2(e[1][i + 1][0], e[1][i + 1][1])}
	if sp:
		var yaw := deg_to_rad(GOLDEN_SUN_AZ) + PI - .3
		out.spawn = Vector3(sp.p.x, sp.p.y, yaw)
	var at := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]), Vector3(it[0], 0, it[1]))
	var metal := func(_it) -> Color: return Color("#8a9094")  # hot-dip galvanised grey, as on Swedish street lamps
	var wood := func(_it) -> Color: return Color("#4a3b2d")
	lamp_src = lamps
	pole_src = poles
	lamp_groups = [inst(MeshKit.cbox(.14, 6.2, .14, Vector3(0, 3.1, 0)), lamps, at, metal), inst(MeshKit.cbox(.1, .1, 1.4, Vector3(0, 6.15, .7)), lamps, at, metal),
		inst(MeshKit.cbox(.5, .14, .7, Vector3(0, 6.07, 1.35)), lamps, at, metal)]
	inst(MeshKit.xf(MeshKit.cylinder(.12, .16, 8.5, 5), Transform3D(Basis(), Vector3(0, 4.25, 0))), poles, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(), Vector3(it[0], 0, it[1])), wood)
	inst(MeshKit.cbox(1.6, .1, .1, Vector3(0, 8.1, 0)), poles, at, wood)
	var wire := PackedVector3Array()
	for sp2 in spans:
		var p: Array = sp2[0]
		var q: Array = sp2[1]
		for sx in [-.7, .7]:
			var pa := Vector2(p[0] + cos(p[2]) * sx, p[1] - sin(p[2]) * sx)
			var qa := Vector2(q[0] + cos(q[2]) * sx, q[1] - sin(q[2]) * sx)
			var span := pa.distance_to(qa)
			var hp := height(p[0], p[1])
			var hq := height(q[0], q[1])
			for i in 8:
				for t in [i / 8.0, (i + 1) / 8.0]:
					var w := pa.lerp(qa, t)
					wire.append(Vector3(w.x, 8.15 - 4 * .012 * span * t * (1 - t) + lerpf(hp, hq, t), w.y))  # sag
	out.lines.append({cls = SOLID, verts = wire})
	var heads := []
	for it in lamps: heads.append(Vector3(it[0] + sin(it[2]) * 1.35, LAMP_H + height(it[0], it[1]), it[1] + cos(it[2]) * 1.35))
	lamp_heads = heads
	return [heads, {sp = sp}]


# Whether a country road has lamps at q: in a village, at a bus stop, and where two of the state's roads meet; dark between them (docs/VARLDSBYGGE.md). Our guess:
# no open data says where Trafikverket's lamps stand
func _lit(q: Vector2) -> bool:
	for s in bus_stops: if Vector2(s[2], s[3]).distance_to(q) < 45.0: return true
	for j in junction_arms:
		if j[0].distance_to(q) < 65.0 and j[1].filter(func(a: Array) -> bool: return _adt(roads[a[2]]) > 0).size() > 2: return true
	var near := {}
	for c in _cells(Rect2(q, Vector2.ZERO).grow(50)):
		for i in solid_grid.get(c, []): if area(out.solids[i]) > 60.0 and _centre(out.solids[i]).distance_to(q) < 50.0: near[i] = true
	return near.size() >= 3


# A power line beside the state's country roads, past the ditch, over open ground: in the forest the lines are in the ground or in a cutting of their own. No random numbers.
# shortcut: always on the left of the way as it is drawn, so it changes sides where two ways of a road are drawn against each other; carry the side over if that shows
func _road_line(R: Array, poles: Array, spans: Array) -> void:
	var fits := func(q: Vector2) -> bool:
		for d in [Vector2.ZERO, Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]: if CONIFER.has(cover_at(q.x + d.x, q.y + d.y)): return false
		return not near_building(q.x, q.y, 4.0) and not _wet(q.x, q.y) and not terrain.in_underpass(q) and not in_street(q, 1.0) and not poles.any(func(o: Array) -> bool: return Vector2(o[0], o[1]).distance_to(q) < 15.0)
	for e in R:
		if _adt(e) == 0 or not _level(e): continue
		var p := pts(e[1])
		var run := []
		var s := 20.0
		while s < _length(p) + 60.0:  # past the end by more than the shifts below, so the last run is always closed
			var pole := []
			for ds in [0.0, 6.0, -6.0, 12.0, -12.0]:
				var c := _along(p, 0, 1, s + ds)
				if c.is_empty() or _speed_at(e, c[0]) < OPEN_ROAD: continue
				var t: Vector2 = c[1]
				var q: Vector2 = c[0] + Vector2(t.y, -t.x) * _verge(e, 7.0)
				if fits.call(q): pole = [q.x, q.y, atan2(t.x, t.y)]; break
			if pole: run.append(pole)
			else:
				if run.size() > 2:  # one or two alone lead nowhere
					for i in run.size():
						poles.append(run[i])
						block(Vector2(run[i][0], run[i][1]), Vector2(run[i][0], run[i][1]), .16)
						if i: spans.append([run[i - 1], run[i]])
				run = []
			s += 45.0


# ---------- railway signals, bell towers, chimneys: things OSM places as points ----------
func _landmarks(D: Dictionary) -> void:
	var at := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(), Vector3(it[0], 0, it[1]))
	var signals := []  # OSM puts a signal on the track; the mast stands beside it, at the formation edge
	for q in D.signals:
		var best := [INF, Vector2(q[0], q[1])]
		for r in terrain.rails:
			for i in r.p.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(Vector2(q[0], q[1]), r.p[i], r.p[i + 1])
				if c.distance_to(Vector2(q[0], q[1])) < best[0]:
					var d: Vector2 = (r.p[i + 1] - r.p[i]).normalized()
					best = [c.distance_to(Vector2(q[0], q[1])), c + Vector2(d.y, -d.x) * 2.3]
		signals.append([best[1].x, best[1].y])
		block(best[1], best[1], .1)
	inst(MeshKit.cbox(.12, 4, .12, Vector3(0, 2, 0)), signals, at, func(_it) -> Color: return Color("#3c4046"))
	inst(MeshKit.cbox(.34, .8, .2, Vector3(0, 4.1, 0)), signals, at, func(_it) -> Color: return Color("#101114"))
	for t in D.towers:
		if churches.swallowed.has(t): continue
		var g := _on(Vector2(t[1], t[2]), 0)
		block(Vector2(t[1], t[2]), Vector2(t[1], t[2]), 1.2 if t[0] == "chimney" else 2.1)
		if t[0] == "chimney":
			var h: float = t[3] if t[3] > 0 else 25.0
			tri(PLASTER, Color("#9a948a"), Array(MeshKit.xf(MeshKit.cylinder(.8, 1.2, h, 8), Transform3D(Basis(), g + Vector3(0, h / 2, 0)))))
		else:  # freestanding bell tower (klockstapel): tall tarred-wood body, steep pyramid roof
			var h: float = t[3] if t[3] > 0 else 14.0
			var w := 1.7
			tri(WOOD, Color("#4a2a22"), Array(MeshKit.box(g.x - w, g.x + w, g.y - .3, g.y + h * .62, g.z - w, g.z + w)))
			var top := g + Vector3(0, h, 0)
			for c in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
				tri(ROOF, Color("#2e2a28"), [g + Vector3(c[0] * (w + .4), h * .62, c[1] * (w + .4)), g + Vector3(c[2] * (w + .4), h * .62, c[3] * (w + .4)), top])


# far: drawn up to this distance (0: always). flat: it lies on something else, so it casts no shadow. lod, when a group has one: a coarser mesh drawn in its place from WorldView.LOD_NEAR out
func inst(verts: PackedVector3Array, list: Array, place: Callable, colour: Callable, cls := SOLID, on_ground := true) -> Dictionary:
	if list.is_empty() or verts.is_empty(): return {}
	var xs: Array[Transform3D] = []
	var cs := PackedColorArray()
	var plants: bool = local_draws and cls in [LEAF, VEG] and list[0] is Array and list[0][0] is float  # the instances that draw from rnd()
	for i in list.size():
		if plants: here(list[i][0], list[i][1], 3)
		var t: Transform3D = place.call(list[i], i)
		if on_ground: t.origin.y += height(t.origin.x, t.origin.z)  # instances stand on the ground unless placed absolutely
		xs.append(t)
		cs.append(colour.call(list[i]))
	var g := {cls = cls, verts = verts, xforms = xs, cols = cs, far = 0.0}
	var st := get_stack()  # debug builds only: which function made the group, for tests/sweep.gd's reports
	g.src = st[1].function if st.size() > 1 else ""
	out.inst.append(g)
	return g


# ---------- cars ----------
func _cars(R: Array, ctx: Dictionary) -> void:
	for type in CarModels.TYPES: cars[type] = []
	var car_at := func(type: String, x: float, z: float, r: float, paint = null, lit := false, drive = false) -> bool:  # drive: true, or [x, z, yaw] where it parks instead if no driveway is free
		if near_building(x, z, 1.6): return false
		for o in out.obstacles:
			if Vector2(o.x - x, o.z - z).length() < 5.5: return false
		var o := {x = x, z = z, r = r, hl = 2.4, hw = 1.0}
		cars[type].append([x, z, r, paint if paint != null else pick(PAINT[type]), lit, o if drive else null, drive if drive is Array else null, o])
		out.obstacles.append(o)
		return true
	var sp = ctx.sp
	if sp:
		var yaw := deg_to_rad(GOLDEN_SUN_AZ) + PI - .3
		var f := Vector2(-sin(yaw), -cos(yaw))
		var ra := atan2(sp.q.x - sp.p.x, sp.q.y - sp.p.y)
		var u: Vector2 = (sp.q - sp.p).normalized()
		u *= signf(u.dot(f) + 1e-6)
		var side := Vector2(f.y, -f.x)  # the side the estate stands on, at the kerb 11 m ahead if no driveway is near
		var k: Vector2 = sp.p + u * 11
		var near := [INF, k, u]  # the road can bend: the nearest point of a tertiary road to k, and its direction there
		for cell in _cells(Rect2(k, Vector2.ZERO).grow(12)):
			for sg in seg_grid.get(cell, []):
				if sg[2] != "tertiary" or sg[0] == sg[1]: continue
				var c := Geometry2D.get_closest_point_to_segment(k, sg[0], sg[1])
				if c.distance_to(k) < near[0]: near = [c.distance_to(k), c, (sg[1] - sg[0]).normalized()]
		u = near[2] * signf(near[2].dot(u) + 1e-6)
		var n := Vector2(-u.y, u.x) * signf(Vector2(-u.y, u.x).dot(side) + 1e-6)
		var kerb: Vector2 = near[1] + n * (RW.tertiary / 2 - 1.05)
		car_at.call("estate90", sp.p.x + f.x * 11 + f.y * 5, sp.p.y + f.y * 11 - f.x * 5, ra + .15, null, false, [kerb.x, kerb.y, atan2(u.x, u.y)])
	var street := RegEx.create_from_string("residential|tertiary|living_street|service")
	for e in R:
		var cls: String = e[0]
		if not street.search(cls) or _is_bridge(e): continue
		var p := pts(e[1])
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var l := a.distance_to(b)
			if l == 0: continue
			var n := Vector2(-(b.y - a.y), b.x - a.x) / l
			var ra := atan2(b.x - a.x, b.y - a.y)
			here(a.x + b.x, a.y + b.y, 5)
			var t := 4.0
			while t < l - 4:
				if rnd() > (.12 if cls == "service" else .055): t += 9; continue
				var side := -1.0 if rnd() < .5 else 1.0
				var drive := rnd() < .45
				var off: float = width(e) / 2 + 4 if drive else width(e) / 2 - 1.05
				var q := a + (b - a) * t / l + n * off * side
				var type := CarModels.pick(rnd())
				if not drive and (hand(e).has("islands") or flank(e, 0 if side > 0 else 1)[0] > 0.0): t += 9; continue  # no cars at the kerb there
				car_at.call(type, q.x, q.y, (ra + side * PI / 2 + (rnd() - .5) * .3) if drive else (ra + (0.0 if rnd() < .5 else PI)), null, false, drive)
				t += 9
	for sl in _parking_slots():  # the OSM parking areas: about half the bays are taken
		here(sl[0].x, sl[0].y, 6)
		if prng.randf() > .55: continue
		var type := CarModels.pick(prng.randf())
		var yaw: float = sl[1] + (prng.randf() - .5) * .08
		var paint: String = PAINT[type][prng.randi() % PAINT[type].size()]
		if Pick.at(Pick.key("", "bays"), sl[0], 1.0, 0) > BAY_TAKEN: continue  # after the draws, so the props' stream stays put
		var o := {x = sl[0].x, z = sl[0].y, r = sl[1], hl = 2.4, hw = 1.0}
		cars[type].append([sl[0].x, sl[0].y, yaw, paint, false, null, null, o])
		out.obstacles.append(o)


# The cars _cars put off the street "on a driveway" (and the one by the spawn) are placed before the plots draw their driveways,
# so they stood on lawns: each moves onto the nearest free driveway within 16 m, nose in, or (the spawn's estate) to the kerb, or goes.
# Then about two in five of the driveways still free get a car of their own (#51), chosen by Pick, so no random stream moves.
func _to_drives(D: Dictionary) -> void:
	var used := {}
	for type in cars:
		var keep := []
		for it in cars[type]:
			if it[5] == null:
				keep.append(it)
				continue
			var q := Vector2(it[0], it[1])
			var best := []
			for cell in _cells(Rect2(q, Vector2.ZERO).grow(16)):
				for d in drive_grid.get(cell, []):
					if used.has(d[0]) or d.size() > 3: continue
					var dist := seg_dist(q, d[0], d[1])
					if dist < 16 and (best.is_empty() or dist < best[1]): best = [d, dist]
			out.obstacles.erase(it[5])
			var spots := []  # [x, z, yaw, driveway]
			if best.size():
				var ds := _drive_spot(best[0])
				if ds.size(): spots.append(ds)
			if it[6] != null and not near_building(it[6][0], it[6][1], 1.6) and not _on_drive(Vector2(it[6][0], it[6][1]), 2.4): spots.append(it[6] + [null])
			var spot := []
			for sp in spots:
				var ok := true
				for o in out.obstacles: ok = ok and Vector2(o.x, o.z).distance_to(Vector2(sp[0], sp[1])) > 4.5
				if ok:
					spot = sp
					break
			if spot.is_empty(): continue
			if spot[3] != null: used[spot[3]] = true
			it[0] = spot[0]
			it[1] = spot[1]
			it[2] = spot[2]
			it[5].x = it[0]
			it[5].z = it[1]
			it[5].r = it[2]
			out.obstacles.append(it[5])
			_grid_car(Vector2(it[0], it[1]), it[2])
			keep.append(it)
		cars[type] = keep
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	var org := Vector2(oa[0], oa[1])
	var pk := Pick.key(String(D.get("area", {}).get("name", "")), "drive cars")
	for d in drive_list:
		var w: Vector2 = d[1] + org
		if used.has(d[0]) or Pick.at(pk, w, 1.0, 0) > .4: continue
		var sp := _drive_spot(d)
		if sp.is_empty() or out.obstacles.any(func(o: Dictionary) -> bool: return Vector2(o.x, o.z).distance_to(Vector2(sp[0], sp[1])) < 4.5): continue
		used[d[0]] = true
		var type := CarModels.pick(Pick.at(pk, w, 1.0, 1))
		var o := {x = sp[0], z = sp[1], r = sp[2], hl = 2.4, hw = 1.0}
		cars[type].append([sp[0], sp[1], sp[2], PAINT[type][int(Pick.at(pk, w, 1.0, 2) * PAINT[type].size())], false, o, null, o])
		out.obstacles.append(o)
		_grid_car(Vector2(sp[0], sp[1]), sp[2])


# Where a gravel driveway is used, wheels wear two darker tracks into it from the road, and a little gravel is carried out onto the street (#51).
# Chosen by Pick, so nothing else moves; drawn a few millimetres over the driveway (3 cm) and the road (4 cm), as the ribbons stack.
func _drive_wear(D: Dictionary) -> void:
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	var org := Vector2(oa[0], oa[1])
	var pk := Pick.key(String(D.get("area", {}).get("name", "")), "drive wear")
	for d in drive_list:
		if not d[2]: continue
		var p0: Vector2 = d[0]
		var f: Vector2 = (d[1] - p0).normalized()
		var l := minf(p0.distance_to(d[1]) - 1.0, 6.0)
		if Pick.at(pk, p0 + org, 1.0, 0) < .6 and l > 2.0:
			for side: float in [-.75, .75]:
				var o := f.orthogonal() * side
				_ribbon(PackedVector2Array([p0 + f * .4 + o, p0 + f * l + o]), .35, .036, GRAVEL, Color("#6f675a"))
		if Pick.at(pk, p0 + org, 1.0, 1) < .5:  # a few loose patches, thinning out from the driveway's mouth
			var ix := Pick.cell(p0.x + org.x, 1.0)
			var iz := Pick.cell(p0.y + org.y, 1.0)
			for j in 6:
				var a := Pick.unit(pk, ix, iz, 10 + j)
				var g: Vector2 = p0 - f * (.1 + .9 * a * a) + f.orthogonal() * (Pick.unit(pk, ix, iz, 20 + j) - .5) * 2.4
				var h := f.rotated((Pick.unit(pk, ix, iz, 30 + j) - .5) * 1.2) * (.15 + .2 * Pick.unit(pk, ix, iz, 40 + j))
				_ribbon(PackedVector2Array([g - h, g + h]), .2 + .25 * Pick.unit(pk, ix, iz, 50 + j), .046, GRAVEL, Color("#8a8070"))


func _drive_spot(d: Array) -> Array:  # [x, z, yaw, driveway] nose in at the driveway's inner end, or [] where the car would not fit or stand level
	var f: Vector2 = (d[1] - d[0]).normalized()
	var c: Vector2 = d[1] - f * 2.6
	if near_building(c.x, c.y, 1.1) or in_street(c - f * 2.4, .2, false): return []
	var r := f.orthogonal()
	if absf(height(c.x + f.x * 1.3, c.y + f.y * 1.3) - height(c.x - f.x * 1.3, c.y - f.y * 1.3)) > 2.6 * .12: return []  # steeper than 12 % along
	if absf(height(c.x + r.x * .8, c.y + r.y * .8) - height(c.x - r.x * .8, c.y - r.y * .8)) > 1.6 * .08: return []  # or 8 % across
	return [c.x, c.y, atan2(f.x, f.y), d[0]]


func _grid_car(c: Vector2, yaw: float) -> void:
	var g := Vector2i(floori(c.x / 8), floori(c.y / 8))
	if not car_grid.has(g): car_grid[g] = []
	car_grid[g].append([c, Vector2(sin(yaw), cos(yaw))])


func _near_car(q: Vector2, m: float) -> bool:  # within m of a parked car's body (4.6 x 1.9 m)
	var g := Vector2i(floori(q.x / 8), floori(q.y / 8))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for c in car_grid.get(g + Vector2i(dx, dz), []):
				var d: Vector2 = q - c[0]
				if absf(d.dot(c[1])) < 2.3 + m and absf(d.cross(c[1])) < .95 + m: return true
	return false


# Lamps, signs, garden things and the plots' fences come from many places, some after the cars: a car that one of them stands in goes,
# with its obstacle, before the cars are drawn (one rule here instead of a car check in every placement). No random numbers.
func _free_cars() -> void:
	var grid := {}
	for w in out.walls:
		if w.size() > 3: continue  # bridge railings
		for c in _cells(Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2])):
			if not grid.has(c): grid[c] = []
			grid[c].append(w)
	for type in cars:
		cars[type] = cars[type].filter(func(it: Array) -> bool:
			var c := Vector2(it[0], it[1])
			var f := Vector2(sin(it[2]), cos(it[2]))
			var sd := Vector2(f.y, -f.x)
			var box := PackedVector2Array([c + f * 2.2 + sd * .9, c + f * 2.2 - sd * .9, c - f * 2.2 - sd * .9, c - f * 2.2 + sd * .9])
			if _on_carriageway(c, f):
				out.obstacles.erase(it[7])
				return false
			var seen := {}
			for cell in _cells(Rect2(c, Vector2.ZERO).grow(2.4)):
				for w in grid.get(cell, []):
					if seen.has(w): continue
					seen[w] = true
					var hit: bool = in_poly(w[0], box) or in_poly(w[1], box)
					for k in 4: hit = hit or Geometry2D.segment_intersects_segment(box[k], box[(k + 1) % 4], w[0], w[1]) != null
					if hit:
						out.obstacles.erase(it[7])
						return false
			return true)


# No car stands in the road: none of the streets is wide enough to park along (kerb parking and bays drawn over an aisle both go).
func _on_carriageway(c: Vector2, f: Vector2) -> bool:
	var sd := Vector2(f.y, -f.x)
	for along: float in [-2.2, 0.0, 2.2]:
		for across: float in [-.9, 0.0, .9]:
			var q := c + f * along + sd * across
			for s in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
				if CARS.has(s[2]) and seg_dist(q, s[0], s[1]) < seg_w(s) / 2 - .25: return true
	return false


func _draw_cars() -> void:
	var place := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]), Vector3(it[0], 0, it[1]))
	for type in cars:
		var list: Array = cars[type]
		if list.is_empty(): continue
		var T: Dictionary = CarModels.model(type)
		inst(T.B, list, place, func(it) -> Color: return Color(Color(it[3]), car_dirt(fposmod(sin(it[0] * 12.9898 + it[1] * 78.233) * 43758.5453, 1.0))), CARBODY).normals = T.normals.B  # by position, so the random stream is untouched
		inst(T.Gl, list, place, func(it) -> Color: return _seat(it, type), CARGLASS).normals = T.normals.Gl  # the seat colour is picked by position, so the random stream is untouched
		inst(T.K, list, place, func(_it) -> Color: return Color("#101114"))
		inst(T.C, list, place, func(_it) -> Color: return Color("#c4c8cc"))
		inst(T.Pl, list, place, func(_it) -> Color: return Color("#e4e2d8"))
		inst(T.T, list, place, func(it) -> Color: return Color(.541, .149, .149, 1.0 if it[4] else 0.0), TAIL)  # alpha: lit at dusk
		for it in list:
			if not it[4]: continue
			for sx in [-.64, .64]:  # 12 cm outside the lens, so the depth test sees it
				var lz: float = T.tl - .12
				out.tails.append(Vector3(it[0] + sx * cos(it[2]) + lz * sin(it[2]), TAIL_H + height(it[0], it[1]), it[1] - sx * sin(it[2]) + lz * cos(it[2])))
		inst(T.H, list, place, func(_it) -> Color: return Color("#d8d6cc"))
		for it in list: _car_contact(it[0], it[1], it[2])


static func car_dirt(r: float) -> float:  # r in [0, 1): how dirty one car is, .15-1; skewed high, so about one in thirty is nearly clean
	return .15 + .85 * sqrt(r)


func _seat(it: Array, type: String) -> Color:  # rgb: seat colour, picked by position so the random stream is untouched; a: the car type, which the glass shader reads its cabin size from
	var c := Color(SEATS[int(absf(it[0] * 3.1 + it[1] * 1.7)) % SEATS.size()])
	c.a = CarModels.glass_alpha(type)
	return c


# A small grounding cue under a parked car (#52): two dark steps on a rounded footprint a little outside the chassis, laid on the ground like a road
# marking. Its class follows the surface, so the shader's snow and wet logic treats it as that surface. No random numbers.
func _car_contact(x: float, z: float, yaw: float) -> void:
	var q := Vector2(x, z)
	var paved := ground_kind(x, z) == "road" or _on_drive(q, 0) or park_polys.any(func(pp: PackedVector2Array) -> bool: return in_poly(q, pp))
	var f := Vector2(sin(yaw), cos(yaw))  # the car's length axis, as the instance transform turns it
	var w := Vector2(cos(yaw), -sin(yaw))
	var steps := [[2.45, 1.15, Color("#2c2e34") if paved else Color("#364228")], [2.15, .95, Color("#1c1d21") if paved else Color("#232b1a")]]
	for k in steps.size():
		var hl: float = steps[k][0]
		var hw: float = steps[k][1]
		var c := .45
		var corners := [[-hl, -(hw - c)], [-(hl - c), -hw], [hl - c, -hw], [hl, -(hw - c)], [hl, hw - c], [hl - c, hw], [-(hl - c), hw], [-hl, hw - c]]
		var poly := PackedVector2Array()
		for a in corners: poly.append(q + f * a[0] + w * a[1])
		_drape(poly, ROAD if paved else GRASS, steps[k][2], (.075 if paved else .05) + k * .01)


# ---------- snow banks ----------
# Ploughed snow along both edges of the streets and round the parking areas, dirty towards the street and white on top; what people shovel off
# their driveways, in low banks beside them and a heap on either side of the mouth; and the big piles where the plough turns: at the ends of
# streets and in the corners of parking areas. Built from the position, no random numbers.
# shortcut: all of it can be walked through; block() would stand there in summer too. Upgrade when walls can follow the season.
const BANK_STEP := 2.5
const BANK_TAPER := 2.0  # stations from an end to full height
var bank_at := {}  # Vector2i cell of 2 m -> [[point, run, metres along it]]: where a bank already lies, so that no other crosses it


func _snowbanks(D: Dictionary) -> void:
	var edge := RegEx.create_from_string("residential|tertiary|storgata|secondary|unclassified|living_street|service")
	var size := {secondary = 1.25, tertiary = 1.15, storgata = 1.1, residential = 1.0, unclassified = 1.0, living_street = .8, service = .7}
	var ends := {}  # node -> [how many street ends and bends meet there, the way out of the last, the way's index]
	for wi in D.r.size():
		var e: Array = D.r[wi]
		if not edge.search(e[0]): continue
		var p := pts(e[1])
		for k in p.size():
			var n: Array = ends.get(p[k], [0, Vector2.ZERO, wi])
			ends[p[k]] = [n[0] + (1 if k == 0 or k == p.size() - 1 else 2), p[1].direction_to(p[0]) if k == 0 else p[k - 1].direction_to(p[k]), wi]
	for q: Vector2 in ends:  # the piles first: the banks end at them
		var n: Array = ends[q]
		if n[0] != 1 or _is_bridge(D.r[n[2]]): continue
		var r := lerpf(1.6, 2.6, _hash(q.x, q.y, 51))
		_snow_heap(q + n[1] * (r + .3), r, r * .5, n[2])
	for poly: PackedVector2Array in park_polys:
		var out_k := 1.0 if Geometry2D.is_polygon_clockwise(poly) else -1.0
		for k in poly.size():
			var a := poly[k - 1].direction_to(poly[k])
			var b := poly[k].direction_to(poly[(k + 1) % poly.size()])
			if absf(a.angle_to(b)) < .6 or _hash(poly[k].x, poly[k].y, 52) > .5: continue
			var n := Vector2(-(a + b).y, (a + b).x).normalized() * out_k
			var r := lerpf(1.8, 3.0, _hash(poly[k].x, poly[k].y, 53))
			if not in_poly(poly[k] + n * .5, poly): _snow_heap(poly[k] + n * r * .8, r, r * .5, -1)
	for d in drive_list:
		var t: Vector2 = d[0].direction_to(d[1])
		var s := Vector2(-t.y, t.x)
		for sd in [-1.0, 1.0]:
			var f := _hash(d[0].x, d[0].y, 54 + int(sd))
			if f < .75: _snow_heap(d[0] + t * (1.3 + f) + s * sd * (2.3 + f), .7 + f * .9, .4 + f * .6, -2)  # one side often takes more than the other
	var run := 0
	for wi in D.r.size():
		var e: Array = D.r[wi]
		if _is_bridge(e) or not edge.search(e[0]): continue
		for sd in [-1.0, 1.0]:
			_bank_run(pts(e[1]), width(e) / 2 * sd, size.get(e[0], 1.0), wi, run)
			run += 1
	for poly: PackedVector2Array in park_polys:
		var closed := poly.duplicate()
		closed.append(poly[0])
		_bank_run(closed, .01 if Geometry2D.is_polygon_clockwise(poly) else -.01, .9, -1, run)
		run += 1
	for d in drive_list:
		for sd in [-1.0, 1.0]:
			if _hash(d[1].x, d[1].y, 57 + int(sd)) < .6: _bank_run(PackedVector2Array([d[0] + d[0].direction_to(d[1]) * 2.5, d[1]]), 1.6 * sd, .45, -2, run)
			run += 1


# no snow is piled here: on another street, a driveway, in a house, water or an underpass. wi: the way whose bank it is, -1 a parking area's, -2 a driveway's
func _no_bank(m: Vector2, wi: int, r := .0) -> bool:
	if near_building(m.x, m.y, .5 + r) or terrain.in_underpass(m) or _wet(m.x, m.y): return true
	if wi != -2 and _on_drive(m, .7 + r): return true
	for poly in corner_grid.get(Vector2i(floori(m.x / CELL), floori(m.y / CELL)), []): if in_poly(m, poly): return true
	return _in_other_road(m, wi)


func _bank_run(p: PackedVector2Array, off: float, size: float, wi: int, run: int) -> void:  # off: the edge's distance from the line, its sign the side
	var sd := signf(off)
	var st := []  # stations: [point on the edge, outward normal, metres along]
	var along := 0.0
	var closed := p.size() > 3 and p[0] == p[-1]
	for i in p.size() - 1:
		var l := p[i].distance_to(p[i + 1])
		if l < .3: continue
		var t := p[i].direction_to(p[i + 1])
		var before := p[i - 1].direction_to(p[i]) if i > 0 else p[-2].direction_to(p[i]) if closed else t
		var after := p[i + 1].direction_to(p[i + 2]) if i + 2 < p.size() else p[0].direction_to(p[1]) if closed else t
		var n := ceili(l / (BANK_STEP if _built_up(p[i].lerp(p[i + 1], .5)) else BANK_STEP * 2.0))  # coarser out of town
		for k in n + 1:
			if k == n and i + 2 < p.size(): continue  # the next stretch begins with it
			var u: Vector2 = (t + before).normalized() if k == 0 else (t + after).normalized() if k == n else t  # a bend is mitred, so the bank turns with it
			if u.dot(t) < .5: u = t
			st.append([p[i].lerp(p[i + 1], float(k) / n) + Vector2(-u.y, u.x) * off / u.dot(t), Vector2(-u.y, u.x) * sd, along + l * k / n])
		along += l
	var free := []
	for s in st:
		var m: Vector2 = s[0] + s[1] * .6 * size
		var ok := not _no_bank(m, wi)
		var g := Vector2i((m / 2.0).floor())
		for dx in [-1, 0, 1]: for dz in [-1, 0, 1]:
			for o in bank_at.get(g + Vector2i(dx, dz), []): if ok and o[0].distance_to(m) < 1.7 and (o[1] != run or absf(o[2] - s[2]) > 6.0): ok = false
		free.append(ok)
		if ok: bank_at.get_or_add(g, []).append([m, run, s[2]])
	var last := []
	for i in st.size():
		if not free[i]: last = []; continue
		var to_end := BANK_TAPER
		for k in int(BANK_TAPER) + 1:
			if i - k < 0 or i + k >= st.size() or not free[i - k] or not free[i + k]: to_end = minf(to_end, k - 1)
		var row := _bank_row(st[i], size, to_end / BANK_TAPER)
		if not last.is_empty():
			for k in 4:
				for v in [last[k], row[k], row[k + 1], last[k], row[k + 1], last[k + 1]]: _bank_vertex(v)
			if _hash(st[i][0].x, st[i][0].y, 60) < .3: _clod(st[i][0] + st[i][1] * (-.25 if _hash(st[i][0].x, st[i][0].y, 61) < .5 else 1.7 * size), lerpf(.1, .24, _hash(st[i][0].x, st[i][0].y, 62)) * sqrt(size))
		last = row


# one cross-section of a bank: long swells, a load dropped here and there, and each point pushed a little its own way; steep and dirty to the street
func _bank_row(s: Array, size: float, full: float) -> Array:
	var c: Vector2 = s[0]
	var dump := smoothstep(.62, .85, _vn(c.x / 9.0, c.y / 9.0, 63))
	var h := (.22 + .45 * _vn(c.x / 14.0, c.y / 14.0, 64) + .22 * (_hash(c.x, c.y, 65) - .3) + .45 * dump) * size * full
	var wide := (.55 + .3 * _vn(c.x / 11.0, c.y / 11.0, 66) + .25 * dump) * size * lerpf(.45, 1.0, full)
	var row := []
	for k in 5:
		var j := _hash(c.x, c.y, 67 + k) - .5
		var x: float = [-.1, .25, .65, 1.1, 1.6][k] * wide + j * .18 * size
		var y: float = [0.0, .62, 1.0, .5, 0.0][k] * h * (1.0 + j * .25)
		var q: Vector2 = c + s[1] * x
		row.append([Vector3(q.x, height(q.x, q.y) + y, q.y), Color(_snow_col([.05, .4, .95, .9, .75][k] + j * .3), y)])
	return row


static func _snow_col(white: float) -> Color: return Color("#8f8f92").lerp(Color("#eceef2"), clampf(white, 0.0, 1.0))


func _snow_heap(q: Vector2, r: float, h: float, wi: int) -> void:  # a lumpy pile; the banks keep out of it
	for a in 6: if _no_bank(q + Vector2.from_angle(a * TAU / 6) * r * .7, wi): return
	for x in range(floori((q.x - r) / 2), floori((q.x + r) / 2) + 1): for z in range(floori((q.y - r) / 2), floori((q.y + r) / 2) + 1):
		var m := Vector2(x + .5, z + .5) * 2.0
		for o in bank_at.get(Vector2i(x, z), []): if o[1] == -1 and o[0].distance_to(q) < r + 1.0: return  # another heap
		if m.distance_to(q) < maxf(r, 1.5): bank_at.get_or_add(Vector2i(x, z), []).append([q if m.distance_to(q) < 1.0 else m, -1, 0.0])
	var rings := []
	for g in 3:
		var ring := []
		for a in 9:
			var f := _hash(q.x + a % 9, q.y, 73 + g)
			var d: Vector2 = q + Vector2.from_angle((a + .5 * g) * TAU / 9) * r * [1.0, .68, .3][g] * lerpf(.8, 1.15, f)
			var y: float = h * [0.0, .55, .95][g] * lerpf(.75, 1.2, _hash(q.x, q.y + a, 76 + g))
			ring.append([Vector3(d.x, height(d.x, d.y) + y, d.y), Color(_snow_col([.35, .7, 1.0][g] + (f - .5) * .5), y)])
		rings.append(ring)
	var top := [Vector3(q.x, height(q.x, q.y) + h, q.y), Color(_snow_col(1.0), h)]
	for a in 9:
		var b := (a + 1) % 9
		for g in 2: for v in [rings[g][a], rings[g][b], rings[g + 1][a], rings[g][b], rings[g + 1][b], rings[g + 1][a]]: _bank_vertex(v)
		for v in [rings[2][a], rings[2][b], top]: _bank_vertex(v)
	for a in 3: _clod(q + Vector2.from_angle(_hash(q.x, q.y, 80 + a) * TAU) * r * 1.1, .08 + .06 * r * _hash(q.x, q.y, 83 + a))


func _clod(q: Vector2, r: float) -> void:  # a lump that rolled off
	if _no_bank(q, -2): return
	var y0 := height(q.x, q.y)
	var turn := Basis(Vector3.UP, _hash(q.x, q.y, 86) * TAU) * Basis.from_scale(Vector3(r * 1.3, r * .9, r))
	for v in MeshKit.octahedron():
		var w := turn * v
		var y := maxf(w.y + r * .4, 0.0)
		_bank_vertex([Vector3(q.x + w.x, y0 + y, q.y + w.z), Color(_snow_col(.65 + v.y * .3), y)])


func _bank_vertex(v: Array) -> void:
	if not geo.has(SNOWBANK): geo[SNOWBANK] = [PackedVector3Array(), PackedColorArray()]
	geo[SNOWBANK][0].append(v[0])
	geo[SNOWBANK][1].append(v[1])


# ---------- street furniture ----------
# Houses get a letter box at the road edge, wheelie bins at the gate and sometimes a bike by the wall; through streets get benches;
# one bus stop: OSM's where it has one (D.stops), else Storgatan's, placed by hand. Everything here draws from prng, so the main random stream is untouched
func _props(D: Dictionary, lamps: Array) -> void:
	var items := {}
	for k in ["mail", "bin", "bike", "bench", "shelter", "bus", "park", "flag", "tramp", "wood", "hut", "gset", "cab", "table"]: items[k] = []
	var colours := {mail = ["#1c1e20", "#2e4a3a", "#8a2a24", "#2a3a5c", "#6a7078"], bin = ["#2e4a3a", "#2e4a3a", "#3a3d40", "#2a3a5c"],
		bike = ["#2a3a5c", "#8a2a24", "#2e4a3a", "#1c1e20", "#c8b48a"]}
	var street := RegEx.create_from_string("residential|tertiary|living_street|service|storgata|secondary")
	var toward := func(d: Vector2) -> float: return atan2(d.x, d.y)  # yaw that turns +z to the direction d
	var ok := func(q: Vector2, d: float) -> bool: return not near_building(q.x, q.y, d) and not terrain.in_underpass(q) and not _wet(q.x, q.y) and not in_street(q, .25) and not _near_car(q, d) and not doors.any(func(dr: Array) -> bool: return seg_dist(q, dr[1], dr[1] + dr[2] * dr[3]) < dr[4] + .7)  # nothing in a doorway
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	var org := Vector2(oa[0], oa[1])
	var pk := Pick.key(String(D.get("area", {}).get("name", "")), "bins")
	var nearest := func(c: Vector2, rx: RegEx) -> Array:  # [segment, distance] of the nearest way of these classes within 40 m
		var best := []
		var bd := 40.0
		var g := Vector2i(floori(c.x / CELL), floori(c.y / CELL))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for sg in seg_grid.get(g + Vector2i(dx, dz), []):
					if not rx.search(sg[2]): continue
					var d := seg_dist(c, sg[0], sg[1])
					if d < bd:
						bd = d
						best = sg
		return [best, bd]
	for i in out.solids.size():
		if solid_kind[i] != "house": continue
		var poly: PackedVector2Array = out.solids[i]
		var c := _centre(poly)
		var nb: Array = nearest.call(c, street)
		var best: Array = nb[0]
		var bd: float = nb[1]
		if best.is_empty(): continue
		var cp := Geometry2D.get_closest_point_to_segment(c, best[0], best[1])
		var out_dir: Vector2 = (cp - c).normalized()  # from the house towards the road
		var edge: float = seg_w(best) / 2 + best[4] + .5  # outside the sidewalk, if there is one
		var tang: Vector2 = (best[1] - best[0]).normalized()
		var gate: Vector2 = cp - out_dir * edge
		if bd < edge + 3 or not ok.call(gate, .6): continue
		var back: float = toward.call(out_dir)  # facing the road
		here(c.x, c.y, 16)
		if prng.randf() < .7: items.mail.append([gate.x, gate.y, back, colours.mail[prng.randi() % colours.mail.size()]])
		if prng.randf() < .5:
			var bc: String = colours.bin[prng.randi() % colours.bin.size()]
			# Out at the gate on this part of the place's collection day, else beside the house's front corner (7.3). The day is a
			# Pick and the draws follow the gate test as before, so prng's sequence and everything placed after are unchanged.
			var day := Pick.at(pk, c + org, 400.0, 0) < .25
			var wide := 0.0
			var ahead := -INF
			for q in poly:
				wide = maxf(wide, absf((q - c).dot(tang)))
				ahead = maxf(ahead, (q - c).dot(out_dir))
			for k in 1 + prng.randi() % 2:
				var sg := 1.0 if prng.randf() < .5 else -1.0
				var at_gate: Vector2 = gate + tang * (1.1 + k * .7) * sg
				if not ok.call(at_gate, .6): continue
				var turn: float = back + (prng.randf() - .5) * .3
				var q := at_gate
				if not day:  # beside the front corner on either gable, else further back along it
					q = Vector2.INF
					for spot in [[sg, 1.2], [-sg, 1.2], [sg, 3.5], [-sg, 3.5]]:
						var cand: Vector2 = c + out_dir * (ahead - spot[1]) + tang * spot[0] * (wide + 1.1 + k * .7)
						if ok.call(cand, .6):
							q = cand
							break
				if q == Vector2.INF: continue
				items.bin.append([q.x, q.y, turn, bc])
				if day: bins_out.append(q)
		if prng.randf() < .12:
			var w := Vector2.ZERO
			var wd := INF
			for j in poly.size():
				var cw := Geometry2D.get_closest_point_to_segment(cp, poly[j], poly[(j + 1) % poly.size()])
				if cw.distance_to(cp) < wd:
					wd = cw.distance_to(cp)
					w = cw
			var q: Vector2 = w - (w - c).normalized() * -1.0
			if ok.call(q, .4) and wd > 6: items.bike.append([q.x, q.y, toward.call(Vector2(-out_dir.y, out_dir.x)), colours.bike[prng.randi() % colours.bike.size()]])
		var front := -INF  # how far the house reaches towards the road and away from it
		var rear := INF
		for q in poly:
			front = maxf(front, (q - c).dot(out_dir))
			rear = minf(rear, (q - c).dot(out_dir))
		var side1: float = [-4.5, 0.0, 4.5][prng.randi() % 3]
		var side2 := -side1 if side1 != 0.0 else 4.5
		var r := prng.randf()
		if r < .16 and bd > front + edge + 5:  # a flagpole in the front garden
			var q := c + out_dir * (front + 3.0) + tang * (3.5 if prng.randf() < .5 else -3.5)
			if ok.call(q, 1.0) and not near_road(q.x, q.y, 4.0): items.flag.append([q.x, q.y, prng.randf() * TAU, ""])
		var back_at := func(k: float, d: float) -> Vector2: return c + out_dir * (rear - d) + tang * k
		var r2 := prng.randf()
		var kind := "tramp" if r2 < .1 else ("hut" if r2 < .17 else ("gset" if r2 < .38 else ""))
		if kind != "":
			var q: Vector2 = back_at.call(side1, 3.5 if kind != "tramp" else 4.5)
			if ok.call(q, 2.0) and not near_road(q.x, q.y, 6.0):
				items[kind].append([q.x, q.y, prng.randf() * TAU if kind != "hut" else toward.call(out_dir), ["#e8e4d4", "#c8a02a", "#2a3a5c", "#8a2a24"][prng.randi() % 4]])
				if kind == "tramp": out.obstacles.append({x = q.x, z = q.y, r = 0.0, hl = 1.8, hw = 1.8})
				if kind == "hut": out.obstacles.append({x = q.x, z = q.y, r = toward.call(out_dir), hl = 1.0, hw = 1.0})
		if prng.randf() < .14:  # firewood against the back wall
			var q: Vector2 = back_at.call(side2, .8)
			if ok.call(q, .5) and not near_road(q.x, q.y, 4.0):
				items.wood.append([q.x, q.y, toward.call(-out_dir), ""])
				out.obstacles.append({x = q.x, z = q.y, r = toward.call(-out_dir), hl = .3, hw = .85})
	# Houses by a country road (unclassified, no street within 40 m) had no letter box. Neighbours there share a row of up
	# to five at the first one (handbook part 1, 2.10 and 7.1-7.2). Pick, after the loop: prng keeps its sequence.
	var country := RegEx.create_from_string("unclassified")
	var rows := []  # [first box, along the road, boxes]
	for i in out.solids.size():
		if solid_kind[i] != "house": continue
		var c := _centre(out.solids[i])
		if not nearest.call(c, street)[0].is_empty(): continue
		var nb: Array = nearest.call(c, country)
		var best: Array = nb[0]
		if best.is_empty() or Pick.at(pk, c + org, 1.0, 1) > .85: continue
		var cp := Geometry2D.get_closest_point_to_segment(c, best[0], best[1])
		var out_dir: Vector2 = (cp - c).normalized()
		var tang: Vector2 = (best[1] - best[0]).normalized()
		var edge: float = RW.unclassified / 2 + .6
		if float(nb[1]) < edge + 2: continue
		var q: Vector2 = cp - out_dir * edge
		var row: Array = []
		for r in rows:
			if r[2] < 5 and r[0].distance_to(q) < 60 and absf(r[1].dot(tang)) > .95 and (r[3] as Vector2).dot(out_dir) > .9:
				row = r
				break
		if not row.is_empty() and ok.call(row[0] + row[1] * (.45 * row[2]), .6):
			q = row[0] + row[1] * (.45 * row[2])
			row[2] += 1
		elif ok.call(q, .6): rows.append([q, tang, 1, out_dir])
		else: continue
		items.mail.append([q.x, q.y, toward.call(out_dir), colours.mail[int(Pick.at(pk, c + org, 1.0, 2) * colours.mail.size())]])
	mail_rows = rows.map(func(r: Array) -> int: return r[2])
	var lamp_near := func(q: Vector2, d: float) -> bool:
		for l in lamps: if Vector2(l.x - q.x, l.z - q.y).length() < d: return true
		return false
	var stop_done := false
	out.bus_network = D.get("bus_network", "")
	out.bus_lines = D.get("bus_lines", [])  # [number, toward, [x, z] of one end, toward, the other, its stops between, map edge at each end] (build_world.py), for traffic.gd
	var road_at := func(q: Vector2) -> Array:  # the nearest car road: distance, point, direction, width
		var near := [INF, Vector2.ZERO, Vector2.ZERO, 4.0]
		for w in drive_ways:
			var wp: PackedVector2Array = w[1]
			for i in wp.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(q, wp[i], wp[i + 1])
				if c.distance_to(q) < near[0] and wp[i] != wp[i + 1]: near = [c.distance_to(q), c, (wp[i + 1] - wp[i]).normalized(), w[2]]
		return near
	var all_stops: Array = D.get("stops", [])  # OSM's stop nodes and platforms, one group per stop: within 30 m, or 80 m with the same name (A and B across the road)
	var root := range(all_stops.size())
	var find := func(i: int, f: Callable) -> int: return i if root[i] == i else f.call(root[i], f)
	for i in all_stops.size():
		for j in i:
			var d := Vector2(all_stops[i][2], all_stops[i][3]).distance_to(Vector2(all_stops[j][2], all_stops[j][3]))
			if d < 30.0 or (d < 80.0 and all_stops[i][1] != "" and all_stops[i][1] == all_stops[j][1]): root[find.call(i, find)] = find.call(j, find)
	var by_root := {}
	for i in all_stops.size():
		var r: int = find.call(i, find)
		if not by_root.has(r): by_root[r] = []
		by_root[r].append(all_stops[i])
	var groups: Array = by_root.values()
	for g in groups:  # a sign at each platform (or by the stop on the road), a shelter where OSM says there is one; traffic.gd's stop on the road beside it
		var spots: Array = g.filter(func(o): return o[0] == "platform")
		if spots.is_empty(): spots = [g[0]]
		var name: String = g[0][1]  # the stop's own name, not a platform letter
		for o in g:
			if o[0] == "stop" and o[1] != "":
				name = o[1]
				break
		var placed := []  # [road point, from the road to the waiting side]
		for st in spots:
			var q := Vector2(st[2], st[3])
			var near: Array = road_at.call(q)
			if near[0] > 25.0: continue  # not by a car road we have
			var u: Vector2 = near[2]
			var n := Vector2(-u.y, u.x)
			if n.dot(q - near[1]) < 0: n = -n
			if near[0] < near[3] / 2 + 1.5: q = near[1] + n * (near[3] / 2 + 2.0)  # mapped on the road: at the kerb
			var clear := func(o: Vector2) -> Vector2:  # off a sidewalk, a junction corner or another street, outwards
				for k in 16: if in_street(o, .3): o += n * .5
				return o
			stop_done = true
			if st.size() < 5 or st[4] == 1:  # data from before 2026-12-19 has no shelter flag: a shelter, as then
				q = clear.call(q)
				items.shelter.append([q.x, q.y, toward.call(-n), "#8a9094"])
				out.obstacles.append({x = q.x, z = q.y, r = toward.call(-n), hl = .9, hw = 1.6})
				q += u * 4.0 - n * .6  # its sign beside it, nearer the road
			q = clear.call(q)
			items.bus.append([q.x, q.y, toward.call(n), "#1a4a8a"])
			placed.append([near[1], n])
		var sides := false  # platforms on both sides of the road: each serves its own direction
		for i in placed.size():
			for j in placed.size(): if placed[i][1].dot(placed[j][1]) < -.5: sides = true
		for p in (placed if sides else placed.slice(0, 1)):
			var n: Vector2 = p[1] if sides else Vector2.ZERO
			out.stops.append([p[0].x, p[0].y, name, n.x, n.y])  # [x, z, name, side (0, 0: either direction)]
	for e in D.r:
		if e[0] != "storgata" and e[0] != "tertiary": continue
		var p := pts(e[1])
		var off: float = _verge(e, .7)  # benches behind the sidewalk, facing the road
		here(p[0].x + p[-1].x, p[0].y + p[-1].y, 19)
		var carry := 40.0
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var l := a.distance_to(b)
			if l == 0: continue
			var n := Vector2(-(b.y - a.y), b.x - a.x) / l
			var s := carry
			while s < l:
				var q := a + (b - a) * s / l - n * off  # the side without lamps
				if _built_up(q) and ok.call(q, 1.0) and not lamp_near.call(q, 2.0):
					if e[0] == "storgata" and not stop_done and s > 15 and l > 60:
						stop_done = true
						items.shelter.append([q.x, q.y, toward.call(n), "#8a9094"])
						var o := a + (b - a) * (s + 6) / l - n * (off - .3)  # the stop sign beside the shelter
						items.bus.append([o.x, o.y, toward.call(-n), "#1a4a8a"])
						out.obstacles.append({x = q.x, z = q.y, r = toward.call(n), hl = .9, hw = 1.6})
						var rp := a + (b - a) * s / l  # the road beside it, for traffic.gd's buses
						out.stops.append([rp.x, rp.y, "Storgatan", 0.0, 0.0])
					else:
						items.bench.append([q.x, q.y, toward.call(n), "#8a6a44"])
						out.obstacles.append({x = q.x, z = q.y, r = toward.call(n), hl = .3, hw = .85})
				s += 70 + prng.randf() * 30
			carry = s - l
	for e in D.r:  # cable cabinets on the residential streets, one every 100 m or so
		if _is_bridge(e) or not (e[0] == "residential" or e[0] == "tertiary"): continue
		var p := pts(e[1])
		here(p[0].x + p[-1].x, p[0].y + p[-1].y, 17)
		var carry := 30.0 + prng.randf() * 60.0
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var l := a.distance_to(b)
			if l == 0: continue
			var n := Vector2(-(b.y - a.y), b.x - a.x) / l
			var s := carry
			while s < l:
				var side := 1.0 if prng.randf() < .5 else -1.0
				var q: Vector2 = a + (b - a) * s / l + n * side * _verge(e, .6)
				if _built_up(q) and ok.call(q, 1.2) and not lamp_near.call(q, 1.5):
					items.cab.append([q.x, q.y, toward.call(-n * side), ""])
					out.obstacles.append({x = q.x, z = q.y, r = toward.call(-n * side), hl = .3, hw = .6})
				s += 90 + prng.randf() * 40
			carry = s - l
	var rest := []  # a car park, or a yard of gravel drawn by hand, with no house near it is a rest place
	for e in D.areas:
		if e[0] == "parking" or e[0] == "gravel" and e.size() > 2:
			var poly := pts(e[1]).slice(0, -1)
			if _house_dist(_centre(poly), 60.0) >= 60.0: rest.append(poly)
	for poly: PackedVector2Array in park_polys + rest.filter(func(r: PackedVector2Array) -> bool: return not park_polys.has(r)):  # a P sign at the corner nearest a road
		var cn: Vector2 = poly[0]
		var cd := INF
		for q in poly:
			for sg in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []):
				if seg_dist(q, sg[0], sg[1]) < cd:
					cd = seg_dist(q, sg[0], sg[1])
					cn = q
		var ctr := _centre(poly)
		var sp := cn  # in from the corner until clear of the street: OSM often draws the corner on the road (Vrigstad, Jokkmokk: P signs in the carriageway)
		for _k in 16:
			if not in_street(sp, .3): break
			sp = sp.move_toward(ctr, .5)
		if in_street(sp, .3): continue
		items.park.append([sp.x, sp.y, toward.call((cn - ctr).normalized()), "#1a4a8a"])
	for poly: PackedVector2Array in rest:  # two tables and a bin on the grass by it, on the side away from the road
		var by := []
		for i in poly.size():
			for f in [.25, .75]:
				var q: Vector2 = (poly[i] as Vector2).lerp(poly[(i + 1) % poly.size()], f)
				q += _out(poly, i) * 2.5
				if ok.call(q, 1.5) and not near_road(q.x, q.y, 5.0): by.append([float(nearest.call(q, street)[1]), q, toward.call(_out(poly, i))])
		by.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for k in mini(by.size(), 3):
			var it: Array = by[k]
			if k == 2: items.bin.append([it[1].x, it[1].y, it[2], "#2e4a3a"]); break
			items.table.append([it[1].x, it[1].y, it[2]])
			out.obstacles.append({x = it[1].x, z = it[1].y, r = it[2], hl = .75, hw = .9})
	for e in D.r:  # and a bench where a footpath ends by the water, looking out over it
		if e[0] != "footway" or not _level(e): continue
		var p := pts(e[1])
		for k in [[p[0], p[1]], [p[-1], p[-2]]]:
			var w := terrain.near_water(k[0])
			if w.is_empty() or w[0] > 12.0 or _house_dist(k[0], 40.0) < 40.0: continue
			var u: Vector2 = (k[0] - k[1]).normalized()
			var q: Vector2 = k[0] + Vector2(-u.y, u.x) * 1.8
			if ok.call(q, 1.0):
				items.bench.append([q.x, q.y, toward.call(u), "#8a6a44"])
				out.obstacles.append({x = q.x, z = q.y, r = toward.call(u), hl = .25, hw = .8})
	var reach := {mail = .25, bin = .4, bike = .6, bus = .08, flag = .08, gset = 1.0, park = .08}  # the rest are in out.obstacles
	for k in reach:
		for it in items[k]: block(Vector2(it[0], it[1]), Vector2(it[0], it[1]), reach[k])
	var place := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]), Vector3(it[0], 0, it[1]))
	var steel := func(_it) -> Color: return Color("#8a9094")
	var dark := func(_it) -> Color: return Color("#1c1e20")
	var body := func(it) -> Color: return Color(it[3])
	var wood := func(_it) -> Color: return Color("#8a6a44")
	var blue := func(_it) -> Color: return Color("#1a4a8a")
	var white := func(_it) -> Color: return Color("#e8e8e0")
	var put := func(verts: PackedVector3Array, key: String, colour: Callable) -> void:
		var g := inst(verts, items[key], place, colour)
		if not g.is_empty(): g.far = 150.0
	_perch(items.mail, 1.2, .075, ["talgoxe", "blames", "domherre", "koltrast"])
	_perch(items.bin, 1.05, .04, ["skata", "koltrast"])
	_perch(items.cab, 1.58, .08, ["skata", "koltrast"])
	var M := StreetProps.mailbox()
	put.call(M.P, "mail", wood)
	put.call(M.B, "mail", body)
	put.call(M.S, "mail", dark)
	var Bn := StreetProps.bin()
	put.call(Bn.B, "bin", body)
	put.call(Bn.L, "bin", func(it) -> Color: return Color(it[3]).darkened(.18))
	put.call(Bn.W, "bin", dark)
	var K := StreetProps.bike()
	put.call(K.W, "bike", dark)
	put.call(K.F, "bike", body)
	put.call(K.K, "bike", dark)
	var Bh := StreetProps.bench()
	put.call(Bh.Wd, "bench", wood)
	put.call(Bh.Mt, "bench", steel)
	var Sh := StreetProps.shelter()
	put.call(Sh.Mt, "shelter", steel)
	put.call(Sh.G, "shelter", func(_it) -> Color: return Color("#6f7f86"))
	put.call(Sh.Wd, "shelter", wood)
	var Bs := StreetProps.bus_sign()
	put.call(Bs.Pole, "bus", steel)
	put.call(Bs.Blue, "bus", blue)
	put.call(Bs.White, "bus", white)
	var yellow := func(_it) -> Color: return Color("#fecc00")
	var F := StreetProps.flagpole()
	put.call(F.Pole, "flag", func(_it) -> Color: return Color("#d8d8d0"))
	put.call(F.Blue, "flag", func(_it) -> Color: return Color("#006aa7"))
	put.call(F.Yellow, "flag", yellow)
	var T := StreetProps.trampoline()
	put.call(T.Net, "tramp", dark)
	put.call(T.Pad, "tramp", func(_it) -> Color: return Color("#2a4a2e"))
	put.call(T.Leg, "tramp", steel)
	var Wp := StreetProps.woodpile()
	put.call(Wp.Logs, "wood", func(_it) -> Color: return Color("#a07a50"))
	put.call(Wp.Post, "wood", wood)
	var Hu := StreetProps.playhouse()
	put.call(Hu.Wall, "hut", func(_it) -> Color: return Color("#8a2a24"))
	put.call(Hu.Roof, "hut", func(_it) -> Color: return Color("#3a2e2a"))
	put.call(Hu.Trim, "hut", white)
	var Tb := StreetProps.picnic_table()
	put.call(Tb, "table", wood)
	var Gs := StreetProps.garden_set()
	put.call(Gs.Wd, "gset", wood)
	put.call(Gs.Mt, "gset", steel)
	put.call(Gs.Cloth, "gset", body)
	out.meshes.append_array(street_wear.build(items, height, _hash, SOLID, D.get("area", {}).get("name", "")))
	var Cb := StreetProps.cabinet()
	put.call(Cb.Base, "cab", func(_it) -> Color: return Color("#6a6a66"))
	put.call(Cb.Body, "cab", func(_it) -> Color: return Color("#7e8a7c"))
	put.call(Cb.Cap, "cab", func(_it) -> Color: return Color("#5a625a"))
	put.call(Cb.Seam, "cab", dark)
	put.call(Cb.Warning, "cab", func(_it) -> Color: return Color("#ceb45b"))
	var Ps := StreetProps.parking_sign()
	put.call(Ps.Pole, "park", steel)
	put.call(Ps.Blue, "park", blue)
	put.call(Ps.White, "park", white)
	print("props: ", items.keys().map(func(k): return "%s %d" % [k, items[k].size()]))


# ---------- trees, bushes, weeds ----------
func _merge(parts: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for p in parts: o.append_array(MeshKit.xf(p[0], p[1]))
	return o


# What a corner of a tree is, in its colour's alpha (world.gdshader reads it): CLUMP a leafy crown's clump, its rgb the clump's middle (CLUMP_BOX), so it
# can shrink to nothing as the leaves fall; the others wood with its colour in rgb: twigs and boughs without a pattern, or a trunk with that kind of bark
enum { CLUMP = 24, WOOD_PLAIN = 8, BARK_BIRCH, BARK_FURROWED, BARK_PINE, BARK_SPRUCE, BARK_SMOOTH }
const TREE_NEAR := 130.0  # m: drawn in full to here, then the coarse one
const CLUMP_BOX := Vector3(14, 20, 14)  # m, round the tree's foot


# A tree of size 1 in metres, trunk, boughs and crown in one mesh: the crown in group.verts (others read it as the crown), the wood in stem, and coarse ones for
# far off in lod and stem_lod. t: h height, r trunk radius at the foot, from the crown's lowest boughs, crown its radius, wide where up the crown it is widest (0..1),
# n clumps of k m, flat their height against their width, rise how steeply the boughs climb, fork where the trunk ends (share of h), twigs a clump, droop how they hang
func _tree(list: Array, seed_: int, t: Dictionary, cls: int) -> Array:  # its group ({}: none of them here), and the far-off mesh as [crown, colours, wood, colours]
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var bark := Color(Color(t.bark), t.kind / 32.0)
	var wood := Color(Color(t.wood), WOOD_PLAIN / 32.0)
	var h: float = t.h
	var bend: Vector3 = Vector3(r.randf() - .5, 0, r.randf() - .5) * .05 * h * t.get("crooked", 1.0)
	var top: float = t.fork * h
	var axis := func(y: float) -> Vector3: return Vector3(0, y, 0) + bend * sin(clampf(y / top, 0, 1) * 3.6)
	var girth := func(y: float) -> float: return lerpf(t.r, t.r * t.get("thin", .3), clampf(y / top, 0, 1)) + t.r * .45 * maxf(0.0, 1.0 - y / (.07 * h))  # swells at the root
	var full := [PackedVector3Array(), PackedColorArray(), PackedVector3Array(), PackedColorArray()]  # crown, its colours, wood, its colours
	var far := [PackedVector3Array(), PackedColorArray(), PackedVector3Array(), PackedColorArray()]
	var put := func(to: Array, k: int, tris: PackedVector3Array, c: Color) -> void:
		to[k].append_array(tris)
		var cs := PackedColorArray()
		cs.resize(tris.size())
		cs.fill(c)
		to[k + 1].append_array(cs)
	var ys := [0.0, .05 * h, .3 * top, .65 * top, top]
	for i in 4: put.call(full, 2, _tube(axis.call(ys[i]), axis.call(ys[i + 1]), girth.call(ys[i]), girth.call(ys[i + 1]), 8), bark)
	for y in [[0.0, .5 * top], [.5 * top, top]]: put.call(far, 2, _tube(axis.call(y[0]), axis.call(y[1]), girth.call(y[0] + .03 * h), girth.call(y[1]), 3), bark)
	for i in int(t.n):
		var a := i * 2.4 + r.randf() * .7
		var u: float = (i + r.randf()) / t.n
		var w: float = t.wide
		var rad: float = t.crown * sqrt(maxf(0.0, 1.0 - pow((u - w) / (w + .12 if u < w else 1.12 - w), 2.0))) * (.45 + .55 * r.randf())
		var size: float = t.k * (.75 + .5 * r.randf()) * (1.0 - .3 * u)
		rad = maxf(0.0, rad - size * .6)
		var y: float = lerpf(t.from, h - size * t.flat, u)
		var c: Vector3 = axis.call(minf(y, top)) * Vector3(1, 0, 1) + Vector3(cos(a) * rad, y, sin(a) * rad)
		var ball := Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf() * 6, r.randf()) * (.3 if t.flat < .6 else 1.0)).scaled(Vector3(size, size * t.flat, size)), c)
		var mark := Color(c.x / CLUMP_BOX.x + .5, c.y / CLUMP_BOX.y, c.z / CLUMP_BOX.z + .5, CLUMP / 32.0) if cls == LEAF else Color.WHITE
		var lump := MeshKit.icosphere(true).duplicate()  # its own: the kit shares one
		var dents := {}  # the same for every triangle that meets in a corner
		for j in lump.size():
			if not dents.has(lump[j]): dents[lump[j]] = .78 + .4 * r.randf()
			lump[j] *= dents[lump[j]]
		put.call(full, 0, MeshKit.xf(lump, ball), mark)
		for j in int(t.get("sprigs", 18)):  # loose sprays of leaves lying on the clump and out past it: they break its outline
			var d := Vector3(r.randf() * 2 - 1, r.randf() * 2 - .8, r.randf() * 2 - 1).normalized()
			var u1 := d.cross(Vector3(r.randf() - .5, r.randf() - .5, r.randf() - .5)).normalized()
			var u2 := d.cross(u1)
			var l := (.17 + .17 * r.randf()) / size
			put.call(full, 0, MeshKit.xf(PackedVector3Array([d * .8 - u1 * l, d * .84 + u1 * l, d * (.95 + .25 * r.randf()) + u2 * l * 1.5]), ball), mark)
		if i % 3 < 2: put.call(far, 0, MeshKit.xf(MeshKit.octahedron(), ball.scaled_local(Vector3.ONE * 1.22)), mark)  # two of three, larger: the same mass for less
		var y0 := clampf(y - rad * t.rise - .2, t.from * .7, top)  # the bough: up and out of the trunk, then flatter to the clump
		var s: Vector3 = axis.call(y0)
		var thick: float = maxf(girth.call(y0) * .45, .025)
		var mid := s.lerp(c, .5) + Vector3(0, (c.y - s.y) * .12 + rad * .05, 0)
		put.call(full, 2, _tube(s, mid, thick, thick * .7, 4), wood)
		put.call(full, 2, _tube(mid, c, thick * .7, thick * .3, 3), wood)
		var across := Vector3(-sin(a), 0, cos(a)) * thick
		put.call(far, 2, PackedVector3Array([s - across, s + across, c]), wood)
		for j in int(t.get("twigs", 0)):  # one long triangle each: within the clump in summer, the tree's outline when it is bare
			var d := Vector3(r.randf() * 2 - 1, r.randf() * 1.6 - .5, r.randf() * 2 - 1).normalized()
			d = (d + Vector3(cos(a), .3, sin(a)) * .5).normalized()
			var tip := c + d * size * Vector3(1.05, t.flat, 1.05) - Vector3(0, t.get("droop", 0.0) * size, 0)
			var from := s.lerp(c, .45 + .55 * r.randf())
			var side := (tip - from).cross(Vector3(r.randf() - .5, r.randf() - .5, r.randf() - .5)).normalized()
			put.call(full, 2, PackedVector3Array([from - side * .018, from + side * .018, tip]), wood)
			if j % 4 == 0 and i % 3 < 2: put.call(far, 2, PackedVector3Array([from - side * .06, from + side * .06, tip]), wood)
	var crown := inst(full[0], list, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, rnd() * 6).scaled(Vector3.ONE * it[2]), Vector3(it[0], 0, it[1])),
		func(_it) -> Color:
			var c := vary(t.leaf, .12)
			c.a = t.get("autumn", .98)
			return c, cls)
	if crown.is_empty(): return [crown, far]
	crown.lod = far[0]
	crown.lod_near = TREE_NEAR
	crown.stem = full[2]
	crown.stem_lod = far[2]
	crown.vertex_colors = full[1] + full[3]
	crown.lod_colors = far[1] + far[3]
	return [crown, far]


static func _tube(a: Vector3, b: Vector3, ra: float, rb: float, n: int) -> PackedVector3Array:  # an open, tapering tube; a standing one's rings lie level, so the next fits on
	var o := PackedVector3Array()
	var d := (b - a).normalized()
	var x := Vector3.RIGHT if absf(d.y) > .8 else d.cross(Vector3.UP).normalized()
	var z := Vector3.BACK if absf(d.y) > .8 else x.cross(d)
	for i in n:
		var u := x * cos(TAU * i / n) + z * sin(TAU * i / n)
		var v := x * cos(TAU * (i + 1) / n) + z * sin(TAU * (i + 1) / n)
		o.append_array([a + u * ra, b + u * rb, b + v * rb, a + u * ra, b + v * rb, a + v * ra])
	return o


func _m4(x: float, y: float, z: float, sx: float, sy: float, sz: float, r := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(r, r * 2, r * .5), EULER_ORDER_ZYX) * Basis.from_scale(Vector3(sx, sy, sz)), Vector3(x, y, z))  # T*R*S like three's compose; Godot ZYX = three XYZ (Rx*Ry*Rz)


# a tree shrinks until its crown keeps out of the houses (10 % may reach in) and its trunk stands outside the inner half of
# every crown near it; too small for that and it is not planted. Crown radius per unit of size: CROWN_R (measured from the meshes)
enum { SPRUCE, LEAFY, BIRCH, PINE, OAK, MAPLE, ASPEN, ROWAN }  # LEAFY: lind, the town's and the avenue's tree
const CROWN_R := [2.6, 3.7, 2.5, 2.5, 5.0, 3.6, 2.7, 2.5]  # per kind, measured from the meshes (tests/test_trees.gd)
const TRUNK_R := [.7, .2, .15, .2, .32, .2, .16, .12]  # what one walks into; the spruce's is its low branches
const MIN_TREE := .55
var trees := []  # per kind: [x, z, size] of each tree
var trees_at := {}  # lookup cell -> [kind, tree] once they are all planted, for the lights in one per garden (yule_town.gd)
var tree_grid := {}  # 8 m cell -> [position, crown radius] of the trees planted so far
# birch and pine are picked by place (_hash), not by the random stream: the draws, and so everything placed after the
# trees, stay as they were before there were birches and pines. Shares per NMD forest class: the leafy part of a stand
# is mostly birch except in ädellövskog (116/126); the conifer part of tallskog is pine, of granskog spruce
const BIRCH_OF := {116: .1, 126: .1}
const PINE_OF := {111: .9, 121: .9, 112: .05, 122: .05, 113: .5, 123: .5, 114: .4, 124: .4}
const TOWN_CONIFER := .08  # garden and yard trees: mostly birch and leafy, now and then a lone spruce or pine (until 2026-12-19 a quarter to a third)


# Pine and spruce seldom grow mixed tree by tree: a stand is one or the other. Pine holds the dry, poor ground (knolls, ridges, eskers),
# spruce the moister hollows and lower slopes. So by stand, not by tree: patches of ~150 m (value noise), drawn towards pine on ground
# higher than its surroundings 40 m off, with a little noise per tree so a stand's edge is not a line. share: the class's pine part of the
# area. The noise (sd .176 about .5) is spread even by a logistic (scale .55 sd): measured, a share of .05 / .3 / .5 / .9 gives .05 / .34 / .50 / .87
func _pine_stand(x: float, z: float, share: float) -> bool:
	var rise := terrain.h0(x, z) - (terrain.h0(x + 40, z) + terrain.h0(x - 40, z) + terrain.h0(x, z + 40) + terrain.h0(x, z - 40)) / 4
	var v := _vn(x / 140, z / 140, 41) * .8 + _vn(x / 60, z / 60, 42) * .2 - .1 * clampf(rise / 3, -1, 1) + (_hash(x, z, 8) - .5) * .04
	return 1.0 / (1.0 + exp(-(v - .5) / .097)) < share


func _kind(conifer: bool, x: float, z: float, forest := 0) -> int:
	if conifer: return PINE if _pine_stand(x, z, float(PINE_OF.get(forest, .3))) else SPRUCE
	if _hash(x, z, 7) < float(BIRCH_OF.get(forest, .6)): return BIRCH
	var mix: Array = BROADLEAF.fine if forest in [116, 126] else BROADLEAF.wood if forest else BROADLEAF.town
	var h := _hash(x, z, 9)
	for m in mix:
		h -= m[1]
		if h < 0.0: return m[0] if lat < float(NORTH_OF.get(m[0], 90.0)) else ASPEN if forest else ROWAN
	return LEAFY


# what a broadleaf that is no birch is, and its share: in ädellövskog, in other forest, and among the houses. Set by eye, not from an inventory. Oak grows wild
# up to about Dalälven and maple to Ångermanland; aspen and rowan all the way up, and take the others' places there
const BROADLEAF := {fine = [[OAK, .6], [MAPLE, .15], [LEAFY, .25]], wood = [[ASPEN, .5], [ROWAN, .25], [OAK, .15], [LEAFY, .1]], town = [[MAPLE, .25], [ROWAN, .25], [OAK, .15], [LEAFY, .35]]}
const NORTH_OF := {OAK: 60.6, MAPLE: 63.0, LEAFY: 63.0}
var lat := 57.0


const FELL := 1.0  # metres between a tree and the edit that takes it away
var felled := []  # Vector2, by hand (edits.gd)
var within := Rect2()  # what a sketch is of


func lawns() -> Array: return gardens.map(func(G: Dictionary) -> PackedVector2Array: return pts(G.shape))  # the mapped parks


func _plant_by_hand(e: Dictionary) -> void:  # as one asked, if there is ground to stand on; its crown still keeps out of the houses
	var q := Vector2(e.at[0], e.at[1])
	var kind: int = Edits.TREES[e.kind][1]
	var size := minf(e.size, _house_dist(q, CROWN_R[kind] * e.size) / .9 / CROWN_R[kind])
	if size < .3 or in_street(q, .2, false, false) or _wet(q.x, q.y) or _near_car(q, .4): return
	trees[kind].append([q.x, q.y, size])
	tree_grid.get_or_add(Vector2i((q / 8).floor()), []).append([q, CROWN_R[kind] * size])


func _plant(trees: Array, x: float, z: float, size: float, kind: int) -> void:
	var q := Vector2(x, z)
	if lawns().any(func(l: PackedVector2Array) -> bool: return in_poly(q, l)): return  # its trees are all mapped
	if kind == SPRUCE and _in_sight(q): return  # low branches hide the traffic
	for e in fence_grid.get(Vector2i(floori(x / CELL), floori(z / CELL)), []): if seg_dist(q, e[0], e[1]) < .5 + (.7 * size if kind == SPRUCE else .25): return  # nor through a hedge or fence
	if _near_car(q, 1.0 if kind == SPRUCE else .4): return  # a trunk (or a spruce's low branches) through a parked car
	var ru: float = CROWN_R[kind]
	size = minf(size, _house_dist(q, ru * size) / .9 / ru)
	var g := Vector2i(floori(x / 8), floori(z / 8))
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for t in tree_grid.get(g + Vector2i(dx, dz), []): size = minf(size, (2.0 * q.distance_to(t[0]) - t[1]) / ru)
	if size < MIN_TREE: return
	if kind == SPRUCE and _on_way(q, q, .7 * size): return  # its low branches over a path would be walked through (_clear_ways takes the wall off)
	if _door_front(q, .7 * size) or terrain.ditch(q) > .1: size = 0.0  # not before a door (#70) nor in a ditch: kept at size 0, undrawn and no wall, so its turn and colour are still drawn and the random stream is as before
	if felled.any(func(f: Vector2) -> bool: return f.distance_to(q) < FELL): trees[kind].append([x, z, 0.0])  # its room is kept, or the next in line would grow there instead
	else: trees[kind].append([x, z, size])
	if not tree_grid.has(g): tree_grid[g] = []
	tree_grid[g].append([q, ru * size])


# stone walls (gärdesgårdar) where an arable field meets forest or pasture, outside the village: marching squares on NMD's
# arable class (3) over the 10 m grid, the corners wobbled by place so the walls meander, gaps in runs. A wall is a row of
# field stones with a few on top, built by _hash alone: nothing the random stream placed moves
var stone_wall_m := 0.0


func _stone_walls() -> void:
	if cover.is_empty(): return
	var st: float = cover.step
	var cls := func(i: int, j: int) -> int: return cover.c[j * cover.n + i]
	var corner := func(i: int, j: int) -> Vector2:
		var q := Vector2(cover.x0 + i * st, cover.x0 + j * st)
		return q + Vector2(_hash(q.x, q.y, 13) - .5, _hash(q.x, q.y, 14) - .5) * st * .5
	var stones := []
	for j in cover.n - 1:
		for i in cover.n - 1:
			var ks := [cls.call(i, j), cls.call(i + 1, j), cls.call(i + 1, j + 1), cls.call(i, j + 1)]
			var field := 0
			var edge := false  # forest, clear-cut or pasture beside the field
			var bad := false  # houses, roads, water, wetland
			for b in 4:
				var k: int = ks[b]
				if k == 3: field |= 1 << b
				elif (k >= 111 and k <= 118) or (k >= 4200 and k < 4300): edge = true
				else: bad = true
			if field == 0 or field == 15 or not edge or bad: continue
			# corners 0 (i,j) 1 (i+1,j) 2 (i+1,j+1) 3 (i,j+1); edge midpoints between them, wobbled like the corners
			var mids := [corner.call(i, j).lerp(corner.call(i + 1, j), .5), corner.call(i + 1, j).lerp(corner.call(i + 1, j + 1), .5),
				corner.call(i + 1, j + 1).lerp(corner.call(i, j + 1), .5), corner.call(i, j + 1).lerp(corner.call(i, j), .5)]
			var segs := []
			for e in 4:  # every square edge with a field corner at one end only is crossed; pair the crossings in order
				if ((field >> e) & 1) != ((field >> ((e + 1) % 4)) & 1): segs.append(mids[e])
			for n in range(0, segs.size() - 1, 2): _stone_row(segs[n], segs[n + 1], stones)
	inst(MeshKit.icosphere(true), stones, func(it: Array, _i: int) -> Transform3D:
		var s: float = it[2]
		var b := Basis(Vector3.UP, it[3]) * Basis(Vector3.RIGHT, (_hash(it[0], it[1], 17) - .5) * .4)
		return Transform3D(b * Basis.from_scale(Vector3(s * 1.4, s * .8, s)), Vector3(it[0], it[4], it[1])),
		func(it: Array) -> Color: return _offset_l(Color(["#77786f", "#6a6c64", "#80807a", "#5f6656"][int(_hash(it[0], it[1], 18) * 4)]), (_hash(it[0], it[1], 19) - .5) * .1)).far = 320.0


# ---------- fields (Experiment, 2026-12-20): the arable land split into parcels, each with a crop (Crops); hashes only, no random draws ----------
const PARCEL := 150.0  # metres between parcel seeds: the highland's fields are a few hectares
const MAX_PARCELS := 128  # world.gdshader FP
const CH_SPOT := 0  # Pick channels of the fields: 0-7 a seed's x on each try, 8-15 its z
const CH_CROP := 16
const CH_ROWS := 17
const CH_WRAP := 18  # and 19
const HEADLAND := .62  # the field mask where the crop starts; between .5 and this a strip of grass (world.gdshader the same)
const STRIP := 1.8  # half the width of the grass between two parcels (world.gdshader the same)
const LEVEL := .04  # a field sloping less than this on average has its ditches
var seeds := PackedVector4Array()  # the parcels (field_seeds)
var borders := []  # [parcel, parcel, a, b, the direction from the first to the second]
const CROP_TOP := 3.0  # a crop edge is built this tall; the shader lowers its top to the crop's height


func field_mask(x: float, z: float) -> float:  # 0..1, bilinear over the land cover's arable points, as the shader samples field_map
	if cover.is_empty(): return 0.0
	var fx: float = (x - cover.x0) / cover.step
	var fz: float = (z - cover.x0) / cover.step
	var i := floori(fx)
	var j := floori(fz)
	var s := 0.0
	for b in 4:
		var ii := i + (b & 1)
		var jj := j + (b >> 1)
		if ii < 0 or jj < 0 or ii >= cover.n or jj >= cover.n or cover.c[jj * cover.n + ii] != 3: continue
		s += (fx - i if b & 1 else 1.0 - (fx - i)) * (fz - j if b >> 1 else 1.0 - (fz - j))
	return s


func parcel_at(q: Vector2) -> int:  # the nearest seed's index in out.fields.seeds, -1 without fields
	var best := -1
	var bd := INF
	var seeds: PackedVector4Array = out.get("fields", {}).get("seeds", PackedVector4Array())
	for i in seeds.size():
		var d := q.distance_squared_to(Vector2(seeds[i].x, seeds[i].y))
		if d < bd:
			bd = d
			best = i
	return best


func crop_at(q: Vector2) -> int:  # what grows here (Crops.NAMES), -1 off the fields and on their grass headland
	if field_mask(q.x, q.y) < HEADLAND or on_strip(q): return -1
	var i := parcel_at(q)
	return -1 if i < 0 else int(out.fields.seeds[i].z)


func field_seeds(pk: int, o: Vector2, lat: float) -> PackedVector4Array:  # the parcels' seeds [x, z, crop, row angle], tile-local
	# One try per PARCEL square of the world (Pick, #49): a square's seed, crop and rows depend on that square alone, so a field
	# added or taken away elsewhere moves nothing, and both tiles at a seam pick the same.
	var lo: float = cover.x0
	var hi: float = cover.x0 + (cover.n - 1) * cover.step
	var seeds := PackedVector4Array()
	for gj in range(Pick.cell(lo + o.y, PARCEL), Pick.cell(hi + o.y, PARCEL) + 1):
		for gi in range(Pick.cell(lo + o.x, PARCEL), Pick.cell(hi + o.x, PARCEL) + 1):
			for t in 8:  # a few tries for a point well inside a field in this square
				var q := Vector2((gi + .1 + .8 * Pick.unit(pk, gi, gj, CH_SPOT + t)) * PARCEL, (gj + .1 + .8 * Pick.unit(pk, gi, gj, CH_SPOT + 8 + t)) * PARCEL) - o
				if field_mask(q.x, q.y) > .9:
					seeds.append(Vector4(q.x, q.y, Crops.pick(Pick.unit(pk, gi, gj, CH_CROP), lat), Pick.unit(pk, gi, gj, CH_ROWS) * PI))
					break
	if seeds.size() > MAX_PARCELS:  # shortcut: the shader holds MAX_PARCELS; a tile with more keeps those nearest its middle (none does yet)
		var a := Array(seeds)
		a.sort_custom(func(x: Vector4, y: Vector4) -> bool: return x.x * x.x + x.y * x.y < y.x * y.x + y.y * y.y)
		seeds = PackedVector4Array(a.slice(0, MAX_PARCELS))
	return seeds


# The parcels and where two of them meet inside a field; on level ground, which drains badly, a ditch runs along the strip between them. Before the
# ground is shaped
func _parcels(D: Dictionary) -> void:
	if cover.is_empty(): return
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	seeds = field_seeds(Pick.key(String(D.get("area", {}).get("name", "")), "fields"), Vector2(oa[0], oa[1]), float(D.get("area", {}).get("lat", Atmosphere.lat)))
	var lo: float = cover.x0
	var hi: float = cover.x0 + (cover.n - 1) * cover.step
	for i in seeds.size():
		var si := Vector2(seeds[i].x, seeds[i].y)
		for j in range(i + 1, seeds.size()):
			var sj := Vector2(seeds[j].x, seeds[j].y)
			var mid := (si + sj) / 2
			var d := (sj - si).orthogonal().normalized()
			var t0 := -4000.0
			var t1 := 4000.0
			for k in seeds.size():  # the bisector, clipped to where i and j are the nearest seeds
				if k == i or k == j: continue
				var e := Vector2(seeds[k].x, seeds[k].y) - si
				var off := (mid - (si + e / 2)).dot(e)
				var rate := d.dot(e)
				if absf(rate) < 1e-6:
					if off > 0: t1 = t0 - 1
				elif rate > 0: t1 = minf(t1, -off / rate)
				else: t0 = maxf(t0, -off / rate)
				if t0 >= t1: break
			if t0 >= t1: continue
			for ax in 2:  # and to the tile
				if absf(d[ax]) < 1e-6: continue
				var ta := (lo - mid[ax]) / d[ax]
				var tb := (hi - mid[ax]) / d[ax]
				t0 = maxf(t0, minf(ta, tb))
				t1 = minf(t1, maxf(ta, tb))
			var run := -1.0
			var on := false
			var t := t0
			while t <= t1 + 2.0:  # the runs of it inside the fields
				var q := mid + d * minf(t, t1)
				var inside := t <= t1 and field_mask(q.x, q.y) > HEADLAND
				if inside and not on: run = t
				if not inside and on:
					borders.append([i, j, mid + d * run, mid + d * minf(t, t1), si.direction_to(sj)])
					_field_ditch(borders[-1][2], borders[-1][3])
				on = inside
				t += 2.0


func _field_ditch(a: Vector2, b: Vector2) -> void:
	var l := a.distance_to(b)
	if l < 30.0: return
	var u := a.direction_to(b)
	var steep := 0.0
	var n := ceili(l / 10.0)
	for i in n:
		var q := a.lerp(b, (i + .5) / n)
		steep += Vector2(terrain.h0(q.x + 8, q.y) - terrain.h0(q.x - 8, q.y), terrain.h0(q.x, q.y + 8) - terrain.h0(q.x, q.y - 8)).length() / 16.0 / n
	if steep > LEVEL: return
	var ends := []
	for e in [[a, -u], [b, u]]:  # out over the grass at the field's edge, to the road's ditch where there is one
		var q: Vector2 = e[0]
		for k in 8:
			var to: Vector2 = q + e[1]
			var fm := field_mask(to.x, to.y)
			if fm < .15 or (fm > HEADLAND and not on_strip(to)): break  # the forest; a third parcel's crop
			q = to
		ends.append(q)
	var way := _hash(a.x, a.y, 41) < .5  # over it with the tractor: a filled gap with a pipe in it, a machine's turn from one end of the field
	terrain.field_lines.append([ends[0], ends[1], a + u * 14.0 if way else b - u * 14.0])


func on_strip(q: Vector2) -> bool:  # on the grass between two parcels (world.gdshader field() the same)
	var a := INF
	var b := INF
	var sa := Vector2.ZERO
	var sb := Vector2.ZERO
	for s in seeds:
		var p := Vector2(s.x, s.y)
		var d := q.distance_squared_to(p)
		if d < a:
			b = a
			sb = sa
			a = d
			sa = p
		elif d < b:
			b = d
			sb = p
	return b < INF and b - a < 2.0 * STRIP * sa.distance_to(sb)


func _fields(D: Dictionary) -> void:
	if cover.is_empty(): return
	var st: float = cover.step
	var lo: float = cover.x0
	var hi: float = cover.x0 + (cover.n - 1) * st
	var img := Image.create(cover.n, cover.n, false, Image.FORMAT_L8)
	var any := false
	for j in cover.n:
		for i in cover.n:
			if cover.c[j * cover.n + i] == 3:
				img.set_pixel(i, j, Color.WHITE)
				any = true
	if not any: return
	if seeds.is_empty(): return
	var pk := Pick.key(String(D.get("area", {}).get("name", "")), "fields")
	var oa: Array = D.get("area", {}).get("origin", [0, 0])
	var o := Vector2(oa[0], oa[1])
	out.fields = {img = img, rect = Vector4(lo - st / 2, lo - st / 2, 1.0 / (cover.n * st), 1.0 / (cover.n * st)), seeds = seeds}
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var edge := func(a: Vector2, b: Vector2, k: int, inn: Vector2) -> void:  # a crop's side from a to b, in pieces that follow the ground; inn: into the crop
		var n := maxi(1, ceili(a.distance_to(b) / 1.5))  # short pieces: the shader gives each top corner its own height, a ragged edge
		for s in n:
			var p := a.lerp(b, float(s) / n)
			var q := a.lerp(b, float(s + 1) / n)
			if on_strip((p + q) / 2 + inn): continue
			var pb := Vector3(p.x, height(p.x, p.y) - .1, p.y)
			var qb := Vector3(q.x, height(q.x, q.y) - .1, q.y)
			var lo_c := Color((k + .5) / 16.0, 0, 0, 0)
			var hi_c := Color((k + .5) / 16.0, 0, 0, 1)
			v.append_array([pb, qb, qb + Vector3.UP * CROP_TOP, pb, qb + Vector3.UP * CROP_TOP, pb + Vector3.UP * CROP_TOP])
			c.append_array([lo_c, lo_c, hi_c, lo_c, hi_c, hi_c])
	var rims := {}  # parcel -> its stretches of the field's outer edge [a, b, inward normal], for the bales
	var cls := func(i: int, j: int) -> bool: return cover.c[j * cover.n + i] == 3
	for j in cover.n - 1:  # the outer edge: where the mask crosses .5 (the midpoint of a square's side with a field point at one end), set in to HEADLAND
		for i in cover.n - 1:
			var f := 0
			for b in 4: if cls.call(i + int(b == 1 or b == 2), j + int(b >= 2)): f |= 1 << b
			if f == 0 or f == 15: continue
			var corners := [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var cut := []
			for e in 4: if ((f >> e) & 1) != ((f >> ((e + 1) % 4)) & 1): cut.append(Vector2.ONE * lo + (corners[e] + corners[(e + 1) % 4]) / 2 * st)
			for m in range(0, cut.size() - 1, 2):
				var a: Vector2 = cut[m]
				var b: Vector2 = cut[m + 1]
				var mid := (a + b) / 2
				var nrm := (b - a).orthogonal().normalized()
				if field_mask(mid.x + nrm.x, mid.y + nrm.y) < field_mask(mid.x - nrm.x, mid.y - nrm.y): nrm = -nrm
				a += nrm * 1.2
				b += nrm * 1.2
				var pi := parcel_at((a + b) / 2)
				edge.call(a, b, int(seeds[pi].z), Vector2.ZERO)
				if not rims.has(pi): rims[pi] = []
				rims[pi].append([a, b, nrm])
	for m in borders:  # inside a field, where two parcels meet: each crop's side along the strip of grass between them
		for sd in [-1.0, 1.0]: edge.call(m[2] + m[4] * sd * STRIP, m[3] + m[4] * sd * STRIP, int(seeds[m[0 if sd < 0 else 1]].z), m[4] * sd * .2)
	if not v.is_empty(): out.meshes.append({cls = CROP, verts = v, cols = c})
	var bales := []
	for pi in rims:  # ley parcels: a row of wrapped bales along the longest stretch of their edge, away from roads and houses
		var k := int(seeds[pi].z)
		if k != 0 and k != 7: continue
		var best: Array = rims[pi][0]
		var score := -1.0
		for r in rims[pi]:  # by a road if there is one, where they are fetched from; the longest stretch
			var sc: float = r[0].distance_to(r[1]) + (100.0 if in_street((r[0] + r[1]) / 2, 15.0) else 0.0)
			if sc > score:
				score = sc
				best = r
		var a: Vector2 = best[0]
		var b: Vector2 = best[1]
		var l := a.distance_to(b)
		if l < 5.0: continue
		var u := (b - a) / l
		var colour := Color("#e6e6de") if Pick.at(pk, a + o, 1.0, CH_WRAP) < .7 else Color("#a8c09a") if Pick.at(pk, a + o, 1.0, CH_WRAP + 1) < .6 else Color("#2c2e2c")
		for s in int(l / 1.25):
			var q: Vector2 = a + u * (.6 + s * 1.25) + best[2] * -.6
			if in_street(q, 1.5) or _house_dist(q, 5.0) < 5.0 or terrain.ditch(q) > .05: continue
			bales.append([q.x, q.y, atan2(u.x, u.y), Color(colour.r, colour.g, colour.b, (k + .5) / 16.0)])
	var bale := MeshKit.xf(MeshKit.cylinder(.62, .62, 1.2, 12), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, .62, 0)))  # lying, its axis along z
	inst(bale, bales, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]), Vector3(it[0], 0, it[1])),
		func(it: Array) -> Color: return it[3], CROP).far = 500.0


func _stone_row(a: Vector2, b: Vector2, stones: Array) -> void:
	var m := (a + b) / 2
	if _hash(floorf(m.x / 60), floorf(m.y / 60), 15) > .75 or _hash(m.x, m.y, 16) < .12: return  # whole fields without, and gaps
	if _house_dist(m, 25.0) < 25.0 or _wet(m.x, m.y) or in_street(m, 2.0) or _on_way(a, b, .45) or [a, m, b].any(func(q: Vector2) -> bool: return terrain.ditch(q) > .05): return
	var l := a.distance_to(b)
	var u := (b - a) / l
	var yaw := atan2(-u.y, u.x)
	var t := 0.0
	while t < l:
		var q := a + u * t
		var s := .28 + _hash(q.x, q.y, 20) * .2
		if not in_street(q, .6): 
			var side := Vector2(-u.y, u.x) * (_hash(q.x, q.y, 24) - .5) * .25
			stones.append([q.x + side.x, q.y + side.y, s, yaw + (_hash(q.x, q.y, 21) - .5) * .8, s * .5])
			if _hash(q.x, q.y, 22) < .8:  # a smaller one on top, over the joint
				var p := q + u * s * .9
				var k := s * (.6 + _hash(q.x, q.y, 25) * .2)
				stones.append([p.x, p.y, k, yaw + _hash(q.x, q.y, 23), s * 1.1 + k * .4])
		t += s * 1.7
	block(a, b, .45)
	stone_wall_m += l


# every tree planted, one group a kind; sizes in metres for a tree of size 1
func _draw_trees() -> void:
	_spruces(trees[SPRUCE])
	_tree(trees[PINE], 113, {h = 10.6, r = .21, from = 5.4, crown = 2.25, wide = .35, n = 13, k = 1.25, flat = .42, rise = .15, fork = .93, thin = .35, crooked = .7,
		kind = BARK_PINE, bark = "#a8683e", wood = "#8a5a3c", leaf = "#33473a"}, VEG)
	_tree(trees[BIRCH], 71, {h = 9.4, r = .13, from = 2.9, crown = 2.25, wide = .3, n = 18, k = .95, flat = 1.15, rise = 1.1, fork = .94, thin = .2, twigs = 9, droop = .75,
		kind = BARK_BIRCH, bark = "#dcd8cc", wood = "#4a3830", leaf = "#66843c"}, LEAF)
	var lind := _tree(trees[LEAFY], 23, {h = 8.6, r = .2, from = 2.9, crown = 3.3, wide = .4, n = 20, k = 1.45, flat = .85, rise = .7, fork = .8, twigs = 8,
		kind = BARK_FURROWED, bark = "#6a6054", wood = "#4c4238", leaf = "#4e6634"}, LEAF)
	var oak := _tree(trees[OAK], 41, {h = 9.0, r = .34, from = 2.7, crown = 4.7, wide = .4, n = 24, k = 1.6, flat = .72, rise = .35, fork = .6, thin = .5, crooked = 1.6, twigs = 7,
		kind = BARK_FURROWED, bark = "#6e675a", wood = "#50483c", leaf = "#4a5e2c", autumn = .99}, LEAF)
	var maple := _tree(trees[MAPLE], 57, {h = 8.4, r = .19, from = 2.9, crown = 3.2, wide = .35, n = 20, k = 1.4, flat = .9, rise = .9, fork = .75, twigs = 7,
		kind = BARK_FURROWED, bark = "#7a7266", wood = "#584c40", leaf = "#56743a", autumn = .97}, LEAF)
	var aspen := _tree(trees[ASPEN], 87, {h = 10.8, r = .16, from = 4.2, crown = 2.4, wide = .35, n = 17, k = 1.1, flat = .9, rise = .6, fork = .93, thin = .25, twigs = 7,
		kind = BARK_SMOOTH, bark = "#8c9078", wood = "#605e4e", leaf = "#64804a"}, LEAF)
	var rowan := _tree(trees[ROWAN], 29, {h = 5.6, r = .11, from = 1.9, crown = 2.5, wide = .4, n = 14, k = .9, flat = .8, rise = 1.0, fork = .7, twigs = 7,
		kind = BARK_SMOOTH, bark = "#84807a", wood = "#5c5148", leaf = "#567238", autumn = .96}, LEAF)
	for k in [[lind, LEAFY, 8.6], [oak, OAK, 9.0], [maple, MAPLE, 8.4], [aspen, ASPEN, 10.8], [rowan, ROWAN, 5.6]]:  # far off they share the lime's shape, stretched to each one's height and width: one draw call a tile instead of five
		var group: Dictionary = k[0][0]
		if group.is_empty(): continue
		group.lod = lind[1][0]
		group.stem_lod = lind[1][2]
		group.lod_colors = lind[1][1] + lind[1][3]
		var w: float = CROWN_R[k[1]] / CROWN_R[LEAFY]
		group.far_fit = Vector3(w, k[2] / 8.6, w)


# bushes: shoots straight from the ground into four clumps of leaves, which shrink into them as the leaves fall (as _tree's). ~14,000 in Moheda, so
# few triangles, and coarse from BUSH_NEAR
const BUSH_NEAR := 70.0


func _draw_bushes(list: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var leaves := PackedVector3Array()
	var far := PackedVector3Array()
	var stem := PackedVector3Array()
	var stem_far := PackedVector3Array()
	var marks := PackedColorArray()
	var marks_far := PackedColorArray()
	for i in 4:
		var a := i * 1.57 + r.randf() * .8
		var c := Vector3(cos(a) * .42, .55 + r.randf() * .3, sin(a) * .42)
		var ball := Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf() * 6, r.randf()) * .5).scaled(Vector3(.62, .56, .62) * (.9 + .25 * r.randf())), c)
		var mark := Color(c.x / CLUMP_BOX.x + .5, c.y / CLUMP_BOX.y, c.z / CLUMP_BOX.z + .5, CLUMP / 32.0)
		leaves.append_array(MeshKit.xf(MeshKit.icosphere(true), ball))
		for j in 7:  # sprays that break the outline
			var d := Vector3(r.randf() * 2 - 1, r.randf() * 1.5 - .3, r.randf() * 2 - 1).normalized()
			var u := d.cross(Vector3(r.randf() - .5, r.randf() - .5, r.randf() - .5)).normalized() * .22
			leaves.append_array(MeshKit.xf(PackedVector3Array([d * .8 - u, d * .8 + u, d * (1.15 + .2 * r.randf()) + d.cross(u)]), ball))
		far.append_array(MeshKit.xf(MeshKit.octahedron(), ball.scaled_local(Vector3.ONE * 1.18)))
		while marks.size() < leaves.size(): marks.append(mark)
		while marks_far.size() < far.size(): marks_far.append(mark)
		for j in 9:  # shoots, one long triangle each, fanning out and up
			var foot := Vector3(r.randf() - .5, 0, r.randf() - .5) * .3
			var tip := c + Vector3(r.randf() * 2 - 1, r.randf() * 1.3 - .3, r.randf() * 2 - 1).normalized() * Vector3(.55, .6, .55)
			if j > 3: foot = foot.lerp(tip, .3 + .3 * r.randf()) + Vector3(0, .08, 0)  # twigs, off the shoots
			var side := (tip - foot).cross(Vector3(r.randf() - .5, .2, r.randf() - .5)).normalized() * (.016 if j < 4 else .01)
			stem.append_array([foot - side, foot + side, tip])
			if j < 4: stem_far.append_array([foot - side * 2.5, foot + side * 2.5, tip])
	var wood := Color(Color("#5e4a3e"), WOOD_PLAIN / 32.0)
	while marks.size() < leaves.size() + stem.size(): marks.append(wood)
	while marks_far.size() < far.size() + stem_far.size(): marks_far.append(wood)
	var group := inst(leaves, list, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, rnd() * 6).scaled(Vector3.ONE * it[2]), Vector3(it[0], 0, it[1])),
		func(_it) -> Color:
			var kind: String = pick(["#46602e", "#3a5232", "#56683a"])
			var c := vary(kind, .1)
			c.a = .97 if kind == "#56683a" else .98  # a third turn orange in autumn, the others yellow
			return c, LEAF)
	if group.is_empty(): return
	group.far = 220.0
	group.lod = far
	group.lod_near = BUSH_NEAR
	group.stem = stem
	group.stem_lod = stem_far
	group.vertex_colors = marks
	group.lod_colors = marks_far


# spruce: skirts of branches that hang over each other with ragged tips, on a short trunk
func _spruces(list: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 19
	var verts := PackedVector3Array()
	var tiers := []
	for i in 9:
		var u := i / 9.0
		var w := 2.3 * pow(1.0 - u, .85) * (.9 + .2 * r.randf())
		var y := .9 + u * 8.4
		var tip := Vector3(0, y + 1.9 - u * .5, 0)
		var under := Vector3(0, y + .5, 0)
		var rim := []
		for j in 14: rim.append(Vector3(0, y + (.35 if j % 2 else 0.0) + r.randf() * .2, 0) + Vector3(cos(TAU * j / 14 + i), 0, sin(TAU * j / 14 + i)) * w * (.62 if j % 2 else .9 + .2 * r.randf()))
		for j in 14: verts.append_array([tip, rim[j], rim[(j + 1) % 14], under, rim[(j + 1) % 14], rim[j]])
		if i % 2 == 0: tiers.append([_tube(Vector3(0, -.5, 0), Vector3(0, .5, 0), 1, .001, 6), _m4(0, y + 1.3, 0, w * .9, 2.9, w * .9)])
	var fir := inst(verts, list, func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, rnd() * 6).scaled(Vector3.ONE * it[2]), Vector3(it[0], 0, it[1])),
		func(_it) -> Color: return vary("#2e4430", .1), VEG)
	if fir.is_empty(): return
	fir.lod = _merge(tiers)
	fir.lod_near = TREE_NEAR
	for v in [["stem", "vertex_colors", fir.verts, 8], ["stem_lod", "lod_colors", fir.lod, 3]]:
		fir[v[0]] = _tube(Vector3.ZERO, Vector3(0, .4, 0), .27, .19, v[3]) + _tube(Vector3(0, .4, 0), Vector3(0, 2.2, 0), .19, .16, v[3])
		var cols := PackedColorArray()
		cols.resize(v[2].size())
		cols.fill(Color.WHITE)
		while cols.size() < v[2].size() + fir[v[0]].size(): cols.append(Color(Color("#5a4a40"), BARK_SPRUCE / 32.0))
		fir[v[1]] = cols


func _house_dist(q: Vector2, far: float) -> float:  # to the nearest building wall (0 inside one), up to far
	var best := far
	var seen := {}
	for c in _cells(Rect2(q, Vector2.ZERO).grow(far)):
		for i in solid_grid.get(c, []):
			if seen.has(i): continue
			seen[i] = true
			var p: PackedVector2Array = out.solids[i]
			if in_poly(q, p): return 0.0
			for j in p.size(): best = minf(best, seg_dist(q, p[j], p[(j + 1) % p.size()]))
	return best


func _place_trees(D: Dictionary) -> void:  # where they stand, by place alone: a piece of a town (sketch) has the same ones as the town
	trees = CROWN_R.map(func(_r) -> Array: return [])
	lat = D.get("area", {}).get("lat", 57.0)
	felled = D.get("trees", []).filter(func(e: Dictionary) -> bool: return e.get("remove", false)).map(func(e: Dictionary) -> Vector2: return Vector2(e.at[0], e.at[1]))
	for e in D.get("trees", []): if not e.get("remove", false): _plant_by_hand(e)  # first: the others give way
	for G in gardens:
		for e in Gardens.trees(G): if not felled.any(func(f: Vector2) -> bool: return f.distance_to(Vector2(e.at[0], e.at[1])) < FELL): _plant_by_hand(e)
	for t in street_trees: _plant(trees, t[0], t[1], t[2], t[3])
	for p in out.solids:
		if area(p) > 300: continue
		var c := _centre(p)
		here(c.x, c.y, 7)
		for k in range(int(rnd() * 4), 0, -1):
			var a := rnd() * 6.283
			var r := 7 + rnd() * 8
			var x := c.x + cos(a) * r
			var z := c.y + sin(a) * r
			if not in_street(Vector2(x, z), 1.0) and not _wet(x, z):
				var kind := _kind(rnd() < TOWN_CONIFER, x, z)  # kind first, then size: the order 04 draws them in
				_plant(trees, x, z, .75 + rnd() * .6, kind)
	if not cover.is_empty():  # trees where the land cover has forest, the mix of its class
		var part := _cells_of(cover.x0, cover.step, 0, cover.n)
		for j in range(part.position.y, part.end.y):
			for i in range(part.position.x, part.end.x):
				var k: int = cover.c[j * cover.n + i]
				if not CONIFER.has(k): continue
				here(i, j, 8)
				if rnd() >= TREES_PER_CELL: continue
				var x: float = cover.x0 + (i + rnd() - .5) * cover.step
				var z: float = cover.x0 + (j + rnd() - .5) * cover.step
				if not in_street(Vector2(x, z), 1.0) and not _wet(x, z):
					var kind := _kind(rnd() < float(CONIFER[k]) * (.4 if _built_up(Vector2(x, z)) else 1.0), x, z, k)  # a grove among the houses: mostly birch
					_plant(trees, x, z, .8 + rnd() * .7, kind)
	for raw in (D.forest if cover.is_empty() else []):
		var f := pts(raw)
		var r := Rect2(f[0], Vector2.ZERO)
		for q in f: r = r.expand(q)
		r = r.intersection(Rect2(terrain.x0, terrain.x0, -2.0 * terrain.x0, -2.0 * terrain.x0))  # relations can reach far beyond the data
		var n := ceili(minf(2500, minf(area(f), r.get_area()) / 40))  # 04 loops while i < a fractional n
		for i in n:
			here(f[0].x + i, f[0].y, 9)
			var x := r.position.x + rnd() * r.size.x
			var z := r.position.y + rnd() * r.size.y
			if in_poly(Vector2(x, z), f) and not in_street(Vector2(x, z), 1.0) and not _wet(x, z):
				var kind := _kind(rnd() < .75, x, z)
				_plant(trees, x, z, .8 + rnd() * .7, kind)
	here(0, 0, 10)
	for i in 0 if sketch else 1800:  # a ring of forest on the horizon, just inside the edge of the data
		var a := rnd() * 6.283
		var r: float = -terrain.x0 - 150 + rnd() * 140
		var sz := 1.2 + rnd() * 1.1
		var q := Vector2(cos(a) * r, sin(a) * r)
		if D.get("beside", []).any(func(s: Array) -> bool: return q.dot(s[0]) > absf(q.dot(Vector2(s[0].y, s[0].x)))): continue  # there the next square goes on, no horizon
		if not felled.any(func(f: Vector2) -> bool: return f.distance_to(q) < FELL) and not _wet(q.x, q.y) and not in_street(q, 1.0) and not _in_sight(q) and not _on_way(q, q, .7 * sz) and not _door_front(q, .7 * sz) and _house_dist(q, 3.0 * sz) >= 2.2 * sz: trees[PINE if _pine_stand(q.x, q.y, .4) else SPRUCE].append([q.x, q.y, sz])  # branches clear of a path (Bräcke); stands of pine and of spruce, as in the forests
	for sp in out.solids:  # flats, schools and halls (over 300 m²) had no garden trees at all: some along each long wall, by place (_hash, not the stream)
		var p: PackedVector2Array = sp
		if area(p) <= 300: continue
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			var l := a.distance_to(b)
			if l < 12: continue
			var n := Vector2(b.y - a.y, a.x - b.x) / l  # flipped below if it points into the building
			if in_poly((a + b) / 2 + n * 2, p): n = -n
			for k in int(l / 14):
				var t := (k + .5) / int(l / 14)
				var q := a + (b - a) * t
				var h := _hash(q.x, q.y, 21)
				if h > .45: continue
				var o := q + n * (6 + _hash(q.x, q.y, 22) * 5)
				if in_street(o, 1.5) or _wet(o.x, o.y): continue
				if h < .2: _plant(trees, o.x, o.y, .8 + _hash(q.x, q.y, 23) * .6, _kind(_hash(q.x, q.y, 24) < TOWN_CONIFER, o.x, o.y))
				else: plot_bushes.append([o.x, o.y, .7 + _hash(q.x, q.y, 25) * .6])
	var lim := int(-terrain.x0 / 14.0) - 8  # open ground between the buildings: a tree on a tenth of the 14 m cells within 7-30 m of a wall (by place, not the stream)
	var part_ := _cells_of(0.0, 14.0, -lim, lim)
	for j in range(part_.position.y, part_.end.y):
		for i in range(part_.position.x, part_.end.x):
			var h := _hash(i * 14.0, j * 14.0, 31)
			if h > .1: continue
			var o := Vector2(i * 14.0 + _hash(i, j, 32) * 14.0, j * 14.0 + _hash(i, j, 33) * 14.0)
			var d := _house_dist(o, 30.0)
			if d < 7.0 or d >= 30.0 or in_street(o, 3.0) or _wet(o.x, o.y) or cover_at(o.x, o.y) in [3, 4, 61, 62] or CONIFER.has(cover_at(o.x, o.y)): continue
			_plant(trees, o.x, o.y, .8 + _hash(i, j, 34) * .6, _kind(_hash(i, j, 35) < TOWN_CONIFER, o.x, o.y))


func _cells_of(x0: float, step: float, from: int, to: int) -> Rect2i:  # of a grid over the town, those a sketch has to go through; all for the town
	var all := Rect2i(from, from, to - from, to - from)
	if not sketch: return all
	var a := Vector2i(((within.position - Vector2(x0, x0)) / step).floor())
	return all.intersection(Rect2i(a, Vector2i((within.size / step).ceil()) + Vector2i(2, 2)))


func _vegetation(D: Dictionary) -> void:
	_place_trees(D)
	var spruce: Array = trees[SPRUCE]
	for kind in trees.size():
		for t in trees[kind]:
			if t[2] <= 0.0: continue
			if kind != SPRUCE and kind != PINE: leafy_at.append(Vector2(t[0], t[1]))
			block(Vector2(t[0], t[1]), Vector2(t[0], t[1]), TRUNK_R[kind] * t[2])
	_draw_trees()
	var bushes := []
	bushes.append_array(island_bushes)
	for b in plot_bushes: if not in_street(Vector2(b[0], b[1]), .4) and not _near_car(Vector2(b[0], b[1]), .7 * b[2]): bushes.append(b)
	bushes = bushes.filter(func(b: Array) -> bool: return not _on_way(Vector2(b[0], b[1]), Vector2(b[0], b[1]), .7 * b[2]))
	for b in bushes: if _door_front(Vector2(b[0], b[1]), .7 * b[2]): b[2] = 0.0  # not before a door (#70): size 0 rather than out of the list, so the random stream is as before
	for b in bushes: if b[2] > 0.0: block(Vector2(b[0], b[1]), Vector2(b[0], b[1]), .7 * b[2])
	_draw_bushes(bushes)
	var mown := lawns()
	# weeds where a mower doesn't reach: in clumps along the road edge, never on a carriageway or out on the lawn
	for e in D.r:
		if _is_bridge(e): continue
		var p := pts(e[1])
		var w: float = width(e) / 2 + reach(e)
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			if a.length() > 300: continue
			var l := a.distance_to(b)
			var n := Vector2(-(b.y - a.y), b.x - a.x) / l
			here(a.x + b.x, a.y + b.y, 14)
			var s := rnd() * 6
			while s < l:  # a clump of 3-8 tufts every 6-18 m, on one side
				var side := -1.0 if rnd() < .5 else 1.0
				var c := a + (b - a) * s / l + n * (w + .25) * side
				for k in 3 + int(rnd() * 6):
					var q := c + (b - a) / l * (rnd() - .5) * 1.6 + n * side * rnd() * .5
					if not in_street(q, .1) and not _on_drive(q, .3) and not on_deck(q, .3) and not mown.any(func(l: PackedVector2Array) -> bool: return in_poly(q, l)): weeds.append([q.x, q.y, .25 + rnd() * .5])  # in_street: not on another road's carriageway or corner either
				s += 6 + rnd() * 12
	# reeds in stands along the river and stream edges, half in the water
	var blade := PackedVector3Array()
	for k in 5:
		var a := k * 1.3
		var r := .1 + .06 * k
		blade.append_array([Vector3(-.04, 0, 0), Vector3(.04, 0, 0), Vector3(cos(a) * r, 1, sin(a) * r)])
	var reeds := []
	for raw in D.river + D.stream:
		var p := pts(raw)
		var half := Terrain.RIVER_HW if D.river.has(raw) else Terrain.STREAM_HW
		for i in p.size() - 1:
			var a := p[i]
			var b := p[i + 1]
			var l := a.distance_to(b)
			var n := Vector2(-(b.y - a.y), b.x - a.x) / l
			here(a.x + b.x, a.y + b.y, 15)
			var s := rnd() * 4
			while s < l:
				if rnd() < .6:  # a stand of reeds 2-5 m long; gaps of open bank between
					var side := -1.0 if rnd() < .5 else 1.0
					var run := 2 + rnd() * 3
					for k in int(run * 14):
						var on := a + (b - a) / l * (s + rnd() * run)
						var q := on + n * side * (terrain.water_hw(on, half) - .6 + rnd() * 1.4)
						if not in_street(q, .3) and not on_deck(q, .5): reeds.append([q.x, q.y])  # the ground under a deck's end is its abutment
				s += 4 + rnd() * 5
	inst(blade, reeds, func(it: Array, _i: int) -> Transform3D:
		var sc := .9 + rnd() * .9
		return Transform3D(Basis(Vector3.UP, rnd() * 6).scaled(Vector3(sc * .8, sc, sc * .8)), Vector3(it[0], 0, it[1])),
		func(_it) -> Color: return vary(pick(["#5a6a34", "#6e7040", "#8a7c48"]), .08), LEAF).far = 260.0


static func _centre(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in p: c += q
	return c / p.size()


# A tall sign on a post: the board in the chain's colour with a white stripe and a dark price panel (Experiment). Faces along x or z by place.
func _pylon(at: Vector2, along: Vector2, col: Color, h: float, name: String, rows: Array) -> void:  # its faces look up and down the street
	_sign(Signs.pylon(name, col, rows, h), Transform3D(Basis(Vector3(-along.y, 0, along.x), Vector3.UP, Vector3(-along.x, 0, -along.y)), Vector3(at.x, height(at.x, at.y), at.y)))
	for s: float in [-1.0, 1.0]:
		var p := at + along * s * 1.4
		out.signs.append([Vector3(p.x, height(p.x, p.y) + h - 1.6, p.y), h - 1.6, col.lerp(Color("#fff0d0"), .5) * .8, 14.0, [], Vector3.ZERO])
		block(at + along.orthogonal() * s * 1.15, at + along.orthogonal() * s * 1.15, .15)


func _sign(parts: Array, t: Transform3D) -> void:
	for p in parts: tri(NEON, p[0], Array(MeshKit.xf(p[1], t)))


# A playground and a bike shed by each school and kindergarten OSM names (Experiment): sand with a swing, a slide and a sandbox, 8-18 m from the building at the
# first clear spot round it. shortcut: the items stand level on the ground at the spot's middle, so on a slope they float or sink a little; upgrade with a levelled pad.
func _school_yards() -> void:
	for q in poi:
		if q[0] != "school" and q[0] != "kindergarten": continue
		var at := Vector2(q[2], q[3])
		var poly := PackedVector2Array()
		var bd := 14.0
		for p in out.solids:
			var pp: PackedVector2Array = p
			if pp.size() < 3: continue
			if in_poly(at, pp): poly = pp; break
			for i in pp.size():
				var d := seg_dist(at, pp[i], pp[(i + 1) % pp.size()])
				if d < bd: bd = d; poly = pp
		if poly.is_empty(): continue
		var c := _centre(poly)
		var r := 0.0
		for p in poly: r = maxf(r, p.distance_to(c))
		var rot := _hash(c.x, c.y, 51) * PI
		var u := Vector2.from_angle(rot)
		var v := Vector2(-u.y, u.x)
		var placed := 0
		for k in 48:  # rings of r+10, r+16, r+22, then r+6 for the shed; sixteen spots each
			var rings := [r + 10.0, r + 16.0, r + 22.0]
			var spot: Vector2 = c + Vector2.from_angle((k % 16) * TAU / 16 + .3) * float(rings[k / 16])
			var clear := not _wet(spot.x, spot.y)
			for sx in [-1, 0, 1]:
				for sz in [-1, 0, 1]:
					var e: Vector2 = spot + u * sx * 6.5 + v * sz * 5.0
					clear = clear and not near_building(e.x, e.y, 1.5) and not in_street(e, 1.5)
			if not clear: continue
			_playground(spot, u, v)
			print("playground: ", q[1], " at ", spot)
			placed += 1
			break
		for k in 16:  # the bike shed, 3-6 m off the building
			var spot: Vector2 = c + Vector2.from_angle(k * TAU / 16 + 1.1) * (r + 5.0)
			var clear := not _wet(spot.x, spot.y)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					var e: Vector2 = spot + u * sx * 3.2 + v * sz * 1.2
					clear = clear and not near_building(e.x, e.y, 1.0) and not in_street(e, 1.0)
			if clear and placed > 0:
				var T := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(spot.x, height(spot.x, spot.y), spot.y))
				for sx in [-1, 1]: for sz in [-1, 1]: _box(SOLID, Color("#6a6e72"), T, [sx * 3.0 - .05, sx * 3.0 + .05, 0, 2.2, sz * 1.0 - .05, sz * 1.0 + .05])
				_box(ROOF, Color("#3a3e44"), T, [-3.2, 3.2, 2.2, 2.3, -1.3, 1.3])
				for i in 7: _box(SOLID, Color("#8a9094"), T, [-2.7 + i * .9 - .02, -2.7 + i * .9 + .02, 0, .9, -.8, .8])  # bike racks
				block(spot, spot, 1.0)
				break


func _playground(spot: Vector2, u: Vector2, v: Vector2) -> void:
	var T := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(spot.x, height(spot.x, spot.y), spot.y))
	var sand := Color("#c9b27a")
	var gq := [spot - u * 6.5 - v * 5.0, spot + u * 6.5 - v * 5.0, spot + u * 6.5 + v * 5.0, spot - u * 6.5 + v * 5.0]
	_drape(PackedVector2Array(gq), GRAVEL, sand, .05)
	var red := Color("#b8261f")
	var blue := Color("#2a5aa0")
	for sz in [-1, 1]:  # swing frame: two A-frames, a beam, two seats on chains
		for sx in [-1, 1]: _box(SOLID, red, T, [-4.5 + sx * 1.4 - .06, -4.5 + sx * 1.4 + .06, 0, 2.4, sz * 1.0 - .06, sz * 1.0 + .06])
	_box(SOLID, red, T, [-5.95, -3.05, 2.3, 2.45, -1.1, 1.1])
	for sx in [-.6, .6]:
		_box(SOLID, Color("#3a3e44"), T, [-4.5 + sx - .01, -4.5 + sx + .01, .6, 2.3, -.02, .02])
		_box(SOLID, Color("#2a2e32"), T, [-4.5 + sx - .2, -4.5 + sx + .2, .55, .6, -.12, .12])
	block(spot - u * 4.5, spot - u * 4.5, 1.6)
	_box(SOLID, blue, T, [1.5, 2.5, 0, 1.6, -1.0, -.4])  # slide: a tower, a ramp and a ladder
	_box(SOLID, blue, T, [1.5, 2.5, 1.6, 1.7, -1.0, -.4])
	quad(SOLID, Color("#c8c4b8"), T * Vector3(2.5, 1.65, -.9), T * Vector3(2.5, 1.65, -.5), T * Vector3(4.9, .1, -.5), T * Vector3(4.9, .1, -.9))
	block(spot + u * 2.0 - v * .7, spot + u * 2.0 - v * .7, 1.0)
	for sx in [-1, 1]:  # sandbox: a wooden frame of four boards
		_box(SOLID, Color("#8a6a44"), T, [-.9, .9, 0, .25, sx * 1.0 - .05, sx * 1.0 + .05])
		_box(SOLID, Color("#8a6a44"), T, [sx * .9 - .05, sx * .9 + .05, 0, .25, -1.0, 1.0])
	_box(SOLID, Color("#8a6a44"), T, [-2.0, -1.0, .4, .5, 3.8, 4.4])  # a bench
	_box(SOLID, Color("#8a6a44"), T, [-2.0, -1.0, .4, 1.0, 4.35, 4.4])


func _fall(c: Vector2, u: Vector2, v: Vector2, half: Vector2, platforms: Array) -> float:  # how much the ground falls under a forecourt, much more on a platform, by tracks or by water
	var low := INF
	var high := -INF
	for sx: float in [-1.0, -.5, 0.0, .5, 1.0]: for sz: float in [-1.0, 0.0, 1.0]:
		var e := c + u * sx * half.x + v * sz * half.y
		var rail := terrain.near_rail(e)
		var water := terrain.near_water(e)
		if (rail.size() > 0 and rail[0] < 4.0) or (water.size() > 0 and water[0] < 3.0) or platforms.any(func(p: Array) -> bool: return in_poly(e, pts(p))): return 1000.0
		var g := height(e.x, e.y)
		low = minf(low, g)
		high = maxf(high, g)
	return high - low


# A way in to a filling station: from the forecourt's lane ends at c + u * x straight across to the street along v. [road end, inner end, road index], or [] where something stands there
const PAD := Vector2(12.6, 5.4)  # half the asphalt under and round the canopy
const IN_X := 9.6  # the ways in, either side of its middle
const IN_HW := 3.0  # half their width: one car in, one out
func _way_in(c: Vector2, u: Vector2, v: Vector2, x: float, near: Array) -> Array:
	var a := c + u * x
	var hit := []  # [metres, seg_grid entry]
	for cell in _cells(Rect2(a, Vector2.ZERO).expand(a + v * 30.0)):
		for sg in seg_grid.get(cell, []):
			if not CARS.has(sg[2]) or (hit.size() and hit[1] == sg): continue
			var q = Geometry2D.segment_intersects_segment(a, a + v * 30.0, sg[0], sg[1])
			if q != null and (hit.is_empty() or a.distance_to(q) < hit[0]): hit = [a.distance_to(q), sg]
	if hit.is_empty(): return []
	var sg: Array = hit[1]
	var e: Array = roads[sg[3]]
	if not _level(e) or not hand(e).is_empty() or absf(sg[0].direction_to(sg[1]).dot(v)) > .5: return []
	var far: float = hit[0] - seg_w(sg) / 2.0 + .2
	if far < PAD.y + .5: return []
	for k in ceili((far - PAD.y) / 1.5) + 1:
		for side: float in [-IN_HW, 0.0, IN_HW]:
			var q := a + v * minf(PAD.y + k * 1.5, far - .3) + u * side
			if near_building(q.x, q.y, .6) or _wet(q.x, q.y) or terrain.in_underpass(q): return []
			for poly in corner_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []): if in_poly(q, poly): return []
			for o in seg_grid.get(Vector2i(floori(q.x / CELL), floori(q.y / CELL)), []): if o[3] != sg[3] and CARS.has(o[2]) and seg_dist(q, o[0], o[1]) < seg_w(o) / 2.0: return []
	var end := a + v * far
	for w in near: if Geometry2D.get_closest_points_between_segments(a, end, w[0], w[1])[0].distance_to(Geometry2D.get_closest_points_between_segments(a, end, w[0], w[1])[1]) < IN_HW + w[2]: return []
	return [a + v * hit[0], a + v * (PAD.y - .1), end, sg[3]]


# A filling station's canopy: a flat roof on four posts over two pump islands, beside the building the place's point lies on or in front of. It stands on an asphalt
# yard with two ways in from the street it lies along (out.pumps: a lane's way from the street through to the street, for traffic.gd). Where there is no room for that
# it stands on a slab in the grass, on level ground clear of buildings, streets, tracks and water. Before the plots, so nothing grows or is fenced over it
func _fuel_canopies(platforms: Array) -> void:
	for q in poi:
		if _archetype_of(q[0], q[1]) != "fuel": continue
		var at := Vector2(q[2], q[3])
		var u := Vector2.RIGHT
		var best := 80.0
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for sg in seg_grid.get(Vector2i(floori(at.x / CELL) + dx, floori(at.y / CELL) + dz), []):
					var d := seg_dist(at, sg[0], sg[1])
					if CARS.has(sg[2]) and d < best and sg[0] != sg[1]: best = d; u = (sg[1] - sg[0]).normalized()
		var v := Vector2(-u.y, u.x)
		var near: Array = out.walls.filter(func(w: Array) -> bool: return w[0].distance_to(at) < 70.0)  # what stands there already: [a, b, radius]
		for o in out.obstacles: if at.distance_to(Vector2(o.x, o.z)) < 70.0: near.append([Vector2(o.x, o.z), Vector2(o.x, o.z), 2.4])
		for l in lamp_src + pole_src: if at.distance_to(Vector2(l[0], l[1])) < 70.0: near.append([Vector2(l[0], l[1]), Vector2(l[0], l[1]), .3])
		var spot := Vector2.INF
		var ways := []  # the way in at -u and at +u
		var tries := []
		for i in range(-16, 17): for j in range(-16, 17): tries.append(Vector2(i, j) * 1.5)
		tries.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length_squared() < b.length_squared() or (a.length_squared() == b.length_squared() and a < b))
		for t: Vector2 in tries:
			var c := at + u * t.x + v * t.y
			var clear := true
			for i in range(-5, 6):
				for j in range(-2, 3):
					var e := c + u * i * PAD.x / 5.0 + v * j * PAD.y / 2.0
					clear = clear and not near_building(e.x, e.y, .8) and not in_street(e, .3) and not _wet(e.x, e.y)
				if not clear: break
			if not clear or _fall(c, u, v, PAD, platforms) > 1.2: continue
			for w in near:
				var a: Vector2 = Geometry2D.get_closest_point_to_segment(c, w[0], w[1]) - c
				if absf(a.dot(u)) < PAD.x + w[2] and absf(a.dot(v)) < PAD.y + w[2]: clear = false; break
			if not clear: continue
			for side: float in [1.0, -1.0]:
				ways = [-IN_X, IN_X].map(func(x: float) -> Array:
					var w := _way_in(c, u, v * side, x, near)
					return w if w.size() else _way_in(c, u, v * side, x * 1.17, near))  # a little further out, past a lamp post
				if ways[0].size() and ways[1].size(): break
				ways = []
			if ways.size(): spot = c; break
		if ways.is_empty():
			var steep := INF
			for k in 48:  # rings of 9, 13, 17 and 22 m, twelve spots each: the first level one, else the most level
				var rings := [9.0, 13.0, 17.0, 22.0]
				var c: Vector2 = at + Vector2.from_angle((k % 12) * TAU / 12) * float(rings[k / 12])
				var clear := not _wet(c.x, c.y)
				for sx in [-1.0, -.5, 0.0, .5, 1.0]:  # and the forecourt between them: a service way through it put the pump islands in its lane (Jokkmokk, Vrigstad)
					for sz in [-1.0, 0.0, 1.0]:
						var e: Vector2 = c + u * sx * 6.5 + v * sz * 4.0
						clear = clear and not near_building(e.x, e.y, 1.0) and not in_street(e, .5)
				if not clear: continue
				var fall := _fall(c, u, v, Vector2(7.5, 5.0), platforms)
				if fall < steep: steep = fall; spot = c
				if steep < .8: break
		if spot == Vector2.INF:
			print("fuel canopy: no clear spot for ", q[1])
			continue
		print("fuel canopy: ", q[1], " at ", spot, "" if ways.size() else ", no way in")
		var y := -INF
		var foot := INF
		for sx in [-1, 1]: for sz in [-1, 1]:
			var e: Vector2 = spot + u * sx * (2.1 if ways.size() else 6.5) + v * sz * (1.8 if ways.size() else 4.0)
			y = maxf(y, height(e.x, e.y))
			foot = minf(foot, height(e.x, e.y))
		var T := Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(spot.x, y, spot.y))
		var cc := Color(ARCH.fuel[int(_hash(spot.x, spot.y, 40) * ARCH.fuel.size())][3])
		if _chain_col(q[1]) != "": cc = Color(_chain_col(q[1]))
		for m in landmarks.at.values(): if m.get("row", {}).has("pumps") and m.row.at.distance_to(at) < 20.0: cc = Color(m.row.pumps)
		var rect := func(c: Vector2, a: Vector2, b: Vector2) -> PackedVector2Array: return PackedVector2Array([c - a - b, c + a - b, c + a + b, c - a + b])
		var pad: PackedVector2Array = rect.call(spot, u * 6.5, v * 4.0)
		if ways.is_empty(): _box(GRAVEL, Color("#8a8a86"), T, [-6.5, 6.5, foot - y - .5, .1, -4.0, 4.0])  # down into the ground where that falls away
		else:
			_drape(pad, GRAVEL, Color("#8a8a86"), .03)  # concrete under the roof, asphalt round it
			pad = rect.call(spot, u * PAD.x, v * PAD.y)
			for w in ways:
				pad = Geometry2D.merge_polygons(pad, rect.call((w[1] + w[2]) / 2.0, u * IN_HW, (w[2] - w[1]) / 2.0))[0]
				for cell in _cells(Rect2(w[2], Vector2.ZERO).expand(w[1]).grow(IN_HW + 1.5)): drive_grid.get_or_add(cell, []).append([w[2], w[1], IN_HW, true])  # the kerb is lowered across it
			_drape(pad, ROAD, _yard_asphalt(spot, u), YARDS.asphalt)
			for cell in _cells(Rect2(spot, Vector2.ZERO).grow(45)): corner_grid.get_or_add(cell, []).append(pad)  # street: nothing grows, stands or is fenced there
		yards.append(pad)  # steps sound, and no grass comes up through it
		_sign(Signs.canopy(Signs.name_of("fuel", q[1], _hash(q[2], q[3], 122)), cc, _hash(spot.x, spot.y, 120)), T)
		var glow := Signs.glow_of(cc, _hash(spot.x, spot.y, 120))
		var heads := Signs.LAMPS.map(func(l: Vector2) -> Vector3: return T * Vector3(l.x, 4.55, l.y))
		for sx: float in [-3.0, 3.0]: out.signs.append([T * Vector3(sx, 4.2, 0), 4.2, glow[3] * 3.2, 26.0, heads if sx < 0 else [], T * Vector3(0, 2.4, 0)])
		for sz: float in [-1.0, 1.0]: out.signs.append([T * Vector3(0, 5.0, sz * 4.6), 5.0, glow[0] * .7, 14.0, [], Vector3.ZERO])
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				var pp: Vector2 = spot + u * sx * 5.2 + v * sz * Signs.PUMP_Z
				block(pp, pp, .25)
				canopy_posts[pp] = true
		for sz in [-1, 1]:  # a pump island, and the lane outside it, driven on the right
			block(spot + v * sz * Signs.PUMP_Z - u * 1.7, spot + v * sz * Signs.PUMP_Z + u * 1.7, .45)
			var lane: Vector2 = spot + v * sz * Signs.LANE_Z
			var way := []
			if ways.size(): way = [ways[(1 - sz) / 2][0], lane - u * sz * IN_X, lane + u * sz * IN_X, ways[(1 + sz) / 2][0]]
			out.pumps.append([T * Vector3(0, .1, sz * Signs.LANE_Z), atan2(u.x * sz, u.y * sz), way])
		var stand := [Vector2(7.5, 4.8), Vector2(-7.5, 4.8), Vector2(7.5, -4.8), Vector2(-7.5, -4.8)]  # a price pylon at the first free corner, or on the grass between the ways in
		if ways.size():
			var s := signf((ways[0][0] - spot).dot(v))
			var kerb: float = minf((ways[0][2] - spot).dot(v * s), (ways[1][2] - spot).dot(v * s))
			stand = [Vector2(0, s * (PAD.y + kerb - 1.8) / 2.0), Vector2(-14.3, s * 6.4), Vector2(14.3, s * 6.4), Vector2(-14.3, -s * 5.0), Vector2(14.3, -s * 5.0)]
		for k: Vector2 in stand:
			var pp: Vector2 = spot + u * k.x + v * k.y
			if not near_building(pp.x, pp.y, 1.5) and not in_street(pp, 1.0) and not _wet(pp.x, pp.y): _pylon(pp, u, cc, 7.6, Signs.name_of("fuel", q[1], _hash(q[2], q[3], 122)), Signs.prices(_hash(spot.x, spot.y, 121))); break


# ---------- name signs: OSM's shops and services get their name on the front that faces the street ----------
const NAMED := ["shop", "pharmacy", "cinema", "restaurant", "fuel", "dentist", "clinic", "museum", "station"]  # what has its name up
const SIGN_Y := 2.35  # the board's lower edge above the floor: over the ground-floor windows (they end at 2.23)


# ---------- traffic signs (Experiment, 2026-12-18) ----------
# From the map and the Swedish rules, no random numbers. A limit applies from its sign to the next, so a speed sign stands only where the limit
# changes (NVDB, else OSM maxspeed; a way without one carries on what it meets, so it neither gets nor causes a sign); after a junction only where the side
# road's limit differs from the road it leaves. Give way where a street meets a huvudled or a through road (secondary and up: primary and trunk
# are drawn as secondary), and the huvudled sign after that junction; street to street is the right-hand rule, and service roads and living
# streets leave by the exit rule: no sign. Stop and give way the mapper saw (OSM nodes) win at their junction. Both kerbs of a zebra crossing get
# the crossing sign. Not done: the end of a huvudled, town-limit and dead-end signs, signs on bridges.
const RANK := {secondary = 4, storgata = 3, tertiary = 3, unclassified = 2, residential = 2, living_street = 1, service = 0}
const SIGNED := {storgata = true, tertiary = true, unclassified = true, residential = true, secondary = true}  # classes that get and cause signs
var bus_stops := []  # the map's: [kind, name, x, z, ...]
var limits := []  # [x, z, before, after]: where the limit changes along a road (NVDB)
var line_m := {}  # road index -> metres painted (centre, edges)
var road_posts := {}  # posts, stakes: [[x, z, yaw, side]] (_road_posts)
var traffic_signs := {}  # kind -> [[x, z, yaw]]; kinds sp<limit>, give_way, stop, prio, cross
var ctl_unplaced := 0  # OSM stop / give-way nodes with no junction near them
var signs_missed := {}  # kind -> signs the rules call for with nowhere free to stand (houses, hedges, driveways)


static func one_way(e: Array) -> bool: return e.size() > 11 and int(e[11]) > 0  # driven only the way it is drawn
static func motorway(e: Array) -> bool: return e.size() > 11 and int(e[11]) == 2  # one of its two carriageways, marked by build() (Experiment)
static func _speed(e: Array) -> int: return int(e[5]) if e.size() > 5 and SIGNED.has(e[0]) else 0


# The limit at a point of a road: most roads have one all along, else that of the nearest change's side it lies on
func _speed_at(e: Array, q: Vector2) -> int:
	var v := _speed(e)
	if v == 0: return 0
	var p := pts(e[1])
	var at := _arc(p, q)
	var best := INF
	for c in limits:
		var x := Vector2(c[0], c[1])
		var s := _arc(p, x)
		if s.y > .5 or absf(s.x - at.x) >= best: continue
		best = absf(s.x - at.x)
		v = int(c[3] if at.x >= s.x else c[2])
	return v


static func _arc(p: PackedVector2Array, q: Vector2) -> Vector2:  # [how far along the line the point nearest q lies, how far off it q is]
	var best := Vector2(0, INF)
	var arc := 0.0
	for i in p.size() - 1:
		var c := Geometry2D.get_closest_point_to_segment(q, p[i], p[i + 1])
		if c.distance_to(q) < best.y: best = Vector2(arc + p[i].distance_to(c), c.distance_to(q))
		arc += p[i].distance_to(p[i + 1])
	return best
static func _huvudled(e: Array) -> bool: return e.size() > 6 and int(e[6]) == 1
static func _through(e: Array) -> bool: return _huvudled(e) or e[0] == "secondary"


static func _along(p: PackedVector2Array, i: int, step: int, s: float) -> Array:  # [point, direction] s metres on from p[i] towards p[i + step], or []
	var k := i
	while k + step >= 0 and k + step < p.size():
		var l := p[k].distance_to(p[k + step])
		var d := (p[k + step] - p[k]) / maxf(l, .01)
		if s <= l: return [p[k] + d * s, d]
		s -= l
		k += step
	return []


func _traffic_signs(D: Dictionary) -> void:
	var points := {}  # 4 m cell -> posts and props already standing (a wall drawn to a point)
	for w in out.walls:
		if w[0] == w[1]: points.get_or_add(Vector2i(floori(w[0].x / 4), floori(w[0].y / 4)), []).append(w[0])
	for l in lamp_src: points.get_or_add(Vector2i(floori(l[0] / 4), floori(l[1] / 4)), []).append(Vector2(l[0], l[1]))
	var free := func(q: Vector2) -> bool:
		if near_building(q.x, q.y, .6) or terrain.in_underpass(q) or _wet(q.x, q.y) or in_street(q, .25, true, true, false) or _near_car(q, .3) or _on_way(q, q, .08) or on_deck(q, 1.0): return false
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for o in points.get(Vector2i(floori(q.x / 4) + dx, floori(q.y / 4) + dz), []): if o.distance_to(q) < 1.0: return false
		return true
	var put := func(kind: String, arm: Array, s: float, side: float, face: float) -> bool:  # side +1: right of travel away from the node; face +1: towards the node
		var e: Array = roads[arm[2]]
		var p := pts(e[1])
		for ds in [0.0, 2.0, 4.0, -2.0, 6.0, 8.0]:
			for dv in [.5, 1.1]:
				var c := _along(p, arm[4], arm[5], s + ds)
				if c.is_empty() or s + ds < 1.0: continue
				var t: Vector2 = c[1]
				var q: Vector2 = c[0] + Vector2(-t.y, t.x) * side * _verge(e, dv + (1.4 if kind.begins_with("name ") else 0.0))
				if not free.call(q): continue
				traffic_signs.get_or_add(kind, []).append([q.x, q.y, atan2(-t.x * face, -t.y * face)])
				points.get_or_add(Vector2i(floori(q.x / 4), floori(q.y / 4)), []).append(q)
				block(q, q, .08)
				return true
		signs_missed[kind] = signs_missed.get(kind, 0) + 1
		return false
	var place_name := String(D.get("area", {}).get("name", ""))
	var name_at := func(arm: Array, s: float) -> void:  # the place's name, where one of the state's roads comes into it
		var on := _along(pts(roads[arm[2]][1]), arm[4], arm[5], s)
		var of := Areas.by(place_name, on[0]) if on and _adt(roads[arm[2]]) > 0 else ""
		if of: put.call("name " + of, arm, s, 1.0, 1.0)
	var edge := -terrain.x0 - 30
	var rule := {}  # [junction index, arm index] -> stop or give_way
	for ji in junction_arms.size():
		var node: Vector2 = junction_arms[ji][0]
		var arms: Array = junction_arms[ji][1]
		if arms.size() < 3 or absf(node.x) > edge or absf(node.y) > edge: continue
		var through := arms.filter(func(a: Array) -> bool: return _through(roads[a[2]]))
		if through.is_empty() or through.size() == arms.size(): continue
		for ai in arms.size():
			var e: Array = roads[arms[ai][2]]
			if not _through(e) and SIGNED.has(e[0]): rule[[ji, ai]] = "give_way"
	for c in D.get("ctl", []):  # the mapper's own: at the junction nearest the node, on the arm it stands on (or on the side roads, when on the node)
		var q := Vector2(c[1], c[2])
		var ji := -1
		for k in junction_arms.size():
			if junction_arms[k][1].size() >= 3 and junction_arms[k][0].distance_to(q) < (25.0 if ji < 0 else junction_arms[ji][0].distance_to(q)): ji = k
		if ji < 0:
			ctl_unplaced += 1
			continue
		var node: Vector2 = junction_arms[ji][0]
		var arms: Array = junction_arms[ji][1]
		if node.distance_to(q) > 1.5:
			var best := [INF, 0]
			for ai in arms.size():
				var d := seg_dist(q, node, node + arms[ai][1] * 25.0)
				if d < best[0]: best = [d, ai]
			rule[[ji, best[1]]] = c[0]
			continue
		var top := 0
		for a2 in arms: top = maxi(top, RANK.get(roads[a2[2]][0], 0))
		for ai in arms.size(): if RANK.get(roads[arms[ai][2]][0], 0) < top: rule[[ji, ai]] = c[0]
	var gave := {}  # junctions with a give-way: their huvudled arms get its sign after them
	for k in rule:
		var arms: Array = junction_arms[k[0]][1]
		var wide := 0.0
		for a in arms: if a != arms[k[1]]: wide = maxf(wide, _verge(roads[a[2]], 0.0))
		if put.call(rule[k], arms[k[1]], wide + 1.5, -1.0, -1.0): gave[k[0]] = true
	for ji in gave:
		for a in junction_arms[ji][1]: if _huvudled(roads[a[2]]): put.call("prio", a, 15.0, 1.0, 1.0)
	const CLEAR := 5.0  # a change this near a junction counts as at it
	var out_on := func(arm: Array) -> int:  # the limit past such a change
		var e: Array = roads[arm[2]]
		var p := pts(e[1])
		var c := _along(p, arm[4], arm[5], CLEAR)
		return _speed_at(e, p[p.size() - 1 if arm[5] > 0 else 0] if c.is_empty() else c[0])
	var meets := junction_arms.filter(func(j: Array) -> bool: return j[1].size() > 2 or j[1][0][2] != j[1][1][2])  # not a way's own bends
	for j in meets:  # speed limits where they change
		var node: Vector2 = j[0]
		if absf(node.x) > edge or absf(node.y) > edge: continue
		var arms: Array = j[1]
		for ai in arms.size():
			var v: int = out_on.call(arms[ai])
			if v == 0 or (v == 70 and not _paved(roads[arms[ai][2]])): continue  # 70 is what holds out of town with no sign: a gravel road off another gets none
			var top := -1
			var same := false
			for bi in arms.size():
				var w: int = out_on.call(arms[bi])
				if bi == ai or w == 0: continue
				var r: int = RANK.get(roads[arms[bi][2]][0], 0)
				if r > top:
					top = r
					same = false
				if r == top and w == v: same = true
			if top >= 0 and not same: put.call("sp%d" % v, arms[ai], 12.0, 1.0, 1.0)
			if arms.size() == 2 and v < OPEN_ROAD and out_on.call(arms[1 - ai]) >= OPEN_ROAD: name_at.call(arms[ai], 30.0)
	for c in limits:  # and where it changes along a road, a sign each way
		var q := Vector2(c[0], c[1])
		if absf(q.x) > edge or absf(q.y) > edge: continue
		for wi in roads.size():
			if not SIGNED.has(roads[wi][0]): continue
			var p := pts(roads[wi][1])
			var s := _arc(p, q)
			if s.y > .5 or meets.any(func(j: Array) -> bool: return j[0].distance_to(q) < CLEAR and j[1].any(func(a: Array) -> bool: return a[2] == wi)): continue
			var on := [0.0, Vector2.ZERO, wi, 0.0, 0, 1]
			var back := [0.0, Vector2.ZERO, wi, 0.0, p.size() - 1, -1]
			put.call("sp%d" % c[3], on, s.x + 1.0, 1.0, 1.0)
			put.call("sp%d" % c[2], back, _length(p) - s.x + 1.0, 1.0, 1.0)
			if c[3] < OPEN_ROAD and c[2] >= OPEN_ROAD: name_at.call(on, s.x + 20.0)
			if c[2] < OPEN_ROAD and c[3] >= OPEN_ROAD: name_at.call(back, _length(p) - s.x + 20.0)
			break
	for g: Array in Areas.SIGNPOSTS.get(place_name, []):  # which way it is to where
		var q := Vector2(g[1], g[2])
		var best := [INF, []]
		for j in junction_arms:
			if j[1].size() < 3 or j[0].distance_to(q) > 60.0: continue
			for a in j[1]:
				var d: float = seg_dist(q, j[0], j[0] + a[1] * 60.0) + j[0].distance_to(q) * .1
				if d < best[0]: best = [d, a, j[1]]
		if best[1].is_empty(): continue
		var wide := 0.0
		for a in best[2]: if a != best[1]: wide = maxf(wide, _verge(roads[a[2]], 0.0))
		var kind: String = g[0] + " " + g[3]
		for side in [1.0, -1.0]:
			if not put.call(kind, best[1], wide + 4.0, side, 1.0): continue
			traffic_signs[kind][-1][2] += PI / 2  # it points along the arm, and is read from the road across
			break
	var elks := []
	for wi in roads.size():  # a moose where the fast road goes into the forest. shortcut: a guess, the real ones are not in the open data we use; one per direction and 2.5 km
		var e: Array = roads[wi]
		if _adt(e) == 0 or not _level(e): continue
		var p := pts(e[1])
		for dir in [1, -1]:
			var s := 40.0
			while s < _length(p):
				var c := _along(p, 0 if dir > 0 else p.size() - 1, dir, s)
				s += 25.0
				if c.is_empty() or _speed_at(e, c[0]) < 80 or absf(c[0].x) > edge or absf(c[0].y) > edge or _house_dist(c[0], 60.0) < 60.0: continue
				var n := Vector2(-c[1].y, c[1].x) * 25.0
				if not CONIFER.has(cover_at(c[0].x + n.x, c[0].y + n.y)) or not CONIFER.has(cover_at(c[0].x - n.x, c[0].y - n.y)) or elks.any(func(o: Array) -> bool: return o[1].dot(c[1]) > 0.0 and o[0].distance_to(c[0]) < 2500.0): continue
				if put.call("moose", [0.0, Vector2.ZERO, wi, 0.0, 0 if dir > 0 else p.size() - 1, dir], s - 25.0, 1.0, 1.0): elks.append([c[0], c[1]])
	for z in zebra_at:  # both kerbs of a crossing, just past the stripes on the far side from the junction
		var cls: String = roads[z[3]][0]
		for sd in [-1.0, 1.0]:
			signs_missed.cross = signs_missed.get("cross", 0) + 1
			for k in 12:
				var q: Vector2 = z[0] + z[2] * sd * _verge(roads[z[3]], .4 + .6 * (k % 2)) + z[1] * (1.8 + .8 * (k / 2))
				if not free.call(q): continue
				signs_missed.cross -= 1
				traffic_signs.get_or_add("cross", []).append([q.x, q.y, atan2(z[1].x, z[1].y)])
				points.get_or_add(Vector2i(floori(q.x / 4), floori(q.y / 4)), []).append(q)
				block(q, q, .08)
				break
	var place := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[2]), Vector3(it[0], 0, it[1]))
	var col := {Pole = "#8a9094", Red = "#b02a24", White = "#e8e8e0", Face = "#e8bc1c", Black = "#1c1e20", Text = "#e8e8e0", Blue = "#1a4a8a"}
	for kind in traffic_signs:
		var S: Dictionary = StreetProps.speed_sign(kind.substr(2).to_int()) if kind.begins_with("sp") else \
			StreetProps.town_sign(kind.substr(5)) if kind.begins_with("name ") else StreetProps.way_sign(kind.get_slice(" ", 0) == "local", kind.substr(kind.find(" ") + 1)) if " " in kind else \
			StreetProps.moose_sign() if kind == "moose" else \
			{give_way = StreetProps.give_way_sign(), stop = StreetProps.stop_sign(), prio = StreetProps.priority_sign(), cross = StreetProps.crossing_sign()}[kind]
		for part in S:
			var c := Color(col[part]) if not (kind.begins_with("sp") and part == "White") else Color(col.Face)  # the speed sign's face is yellow too
			var g := inst(S[part], traffic_signs[kind], place, func(_it) -> Color: return c)
			if not g.is_empty(): g.far = 150.0
	print("traffic signs: ", traffic_signs.keys().map(func(k): return "%s %d" % [k, traffic_signs[k].size()]), " (OSM stop/give way unplaced: %d, missed: %s)" % [ctl_unplaced, signs_missed])


func _name_signs(D: Dictionary) -> void:  # no random numbers: nothing else moves
	var street := RegEx.create_from_string("residential|tertiary|living_street|service|storgata|secondary|unclassified|pedestrian|footway")
	var used := {}  # building index -> walls already carrying a sign
	var signed := []  # what the log says: the sign, and whose it is on the map
	for q in D.poi:
		if q[1] == "" or not q[0] in NAMED or Landmarks.DRAWN.has(q[1].to_lower()): continue  # also: parcel lockers, churches; a landmark is drawn with the signs it has
		if landmarks.at.values().any(func(m: Dictionary) -> bool: return m.get("row", {}).get("lettered", false) and m.row.at.distance_to(Vector2(q[2], q[3])) < 20.0): continue  # so is one of known_houses.gd that says so
		if q[0] == "station":
			_station_boards(q[1])
			signed.append(q[1] + " (platforms)")
			continue
		var at := Vector2(q[2], q[3])
		var bi := -1
		var bd := 25.0 if q[0] == "fuel" else 4.0  # a point just outside a building takes its nearest wall; a filling station's may stand on the forecourt
		for i in out.solids.size():
			var poly: PackedVector2Array = out.solids[i]
			if in_poly(at, poly): bi = i; break
			for k in poly.size():
				var d := seg_dist(at, poly[k], poly[(k + 1) % poly.size()])
				if d < bd: bd = d; bi = i
		if bi < 0: continue
		var poly: PackedVector2Array = out.solids[bi]
		var best := -1
		var score := INF
		var shop: Array = shop_fronts.get(bi, [])
		var display: Array = fronts[bi] if not shop.is_empty() and shop[1] == q[1] else []
		for k in poly.size():
			var a := poly[k]
			var b := poly[(k + 1) % poly.size()]
			if a.distance_to(b) < 3 or used.get(bi, []).has(k): continue
			var m := (a + b) / 2 + _out(poly, k) * 2
			var d := 60.0
			var g := Vector2i(floori(m.x / CELL), floori(m.y / CELL))
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for sg in seg_grid.get(g + Vector2i(dx, dz), []):
						if street.search(sg[2]): d = minf(d, seg_dist(m, sg[0], sg[1]))
			var s := d - a.distance_to(b) * .05  # the nearest street; a longer front wins a close call
			if not display.is_empty() and _out(poly, k).dot(display[1]) > .95 and m.distance_to(display[0] + display[1] * 2.0) < 1.0: s -= 100.0
			if s < score: score = s; best = k
		if best < 0: continue
		if not used.has(bi): used[bi] = []
		used[bi].append(best)
		var a := poly[best]
		var b := poly[(best + 1) % poly.size()]
		var nrm := _out(poly, best)
		var floor_y := -INF  # as _buildings: the floor sits at the highest ground under the house
		for p in poly: floor_y = maxf(floor_y, height(p.x, p.y))
		var m := (a + b) / 2
		var over_shop: bool = not display.is_empty() and m.distance_to(display[0]) < 1.0
		var sign_y := 2.88 if over_shop and shop[0] else SIGN_Y
		var t := Transform3D(Basis(Vector3((b - a).normalized().x, 0, (b - a).normalized().y), Vector3.UP, Vector3(nrm.x, 0, nrm.y)), Vector3(m.x, floor_y + sign_y, m.y) + Vector3(nrm.x, 0, nrm.y) * (.2 if over_shop and shop[0] else .03))
		if t.basis.determinant() < 0: t.basis.x = -t.basis.x  # keep the text reading left to right from the street
		var chain := _chain_col(q[1])
		var S := Signs.shop(q[1], q[0], a.distance_to(b) - .6, _hash(q[2], q[3], 122))
		var board: Array = S.parts[0]  # some have bleached in the sun
		board[0] = Color(StreetWear.faded_board(Color(board[0], 1.0), Color(S.parts[-1][0], 1.0), _hash(m.x, m.y, 114)), board[0].a)
		_sign(S.parts, t)
		for k in maxi(1, roundi(S.w / 5.0)):  # what it throws on the pavement: a light for every five metres of it
			var lp: Vector3 = t * Vector3(((k + .5) / maxi(1, roundi(S.w / 5.0)) - .5) * S.w, S.h / 2, 1.1)
			out.signs.append([lp, sign_y + S.h / 2, S.light * 2.6, 14.0, [], Vector3.ZERO])
		var ak := _archetype_of(q[0], q[1])
		if ak != "" and a.distance_to(b) > 5.0:  # a projecting blade sign over the entrance's corner, and a board on the wall's other end: what a shop front has beside its name
			var bc := Color(ARCH[ak if ak != "grocery" or area(poly) <= 700 else "grocery_big"][0][3])
			if _chain_col(q[1]) != "": bc = Color(_chain_col(q[1]))
			var dir := (b - a).normalized()
			var sg2 := dir if _hash(m.x, m.y, 42) < .5 else -dir
			var corner := m + sg2 * (a.distance_to(b) / 2 - 1.1)
			var B := Signs.blade(Signs.trade(q[0], q[1]), S.name.get_slice("|", S.name.count("|")).left(1).to_upper(), _hash(m.x, m.y, 123), Color("#2ee070") if q[0] == "pharmacy" else bc if chain != "" else S.light)
			var X := Vector3(nrm.x, 0, nrm.y)
			_sign(B.parts, Transform3D(Basis(X, Vector3.UP, X.cross(Vector3.UP)), Vector3(corner.x, floor_y + 3.35, corner.y)))
			out.signs.append([Vector3(corner.x, floor_y + 3.2, corner.y) + X * 1.2, 3.2, B.light * 1.3, 9.0, [], Vector3.ZERO])
			if ak == "grocery" and area(poly) > 700:
				for out_m: float in [7.0, 4.5, 10.0]:  # clear of the street and the house (it stood in Vrigstad's main road and a Jokkmokk service way)
					var pp: Vector2 = m + nrm * out_m - sg2 * (a.distance_to(b) / 2 - 4.0)
					if not in_street(pp, 1.0) and not near_building(pp.x, pp.y, 1.0): _pylon(pp, dir, bc, 6.0, S.name, []); break
		signed.append("%s (%s)" % [S.name.replace("|", " "), q[1]])
	print("signs: ", ", ".join(signed))


func _station_boards(name: String) -> void:  # the station's name on a board on two posts in the middle of each platform, along it, readable from both sides
	for pl in platforms:
		var poly: PackedVector2Array = pl[0]
		var c := _centre(poly)
		var far := c
		for p in poly: if p.distance_to(c) > far.distance_to(c): far = p
		var u := (far - c).normalized()  # roughly along the platform's long axis
		var S := StreetProps.name_sign(name, 3.0)
		var y: float = platform_y(c) + 2.1
		for side: float in [1.0, -1.0]:
			var v := Vector2(-u.y, u.x) * side
			var t := Transform3D(Basis(Vector3(u.x, 0, u.y) * side, Vector3.UP, Vector3(v.x, 0, v.y)), Vector3(c.x, y, c.y))
			tri(SOLID, Color("#e8e8e0"), Array(MeshKit.xf(S.Board, t)))
			tri(SOLID, Color("#1c1e20"), Array(MeshKit.xf(S.Text, t)))
		for s: float in [-1.0, 1.0]:  # the posts
			var p: Vector2 = c + u * s * (S.w / 2 - .1)
			tri(SOLID, Color("#8a9094"), Array(MeshKit.xf(MeshKit.box(-.04, .04, 0, 2.1 + S.h, -.04, .04), Transform3D(Basis(), Vector3(p.x, platform_y(p), p.y)))))
			block(p, p, .1)
