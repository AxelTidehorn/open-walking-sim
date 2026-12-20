# Contractor equipment. +Z points towards the bucket or the street.
extends "res://world/town/vehicles.gd"

const YELLOW := "e7aa28"
const OCHRE := "bc791e"
const TREAD := "383b40"
const SLATE := "464d52"
const ORANGE := "e05321"
const REFLECT := "ffe458"
const BLUE := "346698"
const ALERT := "ffb51d"


func make(kind: String) -> Dictionary:
	match kind:
		"gravmaskin": excavator()
		"hjullastare": loader()
		"byggbod": office()
		"byggflak": skip()
		"rorpaket": pipes()
		"kabeltrumma": reel()
		"vagmarke": sign_board()
		"bygggrind": barrier()
		"trafikkon": cone()
		"sidomarkering": marker()
		"byggsignal": signal_cart()
		"markvibrator": compactor()
	return parts


# Extrude a side profile across X. Points are (height, length).
func profile(col: String, x: float, width: float, outline: Array) -> void:
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for p in outline:
		left.append(Vector3(x-width*.5,p[0],p[1]))
		right.append(Vector3(x+width*.5,p[0],p[1]))
	for i in outline.size():
		add(col,[left[i-1],right[i-1],right[i], left[i-1],right[i],left[i]])
	for i in range(2,outline.size()):
		add(col,[left[0],left[i-1],left[i],right[0],right[i],right[i-1]])


func ram(a: Vector3, b: Vector3, size: float) -> void:
	var end := a.lerp(b,.59)
	bar(SLATE,a,end,size)
	bar(STEEL,end,b,size*.593)
	bar(INK,a.lerp(b,.54),end,size*1.08)


func cabin(p: Vector3, width: float) -> void:
	var w := width*.5
	box(YELLOW,p+Vector3.UP*.213,Vector3(width,.426,1.526))
	add(GLASS,Transform3D(Basis(),p)*MeshKit.prism([w,-.762,.762,.425],[w-.051,-.686,.547,1.714]))
	box(INK,p+Vector3(0,1.721,-.075),Vector3(width+.133,.13,1.438))
	box(YELLOW,p+Vector3(0,1.807,-.075),Vector3(width+.112,.071,1.398))
	for s in SIDES:
		var low := p+Vector3(w*s,.414,.773)
		var high := p+Vector3((w-.05)*s,1.723,.551)
		bar(INK,low,high,.073)
		bar(INK,p+Vector3(w*s,.42,-.766),p+Vector3((w-.05)*s,1.72,-.691),.086)
		bar(INK,p+Vector3(w*s,.42,-.306),p+Vector3((w-.05)*s,1.72,-.304),.049)
		box(INK,p+Vector3(w*s,.43,0),Vector3(.072,.095,1.556))
		box(TRIM,p+Vector3((w+.032)*s,.341,-.175),Vector3(.061,.053,.22))
		box(LIGHT,p+Vector3((w-.108)*s,1.721,.655),Vector3(.204,.091,.058))
		bar(INK,high,high+Vector3(.176*s,-.14,.061),.031)
		box(TRIM,high+Vector3(.178*s,-.209,.057),Vector3(.096,.191,.079))
	bar(INK,p+Vector3(-.25,.469,.778),p+Vector3(.21,1.271,.646),.029)
	drum(TRIM,p+Vector3(0,1.899,-.437),.114,.119)
	drum(ALERT,p+Vector3(0,2.033,-.437),.099,.159,.079,8)


func crawler(x: float) -> void:
	var z := -1.684
	box(TYRE,Vector3(x,.453,z),Vector3(.491,.817,2.93))
	for s in SIDES:
		var end := Vector3(x,.453,z+s*1.465)
		add(TYRE,MeshKit.xcyl(.419,.498,end,16))
		add(TRIM,MeshKit.xcyl(.304,.518,end))
		add(SLATE,MeshKit.xcyl(.194,.545,end))
		for j in 9:
			var a := PI*j/8
			var p := end+Vector3(0,cos(a),s*sin(a))*.439
			box(TREAD,p,Vector3(.629,.065,.158),Vector3(a*s,0,0))
	for j in 16:
		for y in [.014,.892]:
			box(TREAD,Vector3(x,y,z+(j-7.5)*.172),Vector3(.629,.064,.148))
	box(SLATE,Vector3(x,.529,z),Vector3(.535,.263,2.436))
	for i in 6:
		add(TRIM,MeshKit.xcyl(.161,.534,Vector3(x,.242,z+(i-2.5)*.38),10))


func excavator() -> void:
	for s in SIDES: crawler(.971*s)
	box(INK,Vector3(0,.554,-1.684),Vector3(2.254,.463,2.431))
	drum(SLATE,Vector3(0,.961,-1.684),.887,.289)
	box(INK,Vector3(0,1.181,-1.903),Vector3(2.581,.227,3.257))
	profile(YELLOW,0,2.562,[[1.287,-3.464],[1.526,-3.642],[2.114,-3.584],[2.34,-3.302],[2.34,-2.047],[1.287,-2.047]])
	box(OCHRE,Vector3(.592,1.668,-1.304),Vector3(1.362,.748,1.547))
	box(YELLOW,Vector3(.92,2.061,-1.64),Vector3(.694,.138,.943))
	cabin(Vector3(-.692,1.293,-1.311),1.077)
	drum(INK,Vector3(.627,2.539,-2.669),.071,.562)
	box(INK,Vector3(0,2.05,-3.605),Vector3(1.784,.23,.074))
	for s in SIDES:
		for i in 6:
			box(SLATE,Vector3(s*1.285,1.859,-3.161+i*.151),Vector3(.026,.38,.064),Vector3(.18,0,0))
		box(RED,Vector3(s*1.017,1.656,-3.637),Vector3(.213,.102,.049))
	# Boom, dipper and curling linkage to the right of the cab.
	var x := .307
	profile(YELLOW,x,.431,[[1.618,-1.04],[3.744,.019],[3.214,.472],[1.464,-.528]])
	profile(YELLOW,x,.431,[[3.214,.472],[3.744,.019],[4.219,2.468],[3.878,2.565]])
	profile(YELLOW,x,.339,[[4.68,2.219],[4.718,2.522],[4.04,2.768],[.722,3.255],[.706,3.001],[3.927,2.291]])
	for s in SIDES:
		ram(Vector3(x+.322*s,1.423,-.312),Vector3(x+.322*s,3.463,.623),.145)
		ram(Vector3(x+.193*s,3.762,2.725),Vector3(x+.193*s,1.376,3.364),.109)
		bar(TRIM,Vector3(x+.193*s,1.376,3.364),Vector3(x+.193*s,.818,3.514),.093)
	ram(Vector3(x,3.76,.101),Vector3(x,4.563,2.381),.179)
	for joint in [[1.672,-.721],[3.469,.623],[4.053,2.445],[4.567,2.397],[.784,3.159]]:
		var p := Vector3(x,joint[0],joint[1])
		add(OCHRE,MeshKit.xcyl(.164,.564,p))
		add(TRIM,MeshKit.xcyl(.097,.611,p))
	for s in SIDES:
		profile(TRIM,x+.547*s,.066,[[.064,2.433],[.024,3.305],[.329,3.638],[.86,3.552],[.929,3.012]])
	box(SLATE,Vector3(x,.067,2.895),Vector3(1.126,.115,.939))
	bar(SLATE,Vector3(x,.063,3.306),Vector3(x,.331,3.628),1.122,.086)
	box(SLATE,Vector3(x,.591,3.589),Vector3(1.118,.557,.088),Vector3(-.143,0,0))
	box(SLATE,Vector3(x,.879,3.281),Vector3(1.126,.107,.554))
	for i in 5: box(STEEL,Vector3(x+(i-2)*.233,.057,2.359),Vector3(.126,.112,.337))


func loader() -> void:
	box(INK,Vector3(0,.888,-.565),Vector3(1.348,.529,5.336))
	profile(YELLOW,0,1.93,[[.936,-3.297],[1.895,-3.297],[2.199,-2.847],[2.199,-1.657],[.981,-1.657]])
	box(TRIM,Vector3(0,1.518,-3.313),Vector3(1.443,.651,.036))
	for z in [-2.006,1.102]:
		axle(z,1.036,.773,.528,-.015)
		for s in SIDES:
			var hub := Vector3(1.036*s,.758,z)
			add(YELLOW,MeshKit.xcyl(.44,.576,hub,16))
			add(OCHRE,MeshKit.xcyl(.229,.602,hub))
			for j in 18:
				var a := TAU*j/18
				box(TREAD,hub+Vector3(0,cos(a),sin(a))*.76,Vector3(.559,.089,.147),Vector3(a,0,0))
			box(YELLOW,Vector3(1.027*s,1.635,z),Vector3(.624,.107,1.514))
	box(YELLOW,Vector3(0,1.246,-.591),Vector3(1.869,.435,2.23))
	cabin(Vector3(0,1.436,-.739),1.536)
	drum(TRIM,Vector3(.618,2.568,-1.989),.079,.962)
	lamps(-3.321,.96,1.057,true)
	for s in SIDES:
		for y in [.43,.71,.99]:
			box(TRIM,Vector3(1.022*s,y,-.572),Vector3(.387,.063,.544))
		for z in [-.804,-.34]:
			box(SLATE,Vector3(.953*s,.897,z),Vector3(.079,1.062,.056))
		for i in 5:
			box(INK,Vector3(.969*s,1.818,-3.083+i*.123),Vector3(.028,.325,.061))
		var x: float = .563*s
		box(TRIM,Vector3(.716*s,1.35,1.112),Vector3(.128,.526,.29))
		profile(YELLOW,x,.194,[[1.33,.077],[1.693,.17],[1.864,1.211],[1.47,1.102]])
		profile(YELLOW,x,.194,[[1.47,1.102],[1.864,1.211],[.482,2.285],[.285,2.107]])
		ram(Vector3(x,.562,.123),Vector3(x,1.572,1.154),.183)
		for p in [Vector3(x,1.345,.297),Vector3(x,.427,2.194)]:
			add(TRIM,MeshKit.xcyl(.108,.256,p))
		profile(SLATE,s*1.337,.075,[[.061,2.414],[.011,3.421],[.488,3.013],[1.247,2.691],[1.143,2.217]])
	ram(Vector3(0,1.385,.261),Vector3(0,1.086,2.176),.236)
	box(TREAD,Vector3(0,.067,2.899),Vector3(2.701,.109,1.061))
	box(TRIM,Vector3(0,.617,2.313),Vector3(2.702,1.174,.122),Vector3(-.172,0,0))
	box(STEEL,Vector3(0,.036,3.389),Vector3(2.749,.084,.173))
	bar(TRIM,Vector3(0,1.144,2.219),Vector3(0,1.252,2.699),2.735,.095)


func office() -> void:
	for s in SIDES:
		box(SLATE,Vector3(s*2.114,.176,-.369),Vector3(.251,.429,2.509))
		box(STEEL,Vector3(s*2.568,1.648,-.376),Vector3(.147,2.766,2.59))
	box(BLUE,Vector3(0,1.617,-.386),Vector3(5.167,2.584,2.507))
	for i in 33:
		box("2a5681",Vector3((i-16)*.154,1.602,.877),Vector3(.042,2.58,.041))
	for y in [.356,2.924]:
		box("244263",Vector3(0,y,-.378),Vector3(5.355,.191,2.688))
	box(STEEL,Vector3(0,3.051,-.378),Vector3(5.396,.081,2.731))
	for x in [-1.679,-.154]:
		box(CREAM,Vector3(x,1.855,.914),Vector3(1.194,1.186,.097))
		box(GLASS,Vector3(x,1.855,.971),Vector3(1.034,1.015,.044))
		box(SKY,Vector3(x,2.178,.997),Vector3(1.026,.298,.012))
		box(CREAM,Vector3(x,1.85,1.004),Vector3(.047,1.044,.027))
		box(STEEL,Vector3(x,1.251,.995),Vector3(1.259,.059,.188))
	box(INK,Vector3(1.544,1.479,.92),Vector3(1.113,2.191,.096))
	box(CREAM,Vector3(1.544,1.479,.975),Vector3(.993,2.11,.056))
	box(TRIM,Vector3(1.851,1.368,1.044),Vector3(.164,.038,.086))
	box(BLUE,Vector3(1.544,1.946,1.019),Vector3(.866,.243,.028))
	text(CREAM,"BOD",Vector3(1.544,1.946,1.04),.024)
	for i in 2:
		box(TRIM,Vector3(1.544,.073+.105*i,1.512-i*.352),Vector3(1.229,.234+.21*i,.349))
		box(STEEL,Vector3(1.544,.196+.21*i,1.512-i*.352),Vector3(1.265,.046,.358))


func skip() -> void:
	# Open roll-off skip, dark folded lining and lifting eyes.
	add(ORANGE,MeshKit.prism([1.422,-.792,.792,.077],[1.788,-.927,.927,1.282]))
	add("6c4a3e",MeshKit.prism([1.731,-.892,.892,1.287],[1.696,-.867,.867,1.291]))
	for s in SIDES:
		box(ORANGE,Vector3(0,1.313,.936*s),Vector3(3.618,.132,.093))
		box(ORANGE,Vector3(1.754*s,1.313,0),Vector3(.111,.132,1.845))
		box(SLATE,Vector3(0,.067,.621*s),Vector3(2.968,.17,.138))
		for i in 5:
			box("ba451d",Vector3((i-2)*.647,.699,.877*s),Vector3(.094,1.145,.077),Vector3(.112*s,0,0))
		for x in [-1.167,1.167]:
			box(INK,Vector3(x,1.073,.928*s),Vector3(.159,.212,.098))
			box(CREAM,Vector3(x,.494,.858*s),Vector3(.318,.114,.036),Vector3(.112*s,0,0))
	for i in 8:
		box(PLANK if i%2 else WOOD,Vector3(.106*cos(i),1.321+.025*i,.45*sin(i*1.72)),Vector3(2.328,.064,.163),Vector3(0,.29*cos(i),.064*sin(i)))


func pipes() -> void:
	for x in [-1.163,1.163]:
		box(WOOD,Vector3(x,.075,0),Vector3(.178,.182,1.664))
		for s in SIDES:
			box(PLANK,Vector3(x,.326,s*.772),Vector3(.157,.622,.101))
	for layer in 3:
		for i in (3-layer):
			var p := Vector3(0,.401+.416*layer,.484*(i-1+.5*layer))
			add(SLATE,MeshKit.xcyl(.24,3.83,p))
			for s in SIDES:
				add(TRIM,MeshKit.xcyl(.253,.102,p+Vector3(s*1.861,0,0)))
				add(INK,MeshKit.xcyl(.197,.021,p+Vector3(s*1.918,0,0)))
	for x in [-.941,.941]:
		for s in SIDES:
			bar(YELLOW,Vector3(x,.441,s*.745),Vector3(x,1.463,s*.15),.067)
		box(YELLOW,Vector3(x,1.46,0),Vector3(.072,.049,.334))


func reel() -> void:
	add(INK,MeshKit.xcyl(.51,.91,Vector3.UP*.665,16))
	for i in 12:
		add(TREAD,MeshKit.xcyl(.532,.053,Vector3(.069*(i-5.5),.665,0),16))
	for s in SIDES:
		var p := Vector3(.461*s,.665,0)
		add(PLANK,MeshKit.xcyl(.674,.09,p,16))
		add(WOOD,MeshKit.xcyl(.282,.11,p))
		add(INK,MeshKit.xcyl(.111,.116,p))
		for i in 6:
			var a := Vector2.from_angle(TAU*i/6)*.215
			add(TRIM,MeshKit.xcyl(.027,.121,p+Vector3(0,a.x,a.y),6))


func foot() -> void:
	box(TYRE,Vector3(0,.053,0),Vector3(.467,.157,.746))
	box(TRIM,Vector3(0,.139,0),Vector3(.349,.042,.597))


func sign_board() -> void:
	foot()
	box(STEEL,Vector3(0,.797,0),Vector3(.054,1.376,.057))
	# Swedish A20 pictogram.
	for layer in 2:
		var p := Vector3(0,1.17,.041+.011*layer)
		var r := .513-.117*layer
		add("c62521" if layer==0 else REFLECT,[p+Vector3(-r,-.584*r,0),p+Vector3(r,-.584*r,0),p+Vector3(0,1.15*r,0)])
	oval(INK,Vector3(-.052,1.384,.068),Vector3(.043,.043,.013),0,true)
	bar(INK,Vector3(-.069,1.328,.071),Vector3(.077,1.215,.071),.058)
	for s in SIDES:
		bar(INK,Vector3(.063,1.214,.073),Vector3(.074+.119*s,1.007,.073),.041)
	bar(INK,Vector3(-.054,1.301,.071),Vector3(-.093,1.143,.071),.028)
	bar(INK,Vector3(.121,1.246,.077),Vector3(-.232,1.045,.077),.017)
	add(INK,[Vector3(-.316,.988,.07),Vector3(-.212,1.087,.07),Vector3(-.118,.988,.07)])


func barrier() -> void:
	for s in SIDES:
		box(TYRE,Vector3(s*1.055,.046,0),Vector3(.249,.149,.712))
		box(STEEL,Vector3(s*1.055,.642,0),Vector3(.065,1.171,.065))
	for i in 9:
		box(TRIM,Vector3((i-4)*.211,.648,0),Vector3(.027,.596,.027))
	for y in [.326,1.016]:
		box("c9291b",Vector3(0,y,0),Vector3(2.383,.231,.086))
		for i in 5:
			box(REFLECT,Vector3((i-2)*.476,y,0),Vector3(.248,.232,.091))


func cone() -> void:
	box(TYRE,Vector3(0,.03,0),Vector3(.444,.094,.444))
	for i in 5:
		drum(ORANGE if i%2==0 else CREAM,Vector3.UP*(.139+.131*i),.171-.026*i,.131,.145-.026*i,10)
	drum(INK,Vector3.UP*.73,.034,.01,.034,10)


func marker() -> void:
	foot()
	box("cd331b",Vector3(0,.834,0),Vector3(.324,1.39,.06))
	for i in 4:
		var p := Vector3(0,.318+i*.316,0)
		for s in SIDES:
			var a := p+Vector3(-.162,-.14,.033*s)
			var b := p+Vector3(.162,.057,.033*s)
			var h := Vector3.UP*.149
			add(REFLECT,[a,b,b+h,a,b+h,a+h])


func lens(col: String, y: float, z: float, r: float) -> void:
	add(col,Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(0,y,z))*MeshKit.cylinder(r,r,.017,12))


func signal_cart() -> void:
	box(YELLOW,Vector3(0,.359,0),Vector3(.661,.533,.871))
	box(TREAD,Vector3(0,.64,0),Vector3(.683,.056,.892))
	for s in SIDES:
		add(TYRE,MeshKit.xcyl(.193,.12,Vector3(.373*s,.184,-.308)))
		add(STEEL,MeshKit.xcyl(.094,.137,Vector3(.373*s,.184,-.308)))
		box(TRIM,Vector3(.238*s,.056,.347),Vector3(.079,.189,.101))
		bar(TRIM,Vector3(.268*s,.493,-.331),Vector3(.268*s,1.044,-.488),.041)
	box(INK,Vector3(0,1.035,-.487),Vector3(.602,.058,.061))
	drum(STEEL,Vector3(0,1.37,0),.058,1.47)
	box(INK,Vector3(0,2.247,0),Vector3(.42,1.066,.322))
	for i in 3:
		var y := 2.562-i*.317
		lens(["652b28","674525","204537"][i],y,.168,.126)
		box(TREAD,Vector3(0,y+.142,.243),Vector3(.297,.033,.206),Vector3(.093,0,0))
	part("amber")
	lens(ALERT,2.245,.19,.121)


func compactor() -> void:
	box(SLATE,Vector3(0,.042,.23),Vector3(.606,.116,.852))
	box(ORANGE,Vector3(0,.186,.23),Vector3(.527,.167,.687))
	box(INK,Vector3(0,.384,.236),Vector3(.432,.309,.402))
	box(RED,Vector3(0,.561,.259),Vector3(.436,.162,.378))
	drum(TYRE,Vector3(.069,.656,.311),.069,.043)
	for s in SIDES:
		add(STEEL,MeshKit.xcyl(.121,.048,Vector3(.217*s,.366,.241)))
		bar(TRIM,Vector3(.211*s,.19,-.031),Vector3(.211*s,1.103,-.633),.041)
	box(INK,Vector3(0,1.098,-.631),Vector3(.537,.062,.062))
