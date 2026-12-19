extends "res://world/town/shape.gd"

# Cross sections along the spine (z, belly, back, half breadth) or up a
# limb (y, rear, front, half breadth). The two sides can carry different
# markings. On each side the pattern runs from belly to back.
const WHITE := "ece5cf"
const BLACK := "262329"
const GINGER := "c57d42"
const TABBY := "814121"
const AGOUTI := "886347"

# A second coat per species shares geometry and rig proportions with the first.
const COATS := {
	"katt": {GINGER:"897e72",TABBY:"433c39"},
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


# Tapered whiskers and tail. Each row gives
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
		"katt": cat()
		"hare": hare()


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
