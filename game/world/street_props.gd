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


static func parking_sign() -> Dictionary:  # the blue P sign: a square with a white P
	return {Pole = sign_pole(2.4), Blue = MeshKit.box(-.3, .3, 1.8, 2.4, .035, .06),
		White = MeshKit.box(-.14, -.07, 1.92, 2.28, .06, .075) + MeshKit.box(-.14, .12, 2.21, 2.28, .06, .075) + MeshKit.box(-.14, .12, 2.07, 2.14, .06, .075) + MeshKit.box(.05, .12, 2.07, 2.28, .06, .075)}
