# A lakeside swim and a separate rest stop. Metres, facing local +Z.
extends "res://world/town/shape.gd"

const TAR := "433d39"
const PINE := "ab7951"
const BARK := "74533a"
const CANVAS := "cc5728"
const LAKE := "215389"


func make(kind: String) -> Dictionary:
	match kind:
		"badhytt": changing_room()
		"badskylt": swim_sign()
		"livboj": rescue()
		"kanotstall": canoe_rack()
		"badflotte": raft()
		"vindskydd": shelter()
		"grill": fire_pit()
		"rastbord": picnic()
		"talt": tent()
		"ledmarke": waymark()
		_: assert(false, "Unknown outdoor prop " + kind)
	return parts


func changing_room() -> void:
	box(BARK, Vector3(0, .083, 0), Vector3(2.13, .235, 2))
	box(RED, Vector3(0, 1.211, -.09), Vector3(2.06, 2.11, 1.7))
	add(RED, MeshKit.prism([1.03, -.94, .76, 2.26], [.015, -.94, .76, 2.83]))
	for i in 11:
		box("8c352e", Vector3((i - 5) * .181, 1.22, .77), Vector3(.031, 2.087, .035))
	for s in SIDES:
		for i in 9:
			box("93332d", Vector3(1.038 * s, 1.22, -.8 + .18 * i), Vector3(.024, 2.094, .034))
		for z in [-.91, .736]:
			box(CREAM, Vector3(s * 1.015, 1.218, z), Vector3(.116, 2.127, .138))
		box(TAR, Vector3(.606 * s, 2.544, -.04), Vector3(1.443, .091, 2.22), Vector3(0, 0, -.505 * s))
		for z in [-1.15, 1.07]:
			box(CREAM, Vector3(.606 * s, 2.526, z), Vector3(1.44, .145, .053), Vector3(0, 0, -.505 * s))
		box(CREAM, Vector3(s * .488, 1.229, .815), Vector3(.103, 2.09, .088))
	box(TAR, Vector3(0, 1.212, .797), Vector3(.914, 2.016, .055))
	box("487268", Vector3(0, 1.217, .831), Vector3(.844, 1.963, .048))
	for i in 5:
		box("234942", Vector3(0, 1.758 + .079 * i, .86), Vector3(.606, .046, .022))
	box(CREAM, Vector3(0, 2.298, .812), Vector3(1.106, .193, .115))
	box(STEEL, Vector3(.28, 1.144, .899), Vector3(.194, .041, .083))
	box(PLANK, Vector3(0, .126, .979), Vector3(1.087, .132, .334))
	text(LAKE, "OMBYTE", Vector3(0, 2.298, .876), .017)


func swim_sign() -> void:
	drum(STEEL, Vector3.UP * 1.11, .043, 2.32, .043, 8)
	box(LAKE, Vector3(0, 1.942, .051), Vector3(.636, .715, .044))
	box(CREAM, Vector3(0, 1.995, .077), Vector3(.529, .489, .019))
	oval(INK, Vector3(.143, 1.996, .089), Vector3(.05, .05, .014))
	bar(INK, Vector3(-.174, 2.051, .098), Vector3(-.046, 2.129, .098), .041)
	bar(INK, Vector3(-.053, 2.127, .098), Vector3(.107, 1.941, .098), .046)
	bar(INK, Vector3(-.126, 1.926, .098), Vector3(.041, 1.992, .098), .067)
	for row in 2:
		for i in 8:
			var y := 1.805 + row * .066
			bar(LAKE, Vector3((i - 4) * .057, y + .021 * (i % 2), .121),
				Vector3((i - 3) * .057, y + .021 * (1 - i % 2), .121), .018)
	text(CREAM, "BADPLATS", Vector3(0, 1.659, .079), .0105)


func rescue() -> void:
	box(WOOD, Vector3(0, 1.014, 0), Vector3(.093, 2.18, .102))
	box(RED, Vector3(0, 1.975, 0), Vector3(.923, .23, .102))
	text(CREAM, "LIVBOJ", Vector3(0, 1.975, .056), .021)
	box(TRIM, Vector3(0, 1.702, .095), Vector3(.11, .046, .206))
	ring("e3471e", Vector3(0, 1.337, .136), .356, .125, true)
	ring(CREAM, Vector3(0, 1.337, .136), .449, .018, true)
	for s in SIDES:
		box(CREAM, Vector3(s * .4, 1.337, .136), Vector3(.116, .044, .049))
	bar("e4462d", Vector3(.443, .054, -.082), Vector3(.443, 2.45, -.082), .044)
	for y in [.31, .75, 1.19, 1.63, 2.07]:
		box(CREAM, Vector3(.443, y, -.082), Vector3(.046, .215, .046))
	bar(STEEL, Vector3(.443, 2.45, -.082), Vector3(.321, 2.544, -.082), .034)
	bar(STEEL, Vector3(.321, 2.544, -.082), Vector3(.233, 2.447, -.082), .034)
	for y in [.59, 1.57]: box(TRIM, Vector3(.216, y, -.069), Vector3(.503, .036, .064))


func canoe_rack() -> void:
	for s in SIDES:
		var x: float = 1.308 * s
		box(WOOD, Vector3(x, .92, -.43), Vector3(.118, 1.98, .11))
		box(BARK, Vector3(x, .051, 0), Vector3(.173, .158, 1.21))
		for y in [.446, 1.245]:
			box(PLANK, Vector3(x, y, .031), Vector3(.113, .09, .979))
			bar(WOOD, Vector3(x, y - .356, -.423), Vector3(x, y, .274), .089)
	box(WOOD, Vector3(0, .241, -.43), Vector3(2.66, .122, .102))
	for j in 2:
		var y := .491 + .799 * j
		# Inverted Canadian canoes. Curved sheer, narrow stems and a keel strip.
		for s in SIDES:
			for i in 10:
				var q := -1.0 + .2 * i
				var a := hull(q, s, y)
				var b := hull(q + .2, s, y)
				for k in 2:
					add("c1472b" if j else "cb902c", [a[k], a[k+1], b[k], b[k], a[k+1], b[k+1]])
				bar(INK, a[0], b[0], .038)
				if s == 1: bar(STEEL, a[2], b[2], .019)
			var end := hull(s, s, y)
			bar(INK, end[0], end[2], .038)
	for s in SIDES:
		var a := Vector3(.883 * s, .021, .679)
		var b := Vector3(-.56 * s, 1.668, .484)
		bar(PLANK, a, b, .043)
		bar("dfb06c", a, a.lerp(b, .229), .043, .15)
		box(PLANK, b, Vector3(.119, .052, .062))


func hull(t: float, side: int, y: float) -> PackedVector3Array:
	var w := .434 * (1.0 - pow(absf(t), 2.4)) * side
	var h := y + .043 - .169 * pow(t, 4)
	return [Vector3(t * 2.39, h, .066 + w), Vector3(t * 2.283, h + .237, .066 + w * .81),
		Vector3(t * 2.231, y + .395 - .137 * t * t, .066)]


func raft() -> void:
	for i in 16:
		box(PLANK if i%4 else PINE, Vector3(.2 * i - 1.5, .321, 0), Vector3(.193, .082, 3.2))
	for s in SIDES:
		box(WOOD, Vector3(0, .24, s * 1.426), Vector3(3.16, .149, .126))
		box("38454c", Vector3(s * 1.061, .031, 0), Vector3(.589, .352, 2.788))
		var x: float = s * .277
		bar(STEEL, Vector3(x, .36, 1.143), Vector3(x, .965, 1.143), .045)
		bar(STEEL, Vector3(x, .965, 1.143), Vector3(x, 1.079, 1.372), .045)
		bar(STEEL, Vector3(x, 1.079, 1.372), Vector3(x, .946, 1.735), .045)
		bar(STEEL, Vector3(x, .946, 1.735), Vector3(x, -.651, 1.735), .045)
	for i in 5: box(STEEL, Vector3(0, .237 - i * .203, 1.735), Vector3(.571, .04, .066))


func shelter() -> void:
	for i in 10:
		var col := BARK if i % 3 == 0 else WOOD
		box(col, Vector3(0, .051 + i * .155, -1.263), Vector3(3.964, .15, .16))
		for s in SIDES:
			box(col, Vector3(1.86 * s, .051 + i * .155, 0), Vector3(.157, .15, 2.814))
	for s in SIDES:
		var x: float = 1.86 * s
		box(WOOD, Vector3(x, 1.155, 1.302), Vector3(.147, 2.347, .143))
		for i in 5:
			var length := 2.43 - i * .454
			box(PINE, Vector3(x, 1.601 + .152 * i, 1.34 - length * .5), Vector3(.141, .151, length))
		bar(BARK, Vector3(x, 1.471, -1.538), Vector3(x, 2.389, 1.746), .143)
	box(TAR, Vector3(0, 2.021, .1), Vector3(4.27, .118, 3.437), Vector3(-.273, 0, 0))
	box(PINE, Vector3(0, 2.443, 1.746), Vector3(4.277, .206, .1))
	# Keep the middle of the opening clear for the walker.
	for i in 3:
		box(PLANK, Vector3(0, .447, -.992 + .154 * i), Vector3(3.61, .094, .149))
	for x in [-1.57, 0, 1.57]:
		box(BARK, Vector3(x, .18, -.856), Vector3(.17, .448, .371))
	# A backpack resting against the wall, with a rolled mat.
	box(GREEN, Vector3(.611, .806, -.81), Vector3(.486, .636, .32))
	box("608373", Vector3(.611, .739, -.615), Vector3(.366, .347, .103))
	add("387184", MeshKit.xcyl(.127, .736, Vector3(.611, 1.236, -.816)))
	for x in [.436, .786]:
		add(INK, MeshKit.xcyl(.137, .048, Vector3(x, 1.236, -.816)))
		box(INK, Vector3(x, .962, -.617), Vector3(.043, .431, .041))


func fire_pit() -> void:
	drum("59504a", Vector3.UP * .015, .622, .082, .605, 12)
	for i in 12:
		var angle := TAU * i / 12
		var p := Vector3(sin(angle), 0, cos(angle)) * .482
		box(["82796d","665f59","918777"][i%3], p + Vector3.UP * .185, Vector3(.245, .367, .206), Vector3(0, angle, 0))
	drum("37302c", Vector3.UP * .069, .364, .045, .361, 9)
	for i in 3:
		box("574336", Vector3(0, .12 + i * .056, 0), Vector3(.507, .073, .082), Vector3(0, .18 + 1.274*i, 0))
	drum(INK, Vector3(.433, .445, 0), .033, .905, .033, 8)
	bar(INK, Vector3(.433, .663, 0), Vector3(-.579, .663, 0), .042)
	ring(TRIM, Vector3.UP * .669, .388, .032)
	for i in range(-5, 6):
		var z := i * .07
		var half := sqrt(.388 * .388 - z * z)
		box(INK, Vector3(0, .677, z), Vector3(half * 2, .016, .017))
	box(WOOD, Vector3(-.529, .663, 0), Vector3(.178, .063, .059))


func picnic() -> void:
	for x in [-.751, .751]:
		for s in SIDES:
			bar(WOOD, Vector3(x, -.064, .668 * s), Vector3(x, .741, .151 * s), .117)
		box(BARK, Vector3(x, .37, 0), Vector3(.112, .117, 1.746))
	for s in SIDES:
		for z in [.63, .803]: box(PINE, Vector3(0, .462, z * s), Vector3(2.136, .075, .164))
	for i in 5:
		box(PLANK, Vector3(0, .764, (i - 2) * .163), Vector3(2.145, .082, .156))
	# Fika. A vacuum flask and two enamel mugs.
	drum("4c6a63", Vector3(.546, .971, -.126), .067, .333)
	drum(STEEL, Vector3(.546, 1.161, -.126), .068, .059, .048)
	drum(INK, Vector3(.546, 1.21, -.126), .046, .044)
	for s in SIDES:
		var p := Vector3(.252 + s * .134, .85, s * .18)
		drum(CREAM, p, .047, .093)
		drum(LAKE, p + Vector3.UP * .048, .05, .01)
		drum(TAR, p + Vector3.UP * .054, .041, .004)
		box(CREAM, p + Vector3.RIGHT * .055, Vector3(.041, .047, .012))


func tent() -> void:
	# Two curved poles and a lower vestibule. Each panel spans adjacent hoops.
	var rows := [[-1.11, .911, .633], [-.732, 1.184, 1.148], [.436, 1.184, 1.192], [1.124, .819, .752]]
	var last := PackedVector3Array()
	for i in rows.size():
		var hoop := PackedVector3Array()
		for j in 9:
			var angle := PI * j / 8
			hoop.append(Vector3(cos(angle) * rows[i][1], sin(angle) * rows[i][2], rows[i][0]))
		for j in 8:
			var a := hoop[j]
			var b := hoop[j+1]
			if i:
				var col := "99432d" if j in [0,7] else (CANVAS if i==2 else "de7837")
				add(col, [a, b, last[j], last[j], b, last[j+1]])
			if i in [1,2]: bar(TRIM, a, b, .032)
			else: add(TAR if i==3 else CANVAS, [a, b, Vector3(0,0,a.z)])
		last = hoop
	for s in SIDES:
		add(CANVAS, [Vector3(.819*s,0,1.128), Vector3(.568*s,.517,1.128),
			Vector3(0,.749,1.128), Vector3(.819*s,0,1.128), Vector3(0,.749,1.128), Vector3(.501*s,0,1.128)])
		bar(GOLD, Vector3(0,.749,1.132), Vector3(.501*s,0,1.132), .018)
	box(INK, Vector3(0,.016,0), Vector3(1.725,.069,2.284))


func waymark() -> void:
	box(BARK, Vector3(0, 1.076, 0), Vector3(.132, 2.276, .14))
	box("ee7822", Vector3(0, 2.017, 0), Vector3(.141, .172, .148))
	box(WOOD, Vector3(0, 1.69, .103), Vector3(.964, .268, .079))
	text(CREAM, "RASTPLATS", Vector3(0, 1.69, .149), .016)
	box(GREEN, Vector3(0, 1.254, .111), Vector3(.412, .406, .055))
	for s in SIDES:
		bar(CREAM, Vector3(.139*s, 1.344, .15), Vector3(-.077*s, 1.151, .15), .026)
	box(CREAM, Vector3(0, 1.355, .15), Vector3(.308, .023, .017))
	box(CREAM, Vector3(0, 1.235, .15), Vector3(.32, .024, .015))
