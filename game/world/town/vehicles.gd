# Parked vehicles. Axles are measured from the centre of each parking space.
extends "res://world/town/shape.gd"

const POST := "1698cb"
const DHL := "ffcc18"
const TRACTOR := "c63e27"
const HITCH := .3  # where the timber trailer's drawbar meets the truck, local Z

var moving := false  # driving (traffic.gd): each wheel, and the timber trailer, is its own part
var axles := 0
var prefix := ""


func axle(z: float, track: float, r: float, tyre := .26, y := 0.0) -> void:
	axles += 1
	var body := current
	for s in SIDES:
		var hub := Vector3(s*track, r+y, z)
		if moving: part("%sWheel_%d_%s" % [prefix, axles, "L" if s > 0 else "R"], hub)
		add(TYRE, MeshKit.xcyl(r, tyre, hub, 16))
		add(STEEL, MeshKit.xcyl(.65*r, tyre+.024, hub))
		add(TRIM, MeshKit.xcyl(.48*r, tyre+.034, hub))
		add("dad8c9", MeshKit.xcyl(.26*r, tyre+.054, hub))
		for i in 6:
			var a := Vector2.from_angle(TAU*i/6)*r*.39
			add(INK, MeshKit.xcyl(.063*r, .02, hub+Vector3(s*(tyre/2+.02),a.x,a.y), 6))
	current = body


func lamps(z: float, width: float, y: float, rear := false) -> void:
	var f := -1 if rear else 1
	var body := current
	for s in SIDES:
		var p := Vector3(s*(width-.235),y,z)
		box(INK, p, Vector3(.394,.183,.062))
		if moving:  # the glass its own part, lit at dusk (traffic.gd)
			var key := prefix+("tail" if rear else "head")
			if parts.has(key): current = parts[key]
			else: part(key, body.pivot)
		box("ed3527" if rear else LIGHT, p+Vector3(-s*.044,0,f*.035), Vector3(.245,.113,.025))
		current = body
		box("f89c2b",p+Vector3(s*.14,0,f*.035),Vector3(.062,.113,.025))
	box(INK,Vector3(0,y-.075,z),Vector3(.55,.17,.08))
	box(CREAM,Vector3(0,y-.075,z+.048*f),Vector3(.5,.113,.02))


func cab(color: String, nose: float, half: float, floor_y: float, high: bool) -> void:
	var hood := .12 if high else .66
	var wind := nose-hood
	var rake := .09 if high else .38
	var h := floor_y+.72
	var roof := h+1.04
	var back := wind-1.6
	box(color,Vector3(0,floor_y+.36,(nose+back)/2),Vector3(2*half,.72,nose-back))
	add(color,MeshKit.prism([half,back,wind,h],[half-.065,back,wind-rake,roof]))
	box(color,Vector3(0,roof+.055,wind-.86),Vector3(2*half-.07,.12,1.61))
	box(GLASS,Vector3(0,h+.5,wind-rake*.48+.012),Vector3(half*2-.21,.91,.044),Vector3(-atan(rake/1.04),0,0))
	box(SKY,Vector3(0,h+.864,wind-rake*.83+.038),Vector3(half*2-.23,.14,.018),Vector3(-atan(rake/1.04),0,0))
	for s in SIDES:
		var a := Vector3(s*(half-.001),h+.07,wind-.1)
		var b := Vector3(a.x,a.y,back+.16)
		var c := Vector3(s*(half-.048),h+.94,back+.16)
		var d := Vector3(c.x,c.y,wind-rake-.09)
		add(GLASS,[a,b,c,a,c,d])
		bar(INK,Vector3(s*half,h+.3,wind-.43),Vector3(s*(half+.18),h+.32,wind-.21),.05)
		box(INK,Vector3(s*(half+.18),h+.42,wind-.2),Vector3(.145,.31,.16))
		box(TRIM,Vector3(s*(half+.015),h-.115,back+.32),Vector3(.035,.058,.22))
		bar(INK,Vector3(s*.06,h+.07,wind+.04),Vector3(s*.72,h+.197,wind+.045-rake*.17),.025)
	box(TRIM,Vector3(0,floor_y+.065,nose+.032),Vector3(half*2,.21,.115))
	box(INK,Vector3(0,floor_y+.413,nose+.025),Vector3(half*1.04,.29,.05))
	for i in 3: box(STEEL,Vector3(0,floor_y+.325+i*.088,nose+.06),Vector3(half,.024,.015))
	lamps(nose+.044,half,floor_y+.34)


func van(kind: String) -> void:
	var color: String = {"postnord":POST,"dhl":DHL,"glassbil":CREAM}[kind]
	box(INK,Vector3(0,.485,0),Vector3(1.43,.34,5.32))
	cab(color,2.77,.983,.59,false)
	box(color,Vector3(0,1.55,-1.148),Vector3(2.0,2.01,3.37))
	box(color,Vector3(0,2.56,-.52),Vector3(1.89,.145,4.52))
	box(TRIM,Vector3(0,.55,-2.84),Vector3(2.04,.21,.149))
	axle(-1.73,.899,.368)
	axle(1.79,.899,.368)
	for s in SIDES:
		box(TRIM,Vector3(s,.835,-1.15),Vector3(.033,.073,3.27))
		var yaw: float = s*PI/2
		if kind == "glassbil":
			box("318dcc",Vector3(s*1.007,1.67,-1.157),Vector3(.03,1.26,3.29))
			text(CREAM,"GLASS",Vector3(s*1.032,1.89,-1.13),.082,yaw)
			for i in 6:
				var p := Vector3(s*1.044,1.393,-2.4+i*.49)
				drum("dda55b",p,.015,.25,.102,6)
				oval(["ed8d92","fff3c9","916047"][i%3],p+Vector3.UP*.14,Vector3.ONE*.121)
			box(STEEL,Vector3(s*.48,2.716,-.32),Vector3(.44,.185,.88))
		elif kind == "postnord":
			text(CREAM,"POSTNORD",Vector3(s*1.016,1.74,-1.15),.056,yaw)
			box("90d5ea",Vector3(s*1.015,1.31,-1.15),Vector3(.018,.056,3.19))
		else:
			text("cf162b","DHL",Vector3(s*1.016,1.7,-1.15),.091,yaw)
			for i in 3:
				for side in SIDES: box("cf162b",Vector3(s*1.015,1.58+.107*i,-1.15+1.205*side),Vector3(.02,.052,.59))
		box(INK,Vector3(.88*s,1.033,-2.845),Vector3(.148,.64,.04))
		box("cf2935",Vector3(.88*s,1.06,-2.88),Vector3(.108,.48,.04))
	box(TRIM,Vector3(0,1.55,-2.84),Vector3(.022,1.91,.023))
	box(CREAM,Vector3(.35,.798,-2.853),Vector3(.5,.12,.02))


func truck(timber: bool) -> void:
	var nose := 9.0 if timber else 4.65
	var color := "9a3030" if timber else "409068"
	var tail := -8.97 if timber else -4.59
	cab(color,nose,1.213,1.012,true)
	box(TRIM,Vector3(0,.863,nose-4.58),Vector3(1.83,.457,8.85))
	for z in [nose-1.34,nose-6.42,nose-7.8]: axle(z,1.064,.52,.368)
	if not timber: lamps(tail,1.165,.8,true)
	for s in SIDES:
		box("e98226",Vector3(s*.88,2.96,nose-.625),Vector3(.215,.21,.216))
		box(STEEL,Vector3(s*.975,.795,nose-4.02),Vector3(.39,.52,1.81))
	if not timber:
		box("dedfd2",Vector3(0,2.18,-.286),Vector3(2.46,2.24,5.79))
		box(color,Vector3(0,2.155,-3.641),Vector3(2.47,2.19,1.011))
		box(TRIM,Vector3(0,1.784,-4.191),Vector3(1.99,1.247,.18))
		for s in SIDES:
			box(color,Vector3(s*1.243,2.175,-.255),Vector3(.04,.902,5.64))
			text(CREAM,"ÅTERVINNING",Vector3(s*1.274,2.175,-.255),.068,s*PI/2)
			bar(STEEL,Vector3(s*1.209,3.17,-3.203),Vector3(s*1.209,1.137,-4.478),.128)
			box(GOLD,Vector3(s*.597,1.218,-4.447),Vector3(.811,.22,.21))
		return
	for centre in [3.537,-5.21]:
		if centre < 0:  # the trailer, from its drawbar back
			if moving:
				part("trailer", Vector3(0,0,HITCH))
				axles = 0
				prefix = "Trailer_"
			lamps(tail,1.165,.8,true)
			box(INK,Vector3(0,.869,-.75),Vector3(.23,.25,2.63))
			box(TRIM,Vector3(0,.875,-5.22),Vector3(1.849,.442,7.53))
			for z in [-2.49,-6.8,-8.11]: axle(z,1.062,.52,.369)
		var length := 6.62 if centre>0 else 7.25
		for i in 4:
			for j in 5:
				var p := Vector3((j-2)*.433,1.318+i*.426,centre)
				var size := length-.145*((i+2*j)%3)
				var rot := Basis(Vector3.RIGHT,PI/2)
				add(["705044","604333","885b3a"][(i+j)%3],Transform3D(rot,p)*MeshKit.cylinder(.211,.214,size,9))
				for s in SIDES:
					add("d49c60",Transform3D(rot,p+Vector3.BACK*s*size*.5)*MeshKit.cylinder(.18,.18,.012,9))
		for s in SIDES:
			for k in [-1,0,1]:
				box(RED,Vector3(1.163*s,2.017,centre+2.28*k),Vector3(.109,2.196,.128))


func tractor() -> void:
	box(INK,Vector3(0,.728,0),Vector3(.98,.35,3.82))
	axle(-1.057,.88,.766,.446)
	axle(1.31,.779,.483,.324)
	box(TRACTOR,Vector3(0,1.223,.918),Vector3(.998,.769,1.966))
	box(INK,Vector3(0,1.225,1.916),Vector3(.83,.604,.05))
	for i in 9: box(STEEL,Vector3(-.335+i*.083,1.225,1.946),Vector3(.027,.585,.026))
	box(TRACTOR,Vector3(0,1.35,-.84),Vector3(1.19,.603,1.655))
	box(GLASS,Vector3(0,2.14,-.881),Vector3(1.277,1.111,1.442))
	box(CREAM,Vector3(0,2.723,-.881),Vector3(1.456,.117,1.62))
	drum(INK,Vector3(.292,2.02,.65),.058,1.61)
	drum(TRACTOR,Vector3(.292,1.897,.65),.092,.71)
	for s in SIDES:
		for z in [-1.6,-.157]: box(INK,Vector3(s*.644,2.14,z),Vector3(.065,1.13,.061))
		box(TRACTOR,Vector3(.91*s,1.611,-1.04),Vector3(.57,.14,1.75))
		box(LIGHT,Vector3(s*.58,1.302,1.787),Vector3(.16,.15,.13))
		box(INK,Vector3(.507*s,1.358,.896),Vector3(.037,.184,1.53))
		text(CREAM,"VOLVO BM",Vector3(.531*s,1.358,.896),.021,s*PI/2)
		for i in 18:
			var a := i*TAU/18
			box(TYRE,Vector3(.88*s,.766+.753*cos(a),-1.057+.753*sin(a)),Vector3(.455,.071,.11),Vector3(a,0,0))


func epa() -> void:
	var c := CarModels.model("estate00")
	for key in ["B","Gl","K","C","Pl","T","H"]:
		add({"B":"713543","Gl":GLASS,"K":INK,"C":STEEL,"Pl":CREAM,"T":"df3022","H":LIGHT}[key],c[key])
	# Swedish slow vehicle triangle, just aft of the rear bumper.
	var rear := 0.0
	for v in c.B: rear = minf(rear,v.z)
	box(INK,Vector3(0,.61,rear),Vector3(.055,.56,.05))
	for i in 2:
		var w := .24-i*.066
		var p := Vector3(0,.819,rear-.043-.008*i)
		add("f34d2b" if i else "bb1d24",[p+Vector3(-w,-.6*w,0),p+Vector3(0,1.13*w,0),p+Vector3(w,-.6*w,0)])
	box(INK,Vector3(0,1.544,.532),Vector3(1.17,.071,.103))
	for i in 9: box(LIGHT,Vector3((i-4)*.123,1.544,.594),Vector3(.108,.049,.03))


func trailer(kind: String) -> void:
	var caravan := kind == "husvagn"
	var half := 1.075 if caravan else .81
	var length := 4.8 if caravan else 2.92
	var z := -.5
	axle(z,half-.078,.336,.225)
	box(STEEL,Vector3(0,.51,z),Vector3(2*half,.186,length))
	for s in SIDES:
		bar(STEEL,Vector3(s*half*.73,.47,z+length/2-.16),Vector3(0,.42,z+length/2+.98),.085)
		box(RED,Vector3(.64*s,.56,z-length/2-.018),Vector3(.184,.102,.04))
	if caravan:
		box(CREAM,Vector3(0,1.521,z),Vector3(2*half,1.96,length))
		box(CREAM,Vector3(0,2.56,z),Vector3(2,.13,4.57))
		box(STEEL,Vector3(0,2.684,-.26),Vector3(.621,.14,.76))
		for s in SIDES:
			for x in [-1.86,.836]:
				box(GLASS,Vector3(s*1.087,1.776,x),Vector3(.023,.658,1.314))
			box("456884",Vector3(s*1.09,1.218,z),Vector3(.02,.178,4.79))
			box(STEEL,Vector3(s*1.097,1.515,-.49),Vector3(.027,1.766,.673))
			box(GLASS,Vector3(s*1.118,1.945,-.49),Vector3(.023,.516,.422))
			box(GLASS,Vector3(0,1.754,z+s*2.412),Vector3(1.64,.681,.03))
	elif kind=="slap":
		for s in SIDES:
			box(STEEL,Vector3(s*.793,.845,z),Vector3(.056,.496,length))
			box(STEEL,Vector3(0,.845,z+s*1.435),Vector3(1.56,.496,.05))
			for j in 4: box(TRIM,Vector3(s*.825,.845,z-1.329+j*.886),Vector3(.037,.473,.06))
