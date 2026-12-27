# Parks whose trees, hedges, flower beds and fountain are mapped one by one in OSM ("gardens" in the map data, tools/build_world.py). Experiment.
# So far Rådhusparken and Hovrättstorget (_square) in Jönköping. The park: what stands where is OSM's, the fountain (Bolinders, 1866) and the flowers follow photographs on Wikimedia Commons
# (looked at 2026-12-27, nothing taken from them). Our guesses: which trees are maples, their size, and the colours of each bed.
class_name Gardens
extends RefCounted

const IRON := Color("#3b3833")
const KERB := Color("#7d7566")
const PLANT := .3  # metres between the plants of a bed
const PETALS := ["#8a6cb8", "#8a6cb8", "#e6e2ea", "#c77aa8", "#b04a78"]


static func trees(G: Dictionary) -> Array:  # as Edits has them; limes and some maples, old and tall
	return G.trees.map(func(q: Array) -> Dictionary:
		return {at = q, kind = "maple" if WorldGenerator._hash(q[0], q[1], 501) < .25 else "lime", size = 1.65 + .4 * WorldGenerator._hash(q[0], q[1], 502)})


static func draw(g: WorldGenerator) -> void:
	for G: Dictionary in g.gardens:
		var hedge := []
		for line in G.hedges:
			var p := WorldGenerator.pts(line)
			for i in p.size() - 1:
				var n := ceili(p[i].distance_to(p[i + 1]) / 2.4)
				for k in n:
					var a := p[i].lerp(p[i + 1], float(k) / n)
					var b := p[i].lerp(p[i + 1], float(k + 1) / n)
					hedge.append([a.x, a.y, -(b - a).angle(), a.distance_to(b), Color("#3e5a2e", .94), 1.05, 1.25, g.height(b.x, b.y) - g.height(a.x, a.y)])
					g.block(a, b, .45)
		g.hedge_row(hedge, false)
		_flowers(g, G.beds)
		if G.has("limes"): _square(g, G); continue
		for f in G.fountains: _fountain(g, Vector2(f[0], f[1]), f[2])
		for q in lamps(g, G): _lamp(g, q)


# Hovrättstorget, Jönköping: limes clipped to one long block on their stems, a low round basin, tall rust-brown masts with the square's lights, flagpoles
static func _square(g: WorldGenerator, G: Dictionary) -> void:
	var crown := g._hedge(false)
	crown.append_array(MeshKit.quads([Vector3(0, .02, -.35), Vector3(2, .02, -.35), Vector3(2, .02, .35), Vector3(0, .02, .35)], [[0, 1, 2, 3], [3, 2, 1, 0]]))  # seen from below
	var at := func(q: Vector2) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(q.x, g.height(q.x, q.y), q.y))
	var blocks := []
	for line in G.limes:
		var p := WorldGenerator.pts(line)
		var n := roundi(p[0].distance_to(p[1]) / 4.2)
		for k in n:
			var a := p[0].lerp(p[1], float(k) / n)
			var b := p[0].lerp(p[1], float(k + 1) / n)
			var m := (a + b) / 2
			if g.in_street(m, .2, true, true, false) or g._house_dist(m, 2.2) < 2.2: continue
			blocks.append([a.x, a.y, -(b - a).angle(), a.distance_to(b), Color(Color("#4a6b2e").lerp(Color("#3f5f2b"), WorldGenerator._hash(a.x, a.y, 507)), .94), 3.3 + .25 * WorldGenerator._hash(a.x, a.y, 508), 4.2, g.height(b.x, b.y) - g.height(a.x, a.y), 2.3])
			g.landmarks._rings({o = m, u = Vector2.RIGHT, v = Vector2.DOWN, by = g.height(m.x, m.y)}, Vector2.ZERO, [[.17, -.2], [.12, .4], [.11, 2.6]], 6, Color("#5c5448"), 1.0, WorldGenerator.SOLID)
			g.block(m, m, .15)
	g.hedge_row(blocks, false, crown)
	for q in G.masts:
		var c := Vector2(q[0], q[1])
		g._box(WorldGenerator.SOLID, Color("#4a2f28"), at.call(c), [-.2, .2, -.3, 2.4, -.2, .2])
		g._box(WorldGenerator.SOLID, Color("#8a4630"), at.call(c), [-.17, .17, 2.4, 13.0, -.17, .17])
		for y in [11.2, 12.2]:
			g._box(WorldGenerator.SOLID, Color("#26282a"), at.call(c), [-.75, -.2, y, y + .35, -.2, .2])
			g._box(WorldGenerator.NEON, Color("#ffe2ae"), at.call(c), [-.7, -.25, y - .03, y, -.15, .15])
		g.out.signs.append([Vector3(q[0] - .5, g.height(q[0], q[1]) + 11.0, q[1]), 11.0, Color("#ffcf8a") * 3.0, 24.0, [], Vector3.ZERO])
		g.block(c, c, .24)
	for q in G.flags:
		g._box(WorldGenerator.SOLID, Color("#e8e8e4"), at.call(Vector2(q[0], q[1])), [-.05, .05, -.2, 11.0, -.05, .05])
		g.block(Vector2(q[0], q[1]), Vector2(q[0], q[1]), .1)
	for f in G.fountains: _basin(g, Vector2(f[0], f[1]), f[2])


static func _basin(g: WorldGenerator, c: Vector2, r: float) -> void:  # dark stone, 1 m high, water to its brim
	var F := {o = c, u = Vector2.RIGHT, v = Vector2.DOWN, by = g.height(c.x, c.y)}
	g.landmarks._rings(F, Vector2.ZERO, [[r - .12, -.3], [r - .12, .12], [r, .16], [r + .06, .95], [r + .02, 1.0], [r - .3, 1.0], [r - .34, .8]], 32, Color("#4a4d49"), 1.0, WorldGenerator.PLASTER)
	var pool := PackedVector3Array()
	for k in 32: for q in [Vector2.ZERO, Vector2.from_angle(k * TAU / 32), Vector2.from_angle((k + 1) * TAU / 32)]: pool.append(Vector3(q.x * (r - .25), .93, q.y * (r - .25)))
	g.inst(pool, [c], func(q: Vector2, _i: int) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(q.x, 0, q.y)), func(_q) -> Color: return Color("#34464a"), WorldGenerator.WATER)
	g.block(c, c, r + .1)


static func _flowers(g: WorldGenerator, beds: Array) -> void:
	var plants := []
	for raw in beds:
		var ring := WorldGenerator.pts(raw).slice(0, -1)
		g._drape(ring, WorldGenerator.SOLID, Color("#4a3d30"), .035)
		var box := Rect2(ring[0], Vector2.ZERO)
		for q in ring: box = box.expand(q)
		for i in int(box.size.x / PLANT) + 1: for j in int(box.size.y / PLANT) + 1:
			var q := box.position + Vector2(i + WorldGenerator._hash(i, j, 503) * .7, j + WorldGenerator._hash(i, j, 504) * .7) * PLANT
			if not WorldGenerator.in_poly(q, ring): continue
			var edge := INF
			for k in ring.size(): edge = minf(edge, WorldGenerator.seg_dist(q, ring[k], ring[(k + 1) % ring.size()]))
			plants.append([q.x, q.y, .55 + .5 * smoothstep(.1, 1.6, edge) + .2 * WorldGenerator._hash(i, j, 505), WorldGenerator._hash(q.x, q.y, 506)])  # taller towards the middle
	var leaves := MeshKit.xf(MeshKit.icosphere(true), Transform3D(Basis.from_scale(Vector3(.2, .2, .2)), Vector3(0, .17, 0)))
	var bloom := PackedVector3Array()
	for k in 6:
		var at := Vector3(.05 + .025 * k, 0, 0).rotated(Vector3.UP, k * 2.4) + Vector3(0, .42 - .02 * k, 0)
		bloom.append_array(MeshKit.xf(MeshKit.icosphere(true), Transform3D(Basis.from_scale(Vector3(.035, .03, .035)), at)))
	var place := func(it: Array, _i: int) -> Transform3D: return Transform3D(Basis(Vector3.UP, it[3] * TAU).scaled(Vector3(1, it[2], 1)), Vector3(it[0], 0, it[1]))
	for m in [[leaves, func(it: Array) -> Color: return Color("#4c6a34").lerp(Color("#6a7f45"), it[3]), 220.0], [bloom, func(it: Array) -> Color: return Color(PETALS[int(it[3] * PETALS.size())]), 110.0]]:
		var group := g.inst(m[0], plants, place, m[1], WorldGenerator.BED)
		group.far = m[2]
		group.tile = 32.0


# The fountain: a stone basin of radius r, and in it a plinth with urns, two bowls borne by figures, and the spout, 5.9 m up. Its water is fountain.gd's
static func _fountain(g: WorldGenerator, c: Vector2, r: float) -> void:
	var F := {o = c, u = Vector2.RIGHT, v = Vector2.DOWN, by = g.height(c.x, c.y)}
	var turned := func(at: Vector2, rings: Array, sides: int, col := IRON, cls := WorldGenerator.SOLID) -> void: g.landmarks._rings(F, at, rings, sides, col, 1.0, cls)
	turned.call(Vector2.ZERO, [[r, -.3], [r, .22], [r + .1, .28], [r + .12, .42], [r + .02, .5], [r - .32, .5], [r - .4, .4], [r - .4, 0.0]], 24, KERB, WorldGenerator.PLASTER)
	var pool := PackedVector3Array()
	for k in 24: for q in [Vector2.ZERO, Vector2.from_angle(k * TAU / 24), Vector2.from_angle((k + 1) * TAU / 24)]: pool.append(Vector3(q.x * (r - .3), .33, q.y * (r - .3)))
	g.inst(pool, [c], func(q: Vector2, _i: int) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(q.x, 0, q.y)), func(_q) -> Color: return Color("#34464a"), WorldGenerator.WATER)  # not in the ground's mesh: the post pass would mirror the scene in the kerb too
	turned.call(Vector2.ZERO, [[1.05, .2], [1.05, .45], [.95, .5], [.95, 1.15], [1.05, 1.2], [1.05, 1.3], [0.0, 1.35]], 8)
	turned.call(Vector2.ZERO, [[.5, 1.3], [.42, 1.45], [.2, 1.6], [.2, 2.2], [.6, 2.36], [1.2, 2.48], [1.27, 2.56], [1.2, 2.56], [.5, 2.44], [.24, 2.5], [.24, 2.7], [.3, 2.76], [.3, 3.0], [.36, 3.05], [.36, 3.2], [.14, 3.3], [.14, 4.4],
		[.35, 4.55], [.78, 4.66], [.82, 4.74], [.76, 4.74], [.2, 4.64], [.1, 4.75], [.13, 5.6], [.17, 5.72], [.1, 5.86], [0.0, 5.86]], 16)
	for k in 4:
		var d := Vector2.from_angle((k + .5) * TAU / 4)
		turned.call(d * .85, [[.1, 1.3], [.07, 1.4], [.2, 1.56], [.22, 1.68], [.14, 1.68], [0.0, 1.62]], 8)  # an urn
		turned.call(d * .27, [[.2, 1.35], [.23, 1.6], [.15, 1.9], [.12, 2.1], [.24, 2.36]], 6)  # a dolphin on its head, about
	for k in 3: turned.call(Vector2.from_angle(k * TAU / 3) * .16, [[.17, 3.2], [.13, 3.5], [.11, 3.75], [.14, 4.0], [.09, 4.15], [.09, 4.4], [.04, 4.5]], 6)  # a figure
	g.block(c, c, r + .12)
	g.fountains.append(Vector3(c.x, F.by, c.y))


# Where the park's lamps stand (our rule, no map has them): in the grass round the fountain's gravel, as in the photographs, and every 22 m along the paths,
# clear of ways, trees, hedges and beds, none nearer another than 13 m
static func lamps(g: WorldGenerator, G: Dictionary) -> Array:
	var shape := WorldGenerator.pts(G.shape)
	var round_: Array = G.fountains.map(func(f: Array) -> Vector2: return Vector2(f[0], f[1]))
	var tries := []
	for c: Vector2 in round_: for k in 48: tries.append(c + Vector2.from_angle(k * TAU / 48) * 15.4)
	for e in g.roads:
		if not e[0] in ["path", "footway"]: continue
		var p := WorldGenerator.pts(e[1])
		var next := 6.0
		for i in p.size() - 1:
			var l := p[i].distance_to(p[i + 1])
			var u := (p[i + 1] - p[i]).normalized()
			while next < l:
				tries.append(p[i] + u * next + u.orthogonal() * (g.width(e) / 2 + .8))
				next += 22.0
			next -= l
	var res := []
	for q: Vector2 in tries:
		if WorldGenerator.in_poly(q, shape) and not g.in_street(q, .4) and g._house_dist(q, 3.0) >= 3.0 and not round_.any(func(c: Vector2) -> bool: return c.distance_to(q) < 15.0) \
			and not res.any(func(o: Vector2) -> bool: return o.distance_to(q) < 13.0) and not G.trees.any(func(t: Array) -> bool: return Vector2(t[0], t[1]).distance_to(q) < 1.5) \
			and not (G.hedges + G.beds).any(func(line: Array) -> bool:
				var p := WorldGenerator.pts(line)
				return range(p.size() - 1).any(func(i: int) -> bool: return WorldGenerator.seg_dist(q, p[i], p[i + 1]) < 1.0)) and not G.beds.any(func(b: Array) -> bool: return WorldGenerator.in_poly(q, WorldGenerator.pts(b))): res.append(q)
	return res


# An old gas lamp's shape: a square foot, a thin post with a rest for the ladder, and a six-sided glass lantern under a hat; 4 m
static func _lamp(g: WorldGenerator, q: Vector2) -> void:
	var F := {o = q, u = Vector2.RIGHT, v = Vector2.DOWN, by = g.height(q.x, q.y)}
	var col := Color("#4c5254")
	var turned := func(rings: Array, sides: int, c := col, cls := WorldGenerator.SOLID) -> void: g.landmarks._rings(F, Vector2.ZERO, rings, sides, c, 1.0, cls)
	turned.call([[.17, -.2], [.17, .1], [.13, .14], [.13, .75], [.16, .8], [.08, .9]], 4)
	turned.call([[.055, .85], [.04, 2.85], [.08, 2.9], [.08, 2.96], [.04, 3.0], [.04, 3.18], [.12, 3.26]], 6)
	turned.call([[.11, 3.26], [.19, 3.68]], 6, Color("#ffe2ae"), WorldGenerator.NEON)
	turned.call([[.19, 3.66], [.27, 3.69], [.24, 3.75], [.1, 3.86], [.1, 3.93], [.03, 3.98], [.03, 4.08], [0.0, 4.1]], 6)
	g._box(WorldGenerator.SOLID, col, Transform3D(Basis.IDENTITY, Vector3(q.x, F.by, q.y)), [-.36, .36, 3.0, 3.04, -.02, .02])
	g.block(q, q, .16)
	g.out.signs.append([Vector3(q.x, F.by + 3.5, q.y), 3.5, Color("#ffcf8a") * 1.6, 15.0, [], Vector3.ZERO])
