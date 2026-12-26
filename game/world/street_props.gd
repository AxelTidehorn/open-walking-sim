# Small street props from boxes and bars, local space: y up, the front of the thing towards +z, standing on y = 0.
# Each model is a dict of triangle lists by part; the generator colours the parts (Swedish: galvanised steel, Falu red, dark green wheelie bins).
class_name StreetProps


static func mailbox() -> Dictionary:  # a letter box on a wooden post at the road edge; the box colour is per instance
	return {P = MeshKit.box(-.04, .04, 0, 1.05, -.04, .04),
		B = MeshKit.prism([.17, -.08, .08, 1.0], [.15, -.07, .07, 1.2]),
		S = MeshKit.box(-.1, .1, 1.1, 1.13, .08, .09)}  # the slot


static func bin() -> Dictionary:  # a 240 litre wheelie bin; the body colour is per instance
	return {B = MeshKit.prism([.26, -.31, .31, .08], [.31, -.36, .36, .98]),
		L = MeshKit.box(-.33, .33, .98, 1.05, -.38, .38),
		W = MeshKit.box(-.3, .3, 0, .16, -.34, -.2)}  # wheel axle block


static func _ring(r: float, at: Vector3, parts: int) -> PackedVector3Array:  # a bike wheel standing in the yz plane, as a ring of bars
	var o := PackedVector3Array()
	for i in parts:
		var a0 := TAU * i / parts
		var a1 := TAU * (i + 1) / parts
		o.append_array(MeshKit.bar(at + Vector3(0, sin(a0) * r, cos(a0) * r), at + Vector3(0, sin(a1) * r, cos(a1) * r), .035))
	return o


static func bike() -> Dictionary:  # a dutch-style town bike, frame colour per instance
	var f := PackedVector3Array()
	var bb := Vector3(0, .32, 0)
	var rear := Vector3(0, .34, -.52)
	var front := Vector3(0, .34, .52)
	var seat := Vector3(0, .93, -.2)
	var head := Vector3(0, .98, .38)
	for e in [[rear, bb], [bb, seat], [seat, rear], [seat, head], [bb, head], [head, front]]: f.append_array(MeshKit.bar(e[0], e[1], .04))
	return {W = _ring(.34, rear, 10) + _ring(.34, front, 10), F = f,
		K = MeshKit.box(-.05, .05, .96, 1.0, -.38, -.08) + MeshKit.bar(Vector3(-.28, 1.04, .38), Vector3(.28, 1.04, .38), .03)}  # saddle, handlebar


static func bench() -> Dictionary:  # a park bench: wooden slats on two steel ends, facing +z
	var wood := PackedVector3Array()
	for z in [-.05, .1, .25]: wood.append_array(MeshKit.box(-.8, .8, .43, .47, z, z + .12))
	for y in [.7, .82]: wood.append_array(MeshKit.box(-.8, .8, y, y + .1, -.1, -.07))
	var steel := PackedVector3Array()
	for sx in [-.72, .72]:
		steel.append_array(MeshKit.box(sx - .03, sx + .03, 0, .43, .0, .06) + MeshKit.box(sx - .03, sx + .03, 0, .43, .3, .36))
		steel.append_array(MeshKit.bar(Vector3(sx, .43, -.08), Vector3(sx, .9, -.12), .05))
	return {Wd = wood, Mt = steel}


static func shelter() -> Dictionary:  # a bus shelter: flat roof on steel posts, glass back and ends, a bench inside; open towards +z
	var steel := PackedVector3Array()
	for sx in [-1.45, 1.45]:
		for z in [-.7, .7]: steel.append_array(MeshKit.box(sx - .04, sx + .04, 0, 2.45, z - .04, z + .04))
	steel.append_array(MeshKit.box(-1.6, 1.6, 2.45, 2.55, -.85, .85))
	return {Mt = steel,
		G = MeshKit.box(-1.45, 1.45, .1, 2.4, -.72, -.68) + MeshKit.box(-1.47, -1.43, .1, 2.4, -.7, .7) + MeshKit.box(1.43, 1.47, .1, 2.4, -.7, .7),
		Wd = MeshKit.box(-1.1, 1.1, .45, .5, -.6, -.2)}


static func sign_pole(h := 2.6) -> PackedVector3Array: return MeshKit.box(-.03, .03, 0, h, -.03, .03)


static func bus_sign() -> Dictionary:  # the blue bus-stop sign with a white bus, on a galvanised pole
	return {Pole = sign_pole(), Blue = MeshKit.box(-.25, .25, 2.05, 2.55, .035, .06), White = MeshKit.box(-.17, .17, 2.2, 2.4, .06, .075)}


static func delineator() -> Dictionary:  # VGU 2024 (consultation version) 12.2.2.1: white, 1.05 m, a .25 m black band with the reflector's middle at .8; oblong ahead (+z), two round behind
	var o := PackedVector3Array()
	for y in [.75, .85]: o.append_array(MeshKit.xf(MeshKit.cylinder(.03, .03, .01, 8), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, y, -.035))))
	return {White = MeshKit.box(-.05, .05, 0, .675, -.03, .03) + MeshKit.box(-.05, .05, .925, 1.05, -.03, .03), Black = MeshKit.box(-.051, .051, .675, .925, -.031, .031),
		Glass = MeshKit.box(-.0225, .0225, .71, .89, .03, .04) + o}


static func snow_stake() -> Dictionary:  # orange, its white reflector .2 m high at about a metre; the length is our guess
	return {Pole = MeshKit.box(-.018, .018, -.2, 1.7, -.018, .018), Glass = MeshKit.box(-.021, .021, .95, 1.15, -.021, .021)}


static func parking_sign() -> Dictionary:  # the blue P sign: a square with a white P
	return {Pole = sign_pole(2.4), Blue = MeshKit.box(-.3, .3, 1.8, 2.4, .035, .06),
		White = MeshKit.box(-.14, -.07, 1.92, 2.28, .06, .075) + MeshKit.box(-.14, .12, 2.21, 2.28, .06, .075) + MeshKit.box(-.14, .12, 2.07, 2.14, .06, .075) + MeshKit.box(.05, .12, 2.07, 2.28, .06, .075)}


static func flagpole() -> Dictionary:  # a white garden flagpole with the Swedish flag, flying along +x
	var cross := MeshKit.box(.05, 1.25, 5.88, 6.02, -.013, .013) + MeshKit.box(.38, .52, 5.6, 6.35, -.013, .013)
	return {Pole = MeshKit.box(-.035, .035, 0, 6.5, -.035, .035) + MeshKit.box(-.05, .05, 6.5, 6.58, -.05, .05),
		Blue = MeshKit.box(.05, 1.25, 5.6, 6.35, -.01, .01), Yellow = cross}


static func trampoline() -> Dictionary:  # round, 3.5 m: black net, padded rim, six legs
	var pad := PackedVector3Array()
	var legs := PackedVector3Array()
	for i in 16: pad.append_array(MeshKit.bar(Vector3(sin(TAU * i / 16) * 1.75, .8, cos(TAU * i / 16) * 1.75), Vector3(sin(TAU * (i + 1) / 16) * 1.75, .8, cos(TAU * (i + 1) / 16) * 1.75), .18, .08))
	for i in 6: legs.append_array(MeshKit.bar(Vector3(sin(TAU * i / 6) * 1.7, 0, cos(TAU * i / 6) * 1.7), Vector3(sin(TAU * i / 6) * 1.7, .8, cos(TAU * i / 6) * 1.7), .05))
	return {Net = MeshKit.xf(MeshKit.cylinder(1.68, 1.68, .02, 16), Transform3D(Basis.IDENTITY, Vector3(0, .8, 0))), Pad = pad, Leg = legs}


static func woodpile() -> Dictionary:  # a stack of split logs between two posts, ends facing +z
	var logs := PackedVector3Array()
	for row in 6:
		for col in 10: logs.append_array(MeshKit.xf(MeshKit.cylinder(.075, .075, .55, 6), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-.7 + col * .155 + (row % 2) * .07, .1 + row * .14, 0))))
	return {Logs = logs, Post = MeshKit.box(-.82, -.78, 0, 1.0, -.1, -.06) + MeshKit.box(.78, .82, 0, 1.0, -.1, -.06) + MeshKit.box(-.82, -.78, 0, 1.0, .06, .1) + MeshKit.box(.78, .82, 0, 1.0, .06, .1)}


static func playhouse() -> Dictionary:  # a child's playhouse: Falu red, white corners, a door in the +z face
	return {Wall = MeshKit.box(-.8, .8, 0, 1.45, -.8, .8), Roof = MeshKit.prism([1.0, -1.0, 1.0, 1.45], [.03, -1.0, 1.0, 2.05]),
		Trim = MeshKit.box(-.2, .2, 0, 1.05, .8, .83) + MeshKit.box(-.82, -.74, 0, 1.45, .74, .82) + MeshKit.box(.74, .82, 0, 1.45, .74, .82)}


static func garden_set() -> Dictionary:  # a table, four chairs and a parasol; the parasol cloth colour is per instance
	var wood := MeshKit.box(-.55, .55, .72, .76, -.45, .45)
	var steel := PackedVector3Array()
	for sx in [-.5, .5]:
		for sz in [-.4, .4]: steel.append_array(MeshKit.box(sx - .025, sx + .025, 0, .72, sz - .025, sz + .025))
	for k in [[0.0, .8, 0.0], [0.0, -.8, PI], [-.9, 0.0, -PI / 2], [.9, 0.0, PI / 2]]:
		var t := Transform3D(Basis(Vector3.UP, k[2]), Vector3(k[0], 0, k[1]))
		wood.append_array(MeshKit.xf(MeshKit.box(-.22, .22, .43, .46, -.22, .22) + MeshKit.box(-.22, .22, .46, .85, -.24, -.21), t))
		steel.append_array(MeshKit.xf(MeshKit.box(-.2, .2, 0, .43, -.2, -.17) + MeshKit.box(-.2, .2, 0, .43, .17, .2), t))
	steel.append_array(MeshKit.box(-.02, .02, .76, 2.3, -.02, .02))
	return {Wd = wood, Mt = steel, Cloth = MeshKit.xf(MeshKit.cylinder(0, 1.3, .4, 8), Transform3D(Basis.IDENTITY, Vector3(0, 2.4, 0)))}


# the digits as bold strokes (x, y in -1..1), so they read as a road sign's lettering and not as a display
const _DIGIT := {0: [[[0, 1], [.75, .6], [.85, 0], [.75, -.6], [0, -1], [-.75, -.6], [-.85, 0], [-.75, .6], [0, 1]]],
	1: [[[-.45, .6], [.15, 1], [.15, -1]]],
	2: [[[-.8, .6], [-.4, 1], [.4, 1], [.8, .6], [.8, .2], [-.8, -1], [.85, -1]]],
	3: [[[-.8, .75], [-.4, 1], [.4, 1], [.8, .6], [.4, .05], [-.1, .05]], [[.4, .05], [.85, -.45], [.4, -1], [-.4, -1], [-.8, -.75]]],
	4: [[[.35, -1], [.35, 1], [-.85, -.4], [.9, -.4]]],
	5: [[[.75, 1], [-.6, 1], [-.7, .1], [.1, .3], [.65, 0], [.8, -.5], [.4, -1], [-.4, -1], [-.8, -.8]]],
	6: [[[.7, .85], [.3, 1], [-.3, 1], [-.75, .5], [-.85, -.3], [-.6, -.9], [0, -1], [.6, -.85], [.8, -.35], [.55, .05], [0, .15], [-.55, -.05], [-.82, -.35]]],
	7: [[[-.85, 1], [.85, 1], [-.1, -1]]],
	8: [[[0, .05], [-.6, .35], [-.6, .8], [0, 1], [.6, .8], [.6, .35], [0, .05], [-.75, -.35], [-.6, -.85], [0, -1], [.6, -.85], [.75, -.35], [0, .05]]],
	9: [[[-.7, -.85], [-.3, -1], [.3, -1], [.75, -.5], [.85, .3], [.6, .9], [0, 1], [-.6, .85], [-.8, .35], [-.55, -.05], [0, -.15], [.55, .05], [.82, .35]]]}


static func _digit(d: int, cx: float, y: float, sx := .05) -> PackedVector3Array:  # a digit 2 sx wide, .22 high, centred at cx, y, on the sign's face
	var o := PackedVector3Array()
	for line in _DIGIT[d]:
		for i in line.size() - 1:
			var a := Vector3(cx + line[i][0] * sx, y + line[i][1] * .11, .062)
			var b := Vector3(cx + line[i + 1][0] * sx, y + line[i + 1][1] * .11, .062)
			o.append_array(MeshKit.bar(a, b, .012, .045))
	return o


static func speed_sign(v: int) -> Dictionary:  # a round sign, thick red ring and yellow face, the limit in km/h, on a galvanised pole
	var face := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 2.3, 0))
	var digits := PackedVector3Array()
	if v >= 100: for k in 3: digits.append_array(_digit(str(v)[k].to_int(), (k - 1) * .115, 2.3, .042))
	else: digits = _digit(v / 10, -.07, 2.3) + _digit(v % 10, .075, 2.3)
	return {Pole = sign_pole(2.3) + _plate(24, .345, 2.3, .015), Red = MeshKit.xf(MeshKit.cylinder(.34, .34, .03, 24), face.translated(Vector3(0, 0, .03))),
		White = MeshKit.xf(MeshKit.cylinder(.235, .235, .03, 24), face.translated(Vector3(0, 0, .04))), Black = digits}


# a flat plate of n corners (circumradius r) facing +z at height y, z in front of the pole; spin turns it in its plane.
# n = 3 points down (give way), 4 is a diamond, 8 an octagon with a corner down (spin TAU / 16 for flat top and bottom)
# In the pole's part, a hair wider and behind: the bare metal back of a sign
static func _plate(n: int, r: float, y: float, z: float, spin := 0.0) -> PackedVector3Array:
	return MeshKit.xf(MeshKit.cylinder(r, r, .02, n), Transform3D(Basis(Vector3.FORWARD, spin) * Basis(Vector3.RIGHT, PI / 2), Vector3(0, y, z)))


static func give_way_sign() -> Dictionary:  # väjningsplikt: a triangle on its point, red border, yellow face (side .9 m)
	return {Pole = sign_pole(2.45) + _plate(3, .525, 2.25, .035), Red = _plate(3, .52, 2.25, .045), Face = _plate(3, .38, 2.25, .057)}


static func stop_sign() -> Dictionary:  # stopplikt: a red octagon, white rim and STOP
	var px := .016
	return {Pole = sign_pole(2.5) + _plate(8, .405, 2.2, .035, TAU / 16), White = _plate(8, .4, 2.2, .045, TAU / 16), Red = _plate(8, .37, 2.2, .057, TAU / 16),
		Text = _text("STOP", -(4 * 6 - 1) * px / 2, 2.2 - 3.5 * px, px, .068)}


static func priority_sign() -> Dictionary:  # huvudled: a yellow square on its corner with a white rim
	return {Pole = sign_pole(2.55) + _plate(4, .425, 2.2, .035), White = _plate(4, .42, 2.2, .045), Face = _plate(4, .3, 2.2, .057)}


static func town_sign(text: String) -> Dictionary:  # ortnamn: white on blue, on two posts, over the verge
	var T := Signs.type(text, "arimo", .2, 1.72, .062)
	var w := _wide(T) / 2 + .16
	return {Pole = MeshKit.box(-w + .2, -w + .26, 0, 2.05, -.03, .03) + MeshKit.box(w - .26, w - .2, 0, 2.05, -.03, .03) + MeshKit.box(-w, w, 1.58, 2.06, .031, .04),
		White = MeshKit.box(-w, w, 1.58, 2.06, .04, .05) + T, Blue = MeshKit.box(-w + .025, w - .025, 1.605, 2.035, .045, .056)}


static func way_sign(local: bool, text: String) -> Dictionary:  # vägvisare: an arrow of a board pointing along +x, the same on both sides; white on blue, to something local black on white
	var T := Signs.type(text, "arimo", .15, 1.95, .047)
	var w := _wide(T) / 2 + .12
	var back := func(v: PackedVector3Array) -> PackedVector3Array: return MeshKit.xf(v, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	var arrow := func(d: float, z: float, x: float) -> PackedVector3Array:  # d in from the edge; x -1 points the other way
		var o := PackedVector3Array()
		var p := [Vector2(-w + d, 1.84 + d), Vector2(w, 1.84 + d), Vector2(w + .2 - d * 1.4, 2.025), Vector2(w, 2.21 - d), Vector2(-w + d, 2.21 - d)].map(func(q: Vector2) -> Vector2: return Vector2(q.x * x, q.y))
		for i in range(1, 4): Signs._tri(o, p[0], p[i], p[i + 1], z)
		return o
	var rim: PackedVector3Array = arrow.call(0.0, .035, 1.0) + back.call(arrow.call(0.0, .035, -1.0))
	var face: PackedVector3Array = arrow.call(.02, .041, 1.0) + back.call(arrow.call(.02, .041, -1.0))
	var out := {Pole = sign_pole(2.25)}
	out[&"Black" if local else &"White"] = rim + T + back.call(T)
	out[&"White" if local else &"Blue"] = face
	return out


static func _wide(t: PackedVector3Array) -> float:
	var x0 := INF
	var x1 := -INF
	for p in t: x0 = minf(x0, p.x); x1 = maxf(x1, p.x)
	return x1 - x0


# The moose on the warning sign, walking left, -1..1 across; drawn here by eye
const _MOOSE := [[-.98, .2], [-.8, .36], [-.72, .5], [-.95, .62], [-.98, .86], [-.88, .72], [-.8, .92], [-.72, .7], [-.6, .9], [-.58, .62], [-.5, .5], [-.3, .56], [-.12, .6], [.3, .46], [.62, .44], [.78, .3], [.8, .06],
	[.7, -.2], [.76, -.5], [.7, -.95], [.58, -.95], [.6, -.5], [.44, -.18], [.4, -.95], [.28, -.95], [.24, -.1], [-.14, -.12], [-.18, -.95], [-.3, -.95], [-.32, -.3], [-.4, -.95], [-.52, -.95], [-.46, 0], [-.56, .22], [-.74, .16], [-.9, .08]]


static func moose_sign() -> Dictionary:  # varning för älg: a yellow triangle on its base, red border
	var line := PackedVector2Array()
	for q in _MOOSE: line.append(Vector2(q[0], q[1]) * .2 + Vector2(0, 2.17))
	var black := PackedVector3Array()
	var t := Geometry2D.triangulate_polygon(line)
	for i in range(0, t.size(), 3): Signs._tri(black, line[t[i]], line[t[i + 1]], line[t[i + 2]], .072)
	return {Pole = sign_pole(2.4) + _plate(3, .525, 2.25, .035, PI), Red = _plate(3, .52, 2.25, .045, PI), Face = _plate(3, .4, 2.25, .057, PI), Black = black}


static func picnic_table() -> PackedVector3Array:  # the Swedish rest place's: planks, a bench along each side built on to it, x along the table
	var o := MeshKit.box(-.9, .9, .72, .76, -.37, -.13) + MeshKit.box(-.9, .9, .72, .76, -.12, .12) + MeshKit.box(-.9, .9, .72, .76, .13, .37)
	for z in [-.72, .72]: o.append_array(MeshKit.box(-.9, .9, .42, .46, z - .13, z + .13))
	for x in [-.6, .6]:
		o.append_array(MeshKit.box(x - .035, x + .035, .33, .42, -.82, .82) + MeshKit.box(x - .035, x + .035, .63, .72, -.36, .36))
		for z in [-1.0, 1.0]: o.append_array(MeshKit.bar(Vector3(x, 0, z * .62), Vector3(x, .72, z * .26), .07))
	return o


static func crossing_sign() -> Dictionary:  # övergångsställe: a blue square, a white triangle and a walker, the same face both ways
	var face := {Blue = _plate(4, .42, 2.2, .045, PI / 4), White = _plate(3, .22, 2.2, .057, PI),
		Black = MeshKit.box(-.016, .016, 2.16, 2.26, .064, .07) + MeshKit.box(-.018, .018, 2.28, 2.32, .064, .07)
			+ MeshKit.bar(Vector3(0, 2.17, .067), Vector3(-.045, 2.11, .067), .018, .006) + MeshKit.bar(Vector3(0, 2.17, .067), Vector3(.045, 2.11, .067), .018, .006)}
	var back := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	for k in face: face[k] = face[k] + MeshKit.xf(face[k], back)
	face.Pole = sign_pole(2.45)
	return face


static func cabinet() -> Dictionary:  # a grey-green cable cabinet on a low base, doors in the +z face
	return {Base = MeshKit.box(-.55, .55, 0, .15, -.25, .25), Body = MeshKit.box(-.5, .5, .15, 1.5, -.22, .22),
		Cap = MeshKit.box(-.54, .54, 1.5, 1.58, -.26, .26), Warning = PackedVector3Array([Vector3(.1,1,.229),Vector3(.4,1,.229),Vector3(.25,1.259,.229)]),
		Seam = MeshKit.bar(Vector3(.271,1.179,.241),Vector3(.221,1.081,.241),.018)
			+ MeshKit.bar(Vector3(.221,1.081,.241),Vector3(.28,1.104,.241),.018)
			+ MeshKit.bar(Vector3(.28,1.104,.241),Vector3(.245,1.023,.241),.018)
			+ MeshKit.box(-.01, .01, .2, 1.45, .22, .23) + MeshKit.box(-.4, .4, .75, .77, .22, .23)}


# ---------- name signs on shop and service fronts ----------
# A 5 x 7 pixel font, capitals only (ÅÄÖ carry their dots in the top row over a shorter body); other characters are a space.
const _FONT := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"], "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."], "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"], "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"], "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."], "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"], "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"], "N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."], "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"], "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."], "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."], "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."], "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."], "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"Å": ["..#..", ".....", ".###.", "#...#", "#####", "#...#", "#...#"], "Ä": [".#.#.", ".....", ".###.", "#...#", "#####", "#...#", "#...#"],
	"Ö": [".#.#.", ".....", ".###.", "#...#", "#...#", "#...#", ".###."], "-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."]}


static func _text(line: String, x0: float, y0: float, px: float, z: float) -> PackedVector3Array:  # one line, left edge x0, baseline y0; each run of lit pixels in a row is one quad
	var o := PackedVector3Array()
	for i in line.length():
		var g: Array = _FONT.get(line[i], [])
		for r in g.size():
			var row: String = g[r]
			var c := 0
			while c < 5:
				if row[c] != "#": c += 1; continue
				var e := c
				while e < 5 and row[e] == "#": e += 1
				var a := x0 + (i * 6 + c) * px
				var b := x0 + (i * 6 + e) * px
				var y1 := y0 + (7 - r) * px
				o.append_array([Vector3(a, y1 - px, z), Vector3(b, y1 - px, z), Vector3(b, y1, z), Vector3(a, y1 - px, z), Vector3(b, y1, z), Vector3(a, y1, z)])
				c = e
	return o


static func name_sign(text: String, max_w: float, px := .046) -> Dictionary:  # a board on a facade (px: the font pixel, .046 = letters 0.32 m high), back on z = 0, face towards +z, bottom edge at y = 0, centred on x = 0
	var lines := [text.to_upper()]
	var width := func(ls: Array, p: float) -> float: return (ls.map(func(l: String) -> int: return l.length()).max() * 6 + 3) * p
	if width.call(lines, px) > max_w and text.contains(" "):  # two lines, split at the space nearest the middle
		var t: String = lines[0]
		var best := -1
		for i in t.length():
			if t[i] == " " and (best < 0 or absi(i - t.length() / 2) < absi(best - t.length() / 2)): best = i
		lines = [t.substr(0, best), t.substr(best + 1)]
	px = minf(px, max_w / ((lines.map(func(l: String) -> int: return l.length()).max() * 6 + 3)))
	var w: float = width.call(lines, px)
	var h := (lines.size() * 10 + 1) * px
	var o := PackedVector3Array()
	for k in lines.size():
		var l: String = lines[k]
		o.append_array(_text(l, -(l.length() * 6 - 1) * px / 2, h - (k + 1) * 10 * px + px, px, .085))
	return {Board = MeshKit.box(-w / 2, w / 2, 0, h, 0, .08), Text = o, w = w, h = h}
