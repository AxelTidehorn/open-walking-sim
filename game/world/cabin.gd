# The inside of the player's own car as its driver sees it (Experiment, D-035), built here in code. The body round it is the owner's model
# (CarModels): its posts, roof and bonnet are what one sees of the car, and the lining is its own panels again, moved a little inwards. The rest is drawn
# to fit the estate90's body: x to the car's left, y up, z towards the nose. Another type needs its own measures below. No make's interior is copied.
extends Node3D

const BELT := .955  # the side windows' lower edge
const LINING := .015
const HUB := Vector3(.36, .86, .4)  # the steering wheel's middle
const RIM := .19
const DIAL := .046  # a dial's radius
const SPEEDO := Vector3(.418, .895, .624)
const CLOCK := Vector3(.302, .895, .624)
const TOP_KMH := 180.0
const SWEEP := 4.2  # radians from 0 to TOP_KMH
const DARK := "#565a60"
const DASH := "#777b80"
const TRIM := "#232427"
const CARPET := "#4d5058"
const CLOTH := "#717a88"
const HEADLINER := "#cbccd4"
const LIT := "#e88a34"  # the dials' marks and hands
const PAINTED := .8  # vertex alpha of a mark: burns while the street lamps do (world.gdshader cls 27)
const MIRROR := .2  # and of a mirror's glass (cls 28)

var wheel: Node3D
var speed: Node3D
var hours: Node3D
var minutes: Node3D
var solid := [PackedVector3Array(), PackedColorArray()]  # what is being built, per material: corners and their colours
var marks := [PackedVector3Array(), PackedColorArray()]


func _init(world: WorldView, type: String) -> void:
	var mats := [world.material(WorldGenerator.CABIN, false, false), world.material(WorldGenerator.NEON, false, false)]
	_lining(CarModels.model(type, true))
	_dash()
	_doors()
	_seats()
	_mirrors()
	_put(world, self, mats)
	wheel = _facing(HUB, .45)
	_wheel()
	_put(world, wheel, mats)
	for at: Vector3 in [SPEEDO, CLOCK]: _dial(at, 10 if at == SPEEDO else 12)
	speed = _hand(world, SPEEDO, mats, .046, .004)
	hours = _hand(world, CLOCK, mats, .026, .006)
	minutes = _hand(world, CLOCK, mats, .042, .004)


func tick(turned: float, kmh: float, hour: float) -> void:  # turned: the steering wheel's angle, + to the left
	wheel.basis = _face(.45) * Basis(Vector3.BACK, turned)
	speed.basis = _face(.25) * Basis(Vector3.BACK, SWEEP / 2.0 - SWEEP * clampf(kmh / TOP_KMH, 0.0, 1.0))
	hours.basis = _face(.25) * Basis(Vector3.BACK, -TAU * hour / 12.0)
	minutes.basis = _face(.25) * Basis(Vector3.BACK, -TAU * fmod(hour, 1.0))


static func _face(lean: float) -> Basis:  # turned to the driver: x to the right as the driver sees it, y up, z out of it towards the eyes; lean: tipped back, radians
	return Basis(Vector3.LEFT, Vector3(0, cos(lean), sin(lean)), Vector3(0, sin(lean), -cos(lean)))


func _facing(at: Vector3, lean: float) -> Node3D:
	var n := Node3D.new()
	n.transform = Transform3D(_face(lean), at)
	add_child(n)
	return n


func _add(col: String, tris: PackedVector3Array, a := 1.0, low := true, to := solid) -> void:  # low: darker towards the floor, where little daylight comes
	for v in tris:
		var c := Color(col) * (lerpf(.5, .85, smoothstep(.3, 1.0, v.y)) if low else .85)
		c.a = a
		to[0].append(v)
		to[1].append(c)


func _put(world: WorldView, node: Node3D, mats: Array) -> void:  # what has been added since the last time becomes node's meshes
	for i in 2:
		var b: Array = [solid, marks][i]
		if b[0].is_empty(): continue
		var mi := MeshInstance3D.new()
		mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, b[0], b[1])
		mi.material_override = mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	solid = [PackedVector3Array(), PackedColorArray()]
	marks = [PackedVector3Array(), PackedColorArray()]


func _lining(model: Dictionary) -> void:  # the body's own panels round the cabin, from the inside: headliner and posts pale, doors dark
	var b: PackedVector3Array = model.B
	var n: PackedVector3Array = model.normals.B
	for i in range(0, b.size(), 3):
		var mid := (b[i] + b[i + 1] + b[i + 2]) / 3.0
		if mid.z > .98 or mid.z < -2.06 or mid.y < .36: continue
		var t := PackedVector3Array()
		for j in 3:
			var out := n[i + j] * signf(n[i + j].dot(b[i + j] - Vector3(0, .9, clampf(b[i + j].z, -1.6, .2))))
			t.append(b[i + j] - out * LINING)
		_add(HEADLINER if mid.y > BELT + .02 else DARK, t)


static func _sweep(line: Array, x0: float, x1: float) -> PackedVector3Array:  # a line of [z, y] drawn out from x0 to x1
	var out := PackedVector3Array()
	for i in line.size() - 1:
		var a := Vector3(0, line[i][1], line[i][0])
		var b := Vector3(0, line[i + 1][1], line[i + 1][0])
		var p := Vector3(x0, 0, 0)
		var q := Vector3(x1, 0, 0)
		out.append_array([a + p, a + q, b + q, a + p, b + q, b + p])
	return out


func _dash() -> void:
	_add(DARK, _sweep([[1.02, .985], [.74, .955], [.66, .935], [.635, .9]], -.8, .8))  # the top, up to the windscreen
	_add(DASH, _sweep([[.635, .9], [.625, .78], [.655, .7], [.7, .55], [.95, .36], [.98, .3]], -.8, .8))
	_add(TRIM, _sweep([[.634, .845], [.624, .842], [.62, .83], [.629, .826]], -.79, .79))  # a strip along it
	_add(TRIM, _sweep([[.628, .735], [.622, .73], [.63, .722]], -.7, -.22))  # the glove box's gap
	_add(TRIM, MeshKit.cbox(.1, .014, .012, Vector3(-.46, .705, .64)))
	# the hood over the dials: open towards the driver
	_add(DARK, _sweep([[.76, .965], [.65, .995], [.55, .985], [.55, .977], [.65, .985]], .17, .55))
	for x: float in [.17, .55]: _add(DARK, MeshKit.quads([Vector3(x, .985, .55), Vector3(x, .995, .65), Vector3(x, .965, .76), Vector3(x, .84, .66), Vector3(x, .85, .59)], [[0, 1, 2, 3], [0, 3, 4, 0]]))
	_add("#0c0d0f", _sweep([[.65, .985], [.618, .83]], .175, .545))
	# the middle: vents, the radio, three knobs, and down to the console between the seats
	for x: float in [.11, -.03, .7, -.7]:
		_add(TRIM, MeshKit.cbox(.12 if absf(x) < .5 else .1, .05, .02, Vector3(x, .878, .632)))
		for k in 3: _add(DASH, MeshKit.cbox(.1 if absf(x) < .5 else .085, .004, .02, Vector3(x, .864 + k * .014, .628)))
	_add(DARK, _sweep([[.62, .84], [.585, .8], [.585, .6], [.5, .47], [-.35, .44], [-.35, .3]], -.12, .16))
	for x: float in [-.12, .16]: _add(DARK, MeshKit.quads([Vector3(x, .84, .7), Vector3(x, .8, .585), Vector3(x, .6, .585), Vector3(x, .47, .5), Vector3(x, .3, .5), Vector3(x, .3, .95), Vector3(x, .44, -.35), Vector3(x, .3, -.35)], [[0, 1, 2, 5], [2, 3, 4, 5], [3, 6, 7, 4]]))
	_add(TRIM, MeshKit.cbox(.2, .055, .012, Vector3(.02, .755, .583)))
	_add("#3f7a4c", MeshKit.cbox(.075, .018, .004, Vector3(.02, .764, .575)), PAINTED, false, marks)  # the radio's window
	for x: float in [-.06, .02, .1]:
		_add(TRIM, MeshKit.xf(MeshKit.cylinder(.02, .022, .025, 10), Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(x, .68, .575))))
		_add(HEADLINER, MeshKit.cbox(.003, .016, .003, Vector3(x, .686, .561)))
	_add(TRIM, MeshKit.xf(MeshKit.cylinder(.012, .05, .12, 8), Transform3D(Basis(), Vector3(.02, .53, .3))))  # the gear lever's boot and knob
	_add(TRIM, MeshKit.bar(Vector3(.02, .58, .3), Vector3(.02, .68, .28), .014))
	_add(TRIM, MeshKit.xf(MeshKit.icosphere(), Transform3D(Basis.from_scale(Vector3(.024, .03, .024)), Vector3(.02, .7, .275))))
	_add(TRIM, MeshKit.bar(Vector3(-.03, .47, -.2), Vector3(-.03, .55, .08), .03))  # the handbrake
	_add(CARPET, MeshKit.box(-.8, .8, .3, .32, -1.4, 1.0))  # the floor


func _doors() -> void:
	for s: float in [-1.0, 1.0]:
		_add(DARK, _sweep([[.62, .955], [-1.3, .965]], s * .8, s * .755))  # the sill under the window
		_add(DARK, _sweep([[.62, .955], [.62, .9]], s * .8, s * .755))
		_add(DARK, MeshKit.box(minf(s * .775, s * .8), maxf(s * .775, s * .8), .3, .955, -1.5, .7))
		for z: float in [.62, -.3]:  # front and back door: a cloth panel, an armrest, a handle and a window winder
			var l := .82
			_add(CLOTH, MeshKit.box(minf(s * .762, s * .8), maxf(s * .762, s * .8), .7, .9, z - l + .06, z - .12))
			_add(DARK, MeshKit.box(minf(s * .71, s * .8), maxf(s * .71, s * .8), .64, .69, z - l + .1, z - .2))
			_add("#9a9c9e", MeshKit.cbox(.014, .02, .1, Vector3(s * .757, .84, z - .2)))
			_add(TRIM, MeshKit.xcyl(.022, .03, Vector3(s * .765, .6, z - .3), 10))
			_add(TRIM, MeshKit.bar(Vector3(s * .752, .6, z - .3), Vector3(s * .752, .64, z - .4), .016))


func _seats() -> void:
	for x: float in [.38, -.38]:
		_add(CLOTH, MeshKit.xf(MeshKit.prism([.25, -.35, .24, .4], [.23, -.35, .22, .55]), Transform3D(Basis(), Vector3(x, 0, 0))))
		var back := Transform3D(Basis(Vector3.RIGHT, -.3), Vector3(x, .5, -.36))
		_add(CLOTH, MeshKit.xf(MeshKit.prism([.24, -.07, .05, 0], [.2, -.05, .04, .56]), back))
		for s: float in [-1.0, 1.0]: _add(DARK, MeshKit.xf(MeshKit.box(s * .2 - .035, s * .2 + .035, .04, .46, -.05, .09), back))  # its bolsters
		for s: float in [-1.0, 1.0]: _add("#9a9c9e", MeshKit.xf(MeshKit.cbox(.01, .08, .01, Vector3(s * .06, .59, 0)), back))
		_add(CLOTH, MeshKit.xf(MeshKit.prism([.12, -.04, .03, .62], [.1, -.03, .03, .75]), back))
	_add(CLOTH, MeshKit.prism([.72, -1.35, -.85, .4], [.7, -1.35, -.88, .54]))
	_add(CLOTH, MeshKit.xf(MeshKit.prism([.72, -.07, .06, 0], [.66, -.05, .04, .5]), Transform3D(Basis(Vector3.RIGHT, -.3), Vector3(0, .5, -1.32))))
	_add(CARPET, MeshKit.box(-.74, .74, .6, .62, -2.05, -1.4))  # the boot's floor


func _mirrors() -> void:
	var turned := Transform3D(Basis(Vector3.UP, .32) * Basis(Vector3.RIGHT, .1), Vector3(.0, 1.305, .43))  # towards the driver
	_add(TRIM, MeshKit.xf(MeshKit.cbox(.25, .075, .025), turned))
	_add("#ffffff", MeshKit.xf(MeshKit.quads([Vector3(-.117, -.03, -.0135), Vector3(.117, -.03, -.0135), Vector3(.117, .03, -.0135), Vector3(-.117, .03, -.0135)], [[0, 1, 2, 3]]), turned), MIRROR, false)
	_add(TRIM, MeshKit.bar(Vector3(0, 1.31, .44), Vector3(0, 1.365, .46), .016))
	for s: float in [-1.0, 1.0]:  # the sun visors, folded up
		_add(HEADLINER, MeshKit.xf(MeshKit.cbox(.4, .016, .15), Transform3D(Basis(Vector3.RIGHT, .12), Vector3(s * .33, 1.372, .24))))


func _wheel() -> void:  # in the wheel's own plane: x right, y up, z towards the driver
	const N := 28
	const M := 6
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * i / N
		var b := TAU * j / M
		return Vector3(cos(a), sin(a), 0) * (RIM + .0135 * cos(b)) + Vector3(0, 0, .0135 * sin(b))
	var ring := PackedVector3Array()
	for i in N:
		for j in M: ring.append_array([at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j), at.call(i + 1, j + 1), at.call(i, j + 1)])
	_add(TRIM, ring, 1.0, false)
	for a: float in [.12, PI - .12, -PI / 2]: _add(TRIM, MeshKit.bar(Vector3(0, -.01, -.015), Vector3(cos(a), sin(a), 0) * RIM + Vector3(0, 0, -.004), .034, .014), 1.0, false)
	_add(DARK, MeshKit.prism([.075, -.03, .01, -.055], [.09, -.03, .01, .045]), 1.0, false)
	_add(TRIM, MeshKit.xf(MeshKit.cylinder(.03, .045, .2, 10), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -.12))), 1.0, false)


func _dial(at: Vector3, ticks: int) -> void:  # its marks: round the clock, or from 0 to TOP_KMH
	for i in ticks:
		var a := -TAU * i / ticks if ticks == 12 else SWEEP / 2.0 - SWEEP * i / (ticks - 1)
		_add(LIT, MeshKit.xf(MeshKit.cbox(.003, .009, .001, Vector3(0, DIAL, 0)), Transform3D(_face(.25) * Basis(Vector3.BACK, a), at)), PAINTED, false, marks)


func _hand(world: WorldView, at: Vector3, mats: Array, length: float, w: float) -> Node3D:
	if marks[0].size(): _put(world, self, mats)
	var n := _facing(at, .25)
	_add(LIT, MeshKit.box(-w / 2, w / 2, -.008, length, .002, .003), PAINTED, false, marks)
	_put(world, n, mats)
	return n
