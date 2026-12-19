extends "res://world/town/shape.gd"

# Cross sections along the spine (z, belly, back, half breadth) or up a
# limb (y, rear, front, half breadth). The two sides can carry different
# markings. On each side the pattern runs from belly to back.
const WHITE := "ece5cf"
const BLACK := "262329"
const HOOF := "393434"
const ROE := "96633f"
const FAWN := "bc8451"
const BAY := "82442c"
const MANE := "302322"
const GINGER := "c57d42"
const TABBY := "814121"
const AGOUTI := "886347"
const IRIS := "b47937"
const PINK := "cb8a7b"

# A second coat per species shares geometry and rig proportions with the first.
const COATS := {
	"katt": {GINGER:"897e72",TABBY:"433c39"},
	"ko": {"302d30":"874a34",BLACK:"723c2b"},
	"hast": {BAY:"a66a44","693426":"835135","995637":"b67952",MANE:"5e3827"},
	"radjur": {ROE:"885e44",FAWN:"aa7d59"},
	"hare": {AGOUTI:"756150","a9845b":"a38c6b"}
}
var coat_palette := {}


func add(col: String, vertices: PackedVector3Array) -> void:
	super.add(coat_palette.get(col,col),vertices)


func loft(rows: Array, palette: Array, pattern := [], vertical := false, x := 0.0) -> void:
	var last := PackedVector3Array()
	for i in rows.size():
		var row: Array = rows[i]
		var ring := PackedVector3Array()
		for j in 16:
			var a := j*TAU/16
			var u: float = x+sin(a)*row[3]
			var v := lerpf(row[1],row[2],.5-.5*cos(a))
			ring.append(Vector3(u,row[0],v) if vertical else Vector3(u,v,row[0]))
		if i:
			var line: String = pattern[i-1] if i<=pattern.size() else "00000000"
			for j in 16:
				var k := (j+1)%16
				var col: String = palette[int(line[15-j if j>=8 and line.length()==8 else j])]
				add(col,[last[j],ring[j],ring[k],last[j],ring[k],last[k]])
		last = ring
		if i==0 or i==rows.size()-1:
			var cap: String = palette[0]
			if i and pattern.size()==i: cap = palette[int(pattern[-1][4])]
			for j in range(1,15): add(cap,[ring[0],ring[j],ring[j+1]])


# Tapered ridges for antlers, whiskers, mane, and the tail. Each row gives
# a point and radius. Parallel-transport the cross section through bends.
func sweep(rows: Array, palette: Array, pattern := "") -> void:
	var prev := PackedVector3Array()
	var across := Vector3.RIGHT
	var points := PackedVector3Array()
	for p in rows: points.append(Vector3(p[0],p[1],p[2]))
	for i in rows.size():
		var axis := (points[mini(i+1,rows.size()-1)]-points[maxi(i-1,0)]).normalized()
		if absf(axis.dot(across))>.98: across = Vector3.UP
		var up := axis.cross(across).normalized()
		across = up.cross(axis)
		var ring := PackedVector3Array()
		for j in 8: ring.append(points[i]+(across*cos(j*PI/4)+up*sin(j*PI/4))*rows[i][3])
		if i:
			for j in 8:
				var k := (j+1)%8
				add(palette[int(pattern[i-1]) if pattern.length()>=i else 0],[prev[j],ring[j],ring[k],prev[j],ring[k],prev[k]])
		prev = ring


func eyes(x: float, y: float, z: float, r: float, iris: String, forward := .5) -> void:
	for s in SIDES:
		var p := Vector3(x*s,y,z)
		var outward := Vector3(s,0,forward).normalized()
		oval(BLACK,p,Vector3(r,r*.85,r))
		oval(iris,p+outward*r*.351,Vector3.ONE*r*.753)
		oval("16141a",p+outward*r*.791,Vector3(r*.427,r*.636,r*.457))
		oval("fff9dc",p+outward*r*1.173+Vector3.UP*r*.34,Vector3.ONE*r*.166,0,true)


# Each ear has a rolled rim, a recessed inner surface and a sharp tip.
func ears(x: float, y: float, z: float, spread: float, height: float, width: float, coat: String, lining: String, tip: String, back := .04) -> void:
	for s in SIDES:
		var p := Vector3(x*s,y,z)
		var axis := Vector3(s*spread,height,-back)
		var side := Vector3(height*s,-spread,0).normalized()*width
		var inner := p+axis*.439+Vector3.BACK*width*.286
		var rim := [p-side*.46,p+axis*.36-side,p+axis*.74-side*.654,p+axis,
			p+axis*.76+side*.597,p+axis*.366+side,p+side*.46]
		for i in rim.size():
			var a: Vector3 = rim[i]
			var b: Vector3 = rim[(i+1)%rim.size()]
			var u := a.lerp(inner,.256)+Vector3.BACK*width*.46
			var v := b.lerp(inner,.256)+Vector3.BACK*width*.46
			var c := tip if i==2 or i==3 else coat
			add(c,[a,b,u,u,v,b,a,b,inner-Vector3.BACK*width*.85])
			add(lining,[inner,u,v])


func mammal(kind: String, alternate := false) -> void:
	if alternate: coat_palette = COATS[kind]
	match kind:
		"radjur": roe()
		"ko": cattle()
		"hast": horse()
		"katt": cat()
		"hare": hare()


func roe() -> void:
	loft([[-.491,.466,.624,.038],[-.447,.421,.693,.104],[-.352,.381,.743,.161],
		[-.219,.432,.741,.151],[-.06,.406,.724,.148],[.139,.362,.733,.168],
		[.265,.347,.758,.154],[.364,.406,.735,.116],[.418,.511,.691,.046]],
		[ROE,FAWN,"77503a","e1cb9f",WHITE],["44444442","34441102","31111002","31111002","33111002","33111002","31111000","11110000"])
	ungulate_legs("radjur",.63,.244,-.31,.092,.032,ROE)
	part("head",Vector3(0,.567,.24))
	loft([[.421,.243,.355,.072],[.556,.154,.451,.129],[.704,.208,.51,.109],
		[.837,.321,.555,.088],[.96,.417,.601,.073],[1.032,.47,.588,.059]],
		[ROE,FAWN,"dbc19b",WHITE],["00001111","00001111","00011112","00011122","00011233"],true)
	part("skull",Vector3(0,1,.512))
	loft([[.429,.966,1.038,.041],[.492,.941,1.091,.082],[.566,.913,1.101,.092],
		[.627,.912,1.071,.075],[.687,.899,1.016,.057],[.741,.888,.987,.049],[.762,.906,.966,.035]],
		[ROE,"695043","b48960",WHITE,BLACK],["00000001","20000001","32000221","33222111","33442111","33444444"])
	eyes(.077,1.016,.602,.017,"643e24")
	ears(.052,1.05,.512,.127,.133,.043,"72503a","e5cdaa","3d302a",.048)
	for s in SIDES:
		if coat_palette.is_empty(): antler(s)
		sweep([[.045*s,.921,.744,.002],[.057*s,.926,.705,.003],[.066*s,.941,.664,.001]],[BLACK])


func antler(s: int) -> void:
	sweep([[.046*s,1.064,.547,.022],[.061*s,1.144,.535,.016],[.089*s,1.205,.494,.014],
		[.093*s,1.264,.495,.009],[.092*s,1.316,.526,.001]],["644532","987553","d6bd8b"],"0012")
	sweep([[.074*s,1.163,.526,.012],[.077*s,1.219,.593,.001]],["b79769"])
	sweep([[.089*s,1.208,.493,.012],[.108*s,1.252,.441,.001]],["b79769"])


func horse() -> void:
	loft([[-1.066,1.053,1.347,.071],[-.984,.863,1.469,.241],[-.807,.786,1.527,.32],
		[-.566,.834,1.498,.331],[-.327,.79,1.45,.319],[.012,.714,1.448,.362],[.26,.717,1.497,.367],
		[.507,.761,1.578,.335],[.716,.843,1.531,.258],[.846,.981,1.39,.157],[.893,1.114,1.272,.077]],
		[BAY,"693426","995637","ad7452"],["11000000","11000000","11000000","32200001","32220001","32220001","22200000","11000000","11000000","11000000"])
	ungulate_legs("hast",1.219,.552,-.726,.191,.069,BAY)
	part("tail",Vector3(0,1.342,-.969))
	sweep([[0,1.377,-.91,.068],[0,1.263,-1.092,.077],[.012,.969,-1.17,.102],[.038,.627,-1.205,.105],[.045,.305,-1.278,.068],[.029,.208,-1.296,.004]],[MANE,"49322b"],"00011")
	part("head",Vector3(0,1.235,.58))
	loft([[.917,.421,.736,.153],[1.136,.281,.903,.256],[1.319,.193,.974,.255],
		[1.517,.329,1.074,.211],[1.723,.579,1.129,.161],[1.911,.828,1.191,.127],[2.013,1.01,1.202,.075]],
		[BAY,"a05d3e","622f20"],["00000022","00000022","00001112","00111112","00111112","00111112"],true)
	for i in 12:
		var t := i/11.0
		var z := .346+.742*t
		var y := 1.591+.489*t-.054*t*t
		sweep([[0,y,z,.056],[-.068,y-.03,z+.028,.056],[-.125,y-.134,z+.085,.042],[-.148,y-.232-.051*sin(i*2),z+.11,.001]],[MANE,"483129"],"001")
	part("skull",Vector3(0,1.97,1.108))
	loft([[1.289,1.386,1.541,.078],[1.364,1.311,1.58,.114],[1.436,1.288,1.572,.116],
		[1.535,1.213,1.529,.103],[1.686,1.015,1.437,.121],[1.828,.919,1.364,.152],
		[1.963,.941,1.292,.144],[2.036,1.031,1.195,.078]],
		[BAY,"5d3930","372c2e",WHITE],["22222222","22222111","11111111","10000003","00000003","00000003","00000000"],true)
	ears(.086,1.975,1.065,.044,.175,.047,BAY,"b67a5f",MANE,-.039)
	eyes(.137,1.854,1.229,.027,"68402b")
	for s in SIDES:
		oval("19181a",Vector3(.088*s,1.41,1.538),Vector3(.022,.031,.034),.38)
		sweep([[.104*s,1.355,1.47,.004],[.109*s,1.342,1.407,.006],[.092*s,1.362,1.341,.002]],[BLACK])


func cattle() -> void:
	loft([[-1.139,.882,1.193,.113],[-1.04,.688,1.339,.327],[-.87,.646,1.388,.406],
		[-.642,.695,1.364,.388],[-.425,.58,1.348,.413],[-.172,.515,1.33,.478],
		[.053,.517,1.326,.46],[.247,.576,1.314,.438],[.491,.637,1.329,.393],[.711,.653,1.313,.339],
		[.887,.724,1.221,.275],[.976,.86,1.136,.149]],
		["302d30",WHITE],["11000000","10000000","1100000000011111","1111000000111111","1111111111100111",
		"1110011111000011","1100001110000001","1110000000000111","11000000","11000000","11100000"])
	loft([[.387,-.794,-.512,.123],[.436,-.937,-.384,.227],[.596,-.969,-.329,.259],[.796,-.887,-.479,.16]],["d59f83"],[],true)
	for s in SIDES:
		for z in [-.58,-.715]: sweep([[.071*s,.433,z,.024],[.072*s,.317,z,.014]],[PINK])
	ungulate_legs("ko",1.077,.609,-.806,.229,.079,"302d30")
	part("tail",Vector3(0,1.316,-1.03))
	sweep([[0,1.321,-.988,.04],[0,1.164,-1.151,.03],[0,.618,-1.196,.024],[0,.418,-1.216,.061],[0,.258,-1.271,.002]],[WHITE,BLACK],"0011")
	part("head",Vector3(0,1.04,.62))
	loft([[.513,.91,1.19,.152],[.716,.797,1.303,.249],[.937,.789,1.343,.256],[1.14,.773,1.369,.216],
		[1.268,.833,1.361,.201],[1.409,1.024,1.282,.146]],[BLACK,WHITE],["11000000","11000000","11000000","11100000","11110000"])
	part("skull",Vector3(0,1.56,1.17))
	loft([[1.003,1.311,1.529,.116],[1.077,1.24,1.643,.166],[1.194,1.176,1.608,.144],
		[1.326,1.061,1.539,.169],[1.48,1.034,1.422,.194],[1.603,1.111,1.338,.171],[1.642,1.173,1.276,.098]],
		[BLACK,WHITE,PINK],["22222222","22222222","11000011","11000011","11000111","11111111"],true)
	eyes(.17,1.423,1.361,.032,"754527")
	ears(.135,1.483,1.156,.267,.066,.094,BLACK,"b16e60",BLACK)
	for s in SIDES:
		oval(HOOF,Vector3(s*.088,1.116,1.592),Vector3(.031,.024,.026))
		box(GOLD,Vector3(s*.334,1.483,1.182),Vector3(.064,.091,.012),Vector3(0,0,.131*s))


# Sections narrow below the knee, widen again at the fetlock and flare
# into the hoof. The lower leg is parented to the upper leg for flight.
func ungulate_legs(kind: String, y: float, front_z: float, rear_z: float, x: float, r: float, coat: String) -> void:
	for i in 4:
		var front := i<2
		var side := 1 if i%2 else -1
		var u := side*x
		var z := (front_z if front else rear_z)+side*r*.647
		var knee := z+r*(-.256 if front else -.93)
		var thigh := z+r*(-.289 if front else .696)
		var knee_y := y*(.467 if front else .492)
		var sock := WHITE if kind=="ko" or (kind=="hast" and i in [0,3]) else ("604133" if kind=="radjur" else MANE)
		var thick := 1.92 if front else 2.71
		part("leg"+str(i),Vector3(u,y,z))
		loft([[knee_y-.051*y,knee-.63*r,knee+.594*r,r*.651],[knee_y+.034*y,knee-.86*r,knee+.861*r,r*.794],
			[y*.676,thigh-r*thick*.725,thigh+r*thick*.825,r*1.458],[y*.86,z-r*thick*1.3,z+r*thick*1.383,r*1.907],
			[y*.995,z-r*thick*1.21,z+r*thick*1.249,r*1.47],[y*1.063,z-r*1.32,z+r*1.02,r*.64]],
			[coat,sock],["11111111","00111111","00001111","00000000","00000000"] if kind=="ko" else [],true,u)
		part("shin"+str(i),Vector3(u,knee_y,knee))
		var ankle := knee+r*(.086 if front else .449)
		loft([[0,ankle-r*.55,ankle+r*1.804,r*.996],[y*.063,ankle-r*.446,ankle+r*1.414,r*.856],
			[y*.116,ankle-r*.823,ankle+r*.662,r*.742],[y*.168,ankle-r*.605,ankle+r*.527,r*.557],
			[knee_y-.06*y,knee-.562*r,knee+.584*r,r*.544],[knee_y+.016*y,knee-r*.614,knee+r*.594,r*.659]],
			[coat,sock,HOOF],["22222222","11111111","11111111","11111111" if kind=="ko" else "00000000","11111111" if kind=="ko" else "00000000"],true,u)


func cat() -> void:
	# A sitting tabby. The bib narrows between the front paws.
	loft([[.009,-.168,.017,.07],[.055,-.186,.042,.093],[.114,-.179,.092,.096],
		[.164,-.138,.108,.089],[.218,-.079,.136,.075],[.273,-.033,.143,.073],[.333,.027,.141,.064]],
		[GINGER,TABBY,WHITE],["00000000","11000000","00000022","11000022","00110022","10000022"],true)
	for s in SIDES:
		loft([[.001,-.137,.079,.031],[.025,-.155,.083,.045],[.051,-.169,.019,.044],
			[.094,-.156,.027,.046],[.139,-.132,.014,.041],[.173,-.091,-.021,.025]],
			[GINGER,TABBY,WHITE],["22222222","00110000","00000000","01110000","00000000"],true,.068*s)
		loft([[.001,.076,.166,.027],[.019,.067,.173,.032],[.038,.063,.133,.026],
			[.09,.046,.109,.024],[.149,.028,.106,.026],[.231,.012,.123,.039],[.268,.038,.102,.026]],
			[GINGER,TABBY,WHITE],["22222222","22222222","00000000","00111111","00000000","00000000"],true,s*.043)
	part("tail",Vector3(0,.041,-.131))
	sweep([[0,.05,-.13,.027],[-.046,.042,-.193,.023],[-.111,.036,-.184,.026],[-.139,.031,-.139,.024],
		[-.144,.028,-.096,.023],[-.151,.026,-.053,.022],[-.148,.026,-.014,.022],[-.139,.031,.023,.02],
		[-.126,.034,.054,.018],[-.106,.037,.082,.015],[-.101,.039,.093,.003]],[GINGER,TABBY,WHITE],"0101010122")
	part("head",Vector3(0,.301,.088))
	loft([[.013,.32,.382,.036],[.059,.293,.407,.072],[.108,.286,.406,.084],[.143,.291,.389,.08],
		[.173,.297,.368,.057],[.194,.305,.343,.031],[.204,.318,.338,.016]],
		[GINGER,TABBY,WHITE],["20000000","20000100","22010001","22200000","22222000","22222222"])
	ears(.051,.369,.084,.023,.085,.033,TABBY,"e8a095",TABBY,.015)
	eyes(.039,.352,.171,.0142,"a0ac4a",1.58)
	add("a05751",[Vector3(-.011,.338,.205),Vector3(.011,.338,.205),Vector3(0,.328,.209)])
	for s in SIDES:
		sweep([[.023*s,.397,.136,.005],[.016*s,.384,.156,.004],[.022*s,.37,.172,.0005]],[TABBY])
		for i in 3:
			sweep([[.019*s,.327-i*.004,.195,.00092],[.071*s,.332-i*.009,.207,.00074],[.106*s,.333-i*.015,.204,.0001]],[WHITE])


func hare() -> void:
	loft([[-.259,.089,.148,.029],[-.205,.044,.194,.074],[-.149,.039,.249,.109],
		[-.082,.054,.267,.104],[.017,.061,.238,.092],[.107,.058,.214,.078],[.161,.095,.193,.041]],
		[AGOUTI,"a9845b","684933",WHITE],["33333333","33111002","33110002","33111022","33111002","33111100"])
	for s in SIDES:
		var u: float = .078*s
		part("hip"+str(3 if s==1 else 2),Vector3(u,.148,-.105))
		loft([[.023,-.209,-.019,.036],[.071,-.22,.006,.062],[.14,-.207,-.028,.061],
			[.192,-.184,-.066,.046],[.218,-.149,-.107,.028]],
			[AGOUTI,"bc9365","735436"],["01111111","00001111","22000001","22000000"],true,u)
		part("leg"+str(1 if s==1 else 0),Vector3(.051*s,.144,.085))
		loft([[.001,.092,.223,.022],[.024,.071,.232,.023],[.042,.059,.147,.021],
			[.097,.03,.124,.026],[.163,.041,.134,.029]],[AGOUTI,WHITE,"b49268"],["11111111","22222222","22222222","00000000"],true,.049*s)
		part("leg"+str(3 if s==1 else 2),Vector3(u,.095,-.125))
		loft([[.001,-.221,.019,.024],[.026,-.229,.029,.03],[.045,-.218,-.056,.032],[.089,-.195,-.096,.033]],[AGOUTI,WHITE],["11111111","00000000"],true,u)
	part("head",Vector3(0,.167,.089))
	loft([[.123,.067,.14,.044],[.197,-.017,.188,.076],[.263,.043,.202,.064],[.323,.083,.199,.051]],
		[AGOUTI,"ac845c",WHITE],["00000122","00000112","00000122"],true)
	loft([[.069,.26,.339,.044],[.129,.237,.374,.071],[.176,.228,.366,.074],[.223,.235,.331,.06],
		[.26,.243,.305,.041],[.279,.254,.284,.019]],
		[AGOUTI,WHITE,"c7a375","594432"],["00000000","20000000","11200220","11122200","11122333"])
	eyes(.064,.31,.198,.016,"b48a3b")
	ears(.037,.331,.132,.047,.212,.032,"6b4d38","c48b75",BLACK,.131)


func insect(kind: String) -> void:
	var bee := kind=="humla"
	var dragon := kind=="trollslanda"
	if bee:
		sweep([[0,0,-.013,.0001],[0,0,-.01,.004],[0,0,-.006,.006],[0,0,-.002,.0066],[0,0,.002,.006],
			[0,.001,.005,.006],[0,.001,.008,.004],[0,.001,.011,.003],[0,0,.012,.0001]],[INK,GOLD,CREAM],"22010100")
	else:
		sweep([[0,0,-.012,.0001],[0,0,-.005,.002],[0,0,.002,.003],[0,0,.007,.002],[0,0,.009,.0001]],[INK])
	if dragon:
		for i in 7: bar("33bbcd" if i%2 else SKY,Vector3.FORWARD*.006*i,Vector3.FORWARD*.006*(i+1),.0035)
	for s in SIDES:
		if dragon: oval("319692",Vector3(.002*s,0,.007),Vector3.ONE*.0025,0,true)
		else: bar(INK,Vector3(0,0,.008),Vector3(s*.004,.004,.016),.00046)
		part("wing"+str(s))
		if bee or dragon:
			for i in (2 if dragon else 1):
				var r := .042 if dragon else .017
				var z := -.008*i
				var root := Vector3(0,.002,z)
				var tip := Vector3(r*s,.002,z-.002)
				var a := Vector3(.69*r*s,.003,z+.0032)
				var b := Vector3(.74*r*s,.003,z-.006)
				add("b1d6dc",[root,a,b,b,a,tip])
				bar(SKY,root,a,.00046)
				bar(TRIM,a,tip,.00051)
		else:
			var root := Vector3(0,0,0)
			var rim := [Vector2(4,8),Vector2(24,22),Vector2(31,21),Vector2(32,14),
				Vector2(29,3),Vector2(24,-1),Vector2(25,-9),Vector2(18,-16),Vector2(9,-17),Vector2(3,-11)]
			for i in rim.size()-1:
				var a := Vector3(s*rim[i].x,0,rim[i].y)*.001
				var b := Vector3(s*rim[i+1].x,0,rim[i+1].y)*.001
				add(INK,[a,b,b*.78,a,b*.78,a*.78])
				add("d96a27" if i!=2 else BLACK,[root,a*.78,b*.78])
				oval("80a9ce",(a+b)*.449,Vector3(.0013,.00022,.0012),0,true)
			for i in 3: oval(INK,Vector3(s*(.012+.004*i),0,.003+.004*i),Vector3(.002,.00029,.002),0,true)


func fish() -> void:
	# European perch, pale belly, dark bars and orange pelvic fins.
	for r in [.422,.705]: ring("acd6d7",Vector3.UP*.012,r,.013)
	part("fish")
	loft([[-.193,-.014,.016,.009],[-.144,-.024,.026,.015],[-.115,-.04,.053,.024],
		[-.081,-.052,.065,.028],[-.061,-.058,.073,.03],[-.025,-.067,.079,.034],
		[-.004,-.068,.076,.035],[.034,-.066,.071,.032],[.052,-.059,.061,.031],
		[.093,-.055,.052,.025],[.156,-.023,.009,.008]],
		["577459","323f35","cfce9b"],["22000011","22001111","22000001","22001111","22000001","22001111","22000001","22011111","22000001","22000000"])
	var tip := Vector3(0,0,-.188)
	for s in SIDES:
		add("b95928",[tip,Vector3(0,s*.062,-.251),Vector3(0,0,-.228)])
		add("d97634",[Vector3(s*.033,-.027,.073),Vector3(s*.034,-.036,-.007),Vector3(s*.058,-.064,-.037)])
	add("535a44",[Vector3(0,.069,.061),Vector3(0,.129,-.056),Vector3(0,.049,-.103)])
	eyes(.019,.011,.113,.011,GOLD)
