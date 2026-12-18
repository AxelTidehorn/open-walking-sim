# Cars driving the roads of Moheda. A graph from the car roads (junctions are the shared vertices), a handful of cars near the camera that drive on the
# right, slow for corners, keep their distance, steer round parked cars, and are drawn from the same models and shaders as the parked ones. At dusk they
# light up: lamps on the car, a white cone of light ahead (WorldView.dyn_beams, world.gdshader HP and HD). Each car hums through a 3D audio player.
# Shortcuts: no right of way at junctions (few cars, they rarely meet), streets are two-way, the cars spawn and vanish out of sight (70-230 m from you).
extends Node3D

const PARTS := [["B", 4], ["Gl", 15], ["K", 4], ["C", 4], ["Pl", 4], ["T", 13], ["H", 17], ["W", 4], ["R", 4]]  # model part, material class (generator.gd; 17 = headlamps)
const WHEEL_PARTS := ["W", "R"]
const N := 8
const FAR := 230.0
const SPEED := {storgata = 12.0, tertiary = 12.0, secondary = 13.0, residential = 8.0, unclassified = 8.0, living_street = 4.5, service = 4.5}
const NOSE := 1.9  # from the middle of the car to the headlamps

# The road mesh is raised 4 cm above the terrain (WorldGenerator._road).
const ROAD_HEIGHT := .04
const PIVOT := Vector3(0, .46, 0)
const TRAVEL := .05  # suspension travel in metres, within the baked arch clearance
const CORNER_M := 4.5

var world: WorldView
var gen: WorldGenerator
var nodes := {}  # Vector2i -> {p: Vector2, to: [{k: Vector2i, cls: String, w: float}]}
var keys: Array = []
var cars: Array = []
var groups := {}  # type -> {part -> MultiMesh}
var hubs := {}  # type -> rear pair then front pair, local +Z forward
var obst := {}  # 16 m cell -> obstacles (parked cars)
var rng := RandomNumberGenerator.new()
var sound: AudioStream
var spawn_t := 0.0
var near := 70.0  # spawn no closer than this (main.gd --trafficnear=m brings them into a screenshot)


func _init(world_: WorldView) -> void:
	world = world_
	gen = world.gen
	rng.seed = 77
	for w in gen.drive_ways:
		var p: PackedVector2Array = w[1]
		for i in p.size() - 1:
			var a := _key(p[i])
			var b := _key(p[i + 1])
			if a == b: continue
			for k in [a, b]:
				if not nodes.has(k): nodes[k] = {p = p[i] if k == a else p[i + 1], to = []}
			nodes[a].to.append({k = b, cls = w[0], w = w[2]})
			nodes[b].to.append({k = a, cls = w[0], w = w[2]})
	keys = nodes.keys()
	for o in world.obstacles:
		var c := Vector2i(floori(o.x / 16.0), floori(o.z / 16.0))
		if not obst.has(c): obst[c] = []
		obst[c].append(Vector2(o.x, o.z))
	sound = load("res://assets/audio/car.ogg")
	sound.loop = true
	var mats := {}
	for t in CarModels.TYPES:
		var model := CarModels.model(t, true)
		hubs[t] = model.hubs
		groups[t] = {}
		for part in PARTS:
			if model[part[0]].is_empty(): continue  # a model without that part (no plates, say)
			if not mats.has(part[1]): mats[part[1]] = world.material(part[1], true, false)  # shared with the world: it feeds them lamps and windows each frame
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, model[part[0]], PackedColorArray())
			mm.instance_count = N * (4 if part[0] in WHEEL_PARTS else 1)
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mats[part[1]]
			mi.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
			if part[1] == WorldGenerator.CARGLASS: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the sun shines through
			add_child(mi)
			groups[t][part[0]] = mm
	world.root.add_child(self)


func _key(p: Vector2) -> Vector2i: return Vector2i(roundi(p.x * 10.0), roundi(p.y * 10.0))


func _edge_dir(a: Vector2i, b: Vector2i) -> Vector2: return (nodes[b].p - nodes[a].p).normalized()


func _pick(at: Vector2i, back: Vector2i) -> Dictionary:  # the next street: any but back where we came from, unless it is a dead end
	var opts: Array = nodes[at].to.filter(func(e): return e.k != back)
	if opts.is_empty(): opts = nodes[at].to
	return opts[rng.randi() % opts.size()]


func _spawn(cam: Vector3) -> bool:
	for tries in 40:
		var k: Vector2i = keys[rng.randi() % keys.size()]
		var d: float = nodes[k].p.distance_to(Vector2(cam.x, cam.z))
		if d < near or d > near + 120.0: continue
		var e := _pick(k, Vector2i(1 << 30, 1 << 30))
		var near_car := false
		for o in cars: if o.pos.distance_to(nodes[k].p) < 20.0: near_car = true
		if near_car: continue
		var nx := _pick(e.k, k)
		var c := {type = CarModels.pick(rng.randf()), from = k, to = e.k, next = nx, cls = e.cls, w = e.w, d = 0.0, speed = 0.0, off = e.w / 4.0, pos = nodes[k].p, yaw = atan2(_edge_dir(k, e.k).x, _edge_dir(k, e.k).y)}
		c.pos += Vector2(-cos(c.yaw), sin(c.yaw)) * c.off
		c.spin = PackedFloat32Array([0, 0, 0, 0])
		c.curvature = 0.0
		c.paint = WorldGenerator.PAINT[c.type][rng.randi() % WorldGenerator.PAINT[c.type].size()]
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
		pl.play(rng.randf() * sound.get_length())
		cars.append(c)
		return true
	return false


func tick(dt: float, cam: Vector3, lit: bool, mute: bool) -> void:
	if nodes.is_empty(): return
	spawn_t -= dt
	if cars.size() < N and spawn_t <= 0.0 and dt > 0.0:  # dt 0: the walk is paused, nothing new arrives
		spawn_t = 1.5 if _spawn(cam) else 3.0
	var cam2 := Vector2(cam.x, cam.z)
	for c in cars.duplicate():
		if c.pos.distance_to(cam2) > FAR:
			c.node.queue_free()
			cars.erase(c)
			continue
		if dt > 0.0:
			var speed: float = c.speed
			var start: Vector2 = c.pos
			var heading: float = c.yaw
			_drive(c, dt)
			_roll(c, hubs[c.type], start, heading, dt)
			_pose(c, hubs[c.type], dt, (c.speed - speed) / dt, angle_difference(heading, c.yaw) / dt)
		elif not c.has("ride"):
			_pose(c, hubs[c.type], 0, 0, 0)
	var by_type := {}
	var beams: Array = []  # per lit car: [[place, direction] of the left lamp, of the right lamp]
	for c in cars:
		if not by_type.has(c.type): by_type[c.type] = []
		by_type[c.type].append(c)
		var v: float = c.speed
		c.player.pitch_scale = .75 + v * .04
		c.player.volume_db = -14.0 + 7.0 * clampf(v / 12.0, 0.0, 1.0)
		c.player.stream_paused = mute
		if c.has("spot"): c.spot.visible = lit
		if lit and c.pos.distance_to(cam2) < 90.0:
			var body: Transform3D = c.node.transform
			var beam := body.basis * Vector3(0, -.05, 1).normalized()
			beams.append([[body * Vector3(.62, .75, NOSE), beam], [body * Vector3(-.62, .75, NOSE), beam]])
	var near_first := func(a, b) -> bool: return Vector2(a[0][0].x - cam.x, a[0][0].z - cam.z).length_squared() < Vector2(b[0][0].x - cam.x, b[0][0].z - cam.z).length_squared()
	beams.sort_custom(near_first)
	world.dyn_beams = beams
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
				mm.set_instance_transform(i, c.node.transform)
				mm.set_instance_custom_data(i, _colour(part[0], c, lit))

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


func _pose(c: Dictionary, wheels: PackedVector3Array, dt: float, acceleration: float, yaw_rate: float) -> void:
	var heading := Basis(Vector3.UP, c.yaw)
	var origin := Vector3(c.pos.x, 0, c.pos.y)
	if wheels.is_empty():
		origin.y = gen.walk_height(origin.x, origin.z) + ROAD_HEIGHT
		c.node.transform = Transform3D(heading, origin)
		return

	# A plane through the axle averages carries the chassis. Keep the four
	# individual heights for the tyres, including when a single wheel rises.
	var heights := Vector4.ZERO
	for i in 4:
		var p := origin + heading * wheels[i]
		heights[i] = gen.walk_height(p.x, p.z) + ROAD_HEIGHT  # walk_height: a bridge deck where there is one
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
	var target := Vector3(-.0045 * acceleration, 0, .0065 * clampf(lateral, -6, 6)) * softness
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
	var distance: float = (c.pos - start).dot(Vector2(sin(mid), cos(mid)))
	var base := wheels[2].z - wheels[0].z
	var limit := tan(deg_to_rad(27.0)) / base  # max steering at the axle centre
	var target := clampf(yaw / distance, -limit, limit) if absf(distance) > .001 else 0.0
	c.curvature = lerpf(c.curvature, target, 1.0 - exp(-dt * 12.0))
	for j in wheels.size():
		var hub := wheels[j]
		var turn := _turn(c.curvature, hub, wheels[0].z)
		var travel := (distance - hub.x * yaw) / cos(turn)
		c.spin[j] = fmod(c.spin[j] + travel / hub.y, TAU)


func _colour(part: String, c: Dictionary, lit: bool) -> Color:
	match part:
		"B": return Color(c.paint)
		"Gl":
			var s := Color(WorldGenerator.SEATS[int(absf(c.pos.x * 3.1 + c.pos.y * 1.7)) % WorldGenerator.SEATS.size()])
			s.a = CarModels.TYPES.find(c.type) / float(CarModels.TYPES.size() - 1)
			return s
		"K", "W": return Color("#101114")
		"C", "R": return Color("#c4c8cc")
		"Pl": return Color("#e4e2d8")
		"T": return Color(.541, .149, .149, 1.0 if lit else 0.0)
	return Color(.84, .83, .78, 1.0 if lit else 0.0)


func _drive(c: Dictionary, dt: float) -> void:
	var a: Vector2 = nodes[c.from].p
	var b: Vector2 = nodes[c.to].p
	var L := a.distance_to(b)
	var dir := (b - a) / L
	var fwd := Vector2(sin(c.yaw), cos(c.yaw))
	var right := Vector2(-fwd.y, fwd.x)  # keep right
	var want: float = SPEED.get(c.cls, 8.0)
	var turn := absf(dir.angle_to(_edge_dir(c.to, c.next.k)))  # slow for the corner ahead
	if turn > .35: want = minf(want, lerpf(7.0, 2.8, clampf(turn / 1.6, 0.0, 1.0)) if L - c.d < 18.0 else want)
	var gap := 1e9  # the car in front, on our side of the road
	for o in cars:
		if o == c: continue
		var rel: Vector2 = o.pos - c.pos
		var ahead := rel.dot(fwd)
		if ahead > 0.0 and ahead < gap and absf(rel.dot(right) - c.off) < 1.7 and Vector2(sin(o.yaw), cos(o.yaw)).dot(fwd) > .3: gap = ahead
	var left: float = L - c.d
	if left < 12.0:  # at a junction, give way: to a car just through it, and to one nearer to it from another street
		for o in cars:
			if o == c: continue
			if o.from == c.to and o.to != c.from and o.d < 6.0: gap = minf(gap, left + o.d)
			elif o.to == c.to and o.from != c.from and nodes[o.from].p.distance_to(nodes[o.to].p) - o.d < left: gap = minf(gap, left)
	want = minf(want, maxf(0.0, gap - 7.0) * .7)
	var lane: float = c.w / 4.0  # round a parked car: a little towards the middle and slow
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for p in obst.get(Vector2i(floori(c.pos.x / 16.0) + dx, floori(c.pos.y / 16.0) + dz), []):
				var rel: Vector2 = p - c.pos
				var ahead := rel.dot(fwd)
				var lat := rel.dot(right)
				if ahead > -1.0 and ahead < 10.0 and absf(lat - lane) < 2.1 and lat > 0.0:
					lane = minf(lane, maxf(.35, lat - 2.2))
					want = minf(want, 4.0)
	c.off = move_toward(c.off, lane, dt * 1.2)
	c.speed = move_toward(c.speed, want, (2.4 if want > c.speed else 6.0) * dt)
	c.d += c.speed * dt
	if c.d >= L:  # at the junction: on to the street already picked
		var nk: Dictionary = c.next
		c.d -= L
		var back: Vector2i = c.from
		c.previous = back
		c.from = c.to
		c.to = nk.k
		c.cls = nk.cls
		c.w = nk.w
		c.next = _pick(c.to, c.from)
		if c.d >= nodes[c.from].p.distance_to(nodes[c.to].p): c.d = 0.0
		a = nodes[c.from].p
		b = nodes[c.to].p
		L = a.distance_to(b)
		dir = (b - a) / L
	# Round the lane itself across the junction. Interpolating two unrelated
	# lane offsets after the turn makes the car slide sideways into the exit.
	var target: Vector2 = a + dir * c.d + Vector2(-dir.y, dir.x) * c.off
	if c.has("previous") and c.d < minf(CORNER_M, L * .5):
		target = _corner(nodes[c.previous].p, a, b, c.d, c.off)
	elif L - c.d < minf(CORNER_M, L * .5):
		target = _corner(a, b, nodes[c.next.k].p, c.d - L, c.off)
	var motion: Vector2 = (target - c.pos) * (1.0 - exp(-dt * 9.0))
	c.pos += motion
	if motion.length_squared() > .000001 and c.speed > .2:
		var turn_to := angle_difference(c.yaw, atan2(motion.x, motion.y))
		var max_turn := dt * clampf(c.speed * .5, .65, 1.8)
		c.yaw = wrapf(c.yaw + clampf(turn_to * (1.0 - exp(-dt * 10.0)), -max_turn, max_turn), -PI, PI)


# A cubic with end tangents parallel to both streets. Each bend uses at most
# half of each segment so two close junctions still meet on the straight.
static func _corner(a: Vector2, b: Vector2, d: Vector2, distance: float, offset: float) -> Vector2:
	var incoming := a.direction_to(b)
	var outgoing := b.direction_to(d)
	var before := minf(CORNER_M, a.distance_to(b) * .5)
	var after := minf(CORNER_M, b.distance_to(d) * .5)
	var entry := b + Vector2(-incoming.y, incoming.x) * offset
	var exit := b + Vector2(-outgoing.y, outgoing.x) * offset
	var t := (distance + before) / (before + after)
	# Match the speed of the straights even on unequal segments.
	var tangent := (before + after) / 3.0
	return (entry - incoming * before).bezier_interpolate(entry - incoming * tangent,
		exit + outgoing * tangent, exit + outgoing * after, t)
