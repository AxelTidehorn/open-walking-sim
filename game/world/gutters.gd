class_name Gutters
# Gutters along the eaves of pitched roofs, with downpipes at the corners (#120, Experiment). Sources: r11_se_gutter_placement (older houses: downpipes in the
# facade's colour, in line with its divisions) and r11_se_croft_gutter (simple old houses in the north may lack gutters), historical guidance and single cases, not
# statistics. Our guesses: every share and colour below, that barns have none, and that a flat roof drains inside.
# shortcut: downpipes at the corners only, a long block of flats would have one every 10-15 m: add them when the windows' places are known here.
const FAR := 90.0  # a pipe is under a pixel wide beyond this and would flicker


# An eave to draw later, when every building stands. c: the middle of the wall's foot line (y the eave's height), u along it, n out from it, o the overhang,
# hl half the roof's length, ends: how far along u the wall reaches, [] when no wall stands under the eave
static func add(g: WorldGenerator, c: Vector3, u: Vector2, n: Vector2, o: float, hl: float, ends: Array, fc: Dictionary, look: Dictionary) -> void:
	var kind: String = look.get("kind", "house")
	var k := WorldGenerator._hash(look.get("x", fc.x), look.get("z", fc.z), 150)  # an outbuilding goes with its house
	if kind == "barn" or (kind == "shed" and k < .5): return
	var age: int = look.get("age", Region.MID)
	if age == Region.OLD and k < look.region.no_gutter: return
	var col: Color = fc.col if age == Region.OLD else fc.trim if WorldGenerator._hash(fc.x, fc.z, 151) < .6 else Color("#8d9194")  # else bare zinc
	g.eaves.append({c = c, u = u, n = n, o = o, hl = hl, ends = ends, col = Color(col, 1.0)})


# The two long eaves of _gable_roof's roof, which overhangs the footprint's box by .5: walls stand only under a part of it on an L-shaped plan
static func gable(g: WorldGenerator, poly: PackedVector2Array, h: float, fc: Dictionary, look: Dictionary) -> void:
	var b := g._obb(poly)
	var mid: Vector2 = b[0]
	var u: Vector2 = b[1]
	for sd: float in [-1.0, 1.0]:
		var n := Vector2(-u.y, u.x) * sd
		var ends := []
		for i in poly.size():
			var p := poly[i] - mid
			var q := poly[(i + 1) % poly.size()] - mid
			if minf(p.dot(n), q.dot(n)) < b[3] - .15 or absf((q - p).dot(u)) < 1.0: continue
			for s in [p.dot(u), q.dot(u)]: ends = [s, s] if ends.is_empty() else [minf(ends[0], s), maxf(ends[1], s)]
		var m: Vector2 = mid + n * b[3]
		add(g, Vector3(m.x, h - .3, m.y), u, n, .5, b[2] + .4, ends, fc, look)


static func draw(g: WorldGenerator) -> void:
	var list := []  # [transform, colour] of a unit box
	for e in g.eaves:
		var u := Vector3(e.u.x, 0, e.u.y)
		var n := Vector3(e.n.x, 0, e.n.y)
		var free := func(q: Vector3) -> bool: return not g.near_building(q.x + n.x * .35, q.z + n.z * .35, 0.0)  # not against a neighbour wall to wall
		if not free.call(e.c): continue
		var lip: Vector3 = e.c + n * (e.o + .05) - Vector3(0, .05, 0)
		list.append([_bar(lip - u * e.hl, lip + u * e.hl, n, .12, .1), e.col])
		if e.ends.is_empty(): continue
		var at: Array = [e.ends[0] + .18, e.ends[1] - .18]
		if e.ends[1] - e.ends[0] < 9.0: at = [at[int(WorldGenerator._hash(e.c.x, e.c.z, 152) * 2)]]
		for s in at:
			var w: Vector3 = e.c + u * s + n * .08
			if not free.call(w) or g.near_building(w.x, w.z, 0.0): continue
			var y := g.height(w.x, w.z)
			var top := Vector3(w.x, e.c.y - .1 - e.o * .8, w.z)
			var foot := Vector3(w.x, y + .28, w.z)
			if top.y - foot.y < .5: continue  # the slope reaches nearly to the eave
			list.append([_bar(lip + u * s, top, u, .075, .075), e.col])
			list.append([_bar(top + Vector3(0, .03, 0), foot, u, .075, .075), e.col])
			list.append([_bar(foot + Vector3(0, .03, 0), foot + n * .22 - Vector3(0, .13, 0), u, .075, .075), e.col])
	var grp := g.inst(MeshKit.cbox(1, 1, 1), list, func(it: Array, _i: int) -> Transform3D: return it[0], func(it: Array) -> Color: return it[1], WorldGenerator.SOLID, false)
	if grp.is_empty(): return
	grp.far = FAR
	grp.tile = 64.0


# A unit box stretched from a to b, w wide along side and h thick
static func _bar(a: Vector3, b: Vector3, side: Vector3, w: float, h: float) -> Transform3D:
	var z := b - a
	return Transform3D(Basis(side * w, z.normalized().cross(side) * h, z), (a + b) / 2)
