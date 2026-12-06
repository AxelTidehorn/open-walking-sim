# Three low-poly period cars from boxes and tapered prisms (no badges, no copied models), ported from experiment 04.
# Each model is a dict of triangle lists by part: B body, Gl glass, K black, C chrome, Pl plates, T tail lamps, H headlamps.
class_name CarModels


static func model(type: String) -> Dictionary:
	match type:
		"sedan240": return _sedan240()
		"estate90": return _estate90()
		_: return _hatch00()


static func _new() -> Dictionary:
	return {B = PackedVector3Array(), Gl = PackedVector3Array(), K = PackedVector3Array(), T = PackedVector3Array(), H = PackedVector3Array(), C = PackedVector3Array(), Pl = PackedVector3Array()}


# shared dressing that makes a box read as a car: wheels in dark wells, hubcaps, pillars, door seams, handles, mirrors, belt/roof trim, plates
static func _dress(o: Dictionary, hx: float, r: float, wz: Array, belt: float, roof: Array, gl: Array, extra_pillars: Array, doors: Array, mirror_z: float, tl: float, tf: float) -> void:
	o.tl = tl
	for sx in [-1.0, 1.0]:
		for z in wz:
			o.K.append_array(MeshKit.xcyl(r + .07, .02, Vector3(sx * (hx + .004), r, z), 14))  # dark wheel well behind the tyre
			o.K.append_array(MeshKit.xcyl(r, .2, Vector3(sx * (hx - .08), r, z)))
			o.C.append_array(MeshKit.xcyl(r * .6, .02, Vector3(sx * (hx + .03), r, z)))
			o.K.append_array(MeshKit.xcyl(r * .18, .025, Vector3(sx * (hx + .035), r, z), 6))
		var ps := [[gl[0], gl[1]]] + extra_pillars  # pillars: [beltZ, roofZ] pairs from front to back
		for p in ps: o.B.append_array(MeshKit.bar(Vector3(sx * (hx - .07), belt, p[0]), Vector3(sx * (roof[0] - .02), roof[1], p[1]), .07, .09))
		o.B.append_array(MeshKit.bar(Vector3(sx * (hx - .07), belt, gl[2]), Vector3(sx * (roof[0] - .02), roof[1], gl[3]), .07, .12))
		o.C.append_array(MeshKit.bar(Vector3(sx * (hx - .055), belt + .015, gl[0]), Vector3(sx * (hx - .055), belt + .015, gl[2]), .03, .025))  # bright belt line under the glass
		o.C.append_array(MeshKit.bar(Vector3(sx * (roof[0] + .005), roof[1] - .02, gl[1]), Vector3(sx * (roof[0] + .005), roof[1] - .02, gl[3]), .025, .025))  # drip rail
		o.C.append_array(MeshKit.bar(Vector3(sx * (hx + .008), .6, tf - .1), Vector3(sx * (hx + .008), .6, tl + .1), .015, .03))  # side trim strip
		for z in doors: o.K.append_array(MeshKit.bar(Vector3(sx * (hx + .004), .36, z), Vector3(sx * (hx + .004), belt - .02, z), .012, .025))  # door seams
		for i in doors.size() - 1:
			var x: float = sx * (hx + .005)
			o.C.append_array(MeshKit.box(x - .01, x + .01, belt - .1, belt - .07, doors[i] - .28, doors[i] - .14))  # handles
		var mx: float = sx * (hx + .02)
		o.K.append_array(MeshKit.box(mx - .06, mx + .06, belt + .05, belt + .17, mirror_z - .06, mirror_z + .06))  # mirror
		o.K.append_array(MeshKit.bar(Vector3(sx * hx, belt + .08, mirror_z - .02), Vector3(sx * (hx - .1), belt + .02, mirror_z - .02), .03))
	o.Pl.append_array(MeshKit.box(-.26, .26, .38, .5, tl - .03, tl - .01))
	o.Pl.append_array(MeshKit.box(-.26, .26, .3, .42, tf + .01, tf + .03))


static func _sedan240() -> Dictionary:  # long, flat three-box saloon: chrome bumpers and grille, square lamps, thin pillars, big glass
	var o := _new()
	o.B.append_array(MeshKit.prism([.84, -2.28, 2.28, .3], [.87, -2.3, 2.3, .6]))
	o.B.append_array(MeshKit.prism([.87, -2.3, 2.3, .6], [.85, -2.28, 2.28, .86]))  # body with a shoulder crease
	o.B.append_array(MeshKit.prism([.84, -2.3, -1.3, .86], [.82, -2.24, -1.32, .9]))
	o.B.append_array(MeshKit.prism([.84, .82, 2.3, .86], [.82, .84, 2.24, .9]))  # boot lid, bonnet
	o.Gl.append_array(MeshKit.prism([.8, -1.3, .82, .88], [.7, -1.02, .36, 1.42]))
	o.B.append_array(MeshKit.prism([.72, -1.05, .39, 1.41], [.71, -1.02, .36, 1.45]))  # glass, roof
	o.C.append_array(MeshKit.box(-.9, .9, .36, .48, 2.3, 2.4)); o.K.append_array(MeshKit.box(-.9, .9, .3, .36, 2.29, 2.37))
	o.C.append_array(MeshKit.box(-.9, .9, .36, .48, -2.4, -2.3)); o.K.append_array(MeshKit.box(-.9, .9, .3, .36, -2.37, -2.29))  # chrome bumpers, rubber below
	o.C.append_array(MeshKit.box(-.42, .42, .56, .82, 2.3, 2.31)); o.K.append_array(MeshKit.box(-.38, .38, .59, .79, 2.305, 2.315))  # grille
	var y := .62
	while y < .78:
		o.C.append_array(MeshKit.box(-.38, .38, y, y + .012, 2.31, 2.318))
		y += .05
	for sx in [-1.0, 1.0]:
		o.C.append_array(_sbox(sx, .43, .82, .58, .8, 2.3, 2.31)); o.H.append_array(_sbox(sx, .46, .79, .61, .77, 2.308, 2.318))  # square headlamps in chrome bezels
		o.T.append_array(_sbox(sx, .45, .84, .6, .84, -2.32, -2.29)); o.K.append_array(_sbox(sx, .45, .84, .71, .725, -2.325, -2.318))  # tail lamps with a split line
	o.C.append_array(MeshKit.box(-.82, .82, .87, .885, -2.3, -2.26))  # boot-lid chrome edge
	_dress(o, .87, .31, [-1.32, 1.34], .88, [.7, 1.42], [.82, .36, -1.3, -1.02], [[-.25, -.3]], [.88, -.25, -1.18], .72, -2.3, 2.31)
	return o


static func _estate90() -> Dictionary:  # squared-off estate: roof runs to a near-vertical tailgate, black bumpers
	var o := _new()
	o.B.append_array(MeshKit.prism([.86, -2.33, 2.28, .3], [.89, -2.35, 2.3, .62]))
	o.B.append_array(MeshKit.prism([.89, -2.35, 2.3, .62], [.87, -2.33, 2.28, .88]))
	o.B.append_array(MeshKit.prism([.86, .76, 2.3, .88], [.84, .78, 2.18, .94]))
	o.Gl.append_array(MeshKit.prism([.82, -2.32, .76, .9], [.72, -2.26, .26, 1.45]))
	o.B.append_array(MeshKit.prism([.74, -2.29, .29, 1.44], [.73, -2.27, .27, 1.48]))
	o.K.append_array(MeshKit.box(-.91, .91, .3, .5, 2.28, 2.42)); o.K.append_array(MeshKit.box(-.91, .91, .3, .5, -2.45, -2.33))
	o.K.append_array(MeshKit.box(-.4, .4, .6, .78, 2.29, 2.31))
	for sx in [-1.0, 1.0]:
		o.H.append_array(_sbox(sx, .42, .82, .62, .76, 2.29, 2.33)); o.T.append_array(_sbox(sx, .62, .87, .55, 1.22, -2.37, -2.34))  # tall tail lamps
	o.C.append_array(MeshKit.bar(Vector3(-.6, 1.47, .1), Vector3(-.6, 1.47, -2.1), .04)); o.C.append_array(MeshKit.bar(Vector3(.6, 1.47, .1), Vector3(.6, 1.47, -2.1), .04))  # roof rails
	_dress(o, .89, .32, [-1.42, 1.36], .9, [.72, 1.45], [.76, .26, -2.32, -2.26], [[-.4, -.42], [-1.55, -1.57]], [.76, -.4, -1.45], .62, -2.35, 2.3)
	return o


static func _hatch00() -> Dictionary:  # short, tall, rounded hatchback with a raked windscreen, body-colour bumpers
	var o := _new()
	o.B.append_array(MeshKit.prism([.84, -1.95, 1.98, .3], [.87, -1.95, 1.92, .6]))
	o.B.append_array(MeshKit.prism([.87, -1.95, 1.92, .6], [.84, -1.9, 1.82, .82]))
	o.B.append_array(MeshKit.prism([.84, .6, 1.85, .82], [.8, .6, 1.6, .92]))
	o.Gl.append_array(MeshKit.prism([.8, -1.86, .6, .84], [.68, -1.66, -.25, 1.46]))
	o.B.append_array(MeshKit.prism([.7, -1.69, -.22, 1.44], [.66, -1.61, -.3, 1.5]))
	o.B.append_array(MeshKit.prism([.88, 1.85, 2.02, .3], [.86, 1.85, 1.96, .52]))
	o.B.append_array(MeshKit.prism([.88, -2.02, -1.9, .3], [.86, -1.96, -1.9, .52]))
	o.K.append_array(MeshKit.box(-.5, .5, .32, .4, 2.0, 2.02))
	for sx in [-1.0, 1.0]:
		o.T.append_array(_sbox(sx, .55, .83, .8, 1.15, -1.92, -1.88)); o.H.append_array(_sbox(sx, .4, .8, .62, .78, 1.84, 1.9))
	_dress(o, .87, .31, [-1.25, 1.27], .84, [.68, 1.46], [.6, -.25, -1.86, -1.66], [[-.7, -.85]], [.62, -.7, -1.35], .48, -1.95, 2.02)
	return o


static func _sbox(sx: float, a: float, b: float, y0: float, y1: float, z0: float, z1: float) -> PackedVector3Array:  # box at sx*a..sx*b (either side)
	return MeshKit.box(minf(sx * a, sx * b), maxf(sx * a, sx * b), y0, y1, z0, z1)
