# Low-poly primitives as flat triangle lists (PackedVector3Array, 3 vertices per triangle).
# Normals are not stored: world.gdshader derives flat facets from screen-space derivatives.
class_name MeshKit


static func xf(tris: PackedVector3Array, t: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(tris.size())
	for i in tris.size(): out[i] = t * tris[i]
	return out


static func quads(v: Array, faces: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for f in faces: out.append_array([v[f[0]], v[f[1]], v[f[2]], v[f[0]], v[f[2]], v[f[3]]])
	return out


const BOX_FACES := [[0, 1, 2, 3], [4, 7, 6, 5], [0, 4, 5, 1], [3, 2, 6, 7], [0, 3, 7, 4], [1, 5, 6, 2]]


static func box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> PackedVector3Array:
	return quads([Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x0, y0, z1),
		Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1)], BOX_FACES)


static func cbox(sx: float, sy: float, sz: float, at := Vector3.ZERO) -> PackedVector3Array:  # centred box
	return box(at.x - sx / 2, at.x + sx / 2, at.y - sy / 2, at.y + sy / 2, at.z - sz / 2, at.z + sz / 2)


# prism symmetric in x: bottom [halfWidth, zBack, zFront, y], top [halfWidth, zBack, zFront, y]
static func prism(b: Array, t: Array) -> PackedVector3Array:
	return quads([Vector3(-b[0], b[3], b[1]), Vector3(b[0], b[3], b[1]), Vector3(b[0], b[3], b[2]), Vector3(-b[0], b[3], b[2]),
		Vector3(-t[0], t[3], t[1]), Vector3(t[0], t[3], t[1]), Vector3(t[0], t[3], t[2]), Vector3(-t[0], t[3], t[2])], BOX_FACES)


# cylinder or cone along y, centred on the origin, with caps
static func cylinder(rt: float, rb: float, h: float, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var t0 := Vector3(sin(a0) * rt, h / 2, cos(a0) * rt)
		var t1 := Vector3(sin(a1) * rt, h / 2, cos(a1) * rt)
		var b0 := Vector3(sin(a0) * rb, -h / 2, cos(a0) * rb)
		var b1 := Vector3(sin(a1) * rb, -h / 2, cos(a1) * rb)
		out.append_array([t0, b0, b1, t0, b1, t1])
		if rt > 0: out.append_array([Vector3(0, h / 2, 0), t0, t1])
		out.append_array([Vector3(0, -h / 2, 0), b1, b0])
	return out


# thin box from a to b (pillars, trim)
static func bar(a: Vector3, b: Vector3, w := .06, h := -1.0) -> PackedVector3Array:
	if h < 0: h = w
	var d := b - a
	var up := Vector3.RIGHT if absf(d.y) > .9 * d.length() else Vector3.UP
	var t := Transform3D(Basis.looking_at(d, up), (a + b) / 2)
	return xf(cbox(w, h, d.length()), t)


# wheel-like cylinder along x
static func xcyl(r: float, w: float, at: Vector3, n := 12) -> PackedVector3Array:
	return xf(cylinder(r, r, w, n), Transform3D(Basis(Vector3.BACK, PI / 2), at))


static func octahedron() -> PackedVector3Array:  # 8 faces: the far stand-in for a 20-face clump
	var v := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	var out := PackedVector3Array()
	for f in [[2, 4, 0], [2, 0, 5], [2, 5, 1], [2, 1, 4], [3, 0, 4], [3, 5, 0], [3, 1, 5], [3, 4, 1]]: out.append_array([v[f[0]], v[f[1]], v[f[2]]])
	return out


static var _ico := PackedVector3Array()
static var _ico20 := PackedVector3Array()


static func icosphere(coarse := false) -> PackedVector3Array:  # unit icosahedron subdivided once (80 faces), or plain (20, coarse)
	if coarse and _ico20.size(): return _ico20
	if not coarse and _ico.size(): return _ico
	var p := (1.0 + sqrt(5.0)) / 2
	var v := [Vector3(-1, p, 0), Vector3(1, p, 0), Vector3(-1, -p, 0), Vector3(1, -p, 0), Vector3(0, -1, p), Vector3(0, 1, p),
		Vector3(0, -1, -p), Vector3(0, 1, -p), Vector3(p, 0, -1), Vector3(p, 0, 1), Vector3(-p, 0, -1), Vector3(-p, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for t in f:
		var a: Vector3 = v[t[0]].normalized()
		var b: Vector3 = v[t[1]].normalized()
		var c: Vector3 = v[t[2]].normalized()
		if coarse:
			_ico20.append_array([a, b, c])
			continue
		var ab := (a + b).normalized()
		var bc := (b + c).normalized()
		var ca := (c + a).normalized()
		_ico.append_array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca])
	return _ico20 if coarse else _ico
