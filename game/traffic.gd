# Cars driving the roads of a place, and of the road on from it (Areas.ROADS): each piece's streets are joined on as it comes in. A graph from the car roads (junctions are the shared vertices), a handful of cars near the camera that drive on the
# right, slow for corners, keep their distance, steer round parked cars, and are drawn from the same models and shaders as the parked ones. At dusk they
# light up: lamps on the car, a white cone of light ahead (WorldView.dyn_beams, world.gdshader HP and HD). Each car hums through a 3D audio player.
# Shortcuts: the first to a junction goes first (_wait), signs and right of way are not read, the cars spawn and vanish out of sight (70-230 m from you, on an open road 450-800).
# Regional buses (Experiment) run the place's bus lines (build_world.py bus_lines: OSM's routes, or the timetable by hand): from where a line leaves the
# map, through its stops in order, out at its other end, the cheapest way by road class; a line that ends in the place turns there and goes back out.
# With no lines, two are guessed through the first stop. They stop at each stop (WorldGenerator out.stops) for DWELL seconds, front door at the shelter.
# shortcut: a bus can vanish at the map edge if you stand there.
# Trucks (Experiment): now and then a loaded timber truck and drawbar trailer on the through roads, or the refuse truck on its round of the
# residential streets in the daytime. Where bins are out for collection (WorldGenerator.bins_out) it starts near them and stops at them;
# a place with none out today gets the old round, stopping now and then. The same models as the parked ones (world/town/vehicles.gd), with their own wheels.
extends Node3D

const Vehicles := preload("res://world/town/vehicles.gd")
const TRUCKS := {  # roads it keeps to (else any), top speed m/s, how wide it takes a corner (EVEN), hours it is out
	timmerbil = {roads = ["secondary", "tertiary", "storgata", "unclassified"], cap = 22.0, corner = 11, hours = Vector2(5.5, 21.0)},
	sopbil = {roads = ["residential", "living_street", "unclassified"], cap = 6.0, corner = 7, hours = Vector2(6.5, 15.5)},
}
const TRUCK_GAP := Vector2(120, 300)  # real seconds between trucks

const PARTS := [["S", 4], ["Q", 4], ["B", 23], ["Gl", 15], ["K", 4], ["C", 4], ["Pl", 4], ["T", 13], ["H", 17], ["W", 4], ["R", 4]]  # model part, material class (generator.gd; 17 = headlamps)
const WHEEL_PARTS := ["W", "R"]
const CONTACT := ["S", "Q"]  # the dark footprint on the road under a moving car (as a parked one has, generator._car_contact): outer step, inner step
const CONTACT_COL := {"S": "#2c2e34", "Q": "#1c1d21"}
const CONTACT_UP := {"S": .05, "Q": .06}  # over the tyres' feet, which stand on the road: lower and the asphalt hides it
const N := 8
const FAR := 230.0
const OPEN := Vector2(450, 750)  # on an open road one sees far: a car appears this far off, coming towards you, and is gone past OPEN_FAR
const OPEN_FAR := 800.0
const OPEN_N := 4
const OPEN_TRY := 4.0  # seconds between the chances for one to come
const OPEN_ADT := 2500.0  # a road with this many cars a day has one every OPEN_GAP seconds in the daytime
const OPEN_GAP := 28.0
const FAST := 16.0  # m/s: driving faster than this one is out of town, and nothing appears as near as it does there
const BUS_FAR := 3700.0  # right across a town: a bus is let go when you are in another place
const SPEED := {storgata = 12.0, tertiary = 12.0, secondary = 13.0, residential = 8.0, unclassified = 8.0, living_street = 4.5, service = 4.5, pump = 3.0}
const COUNTRY := {storgata = 25.0, tertiary = 25.0, secondary = 28.0, unclassified = 14.0}  # where 60 km/h or more is allowed: up to the limit, on a small road slower
const NOSE := 1.9  # from the middle of the car to the headlamps
const BUS_GAP := Vector2(150, 330)  # real seconds between buses
const DWELL := 25.0
const FUEL_FAR := 110.0  # a car at a pump comes and goes no nearer you than this
const PUMP := "pump"  # the class of a lane past the pumps
const ROUTE_COST := {secondary = 1.0, tertiary = 1.0, storgata = 1.0, unclassified = 1.5, residential = 2.0, living_street = 4.0, service = 6.0}

# The road mesh is raised 4 cm above the terrain (WorldGenerator._road).
const ROAD_HEIGHT := .04
const PIVOT := Vector3(0, .46, 0)
const TRAVEL := .05  # suspension travel in metres, within the baked arch clearance
const EVEN := 6  # metres to either side the lane is averaged over: how wide a car takes a corner
const LOOK := 60.0  # metres of streets picked ahead at least; more where it takes more to brake from the street's speed
const BRAKE := 1.8  # m/s2, how hard a car plans to brake
const SWAY := 2.0  # m/s2 sideways in a bend, which sets its speed there
const COUNTRY_EVEN := 15  # EVEN on a country road, whose bends are mapped as kinks 20-50 m apart: at EVEN each was a sharp corner
const COUNTRY_SWAY := 3.0

var muffle := 0.0  # dB off the engines (main.gd: deep snow)
var world: WorldView
var gen: WorldGenerator  # the starting place's
var nodes := {}  # Vector2i -> {p: Vector2, to: [{k: Vector2i, cls: String, w: float}]}
var keys: Array = []
var rural: Array = []  # those of them on a country road (_open)
var open_t := 0.0
var busy := 1.0  # more cars on the open roads (tests)
var was := Vector2.INF  # where the camera was last frame
var went := Vector2.ZERO  # and how fast it moves, m/s
var known := {}  # the pieces whose streets are in, by centre
var jobs := []  # pieces whose streets are being worked out: {t, sides, id: the task, streets}
var ends := []  # nodes where a road is cut at a piece's side and the next piece is not in yet
var joints := {}  # and those where it is: node -> true
var bins := PackedVector2Array()  # out for collection (WorldGenerator.bins_out)
var cars: Array = []
var groups := {}  # type -> {part -> MultiMesh}
var hubs := {}  # type -> rear pair then front pair, local +Z forward
var tail_z := {}  # car type -> z of its tail (CarModels tl): the tail-lamp lights sit 12 cm behind it, as on a parked car
var obst := {}  # 16 m cell -> obstacles (parked cars)
var rng := RandomNumberGenerator.new()
var sound: AudioStream
var spawn_t := 0.0
var spawned := 0
var near := 70.0  # spawn no closer than this (main.gd --trafficnear=m brings them into a screenshot)
var lines: Array = []  # bus lines: {path: node keys from the map edge to the map edge, stops: where it stops in order (null: any it passes, either way)}
var stops: Array = []  # [x, z, name] where a bus stops, on the road (WorldGenerator out.stops)
var bus_t := 20.0  # the first bus comes soon
var bus_far := 300.0  # a bus appears no nearer than this (main.gd --bus: 0, one just before the stop now)
var truck_t := 60.0
var fuel: Array = []  # a filling station's lanes: {at, yaw, t: seconds until it may change, car: who stands there or is on its way in, {} for nobody, way: its nodes from street to street, [] with no way in, legs: the streets between them}
var gates := {}  # node on the street -> the lane one gets to from it
var thirst := .5  # how many of those who pass a free pump turn in
var fuel_rng := RandomNumberGenerator.new()  # its own, so the traffic is as it was
var truck_near := 120.0  # a truck appears no nearer than this (main.gd --truck: 30)
var lamps := {}  # the lit cars' lamps, front and back, this frame: [the car's player, the lamp on the car] -> place in the world (light trails, photo_camera.gd)
var truck_kind := ""  # main.gd --truck=kind: only that one
var solid: Material
var glass := {}  # a truck's lamp glass: head and tail, lit at dusk like a car's (world.gdshader cls 17 and 13)


func _init(world_: WorldView) -> void:
	world = world_
	gen = world.gen
	rng.seed = 77
	sound = load("res://assets/audio/car.ogg")
	sound.loop = true
	var mats := {}
	for t in CarModels.TYPES:
		var model := CarModels.model(t, true)
		model.S = _footprint(2.55, 1.2)
		model.Q = _footprint(2.2, 1.0)
		hubs[t] = model.hubs
		tail_z[t] = model.tl
		groups[t] = {}
		for part in PARTS:
			if model[part[0]].is_empty(): continue  # a model without that part (no plates, say)
			if not mats.has(part[1]): mats[part[1]] = world.material(part[1], true, false)  # shared with the world: it feeds them lamps and windows each frame
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, model[part[0]], PackedColorArray(), PackedInt32Array(), {}, model.normals.get(part[0], PackedVector3Array()))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mats[part[1]]
			mi.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
			if part[1] == WorldGenerator.CARGLASS: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the sun shines through
			add_child(mi)
			groups[t][part[0]] = mm
	solid = world.material(WorldGenerator.SOLID, false, false)
	glass = {head = world.material(17, false, false), tail = world.material(13, false, false)}
	for t in world.tiles:
		known[t.o] = true
		_join(t, _streets(t.gen, t.o, _sides(t)))
	world.root.add_child(self)


func _sides(t: Dictionary) -> Array:  # [which way out, how far] of the piece's sides where a road goes on into the next piece (Areas.beside)
	return [] if world.fjall_place else Areas.beside(world.avail, t.k).map(func(s: Array) -> Array: return [s[0], t.half] + s.slice(1))


func add_tile(t: Dictionary) -> void:  # a piece of road that came in while driving: its streets are worked out on a thread (a town's take 60-100 ms) and joined on in tick
	if known.has(t.o): return  # it was here before: its streets stay when it is dropped, nobody is ever near them
	known[t.o] = true
	var job := {t = t, sides = _sides(t), id = -1, streets = {}}  # all there from the start: the thread writes to it too
	job.id = WorkerThreadPool.add_task(func() -> void: job.streets = _streets(job.t.gen, job.t.o, job.sides))
	jobs.append(job)


func _exit_tree() -> void:
	for job in jobs: WorkerThreadPool.wait_for_task_completion(job.id)
	jobs.clear()


static func _streets(g: WorldGenerator, o: Vector2, sides: Array) -> Dictionary:  # a piece's car roads as a graph, in the world's metres, cut at the sides given; cut: the nodes there
	var net := {}
	var cut := []
	var mouths := []  # where the ways in to filling stations leave the street: points of it
	for q in g.out.pumps: if q[2].size(): mouths.append(q[2][0])
	for w in g.drive_ways:
		var p := PackedVector2Array()
		for i in w[1].size():
			if i > 0:
				var on := mouths.filter(func(m: Vector2) -> bool: return WorldGenerator.seg_dist(m, w[1][i - 1], w[1][i]) < .02)
				on.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(w[1][i - 1]) < b.distance_to(w[1][i - 1]))
				p.append_array(PackedVector2Array(on))
			p.append(w[1][i])
		for s in sides: p = _cut(p, s)
		for i in p.size() - 1:
			if not p[i].is_finite() or not p[i + 1].is_finite(): continue
			var a := _key(p[i] + o)
			var b := _key(p[i + 1] + o)
			if a == b: continue
			for k in [a, b]:
				if not net.has(k): net[k] = {p = (p[i] if k == a else p[i + 1]) + o, to = []}
			var v := g._speed_at(w[3], (p[i] + p[i + 1]) / 2) / 3.6  # the limit in m/s, 0 unknown
			var one := WorldGenerator.one_way(w[3])
			var wide: float = 4.4 if WorldGenerator.motorway(w[3]) else .1 if one and w[2] < 6.0 else w[2]  # a quarter of it is how far to the right one drives: the slow lane, or the middle of a single one
			net[a].to.append({k = b, cls = w[0], w = wide, v = v, adt = g._adt(w[3])})
			for q in [p[i], p[i + 1]]: if sides.any(func(s: Array) -> bool: return absf(q.dot(s[0]) - s[1]) < .001) and not _key(q + o) in cut: cut.append(_key(q + o))
			net[b].to.append({k = a, cls = w[0], w = wide, v = v, adt = g._adt(w[3])})
			if one: net[b].to[-1].against = true  # nobody turns into it (_pick), but from there one still finds the way back along it
	var here: Array = g.out.get("stops", []).map(func(st: Array) -> Array: return [st[0] + o.x, st[1] + o.y] + st.slice(2))
	return {nodes = net, cut = cut, stops = here, lines = _lines(g, o, net, here)}


static func _cut(p: PackedVector2Array, s: Array) -> PackedVector2Array:  # the part of a way inside a side (_sides) where the next piece lies; INF where it is broken off
	var out := PackedVector2Array()
	var u := Vector2(absf(s[0].y), absf(s[0].x))
	var on := func(q: Vector2) -> bool: return q.dot(u) > s[2] and q.dot(u) < s[3]
	for i in p.size():
		if not p[i].is_finite(): out.append(p[i]); continue
		if i > 0 and p[i - 1].is_finite():
			var a: float = p[i - 1].dot(s[0]) - s[1]
			var b: float = p[i].dot(s[0]) - s[1]
			if a * b < 0.0:
				var at := p[i - 1].lerp(p[i], a / (a - b))
				if on.call(at): out.append(at * u + s[0] * s[1])
		out.append(Vector2.INF if p[i].dot(s[0]) > s[1] and on.call(p[i]) else p[i])
	return out


func _join(t: Dictionary, g: Dictionary) -> void:  # a piece's streets into the traffic's
	var o: Vector2 = t.o
	var loose := []
	for k: Vector2i in g.cut:
		var there := ends.filter(func(e: Vector2i) -> bool: return nodes[e].p.distance_to(g.nodes[k].p) < 3.0)
		if there.is_empty(): loose.append(k); continue
		var on: Vector2i = there[0]  # the same road on the other side of the seam: one node
		ends.erase(on)
		joints[on] = true
		for l in g.lines: for i in l.path.size(): if l.path[i] == k: l.path[i] = on
		for e in g.nodes[k].to:
			for back in g.nodes[e.k].to: if back.k == k: back.k = on
			nodes[on].to.append(e)
		g.nodes.erase(k)
	nodes.merge(g.nodes)
	ends.append_array(loose)
	keys.append_array(g.nodes.keys())
	obst.clear()
	for b in world.obstacles:
		var c := Vector2i(floori(b.x / 16.0), floori(b.z / 16.0))
		if not obst.has(c): obst[c] = []
		obst[c].append(Vector3(b.x, b.z, b.hw))
	var out: Dictionary = t.gen.out
	stops.append_array(g.stops)
	lines.append_array(g.lines)
	rural.append_array(g.nodes.keys().filter(func(k: Vector2i) -> bool: return nodes[k].to.any(_open)))
	for b in t.gen.bins_out: bins.append(b + o)
	for q in out.pumps:  # after the bus lines, and not in keys: nobody else drives there
		var way: PackedVector2Array = Transform2D(0, o) * PackedVector2Array(q[2])
		var f := {at = q[0] + Vector3(o.x, t.y, o.y), yaw = q[1], t = -INF, car = {}, way = Array(way).map(_key), legs = []}
		fuel.append(f)
		if f.way.is_empty(): continue
		for j in 4: if not nodes.has(f.way[j]): nodes[f.way[j]] = {p = way[j], to = []}
		f.legs = [{k = f.way[1], cls = "service", w = 5.6, v = 0.0}, {k = f.way[2], cls = PUMP, w = .1, v = 0.0}, {k = f.way[3], cls = "service", w = 5.6, v = 0.0}]
		gates[f.way[0]] = f
	for type in groups:
		for part in groups[type]:
			groups[type][part].instance_count = (N + OPEN_N + fuel.size() + 1) * (4 if part in WHEEL_PARTS else 1)
			groups[type][part].visible_instance_count = 0


static func _footprint(hl: float, hw: float) -> PackedVector3Array:  # a rounded rectangle (cut corners) along z, as a car lies, flat: a fan from its middle
	var c := .45
	var ring := [[-hl, -(hw - c)], [-(hl - c), -hw], [hl - c, -hw], [hl, -(hw - c)], [hl, hw - c], [hl - c, hw], [-(hl - c), hw], [-hl, hw - c]]
	var v := PackedVector3Array()
	for i in ring.size():
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % ring.size()]
		v.append_array([Vector3.ZERO, Vector3(b[1], 0, b[0]), Vector3(a[1], 0, a[0]), Vector3.ZERO, Vector3(a[1], 0, a[0]), Vector3(b[1], 0, b[0])])
	return v


static func _key(p: Vector2) -> Vector2i: return Vector2i(roundi(p.x * 10.0), roundi(p.y * 10.0))


func _edge_dir(a: Vector2i, b: Vector2i) -> Vector2: return (nodes[b].p - nodes[a].p).normalized()


func _pick(at: Vector2i, back: Vector2i, roads := []) -> Dictionary:  # the next street: any but back where we came from, unless it is a dead end; of roads if it can
	var opts: Array = nodes[at].to.filter(func(e): return e.k != back and not e.has("against"))
	var kept: Array = opts.filter(func(e): return e.cls in roads)
	if not kept.is_empty(): opts = kept
	var open: Array = opts.filter(func(e): return nodes[e.k].to.size() > 1 or nodes[e.k].p.distance_to(nodes[at].p) > 15.0)
	if not open.is_empty(): opts = open  # not into a stub too short to turn in: the next car stands in its mouth
	if opts.is_empty(): opts = nodes[at].to
	if nodes.has(back) and _open(_edge(at, back)):  # from a country road most go on along the one with the most traffic
		return opts[rng.rand_weighted(PackedFloat32Array(opts.map(func(e): return maxf(e.get("adt", 0), 200.0))))]
	return opts[rng.randi() % opts.size()]


func _edge(a: Vector2i, b: Vector2i) -> Dictionary:
	for e in nodes[a].to: if e.k == b: return e
	return nodes[a].to[0]


static func _top(cls: String, v: float) -> float:  # how fast one drives on a street with nothing ahead; v its limit, 0 unknown
	var top: float = SPEED.get(cls, 8.0)
	if v > 16.0: top = COUNTRY.get(cls, top)
	return minf(top, v) if v > 0.0 else top


func _plan(c: Dictionary) -> void:  # picks the streets after c.to (a bus's line, else any) as far on as it may need to brake, and lays the car's track along them
	if not c.has("queue"): c.queue = [c.next]
	var far := 0.0
	var at: Vector2 = nodes[c.to].p
	for e in c.queue:
		far += at.distance_to(nodes[e.k].p)
		at = nodes[e.k].p
	var look := maxf(LOOK, minf(_top(c.cls, c.v), c.get("cap", INF)) ** 2 / (2.0 * BRAKE) + 15.0)
	while far < look:
		var n: int = c.queue.size()
		var k: Vector2i = c.queue[-1].k if n > 0 else c.to
		if _turn_in(c, k):
			for j in 3: far += nodes[c.queue[n + j - 1].k if n + j > 0 else c.to].p.distance_to(nodes[c.queue[n + j].k].p)
			continue
		var i: int = c.pi + 2 + n if c.has("path") else -1
		var e := _edge(k, c.path[i]) if i >= 0 and i < c.path.size() else _pick(k, c.queue[-2].k if n > 1 else c.to if n > 0 else c.from, c.get("roads", []))
		c.queue.append(e)
		far += nodes[k].p.distance_to(nodes[e.k].p)
	c.next = c.queue[0]
	_track(c)


# The car's way as one curve: a point about every metre in the middle of its lane (c.track), averaged over EVEN metres to either side, so a
# junction mapped with several points is one bend. c.limit is the speed at each: slow enough for the bend there, and for what comes after it
# when braking at BRAKE. The points of a street depend only on it and its neighbours, so the track is the same when it is laid again further on.
func _track(c: Dictionary) -> void:
	var even: int = c.get("corner", EVEN)
	var a: Vector2 = nodes[c.from].p
	if not c.has("past"): c.past = [[a - _edge_dir(c.from, c.to) * 30.0, c.cls, c.w, c.v]]
	var pts: Array = c.past.map(func(q: Array) -> Vector2: return q[0])
	pts.append_array([a, nodes[c.to].p])
	var ways: Array = c.past.map(func(q: Array) -> Array: return [q[1], q[2], q[3]])
	ways.append([c.cls, c.w, c.v])
	for e in c.queue:
		pts.append(nodes[e.k].p)
		ways.append([e.cls, e.w, e.v])
	var raw := PackedVector2Array()
	c.limit = PackedFloat32Array()
	var reach := PackedInt32Array()
	var sway := PackedFloat32Array()
	for j in ways.size():
		var n := maxi(1, roundi(pts[j].distance_to(pts[j + 1])))
		if j == c.past.size():
			c.first = raw.size()
			c.points = n
		var dir: Vector2 = pts[j].direction_to(pts[j + 1])
		var side: Vector2 = Vector2(-dir.y, dir.x) * ways[j][1] / 4.0  # keep right
		var top := minf(_top(ways[j][0], ways[j][2]), c.get("cap", INF))
		var country: bool = ways[j][2] > 16.0 and COUNTRY.has(ways[j][0])
		var wide := COUNTRY_EVEN if country else 3 if ways[j][0] == PUMP else even  # straight along the pumps, so a tight turn in
		for m in [j - 1, j]:  # a junction's corner is still cut no wider than in town
			if m >= 0 and m + 2 < pts.size() and absf(pts[m].direction_to(pts[m + 1]).angle_to(pts[m + 1].direction_to(pts[m + 2]))) > .35: wide = mini(wide, even)
		for k in n:
			var mid: Vector2 = pts[j].lerp(pts[j + 1], (k + .5) / n)
			var here: Dictionary = world._at(mid.x, mid.y)
			var off: Vector2 = here.gen._pushed(mid - here.o)  # round an island: in the lane of what is left beside it
			raw.append(mid + side * (1.0 - off.length() / ways[j][1]) + off / 2.0)
			c.limit.append(top)
			reach.append(wide)
			sway.append(COUNTRY_SWAY if country else SWAY)
	for i in range(1, reach.size()): reach[i] = mini(reach[i], reach[i - 1] + i % 2)  # from one to the other little by little, or the track would jump
	for i in range(reach.size() - 2, -1, -1): reach[i] = mini(reach[i], reach[i + 1] + i % 2)
	c.track = _evened(raw, reach)
	var room := PackedFloat32Array()  # how far it keeps left of its lane, past a car parked at the kerb
	room.resize(raw.size())
	for i in range(1, raw.size() - 1):
		var along: Vector2 = c.track[i - 1].direction_to(c.track[i + 1])
		var p: Vector2 = c.track[i]
		for dx in [-3, 3]: for dz in [-3, 3]:
			for o: Vector3 in obst.get(Vector2i(floori((p.x + dx) / 16.0), floori((p.y + dz) / 16.0)), []):
				var rel := Vector2(o.x, o.y) - p
				var lat := rel.dot(Vector2(-along.y, along.x))
				if absf(rel.dot(along)) > 1.0 or lat < 0.0 or lat > 1.15 + o.z: continue
				var by := minf(1.15 + o.z - lat, 1.2)
				if by > .4: c.limit[i] = minf(c.limit[i], 4.0)
				for j in range(maxi(i - EVEN, 0), mini(i + EVEN + 1, raw.size())): room[j] = maxf(room[j], by)
	for i in range(1, raw.size() - 1):
		var along: Vector2 = c.track[i - 1].direction_to(c.track[i + 1])
		raw[i] = c.track[i] + Vector2(along.y, -along.x) * room[i]
	reach.fill(3)
	c.track = _evened(raw, reach)
	for i in range(c.track.size() - 2, 0, -1):
		var u: Vector2 = c.track[i] - c.track[i - 1]
		var v: Vector2 = c.track[i + 1] - c.track[i]
		var bend := absf(u.angle_to(v)) / maxf((u.length() + v.length()) / 2.0, .1)
		c.limit[i] = minf(minf(c.limit[i], maxf(1.2, sqrt(sway[i] / maxf(bend, .001)))), sqrt(c.limit[i + 1] ** 2 + 2.0 * BRAKE * v.length()))


static func _evened(p: PackedVector2Array, reach: PackedInt32Array) -> PackedVector2Array:  # each point the mean of those up to its reach before and after it
	var sum := PackedVector2Array([Vector2.ZERO])
	for q in p: sum.append(sum[-1] + q)
	var out := PackedVector2Array()
	for i in p.size():
		var r := mini(reach[i], mini(i, p.size() - 1 - i))
		out.append((sum[i + r + 1] - sum[i - r]) / (2 * r + 1))
	return out


static func _lines(g: WorldGenerator, o: Vector2, nodes: Dictionary, here: Array) -> Array:  # nodes: the piece's, here: its stops. The place's own lines (build_world.py: OSM's routes or the timetable), else two guessed through the first stop
	var given: Array = g.out.get("bus_lines", [])
	var on := nodes.keys()
	var lines := []
	if on.size() < 3 or (here.is_empty() and given.is_empty()): return lines
	var astar := AStar2D.new()
	var lo := Vector2(INF, INF)
	var hi := -lo
	var id := {}
	for i in on.size():
		var cost := INF
		for e in nodes[on[i]].to: cost = minf(cost, ROUTE_COST.get(e.cls, 6.0))
		astar.add_point(i, nodes[on[i]].p, cost)
		id[on[i]] = i
		lo = lo.min(nodes[on[i]].p)
		hi = hi.max(nodes[on[i]].p)
	for i in on.size():
		for e in nodes[on[i]].to: if not e.has("against"): astar.connect_points(i, id[e.k], false)
	var edge := func(q: Vector2) -> float: return minf(minf(q.x - lo.x, hi.x - q.x), minf(q.y - lo.y, hi.y - q.y))
	var near := func(q) -> int: return astar.get_closest_point(Vector2(q[0], q[1]) + o)
	var at_stop := func(v) -> Array:  # the stop (WorldGenerator out.stops) nearest a stop of OSM's route: its own side of the road
		var best := []
		for st in here:
			var q := Vector2(st[0], st[1])
			var to: Vector2 = Vector2(v[0], v[1]) + o
			if q.distance_to(to) < 30.0 and (best.is_empty() or q.distance_to(to) < best[0].distance_to(to)): best = [q]
		return best
	var routes := []  # each: [the graph points a line passes, in order; the stops it makes, in order (null: any it passes, either way)]
	for l in given:
		var a: int = near.call(l[2])
		var b: int = near.call(l[4])
		if l.size() < 8 or l[5].is_empty():  # by hand: through the first stop, run either way
			routes.append([[a, near.call(here[0]) if not here.is_empty() else b, b], null, l[0], [[a, l[3]]], l[1]])
			continue
		var there: Array = l[5].map(near)
		var back: Array = l[7].map(near)
		var made: Array = []
		for v in l[5]: made.append_array(at_stop.call(v))
		var made_back: Array = []
		for v in l[7]: made_back.append_array(at_stop.call(v))
		if l[6][1] == 0:  # it ends in the place (a bus station): it turns there and goes back out, waiting there once
			if not made.is_empty() and not made_back.is_empty() and made_back[0].distance_to(made[made.size() - 1]) < 30.0: made_back.pop_front()
			routes.append([[a] + there + [b] + back + [a], made + made_back, l[0], [[a, l[3]], [b, l[1]]]])  # its board turns at the terminus
		else:
			routes.append([[a] + there + [b], made, l[0], [[a, l[3]]]])
			routes.append([[b] + back + [a], made_back, l[0], [[b, l[1]]]])
	if given.is_empty():
		var s := Vector2(here[0][0], here[0][1])
		var ends := []
		for i in on.size():
			var n: Dictionary = nodes[on[i]]
			if n.to.size() == 1 and n.to[0].cls in ["secondary", "tertiary"] and edge.call(n.p) < 80.0: ends.append(i)
		var pairs := []
		for a in ends.size():
			for b in range(a + 1, ends.size()):
				var pa: Vector2 = nodes[on[ends[a]]].p
				var pb: Vector2 = nodes[on[ends[b]]].p
				pairs.append([absf((pa - s).angle_to(pb - s)), ends[a], ends[b]])
		pairs.sort_custom(func(x, y): return x[0] > y[0])
		var used := []
		for pr in pairs:
			if routes.size() == 2 or pr[1] in used or pr[2] in used: continue
			var ids := _route(astar, [pr[1], astar.get_closest_point(s), pr[2]])
			var back := ids.size() < 3
			for i in range(2, ids.size()): if ids[i] == ids[i - 2]: back = true  # in and out the same way: not a line through
			if back: continue
			routes.append([[pr[1], astar.get_closest_point(s), pr[2]], null, "", []])
			used.append_array([pr[1], pr[2]])
	for r in routes:
		var ids := _route(astar, r[0])
		if ids.size() < 3: continue
		var signs := []  # [from the path's index, the destination on the board]
		for sg in r[3]: signs.append([Array(ids).find(sg[0]), sg[1]])
		lines.append({path = Array(ids).map(func(i): return on[i]), stops = r[1], ref = r[2], signs = signs, back = r[4] if r.size() > 4 else "", o = o, net = g.out.get("bus_network", "")})
	return lines


static func _route(astar: AStar2D, wps: Array) -> PackedInt64Array:  # the cheapest way through the waypoints, on from each, not back the way it came unless it must
	var ids := PackedInt64Array([wps[0]])
	for w in wps.slice(1):
		var at: int = ids[ids.size() - 1]
		if w == at: continue
		var came: int = ids[ids.size() - 2] if ids.size() > 1 else -1
		if came >= 0 and came != w: astar.set_point_disabled(came)
		var leg := astar.get_id_path(at, w)
		if came >= 0: astar.set_point_disabled(came, false)
		if leg.is_empty(): leg = astar.get_id_path(at, w)  # a dead end: turn there
		if leg.is_empty(): return PackedInt64Array()
		ids.append_array(leg.slice(1))
	return ids


func _bus(cam: Vector3) -> bool:  # a bus on one of the lines, either way, from as near its first stop as is out of sight
	var n := 0
	for c in cars: if c.has("path"): n += 1
	if n >= 2: return false
	var place: Vector2 = world._at(cam.x, cam.z).o
	var runs := lines.filter(func(l: Dictionary) -> bool: return l.o == place)
	if runs.is_empty(): return false
	var line: Dictionary = runs[rng.randi() % runs.size()]
	var path: Array = line.path.duplicate()
	var on: Array = line.stops.duplicate() if line.stops != null else []  # OSM's: the stops of its route, in order
	var signs: Array = line.signs
	if line.stops == null and rng.randf() < .5:
		path.reverse()
		signs = [[0, line.back]]
	var cursor := 0
	for j in on.size():  # OSM's stops onto the line's own road, in order: a stop beside a bus station or on a side street is made from the road it passes on
		var best := [INF, on[j], cursor]
		for i in range(cursor, path.size() - 1):
			var c := Geometry2D.get_closest_point_to_segment(on[j], nodes[path[i]].p, nodes[path[i + 1]].p)
			if c.distance_to(on[j]) < best[0] - .01: best = [c.distance_to(on[j]), c, i]
		on[j] = best[1]
		cursor = best[2]
	for i in (path.size() - 1 if line.stops == null else 0):  # else the stops it passes, in order: on its side of the road where the stop has a platform each side
		var a: Vector2 = nodes[path[i]].p
		var b: Vector2 = nodes[path[i + 1]].p
		var right := Vector2(-(b - a).normalized().y, (b - a).normalized().x)
		for st in stops:
			var q := Vector2(st[0], st[1])
			var side := Vector2(st[3], st[4]) if st.size() > 4 else Vector2.ZERO
			if Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) < 8.0 and side.dot(right) > -.5 and (on.is_empty() or on[on.size() - 1] != q): on.append(q)
	var first := path.size() - 3  # the node before the first stop
	for i in path.size() - 2:
		if not on.is_empty() and nodes[path[i]].p.distance_to(on[0]) < 40.0:
			first = i
			var run := 0.0
			while first > 0 and run < 80.0:  # room to brake for it
				run += nodes[path[first]].p.distance_to(nodes[path[first - 1]].p)
				first -= 1
			break
	var i0 := 0
	for i in range(mini(first, path.size() - 3), -1, -1):
		if nodes[path[i]].p.distance_to(Vector2(cam.x, cam.z)) > bus_far:
			i0 = i
			break
	var k: Vector2i = path[i0]
	for o in cars: if o.pos.distance_to(nodes[k].p) < 30.0: return false
	var net: String = line.net
	var model := "jonkoping_coach" if "Jönköping" in net else "kronoberg_coach" if "Kronoberg" in net else "coach"  # the county's regional coach (the user's choice, 2026-12-19), else one with no county's livery
	# shortcut: skane and the low-entry town buses are not used
	var node := world.glb("res://assets/buses/%s.glb" % model)
	var body := node.get_node("Body") as MeshInstance3D
	var split := _bus_lamps(model, body)
	body.mesh = split[0]
	for lens in [1, 2]:
		var mi := MeshInstance3D.new()
		mi.mesh = split[lens]
		mi.material_override = glass.head if lens == 1 else glass.tail
		mi.name = "Head" if lens == 1 else "Tail"
		body.add_child(mi)
	var e := _edge(k, path[i0 + 1])
	var c := {type = model, from = k, to = e.k, cls = e.cls, w = e.w, v = e.v, d = 0.0, speed = 0.0, off = e.w / 4.0, path = path, pi = i0, stops = on, dwell = 0.0, node = node, ref = line.ref, signs = signs, sign = -1}
	_boards(c)
	c.next = _edge(e.k, path[i0 + 2])
	c.yaw = atan2(_edge_dir(k, e.k).x, _edge_dir(k, e.k).y)
	c.pos = nodes[k].p + Vector2(-cos(c.yaw), sin(c.yaw)) * c.off
	c.half = body.get_aabb().size.z / 2.0
	var head: AABB = split[3]
	var lamp: Vector3 = body.transform * Vector3(head.end.x - .1, head.get_center().y, head.end.z)
	c.beams = [lamp, lamp * Vector3(-1, 1, 1)]
	_headlight(c, lamp)
	var back: Vector3 = body.transform * Vector3(split[4].end.x - .07, .71, split[4].position.z - .12)  # the lower red lamps (.56-.86 m, regional_buses.py), not the markers up top
	c.tails = [back, back * Vector3(-1, 1, 1)]
	c.ext = c.half - 2.2  # longer than a car
	c.spin = PackedFloat32Array([0, 0, 0, 0])
	c.curvature = 0.0
	var axles := 0
	for w: Node3D in node.get_children(): if w.name.begins_with("Wheel_"): axles = maxi(axles, int(w.name.split("_")[1]))
	var hub := PackedVector3Array()  # as a car's: rear -X, rear +X, front -X, front +X (L is +X)
	for ax in [axles, 1]:
		for side in ["R", "L"]: hub.append((node.get_node("Wheel_%d_%s" % [ax, side]) as Node3D).position)
	hubs[model] = hub
	c.wheels = []  # [node, its rest transform, its spin (rear/front, side), steers]
	for w: Node3D in node.get_children():
		if not w.name.begins_with("Wheel_"): continue
		var front := w.name.begins_with("Wheel_1_")
		c.wheels.append([w, w.transform, (2 if front else 0) + (1 if w.name.ends_with("_L") else 0), front])
	var pl := AudioStreamPlayer3D.new()
	pl.stream = sound
	pl.unit_size = 14.0
	pl.max_distance = 220.0
	pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	pl.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	node.add_child(pl)
	c.player = pl
	add_child(node)
	pl.play(rng.randf() * sound.get_length())
	cars.append(c)
	return true


const BOARD := {"Board_F": Vector2(2.1, .4), "Board_B": Vector2(.72, .36), "Board_L": Vector2(.78, .28), "Board_R": Vector2(.78, .28)}  # their LED area, m (regional_buses.py)
func _boards(c: Dictionary) -> void:  # the line and where it is going on the bus's boards; the destination changes at the terminus
	var s := -1
	for i in c.signs.size(): if c.pi >= c.signs[i][0]: s = i
	if s == c.sign: return
	c.sign = s
	var to: String = c.signs[s][1].to_upper() if s >= 0 else ""
	for b in BOARD:
		var board := c.node.get_node_or_null(b) as Node3D
		if board == null: continue
		var label := board.get_node_or_null("Text") as Label3D
		if label == null:
			label = Label3D.new()
			label.name = "Text"
			label.font_size = 48
			label.outline_size = 0
			label.modulate = Color("ffbf52")
			label.shaded = false
			label.double_sided = false
			label.alpha_cut = Label3D.ALPHA_CUT_DISCARD  # in the opaque pass, under the post-process (the sky and other transparents are drawn after)
			label.position.z = .01
			board.add_child(label)
		label.text = "%s  %s" % [c.ref, to] if b == "Board_F" and to != "" else c.ref
		var size := ThemeDB.fallback_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size)
		label.pixel_size = minf(BOARD[b].y * .7 / size.y, BOARD[b].x / maxf(size.x, 1.0))  # as tall as fits, narrower if it is long


func _truck(cam: Vector3, hour: float) -> bool:  # whichever truck is out at this hour and not already about, on one of its roads out of sight
	var kinds := TRUCKS.keys().filter(func(k): return hour >= TRUCKS[k].hours.x and hour < TRUCKS[k].hours.y and not cars.any(func(o): return o.type == k) and truck_kind in ["", k])
	if kinds.is_empty(): return false
	var kind: String = kinds[rng.randi() % kinds.size()]
	var spec: Dictionary = TRUCKS[kind]
	for tries in 60 * known.size():
		var k: Vector2i = keys[rng.randi() % keys.size()]
		var d: float = nodes[k].p.distance_to(Vector2(cam.x, cam.z))
		if d < truck_near or d > (OPEN.y if truck_near >= 70.0 else FAR - 20.0): continue
		var e := _pick(k, Vector2i(1 << 30, 1 << 30), spec.roads)
		if (d < OPEN.x if _open(e) else d > FAR - 20.0 or went.length() >= FAST) and truck_near >= 70.0: continue
		if not e.cls in spec.roads or cars.any(func(o): return o.pos.distance_to(nodes[k].p) < 30.0): continue
		if kind == "sopbil" and not bins.is_empty() and not Array(bins).any(func(b: Vector2) -> bool: return b.distance_to(nodes[k].p) < 60.0 and (b - nodes[k].p).dot(_edge_dir(k, e.k)) > 5.0): continue  # on collection day's streets, driving towards a bin
		var c := {type = kind, from = k, to = e.k, next = _pick(e.k, k, spec.roads), cls = e.cls, w = e.w, v = e.v, d = 0.0, speed = 0.0, off = e.w / 4.0, roads = spec.roads, cap = spec.cap, corner = spec.corner}
		c.yaw = atan2(_edge_dir(k, e.k).x, _edge_dir(k, e.k).y)
		c.pos = nodes[k].p + Vector2(-cos(c.yaw), sin(c.yaw)) * c.off
		c.spin = PackedFloat32Array([0, 0, 0, 0])
		c.curvature = 0.0
		if kind == "sopbil": c.merge({halt = 0.0, to_halt = rng.randf_range(20, 60), served = {}})
		var v := Vehicles.new()
		v.moving = true
		v.truck(kind == "timmerbil")
		var parts := {}
		for key in v.parts:
			var mi := MeshInstance3D.new()
			mi.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, v.parts[key].v, v.parts[key].c)
			mi.material_override = glass.get(key.trim_prefix("Trailer_"), solid)
			mi.name = "Body" if key == "body" else key
			parts[key] = mi
		var shift := Vector3(0, 0, parts.body.get_aabb().get_center().z)  # the drawn truck's middle (the timber truck's without its trailer) on the road
		c.node = Node3D.new()
		var tow: Node3D = c.node
		if parts.has("trailer"):
			tow = Node3D.new()
			tow.position = Vector3(0, 0, Vehicles.HITCH) - shift
			tow.add_child(parts.trailer)
			parts.erase("trailer")
			c.node.add_child(tow)
			c.trailer = tow
			c.hitch = tow.position
			c.tow = 7.455 + Vehicles.HITCH  # hitch to the middle of the trailer's rear bogie
			c.axle = c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * (c.hitch.z - c.tow)
		c.wheels = []
		var axles := 0
		for key in parts:
			var mi: MeshInstance3D = parts[key]
			var on: bool = key.begins_with("Trailer_")
			mi.position = v.parts[key].pivot - (Vector3(0, 0, Vehicles.HITCH) if on else shift)
			(tow if on else c.node).add_child(mi)
			if not key.contains("Wheel_"): continue
			if not on: axles = maxi(axles, int(key.split("_")[1]))
			var front: bool = key.begins_with("Wheel_1_")
			c.wheels.append([mi, mi.transform, (2 if front else 0) + (1 if key.ends_with("_L") else 0), front])
		var hub := PackedVector3Array()  # as a car's: rear -X, rear +X, front -X, front +X
		for ax in [axles, 1]:
			for side in ["R", "L"]: hub.append(parts["Wheel_%d_%s" % [ax, side]].position)
		hubs[kind] = hub
		var head: AABB = parts.head.get_aabb()  # the two headlamps: their beams, like a car's
		var lamp := Vector3(head.end.x - .12, head.get_center().y, head.end.z) - shift
		c.beams = [lamp, lamp * Vector3(-1, 1, 1)]
		_headlight(c, lamp)
		var tail_key := "Trailer_tail" if parts.has("Trailer_tail") else "tail"
		var tail: AABB = parts[tail_key].get_aabb()  # its tail lamps' lights, 12 cm behind the glass, on the trailer if it has one
		var back: Vector3 = Vector3(tail.end.x - .12, tail.get_center().y, tail.position.z - .12) + parts[tail_key].position
		c.tails = [back, back * Vector3(-1, 1, 1)]
		c.half = parts.body.get_aabb().size.z / 2.0
		c.ext = c.half - 2.2 + (c.tow + 1.5 if c.has("tow") else 0.0)
		var pl := AudioStreamPlayer3D.new()
		pl.stream = sound
		pl.unit_size = 16.0
		pl.max_distance = 230.0
		pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		pl.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
		c.node.add_child(pl)
		c.player = pl
		add_child(c.node)
		pl.play(rng.randf() * sound.get_length())
		cars.append(c)
		return true
	return false


func _headlight(c: Dictionary, lamp: Vector3) -> void:  # Forward+: a real headlight between the lamps, as on a car
	if world.shader_lamps: return
	var sp := SpotLight3D.new()
	sp.rotation = Vector3(-.1, PI, 0)
	sp.position = lamp * Vector3(0, 1, 1)
	sp.spot_range = 32.0
	sp.spot_angle = 30.0
	sp.light_energy = 3.0
	c.node.add_child(sp)
	c.spot = sp


const BUS_HEAD := ["fff9dd", "d4eef4"]  # tools/regional_buses.py: WHITE (the lamp lenses) and the coaches' running light
const BUS_TAIL := "ee303d"  # RED: the rear lamp stack and the marker lights
var bus_lamps := {}  # bus model -> [body, head glass, tail glass] meshes and the head and tail glass's bounds: its lamp lenses, drawn in the body's vertex colours, split off so they light at dusk


static func _like(c: Color, hex: String) -> bool:  # WorldView.glb has turned the GLB's linear colours to sRGB
	var h := Color(hex)
	return absf(c.r - h.r) + absf(c.g - h.g) + absf(c.b - h.b) < .06


func _bus_lamps(model: String, body: MeshInstance3D) -> Array:  # once per model: the body's triangles of lamp colour at its front (below the lettering) and its back
	if bus_lamps.has(model): return bus_lamps[model]
	var a := body.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var kind := PackedInt32Array()  # 0 body, 1 head, 2 tail
	kind.resize(v.size())
	var ends := Vector2(INF, -INF)  # the rearmost red and the foremost white: the lamp faces (the mirrors stand out past the front)
	for i in v.size():
		if _like(col[i], BUS_TAIL): kind[i] = 2; ends.x = minf(ends.x, v[i].z)
		elif v[i].y < .9 and BUS_HEAD.any(func(hex): return _like(col[i], hex)): kind[i] = 1; ends.y = maxf(ends.y, v[i].z)  # below the lettering
	var boxes := [null, null, null]  # the meshes keep every vertex, so their own AABB is the whole bus
	for i in v.size():
		if (kind[i] == 2 and v[i].z > ends.x + .15) or (kind[i] == 1 and v[i].z < ends.y - .15): kind[i] = 0
		elif kind[i] > 0: boxes[kind[i]] = AABB(v[i], Vector3.ZERO) if boxes[kind[i]] == null else boxes[kind[i]].expand(v[i])
	var tris := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	for t in range(0, idx.size(), 3):
		var k := kind[idx[t]]
		if kind[idx[t + 1]] != k or kind[idx[t + 2]] != k: k = 0
		tris[k].append_array([idx[t], idx[t + 1], idx[t + 2]])
	var out := []
	for k in 3:
		var arr := a.duplicate()
		arr[Mesh.ARRAY_INDEX] = tris[k]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append(m)
	out.append_array([boxes[1], boxes[2]])
	bus_lamps[model] = out
	return out


const TOW_MAX := 1.15  # radians the drawbar can fold to either side; in a tighter turn the bogie is pushed sideways instead of through the truck


# shortcut: one hinge at the hitch, the trailer swinging about its rear bogie; the real one also turns on its front dolly.
func _tow(c: Dictionary) -> void:  # the trailer follows its hitch: its rear bogie is dragged towards it, keeping the drawbar's length
	var hitch: Vector3 = c.node.transform * c.hitch
	var h := Vector2(hitch.x, hitch.z)
	var along: Vector2 = h - c.axle
	var ahead: Vector3 = c.node.transform.basis.z
	var fwd := Vector2(ahead.x, ahead.z).normalized()
	if along.length_squared() > .0001: c.axle = h - fwd.rotated(clampf(fwd.angle_to(along), -TOW_MAX, TOW_MAX)) * c.tow
	var back := Vector3(c.axle.x, world.walk_height(c.axle.x, c.axle.y) + ROAD_HEIGHT, c.axle.y)
	var at := Transform3D(Basis.looking_at(hitch - back, Vector3.UP, true), hitch)
	c.trailer.transform = c.node.transform.affine_inverse() * at


static func _open(e: Dictionary) -> bool: return e.v > 16.0 and COUNTRY.has(e.cls)  # e a street, or a car on it


func _spawn(cam: Vector3, open := false) -> bool:  # open: far off on a country road, coming towards you, and ahead of you when you drive
	var at := Vector2(cam.x, cam.z)
	var from := []  # [node, street] far off on an open road, and each road's traffic
	var weight := PackedFloat32Array()
	if open:
		for k in rural:
			var to: Vector2 = nodes[k].p - at
			if to.length() < maxf(near, OPEN.x) or to.length() > OPEN.y or (went.length() > 5.0 and to.dot(went) < 0.0): continue
			for e in nodes[k].to:
				if e.has("against") or not _open(e) or nodes[e.k].p.distance_to(at) > to.length(): continue
				from.append([k, e])
				weight.append(maxf(e.adt, 200.0))
		if from.is_empty(): return false
		var most: float = Array(weight).max()  # the busiest road there
		if rng.randf() > busy * OPEN_TRY / OPEN_GAP * most / OPEN_ADT * (2.0 if went.length() > 5.0 else 1.0): return false  # driving one meets them twice as often
	for tries in 40 * known.size():  # the same chance however many pieces the road has
		var k: Vector2i
		var e: Dictionary
		if open:
			var one: Array = from[rng.rand_weighted(weight)]
			k = one[0]
			e = one[1]
		else:
			k = keys[rng.randi() % keys.size()]
			var d: float = nodes[k].p.distance_to(at)
			if d < near or d > near + 120.0: continue
			e = _pick(k, Vector2i(1 << 30, 1 << 30))
			if _open(e) and near >= 70.0: continue
		var near_car := false
		for o in cars: if o.pos.distance_to(nodes[k].p) < maxf(20.0, _top(e.cls, e.v) * 2.5): near_car = true
		if near_car: continue
		var nx := _pick(e.k, k)
		var c := {type = CarModels.pick(rng.randf()), from = k, to = e.k, next = nx, cls = e.cls, w = e.w, v = e.v, d = 0.0, speed = 0.0, off = e.w / 4.0, pos = nodes[k].p, yaw = atan2(_edge_dir(k, e.k).x, _edge_dir(k, e.k).y)}
		c.pos += Vector2(-cos(c.yaw), sin(c.yaw)) * c.off
		c.spin = PackedFloat32Array([0, 0, 0, 0])
		c.curvature = 0.0
		c.paint = WorldGenerator.PAINT[c.type][rng.randi() % WorldGenerator.PAINT[c.type].size()]
		_start(c)
		var ahead: Vector2 = c.track[maxi(c.first - 1, 0)].direction_to(c.track[c.first])  # on its track from the start, which cuts the corner where the street bends, or it jumps there in the first step
		c.yaw = atan2(ahead.x, ahead.y)
		c.pos = (c.track[maxi(c.first - 1, 0)] + c.track[c.first]) / 2.0 - ahead * hubs[c.type][2].z
		c.speed = c.limit[c.first]  # already on its way, but able to stop for the first junction
		var stop := _wait(c, nodes[k].p.distance_to(nodes[e.k].p))
		if stop < INF: c.speed = minf(c.speed, sqrt(2.0 * BRAKE * maxf(stop, 0.0)))
		spawned += 1  # its own hash, so rng (and the traffic it makes) is untouched
		c.dirt = WorldGenerator.car_dirt(fposmod(sin(nodes[k].p.x * 12.9898 + nodes[k].p.y * 78.233 + spawned * 4.1) * 43758.5453, 1.0))
		enter(c)
		c.player.play(rng.randf() * sound.get_length())
		return true
	return false


func enter(c: Dictionary) -> void:  # a car's node, engine and headlight, and it is in the traffic
	c.node = Node3D.new()
	var pl := AudioStreamPlayer3D.new()
	pl.stream = sound
	pl.unit_size = 9.0
	pl.max_distance = 150.0
	pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	pl.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	c.node.add_child(pl)
	c.player = pl
	if not world.shader_lamps:  # Forward+: a real headlight
		var s := SpotLight3D.new()
		s.rotation = Vector3(-.1, PI, 0)
		s.position = Vector3(0, .75, 1.8)
		s.spot_range = 28.0
		s.spot_angle = 30.0
		s.light_energy = 2.5
		c.node.add_child(s)
		c.spot = s
	add_child(c.node)
	cars.append(c)


func tick(dt: float, cam: Vector3, lit: bool, mute: bool, hour := 12.0) -> void:
	if nodes.is_empty(): return
	spawn_t -= dt
	for job in jobs.duplicate():
		if not WorkerThreadPool.is_task_completed(job.id): continue
		WorkerThreadPool.wait_for_task_completion(job.id)
		jobs.erase(job)
		_join(job.t, job.streets)
		break  # one a frame
	var others := cars.filter(func(c: Dictionary) -> bool: return not c.has("own") and not c.has("pump") and not c.has("wheels"))  # wheels: a bus or a truck
	var on_open: int = others.filter(_open).size()
	var room: bool = dt > 0.0 and cars.size() < N + OPEN_N + fuel.size()  # dt 0: the walk is paused, nothing comes
	if room and others.size() - on_open < N and spawn_t <= 0.0 and went.length() < FAST: spawn_t = 1.5 if _spawn(cam) else 3.0
	open_t -= dt
	if dt > 0.0:
		if was.is_finite(): went = (Vector2(cam.x, cam.z) - was) / dt
		was = Vector2(cam.x, cam.z)
	if room and on_open < OPEN_N and open_t <= 0.0:
		open_t = OPEN_TRY
		_spawn(cam, true)
	bus_t -= dt
	if not lines.is_empty() and bus_t <= 0.0 and dt > 0.0 and hour >= 5.5 and hour < 23.0:  # no buses in the small hours
		bus_t = rng.randf_range(BUS_GAP.x, BUS_GAP.y) if _bus(cam) else 10.0
	truck_t -= dt
	if truck_t <= 0.0 and dt > 0.0:
		truck_t = rng.randf_range(TRUCK_GAP.x, TRUCK_GAP.y) if _truck(cam, hour) else 15.0
	var cam2 := Vector2(cam.x, cam.z)
	for c in cars.duplicate():
		if c.get("end", false) or (not c.has("own") and not c.has("box") and c.pos.distance_to(cam2) > (BUS_FAR if c.has("path") else OPEN_FAR if _open(c) else FAR)):
			_gone(c)
			continue
		if c.has("box") and c.pump.way.is_empty(): continue
		if dt > 0.0:
			var speed: float = c.speed
			var start: Vector2 = c.pos
			var heading: float = c.yaw
			if c.has("own"): c.own.call(dt)  # the player's (car.gd; a Callable, so the two do not keep each other alive)
			else: _drive(c, dt)
			_roll(c, hubs[c.type], start, heading, dt)
			_pose(c, hubs[c.type], dt, (c.speed - speed) / dt, angle_difference(heading, c.yaw) / dt)
			for w in c.get("wheels", []):  # a bus's or truck's own wheel nodes, under its body
				var turn := _turn(c.curvature, w[1].origin, hubs[c.type][0].z) if w[3] else 0.0
				w[0].transform = Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, c.spin[w[2]]) * w[1].basis, w[1].origin)
			if c.has("trailer"): _tow(c)
		elif not c.has("ride"):
			_pose(c, hubs[c.type], 0, 0, 0)
	var by_type := {}
	var beams: Array = []  # per lit car: [[place, direction] of the left lamp, of the right lamp]
	var tails: Array[Vector3] = []
	lamps.clear()
	var boards := []  # [the text's middle, half its length] of each lit LED board facing you, nearest buses first
	_refuel(dt, cam2, hour)
	for c in cars:
		if not by_type.has(c.type): by_type[c.type] = []
		by_type[c.type].append(c)
		var v: float = c.speed
		var bus: bool = c.has("wheels")  # or a truck
		var revs: float = (c.rpm - 850.0) / 250.0 if c.has("rpm") else minf(v, 16.0)  # higher gears from there: the pitch stays
		c.player.pitch_scale = (.5 + revs * .03) if bus else (.75 + revs * .04)  # a bus: a deeper diesel, louder
		c.player.volume_db = (-9.0 if bus else -14.0) + 7.0 * clampf(v / 12.0, 0.0, 1.0) - muffle
		# Only the opt-in player powertrain publishes a gain for the existing
		# combined engine/road loop. NPC traffic and default mix stay as before.
		if c.has("own") and c.has("engine_gain_db"): c.player.volume_db = c.engine_gain_db - muffle
		var off: bool = c.has("own") and c.parked  # the player's, with nobody in it
		c.player.stream_paused = mute or off or c.has("box")
		if c.has("spot"): c.spot.visible = lit and not off and not c.has("box")
		if off: pass
		elif lit and c.has("box"):  # at a pump: its lamps glow, but it lights no road
			for x: float in [.64, -.64]: tails.append(c.road * Vector3(x, WorldGenerator.TAIL_H, tail_z[c.type] - .12))
		elif lit and c.pos.distance_to(cam2) < 90.0:
			var body: Transform3D = c.node.transform
			var beam := body.basis * Vector3(0, -.05, 1).normalized() * (2.0 if c.has("own") else 1.0)
			var at: Array = c.get("beams", [Vector3(.62, .75, NOSE), Vector3(-.62, .75, NOSE)])
			beams.append([[body * at[0], beam], [body * at[1], beam]])
			var rear: Transform3D = body * c.trailer.transform if c.has("trailer") else body
			if c.has("signs"):
				for b in BOARD:
					var label := c.node.get_node_or_null(b + "/Text") as Label3D
					if label == null or label.text == "": continue
					var lt: Transform3D = body * (c.node.get_node(b) as Node3D).transform * label.transform
					if lt.basis.z.dot(cam - lt.origin) <= 0.0: continue  # it faces away
					var box := label.get_aabb()
					boards.append([lt * box.get_center(), lt.basis * Vector3(box.size.x / 2.0, 0, 0)])
			for q in c.get("tails", [Vector3(.64, WorldGenerator.TAIL_H, tail_z.get(c.type, 0.0) - .12), Vector3(-.64, WorldGenerator.TAIL_H, tail_z.get(c.type, 0.0) - .12)]): tails.append(rear * q); lamps[[c.player, q]] = rear * q
			for q in at: lamps[[c.player, q]] = body * q
	var near_first := func(a, b) -> bool: return Vector2(a[0][0].x - cam.x, a[0][0].z - cam.z).length_squared() < Vector2(b[0][0].x - cam.x, b[0][0].z - cam.z).length_squared()
	beams.sort_custom(near_first)
	world.dyn_beams = beams
	world.dyn_tails = tails
	world.dyn_boards = boards.slice(0, 8)
	for t in CarModels.TYPES:
		var list: Array = by_type.get(t, [])
		for part in PARTS:
			if not groups[t].has(part[0]): continue
			var mm: MultiMesh = groups[t][part[0]]
			if part[0] in WHEEL_PARTS:
				mm.visible_instance_count = 4 * list.size()
				continue
			mm.visible_instance_count = list.size()
			for i in list.size():
				var c: Dictionary = list[i]
				mm.set_instance_transform(i, c.road * Transform3D(Basis(), Vector3(0, CONTACT_UP[part[0]], 0)) if part[0] in CONTACT else c.node.transform)
				if part[0] in ["B", "K", "Gl"] and c.has("own") and not c.parked: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -1e4, 0)))  # cabin.gd has them while one sits in it
				mm.set_instance_custom_data(i, _colour(part[0], c, lit and not (c.has("own") and c.parked)))

		for i in list.size():
			var c: Dictionary = list[i]
			for j in hubs[t].size():
				var hub: Vector3 = hubs[t][j]
				var turn := _turn(c.curvature, hub, hubs[t][0].z)
				var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, c.spin[j])
				var at: Transform3D = c.road * Transform3D(basis, hub)
				at.origin.y = c.heights[j] + hub.y
				for part in WHEEL_PARTS:
					var mm: MultiMesh = groups[t][part]
					mm.set_instance_transform(4*i+j, at)
					mm.set_instance_custom_data(4*i+j, _colour(part, c, lit))


# Cars at the pumps of the filling stations (Experiment). Where the station has ways in from the street, a car in the traffic that passes may turn in (_plan), stands at
# a pump with its engine off, and drives on. Far from you a lane is filled and emptied without the drive, so there may be a car there when you come.
# shortcut: at a station with no way in they are never seen to come or go; upgrade when it gets one.
func _refuel(dt: float, cam: Vector2, hour: float) -> void:
	if not fuel.is_empty() and fuel[0].t == -INF: fuel_rng.seed = 78 + int(hour * 60.0)
	thirst = .5 if hour >= 6.0 and hour < 22.0 else .25
	for f in fuel:
		f.t -= dt
		if f.t > 0.0 or (f.t != -INF and (dt == 0.0 or cam.distance_to(Vector2(f.at.x, f.at.z)) < FUEL_FAR)): continue
		if not f.car.is_empty() and not f.car.has("box"): continue  # it is on its way in
		f.t = fuel_rng.randf_range(90, 300)
		if not f.car.is_empty(): _gone(f.car)
		if fuel_rng.randf() > thirst or cars.size() >= N + OPEN_N + fuel.size(): continue
		var off := .9 if fuel_rng.randf() < .5 else -.9  # at the first or the second pump
		var at := Transform3D(Basis(Vector3.UP, f.yaw), f.at) * Vector3(0, 0, off)
		var c := {type = CarModels.pick(fuel_rng.randf()), pos = Vector2(at.x, at.z), yaw = f.yaw, speed = 0.0, curvature = 0.0, spin = PackedFloat32Array([0, 0, 0, 0]), dirt = WorldGenerator.car_dirt(fuel_rng.randf()),
			from = Vector2i.MAX, to = Vector2i.MAX, d = 0.0, cls = PUMP, w = .1, v = 0.0, takes = {}, pump = f}
		c.paint = WorldGenerator.PAINT[c.type][fuel_rng.randi() % WorldGenerator.PAINT[c.type].size()]
		enter(c)
		if f.way.is_empty():
			c.road = Transform3D(Basis(Vector3.UP, f.yaw), at)
			c.heights = Vector4(at.y, at.y, at.y, at.y)
			c.ride = Vector3.ZERO
			c.node.transform = c.road
		else:
			c.merge({from = f.way[1], to = f.way[2], next = f.legs[2], queue = [f.legs[2]], past = [[nodes[f.way[0]].p, f.legs[0].cls, f.legs[0].w, 0.0]],
				d = nodes[f.way[1]].p.distance_to(c.pos) + hubs[c.type][2].z}, true)
			_start(c)
			_pose(c, hubs[c.type], 0, 0, 0)
		f.car = c
		_stand(c, fuel_rng.randf_range(20, 100))


func _stand(c: Dictionary, seconds: float) -> void:  # at the pump, engine off: something to walk round
	c.fill = seconds
	c.takes.clear()
	c.box = {x = c.pos.x, z = c.pos.y, r = c.yaw, hl = 2.2, hw = .9}
	world.block(c.box)


func _leave(c: Dictionary) -> void:  # the lane is free for the next one
	if c.has("box"): world.unblock(c.box)
	c.pump.car = {}
	c.erase("box")
	c.erase("pump")


func _gone(c: Dictionary) -> void:
	if c.has("pump"): _leave(c)
	c.node.queue_free()
	cars.erase(c)


func _turn_in(c: Dictionary, k: Vector2i) -> bool:  # does the car, on its way through k, go in to a free pump there?
	if not gates.has(k) or c.has("path") or c.has("roads") or c.has("pump") or c.get("filled", false): return false
	var f: Dictionary = gates[k]
	if not f.car.is_empty(): return false
	c.filled = true  # asked once
	if fuel_rng.randf() > thirst: return false
	c.pump = f
	f.car = c
	c.halt_at = nodes[f.way[1]].p.distance_to(Vector2(f.at.x, f.at.z)) + (.9 if fuel_rng.randf() < .5 else -.9) + hubs[c.type][2].z  # c.d is where its front axle is
	c.queue.append_array(f.legs)
	return true


func _pose(c: Dictionary, wheels: PackedVector3Array, dt: float, acceleration: float, yaw_rate: float) -> void:
	var heading := Basis(Vector3.UP, c.yaw)
	var origin := Vector3(c.pos.x, 0, c.pos.y)
	if wheels.is_empty():
		origin.y = world.walk_height(origin.x, origin.z) + ROAD_HEIGHT
		c.node.transform = Transform3D(heading, origin)
		return

	# A plane through the axle averages carries the chassis. Keep the four
	# individual heights for the tyres, including when a single wheel rises.
	var heights := Vector4.ZERO
	for i in 4:
		var p := origin + heading * wheels[i]
		heights[i] = world.walk_height(p.x, p.z, c.get("foot", INF)) + ROAD_HEIGHT  # walk_height: a bridge deck where there is one
	var rear := .5 * (heights.x + heights.y)
	var front := .5 * (heights.z + heights.w)
	var grade := (front - rear) / (wheels[2].z - wheels[0].z)
	var bank := (heights.y + heights.w - heights.x - heights.z) / (4.0 * wheels[1].x)
	origin.y = rear - grade * wheels[0].z
	var up := Vector3(-bank, 1, -grade).normalized()
	var forward := Vector3(0, grade, 1).normalized()
	c.road = Transform3D(heading * Basis(up.cross(forward), up, forward), origin)
	c.heights = heights

	# Pitch, heave and roll relative to the road. A change of vertical road
	# speed compresses the springs, but a steady climb doesn't pull the body down.
	if not c.has("ride"):
		c.ride = Vector3.ZERO
		c.ride_rate = Vector3.ZERO
		c.last_height = origin.y
		c.climb = 0.0
	if dt > 0.0:
		var climb := clampf((origin.y - c.last_height) / dt, -2.0, 2.0)
		c.ride_rate.y += c.climb - climb
		c.climb = climb
		c.last_height = origin.y
		_spring(c, wheels, dt, acceleration, c.speed * yaw_rate)
	var tilt := Basis(Vector3.RIGHT, c.ride.x) * Basis(Vector3.BACK, c.ride.z)
	c.node.transform = c.road * Transform3D(tilt, PIVOT - tilt * PIVOT + Vector3.UP * c.ride.y)


static func _spring(c: Dictionary, wheels: PackedVector3Array, dt: float, acceleration: float, lateral: float) -> void:
	# Positive pitch lowers the nose (+Z), positive roll loads the -X side.
	var softness := 1.18 if c.type == "suv00" else (.82 if c.type == "coupe" else 1.0)
	var target := Vector3(-.0062 * acceleration, 0, .009 * clampf(lateral, -6, 6)) * softness
	# the road is never smooth: a slow wander of heave and pitch that grows with speed (a few Hz, as the springs let it through)
	var rough := clampf(float(c.get("speed", 0.0)) / 9.0, 0.0, 1.0)
	var t: float = Time.get_ticks_msec() * .001 + float(c.get("dirt", 0.0)) * 61.0
	target.y += .004 * rough * (sin(t * 11.0) + .6 * sin(t * 17.3 + 1.7))
	target.x += .0014 * rough * sin(t * 7.3 + 2.1)
	var frequency := 9.0 / softness  # angular frequency in rad/s
	var steps := maxi(1, ceili(dt * 120.0))
	var h := dt / steps
	var pose: Vector3 = c.ride
	var rate: Vector3 = c.ride_rate
	for i in steps:
		rate += ((target - pose) * frequency * frequency - rate * (1.36 * frequency)) * h
		pose += rate * h
	# Limit combined compression under braking in a bend.
	var reach := maxf(-wheels[0].z, wheels[2].z)
	var travel := absf(pose.x) * reach + absf(pose.z) * wheels[1].x + absf(pose.y)
	if travel > TRAVEL: pose *= TRAVEL / travel
	c.ride = pose
	c.ride_rate = rate


# Curvature in inverse metres. The inside front wheel follows the tighter arc.
static func _turn(curvature: float, hub: Vector3, rear: float) -> float:
	return atan2((hub.z - rear) * curvature, 1.0 - hub.x * curvature)


static func _roll(c: Dictionary, wheels: PackedVector3Array, start: Vector2, heading: float, dt: float) -> void:
	if wheels.is_empty(): return
	var yaw := angle_difference(heading, c.yaw)
	var mid := heading + yaw * .5
	var rear: float = wheels[0].z  # the rear axle rolls straight on; the rest of the car swings about it
	var moved: Vector2 = c.pos - start + (Vector2(sin(c.yaw), cos(c.yaw)) - Vector2(sin(heading), cos(heading))) * rear
	var distance: float = moved.dot(Vector2(sin(mid), cos(mid)))
	var base := wheels[2].z - wheels[0].z
	var limit := tan(deg_to_rad(35.0)) / base  # max steering at the axle centre
	var target := clampf(yaw / distance, -limit, limit) if absf(distance) > .001 else 0.0
	c.curvature = lerpf(c.curvature, target, 1.0 - exp(-dt * 12.0))
	for j in wheels.size():
		var hub := wheels[j]
		var turn := _turn(c.curvature, hub, wheels[0].z)
		var travel := (distance - hub.x * yaw) / cos(turn)
		c.spin[j] = fmod(c.spin[j] + travel / hub.y, TAU)


func _colour(part: String, c: Dictionary, lit: bool) -> Color:
	match part:
		"B": return Color(Color(c.paint), c.get("dirt", .5))  # buses and trucks have none: a middling film
		"Gl":
			var s := Color(WorldGenerator.SEATS[int(absf(c.pos.x * 3.1 + c.pos.y * 1.7)) % WorldGenerator.SEATS.size()])
			s.a = CarModels.glass_alpha(c.type, true)
			return s
		"S", "Q": return Color(CONTACT_COL[part])
		"K", "W": return Color("#101114")
		"C", "R": return Color("#c4c8cc")
		"Pl": return Color("#e4e2d8")
		"T": return Color(.541, .149, .149, 1.0 if lit else 0.0)
	return Color(.84, .83, .78, 1.0 if lit else 0.0)


func _next_bin(c: Dictionary, fwd: Vector2, right: Vector2) -> int:  # the nearest unserved bin ahead beside the truck's street, -1 if none
	var best := -1
	var near := 30.0
	for j in bins.size():
		if c.served.has(j): continue
		var rel: Vector2 = bins[j] - c.pos
		var ahead := rel.dot(fwd)
		if ahead > -.5 and ahead < near and absf(rel.dot(right)) < 7.0:
			near = ahead
			best = j
	return best


# How far it may go before it has to stop for others at a junction, INF if the way is clear. A car takes the junctions within braking distance
# (c.takes), those closer than 14 m together all or none, and lets others by whose ways across cross its own.
func _wait(c: Dictionary, left: float) -> float:
	var at: Vector2i = c.to
	var s := left
	var last := -INF
	var group := []
	var stop := 0.0
	for j in c.queue.size() + 1:
		if j > 0:
			s += nodes[at].p.distance_to(nodes[c.queue[j - 1].k].p)
			at = c.queue[j - 1].k
		if c.has("pump") and at == c.pump.way[2]: break  # it stops before that
		if nodes[at].to.size() < 3 and not gates.has(at): continue
		if s - last > 14.0:
			if s > 10.0 + c.speed * c.speed / (2.0 * BRAKE): break
			group = []
			stop = s - 7.0
		last = s
		if c.takes.has(at): continue
		if c.waited < 12.0 and cars.any(func(o: Dictionary) -> bool: return not is_same(o, c) and o.has("track") and o.takes.has(at) and _crosses(c, o, at)):  # 12 s: the other may stand still (a bus at its stop): go on
			for k in group: c.takes.erase(k)
			return stop
		c.takes[at] = INF
		group.append(at)
	return INF


func _along(c: Dictionary, o: Dictionary) -> float:  # metres along c's way to o, INF when it is not on it
	if o.from == c.from and o.to == c.to: return o.d - c.d if o.d > c.d else INF
	var at: Vector2i = c.to
	var s: float = nodes[c.from].p.distance_to(nodes[at].p) - c.d
	for e in c.queue:
		if o.from == at and o.to == e.k: return s + o.d
		s += nodes[at].p.distance_to(nodes[e.k].p)
		at = e.k
	return INF


func _crosses(c: Dictionary, o: Dictionary, at: Vector2i) -> bool:  # do their ways over a junction come nearer than two cars need?
	var here := _near_node(c, at)
	var there := _near_node(o, at)
	if here.is_empty() or there.is_empty(): return false
	if here[0].distance_to(there[0]) < 1.6 and here[1].distance_to(there[1]) < 1.6: return false  # from the same street: one follows the other
	for p in here: for q in there: if p.distance_squared_to(q) < 1.6 * 1.6: return true
	return false


func _near_node(c: Dictionary, at: Vector2i) -> PackedVector2Array:  # its track over a junction, every other metre
	var p: Vector2 = nodes[at].p
	var out := PackedVector2Array()
	for i in range(0, c.track.size(), 2):
		if c.track[i].distance_squared_to(p) < 121.0: out.append(c.track[i])
		elif out.size() > 1: break
	return out if out.size() > 1 else PackedVector2Array()


func _start(c: Dictionary) -> void:
	c.takes = {}  # junction -> metres left until it is clear of it
	c.waited = 0.0
	_plan(c)


# on gravel one drives in the middle, in the tracks (1), keeps to the lane at a junction and before the asphalt begins (0), and goes out to the very edge to meet somebody (-1)
func _place(c: Dictionary, along: Vector2, i: int) -> float:
	if not world.on_gravel(c.pos): return 0.0
	for o in cars:
		var rel: Vector2 = o.pos - c.pos
		var same := Vector2(sin(o.yaw), cos(o.yaw)).dot(along)
		if rel.length() < 90.0 and rel.dot(along) > -6.0 and not is_same(o, c) and (same < -.3 or (same < .7 and rel.length() < 30.0)): return -1.0
	return float(c.takes.is_empty() and world.on_gravel(c.track[mini(i + 25, c.track.size() - 1)]))


func _drive(c: Dictionary, dt: float) -> void:
	if not c.has("track"): _start(c)
	var L: float = nodes[c.from].p.distance_to(nodes[c.to].p)
	var fwd := Vector2(sin(c.yaw), cos(c.yaw))
	var right := Vector2(-fwd.y, fwd.x)  # keep right
	var at := clampf(c.first + c.d / L * c.points - .5, 0.0, c.track.size() - 2.0)
	var want: float = lerpf(c.limit[int(at)], c.limit[int(at) + 1], at - int(at))
	if c.get("mid", 0.0) < 0.0 and c.w < 4.5: want = minf(want, 8.0)  # there is barely room for two
	var brake := 3.0  # m/s2, more only when surprised: what stopping in time then takes, 6 at most
	for o in cars:  # the car in front: on its way, also round a bend, or right before it on our side of the road
		if is_same(o, c): continue
		var rel: Vector2 = o.pos - c.pos
		var ahead := rel.dot(fwd)
		if ahead <= 0.0 or absf(rel.dot(right)) >= 1.7 or (Vector2(sin(o.yaw), cos(o.yaw)).dot(fwd) <= .3 and not o.has("own")): ahead = _along(c, o)
		if ahead == INF: continue
		var room: float = ahead - o.get("ext", 0.0) - 7.0 - c.get("ext", 0.0)  # to its rear: a bus is longer
		want = minf(want, sqrt(o.speed ** 2 + 2.0 * BRAKE * room) if room > 0.0 else maxf(0.0, o.speed + room))
		if c.speed > o.speed: brake = maxf(brake, .6 * (c.speed ** 2 - o.speed ** 2) / maxf(room, .1))
	var stop: float = _wait(c, L - c.d) - c.get("ext", 0.0)
	if stop < INF:
		want = minf(want, sqrt(2.0 * BRAKE * maxf(stop, 0.0)))
		brake = maxf(brake, .6 * c.speed ** 2 / maxf(stop, .1))
	c.waited = c.waited + dt if stop < INF and c.speed < .5 else 0.0 if c.speed > 2.0 else c.waited
	if c.has("box"):
		want = 0.0
		c.fill -= dt
		if c.fill <= 0.0: _leave(c)
	elif c.has("pump") and c.cls == PUMP:
		want = minf(want, sqrt(2.0 * maxf(c.halt_at - c.d, 0.0)))
		if c.halt_at - c.d < .15 and c.speed < .4:
			c.speed = 0.0
			_stand(c, fuel_rng.randf_range(40, 100))
	if c.has("halt"):  # the refuse truck: stops at the bins out for collection, else now and then on its round
		if c.halt > 0.0:
			c.halt -= dt
			want = 0.0
			if c.halt <= 0.0: c.to_halt = rng.randf_range(35, 80)
		elif not bins.is_empty():
			var bin := _next_bin(c, fwd, right)
			if bin >= 0:
				var to_bin: float = (bins[bin] - c.pos).dot(fwd)
				want = minf(want, sqrt(2.4 * maxf(to_bin, 0.0)))
				if to_bin < .8 and c.speed < .4:
					c.halt = rng.randf_range(8, 15)
					for j in bins.size(): if bins[j].distance_to(bins[bin]) < 5.0: c.served[j] = true  # the household's and the neighbour's
		else:
			want = minf(want, sqrt(2.4 * maxf(c.to_halt, 0.0)))
			if c.to_halt < .5 and c.speed < .4: c.halt = rng.randf_range(8, 15)
	if c.has("stops"):  # a bus: brake to the stop with its front door at the shelter, wait, go on
		if c.dwell > 0.0:
			c.dwell -= dt
			want = 0.0
			if c.dwell <= 0.0: c.stops.pop_front()
		elif not c.stops.is_empty():
			var to_stop: Vector2 = c.stops[0] - c.pos
			var door: float = to_stop.dot(fwd) - c.half + 2.0
			if absf(to_stop.dot(right)) < 6.0 and door > -3.0 and door < 180.0:
				want = minf(want, sqrt(2.0 * BRAKE * maxf(door, 0.0)))
				brake = maxf(brake, .6 * c.speed ** 2 / maxf(door, .1))
				if door < .5 and c.speed < .4: c.dwell = DWELL
			elif door <= -3.0 and to_stop.length() < c.half + 10.0: c.stops.pop_front()  # passed it (came in from the side)
	c.speed = move_toward(c.speed, want, (2.4 if want > c.speed else minf(brake, 6.0)) * dt)
	c.d += c.speed * dt * L / c.points / maxf(c.track[int(at)].distance_to(c.track[int(at) + 1]), .3)  # the track is shorter than the streets inside a bend, longer outside
	if c.has("to_halt"): c.to_halt -= c.speed * dt
	for k in c.takes.keys():
		c.takes[k] -= c.speed * dt
		if c.takes[k] <= 0.0: c.takes.erase(k)
	var moved_on: bool = c.d >= L
	while c.d >= L and not c.get("end", false):  # past a point: on to the street already picked
		if c.takes.has(c.to): c.takes[c.to] = 9.0 + c.get("ext", 0.0)
		c.past.append([nodes[c.from].p, c.cls, c.w, c.v])
		if c.past.size() > 1 and c.past[1][0].distance_to(nodes[c.to].p) > 30.0: c.past.pop_front()
		var e: Dictionary = c.queue.pop_front()
		c.d -= L
		c.from = c.to
		c.to = e.k
		c.cls = e.cls
		c.v = e.v
		c.w = e.w
		if e.has("against"): c.end = true  # a one-way road ran out at the edge of the map: gone, not back the wrong way
		L = nodes[c.from].p.distance_to(nodes[c.to].p)
		if c.has("path"):
			c.pi += 1
			if c.has("signs"): _boards(c)
			if c.pi + 2 >= c.path.size():
				if joints.has(c.path[-1]):  # the road goes on into the next piece. shortcut: it only follows the main road from there, and makes no stops
					c.erase("path")
					c.roads = TRUCKS.timmerbil.roads
				else: c.end = true  # into the line's last street, at the map edge: gone
		if c.queue.is_empty(): _plan(c)
	if moved_on: _plan(c)
	at = clampf(c.first + c.d / L * c.points - .5, 0.0, c.track.size() - 2.0)
	var i := int(at)
	var lead: Vector2 = c.track[i].lerp(c.track[i + 1], at - i)
	var along: Vector2 = c.track[i].direction_to(c.track[i + 1])
	var place := _place(c, along, i)
	c.mid = move_toward(c.get("mid", place), place, .8 * dt)
	lead += Vector2(along.y, -along.x) * (c.w / 4.0 * c.mid if c.mid > 0.0 else maxf(1.15 - c.w / 4.0, 0.0) * c.mid)
	# The front axle follows the track and draws the rear axle after it, which is what the car turns about. A bus or truck swings out: a point
	# between its axles follows the track.
	var rear: float = hubs[c.type][0].z
	var reach: float = (hubs[c.type][2].z - rear) * (.6 if c.has("wheels") else 1.0)
	var body: Vector2 = lead - (c.pos + fwd * rear)
	if c.speed > .01 and body.length() > .1:
		body = body.normalized()
		c.yaw = atan2(body.x, body.y)
		c.pos = lead - body * (reach + rear)
