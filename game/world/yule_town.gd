class_name YuleTown
# Christmas in the town centre (build 48, Experiment): a tall spruce on open ground among the shops, garlands across the shopping street and a star
# on its other lamp posts; at home strings in living trees, and flares by the door. Drawn with Yule's meshes and shown by the same g_yule. The town's
# own number is TOWN: its lights go up first, come down last and stay on all night. Our guesses: where the centre is, and all the shares.
const TOWN := .008
const SHOPPING := ["shop", "restaurant", "pharmacy", "cafe", "bank", "library", "townhall", "marketplace", "hotel", "cinema", "post_office", "fast_food", "ice_cream"]
const NEAR := 75.0  # m from a street lamp to the shops that make its street a shopping street
const TALL := 9.0
const HANG := 5.7  # m above the street, clear of a lorry
const SPAN := 26.0  # the longest garland


static func draw(g: WorldGenerator, strings: Array, taken: Dictionary) -> void:
	var col := Color(Yule.WARM, TOWN)
	var at := shops(g)
	if at.is_empty(): return
	var spruce: Variant = square(g, at, taken)
	if spruce != null:
		g.town_tree = spruce
		var foot := Yule._over(g, spruce, 0.0)
		Yule._put(g, _spruce(), [[Transform3D(Basis(Vector3.UP, TAU * Yule._h(spruce, 820)), foot), Color(1, 1, 1, TOWN)]], 0.0, 0.0)
		in_spruce(strings, foot, TALL / 9.3, col)
		for y in [1.0, 3.5]: Yule._glow(g, foot + Vector3.UP * y, col)
	var garlands := []
	var stars := []
	var masts := []
	for l in g.lamp_src:
		var p := Vector2(l[0], l[1])
		if at.filter(func(q: Vector2) -> bool: return q.distance_to(p) < NEAR).size() < 2: continue
		var n := Vector2(sin(l[2]), cos(l[2]))  # out over the street
		var over := facade(g, p, n)
		if over == 0.0 and Yule._h(p, 822) < .5:  # no house to hang it from: a mast of its own on the other side
			over = across(g, p, n, taken)
			if over > 0.0: masts.append([Transform3D(Basis(), Yule._over(g, p + n * over, 0.0)), Color(1, 1, 1, TOWN)])
		var post := Yule._over(g, p, HANG)
		if over > 0.0:
			var a := post + Vector3(n.x, 0, n.y) * .1
			var b := Vector3(p.x + n.x * over, a.y, p.y + n.y * over)
			var parts := roundi(over / 1.5)
			for i in parts:
				var u := _sag(a, b, float(i) / parts)
				var v := _sag(a, b, float(i + 1) / parts)
				garlands.append([_along(u, v), Color(1, 1, 1, TOWN)])
				Yule._run(strings, u - Vector3.UP * .06, v - Vector3.UP * .06, col, .75)
		else:
			stars.append([Transform3D(Basis(Vector3.UP, l[2] + PI / 2).scaled_local(Vector3(2.0, 2.0, 1.4)), post + Vector3(n.x, -.5, n.y) * .62), Color(1, .8, .45, TOWN)])
	Yule._put(g, _mast(), masts, Yule.FAR, 128.0)
	Yule._put(g, _garland(), garlands, Yule.FAR, 128.0)
	Yule._put(g, Yule._star(), stars, Yule.FAR, 128.0)


static func shops(g: WorldGenerator) -> Array:
	return g.poi.filter(func(q: Array) -> bool: return q[0] in SHOPPING).map(func(q: Array) -> Vector2: return Vector2(q[2], q[3]))


static func heart(at: Array) -> Vector2:  # the shop with most others close by
	var best := -INF
	var out := Vector2.ZERO
	for p: Vector2 in at:
		var near := 0.0
		for q: Vector2 in at: near += exp(-p.distance_to(q) / 80.0)
		if near > best: best = near; out = p
	return out


static func square(g: WorldGenerator, at: Array, taken: Dictionary) -> Variant:  # open ground for the town's spruce, as near the thick of the shops as there is
	var mid := heart(at)
	var gardens := []
	for si in g.yard: if mid.distance_to(Yule._middle(g.yard[si][0])) < 200.0: gardens.append(g.yard[si][0])
	for r in range(6, 130, 3):
		for i in r:
			var q := mid + Vector2.from_angle(TAU * i / r) * r
			if g.near_building(q.x, q.y, 4.0) or g.in_street(q, 2.6, true, true, false) or g._near_car(q, 3.0) or g._door_front(q, 3.0) or g._wet(q.x, q.y): continue
			if gardens.any(func(poly: PackedVector2Array) -> bool: return WorldGenerator.in_poly(q, poly)) or _crown(g, q, 3.0): continue
			var free := true
			for x in range(-3, 4): for z in range(-3, 4): free = free and not taken.has(Vector2i(q.floor()) + Vector2i(x, z))
			if free: return q
	return null


static func _crown(g: WorldGenerator, q: Vector2, m: float) -> bool:  # under a tree
	for x in range(-1, 2): for z in range(-1, 2): for t in g.tree_grid.get(Vector2i((q / 8.0).floor()) + Vector2i(x, z), []): if q.distance_to(t[0]) < t[1] + m: return true
	return false


static func facade(g: WorldGenerator, p: Vector2, n: Vector2) -> float:  # m straight over the street to a wall a garland can hang from, 0 if none
	for i in range(12, int(SPAN * 2)):
		var q := p + n * i * .5
		if not g.near_building(q.x, q.y, .3): continue
		for si in g.solid_grid.get(Vector2i(floori(q.x / WorldGenerator.CELL), floori(q.y / WorldGenerator.CELL)), []):
			for e in g.eaves:
				if e.si == si and e.c.y > g.height(p.x, p.y) + HANG + .2 and Vector2(e.c.x, e.c.z).distance_to(q) < 30.0: return i * .5
		return 0.0  # too low a house
	return 0.0


static func across(g: WorldGenerator, p: Vector2, n: Vector2, taken: Dictionary) -> float:  # m straight over the street to free ground for a mast, 0 if none
	for i in range(8, int(SPAN * 2)):
		var q := p + n * i * .5
		if g.in_street(q, .5, true, true, false): continue
		if g.near_building(q.x, q.y, .8) or g._near_car(q, .6) or g._door_front(q, .5) or taken.has(Vector2i(q.floor())): return 0.0
		return i * .5
	return 0.0


static func _sag(a: Vector3, b: Vector3, t: float) -> Vector3: return a.lerp(b, t) - Vector3.UP * a.distance_to(b) * .16 * t * (1 - t)


static func _along(a: Vector3, b: Vector3) -> Transform3D:
	var z := b - a
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.normalized().cross(x), z), a)


static func garden_tree(g: WorldGenerator, list: Array, si: int, col: Color) -> void:  # strings in one living tree on the plot: round a spruce, or up a trunk
	if not g.yard.has(si): return
	var plot: PackedVector2Array = g.yard[si][0]
	var best := []
	var box := Rect2(plot[0], Vector2.ZERO)
	for q in plot: box = box.expand(q)
	box = box.grow(.1)
	if g.trees_at.is_empty(): for kind in g.trees.size(): for t in g.trees[kind]: g.trees_at.get_or_add(Vector2i((Vector2(t[0], t[1]) / g.CELL).floor()), []).append([kind, t])
	for cell in g._cells(box):
		for k in g.trees_at.get(cell, []):
			var kind: int = k[0]
			var t: Array = k[1]
			var q := Vector2(t[0], t[1])
			if t[2] < WorldGenerator.MIN_TREE or not WorldGenerator.in_poly(q, plot): continue
			var d: float = q.distance_to(g.yard[si][1]) - (10.0 if kind == WorldGenerator.SPRUCE else 0.0)  # towards the road, a spruce rather than another
			if best.is_empty() or d < best[0]: best = [d, kind, q, t[2]]
	if best.is_empty(): return
	var foot := Yule._over(g, best[2], 0.0)
	if best[1] == WorldGenerator.SPRUCE: in_spruce(list, foot, best[3], col)
	else:
		var r: float = WorldGenerator.TRUNK_R[best[1]] * best[3] + .05
		for i in 30: Yule._run(list, foot + Vector3(cos(i * 1.05) * r, .3 + i * .09, sin(i * 1.05) * r), foot + Vector3(cos(i * 1.05 + 1.05) * r, .39 + i * .09, sin(i * 1.05 + 1.05) * r), col)
	Yule._glow(g, foot + Vector3.UP * 1.5, col)


static func in_spruce(list: Array, foot: Vector3, size: float, col: Color) -> void:  # wound round it from the top down, on the tips of its branches
	var last := Vector3.ZERO
	var turn := 0.0
	var u := .97
	while u > .04:
		var r := (2.0 * pow(1.0 - u, .85) + .06) * size
		var p := foot + Vector3(cos(turn) * r, (1.35 + u * 8.4) * size, sin(turn) * r)
		if last != Vector3.ZERO: Yule._run(list, last, p, col, 1.1)
		last = p
		var step := minf(.9, 1.1 / r)
		turn += step
		u -= step / TAU * .085


static func _spruce() -> Array:  # TALL m to the top, a star on it
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var k := TALL / 9.3
	for i in 12:
		var u := i / 12.0
		var w := 2.3 * pow(1.0 - u, .85)
		var y := .9 + u * 8.4
		var tris := PackedVector3Array()
		for j in 16:
			var rim := []
			for m in [j, j + 1]: rim.append(Vector3(cos(TAU * m / 16 + i * .7) * w * (.68 if m % 2 else 1.0), y + (.35 if m % 2 else 0.0), sin(TAU * m / 16 + i * .7) * w * (.68 if m % 2 else 1.0)) * k)
			tris.append_array([Vector3(0, y + 1.7 - u * .8, 0) * k, rim[1], rim[0], Vector3(0, y + .5, 0) * k, rim[0], rim[1]])
		Yule._part(v, c, tris, Color(.13, .21, .14, 0).lightened(.05 * (i % 3)))
	for i in c.size(): c[i].a = 0.0
	Yule._part(v, c, MeshKit.xf(MeshKit.cylinder(.1, .14, 1.4, 6), Transform3D(Basis(), Vector3(0, .7, 0))), Color(.2, .15, .11, 0))
	var star := Yule._star()
	v.append_array(MeshKit.xf(star[0], Transform3D(Basis.from_scale(Vector3(1.7, 1.7, 1.7)), Vector3(0, TALL + .75, 0))))
	for q: Color in star[1]: c.append(Color(q.r, q.g * .8, q.b * .42, .5))
	return [v, c]


static func _mast() -> Array:  # shortcut: one walks through it; block it as festivals.gd does the spruce if that shows
	var v := PackedVector3Array()
	var c := PackedColorArray()
	Yule._part(v, c, MeshKit.xf(MeshKit.cylinder(.05, .07, HANG + .1, 6), Transform3D(Basis(), Vector3(0, HANG / 2, 0))), Color(.5, .52, .54, 0))
	return [v, c]


static func _garland() -> Array:  # 1 m of spruce twigs along z
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for i in 16:
		var a := i * 2.4
		var out := Vector3(cos(a), sin(a), 0)
		var side := out.cross(Vector3.BACK) * .09
		for s in [side, -side]: _tuft(v, c, Vector3(0, 0, i / 16.0), out * .2 + Vector3(0, 0, (i + 1.6) / 16.0), s)
	return [v, c]


static func _tuft(v: PackedVector3Array, c: PackedColorArray, root: Vector3, tip: Vector3, side: Vector3) -> void:
	Yule._part(v, c, PackedVector3Array([root - side, tip, root + side]), Color(.1, .17, .11, 0))


static func flare() -> Array:  # marschall: a tin with a flame
	var v := PackedVector3Array()
	var c := PackedColorArray()
	Yule._part(v, c, MeshKit.xf(MeshKit.cylinder(.09, .07, .09, 8), Transform3D(Basis(), Vector3(0, .045, 0))), Color(.32, .32, .33, 0))
	Yule._part(v, c, MeshKit.xf(MeshKit.octahedron(), Transform3D(Basis.from_scale(Vector3(.055, .13, .055)), Vector3(0, .18, 0))), Color(1, .55, .16, .5))
	return [v, c]
