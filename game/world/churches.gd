# Churches and the walls round their churchyards (#120, Experiment). OSM gives the outline and the name; what the church looks like is KNOWN where a
# source says so, else a default by name and place. Each part of the outline (nave, chancel, transept, apse) is a volume with its own walls and
# roof, so no roof is wider than what it covers. All choices are by place, nothing is drawn from the random streams.
extends RefCounted

const SOLID := WorldGenerator.SOLID
const ROOF := WorldGenerator.ROOF
const DARK := Color("#2a2624")
const SHEET := Color(.17, .18, .2, .5)  # alpha .5: sheet metal (world.gdshader)
const GLASS := Color("#2c3846")

# wall, cls: the facade; eaves: wall height; steep: rise per metre of half width; tower: its height, 0 for none; win: [width, height, metres between]
const STYLES := {
	medieval = {wall = "#e9e5da", cls = "plaster", eaves = 5.6, steep = 1.25, roof = Color("#4a3b34"), tower = 17.0, cap = "pyramid", win = [.9, 1.9, 5.0]},
	stone = {wall = "#e6e0d0", cls = "plaster", eaves = 8.0, steep = .8, roof = SHEET, tower = 24.0, cap = "lantern", win = [1.5, 4.2, 5.2]},
	brick = {wall = "#8f4a38", cls = "brick", eaves = 7.5, steep = 1.1, roof = Color("#34363a"), tower = 25.0, cap = "spire", win = [1.2, 4.0, 4.6]},
	wood = {wall = "#dcc98e", cls = "wood", eaves = 6.2, steep = .9, roof = SHEET, tower = 20.0, cap = "spire", win = [1.2, 3.2, 4.4]},
	logs = {wall = "#8a3a30", cls = "wood", eaves = 4.4, steep = 1.3, roof = Color("#3c322c"), tower = 0.0, cap = "", win = [1.0, 1.5, 4.0]},
	free = {wall = "", cls = "", eaves = 4.6, steep = .45, roof = Color("#3a3c40"), tower = 0.0, cap = "", win = [.8, 2.6, 2.6]},
}
# name in OSM -> its style and what differs from it. Facts, read as search extracts only: Moheda (12th century, west tower raised 1914, a separate bell
# tower: digitaltmuseum.se 021016648615), Vrigstad (stone, 1865-66 by F W Scholander, tower to the north: savsjo.se, bygdeband.se), Jokkmokk new (wood,
# 1889, a side tower, hipped green sheet-metal roof: kringla.nu raa/bbr/21400000441969) and old (a long octagon of red logs under a high hipped shingle
# roof: kringla.nu raa/bbra/21300000003890). Our guesses: Vrigstad's white plaster and spire, the new Jokkmokk church's colour, every measure.
const KNOWN := {
	"moheda kyrka": {style = "medieval"},
	"vrigstad kyrka": {style = "stone", cap = "spire", west = Vector2(0, -1)},
	"jokkmokks nya kyrka": {style = "wood", roof = Color(.28, .42, .34, .5), hip = true, tower_at = Vector2(167.4, 85.7)},  # the outline's own corner tower
	"jokkmokks gamla kyrka": {style = "logs"},
}
# free churches by the names they go by; anything else is the Church of Sweden's
const FREE := "mission|pingst|filadelfia|equmenia|betel|betania|elim|saron|sion|ebeneser|baptist|frikyrk|frälsningsarm|adventkyrk|evangelisk|korskyrk|rikets sal"
const FREE_WALLS := [["#c8b070", "brick"], ["#8c5040", "brick"], ["#dcd8cc", "plaster"], ["#e2ded2", "wood"]]
const YARD_REACH := 110.0  # a graveyard this near a Church of Sweden church is its churchyard, and walled
const WALL_H := 1.05

var g: WorldGenerator
var at := {}  # index in D.b -> {name, style...} of every church
var built := []  # {name, free, style, bays, c}: for the churchyards and the tests
var swallowed := []  # OSM bell towers that are a church's own tower: not drawn as a free-standing one (_landmarks)
var gates := []  # [point, half width]
var walls := []  # [a, b] of each two-metre section
var wall_m := 0.0
var graves := []  # [place, yaw, row direction, shape, gravel plot] of each
var _kept := {}


func _init(gen: WorldGenerator, D: Dictionary) -> void:
	g = gen
	var north: bool = Region.of(String(D.get("area", {}).get("name", "")).to_lower()) == "norrbotten_inland"
	for i in D.b.size():
		var poly := WorldGenerator.pts(D.b[i][1])
		var name := ""
		for q in D.poi:
			if q[0] == "place_of_worship" and WorldGenerator.in_poly(Vector2(q[2], q[3]), poly): name = q[1]
		if name == "" and D.b[i][0] != "church": continue
		var c := WorldGenerator._centre(poly)
		var free: bool = Array(FREE.split("|")).any(func(w: String) -> bool: return name.to_lower().contains(w))
		var known: Dictionary = KNOWN.get(name.to_lower(), {})
		var k := WorldGenerator._hash(c.x, c.y, 130)
		var style: String = "free" if free else known.get("style", "wood" if north else "medieval" if k < .45 else "stone" if k < .75 else "brick")
		var s: Dictionary = STYLES[style].duplicate()
		s.merge(known, true)
		s.style = style
		s.name = name
		s.free = free
		if free:
			var w: Array = FREE_WALLS[int(k * FREE_WALLS.size())]
			s.wall = w[0]
			s.cls = w[1]
		at[i] = s


# The generator still builds a church as the plain house it was, so its random stream and everything placed after it stay as they are; what that drew
# is taken away again, and the church drawn in its place.
func mark() -> void:
	_kept = {geo = {}, near = {}, chimneys = g.out.chimneys.size(), facades = g.facades.size(), wear = g.street_wear.verts.size()}
	for k in g.geo: _kept.geo[k] = g.geo[k][0].size()
	for k in g.near_geo: _kept.near[k] = g.near_geo[k][0].size()


func replace(i: int, poly: PackedVector2Array, floor_y: float, low: float) -> void:
	for k in g.geo: for a in g.geo[k]: a.resize(_kept.geo.get(k, 0))
	for k in g.near_geo: for a in g.near_geo[k]: a.resize(_kept.near.get(k, 0))
	g.out.chimneys.resize(_kept.chimneys)
	g.facades.resize(_kept.facades)
	g.street_wear.verts.resize(_kept.wear)
	g.street_wear.cols.resize(_kept.wear)
	_draw(at[i], poly, floor_y, low)


func _draw(s: Dictionary, poly: PackedVector2Array, by: float, low: float) -> void:
	var o := g._obb(poly)
	var u: Vector2 = o[1]
	if u.dot(s.get("west", Vector2(-1, 0))) < 0: u = -u  # +u towards the tower's end
	var v := Vector2(-u.y, u.x)
	var F := {o = o[0], u = u, v = v, by = by, low = low - by, s = s, col = Color(s.wall), cls = WorldGenerator.CLS[s.cls]}
	if s.style == "logs": F.col.a = .5  # world.gdshader: horizontal boards
	var loc := PackedVector2Array()
	for q in poly: loc.append(Vector2((q - o[0]).dot(u), (q - o[0]).dot(v)))
	var bays := _bays(loc)
	built.append({name = s.name, free = s.free, style = s.style, bays = bays, c = o[0], u = u, loc = loc})
	if s.style == "logs":
		_tent(F, loc, o[2], o[3])
		_door(F, Vector2(o[2], 0), Vector2(1, 0), 1.0, 2.3)
		return
	var nave := 0  # the longest part
	for i in bays.size(): if bays[i][1] - bays[i][0] > bays[nave][1] - bays[nave][0]: nave = i
	var wide: float = bays[nave][3] - bays[nave][2]
	var ridge: float = s.eaves + minf(wide / 2 * s.steep, 9.0)
	if s.tower > 0.0:
		var hw := clampf(wide * .3, 2.4, 3.6)
		var c := Vector2(bays[-1][1] - hw + .4, (bays[-1][4] + bays[-1][5]) / 2)
		var own := false
		for t in g.bell_nodes:  # OSM has the tower itself, against the end wall
			var q := Vector2(t[1], t[2])
			if t[0] == "bell_tower" and _away(q, poly) < 6.0:
				swallowed.append(t)
				own = true
				hw = 3.6
				c = Vector2(bays[-1][1] + hw - .3, c.y)
		if s.has("tower_at"): c = Vector2((s.tower_at - o[0]).dot(u), (s.tower_at - o[0]).dot(v)); hw = 3.1
		elif not own and nave < bays.size() - 1 and bays[-1][5] - bays[-1][4] < wide * .6:  # the outline's narrow end is the tower
			hw = minf((bays[-1][5] - bays[-1][4]) / 2, 4.4)
			c.x = bays[-1][1] - hw
			bays.remove_at(bays.size() - 1)
		_tower(F, c, hw, maxf(s.tower, ridge + 3.0))
		built[-1].tower = _w(F, c)
		if not s.has("tower_at"): F.front = Vector2(c.y - hw, c.y + hw)
	for i in bays.size():
		var b: Array = bays[i]
		var w := maxf(b[3] - b[2], b[5] - b[4])
		var eaves: float = s.eaves * (.8 if w < wide * .85 else 1.0)
		F.hidden = [Vector2(bays[i - 1][4], bays[i - 1][5]) if i > 0 else Vector2.ZERO, Vector2(bays[i + 1][2], bays[i + 1][3]) if i < bays.size() - 1 else F.get("front", Vector2.ZERO)]
		var across: bool = i != nave and w > wide + 2.0 and w > 1.3 * (b[1] - b[0])
		if across:  # a transept: its ridge runs across, and the nave goes on through it
			_volume(F, [b[2], b[3], -b[1], -b[0], -b[1], -b[0]], s.eaves, true, false, false)
			if i > 0 and i < bays.size() - 1: _volume(F, [b[0], b[1], bays[nave][2], bays[nave][3], bays[nave][2], bays[nave][3]], s.eaves, false, false, false, false)
		else: _volume(F, b, eaves, false, s.get("hip", false) and i == 0, s.get("hip", false) and i == bays.size() - 1)
	if s.free:  # a cross and the door on the end nearer a road
		var ends := [Vector2(bays[0][0], (bays[0][2] + bays[0][3]) / 2), Vector2(bays[-1][1], (bays[-1][4] + bays[-1][5]) / 2)]
		var e: int = 0 if _road_dist(_w(F, ends[0])) < _road_dist(_w(F, ends[1])) else 1
		var n := Vector2(-1 if e == 0 else 1, 0)
		_door(F, ends[e], n, 1.1, 2.4)
		for r in [[-.09, .09, 0.0, 2.2], [-.65, .65, 1.35, 1.53]]: _panel(F, ends[e], n, r[0], r[1], 3.0 + r[2], 3.0 + r[3], .12, SOLID, Color("#2a2a2c"))


static func _span(p: PackedVector2Array, s: float) -> Vector2:  # the outline's extent across, at s along
	var r := Vector2(INF, -INF)
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		if (a.x < s) == (b.x < s): continue
		var t := a.y + (b.y - a.y) * (s - a.x) / (b.x - a.x)
		r = Vector2(minf(r.x, t), maxf(r.y, t))
	return r


# The outline cut across its long axis where its width changes: [from, to, side, side at from, side, side at to] each. Steps under .8 m and slivers under
# 1.2 m join a neighbour.
static func _bays(p: PackedVector2Array) -> Array:
	var cuts := []
	for q in p: cuts.append(q.x)
	cuts.sort()
	var res := []
	for i in cuts.size() - 1:
		if cuts[i + 1] - cuts[i] < .05: continue
		var a := _span(p, cuts[i] + .02)
		var b := _span(p, cuts[i + 1] - .02)
		res.append([cuts[i], cuts[i + 1], a.x, a.y, b.x, b.y])
	var i := 0
	while i < res.size() and res.size() > 1:
		if res[i][1] - res[i][0] >= 1.2: i += 1; continue
		var j := i + 1 if i == 0 or (i < res.size() - 1 and res[i + 1][1] - res[i + 1][0] > res[i - 1][1] - res[i - 1][0]) else i - 1
		if j > i: res[j][0] = res[i][0]
		else: res[j][1] = res[i][1]
		res.remove_at(i)
		i = 0
	for b in res:
		if absf(b[2] - b[4]) < .8 and absf(b[3] - b[5]) < .8:
			b[2] = (b[2] + b[4]) / 2; b[4] = b[2]
			b[3] = (b[3] + b[5]) / 2; b[5] = b[3]
	i = 0
	while i < res.size() - 1:
		var a: Array = res[i]
		var b: Array = res[i + 1]
		if a[2] == a[4] and b[2] == b[4] and a[3] == a[5] and b[3] == b[5] and absf(a[2] - b[2]) < .8 and absf(a[3] - b[3]) < .8:
			var big: Array = a if a[1] - a[0] > b[1] - b[0] else b
			res[i] = [a[0], b[1], big[2], big[3], big[4], big[5]]
			res.remove_at(i + 1)
		else: i += 1
	return res


func _w(F: Dictionary, q: Vector2) -> Vector2: return F.o + F.u * q.x + F.v * q.y


func _p(F: Dictionary, q: Vector2, y: float) -> Vector3:
	var w := _w(F, q)
	return Vector3(w.x, F.by + y, w.y)


# Walls and a gable or hipped roof over one bay; turned: the bay is given across the long axis (a transept)
func _volume(F: Dictionary, b: Array, eaves: float, turned: bool, hip0: bool, hip1: bool, walls := true) -> void:
	var s: Dictionary = F.s
	var L := func(a: float, t: float) -> Vector2: return Vector2(-t, a) if turned else Vector2(a, t)
	var m := [(b[2] + b[3]) / 2, (b[4] + b[5]) / 2]
	var h := [(b[3] - b[2]) / 2, (b[5] - b[4]) / 2]
	var steep: float = minf(s.steep, 9.0 / maxf(h[0], h[1]))
	var len: float = b[1] - b[0]
	var ov := .35
	var out := [b[0] - (ov if hip0 else .25), b[1] + (ov if hip1 else .25)]
	var top := [b[0] + minf(h[0], len / 2) if hip0 else out[0], b[1] - minf(h[1], len / 2) if hip1 else out[1]]
	var P := func(a: float, t: float, y: float) -> Vector3: return _p(F, L.call(a, t), y)
	var eave := func(e: int, sd: int) -> Vector3: return P.call(out[e], m[e] + sd * (h[e] + ov), eaves - ov * steep)
	var peak := func(e: int) -> Vector3: return P.call(top[e], m[e], eaves + h[e] * steep)
	for sd in [-1, 1]:
		g.quad(ROOF, s.roof, eave.call(0, sd), eave.call(1, sd), peak.call(1), peak.call(0))
		if not walls: continue
		var q0: Vector2 = L.call(b[0], m[0] + sd * h[0])
		var q1: Vector2 = L.call(b[1], m[1] + sd * h[1])
		_wall(F, q0, q1, eaves)
		var n: Vector2 = (q1 - q0).orthogonal().normalized()
		if n.dot(L.call(0, sd)) < 0: n = -n
		var win: Array = s.win
		var wh: float = minf(win[1], eaves - 2.0)
		var cnt := int((q0.distance_to(q1) + .5) / win[2])
		for i in cnt: _window(F, q0.lerp(q1, (i + .5) / cnt), n, win[0], (eaves - wh) * (.7 if s.style == "medieval" else .5), wh)
	for e in 2:
		var hipped: bool = [hip0, hip1][e]
		if hipped: g.tri(ROOF, s.roof, [eave.call(e, -1), eave.call(e, 1), peak.call(e)])
		if not walls: continue
		_wall(F, L.call(b[e], m[e] - h[e]), L.call(b[e], m[e] + h[e]), eaves)
		if not turned:  # the end wall: one window in the middle, or one each side of it, where no tower, part or door is in the way
			var wh: float = minf(s.win[1], eaves - 2.0)
			for t in ([0.0] if h[e] < 4.0 and not s.free else [-.62 * h[e], .62 * h[e]]):
				var y: float = m[e] + t
				if y + s.win[0] / 2 + .2 > F.hidden[e].x and y - s.win[0] / 2 - .2 < F.hidden[e].y: continue
				_window(F, Vector2(b[e], y), Vector2(1 if e else -1, 0), s.win[0], (eaves - wh) * .5, wh)
		if hipped: continue
		g.tri(F.cls, F.col, [P.call(b[e], m[e] - h[e], eaves), P.call(b[e], m[e] + h[e], eaves), P.call(b[e], m[e], eaves + h[e] * steep)])
		if turned and h[e] > 2.0: _window(F, L.call(b[e], m[e]), L.call(1 if e else -1, 0), s.win[0] * 1.3, 2.0, minf(s.win[1], eaves - 2.2))
		if F.cls != WorldGenerator.PLASTER: for sd in [-1, 1]:  # barge boards
			var r0: Vector3 = eave.call(e, sd)
			var r1: Vector3 = peak.call(e)
			g.quad(SOLID, Color("#e8e4da"), r0, r1, r1 - Vector3(0, .2, 0), r0 - Vector3(0, .2, 0))


func _wall(F: Dictionary, a: Vector2, b: Vector2, y1: float) -> void:
	g.quad(SOLID, F.col.lerp(Color("#6a6862"), .75), _p(F, a, F.low), _p(F, b, F.low), _p(F, b, .35), _p(F, a, .35))
	g.quad(F.cls, F.col, _p(F, a, .35), _p(F, b, .35), _p(F, b, y1), _p(F, a, y1))


# a convex outline under one hipped roof: every wall leans in to the nearest part of the ridge
func _tent(F: Dictionary, loc: PackedVector2Array, hl: float, hw: float) -> void:
	var s: Dictionary = F.s
	var rl := maxf(hl - hw, 0.0)
	var mid := Vector2.ZERO
	for i in loc.size():
		var a := loc[i]
		var b := loc[(i + 1) % loc.size()]
		_wall(F, a, b, s.eaves)
		var ra := Vector2(clampf(a.x, -rl, rl), 0)
		var rb := Vector2(clampf(b.x, -rl, rl), 0)
		var y0: float = s.eaves - .4
		g.quad(ROOF, s.roof, _p(F, a + (a - mid).normalized() * .5, y0), _p(F, b + (b - mid).normalized() * .5, y0), _p(F, rb, s.eaves + hw * s.steep), _p(F, ra, s.eaves + hw * s.steep))
		var n := (b - a).orthogonal().normalized()
		if n.dot((a + b) / 2) < 0: n = -n
		if n.x < .9: _window(F, (a + b) / 2, n, s.win[0], 1.6, s.win[1])


func _panel(F: Dictionary, q: Vector2, n: Vector2, x0: float, x1: float, y0: float, y1: float, off: float, cls: int, col: Color) -> void:
	var t := n.orthogonal()
	g.quad(cls, col, _p(F, q + t * x0 + n * off, y0), _p(F, q + t * x1 + n * off, y0), _p(F, q + t * x1 + n * off, y1), _p(F, q + t * x0 + n * off, y1))


func _arch(F: Dictionary, q: Vector2, n: Vector2, hw: float, y0: float, y1: float, off: float, col: Color) -> void:  # y1: the arch's top
	_panel(F, q, n, -hw, hw, y0, y1 - hw, off, SOLID, col)
	var t := n.orthogonal()
	for i in 6:
		var a0 := PI * i / 6
		var a1 := PI * (i + 1) / 6
		g.tri(SOLID, col, [_p(F, q + n * off, y1 - hw), _p(F, q + n * off + t * cos(a0) * hw, y1 - hw + sin(a0) * hw), _p(F, q + n * off + t * cos(a1) * hw, y1 - hw + sin(a1) * hw)])


func _window(F: Dictionary, q: Vector2, n: Vector2, w: float, y: float, h: float) -> void:
	var frame := Color("#f0ece2") if F.cls != WorldGenerator.PLASTER else Color("#b9b3a4")
	if F.s.free:  # a plain tall one
		_panel(F, q, n, -w / 2 - .08, w / 2 + .08, y - .08, y + h + .08, .03, SOLID, frame)
		_panel(F, q, n, -w / 2, w / 2, y, y + h, .05, SOLID, GLASS)
	else:
		_arch(F, q, n, w / 2 + .12, y - .12, y + h + .12, .03, frame)
		_arch(F, q, n, w / 2, y, y + h, .05, GLASS)
		_panel(F, q, n, -.03, .03, y, y + h, .07, SOLID, frame)
	for i in range(1, int(h / .8) + 1): _panel(F, q, n, -w / 2, w / 2, y + i * h / (int(h / .8) + 1) - .025, y + i * h / (int(h / .8) + 1) + .025, .07, SOLID, frame)


func _door(F: Dictionary, q: Vector2, n: Vector2, hw: float, h: float) -> void:
	if F.s.free: _panel(F, q, n, -hw, hw, F.low, h, .06, SOLID, Color("#4a3426"))
	else:
		_arch(F, q, n, hw + .25, F.low, h + .8, .05, F.col.darkened(.25))
		_arch(F, q, n, hw, F.low, h + .55, .08, Color("#3c2a20"))
	_panel(F, q, n, -.02, .02, 0, h, .1, SOLID, Color("#1c1410"))


func _tower(F: Dictionary, c: Vector2, w: float, h: float) -> void:
	var s: Dictionary = F.s
	var cs := [Vector2(-w, -w), Vector2(w, -w), Vector2(w, w), Vector2(-w, w)]
	for i in 4:
		_wall(F, c + cs[i], c + cs[(i + 1) % 4], h)
		g.block(_w(F, c + cs[i]), _w(F, c + cs[(i + 1) % 4]), .15)
		var n: Vector2 = ((cs[i] + cs[(i + 1) % 4]) / 2).normalized()
		for x in [-.75, .75]: _arch(F, c + n * w + n.orthogonal() * x * w * .55, n, w * .2, h - 3.2, h - .9, .05, DARK)  # the bells' openings
		_window(F, c + n * w, n, s.win[0], h * .36, minf(s.win[1], 2.4))
	_door(F, c + Vector2(w, 0), Vector2(1, 0), 1.0, 2.5)
	var roof := func(rings: Array, col: Color, cls: int) -> void:  # square rings [half width, height], bottom to top
		for k in rings.size() - 1:
			for i in 4:
				var a: Vector2 = cs[i] / w
				var b: Vector2 = cs[(i + 1) % 4] / w
				g.quad(cls, col, _p(F, c + a * rings[k][0], rings[k][1]), _p(F, c + b * rings[k][0], rings[k][1]), _p(F, c + b * rings[k + 1][0], rings[k + 1][1]), _p(F, c + a * rings[k + 1][0], rings[k + 1][1]))
	var tip := h
	match s.cap:
		"pyramid":
			tip = h + w * 1.7
			roof.call([[w + .35, h - .1], [0.0, tip]], s.roof, ROOF)
		"spire":
			tip = h + w * 4.2
			roof.call([[w + .3, h - .1], [w * .55, h + w * .7], [0.0, tip]], s.roof, ROOF)
		"lantern":
			tip = h + w * 2.6
			roof.call([[w + .35, h - .1], [w * .9, h + w * .35], [w * .45, h + w * .7]], s.roof, ROOF)
			roof.call([[w * .38, h + w * .7], [w * .38, h + w * 1.4]], F.col, F.cls)
			roof.call([[w * .5, h + w * 1.38], [0.0, tip]], s.roof, ROOF)
	for r in [[.05, 0.0, 1.5], [.45, .85, .97]]: _panel(F, c, Vector2(1, 0), -r[0], r[0], tip - .1 + r[1], tip - .1 + r[2], 0.0, SOLID, Color("#c8a24a"))


func _away(q: Vector2, poly: PackedVector2Array) -> float:
	if WorldGenerator.in_poly(q, poly): return 0.0
	var d := INF
	for i in poly.size(): d = minf(d, WorldGenerator.seg_dist(q, poly[i], poly[(i + 1) % poly.size()]))
	return d


func _on_street(q: Vector2, m: float) -> bool:  # a car road or its sidewalk; a path only makes a gate
	for s in g.seg_grid.get(Vector2i((q / WorldGenerator.CELL).floor()), []):
		if WorldGenerator.CARS.has(s[2]) and WorldGenerator.seg_dist(q, s[0], s[1]) < g.seg_w(s) / 2 + s[4] + m: return true
	return false


func _road_dist(q: Vector2) -> float:
	var d := INF
	for r in g.drive_ways: for i in r[1].size() - 1: d = minf(d, WorldGenerator.seg_dist(q, r[1][i], r[1][i + 1]))
	return d


# ---------- the churchyard: a wall of dressed field stone along its edge, drawn in where a street takes the edge, an iron gate where a way goes in ----------
func yards() -> void:
	_walls()
	_graves()


func _walls() -> void:
	var posts := []
	var leaves := []  # [hinge, direction, width]
	for poly: PackedVector2Array in g.graveyards:
		if not built.any(func(b: Dictionary) -> bool: return not b.free and _away(b.c, poly) < YARD_REACH): continue
		var line := PackedVector2Array()
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			if a.distance_to(b) < .1: continue
			var n := (b - a).orthogonal().normalized()
			if not WorldGenerator.in_poly((a + b) / 2 + n * .3, poly): n = -n
			var k := maxi(1, roundi(a.distance_to(b) / 2.0))
			for j in k:
				var q := a.lerp(b, float(j) / k)
				for t in 20:
					if not _on_street(q, .8) and not g._in_sight(q): break
					q += n * .5
				line.append(q)
		if line.size() < 4: continue
		line.append(line[0])
		var far := PackedFloat32Array([0.0])
		for i in line.size() - 1: far.append(far[-1] + line[i].distance_to(line[i + 1]))
		var along := func(s: float) -> Vector2:
			var i := clampi(far.bsearch(s) - 1, 0, line.size() - 2)
			return line[i].lerp(line[i + 1], (s - far[i]) / maxf(far[i + 1] - far[i], .001))
		var open := []  # [along, half width]
		for i in line.size() - 1:
			for c in g._cells(Rect2(line[i], Vector2.ZERO).expand(line[i + 1]).grow(.5)):
				for sg in g.seg_grid.get(c, []):
					var x = Geometry2D.segment_intersects_segment(line[i], line[i + 1], sg[0], sg[1])
					if x == null: continue
					var slant := maxf(absf((line[i + 1] - line[i]).normalized().cross((sg[1] - sg[0]).normalized())), .4)
					var s: float = far[i] + line[i].distance_to(x)
					var hw := maxf((g.seg_w(sg) / 2 + .4) / slant, 1.1)
					if not open.any(func(o: Array) -> bool: return absf(o[0] - s) < o[1] + hw + 3.0): open.append([s, hw])
		if open.is_empty():  # no mapped way in: a gate at the point nearest a road
			var best := [INF, 0.0]
			for i in line.size() - 1:
				var d := _road_dist(line[i])
				if d < best[0]: best = [d, far[i]]
			open.append([best[1], 1.1])
		open.sort()
		for i in open.size():
			var o: Array = open[i]
			var ends := [along.call(fposmod(o[0] - o[1], far[-1])), along.call(fposmod(o[0] + o[1], far[-1]))]
			var d: Vector2 = (ends[1] - ends[0]).normalized()
			var n := d.orthogonal()
			if not WorldGenerator.in_poly((ends[0] + ends[1]) / 2 + n * 1.5, poly): n = -n
			gates.append([(ends[0] + ends[1]) / 2, o[1]])
			for e in 2:
				posts.append(ends[e])
				g.block(ends[e], ends[e], .25)
				var dir: Vector2 = d * (.7 if e == 0 else -.7) + n  # half open, inwards
				leaves.append([ends[e], dir.normalized(), ends[0].distance_to(ends[1]) / 2 - .1])
			var from: float = o[0] + o[1]
			var to: float = open[i + 1][0] - open[i + 1][1] if i + 1 < open.size() else far[-1] + open[0][0] - open[0][1]
			var k := maxi(1, roundi((to - from) / 2.0))
			for j in k:
				if to - from < .3: break
				var a: Vector2 = along.call(fposmod(from + (to - from) * j / k, far[-1]))
				var b: Vector2 = along.call(fposmod(from + (to - from) * (j + 1) / k, far[-1]))
				var m := (a + b) / 2
				if a.distance_to(b) < .2 or a.distance_to(b) > 5.0 or g.near_building(m.x, m.y, .6) or g._wet(m.x, m.y) or _on_street(m, .2) or g._in_sight(m) or g._on_way(a, b, .35): continue
				walls.append([a, b])
				g.block(a, b, .35)
				wall_m += a.distance_to(b)
	var tint := func(it: Array, k: int) -> Color: return WorldGenerator._offset_l(Color(["#85847c", "#77766f", "#908d84"][int(WorldGenerator._hash(it[0].x, it[0].y, k) * 3)]), (WorldGenerator._hash(it[0].x, it[0].y, k + 1) - .5) * .06)
	var place := func(it: Array, i: int) -> Transform3D:
		var a := g._on(it[0], 0)
		var b := g._on(it[1], 0)
		var n: Vector2 = (it[1] - it[0]).orthogonal().normalized() * (1 if i % 2 else -1)
		return Transform3D(Basis((b - a) / 2, Vector3.UP, Vector3(n.x, 0, n.y)), a)
	var parts := _masonry()
	for k in 3:
		g.inst(parts[k], walls, place, func(it: Array) -> Color: return tint.call(it, 134 + k * 2) if k else Color("#4c4b46"), SOLID, false).far = 260.0
	if posts.is_empty(): return
	var post := MeshKit.cbox(.5, 2.0, .5, Vector3(0, .6, 0))
	post.append_array(MeshKit.cbox(.62, .14, .62, Vector3(0, 1.67, 0)))
	g.inst(post, posts, func(q: Vector2, _i: int) -> Transform3D: return Transform3D(Basis(), Vector3(q.x, 0, q.y)), func(_q) -> Color: return Color("#a09c92"))
	var leaf := MeshKit.cbox(1, .05, .04, Vector3(.5, .2, 0))
	leaf.append_array(MeshKit.cbox(1, .05, .04, Vector3(.5, 1.15, 0)))
	for i in 9: leaf.append_array(MeshKit.cbox(.025, 1.3, .03, Vector3(.02 + i * .12, .78, 0)))
	g.inst(leaf, leaves, func(it: Array, _i: int) -> Transform3D:
		var d: Vector2 = it[1]
		var q: Vector2 = it[0] + d * .25
		return Transform3D(Basis(Vector3(d.x, 0, d.y) * it[2], Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(q.x, 0, q.y)), func(_it) -> Color: return Color("#1a1b1d")).far = 200.0


# ---------- graves ----------
# OSM has only the churchyard's edge, so where the rows run is our guess: quarters of four rows with a walk round each, rows across the nearest church's
# long axis (graves lie east-west), some quarters still lawn, some with kerbed gravel plots. No inscriptions. Clear of ways, walls, trees and the
# line from each gate to the church. The nearer the church the older: there stand taller stones, crosses and kerbed plots; further out, what the last
# fifty years put up, low plain stones and small ones lying in the grass. Graves given back leave gaps.
const GRAVE := 1.9  # metres between stones in a row
const ROW := 3.4
const QUARTER := Vector2(16.4, 17.6)  # along the axis (four rows and a walk), along the rows (eight stones and a walk)

func _graves() -> void:
	for poly: PackedVector2Array in g.graveyards:
		var u: Vector2 = g._obb(poly)[1]
		var mid := WorldGenerator._centre(poly)
		var near := YARD_REACH
		for b in built:
			var d := _away(b.c, poly)
			if not b.free and d < near: near = d; u = b.u; mid = b.c
		var v := u.orthogonal()
		var r := Rect2(Vector2((poly[0] - mid).dot(u), (poly[0] - mid).dot(v)), Vector2.ZERO)
		for q in poly: r = r.expand(Vector2((q - mid).dot(u), (q - mid).dot(v)))
		for qi in range(floori(r.position.x / QUARTER.x), ceili(r.end.x / QUARTER.x)):
			for qj in range(floori(r.position.y / QUARTER.y), ceili(r.end.y / QUARTER.y)):
				var o := mid + u * (qi * QUARTER.x) + v * (qj * QUARTER.y)
				var kind := WorldGenerator._hash(roundf(o.x), roundf(o.y), 140)
				if kind < .35: continue  # lawn
				var old := (o + u * QUARTER.x / 2 + v * QUARTER.y / 2).distance_to(mid) < 22.0 + 30.0 * WorldGenerator._hash(roundf(o.x), roundf(o.y), 147)
				for row in 4:
					for n in 8:
						var q := o + u * (2.0 + row * ROW) + v * (2.0 + n * GRAVE)
						if WorldGenerator._hash(q.x, q.y, 141) < (.5 if old else .4) or not _grave_fits(q, poly): continue
						var k := WorldGenerator._hash(q.x, q.y, 142)
						var shape := (0 if k < .4 else 1 if k < .75 else 2 if k < .92 else 3) if old else (0 if k < .65 else 1 if k < .78 else 4)
						graves.append([q, atan2(u.x, u.y), v, shape, old and kind > .8])
	var place := func(it: Array, _i: int) -> Transform3D:
		var k := .85 + .3 * WorldGenerator._hash(it[0].x, it[0].y, 143)
		return Transform3D((Basis(Vector3.UP, it[1]) * Basis(Vector3.RIGHT, (WorldGenerator._hash(it[0].x, it[0].y, 144) - .5) * .07)).scaled(Vector3(k, k, k)), Vector3(it[0].x, 0, it[0].y))
	var stone := func(it: Array) -> Color: return WorldGenerator._offset_l(Color(["#7d7c78", "#94918a", "#4a4a4c", "#2e2f32", "#7c5a52"][int(WorldGenerator._hash(it[0].x, it[0].y, 145) * 5)]), (WorldGenerator._hash(it[0].x, it[0].y, 146) - .5) * .08)  # grey, black and red granite
	for shape in 5: _far(g.inst(_stone(shape), graves.filter(func(it: Array) -> bool: return it[3] == shape), place, stone))
	var plots := graves.filter(func(it: Array) -> bool: return it[4])
	var kerb := PackedVector3Array()  # the plot lies before the stone, 2.1 m long
	for b in [[-.8, .8, -.12, 0.0], [-.8, .8, 2.0, 2.12], [-.8, -.68, 0.0, 2.0], [.68, .8, 0.0, 2.0]]: kerb.append_array(MeshKit.box(b[0], b[1], -.1, .13, b[2], b[3]))
	var flat := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[1]), Vector3(it[0].x, 0, it[0].y))
	_far(g.inst(kerb, plots, flat, func(_it) -> Color: return Color("#8b8982")))
	_far(g.inst(MeshKit.box(-.68, .68, -.1, .07, 0, 2.0), plots, flat, func(_it) -> Color: return Color("#a39b8c"), WorldGenerator.GRAVEL))
	for it in graves: if it[3] != 4: g.block(it[0] - it[2] * .3, it[0] + it[2] * .3, .15)


static func _far(group: Dictionary) -> void:
	if group.is_empty(): return
	group.far = 130.0
	group.tile = 64.0


func _grave_fits(q: Vector2, poly: PackedVector2Array) -> bool:
	if not WorldGenerator.in_poly(q, poly) or _on_street(q, 3.0) or g._wet(q.x, q.y) or g._in_sight(q) or g.near_building(q.x, q.y, 2.0): return false
	for i in poly.size(): if WorldGenerator.seg_dist(q, poly[i], poly[(i + 1) % poly.size()]) < 2.0: return false
	for c in g._cells(Rect2(q, Vector2.ZERO).grow(3.0)):
		for s in g.seg_grid.get(c, []): if WorldGenerator.seg_dist(q, s[0], s[1]) < g.seg_w(s) / 2 + 1.3: return false
	for t in g.bell_nodes: if q.distance_to(Vector2(t[1], t[2])) < 5.0: return false
	for b in built:
		if b.has("tower") and q.distance_to(b.tower) < 7.0: return false
		if b.free: continue
		for gate in gates: if gate[0].distance_to(b.c) < 60.0 and WorldGenerator.seg_dist(q, gate[0], b.c) < 2.0: return false
	var cell := Vector2i((q / 8.0).floor())
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for t in g.tree_grid.get(cell + Vector2i(dx, dz), []): if q.distance_to(t[0]) < 1.2: return false
	return true


# A headstone standing across z, its face towards +z: 0 a low wide slab, 1 a round top, 2 a tall one with a point, 3 a cross, 4 a small one lying in the grass
static func _stone(shape: int) -> PackedVector3Array:
	if shape == 4: return MeshKit.box(-.27, .27, -.1, .07, -.2, .2)
	if shape == 3:
		var c := MeshKit.box(-.3, .3, -.1, .18, -.14, .14)
		c.append_array(MeshKit.box(-.05, .05, .18, .95, -.05, .05))
		c.append_array(MeshKit.box(-.24, .24, .64, .74, -.05, .05))
		return c
	var p: Array = [[Vector2(.33, .47), Vector2(.3, .52), Vector2(-.3, .52), Vector2(-.33, .47)],
		[Vector2(.27, .54), Vector2(.2, .66), Vector2(0, .72), Vector2(-.2, .66), Vector2(-.27, .54)],
		[Vector2(.22, .92), Vector2(0, 1.08), Vector2(-.22, .92)]][shape]
	var w: float = p[0].x
	p.push_front(Vector2(w, .08))
	p.push_back(Vector2(-w, .08))
	var out := MeshKit.box(-w - .07, w + .07, -.1, .1, -.17, .17)
	for i in p.size():
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % p.size()]
		for z in [-.08, .08]: if i > 0 and i < p.size() - 1: out.append_array([Vector3(p[0].x, p[0].y, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z)])
		out.append_array([Vector3(a.x, a.y, -.08), Vector3(b.x, b.y, -.08), Vector3(b.x, b.y, .08), Vector3(a.x, a.y, -.08), Vector3(b.x, b.y, .08), Vector3(a.x, a.y, .08)])
	return out


# two metres (x 0..2) of wall: the dark joints' core, and its rough stones in two shades
static func _masonry() -> Array:
	var res := [MeshKit.box(0, 2, -.5, WALL_H - .15, -.2, .2), PackedVector3Array(), PackedVector3Array()]
	var k := 0
	for course in [[-.4, .4, [-.08, .5, 1.15, 1.55, 2.08]], [.4, .74, [-.08, .3, .85, 1.2, 1.75, 2.08]], [.74, WALL_H, [-.08, .7, 1.05, 1.6, 2.08]]]:
		var xs: Array = course[2]
		for i in xs.size() - 1:
			k += 1
			var c := Vector3((xs[i] + xs[i + 1]) / 2, (course[0] + course[1]) / 2, 0)
			var h := Vector3((xs[i + 1] - xs[i]) / 2, (course[1] - course[0]) / 2, .33)
			var vs := []
			for q in [[-1, -1, -1], [1, -1, -1], [1, -1, 1], [-1, -1, 1], [-1, 1, -1], [1, 1, -1], [1, 1, 1], [-1, 1, 1]]:
				var n := vs.size()
				var rough := Vector3(WorldGenerator._hash(k, n, 131), WorldGenerator._hash(k, n, 132), WorldGenerator._hash(k, n, 133)) * Vector3(.13, .1, .12)
				vs.append(c + Vector3(q[0], q[1], q[2]) * (h - rough))
			res[1 + int(WorldGenerator._hash(k, 1, 134) * 2)].append_array(MeshKit.quads(vs, MeshKit.BOX_FACES))
	return res
