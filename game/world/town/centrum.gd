# Static town centre scenery. Metres, facing the street along local +Z.
extends "res://world/town/shape.gd"

const TOMATO := "c83124"
const MUSTARD := "f7b425"
const MINT := "84b3a5"
const TEAL := "246561"
const BLUE := "295484"
const WINE := "982b34"


func make(kind: String) -> Dictionary:
	match kind:
		"korvkiosk": kiosk()
		"korvmeny": menu()
		"stabord": counter()
		"kafebord": terrace()
		"blomlada": planter()
		"glasskylt": ice_cream()
		"torgstand": berries()
		"snittblommor": florist()
		"pantstation": returns()
		"kundvagnar": carts()
	return parts


func kiosk() -> void:
	box(TRIM, Vector3(0,.09,-.206), Vector3(3.488,.26,2.658))
	box(MINT, Vector3(0,1.323,-.875), Vector3(3.54,2.24,1.304))
	box(MINT, Vector3(0,.622,.386), Vector3(3.54,.838,1.221))
	for s in SIDES:
		box(MINT, Vector3(s*1.72,1.71,.411), Vector3(.1,1.276,1.28))
		box(TEAL, Vector3(s*1.72,1.294,1.07), Vector3(.112,2.235,.304))
		box(CREAM, Vector3(s*1.775,1.284,-.269), Vector3(.051,.19,2.52))
		# Louvered side vents.
		for i in 5:
			box(TEAL, Vector3(s*1.784,1.692+.09*i,-.716), Vector3(.056,.05,.79))
	box(TEAL, Vector3(0,.603,1.073), Vector3(3.486,.824,.255))
	for i in 22:
		box(MINT, Vector3((i-10.5)*.15,.608,1.209), Vector3(.039,.799,.034))
	# Staff door on the back of the kiosk.
	box(TEAL, Vector3(.74,1.219,-1.543), Vector3(1.043,2.104,.057))
	box(CREAM, Vector3(.74,1.209,-1.576), Vector3(.911,2.012,.037))
	box(GLASS, Vector3(.74,1.786,-1.602), Vector3(.702,.602,.025))
	box(TRIM, Vector3(.406,1.123,-1.624), Vector3(.185,.047,.064))
	# Recessed serving hatch with a sliding pane and condiment bottles.
	box(INK, Vector3(0,1.669,-.21), Vector3(3.394,1.384,.049))
	box(TRIM, Vector3(0,1.005,.373), Vector3(3.354,.107,1.243))
	box(STEEL, Vector3(0,1.732,-.014), Vector3(1.863,.041,.354))
	for i in 4:
		var at := Vector3(-.311+i*.229,1.783,.021)
		drum(CREAM,at+Vector3.UP*.093,.079,.234,.093,8)
		drum(TOMATO,at+Vector3.UP*.104,.091,.088,.093,8)
	box(TRIM, Vector3(.241,1.233,.053), Vector3(.907,.344,.449))
	box(STEEL, Vector3(.241,1.425,.053), Vector3(.969,.048,.51))
	for x in [.034,.212,.39]:
		box(INK,Vector3(x,1.259,.293),Vector3(.071,.064,.03))
	box(TOMATO,Vector3(.586,1.259,.293),Vector3(.046,.044,.03))
	box(TEAL,Vector3(0,2.285,1.024),Vector3(3.35,.143,.171))
	box(GLASS, Vector3(-1.078,1.678,1.074), Vector3(1.116,1.213,.05))
	box(SKY, Vector3(-1.078,2.087,1.107), Vector3(1.087,.214,.027))
	box(STEEL, Vector3(-.503,1.663,1.119), Vector3(.053,1.264,.062))
	box(TEAL, Vector3(1.201,1.666,1.033), Vector3(.974,1.257,.036))
	box(CREAM, Vector3(1.168,1.701,1.08), Vector3(.804,1.047,.063))
	for i in 3:
		text(WINE, ["KORV","MOS","LÄSK"][i], Vector3(1.168,1.966-i*.267,1.118), .022)
	box(STEEL, Vector3(0,1.038,1.282), Vector3(3.633,.102,.583))
	condiments(Vector3(-.973,1.089,1.306))
	box(CREAM, Vector3(.73,1.169,1.296), Vector3(.232,.157,.194))
	box(TRIM, Vector3(.73,1.249,1.296), Vector3(.16,.013,.042))
	# Enamel fascia and shallow projecting roof.
	box(TEAL, Vector3(0,2.395,0), Vector3(3.899,.139,3.151))
	box(TOMATO, Vector3(0,2.697,0), Vector3(3.812,.526,3.026))
	box(CREAM, Vector3(0,2.981,0), Vector3(3.911,.062,3.147))
	text(CREAM,"KORVKIOSK",Vector3(0,2.709,1.524),.051)
	for s in SIDES:
		text(CREAM,"GRILL",Vector3(s*1.916,2.709,0),.052,s*PI/2)
		for y in [2.598,2.791]:
			box(MUSTARD,Vector3(s*1.643,y,1.522),Vector3(.357,.055,.018))
	drum(STEEL,Vector3(-1.107,3.197,-.718),.174,.412)
	drum(TRIM,Vector3(-1.107,3.43,-.718),.253,.076)


func condiments(at: Vector3) -> void:
	for s in SIDES:
		var p := at+Vector3(s*.062,0,0)
		var col := TOMATO if s < 0 else MUSTARD
		drum(col,p+Vector3.UP*.096,.045,.191,.044,8)
		drum(col,p+Vector3.UP*.213,.044,.047,.022,8)
		drum(CREAM,p+Vector3.UP*.263,.021,.054,.006,8)


func menu() -> void:
	box(INK,Vector3(0,.035,0),Vector3(.819,.123,.546))
	for s in SIDES:
		box(TRIM,Vector3(.312*s,.74,0),Vector3(.046,1.364,.06))
	box(TOMATO,Vector3(0,.898,0),Vector3(.784,1.135,.069))
	for s in SIDES:
		var yaw: float = s*PI/2-PI/2
		box(CREAM,Vector3(0,.889,.037*s),Vector3(.706,1.047,.023))
		text(WINE,"DAGENS",Vector3(0,1.244,.055*s),.016,yaw)
		text(WINE,"KORV",Vector3(0,.693,.055*s),.019,yaw)
		text(WINE,"MED BRÖD",Vector3(0,.503,.055*s),.013,yaw)
		# Painted hot dog with a mustard zigzag.
		add("c88439",MeshKit.xcyl(.098,.484,Vector3(0,.958,.053*s),8))
		add(TOMATO,MeshKit.xcyl(.052,.6,Vector3(0,.984,.124*s),8))
		for i in 6:
			bar(MUSTARD,Vector3((i-3)*.075,.967+.04*(i%2),.178*s),
				Vector3((i-2)*.075,1.007-.04*(i%2),.178*s),.016)


func counter() -> void:
	drum(TRIM,Vector3.UP*.043,.324,.132,.23)
	drum(STEEL,Vector3.UP*.57,.069,.978)
	ring(TRIM,Vector3.UP*.25,.303,.028)
	for i in 3:
		var d := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3)
		bar(TRIM,Vector3.UP*.25,Vector3.UP*.25+d*.303,.032)
	drum(TRIM,Vector3.UP*1.059,.478,.071,.478,16)
	drum(STEEL,Vector3.UP*1.103,.465,.023,.465,16)
	condiments(Vector3(-.261,1.115,-.112))
	box(TOMATO,Vector3(.102,1.132,.019),Vector3(.394,.029,.273))
	box(CREAM,Vector3(.102,1.152,.019),Vector3(.367,.011,.251))
	for z in [-.025,.062]: add("d69549",MeshKit.xcyl(.041,.276,Vector3(.105,1.19,z),8))
	add("af4730",MeshKit.xcyl(.032,.316,Vector3(.105,1.216,.018),8))


func terrace() -> void:
	# Two slatted chairs and a cafe table. A dozen alternating fabric panels.
	for s in SIDES:
		for z in [-.191,.191]:
			bar(TEAL,Vector3(.611*s,-.035,z),Vector3(.975*s,.497,z),.034)
			bar(TEAL,Vector3(.975*s,-.035,z),Vector3(.604*s,.497,z),.034)
			bar(TEAL,Vector3(.952*s,.459,z),Vector3(1.056*s,.941,z),.038)
		for i in 4:
			box(PLANK,Vector3((.61+.106*i)*s,.503,0),Vector3(.098,.042,.482))
		for i in 2:
			box(WOOD,Vector3((.992+i*.021)*s,.756+.104*i,0),Vector3(.042,.083,.466),Vector3(0,0,-.213*s))
	drum(TEAL,Vector3.UP*.043,.267,.119,.201)
	drum(TEAL,Vector3.UP*.402,.057,.679)
	drum(WOOD,Vector3.UP*.762,.476,.066,.476,16)
	drum(PLANK,Vector3.UP*.802,.462,.024,.462,16)
	for s in SIDES:
		var p := Vector3(.268*s,.834,.094*s)
		drum(CREAM,p,.093,.027)
		drum(CREAM,p+Vector3.UP*.066,.048,.118,.069)
		drum("593729",p+Vector3.UP*.127,.06,.008)
		box(CREAM,p+Vector3(0,.072,.062),Vector3(.027,.055,.064))
	drum(WOOD,Vector3.UP*1.699,.031,1.789)
	var apex := Vector3.UP*2.59
	for i in 12:
		var a := Vector3(1.201,2.165,0).rotated(Vector3.UP,TAU*i/12)
		var b := a.rotated(Vector3.UP,TAU/12)
		var hem := Vector3.DOWN*.144
		add(TEAL if i%2 else CREAM,[apex,a,b,a,a+hem,b,b,a+hem,b+hem])
		bar(WOOD,Vector3.UP*2.294,a.lerp(apex,.318),.02)
	drum(TEAL,apex,.071,.102,.046)


func ice_cream() -> void:
	drum(TRIM,Vector3.UP*.046,.279,.133,.216)
	drum(STEEL,Vector3.UP*.497,.036,.924)
	box("287db4",Vector3(0,.433,0),Vector3(.656,.231,.072))
	for s in SIDES:
		text(CREAM,"GLASS",Vector3(0,.433,s*.043),.018,0 if s>0 else PI)
	drum("d18a3d",Vector3.UP*.873,.044,.62,.235,9)
	drum("edbc71",Vector3.UP*1.138,.244,.117,.249,9)
	for i in 4:
		var at := Vector3(.028*cos(i*PI),1.239+.117*i,0)
		drum("ffefd3",at,.274-.049*i,.139,.212-.047*i,10)
	drum("ffefd3",Vector3(.009,1.71,0),.104,.151,.012,9)


func bunch(at: Vector3, col: String, height: float) -> void:
	for i in 5:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5)
		var top := at+ray*.113+Vector3.UP*(height+.038*sin(i*3.7))
		bar(GREEN,at,top,.019)
		oval("679351",at.lerp(top,.61)+ray*.047,Vector3(.085,.091,.077),0,true)
		oval(col,top,Vector3(.088,.103,.086),.4*i,true)
	oval(col,at+Vector3.UP*(height+.067),Vector3(.09,.113,.09),0,true)


func planter() -> void:
	for s in SIDES:
		box(TRIM,Vector3(.771*s,.052,0),Vector3(.181,.166,.427))
		box(TEAL,Vector3(.967*s,.337,0),Vector3(.079,.482,.449))
		for y in [.178,.335,.492]:
			box(TEAL,Vector3(0,y,.19*s),Vector3(1.944,.146,.047))
	box("523828",Vector3(0,.497,0),Vector3(1.903,.056,.373))
	for i in 5:
		bunch(Vector3((i-2)*.366,.478,0),CREAM if i%2 else WINE,.294)


func berries() -> void:
	for s in SIDES:
		for z in [-.756,.756]:
			box(STEEL,Vector3(1.391*s,1.083,z),Vector3(.048,2.25,.049))
		bar(STEEL,Vector3(1.391*s,2.114,-1),Vector3(1.391*s,2.643,0),.049)
		bar(STEEL,Vector3(1.391*s,2.114,1),Vector3(1.391*s,2.643,0),.049)
		bar(WOOD,Vector3(1.249*s,-.035,.782),Vector3(1.249*s,.878,.077),.084)
		bar(WOOD,Vector3(1.249*s,-.035,.077),Vector3(1.249*s,.878,.782),.084)
	# Striped canvas continues down the valance on both sides.
	for i in 11:
		var x := .292*(i-5)
		var col := TOMATO if i%2==0 else CREAM
		for s in SIDES:
			box(col,Vector3(x,2.388,.539*s),Vector3(.292,.043,1.223),Vector3(.484*s,0,0))
			box(col,Vector3(x,2.014,1.071*s),Vector3(.292,.196,.036))
	box(PLANK,Vector3(0,.898,.442),Vector3(2.952,.102,.858))
	box(GREEN,Vector3(0,.653,.863),Vector3(2.694,.395,.065))
	text(CREAM,"JORDGUBBAR",Vector3(0,.657,.904),.036)
	# Paper punnets with a few bright berries above each rim.
	for i in 9:
		for j in 2:
			var p := Vector3((i-4)*.303,.948,.257+j*.367)
			add("d9c494",Transform3D(Basis(),p)*MeshKit.prism([.102,-.115,.115,0],[.134,-.149,.149,.143]))
			box(WINE,p+Vector3.UP*.144,Vector3(.239,.026,.267))
			for s in SIDES:
				for t in SIDES:
					oval(TOMATO,p+Vector3(.057*s,.171,.061*t),Vector3(.074,.064,.082),i,true)


func florist() -> void:
	for s in SIDES:
		box(WOOD,Vector3(.561*s,.034,0),Vector3(.084,.137,.984))
		bar(GREEN,Vector3(.561*s,.038,.44),Vector3(.561*s,.821,-.457),.059)
		box(GREEN,Vector3(.561*s,.392,-.432),Vector3(.062,.824,.061))
	for j in 2:
		var at := Vector3(0,.294+j*.416,.226-.478*j)
		box(PLANK,at,Vector3(1.342,.073,.464))
		for i in 3:
			var p := at+Vector3(.441*(i-1),.039,0)
			drum(STEEL,p+Vector3.UP*.159,.118,.313,.163,9)
			drum(TRIM,p+Vector3.UP*.315,.172,.028,.171,9)
			bunch(p+Vector3.UP*.291,[MUSTARD,"d2788d",TOMATO,CREAM,"a47bb7","ea793a"][i+3*j],.351)


func returns() -> void:
	box(INK,Vector3(0,.071,-.059),Vector3(1.934,.205,1.274))
	box(BLUE,Vector3(0,1.154,-.062),Vector3(1.956,2.062,1.294))
	box(STEEL,Vector3(0,1.098,.593),Vector3(1.764,1.719,.059))
	box(INK,Vector3(0,.68,.627),Vector3(1.751,.029,.031))
	box(BLUE,Vector3(0,2.232,.026),Vector3(2.103,.438,1.399))
	text(CREAM,"PANT",Vector3(0,2.241,.731),.044)
	box(TRIM,Vector3(0,2.473,0),Vector3(2.14,.067,1.473))
	# Recessed can and bottle openings, separate display and receipt slot.
	for s in SIDES:
		var p := Vector3(-.237+.358*s,1.353,.642)
		var face := Basis(Vector3.RIGHT,PI/2)
		add(TRIM,Transform3D(face,p)*MeshKit.cylinder(.217,.219,.048,16))
		add("7bb954",Transform3D(face,p+Vector3.BACK*.029)*MeshKit.cylinder(.183,.183,.026,16))
		add(INK,Transform3D(face,p+Vector3.BACK*.054)*MeshKit.cylinder(.146,.146,.037,16))
		text(BLUE,"BURK" if s<0 else "PET",p+Vector3(0,.37,0),.019)
	box(INK,Vector3(.582,1.492,.661),Vector3(.422,.391,.078))
	box("96d5cf",Vector3(.582,1.493,.71),Vector3(.351,.297,.032))
	text(GREEN,"KLAR",Vector3(.582,1.493,.732),.011)
	box(INK,Vector3(.581,1.142,.654),Vector3(.349,.081,.065))
	box(CREAM,Vector3(.584,1.074,.695),Vector3(.177,.142,.017),Vector3(-.24,0,0))
	for x in [-.802,.802]:
		box(TRIM,Vector3(x,.438,.642),Vector3(.036,.16,.052))


func carts() -> void:
	# Nest three tapered baskets, leaving the raised rear flaps open.
	for s in SIDES:
		for z in [-.912,.869]:
			box(TRIM,Vector3(.547*s,.402,z),Vector3(.064,.882,.064))
		box(BLUE,Vector3(.547*s,.83,-.024),Vector3(.079,.082,1.914))
		box(STEEL,Vector3(.547*s,.195,-.024),Vector3(.056,.051,1.879))
	for i in 3:
		var z := -.34+.37*i
		var handle := Vector3(0,1.022,z+.519)
		add(TOMATO,MeshKit.xcyl(.034,.641,handle,8))
		for s in SIDES:
			var back := Vector3(s*.298,.948,z+.393)
			var nose := Vector3(s*.216,.819,z-.519)
			bar(STEEL,back,handle+Vector3(s*.291,0,0),.031)
			bar(TRIM,Vector3(s*.224,.129,z+.292),back,.034)
			var low_back := Vector3(back.x,.513,back.z)
			var low_nose := Vector3(nose.x,.513,nose.z)
			for j in 4:
				bar(STEEL,back.lerp(low_back,j/3.0),
					nose.lerp(low_nose,j/3.0),.018)
			for j in 7:
				var p := nose.lerp(back,j/6.0)
				bar(STEEL,p,Vector3(p.x,.507,p.z),.018)
			bar(STEEL,Vector3(.216*s,.134,z-.483),Vector3(.224*s,.134,z+.292),.034)
			bar(STEEL,Vector3(.216*s,.134,z-.416),Vector3(.216*s,.511,z-.321),.029)
			for dz in [-.467,.291]:
				add(TYRE,MeshKit.xcyl(.082,.054,Vector3(.221*s,.076,z+dz),8))
		for j in 4:
			box(STEEL,Vector3(0,.516+j*.101,z-.518),Vector3(.443,.021,.021))
		box(STEEL,Vector3(0,.513,z-.048),Vector3(.462,.021,.924))
		box(TOMATO,Vector3(0,.803,z+.347),Vector3(.427,.188,.024))
