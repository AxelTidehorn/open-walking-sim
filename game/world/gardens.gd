# Parks whose trees, hedges, flower beds and fountain are mapped one by one in OSM ("gardens" in the map data, tools/build_world.py). Experiment.
# So far Rådhusparken in Jönköping: what stands where is OSM's, the fountain (Bolinders, 1866) and the flowers follow photographs on Wikimedia Commons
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
		for f in G.fountains: _fountain(g, Vector2(f[0], f[1]), f[2])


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
