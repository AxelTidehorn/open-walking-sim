class_name Yule
# Christmas lights (build 47, Experiment): candle arches and paper stars in the windows, and strings of bulbs outside along eaves, picket fences,
# light trees and a reindeer. Every household decides for itself (mood): many have nothing outside, some a little, a few have gone all in.
# Everything is picked by hash of the house, so no random stream moves. World.gdshader shows it by g_yule (Atmosphere.yule): each house puts its
# lights up and takes them down on its own day, and some switch them off for the night. Our guesses: all the shares and dates.
const BULBS := 5  # in one length of string (world.gdshader the same)
const LENGTH := 1.5  # m of string between two hooks
const WARM := Color(1.0, .74, .38)
const COLD := Color(.8, .9, 1.0)
const FAR := 260.0
const WINDOW_FAR := 110.0
enum { NONE, LITTLE, MORE, ALL_IN }


static func mood(h: float) -> int: return NONE if h < .42 else LITTLE if h < .78 else MORE if h < .93 else ALL_IN


static func draw(g: WorldGenerator) -> void:
	var strings := []  # [transform of a string 1 m long along z, colour]
	var arches := []
	var stars := []
	var flares := []
	var mid := {}
	var taken := {}  # 1 m cells with a trunk, a pole or a garden thing in them
	for w in g.out.walls: if w[0] == w[1]: taken[Vector2i(w[0].floor())] = true
	YuleTown.draw(g, strings, taken)
	var homes := {}  # house -> its eaves
	for e in g.eaves:
		if g.solid_kind[e.si] == "house": homes.get_or_add(e.si, []).append(e)
	for si in g.yard: if g.solid_kind[si] == "house": homes.get_or_add(si, [])  # one without gutters has its lights elsewhere
	var flare_at := {}  # house -> its number: a pair of flares by its first door
	var fences := {}
	for f in g.plot_fence: if f[4] > 0.0: fences.get_or_add(f[2], []).append(f)
	for si: int in homes:
		var c := _middle(g.out.solids[si])
		mid[si] = c
		var how := mood(_h(c, 800))
		if how == NONE: continue
		var a := _h(c, 801)
		var tone := _h(c, 802)
		var many := tone > (.55 if how == ALL_IN else .92)
		var col := WARM if tone < .78 or many else COLD
		col.a = a * .99 + float(many)  # over 1: bulbs in many colours
		var road: Vector2 = g.yard[si][1] if g.yard.has(si) else c + Vector2.DOWN * 10.0
		var pick := _h(c, 803)
		var front: Array = homes[si].duplicate()
		front.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.n.dot(road - c) > q.n.dot(road - c))
		for e in front if how >= MORE else front.slice(0, 1) if pick < .5 or (pick >= .8 and not fences.has(si)) else []: _eave(g, strings, e, col, how == ALL_IN)
		if how == ALL_IN or (how == MORE and pick < .4) or (how == LITTLE and pick >= .8):
			for f in fences.get(si, []): _run(strings, _over(g, f[0], f[4] + .03), _over(g, f[1], f[4] + .03), col)
		if how == ALL_IN or (how == MORE and pick >= .4) or (how == LITTLE and pick < .8 and (pick >= .5 or homes[si].is_empty())):
			var spot: Variant = _spot(g, si, c, road, 0, taken)
			if spot != null:
				_tree(strings, _over(g, spot, 0.0), 1.8 + 1.2 * a, col)
				_glow(g, _over(g, spot, 1.0), col)
		if how == ALL_IN or (how == MORE and pick > .7) or (how == LITTLE and pick > .72 and pick < .8): YuleTown.garden_tree(g, strings, si, col)
		if how >= MORE and _h(c, 821) < .5: flare_at[si] = a * .99
		if how == ALL_IN:
			var spot: Variant = _spot(g, si, c, road, 3, taken)
			if spot != null:
				_reindeer(strings, Transform3D(Basis(Vector3.UP, TAU * _h(spot, 804)), _over(g, spot, 0.0)), Color(WARM, a * .99))
				_glow(g, _over(g, spot, .8), Color(WARM, a * .99))
	for si: int in flare_at:
		if not g.fronts.has(si): continue
		var door: Array = g.fronts[si]
		for s in [-1, 1]:
			var q: Vector2 = door[0] + door[1] * 2.4 + door[1].orthogonal() * s * .95  # where the path ends, clear of the steps
			if g.near_building(q.x, q.y, .25) or g._near_car(q, .4) or taken.has(Vector2i(q.floor())): continue
			flares.append([Transform3D(Basis(), _over(g, q, 0.0)), Color(1, 1, 1, flare_at[si])])
			_glow(g, _over(g, q, .3), Color(WARM, flare_at[si]))
	for w in g.panes:  # [the middle of its sill, outward, whether one sees in, the floor above the ground]
		if g.solid_kind[w[4]] == "industrial": continue
		if not mid.has(w[4]): mid[w[4]] = _middle(g.out.solids[w[4]])
		var c: Vector2 = mid[w[4]]
		var at := Vector2(w[0].x, w[0].z)
		var home: bool = g.solid_kind[w[4]] == "house"
		var k := _h(c if home else Vector2(roundf(at.x / 9.0), roundf(at.y / 9.0) + w[3] * 31.0), 805)  # in a block of flats each flat for itself
		if k > .72: continue  # nothing in the windows here
		var what := _h(at, 806 + w[3])
		if what > .75: continue
		var n := Vector3(w[1].x, 0, w[1].y)
		var b := Basis(Vector3.UP.cross(n), Vector3.UP, n)
		var a := fposmod(k * 17.0, .99)
		if what < .5: arches.append([Transform3D(b if w[2] else b.scaled_local(Vector3(1, 1, .3)), w[0] + (n * -.1 if w[2] else n * .056)), Color(1, 1, 1, a)])
		else: stars.append([Transform3D(b if w[2] else b.scaled_local(Vector3(1, 1, .15)), w[0] + Vector3.UP * .92 + n * (-.12 if w[2] else .065)), Color([Color(1, .5, .2), Color(1, .3, .16), Color(1, .82, .55)][int(k * 41.0) % 3], a)])
	_put(g, _string(), strings, FAR, 128.0)
	_put(g, _arch(), arches, WINDOW_FAR, 64.0)
	_put(g, YuleTown.flare(), flares, WINDOW_FAR, 64.0)
	_put(g, _star(), stars, WINDOW_FAR, 64.0)


static func _h(p: Vector2, k: int) -> float: return WorldGenerator._hash(p.x, p.y, k)
static func _over(g: WorldGenerator, p: Vector2, y: float) -> Vector3: return Vector3(p.x, g.height(p.x, p.y) + y, p.y)


static func _middle(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for q in poly: c += q
	return c / poly.size()


static func _run(list: Array, a: Vector3, b: Vector3, col: Color, length := LENGTH) -> void:  # a string from a to b, straight between its hooks
	var n := maxi(1, roundi(a.distance_to(b) / length))
	if a.distance_to(b) < .05: return
	var z := (b - a) / n
	var x := (Vector3.RIGHT if absf(z.normalized().y) > .9 else Vector3.UP).cross(z).normalized()
	for i in n: list.append([Transform3D(Basis(x, z.normalized().cross(x), z), a + z * i), col])


static func _glow(g: WorldGenerator, p: Vector3, col: Color) -> void: g.out.glows.append([p, fposmod(col.a, 1.0), 11.0 if col.b > col.r else 10.0])  # it shines on the snow and the wall


static func _eave(g: WorldGenerator, list: Array, e: Dictionary, col: Color, icicles: bool) -> void:
	var n := Vector3(e.n.x, 0, e.n.y)
	var u := Vector3(e.u.x, 0, e.u.y)
	if g.near_building(e.c.x + n.x * .35, e.c.z + n.z * .35, 0.0): return  # wall to wall with the neighbour
	var lip: Vector3 = e.c + n * (e.o + .13) - Vector3(0, .08, 0)  # on the gutter's face
	_run(list, lip - u * e.hl, lip + u * e.hl, col)
	var m := maxi(1, roundi(e.hl * 2.0 / 4.0))
	for i in m: _glow(g, lip + u * e.hl * ((i + .5) * 2.0 / m - 1.0) + n * .3, col)
	if not icicles: return
	for i in int(e.hl * 2.0 / .5):
		var p: Vector3 = lip + u * (-e.hl + .25 + i * .5)
		_run(list, p, p - Vector3(0, .25 + .45 * WorldGenerator._hash(p.x, p.z, 807), 0), col)


static func _spot(g: WorldGenerator, si: int, c: Vector2, road: Vector2, salt: int, taken: Dictionary) -> Variant:  # open lawn on the plot, towards the road
	if not g.yard.has(si): return null
	var plot: PackedVector2Array = g.yard[si][0]
	for i in 12:
		var q := c.lerp(road, .3 + .5 * _h(c, 810 + salt * 20 + i)) + (road - c).orthogonal().normalized() * (_h(c, 811 + salt * 20 + i * 2) - .5) * 14.0
		if not WorldGenerator.in_poly(q, plot) or g.near_building(q.x, q.y, 1.6) or g.in_street(q, .8) or g._near_car(q, 1.0) or g._door_front(q, 1.0): continue
		var free := g.ground_kind(q.x, q.y) == "grass"
		for x in range(-1, 2): for z in range(-1, 2): free = free and not taken.has(Vector2i(q.floor()) + Vector2i(x, z))
		if not free: continue
		for x in range(-1, 2): for z in range(-1, 2): taken[Vector2i(q.floor()) + Vector2i(x, z)] = true
		return q
	return null


static func _tree(list: Array, foot: Vector3, tall: float, col: Color) -> void:  # a pole with strings down to a ring: a light tree
	for i in 9:
		var a := TAU * i / 9.0
		_run(list, foot + Vector3(0, tall, 0), foot + Vector3(cos(a), 0, sin(a)) * tall * .3 + Vector3(0, .12, 0), col, 1.1)


static func _reindeer(list: Array, t: Transform3D, col: Color) -> void:  # drawn in light, 1.4 m to the antlers
	for l in [[.0, .62, -.38, .0, .7, .36], [.0, .45, -.34, .0, .48, .3], [.0, .62, -.38, .0, .45, -.34],  # back, belly, rump
			[-.1, .5, -.34, -.1, .0, -.4], [.1, .5, -.34, .1, .0, -.3], [-.1, .5, .28, -.1, .0, .32], [.1, .5, .28, .1, .0, .22],  # legs
			[.0, .7, .36, .0, 1.02, .56], [.0, .48, .3, .0, .9, .58], [.0, 1.02, .52, .0, .92, .8],  # neck, head
			[.0, 1.02, .54, -.2, 1.4, .42], [.0, 1.02, .54, .2, 1.4, .42], [-.12, 1.24, .47, -.26, 1.3, .62], [.12, 1.24, .47, .26, 1.3, .62]]:
		_run(list, t * Vector3(l[0], l[1], l[2]), t * Vector3(l[3], l[4], l[5]), col)


# The meshes' colours: rgb a body's colour, alpha 0 the body, .5 lit in the instance's colour, 1 a bulb the shader keeps at least a pixel wide
static func _string() -> Array:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for i in BULBS: _part(v, c, MeshKit.xf(MeshKit.octahedron(), Transform3D(Basis.from_scale(Vector3.ONE * .05), Vector3(0, 0, (i + .5) / BULBS))), Color(1, 1, 1, 1))
	_part(v, c, MeshKit.cbox(.008, .008, 1, Vector3(0, .02, .5)), Color(.09, .13, .1, 0))
	return [v, c]


static func _arch() -> Array:  # adventsljusstake: seven candles, highest in the middle, on the sill
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var wood := Color(.86, .82, .74, 0)
	_part(v, c, MeshKit.cbox(.46, .03, .06, Vector3(0, .015, 0)), wood)
	for i in 7:
		var x := (i - 3) * .068
		var y := .3 - .055 * absi(i - 3)
		_part(v, c, MeshKit.cbox(.016, y - .03, .016, Vector3(x, y / 2 + .015, 0)), wood)
		_part(v, c, MeshKit.xf(MeshKit.octahedron(), Transform3D(Basis.from_scale(Vector3(.02, .042, .02)), Vector3(x, y + .03, 0))), Color(1, .66, .28, .5))
	return [v, c]


static func _star() -> Array:  # adventsstjärna: seven points of paper, lit from inside
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for i in 14:
		var p := []
		for j in 2:
			var a := PI / 2 + TAU * (i + j) / 14.0
			p.append(Vector3(cos(a), sin(a), 0) * (.24 if (i + j) % 2 == 0 else .1))
		for s in [-1, 1]:
			_part(v, c, PackedVector3Array([Vector3(0, 0, .07 * s), p[0], p[1]]), Color.WHITE * (1.0 if i % 2 == 0 else .78))
	for i in c.size(): c[i].a = .5
	return [v, c]


static func _part(v: PackedVector3Array, c: PackedColorArray, tris: PackedVector3Array, col: Color) -> void:
	v.append_array(tris)
	for i in tris.size(): c.append(col)


static func _put(g: WorldGenerator, mesh: Array, list: Array, far: float, tile: float) -> void:
	var grp := g.inst(mesh[0], list, func(it: Array, _i: int) -> Transform3D: return it[0], func(it: Array) -> Color: return it[1], WorldGenerator.YULE, false)
	if grp.is_empty(): return
	grp.vertex_colors = mesh[1]
	grp.far = far
	grp.tile = tile
	grp.flat = true
