extends "res://world/town/shape.gd"


func recycling() -> void:
	for i in 3:
		var x := (i-1)*1.75
		var c: String = ["336651","426d58","315346"][i]
		box(TRIM,Vector3(x,.104,0),Vector3(1.6,.205,1.52))
		box(c,Vector3(x,.842,0),Vector3(1.56,1.35,1.47))
		add(c,Transform3D(Basis(),Vector3.RIGHT*x)*MeshKit.prism([.78,-.735,.735,1.5],[.55,-.53,.53,1.933]))
		drum(STEEL,Vector3(x,1.98,0),.09,.12)
		for s in SIDES:
			box(GREEN,Vector3(x+s*.708,.8,.754),Vector3(.066,1.26,.062))
		box(CREAM,Vector3(x,.886,.75),Vector3(1.26,.46,.046))
		text(c,["GLAS","TIDNINGAR","PAPPER"][i],Vector3(x,.906,.78),.02)
		if i==0:
			for s in SIDES: oval(INK,Vector3(x+s*.321,1.327,.745),Vector3(.128,.128,.03))
		else: box(INK,Vector3(x,1.327,.745),Vector3(.934,.147,.05))


func notice() -> void:
	for s in SIDES:
		box(WOOD,Vector3(.88*s,1.07,0),Vector3(.13,2.25,.134))
		box(PLANK,Vector3(0,1.42+s*.589,.065),Vector3(1.94,.08,.113))
	box("674934",Vector3(0,1.415,0),Vector3(1.755,1.11,.117))
	box("554846",Vector3(0,2.105,0),Vector3(2.12,.1,.605),Vector3(.16,0,0))
	for i in 3:
		var x := (i-1)*.525
		var y := 1.48-.076*(i%2)
		box(["efca75","d4e3de","f4e7c7"][i],Vector3(x,y,.069),Vector3(.473,.686,.015))
		text(INK,["LOPPIS","DANSBAND","ORIENTERING"][i],Vector3(x,y+.195,.083),.0066)
		box([RED,GLASS,GREEN][i],Vector3(x,y+.024,.082),Vector3(.385,.205,.01))
		for j in 3: box(TRIM,Vector3(x,y-.15-j*.051,.082),Vector3(.351-.037*j,.015,.01))
		for s in SIDES: oval(RED,Vector3(x+.196*s,y+.302,.086),Vector3.ONE*.016,0,true)


func hut(kind: String) -> void:
	var greenhouse := kind=="vaxthus"
	var electrical := kind=="trafo"
	var c := "668173" if electrical else (STEEL if greenhouse else RED)
	var h := 2.37 if electrical else 1.88
	var depth := 1.78 if greenhouse else 1.32
	box(TRIM,Vector3(0,.12,0),Vector3(3.12,.24,2*depth))
	if not greenhouse:
		box(c,Vector3(0,h/2,0),Vector3(3,h,depth*2))
		add(c,MeshKit.prism([1.5,-depth,depth,h],[.02,-depth,depth,h+.65]))
	else:
		for i in 4:
			box("5b4938",Vector3(.791*(i-1.5),.374,0),Vector3(.59,.31,3.2))
	for s in SIDES:
		var angle: float = -s*.411
		if not greenhouse:
			box("47454a",Vector3(s*.812,h+.342,0),Vector3(1.84,.113,2*depth+.34),Vector3(0,0,angle))
		for i in 7:
			var z := depth*(i/3.0-1)
			box(c,Vector3(s*1.508,h/2,z),Vector3(.086,h,.075))
			if greenhouse: bar(c,Vector3(s*1.51,h,z),Vector3(0,h+.66,z),.054)
		for y in [.25,h*.56,h]:
			box(c,Vector3(0,y,s*depth),Vector3(3.1,.07,.07))
			box(c,Vector3(s*1.51,y,0),Vector3(.07,.07,depth*2))
		for i in 5: box(c,Vector3(i*.712-1.424,h/2,s*depth),Vector3(.066,h,.063))
		if greenhouse:
			box("7e9f9b",Vector3(s*1.5,h*.77,-depth*.5),Vector3(.025,.75,depth-.08))
			box("92aaa2",Vector3(s*.745,h+.321,-.26),Vector3(1.61,.024,1.46),Vector3(0,0,angle))
			for j in 9:
				var p := Vector3(s*(1.32+.25*sin(2.4*j)),.32,1.48*j/4-1.49)
				bar("425531",p,p+Vector3(.15,.82,0),.02)
				for k in 4: oval(["7e8e43","37593b","527437"][j%3],p+Vector3(.18*sin(k*3+j),k*.2,.04),Vector3(.34,.26,.29),0,true)
		elif electrical:
			box("527064",Vector3(s*.688,1.156,depth+.043),Vector3(1.27,1.936,.069))
			for i in 8: box(INK,Vector3(s*.688,.431+i*.066,depth+.083),Vector3(1.01,.026,.014))
			warning(Vector3(s*.688,1.642,depth+.087))
			box(INK,Vector3(s*.151,1.172,depth+.092),Vector3(.046,.18,.062))
		else:
			box("5d4031",Vector3(0,.981,depth+.064),Vector3(2.58,1.521,.072))
			for i in 6:
				for j in 5:
					var centre := Vector3(s*(.119+i*.21),.396+j*.289,depth+.134)
					add(["a57648","d7a971","be8c53"][(i+j)%3],Transform3D(Basis(Vector3.RIGHT,PI/2),centre)*MeshKit.cylinder(.104,.104,.15,7))
	box(TRIM,Vector3(0,h+.666,0),Vector3(.12,.12,depth*2+.24))


func garden(kind: String) -> void:
	match kind:
		"torkvinda":
			drum(STEEL,Vector3(0,1.027,0),.035,2.054)
			for i in 4:
				var a := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)
				var b := a.rotated(Vector3.UP,PI/2)
				bar(STEEL,Vector3.UP*1.375,Vector3.UP*1.954+a*1.656,.043)
				for r in [.553,.902,1.27,1.65]:
					var y: Vector3 = Vector3.UP*(1.375+r*.35)
					bar(CREAM,y+a*r,y+b*r,.01)
				var tilt := atan2(a.z-b.z,b.x-a.x)
				box([CREAM,SKY,"cf8878",CREAM][i],(a+b)*.825+Vector3.UP*1.504,Vector3(1.169,.901,.025),Vector3(0,tilt,0))
		"klippare":
			oval(INK,Vector3(0,.113,0),Vector3(.312,.115,.41))
			oval("d95827",Vector3(0,.194,0),Vector3(.299,.118,.399))
			box(INK,Vector3(0,.3,0),Vector3(.22,.038,.221))
			box("df3022",Vector3(0,.329,.046),Vector3(.147,.03,.063))
			for s in SIDES: add(TYRE,MeshKit.xcyl(.116,.059,Vector3(s*.277,.117,-.134)))
		"mjolk":
			for s in SIDES:
				for j in SIDES: box(WOOD,Vector3(s*.765,.481,j*.344),Vector3(.099,.963,.097))
				box(PLANK,Vector3(0,.966,s*.209),Vector3(1.861,.104,.387))
				var p := Vector3(.336*s,1.369,0)
				drum(STEEL,p,.237,.7,.21)
				drum(STEEL,p+Vector3.UP*.418,.21,.157,.128)
				drum(TRIM,p+Vector3.UP*.535,.163,.077)
				for j in SIDES: box(TRIM,p+Vector3(.243*j,.239,0),Vector3(.08,.063,.149))
		"holk","matare":
			var feed := kind=="matare"
			box(WOOD,Vector3(0,1.135,0),Vector3(.087,2.27,.091))
			var p := Vector3(0,2.061,.144)
			box(RED if not feed else PLANK,p,Vector3(.242,.376,.207))
			box(TRIM,p+Vector3.UP*.214,Vector3(.33,.051,.341),Vector3(.18,0,0))
			if feed:
				box(WOOD,p-Vector3.UP*.215,Vector3(.491,.059,.465))
				drum("dec088",p-Vector3.UP*.17,.204,.044)
			else:
				oval(INK,p+Vector3(0,.069,.106),Vector3(.048,.048,.009))
				bar(WOOD,p+Vector3(0,-.045,.082),p+Vector3(0,-.045,.222),.019)
		"sno":
			drum("ec4124",Vector3.UP*.975,.032,2.05,.026,7)
			drum(CREAM,Vector3.UP*1.774,.033,.146,.032,7)
		"lykta":
			box(TRIM,Vector3(0,.322,-.259),Vector3(.523,.649,.127))
			box(STEEL,Vector3(0,.574,-.192),Vector3(.26,.021,.013))
			box(STEEL,Vector3(0,.499,-.192),Vector3(.019,.28,.013))
			drum(INK,Vector3.UP*.227,.021,.454)
			drum(INK,Vector3.UP*.426,.131,.044,.127,6)
			drum(INK,Vector3.UP*.753,.144,.123,.032,6)
			for i in 4:
				box(INK, Vector3(.075*cos(PI/4+i*PI/2),.569,.075*sin(PI/4+i*PI/2))*Vector3(1.45,1,1.45),Vector3(.016,.273,.015))
			part("flame")
			drum("ffc361",Vector3.UP*.56,.08,.224,.082,6)


func dock() -> void:
	# Shore is at local -Z. Set the origin on the water surface.
	for i in 23:
		box(PLANK if i%4 else "ac8059",Vector3(0,.314,.232*i-1.368),Vector3(1.913,.094,.223))
	for s in SIDES:
		box(WOOD,Vector3(.78*s,.193,1.19),Vector3(.131,.178,5.25))
		for z in [-1.12,1,3.48]: box(WOOD,Vector3(.805*s,-.41,z),Vector3(.144,2.094,.144))
		var x: float = s*.263
		bar(STEEL,Vector3(x,.36,3.373),Vector3(x,.976,3.373),.053)
		bar(STEEL,Vector3(x,.976,3.373),Vector3(x,.976,4.07),.053)
		bar(STEEL,Vector3(x,.976,4.07),Vector3(x,-.729,4.07),.053)
	for i in 5: box(STEEL,Vector3(0,.221-i*.204,4.071),Vector3(.592,.043,.115))
	box(WOOD,Vector3(-.77,1.083,-.84),Vector3(.083,1.615,.101))
	ring("ed5625",Vector3(-.77,1.414,-.739),.325,.094,true)


func skiff() -> void:
	# Tapered hull with an open interior, painted strakes and three thwarts.
	var stations := [[-1.92,.49,.42],[-1.27,.719,.367],[.41,.762,.338],[1.41,.48,.41],[2.12,.028,.524]]
	for i in stations.size()-1:
		var a: Array = stations[i]
		var b: Array = stations[i+1]
		for s in SIDES:
			var u := Vector3(a[1]*s,a[2],a[0])
			var v := Vector3(b[1]*s,b[2],b[0])
			var w := Vector3(b[1]*s*.59,-.163,b[0])
			var q := Vector3(a[1]*s*.59,-.163,a[0])
			add("e2d6ad",[u,v,w,u,w,q])
			bar(WOOD,u,v,.063)
			bar("4f756d",u.lerp(q,.325),v.lerp(w,.325),.062)
		box(WOOD,Vector3(0,.067,(a[0]+b[0])*.5),Vector3(minf(a[1],b[1])*1.44,.086,b[0]-a[0]))
	box("e2d6ad",Vector3(0,.173,-1.92),Vector3(.978,.473,.081))
	for z in [-1.33,-.18,.934]: box(PLANK,Vector3(0,.266,z),Vector3(1.208,.057,.329))
	for s in SIDES:
		bar("775037",Vector3(s*.32,.342,-1.59),Vector3(s*.22,.342,1.106),.053)
		box(PLANK,Vector3(s*.24,.348,.868),Vector3(.15,.053,.611))


func fence() -> void:
	for i in 3:
		for s in SIDES:
			drum("796452",Vector3((i-1)*1.61,.564,s*.093),.058,1.156,.042,6)
		for y in [.39,.936]:
			bar(WOOD,Vector3((i-1)*1.61,y,-.164),Vector3((i-1)*1.61,y,.164),.039)
	for i in 6:
		bar("a58361",Vector3(-1.7,.063+i*.15,0),Vector3(1.7,.398+i*.15,0),.077)
	box(WOOD,Vector3(0,1.143,0),Vector3(.514,.056,.355))


func pasture() -> void:
	for s in SIDES:
		for i in 7:
			for p in [Vector3((i-3)*2,.515,6*s),Vector3(6*s,.515,(i-3)*2)]:
				if absf(p.x)==6 and absf(p.z)==6 and i==0: continue
				box("90745c",p,Vector3(.091,1.164,.091))
		for y in [.486,.962]:
			box(PLANK,Vector3(0,y,6*s),Vector3(12,.1,.041))
			box(PLANK,Vector3(6*s,y,0),Vector3(.041,.1,12))
