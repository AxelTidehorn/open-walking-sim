# Static field and farm shop scenery, in metres with +Z towards the road.
extends "res://world/town/vehicles.gd"

const HONEY := "e7aa38"
const BARN := "822e28"
const HAY := "c99a4e"
const STRAW := "e3bf73"
const MOSS := "537957"


func make(kind: String) -> Dictionary:
	match kind:
		"gardsbod": stall()
		"griffel": board()
		"blomtunna": flowers()
		"appellador": crates()
		"bikupor": hives()
		"honung": cabinet()
		"balvagn": wagon()
		"ensilage": silage()
		"hassja": hay_rack()
		"vattentank": water_cart()
	return parts


func stall() -> void:
	box(WOOD, Vector3(0, .068, 0), Vector3(2.62, .225, 1.66))
	box(BARN, Vector3(0, 1.16, -.73), Vector3(2.6, 2.12, .13))
	box(RED, Vector3(0, .49, .682), Vector3(2.58, .69, .125))
	for i in 13:
		box(BARN, Vector3(.187*(i-6), .49, .75), Vector3(.038, .668, .036))
	for s in SIDES:
		box(RED, Vector3(s*1.234, 1.16, -.29), Vector3(.121, 2.1, .906))
		for z in [-.73, .72]:
			box(CREAM, Vector3(s*1.246, 1.204, z), Vector3(.144, 2.16, .155))
		bar(CREAM, Vector3(s*1.246, 1.6, .716), Vector3(s*.813, 2.043, .716), .095)
		box(INK, Vector3(s*.709, 2.471, 0), Vector3(1.524, .107, 1.936), Vector3(0, 0, -.346*s))
		box(CREAM, Vector3(s*.709, 2.446, .961), Vector3(1.527, .15, .068), Vector3(0, 0, -.346*s))
	add(RED, MeshKit.prism([1.287, -.761, .722, 2.183], [.01, -.761, .722, 2.714]))
	box(GREEN, Vector3(0, 2.16, .816), Vector3(2.334, .346, .094))
	text(CREAM, "GÅRDSBOD", Vector3(0, 2.16, .868), .036)
	box(PLANK, Vector3(0, .872, .502), Vector3(2.743, .097, .916))
	# Three trays of produce and a shelf of preserves.
	for i in 3:
		tray(Vector3(.796*(i-1), .92, .591), ["b38c51", "bc4032", "95b94c"][i])
	for y in [1.035, 1.53]:
		box(WOOD, Vector3(0, y, -.496), Vector3(2.402, .077, .38))
		for i in 7:
			jar(Vector3(-.891 + i*.287, y+.039, -.43), HONEY if i < 4 else "882839")


func tray(p: Vector3, fruit: String) -> void:
	box(WOOD, p+Vector3.UP*.085, Vector3(.685, .17, .501))
	for s in SIDES:
		box(PLANK, p+Vector3(.34*s, .108, 0), Vector3(.046, .213, .533))
		for y in [.049, .151]:
			box(PLANK, p+Vector3(0, y, s*.262), Vector3(.674, .081, .033))
	for i in 4:
		for j in 3:
			var q := p + Vector3(.153*(i-1.5), .197+.021*((i+j)%2), .147*(j-1))
			oval(fruit, q, Vector3(.091, .093, .093), i*.42, true)


func crates() -> void:
	for s in SIDES:
		var x: float = .372 * s
		var h := .37 if s < 0 else .74
		for i in (1 if s < 0 else 2):
			var p := Vector3(x, i*.37, 0)
			box("67462d", p+Vector3.UP*.17, Vector3(.586, .314, .462))
			for j in 3:
				box(WOOD if j==1 else PLANK, p+Vector3.UP*(.057+.122*j), Vector3(.617, .105, .488))
			for side in SIDES:
				box(WOOD, p+Vector3(.295*side, .18, 0), Vector3(.045, .36, .51))
				box(INK, p+Vector3(0, .299, .245*side), Vector3(.156, .041, .013))
		tray(Vector3(x, h-.026, 0), "95b94c" if s < 0 else "bc4032")


func board() -> void:
	for s in SIDES:
		var bottom := Vector3(0, 0, .308*s)
		var top := Vector3(0, 1.194, 0)
		var n := Vector3(0, .258, s).normalized()
		for x in [-.341, .341]:
			bar(WOOD, bottom+Vector3.RIGHT*x, top+Vector3.RIGHT*x, .065)
		var p := bottom.lerp(top, .555)
		var angle := Vector3(-.252*s, 0, 0)
		box("263b34", p, Vector3(.661, .997, .037), angle)
		for t in [.148, .962]:
			box(PLANK, bottom.lerp(top, t), Vector3(.724, .071, .06), angle)
		for i in 3:
			var label: String = ["ÄPPLEN", "POTATIS", "HONUNG"][i]
			var px := .0125
			var basis := Basis.from_euler(angle) * Basis(Vector3.UP, PI if s < 0 else 0)
			var at := p + n*.025 + basis.y*(1-i)*.205
			add(CREAM, Transform3D(basis, at) * StreetProps._text(label, -(.5*label.length()*6-.5)*px, -3.5*px, px, 0))


func flowers() -> void:
	drum(WOOD, Vector3.UP*.211, .256, .467, .316)
	for y in [.065, .358]:
		drum(TRIM, Vector3.UP*y, .28+.126*y, .044)
	drum("4c3826", Vector3.UP*.447, .298, .021)
	for i in 7:
		var angle := i*2.4
		var d := Vector3(cos(angle), 0, sin(angle))
		var tip := d*(.27 if i else 0.0) + Vector3.UP*(.887+.125*(i%3) if i else 1.314)
		var base := d*.106+Vector3.UP*.45
		bar(MOSS, base, tip, .018)
		for s in SIDES:
			var p := base.lerp(tip, .346+.139*s)
			oval(GREEN, p+Vector3(.071*s,.036,0), Vector3(.128,.049,.072), 0, true)
		var face := Basis(Vector3.UP, .54*cos(angle)) * Basis(Vector3.RIGHT, -.241)
		for j in 8:
			var a := TAU*j/8
			var petal := face * Basis(Vector3.BACK, a)
			add(GOLD, Transform3D(petal, tip+petal.y*.091) * MeshKit.cbox(.064,.092,.032))
		add("654229", Transform3D(face*Basis(Vector3.RIGHT, PI/2),tip) * MeshKit.cylinder(.068,.068,.053,8))


func jar(p: Vector3, col: String) -> void:
	drum(col, p+Vector3.UP*.095, .072, .186, .069, 8)
	drum(CREAM, p+Vector3.UP*.094, .073, .081, .074, 8)
	drum(GOLD, p+Vector3.UP*.198, .074, .031, .074, 8)


func cabinet() -> void:
	for s in SIDES:
		box(WOOD, Vector3(.34*s, .392, 0), Vector3(.099, .888, .147))
		box(WOOD, Vector3(.34*s, .028, 0), Vector3(.126, .111, .792))
		box(HONEY, Vector3(.429*s, 1.294, 0), Vector3(.087, 1.044, .607))
		box(GREEN, Vector3(.256*s, 1.876, 0), Vector3(.568,.076,.811), Vector3(0,0,-.415*s))
	box("946235", Vector3(0, 1.272, -.262), Vector3(.841, .927, .057))
	add(HONEY, MeshKit.prism([.456,-.289,.292,1.746],[.01,-.289,.292,1.954]))
	box(GREEN, Vector3(0, 1.648, .313), Vector3(.946, .204, .04))
	text(CREAM, "HONUNG", Vector3(0, 1.648, .339), .021)
	for y in [.806, 1.181]:
		box(HONEY, Vector3(0, y, 0), Vector3(.868, .078, .621))
		for x in [-.268, -.092, .084, .26]: jar(Vector3(x, y+.039, .124), "b86519")
	box(GREEN, Vector3(0, .655, 0), Vector3(.538, .219, .421))
	box(INK, Vector3(0, .687, .22), Vector3(.245, .027, .027))


func hives() -> void:
	for s in SIDES:
		var x: float = .52*s
		for z in [-.246, .246]:
			box(WOOD, Vector3(.79*s, .162, z), Vector3(.111, .417, .098))
			box(WOOD, Vector3(0, .367, z), Vector3(2.019, .096, .095))
		box(TRIM, Vector3(x, .451, 0), Vector3(.752, .095, .776))
		box(MOSS, Vector3(x,.477,.418), Vector3(.514,.047,.189), Vector3(.17,0,0))
		box(INK, Vector3(x,.522,.361), Vector3(.416,.052,.04))
		var levels := 3 if s < 0 else 4
		for j in levels:
			var y := .646+.263*j
			var col := HONEY if s < 0 else "6d9caa"
			box(CREAM if j==1 else col, Vector3(x,y,0), Vector3(.697,.256,.701))
			box(WOOD, Vector3(x,y+.021,.358), Vector3(.218,.044,.047))
		var lid := .534+.263*levels
		box(TRIM, Vector3(x,lid,0), Vector3(.784,.088,.796))
		box(STEEL, Vector3(x,lid+.043,0), Vector3(.801,.039,.809))


# Both implements stand on their own drawbar jack.
func chassis(width: float, rear: float, hitch: float, wheel_z: float, tandem: bool) -> void:
	var half := width*.5
	var bed := hitch-1.27
	box(RED, Vector3(0,.786,(rear+bed)*.5), Vector3(width,.145,bed-rear))
	for s in SIDES:
		bar(BARN, Vector3(s*.54,.683,bed-.29), Vector3(0,.542,hitch-.136), .123)
		box(BARN, Vector3(s*.453,.645,(rear+bed)*.5), Vector3(.149,.2,bed-rear))
	box(STEEL, Vector3(0,.543,hitch-.121), Vector3(.177,.083,.237))
	box(TRIM, Vector3(0,.276,hitch-.33), Vector3(.087,.548,.087))
	box(INK, Vector3(0,.016,hitch-.33), Vector3(.264,.07,.217))
	axle(wheel_z, half-.184, .365, .315, -.026)
	if tandem: axle(wheel_z+.803, half-.184, .365, .315, -.026)
	lamps(rear, half, .674, true)


func wagon() -> void:
	chassis(2.38, -3.015, 3.052, -1.244, true)
	box(WOOD, Vector3(0,.875,-.62), Vector3(2.37,.078,4.78))
	for s in SIDES:
		var z: float = -.62+s*2.347
		for x in [-1.06, 1.06]:
			box(RED, Vector3(x,1.655,z), Vector3(.08,1.611,.08))
		for y in [1.223, 1.817, 2.393]:
			box(RED, Vector3(0,y,z), Vector3(2.249,.063,.071))
	# Offset the top layer and run two webbing straps over the load.
	for layer in 3:
		var y := 1.17+.514*layer
		for row in 4:
			var z := -.621+(row-1.5)*1.129
			var count := 2 if layer==2 else 3
			for i in count:
				var p := Vector3((i-(count-1)*.5)*.753, y, z)
				box(HAY if (i+row+layer)%3 else STRAW, p, Vector3(.739,.504,1.117))
				for side in SIDES:
					box("ad803e", p+Vector3(0,0,.333*side), Vector3(.746,.507,.015))
	for z in [-2.328, 1.069]:
		box("de5720", Vector3(0,2.463,z), Vector3(1.534,.032,.102))
		for s in SIDES:
			bar("de5720", Vector3(.751*s,2.454,z), Vector3(1.162*s,1.946,z), .074)
			box("de5720", Vector3(1.168*s,1.39,z), Vector3(.048,1.176,.09))
			box(TRIM, Vector3(1.19*s,1.028,z), Vector3(.072,.151,.117))


func water_cart() -> void:
	chassis(2.02, -2.043, 2.04, -.82, false)
	var along := Basis(Vector3.RIGHT, PI/2)
	var centre := Vector3(0,1.552,-.662)
	add("769586", Transform3D(along,centre)*MeshKit.cylinder(.708,.708,2.324,16))
	for s in SIDES:
		var at: Vector3 = centre+Vector3.BACK*(s*1.221)
		add("688779", Transform3D(Basis(Vector3.RIGHT,s*PI/2),at)*MeshKit.cylinder(.574,.708,.125,16))
		var z: float = centre.z + s*.81
		add(TRIM, Transform3D(along,Vector3(0,centre.y,z))*MeshKit.cylinder(.724,.724,.089,16))
		box(TRIM, Vector3(0,.921,z), Vector3(1.413,.152,.21))
	drum(TRIM, centre+Vector3.UP*.729,.263,.173)
	drum(INK, centre+Vector3.UP*.844,.297,.066)
	box(STEEL, centre+Vector3.UP*.914, Vector3(.217,.074,.059))
	# Coiled hose and brass tap on the drawbar side.
	bar(STEEL, Vector3(0,1.133,.562), Vector3(0,1.133,.948), .094)
	drum("bb8844", Vector3(0,1.089,.913), .068,.234)
	box(RED, Vector3(0,1.241,.913), Vector3(.287,.053,.059))
	for z in [-1.091,-.92]:
		var at := Vector3(.799,1.349,z)
		for j in 18:
			var a := Vector2.from_angle(j*TAU/18)*.349
			var b := Vector2.from_angle((j+1)*TAU/18)*.349
			bar(INK, at+Vector3(0,a.x,a.y), at+Vector3(0,b.x,b.y), .051)
	box(STEEL, Vector3(.711,1.694,-1), Vector3(.254,.071,.282))


func silage() -> void:
	# Two courses of white wrapped bales, with compressed shoulders.
	for layer in 2:
		for i in (3-layer):
			var p := Vector3((i-1+.5*layer)*1.264, .579+layer*1.108, 0)
			var col := "d3d8c8" if i==1 else "e5e8dc"
			drum(col,p,.633,.909,.633,14)
			drum(col,p+Vector3.UP*.5,.633,.095,.546,14)
			drum("c4cdbf",p-Vector3.UP*.517,.54,.127,.633,14)
			drum("ced7c9",p+Vector3.UP*.276,.636,.039,.636,14)


func hay_rack() -> void:
	# A wire hay rack with pairs of leaning timber supports.
	for x in [-2.462, 0, 2.462]:
		for s in SIDES:
			bar(WOOD, Vector3(x,-.067,.619*s), Vector3(x,2.061,-.076*s), .089)
		box(TRIM, Vector3(x,1.801,0), Vector3(.123,.092,.176))
	for row in 4:
		var y := .47+.382*row
		box(TRIM, Vector3(0,y,0), Vector3(5.196,.037,.036))
		# Each forkful folds over the wire, widest at the loose ends.
		for i in 14:
			var x := (i-6.5)*.352
			var shade: String = ["cda862", "c39953", "d2ae66", "ba934e"][(i*3+row)%4]
			var depth := .528-.077*row+.038*sin(3*i+row)
			var bottom := -.251+.072*sin(7*i+row)
			var bundle := MeshKit.prism([.211,-depth,depth,bottom],[.182,-depth+.179,depth-.179,.263])
			add(shade, Transform3D(Basis(Vector3.BACK,.145*sin(i+row)),Vector3(x,y,0))*bundle)
			for s in SIDES:
				var tip := Vector3(x+.067*sin(i),y+bottom-.103,depth*s)
				add(shade, [tip, tip+Vector3(-.153,.191,-.071*s), tip+Vector3(.121,.191,-.071*s)])
