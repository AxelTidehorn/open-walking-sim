# The passing train (#58, Experiment): now and then a train runs the length of Moheda's main line, through the station without
# stopping, heard well before it is seen. One route only, the longest of Terrain.rails (a single continuous line, 3.96 km in Moheda);
# with none there is no train. Waiting -> running from one end to the other -> waiting, in real time like Traffic, paused with the walk.
# It appears and goes at the line's ends, only when both are at least SPAWN_FAR from you (else it waits a little and tries again).
# Each vehicle stands at its own distance behind the front, at rail-head height, turned along the chord between its bogies.
# shortcut: one track, no stop at the platform, no lights at night, no collision, it can vanish at the far end if you walk there
# while it runs; a stopping train, a timetable or a second route are the next steps if wanted.
extends Node3D

const RAIL_HEAD := WorldGenerator.RAIL_HEAD  # above the formation
const SPAWN_FAR := 1200.0
const BOGIE := 8.0  # from a vehicle's middle to each bogie
const MODELS := {x2000 = 33.0, regionaltag = 25.0, nattag = 24.0}  # m/s through the town (~120, 90, 85 km/h)
const SOUND := {x2000 = "x2000", regionaltag = "regional", nattag = "night"}
const GAP := Vector2(180, 480)  # real seconds between trains (1-2.7 game hours)

var p := PackedVector2Array()  # the route, without zero-length steps
var f := PackedFloat32Array()  # its formation height
var s := PackedFloat32Array()  # arc length at each point
var length := 0.0
var rng := RandomNumberGenerator.new()
var wait := 0.0
var head := 0.0  # arc length of the front
var dir := 1.0  # +1 toward the route's end
var speed := 0.0
var trains := {}  # model -> {node, cars: [[vehicle, its distance behind the front, its own basis]], span: front to the rear's end, sounds}
var run := ""  # the model running, "" while waiting
var fade := 0.0


func _init(world: WorldView = null) -> void:
	rng.seed = 58
	wait = rng.randf_range(60, 150)  # the first comes soon after you arrive
	if world == null: return  # tests: set_route only
	var best: Dictionary = {}
	var bl := 0.0
	for r in world.gen.terrain.rails:
		var l := 0.0
		for i in r.p.size() - 1: l += r.p[i].distance_to(r.p[i + 1])
		if l > bl: best = r; bl = l
	if best.is_empty() or not set_route(best.p, best.f): return
	var mat := world.material(WorldGenerator.SOLID, false, false)  # the world's own shader, light and palette
	var done := {}  # converted meshes, shared by coaches of one model
	for m in MODELS:
		var node: Node3D = load("res://assets/trains/%s.glb" % m).instantiate()
		var cars := []
		for v: Node3D in node.get_children(): cars.append([v, -v.position.z + 0.0, v.basis])
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = mat
			if not done.has(mi.mesh):  # vertex colours are the paint: linear in glTF, sRGB in the world shader
				var am := ArrayMesh.new()
				for si in mi.mesh.get_surface_count():
					var a: Array = mi.mesh.surface_get_arrays(si)
					var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
					for i in c.size(): c[i] = c[i].linear_to_srgb()
					a[Mesh.ARRAY_COLOR] = c
					am.add_surface_from_arrays(mi.mesh.surface_get_primitive_type(si), a)
				done[mi.mesh] = am
			mi.mesh = done[mi.mesh]
		var snd: AudioStream = load("res://assets/audio/train_%s.ogg" % SOUND[m])  # each its own: the X2000's rush, the regional's hum, the night train's heavy roll
		snd.loop = true
		var sounds := []
		for v in [cars[0][0], cars[cars.size() - 1][0]]:  # one at each end: a long train sounds long
			var pl := AudioStreamPlayer3D.new()
			pl.stream = snd
			pl.unit_size = 30.0  # loud near; ~-34 dB at 1.5 km, and muffled with distance
			pl.max_distance = 2500.0
			pl.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			pl.attenuation_filter_cutoff_hz = 1200.0
			v.add_child(pl)
			sounds.append(pl)
		node.visible = false
		add_child(node)
		trains[m] = {node = node, cars = cars, span = cars[cars.size() - 1][1] + 12.0, sounds = sounds}
	world.root.add_child(self)


func set_route(route: PackedVector2Array, height: PackedFloat32Array) -> bool:  # false: nothing to run on
	p.clear(); f.clear(); s.clear()
	for i in route.size():
		if p.size() and route[i].distance_to(p[p.size() - 1]) < .01: continue
		s.append(0.0 if p.is_empty() else s[s.size() - 1] + route[i].distance_to(p[p.size() - 1]))
		p.append(route[i])
		f.append(height[i])
	length = s[s.size() - 1] if s.size() else 0.0
	return p.size() >= 2 and length > 400.0


func at(x: float) -> Vector3:  # the rail head at arc length x, held at the ends
	x = clampf(x, 0.0, length)
	var i := clampi(s.bsearch(x) - 1, 0, p.size() - 2)
	var t := (x - s[i]) / (s[i + 1] - s[i])
	var q := p[i].lerp(p[i + 1], t)
	return Vector3(q.x, lerpf(f[i], f[i + 1], t) + RAIL_HEAD, q.y)


func start(model: String, front: float, d: float) -> void:  # a train with its front at arc length front, going d (+1/-1)
	if not trains.has(model) and not trains.is_empty(): return
	if run != "": trains[run].node.visible = false
	run = model; head = front; dir = d; speed = MODELS[model]; fade = 0.0
	if trains.has(model):
		trains[model].node.visible = true
		for pl: AudioStreamPlayer3D in trains[model].sounds: pl.play(rng.randf() * pl.stream.get_length())
	_place()


func tick(dt: float, cam: Vector3, hour: float, mute: bool) -> void:
	if length == 0.0: return
	if run == "":
		wait -= dt
		if wait > 0: return
		var me := Vector2(cam.x, cam.z)
		if p[0].distance_to(me) < SPAWN_FAR or p[p.size() - 1].distance_to(me) < SPAWN_FAR:
			wait = 30.0
			return
		var m: String = "nattag" if hour > 22 or hour < 5 else ("x2000" if rng.randf() < .5 else "regionaltag")
		var d := 1.0 if rng.randf() < .5 else -1.0
		var span: float = trains[m].span if trains.has(m) else 0.0
		start(m, span if d > 0 else length - span, d)  # all of it on the line, at its end
		return
	head += dir * speed * dt
	fade = minf(fade + dt / 6.0, 1.0)
	var T: Dictionary = trains.get(run, {})
	if head >= length or head <= 0.0:  # the front at the far end: gone
		if T: T.node.visible = false
		for pl: AudioStreamPlayer3D in T.get("sounds", []): pl.stop()
		run = ""
		wait = rng.randf_range(GAP.x, GAP.y)
		return
	_place()
	for pl: AudioStreamPlayer3D in T.get("sounds", []):
		pl.volume_db = linear_to_db(fade) + 4.0
		pl.stream_paused = mute


func _place() -> void:
	if not trains.has(run): return
	for c in trains[run].cars:
		var x: float = head - dir * c[1]
		var a := at(x - BOGIE * dir)
		var b := at(x + BOGIE * dir)
		var v: Node3D = c[0]
		v.transform = Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)) * c[2], at(x))
