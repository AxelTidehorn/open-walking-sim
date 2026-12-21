extends RefCounted

const Models := preload("models.gd")
const Places := preload("places.gd")
const SUMMER := ["humla","fjaril","trollslanda","fisk","klippare","eka"]
const WARM := ["torgstand","gardsbod","appellador","blomlada","blomtunna","snittblommor","kafebord","glasskylt","badhytt","kanotstall","livboj","badskylt","badflotte"]  # props of the warm months: they stand packed away in the cold seasons (hidden by tick)


var actors := []
var world: WorldView
var summer := Node3D.new()
var winter := Node3D.new()
var warm: Array[Node3D] = []  # the WARM props, which stay under the view's root (the walker's collision and the tests look them up there)
var amber: MeshInstance3D
var time := 0.0
var counts: Dictionary
var places: RefCounted  # Places, kept for its report of what fell through


func _init(view: WorldView) -> void:
	world = view
	var models := Models.new(view)
	view.root.add_child(winter)
	view.root.add_child(summer)
	places = Places.new()
	for s in places.plan(view):
		var parent := winter if s.kind=="sno" else (summer if s.kind in SUMMER else view.root)
		var a := models.spawn(view,s.kind,parent,s.at,s.yaw)
		if a.parts.has("amber"): amber = a.parts.amber
		if s.kind in WARM: warm.append(a.node)
		if a.has("rig") or a.parts.has("head") or s.kind in SUMMER:
			a.merge({phase=fposmod(s.at.x*1.72+s.at.z,TAU),path=s.path,travel=0.0,running=false,wait=0.0})
			actors.append(a)
	counts = models.instances


func tick(dt: float, eye: Vector3, season: int, cars: Array) -> void:
	winter.visible = Atmosphere.cold(season)
	summer.visible = not winter.visible
	for n in warm: n.visible = summer.visible
	if dt<=0: return
	time += dt
	# A warning flasher on the parked signal cart, independent of traffic.
	if amber: amber.visible = fmod(time, 1.0) < .5
	for a in actors:
		var node: Node3D = a.node
		var distance := eye.distance_to(node.position)
		if distance>a.reach+3:
			if a.kind=="radjur" and a.travel>0 and eye.distance_to(a.origin)>a.reach+3:
				node.position = a.origin
				a.travel = 0.0
				a.running = false
				a.rig.reset()
				node.rotation.x = 0
			continue
		var t: float = time+a.phase
		if a.kind in SUMMER:
			if summer.visible: summer_motion(a,t)
		else:
			mammal(a,dt,t,distance,cars)


func summer_motion(a: Dictionary, t: float) -> void:
	var node: Node3D = a.node
	var p: Dictionary = a.parts
	match a.kind:
		"eka":
			node.position.y = a.origin.y+.026*sin(t*1.804)
			node.rotation.z = .031*sin(t*1.78)
			node.rotation.x = .015*sin(t*1.39)
		"klippare":
			var u := .5-.5*cos(t*.291)
			follow(a,u)
			node.rotation.y = a.yaw+PI*smoothstep(-.171,.171,-sin(t*.291))
		"fisk":
			var u := fposmod(time+a.phase*2,12.0)
			p.fish.visible = u<.74
			p.fish.position = Vector3(0,.451*sin(PI*u/.74)-.183,u-.38)
			p.fish.rotation.x = (u-.37)*2.65
			p.body.visible = u>.48 and u<2.66
			p.body.scale = Vector3.ONE*maxf(.01,(u-.48)*.761)
		_:
			var speed := 2.67 if a.kind=="trollslanda" else 1.621
			var u := t*speed
			node.position = a.origin+Vector3(.781*cos(u),.189*sin(2.24*t),.423*sin(u*2))
			node.rotation.y = atan2(-.781*sin(u),.846*cos(u*2))
			node.rotation.z = .226*sin(u)
			var angle := .385+.824*sin(39*t) if a.kind=="fjaril" else .312*sin(142*t)
			p.wing1.rotation.z = angle
			p["wing-1"].rotation.z = -angle


func follow(a: Dictionary, u: float) -> void:
	var q := Vector2(a.origin.x,a.origin.z)+Vector2(a.path)*u
	a.node.position = Vector3(q.x,world.gen.height(q.x,q.y),q.y)


func traffic_clear(a: Dictionary, cars: Array) -> bool:
	var start := Vector2(a.origin.x,a.origin.z)
	var mid: Vector2 = start+a.path*.5
	for c in cars:
		if mid.distance_squared_to(c.pos)<1600: return false
	return true


func mammal(a: Dictionary, dt: float, t: float, distance: float, cars: Array) -> void:
	var p: Dictionary = a.parts
	if a.kind=="katt":
		p.head.rotation.y = .616*sin(.887*t)*smoothstep(-.64,.72,sin(.61*t))
		p.head.rotation.x = .121*sin(1.62*t)
		p.tail.rotation.y = .14*sin(1.862*t)
		return
	var hare: bool = a.kind=="hare"
	if hare or a.kind=="radjur":
		a.wait -= dt
		if hare and a.wait>0:
			a.node.rotation.y = lerp_angle(a.node.rotation.y,atan2(a.path.x,a.path.y),minf(1,dt*4))
		if not a.running and a.wait<=0 and distance<(17 if hare else 12):
			if (hare and traffic_clear(a,cars)) or (not hare and a.travel==0): a.running = true
		if a.running:
			bound(a,dt,hare)
			return
	var glance := .181*sin(t*1.08)+.109*sin(t*2.351)
	if hare:
		p.head.rotation.y = glance
		p.head.rotation.x = .061*sin(t*3.1)
		return
	var down := smoothstep(-.73,.27,sin(.61*time+a.phase)) if distance>(15 if a.kind=="radjur" else 4) else 0.0
	a.rig.graze(dt, t, down, glance)


func bound(a: Dictionary, dt: float, hare: bool) -> void:
	var p: Dictionary = a.parts
	var length: float = a.path.length()
	a.travel = minf(length,a.travel+dt*(5.2 if hare else 8.6))
	var u: float = a.travel/length
	var phase := fposmod(u*roundf(length/(1.523 if hare else 3.48)),1.0)*TAU
	var lift := .5-.5*cos(phase)
	follow(a,u)
	a.node.position.y += lift*(.167 if hare else .262)
	a.node.rotation.x = -.105*sin(phase)
	if hare:
		p.head.rotation = p.head.rotation.lerp(Vector3(.089*sin(phase),0,0),minf(1,dt*16))
		for i in 4:
			var swing := sin(phase+.33*(i%2))*sqrt(lift)
			p["leg"+str(i)].rotation.x = (.58 if i<2 else -.71)*swing
			if i>=2: p["hip"+str(i)].rotation.x = -.35*swing
	else:
		a.rig.bound(dt, phase, lift)
	if a.travel>=length:
		a.running = false
		if hare:
			a.origin = a.node.position
			a.path = -a.path
			a.travel = 0.0
			a.wait = 17.0+a.phase
