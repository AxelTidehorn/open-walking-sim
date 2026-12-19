extends RefCounted

const Models := preload("models.gd")
const Places := preload("places.gd")
const SUMMER := ["humla","fjaril","trollslanda","fisk","klippare","eka"]
const GRAZE := {"radjur":Vector2(1.548,1.132),"ko":Vector2(1.19,.598),"hast":Vector2(1.404,.46)}

var actors := []
var world: WorldView
var summer := Node3D.new()
var winter := Node3D.new()
var time := 0.0
var counts: Dictionary


func _init(view: WorldView) -> void:
	world = view
	var models := Models.new(view)
	view.root.add_child(winter)
	view.root.add_child(summer)
	for s in Places.new().plan(view):
		var parent := winter if s.kind=="sno" else (summer if s.kind in SUMMER else view.root)
		var a := models.spawn(view,s.kind,parent,s.at,s.yaw)
		if a.parts.has("head") or s.kind in SUMMER:
			a.merge({phase=fposmod(s.at.x*1.72+s.at.z,TAU),path=s.path,travel=0.0,running=false,wait=0.0})
			actors.append(a)
	counts = models.instances


func tick(dt: float, eye: Vector3, season: int, cars: Array) -> void:
	winter.visible = Atmosphere.cold(season)
	summer.visible = not winter.visible
	if dt<=0: return
	time += dt
	for a in actors:
		var node: Node3D = a.node
		var distance := eye.distance_to(node.position)
		if distance>a.reach+3:
			if a.kind=="radjur" and a.travel>0 and eye.distance_to(a.origin)>a.reach+3:
				node.position = a.origin
				a.travel = 0.0
				a.running = false
				for part in a.parts.values(): part.rotation = Vector3.ZERO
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
	var angles: Vector2 = GRAZE[a.kind]
	var down := smoothstep(-.73,.27,sin(.61*time+a.phase)) if distance>(15 if a.kind=="radjur" else 4) else 0.0
	p.head.rotation.x = lerp_angle(p.head.rotation.x,angles.x*down+.019*sin(5*t),minf(1,dt*4.3))
	p.head.rotation.y = glance*(1-.82*down)
	p.skull.rotation.x = (angles.y-angles.x)*p.head.rotation.x/angles.x+.021*sin(t*6.267)
	if p.has("tail"): p.tail.rotation.z = .385*sin(t*4.27)*pow(maxf(0,sin(t*.94)),3)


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
	# Lift out of a grazing pose as the animal takes its first stride.
	p.head.rotation = p.head.rotation.lerp(Vector3(.089*sin(phase),0,0),minf(1,dt*16))
	if not hare: p.skull.rotation.x = lerpf(p.skull.rotation.x,-.055*sin(phase),minf(1,dt*16))
	for i in 4:
		var front := i<2
		var swing := sin(phase+.33*(i%2))*sqrt(lift)
		if hare:
			p["leg"+str(i)].rotation.x = (.58 if front else -.71)*swing
			if not front: p["hip"+str(i)].rotation.x = -.35*swing
		else:
			# The legs fold under the chest, then extend before landing.
			var arc := swing*(.24 if swing>0 else 1.22)
			p["leg"+str(i)].rotation.x = arc if front else -arc
			p["shin"+str(i)].rotation.x = lift*(.431 if front else -.374)
	if a.travel>=length:
		a.running = false
		if hare:
			a.origin = a.node.position
			a.path = -a.path
			a.travel = 0.0
			a.wait = 17.0+a.phase
