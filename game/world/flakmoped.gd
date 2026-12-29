# MCB 1189. Metres, +Z forward. The front kingpins turn independently under a fixed load bed.
extends Node3D

const REAR := .68
const BASE := 1.26
const TRACK_HALF := .374
const HUBS := [Vector3(0, .254, -REAR), Vector3(-TRACK_HALF, .203, BASE - REAR), Vector3(TRACK_HALF, .203, BASE - REAR)]
const GREEN := "#368345"
const SHADE := "#235530"
const RUBBER := "#232322"
const RIM := "#d4cbb0"
const METAL := "#b4b8b4"
const OIL := "#48463c"
var wheels: Array[Node3D] = []
var spin := Vector3.ZERO
var bars := Node3D.new()
var verts := PackedVector3Array()
var colours := PackedColorArray()


func _init(w: WorldView) -> void:
	_frame()
	_bed()
	_finish(w, self)
	add_child(bars)
	bars.position = Vector3(0, .985, .035)
	_handlebar()
	_finish(w, bars)
	for i in 3:
		var wheel := Node3D.new()
		wheels.append(wheel)
		add_child(wheel)
		wheel.position = HUBS[i]
		_wheel(i == 0)
		_finish(w, wheel)


func roll(distance: float, bend: float) -> void:
	bars.rotation.y = atan(bend * BASE)
	for i in 3:
		var hub: Vector3 = HUBS[i]
		var along := 1.0 - bend * hub.x
		var across := bend * (hub.z + REAR)
		spin[i] = fposmod(spin[i] + distance * Vector2(along, across).length() / hub.y, TAU)
		wheels[i].rotation = Vector3(spin[i], atan2(across, along), 0)


func _finish(w: WorldView, parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = w._mesh(Mesh.PRIMITIVE_TRIANGLES, verts, colours)
	mi.material_override = w.material(WorldGenerator.SOLID, false, false)
	parent.add_child(mi)
	verts = PackedVector3Array()
	colours = PackedColorArray()


func _add(col: String, tris: PackedVector3Array) -> void:
	var c := Color(col)
	verts.append_array(tris)
	for v in tris: colours.append(c)


func _box(col: String, at: Vector3, size: Vector3) -> void:
	_add(col, MeshKit.cbox(size.x, size.y, size.z, at))


# A shared ring at each bend keeps the tube continuous, including the inside
# of the bend. Transport the section along the curve without twisting it.
func _pipe(col: String, r: float, points: Array) -> void:
	var direction: Vector3 = points[0].direction_to(points[1])
	var axis := direction.cross(Vector3.RIGHT if absf(direction.x) < .9 else Vector3.UP).normalized()
	var last := []
	for i in points.size():
		var p: Vector3 = points[i]
		var incoming: Vector3 = points[i-1].direction_to(p) if i else direction
		var outgoing := p.direction_to(points[i+1]) if i+1 < points.size() else incoming
		var tangent := (incoming + outgoing).normalized()
		axis = Quaternion(direction, tangent) * axis
		direction = tangent
		var ring := []
		for j in 8: ring.append(p + axis.rotated(tangent, TAU*j/8) * r)
		for j in 8:
			var k := (j+1)%8
			if i: _add(col, PackedVector3Array([last[j],ring[j],ring[k],last[j],ring[k],last[k]]))
			if i == 0: _add(col, PackedVector3Array([p,ring[j],ring[k]]))
			if i == points.size()-1: _add(col, PackedVector3Array([p,ring[k],ring[j]]))
		last = ring


func _oval(col: String, at: Vector3, radii: Vector3, tilt := 0.0) -> void:
	var b := Basis(Vector3.RIGHT, tilt) * Basis.from_scale(radii)
	_add(col, MeshKit.xf(MeshKit.icosphere(), Transform3D(b, at)))


# Turn a cross section (x,radius) about the axle.
func _ring(col: String, section: Array) -> void:
	for i in 32:
		var a := Basis(Vector3.RIGHT, TAU * i / 32)
		var b := Basis(Vector3.RIGHT, TAU * (i + 1) / 32)
		for j in section.size() - 1:
			var u := Vector3(section[j][0], section[j][1], 0)
			var v := Vector3(section[j+1][0], section[j+1][1], 0)
			_add(col, PackedVector3Array([a*u, a*v, b*v, a*u, b*v, b*u]))


func _wheel(rear: bool) -> void:
	if rear:
		_ring(RUBBER, [[-.018,.19],[-.032,.22],[-.02,.251],[.02,.251],[.032,.22],[.018,.19]])
		_ring(METAL, [[-.02,.199],[-.02,.181],[.02,.181],[.02,.199]])
		_add(OIL, MeshKit.xcyl(.055,.105,Vector3.ZERO))
		for i in 32:
			var a := TAU * i / 32
			var x := .043 if i % 2 else -.043
			_add(METAL, MeshKit.bar(Vector3(x,.044*cos(a+.6),.044*sin(a+.6)), Vector3(0,.19*cos(a),.19*sin(a)), .003))
	else:
		_ring(RUBBER, [[-.039,.1],[-.052,.15],[-.04,.195],[.04,.195],[.052,.15],[.039,.1]])
		_add(RIM, MeshKit.xcyl(.108,.082,Vector3.ZERO,24))
		_add(OIL, MeshKit.xcyl(.085,.085,Vector3.ZERO,24))
		_oval(RIM, Vector3.ZERO, Vector3(.069,.085,.085))
		_add(METAL, MeshKit.xcyl(.022,.15,Vector3.ZERO))
		for i in 26:
			var a := TAU * i / 26
			var t := Transform3D(Basis(Vector3.RIGHT, a), Vector3(0,.197*cos(a),.197*sin(a)))
			_add("#37352f", MeshKit.xf(MeshKit.cbox(.077,.012,.025), t))


# The seam belongs to the tank surface. Narrow raised white piping follows both
# sides all the way from the lower mounting point to the filler end.
func _tank() -> void:
	var shape := [[-.219,.014,.017],[-.2,.044,.052],[-.155,.07,.084],[-.08,.089,.104],[.012,.098,.116],[.094,.093,.109],[.154,.077,.089],[.19,.048,.052],[.197,.022,.03]]
	var tilt := Transform3D(Basis(Vector3.RIGHT,.51),Vector3(0,.61,-.09))
	for s: float in [-1,1]:
		var piping := []
		var last := []
		for row: Array in shape:
			var ring := []
			for j in 13:
				var a := PI * (j / 12.0 - .5)
				var p := tilt * Vector3(s*row[1]*cos(a),row[0],row[2]*sin(a))
				ring.append(p)
				if j == 6: piping.append(p + Vector3(.001*s,0,0))
				if j and last:
					_add(GREEN if j <= 6 else "#2b713c", MeshKit.quads([last[j-1],last[j],ring[j],ring[j-1]],[[0,1,2,3]]))
			last = ring
		_pipe("#fffbed",.0075,piping)
	for j in [0,-1]:
		var row: Array = shape[j]
		_oval(GREEN, tilt * Vector3(0,row[0],0),Vector3(row[1],.008,row[2]),.51)


func _saddle() -> void:
	# Rear to nose: z, half width, crown, base and top of the ivory side inset.
	var sections := [
		[-.596,.058,.827,.778,.782],[-.578,.094,.838,.766,.772],
		[-.534,.11,.836,.754,.761],[-.491,.102,.828,.748,.764],
		[-.453,.085,.822,.746,.8],[-.406,.058,.82,.752,.808],
		[-.345,.038,.82,.764,.805],[-.321,.027,.811,.774,.794],
		[-.313,.004,.798,.784,.786]]
	for s: float in [-1,1]:
		var last := []
		for row: Array in sections:
			var z: float = row[0]
			var x: float = row[1] * s
			var top: float = row[2]
			var low: float = row[3]
			var ring := [Vector3(0,top,z), Vector3(x*.74,top-.004,z), Vector3(x*.96,top-.013,z),
				Vector3(x,row[4],z), Vector3(x*.96,low+.005,z), Vector3(x*.78,low,z), Vector3(0,low,z)]
			if last:
				for j in 6:
					var col := "#fffbee" if j == 3 else "#48443b" if j == 5 else "#1c1a19"
					_add(col, MeshKit.quads([last[j],ring[j],ring[j+1],last[j+1]],[[0,1,2,3]]))
			else:
				for j in range(1,6): _add(RUBBER,PackedVector3Array([ring[0],ring[j],ring[j+1]]))
			last = ring
		for j in range(1,6): _add(RUBBER,PackedVector3Array([last[0],last[j],last[j+1]]))
	_add(OIL,MeshKit.xcyl(.014,.092,Vector3(0,.74,-.48)))


func _frame() -> void:
	# The steering shaft turns inside a fixed sleeve welded to the rear
	# crossmember of the load bed. The tie rod below links the kingpins.
	var neck := Vector3(0,.381,.035)
	var bend := Vector3(0,.31,-.18)
	var seat := Vector3(0,.666,-.458)
	var pivot := Vector3(0,.29,-.266)
	_pipe(GREEN,.031,[seat,Vector3(0,.402,-.344),Vector3(0,.357,-.317),Vector3(0,.324,-.271),Vector3(0,.309,-.229),bend,
		Vector3(0,.345,-.035),Vector3(0,.36,.01),neck,Vector3(0,.423,.035),Vector3(0,.852,.035)])
	_add(GREEN,MeshKit.xcyl(.034,.164,pivot))
	_add(METAL,MeshKit.xcyl(.017,.168,pivot,6))
	_add(OIL,MeshKit.xcyl(.018,.168,HUBS[0]))
	_pipe(GREEN,.044,[Vector3(0,.354,.035),Vector3(0,.597,.035)])
	_add(METAL,MeshKit.xcyl(.013,.109,Vector3(0,.395,.035),6))
	_box(GREEN,Vector3(0,.462,.104),Vector3(.084,.082,.141))
	_box(SHADE,Vector3(0,.448,.17),Vector3(.941,.051,.056))
	_box(GREEN,Vector3(0,.526,.15),Vector3(.142,.116,.026))
	_pipe(GREEN,.018,[Vector3(0,.574,.035),Vector3(0,.568,.145)])
	_pipe(SHADE,.022,[neck,Vector3(0,.294,.035)])
	_pipe(OIL,.01,[Vector3(0,.294,.035),Vector3(0,.249,.463)])
	_add(METAL,MeshKit.xcyl(.009,.623,Vector3(0,.249,.463)))
	_pipe(METAL,.017,[Vector3(0,.65,-.45),Vector3(0,.76,-.48)])
	_saddle()
	_tank()
	# Tank cradle runs from the low frame bend up to the steering head.
	_pipe(GREEN,.023,[bend,Vector3(0,.431,-.124),Vector3(0,.732,.035)])
	_pipe(SHADE,.039,[Vector3(0,.708,.035),Vector3(0,.772,.035)])
	for s: float in [-1,1]:
		# Paired mounting ears straddle the frame. Bolt heads stay visible in profile.
		_add(GREEN, MeshKit.bar(Vector3(s*.037,.395,-.14), Vector3(s*.037,.48,-.155),.016,.054))
		_add(GREEN, MeshKit.bar(Vector3(s*.038,.748,.036), Vector3(s*.038,.708,-.044),.015,.043))
	for joint: Vector3 in [Vector3(0,.406,-.136),Vector3(0,.743,.023)]:
		_add(OIL,MeshKit.xcyl(.016,.095,joint))
		_add(METAL,MeshKit.xcyl(.01,.103,joint,6))
	_pipe(METAL,.029,[Vector3(0,.75,-.047), Vector3(0,.805,-.047)])
	_pipe(RUBBER,.031,[Vector3(0,.805,-.047),Vector3(0,.816,-.047)])
	_pipe("#86673f",.009,[Vector3(-.028,.45,-.197),Vector3(-.028,.408,-.202)])
	_pipe(RUBBER,.005,[Vector3(-.028,.41,-.202),Vector3(-.05,.358,-.229),Vector3(-.052,.273,-.204)])
	_pipe(METAL,.015,[Vector3(0,.81,.035),Vector3(0,1,.035)])
	for s: float in [-1,1]:
		_pipe(GREEN,.012,[seat,Vector3(s*.066,.254,-.68),pivot+Vector3(s*.066,0,0)])
		_pipe(METAL,.006,[Vector3(s*.066,.254,-.68),Vector3(s*.055,.509,-.875),Vector3(s*.035,.544,-.855),Vector3(0,.546,-.855)])
		# Twin rails from the engine pivot through the steering yoke to the front axle.
		_pipe(GREEN,.018,[pivot+Vector3(s*.061,0,0),bend+Vector3(s*.007,0,0),neck,Vector3(s*.16,.395,.166),Vector3(s*.315,.446,.302),Vector3(s*.315,.446,.938)])
		_pipe(SHADE,.016,[neck,Vector3(s*.265,.447,.17)])
		_pipe(GREEN,.014,[Vector3(0,.558,.035),Vector3(s*.13,.451,.17)])
		_pipe(METAL,.009,[Vector3(s*.31,.249,.463),Vector3(s*.315,.235,.58)])
		_pipe(METAL,.008,[Vector3(s*.054,.541,.134),Vector3(s*.054,.541,.171)])
		_pipe(METAL,.009,[Vector3(0,.226,-.286),Vector3(s*.111,.226,-.286),Vector3(s*.116,.226,-.286+s*.115)])
		_add(RUBBER, MeshKit.xcyl(.019,.091,Vector3(.158*s,.226,-.286+s*.115)))
	for i in 23:
		var a := -1.6 + i * .128
		var t := Transform3D(Basis(Vector3.RIGHT, a), HUBS[0]+Vector3(0,.278*cos(a),.278*sin(a)))
		_add(GREEN, MeshKit.xf(MeshKit.cbox(.091,.018,.039), t))
	_box("#b4321e", Vector3(0,.345,-.956),Vector3(.062,.047,.034))
	# Finned cylinder, pressed fan cover, chain case and low exhaust.
	_oval(METAL, Vector3(0,.228,-.258), Vector3(.102,.085,.149))
	for j in 7: _box(OIL, Vector3(0,.236,-.155+j*.014), Vector3(.125,.096,.008))
	_add("#918e7f",MeshKit.xcyl(.061,.208,Vector3(0,.224,-.262)))
	for j in 6: _box(OIL,Vector3(.105,.191+j*.012,-.262),Vector3(.004,.006,.071))
	_add(METAL,MeshKit.bar(Vector3(.066,.25,-.68),Vector3(.066,.244,-.294),.023,.051))
	_pipe("#78634a",.015,[Vector3(0,.22,-.1),Vector3(-.06,.165,-.078),Vector3(-.115,.137,-.143),Vector3(-.115,.137,-.52)])
	_pipe(METAL,.031,[Vector3(-.115,.137,-.471),Vector3(-.115,.151,-.91)])
	_pipe(OIL,.019,[Vector3(-.115,.151,-.91),Vector3(-.115,.151,-.943)])


func _handlebar() -> void:
	for s: float in [-1,1]:
		_pipe(METAL,.012,[Vector3.ZERO,Vector3(.055*s,.004,0),Vector3(.16*s,.068,-.018),Vector3(.315*s,.075,-.061)])
		_pipe(RUBBER,.019,[Vector3(.201*s,.07,-.03),Vector3(.327*s,.076,-.065)])
		_pipe(METAL,.006,[Vector3(.184*s,.07,-.022),Vector3(.205*s,.064,.02),Vector3(.301*s,.064,-.002)])
		_pipe(RUBBER,.004,[Vector3(.19*s,.07,-.015),Vector3(.14*s,.066,.062),Vector3(.06*s,-.02,.089),Vector3(.026*s,-.23,.03)])
		_pipe(OIL,.023,[Vector3(.175*s,.069,-.021),Vector3(.202*s,.07,-.03)])
	_box(METAL,Vector3.ZERO,Vector3(.068,.042,.045))
	_oval(METAL,Vector3(.148,.107,-.014),Vector3(.036,.024,.036))


func _bed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1189
	_box(OIL,Vector3(0,.235,.58),Vector3(.75,.041,.045))
	for s: float in [-1,1]:
		_box(SHADE, Vector3(0,.449,.62+s*.318), Vector3(.897,.05,.05))
		_pipe(SHADE,.021,[Vector3(s*.315,.203,.58),Vector3(s*.315,.449,.59)])
		_pipe(SHADE,.012,[Vector3(s*.31,.257,.584),Vector3(s*.31,.437,.951)])
		_pipe(SHADE,.012,[Vector3(s*.31,.257,.584),Vector3(s*.31,.437,.293)])
		_box(RUBBER, Vector3(.364*s,.269,.303), Vector3(.145,.363,.014))
		_box(GREEN,Vector3(.472*s,.531,.62),Vector3(.024,.116,.92))
		_box(GREEN,Vector3(0,.531,.62+s*.472),Vector3(.968,.116,.024))
		for end: float in [-1,1]:
			_box(SHADE,Vector3(.471*s,.532,.62+end*.47),Vector3(.031,.119,.034))
			for y: float in [.51,.565]:
				_add(METAL,MeshKit.xcyl(.007,.032,Vector3(.472*s,y,.62+end*.47)))
				_box(METAL, Vector3(.468*s,y,.62+end*.486),Vector3(.012,.012,.004))
		for j in 17:
			var x := rng.randf_range(-.45,.45)
			var y := rng.randf_range(.484,.56)
			var z := .62 + s*.4846
			var flake := "#95603b" if j%3 else "#b1a580"
			_add(flake, PackedVector3Array([Vector3(x,y,z), Vector3(x+.002,y+.005,z), Vector3(x+rng.randf_range(.006,.036),y+.002,z)]))
			_box(flake,Vector3(x,.5895,.62+s*.47),Vector3(.017,.002,.011))
		for i in 24:
			var z := rng.randf_range(.19,1.05)
			var col := "#95603b" if i%3 else "#b1a580"
			_box(col,Vector3(.472*s,.5894,z),Vector3(.013,.001,rng.randf_range(.005,.046)))
			_box("#75482e",Vector3(.484*s,rng.randf_range(.483,.509),z),Vector3(.001,.006,.017))
	# Worn lengthwise boards. Broken grain, old drag marks and dirt at the edges.
	_box("#40332a",Vector3(0,.468,.62),Vector3(.92,.01,.92))
	for i in 10:
		var x := -.414 + i*.092
		_box(["#846247","#77583e","#896a4d","#73563d"][i%4],Vector3(x,.486,.62),Vector3(.09,.026,.92))
		for j in 23:
			var z := rng.randf_range(.175,1.065)
			var length := minf(rng.randf_range(.017,.24),.91-2*absf(z-.62))
			var col := "#553f2f" if j%3 or absf(z-.62)>.35 else "#bba17b"
			var mark := x + rng.randf_range(-.039,.039)
			_add(col, PackedVector3Array([Vector3(mark-.002,.5,z-length*.5),Vector3(mark+.003,.5,z-length*.5),Vector3(mark,.5,z+length*.5)]))
		for z in [.198,1.042]: _box(OIL,Vector3(x,.5,z),Vector3(.01,.003,.01))
	_box(SHADE,Vector3(0,.448,1.036),Vector3(.075,.063,.071))
	_pipe(OIL,.057,[Vector3(0,.408,1.011),Vector3(0,.408,1.098)])
	_pipe(METAL,.06,[Vector3(0,.408,1.095),Vector3(0,.408,1.11)])
	_pipe("#f3e8c5",.049,[Vector3(0,.408,1.11),Vector3(0,.408,1.12)])
