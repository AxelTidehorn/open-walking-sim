# Flat-coloured birds, facing +Z. Dimensions below in millimetres, feet or waterline at y=0.
# Each species is one mesh. Vertex alpha selects a moving part in birds.gdshaderinc.
extends RefCounted

const BLACK := Color("#171c26")
const WHITE := Color("#f7f3df")
const BLUE := Color("#396bb1")
const GOLD := Color("#f1cf38")
const ORANGE := Color("#f9a424")
const FEET := Color("#59453e")
const EYE := Color("#090b10")
const SIDES := [-1, 1]

const HEAD := 0.0
const EYES := .16
const TAIL := .4
const WINGS := .65
const BODY := 1.0

var verts := PackedVector3Array()
var colors := PackedColorArray()
var part := BODY
var neck := Vector2.ZERO  # head centre (y, z) in metres
var tempo := 1.0


func _add(tris: PackedVector3Array, color: Color) -> void:
	color.a = part
	for v in tris:
		verts.append(v * .001)
		colors.append(color)


func _oval(color: Color, at: Vector3, radii: Vector3, pitch := 0.0, coarse := false) -> void:
	var basis := Basis(Vector3.RIGHT, pitch) * Basis.from_scale(radii)
	_add(MeshKit.xf(MeshKit.icosphere(coarse), Transform3D(basis, at)), color)


# Cross sections along a curved profile, including the pointed bill and fanned tail.
func _profile(color: Color, rings: Array, sides := 8, bend := false) -> void:
	var prev := PackedVector3Array()
	for i in rings.size():
		var r: Array = rings[i]  # y, z, half width, half depth
		var a: Array = rings[maxi(i - 1, 0)]
		var b: Array = rings[mini(i + 1, rings.size() - 1)]
		var n := Vector3(0, b[1] - a[1], a[0] - b[0]).normalized()
		var cur := PackedVector3Array()
		for j in sides:
			var t := TAU * j / sides
			cur.append(Vector3(r[2] * cos(t), r[0], r[1]) + n * r[3] * sin(t))
		if i > 0:
			for j in sides:
				_add([prev[j-1], prev[j], cur[j], prev[j-1], cur[j], cur[j-1]], color)
				if bend:  # Every vertex on a neck ring turns together. Alpha stores its rest height.
					for k in 6:
						colors[colors.size()-6+k].a = (a[0] if k in [0, 1, 3] else r[0]) * .001
		prev = cur
	# Cap the exposed tip.
	for j in range(1, sides - 1): _add([prev[0], prev[j], prev[j+1]], color)


func _legs(scale: float) -> void:
	for s in SIDES:
		var ankle := Vector3(s * 9, 1, -3) * scale
		_add(MeshKit.bar(ankle, Vector3(s * 9, 28, 4) * scale, 2.5 * scale), FEET)
		for toe in [Vector3(-3, 1, 11), Vector3(4, 1, 9), Vector3(0, 1, -10)]:
			_add(MeshKit.bar(ankle, Vector3(s * 9, 0, 0) * scale + toe * scale, 2 * scale), FEET)


func _eyes(x: float, y: float, z: float, r: float, ring := BLACK) -> void:
	part = EYES if neck != Vector2.ZERO else HEAD
	for s in SIDES:
		var at := Vector3(x * s, y, z)
		_oval(ring, at, Vector3(.65, 1.34, 1.34) * r, 0, true)
		_oval(EYE, at + Vector3(s * .48 * r, 0, 0), Vector3(.52, 1, 1) * r, 0, true)
		_oval(WHITE, at + Vector3(s * .94, .32, .24) * r, Vector3.ONE * r * .24, 0, true)


func _songbird(species: String) -> void:
	var bull := species == "domherre"
	var blue := species == "blames"
	var wing := BLACK if bull else (BLUE if blue else Color("#526780"))
	var back := Color("#969ba3") if bull else Color("#828840")
	tempo = .81 if bull else (1.21 if blue else 1.06)
	_legs(1.0)
	part = TAIL
	_profile(wing, [[41, -21, 8, 6], [37, -57, 8, 3], [34, -88 if not blue else -76, 11, 1.4]])
	part = BODY
	_oval(back, Vector3(0, 46, -10), Vector3(24, 22, 38), -.20)
	_oval(Color("#ed5142") if bull else GOLD, Vector3(0, 41, 5), Vector3(25, 26, 34), -.32)
	if not bull and not blue:
		_oval(BLACK, Vector3(0, 38, 15), Vector3(5, 25, 26), -.40)
	part = WINGS
	for s in SIDES:
		_oval(wing, Vector3(s*20, 45, -15), Vector3(8, 15, 33), -.24)
		_oval(WHITE, Vector3(s*27, 46, -14), Vector3(1.6, 11, 2.6), .4, true)
		_oval(back, Vector3(s*22, 53, -3), Vector3(5.5, 8, 15), -.13, true)
	part = HEAD
	neck = Vector2(.068, .022)
	_oval(WHITE if blue else BLACK, Vector3(0, 68, 22), Vector3(21, 21, 23))
	if bull:
		_profile(BLACK, [[66, 39, 9, 10], [65, 48, 7, 7], [61, 54, 1, 1]])
	else:
		_profile(BLACK, [[67, 40, 5, 5], [66, 58, 1, .6]])
		for s in SIDES:
			_oval(WHITE, Vector3(s*16, 63, 24), Vector3(6, 8.5, 14), .16)
		if blue:
			_oval(BLUE, Vector3(0, 82, 21), Vector3(17, 9, 19))
			_oval(BLACK, Vector3(0, 54, 28), Vector3(16, 5, 14))
			_oval(BLACK, Vector3(0, 70, 23), Vector3(22, 3.3, 23.5), .1)
	_eyes(18.9 if blue else 18.1, 71, 31, 3.2, Color("#403834"))


func _large_bird(magpie: bool) -> void:
	var wing := Color("#214958") if magpie else Color("#313038")
	var k := 1.47 if magpie else 1.0
	tempo = .69 if magpie else .91
	_legs(1.83 * k)
	part = TAIL
	_profile(wing, [[72*k, -47*k, 13*k, 10*k], [69*k, -96*k, 17*k, 6*k],
		[82*k, -348 if magpie else -169, 13*k, 2*k]])
	part = BODY
	_oval(WHITE if magpie else BLACK, Vector3(0, 77, 0)*k, Vector3(42, 42, 75)*k, -.29)
	_oval(BLACK, Vector3(0, 108, 40)*k, Vector3(37, 43, 42)*k, -.5)
	part = WINGS
	for s in SIDES:
		_oval(wing, Vector3(32*s, 84, -25)*k, Vector3(15, 27, 69)*k, -.23)
		if magpie:
			_oval(WHITE, Vector3(38*s, 99, -13)*k, Vector3(10, 15, 41)*k, -.26)
	part = HEAD
	neck = Vector2(.141, .054) * k
	_oval(BLACK, Vector3(0, 141, 54)*k, Vector3(31, 32, 36)*k)
	_profile(BLACK if magpie else ORANGE, [[139*k, 80*k, 10*k, 10*k], [138*k, 100*k, 7*k, 6*k], [134*k, 119*k, 1, 1]])
	_eyes(27*k, 146*k, 68*k, 4.7*k, BLACK if magpie else ORANGE)


func _swan() -> void:
	_oval(WHITE, Vector3(0, 92, -50), Vector3(235, 181, 505))
	_profile(WHITE, [[150, -388, 121, 92], [207, -662, 36, 12]])
	for s in SIDES:
		_oval(Color("#e1e2df"), Vector3(142*s, 189, -110), Vector3(103, 119, 365), .22)
		for i in 3:
			_oval(WHITE, Vector3(s*(162+20*i), 270-47*i, -179), Vector3(46, 61, 281), .32)
	part = HEAD
	_profile(WHITE, [[170, 300, 112, 121], [240, 370, 97, 102], [330, 410, 69, 76],
		[420, 410, 54, 59], [500, 380, 47, 50], [580, 346, 42, 44], [660, 330, 41, 43],
		[725, 344, 42, 43], [776, 389, 45, 46], [794, 450, 49, 48]], 10, true)
	_oval(WHITE, Vector3(0, 793, 484), Vector3(62, 69, 97), .21)
	_oval(BLACK, Vector3(0, 773, 551), Vector3(46, 44, 44))
	_oval(BLACK, Vector3(0, 803, 575), Vector3(31, 31, 33))
	_profile(Color("#f76a22"), [[772, 567, 39, 33], [742, 622, 31, 23], [712, 676, 23, 12]])
	_oval(BLACK, Vector3(0, 710, 674), Vector3(24, 13, 14), .36, true)
	for s in SIDES:
		_oval(BLACK, Vector3(43*s, 786, 542), Vector3(10, 15, 29), .35)
	_eyes(49, 794, 530, 11)


func build(species: String) -> void:
	match species:
		"knolsvan": _swan()
		"skata", "koltrast": _large_bird(species == "skata")
		"talgoxe", "blames", "domherre": _songbird(species)
