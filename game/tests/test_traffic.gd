extends SceneTree
const TR = preload("res://traffic.gd")
# Moheda's traffic: cars appear, stay on the roads, move, and keep apart. godot --headless --script tests/test_traffic.gd (project imported once)

func _check_fleet() -> int:
	var count := CarModels.TYPES.size()
	if CarModels.SHARE.size() != count: return 1
	var start := 0.0
	for i in count:
		var type: String = CarModels.TYPES[i]
		var share: float = CarModels.SHARE[i]
		if share <= 0 or CarModels.pick(start + share * .5) != type: return 1
		if WorldGenerator.PAINT.get(type, []).is_empty(): return 1
		# The glass shader rounds to a cabin index, then reads the fraction to allow frost.
		for moving in [false, true]:
			var tag := CarModels.glass_alpha(type, moving) * (count - 1) + .5
			if floori(tag) != i or (tag - floorf(tag) >= .4) == moving: return 1
		start += share
	return 0 if is_equal_approx(start, 1.0) else 1


func _check_wheels() -> int:
	for type in CarModels.TYPES:
		var model := CarModels.model(type, true)
		var parked := CarModels.model(type)
		var hubs: PackedVector3Array = model.hubs
		if hubs.size() != 4 or model.W.is_empty() or model.R.is_empty(): return 1
		if parked.K.size() != model.K.size() + 4 * model.W.size(): return 1
		if parked.C.size() != model.C.size() + 4 * model.R.size(): return 1
		for part in ["B", "Gl"]: if model.normals[part].size() != model[part].size(): return 1  # tools/car_smooth.py
		var radius := hubs[0].y
		var low := INF
		for v in model.W: low = minf(low, v.y + radius)
		if not is_zero_approx(low): return 1
		# A quarter turn forward, then the same distance backwards.
		var c := {pos = Vector2(0, radius * PI / 2), yaw = 0.0, curvature = 0.0, spin = PackedFloat32Array([0, 0, 0, 0])}
		TR._roll(c, hubs, Vector2.ZERO, 0.0, .1)
		for a in c.spin:
			if not is_equal_approx(a, PI / 2): return 1
		TR._roll(c, hubs, c.pos * 2, 0.0, .1)
		for a in c.spin:
			if not is_zero_approx(a): return 1
		# Cross the yaw wrap. The inside front wheel turns more and rolls less.
		c.pos = Vector2(0, -1)
		c.yaw = -PI + .05
		TR._roll(c, hubs, Vector2.ZERO, PI - .05, .1)
		var outer := TR._turn(c.curvature, hubs[2], hubs[0].z)
		var inner := TR._turn(c.curvature, hubs[3], hubs[0].z)
		if not (inner > outer and outer > 0 and c.spin[2] > c.spin[3]): return 1
		if TR._turn(c.curvature, hubs[1], hubs[0].z) != 0.0: return 1
	return 0


func _check_ride() -> int:
	for type in CarModels.TYPES:
		var hubs: PackedVector3Array = CarModels.model(type, true).hubs
		var c := {type = type, ride = Vector3.ZERO, ride_rate = Vector3.ZERO}
		for i in 12: TR._spring(c, hubs, .05, 2.4, 0)
		if c.ride.x >= 0: return 1  # nose rises on launch
		for i in 12: TR._spring(c, hubs, .05, -6, 0)
		if c.ride.x <= 0: return 1
		for i in 12: TR._spring(c, hubs, .05, 0, 5)
		if c.ride.z <= 0: return 1
		for i in 12: TR._spring(c, hubs, .05, 0, -5)
		if c.ride.z >= 0: return 1
		for i in 40: TR._spring(c, hubs, .05, 0, 0)
		if c.ride.length() > .0001: return 1
	return 0


func _check_buses(w: WorldView) -> int:  # Moheda's two lines run from where the road goes on to Hjälmseryd through Moheda Station to where county road 738 goes on toward Växjö and to the south side, where the road to Alvesta goes on; a bus stops there, door at the shelter, and goes on
	var t = TR.new(w)
	if t.lines.size() != 2: print("FAIL bus lines ", t.lines.size()); return 1
	var stop := Vector2(t.stops[0][0], t.stops[0][1])
	for i in 2:
		var l: Dictionary = {a = t.nodes[t.lines[i].path[0]].p, b = t.nodes[t.lines[i].path[t.lines[i].path.size() - 1]].p, given = w.gen.out.bus_lines[i]}
		if not t.lines[i].path[0] in t.ends or l.b.distance_to(Vector2(l.given[4][0], l.given[4][1])) > (300.0 if is_equal_approx(l.b.y, 1300.0) else 5.0): print("FAIL bus line ends ", l); return 1
	var cam := Vector3(-1200, 0, 1200)
	t.bus_t = 0.0
	var dwelt := 0.0
	var door := INF
	var rolled := false
	var bus: Dictionary = {}
	for i in 4000:  # 400 s
		t.tick(.1, cam, false, true, 12.0)
		for c in t.cars:
			if not c.has("path"): continue
			if bus.is_empty(): bus = c
			if c.dwell > 0.0:
				dwelt += .1
				door = minf(door, (c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * (c.half - 2.0)).distance_to(stop))
			if absf(c.spin[0]) > .1 and c.wheels[0][0].transform != c.wheels[0][1]: rolled = true
		if not bus.is_empty() and not bus in t.cars: break
	var bad := 0
	if dwelt < TR.DWELL - 1.0: bad += 1; print("FAIL no bus waits at the stop ", dwelt)
	if door > 3.5: bad += 1; print("FAIL bus door far from the stop ", door)
	if not rolled: bad += 1; print("FAIL bus wheels do not turn")
	var lit: Array = [] if bus.is_empty() else [bus.node.get_node_or_null("Body/Head"), bus.node.get_node_or_null("Body/Tail"), bus.get("beams", []), bus.get("tails", [])]  # the lamp lenses split off the body (traffic.gd _bus_lamps), lit at dusk
	if lit.is_empty() or null in lit.slice(0, 2) or lit[0].mesh.surface_get_array_index_len(0) < 6 or lit[1].mesh.surface_get_array_index_len(0) < 6: bad += 1; print("FAIL bus lamp lenses")
	elif lit[2].size() != 2 or lit[2][0].z < bus.half - .5 or lit[2][0].y > 1.2 or lit[3].size() != 2 or lit[3][0].z > -bus.half + .5 or absf(lit[3][0].x) < .5: bad += 1; print("FAIL bus beams or tail lights ", lit.slice(2))
	if bus.is_empty() or bus in t.cars: bad += 1; print("FAIL bus never reaches its line's end")
	t.tick(.1, cam, false, true, 2.0)
	print("buses: lines ", t.lines.map(func(l): return l.path.size()), " dwelt ", dwelt, " door ", door)
	t.free()
	return bad


func _check_fuel(w: WorldView) -> int:  # cars stand at the pumps, clear of posts and pumps, in the walker's way, and change only while one is far away
	var bad := 0
	var t = TR.new(w)
	if t.fuel.size() != 4: print("FAIL lanes at Moheda's two stations: ", t.fuel.size()); return 1
	var here := Vector2(t.fuel[0].at.x, t.fuel[0].at.z)
	for f in t.fuel:
		var u := Vector2(sin(f.yaw), cos(f.yaw))
		for k in range(-3, 4): if w.blocked(f.at.x + u.x * k, f.at.z + u.y * k): bad += 1; print("FAIL something stands in a lane at the pumps, ", k); break
	var stood := 0
	var changes := 0
	for i in 60:
		var was: Array = t.fuel.map(func(f): return f.car.get("node"))
		t._refuel(400.0, here + Vector2(900, 0), 12.0)
		if t.fuel.map(func(f): return f.car.get("node")) != was: changes += 1
		for f in t.fuel:
			if f.car.is_empty(): continue
			stood += 1
			if not w.blocked(f.car.pos.x, f.car.pos.y): bad += 1; print("FAIL one walks through a car at the pumps"); break
	if stood < 60 or stood > 180 or changes < 30: bad += 1; print("FAIL cars at the pumps: ", stood, " of 240, changes ", changes)
	var still: Array = t.fuel.map(func(f): return f.car.get("node"))
	for i in 20: t._refuel(400.0, here, 12.0)
	if t.fuel.slice(0, 2).map(func(f): return f.car.get("node")) != still.slice(0, 2): bad += 1; print("FAIL a car at the pumps comes or goes before one's eyes")
	t._refuel(400.0, here + Vector2(900, 0), 12.0)
	t.tick(0.0, Vector3(here.x, 0, here.y), true, true, 21.0)
	var parked: int = t.fuel.filter(func(f): return not f.car.is_empty()).size()
	if w.dyn_tails.size() != 2 * parked or not w.dyn_beams.is_empty(): bad += 1; print("FAIL no lamps on at the pumps")
	for f in t.fuel: if not f.car.is_empty(): w.unblock(f.car.box)
	print("at the pumps: ", stood, " of 240, changes ", changes)
	t.free()
	return bad


func _check_visit(w: WorldView, station: int) -> int:  # station: 0 or 1, both of Moheda's (since 2026-12-28); while one looks on, cars turn in from the street, stand at a pump, and drive out on the street again; they hit nothing on the way
	var t = TR.new(w)
	var lanes: Array = t.fuel.filter(func(f): return f.way.size() > 0)
	if lanes.size() != 4: print("FAIL lanes one can drive in to at Moheda: ", lanes.size()); return 1
	lanes = lanes.slice(station * 2, station * 2 + 2)
	t.fuel = lanes
	var here := Vector2(lanes[0].at.x, lanes[0].at.z)
	var walls: Array = w.gen.out.walls.filter(func(a: Array) -> bool: return WorldGenerator.seg_dist(here, a[0], a[1]) < 18.0)
	t.near = 20.0
	t.fuel_rng.seed = 78
	for f in t.fuel: f.t = 1e9  # none but those who drive in
	var phase := {}  # car -> 1 turning in, 2 at the pump, 3 off again, 4 on the street
	var was := {}
	var hits := 0
	var jump := 0.0
	var late := 0
	for i in 12000:
		t.thirst = 1.0
		t.tick(.05, Vector3(here.x, 0, here.y), false, true)
		for c in t.cars:
			var id: int = c.node.get_instance_id()
			if was.has(id): jump = maxf(jump, was[id].distance_to(c.pos) - .05 * maxf(c.speed, 1.0) * 1.6)
			was[id] = c.pos
			if c.has("box") and phase.get(id, 0) != 2:
				phase[id] = 2
				var f: Dictionary = c.pump
				if absf((c.pos - Vector2(f.at.x, f.at.z)).dot(Vector2(cos(f.yaw), -sin(f.yaw)))) > .35 or c.pos.distance_to(Vector2(f.at.x, f.at.z)) > 1.6 or absf(angle_difference(c.yaw, f.yaw)) > .15: hits += 1; print("stands askew ", c.pos - Vector2(f.at.x, f.at.z), " ", angle_difference(c.yaw, f.yaw))
			elif c.has("box"): pass
			elif c.has("pump"): phase[id] = 1
			elif phase.get(id, 0) == 2: phase[id] = 3
			elif phase.get(id, 0) == 3 and not c.cls in [TR.PUMP] and c.pos.distance_to(here) > 25.0: phase[id] = 4
			if phase.get(id, 0) in [1, 3] and c.pos.distance_to(here) < 14.0:  # its four corners and sides
				for x: float in [-.8, 0.0, .8]: for z: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
					var q: Vector2 = c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * z + Vector2(cos(c.yaw), -sin(c.yaw)) * x
					if walls.any(func(a: Array) -> bool: return WorldGenerator.seg_dist(q, a[0], a[1]) < a[2]): hits += 1; if hits < 9: print("hits at ", q - here, " ", c.yaw, " phase ", phase[id])
		if phase.values().count(4) >= 4: late = i; break
	print("visits: ", phase.values(), " after ", late * .05, " s, hits ", hits, ", jump ", jump)
	for f in t.fuel: if f.car.has("box"): w.unblock(f.car.box)
	t.free()
	if phase.values().count(4) < 4 or hits > 0 or jump > .2: print("FAIL cars at the pumps one sees drive in"); return 1
	return 0


func _check_trucks(w: WorldView) -> int:  # each truck drives its roads with turning wheels; the timber trailer follows on the road; the refuse truck stops on its round
	var bad := 0
	for kind in TR.TRUCKS:
		var t = TR.new(w)
		t.truck_kind = kind
		t.truck_near = 30.0
		t.truck_t = 0.0
		var truck: Dictionary = {}
		var kept := 0
		var samples := 0
		var off := 0
		var swing := 0.0
		var halted := 0.0
		var rolled := false
		var moved := 0.0
		var start: Vector3 = w.spawn
		var bins: PackedVector2Array = w.gen.bins_out
		if kind == "sopbil" and not bins.is_empty(): start = Vector3(bins[0].x, 0, bins[0].y)  # it comes where bins are out
		var at_bin := 0  # its stops beside a bin out for collection
		var stops := 0
		for i in 3000:  # 300 s, the camera riding along once it is there
			t.tick(.1, start if truck.is_empty() else Vector3(truck.pos.x, 0, truck.pos.y), false, true, 12.0)
			var on: Array = t.cars.filter(func(c): return c.type == kind)
			if on.is_empty():
				if not truck.is_empty(): break  # it drove out of range
				continue
			truck = on[0]
			samples += 1
			if truck.cls in TR.TRUCKS[kind].roads: kept += 1
			moved = maxf(moved, truck.speed)
			if absf(truck.spin[0]) > .1 and truck.wheels[0][0].transform != truck.wheels[0][1]: rolled = true
			if truck.get("halt", 0.0) > 0.0:
				if halted == 0.0 or not truck.get("was_halted", false):
					stops += 1
					if Array(bins).any(func(b: Vector2) -> bool: return b.distance_to(truck.pos) < 8.0): at_bin += 1
				halted += .1
			truck.was_halted = truck.get("halt", 0.0) > 0.0
			if truck.has("trailer"):
				var rear: Vector3 = (truck.node.transform * truck.trailer.transform) * Vector3(0, 0, -truck.tow)
				if not w.gen.near_road(rear.x, rear.z, 6.0): off += 1
				swing = maxf(swing, absf(truck.trailer.rotation.y))  # under 1.3 below: a sharp junction turn folds the rig 70 deg for half a second
		if truck.is_empty(): bad += 1; print("FAIL no ", kind); t.free(); continue
		if kept < samples * .8: bad += 1; print("FAIL ", kind, " off its roads ", kept, "/", samples)
		if not rolled or moved < 3.0: bad += 1; print("FAIL ", kind, " does not drive ", moved)
		if kind == "timmerbil" and (off > samples / 20 or swing > 1.3 or swing < .1): bad += 1; print("FAIL timber trailer off the road ", off, "/", samples, " swing ", swing)
		if truck.node.get_node_or_null("head") == null or truck.node.find_children("*tail", "", true, false).is_empty() or truck.beams.size() != 2: bad += 1; print("FAIL ", kind, " lamps")
		if kind == "sopbil" and halted < 8.0: bad += 1; print("FAIL refuse truck never stops ", halted)
		if kind == "sopbil" and not bins.is_empty() and at_bin < stops: bad += 1; print("FAIL refuse truck stops away from the bins ", at_bin, "/", stops)
		if kind == "sopbil": print("refuse truck: ", stops, " stops, ", at_bin, " at bins out (", bins.size(), " out today)")
		print("trucks: ", kind, " ", samples / 10, " s, on its roads ", kept, "/", samples, " max speed ", moved, " trailer off-road ", off, " swing ", swing, " halted ", halted)
		t.free()
	return bad


func _check_turns(t) -> int:  # a corner mapped with three points close together is one bend: no turning back, gentle braking, the rear axle never sideways
	var p := [Vector2(-90, 0), Vector2(0, 0), Vector2(3, 1.5), Vector2(4, 5), Vector2(4, 90), Vector2(4, 180)]
	var keys: Array = p.map(func(q: Vector2) -> Vector2i: return Vector2i(100000, 0) + t._key(q))
	for i in p.size():
		t.nodes[keys[i]] = {p = p[i] + Vector2(5000, 0), to = []}
		for j in [i - 1, i + 1]: if j >= 0 and j < p.size(): t.nodes[keys[i]].to.append({k = keys[j], cls = "residential", w = 6.0, v = 0.0})
	var c := {type = "estate00", from = keys[0], to = keys[1], next = t._edge(keys[1], keys[2]), cls = "residential", w = 6.0, v = 0.0, d = 0.0, speed = 8.0, off = 1.5, yaw = PI / 2, pos = p[0] + Vector2(5000, 1.5)}
	var back := 0.0
	var brake := 0.0
	var slip := 0.0
	var most := 0.0
	var rear: float = t.hubs[c.type][0].z
	for i in 600:
		var was: Dictionary = {speed = c.speed, yaw = c.yaw, rear = c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * rear}
		t._drive(c, .033)
		if i == 0: continue
		var r := angle_difference(was.yaw, c.yaw)  # right, from east to south: yaw falls
		back = maxf(back, r)
		most = maxf(most, -r)
		brake = maxf(brake, (was.speed - c.speed) / .033)
		var fwd := Vector2(sin((was.yaw + c.yaw) / 2), cos((was.yaw + c.yaw) / 2)) if absf(was.yaw - c.yaw) < 1.0 else Vector2.ZERO
		slip = maxf(slip, absf((c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * rear - was.rear).dot(Vector2(fwd.y, -fwd.x))) / .033)
		if c.pos.y > 60.0: break
	for k in keys: t.nodes.erase(k)
	print("turn: back ", back, " most ", most, " braking ", brake, " rear slip ", slip, " heading ", c.yaw)
	if back > .004 or most < .01 or brake > 3.0 or slip > .1 or absf(c.yaw) > .05: print("FAIL a car's turn"); return 1
	return 0


func _check_osm_line(holder: Node3D) -> int:  # Vrigstad's line 364 comes from OSM's route relation: it ends at the bus station, so it turns there and goes back out
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.build("vrigstad")
	var t = TR.new(w)
	var bad := 0
	if w.gen.out.bus_lines.size() != 1: bad += 1; print("FAIL Vrigstad bus lines from OSM ", w.gen.out.bus_lines.size())
	var path: Array = t.lines[0].path if t.lines.size() == 1 else []
	if path.is_empty() or path[0] != path[path.size() - 1] or maxf(absf(t.nodes[path[0]].p.x), absf(t.nodes[path[0]].p.y)) < 1150.0:
		print("FAIL Vrigstad's line does not run from the map edge to the bus station and back")
		return bad + 1
	var name := {}
	for st in t.stops: name[Vector2(st[0], st[1])] = st[2]
	t.bus_t = 0.0
	t.tick(.1, Vector3(-1250, 0, 1250), false, true, 12.0)
	var bus: Array = t.cars.filter(func(c): return c.has("path"))
	if bus.size() != 1 or bus[0].type != "jonkoping_coach": bad += 1; print("FAIL Vrigstad: no Jönköping bus")
	else:
		var on: Array = bus[0].stops.map(func(q):  # the stop each is made for: they sit on the bus's own road, beside OSM's
			var best := ""
			var d := INF
			for k in name: if k.distance_to(q) < d: d = k.distance_to(q); best = name[k]
			return best)
		for i in range(1, on.size()): if on[i] == on[i - 1]: bad += 1; print("FAIL a bus stops at both sides of ", on[i])
		if not "Vrigstad busstation" in on or not "Marknadsplatsen" in on: bad += 1; print("FAIL Vrigstad bus stops ", on)
		var board := func() -> String: return (bus[0].node.get_node("Board_F/Text") as Label3D).text
		var inbound: String = board.call()
		bus[0].pi = bus[0].signs[1][0]  # past the bus station: the board turns
		t._boards(bus[0])
		if inbound != "364  VRIGSTAD" or board.call() != "364  SÄVSJÖ": bad += 1; print("FAIL Vrigstad boards ", inbound, " / ", board.call())
		print("Vrigstad line 364: ", path.size(), " nodes, stops ", on, ", boards ", inbound, " / ", board.call())
	t.free()
	return bad


func _check_country(w: WorldView) -> int:  # by road 126 (90 km/h): cars drive at the limit there, never above any, and brake for what comes in good time
	var t = TR.new(w)
	t.keys = t.nodes.keys().filter(func(k): return t.nodes[k].to.any(func(e): return e.v > 24.0))  # they all start on it
	t.busy = 100.0
	t.rural = t.keys
	var at: Vector2 = t.nodes[t.keys[t.keys.size() / 2]].p
	var before := {}
	var top := 0.0
	var over := 0
	var hard := 0
	var seen := 0
	for i in 2400:
		t.tick(.05, Vector3(at.x, 0, at.y), false, true)
		if not t.cars.is_empty(): at = t.cars[0].pos  # riding along with one
		for c in t.cars:
			seen += 1
			var id: int = c.node.get_instance_id()
			top = maxf(top, c.speed)
			if c.v > 0.0 and c.speed > c.v + .5: over += 1
			if before.get(id, 0.0) - c.speed > .225 and c.speed > 8.0: hard += 1  # over 4.5 m/s2
			before[id] = c.speed
	print("country: top %.1f m/s, over the limit %d, braking hard %d of %d" % [top, over, hard, seen])
	t.free()
	if top < 23.0 or over > seen / 200 or hard > seen / 200: print("FAIL country road speeds"); return 1
	return 0


func _check_one_way(t) -> int:  # nobody turns into a one-way road from its end, and who has driven it out does not come back along it
	var was: Dictionary = t.nodes
	var g := WorldGenerator.new()
	var row := func(cls: String, p: Array, one: bool) -> Array: return [cls, WorldGenerator.pts(p), 6.0, [cls, p, "", "", "", 50, 0, 0, 0, 0, {}, 1] if one else [cls, p, "", "", "", 50]]
	g.drive_ways = [row.call("tertiary", [[0, 0], [100, 0]], true), row.call("tertiary", [[100, 0], [200, 0]], false), row.call("tertiary", [[100, 0], [100, 90]], false)]
	g.out = {pumps = [], stops = []}
	t.nodes = t._streets(g, Vector2.ZERO, []).nodes
	var at := func(x: float, z: float) -> Vector2i: return t._key(Vector2(x, z))
	var bad := 0
	for i in 50: if t._pick(at.call(100, 0), at.call(200, 0)).k != at.call(100, 90): bad += 1
	if t._pick(at.call(0, 0), Vector2i(9, 9)).has("against") or not t._edge(at.call(100, 0), at.call(0, 0)).has("against"): bad += 1
	t.nodes = was
	print("one way: ", "ok" if bad == 0 else "FAIL %d" % bad)
	return bad


func _check_gravel(w: WorldView) -> int:  # alone on a gravel road a car keeps to the middle, and two that meet pass each other on the right
	var t = TR.new(w)
	t.keys = t.nodes.keys().filter(func(k): return t.nodes[k].p.distance_to(Vector2(-1253, 1075)) < 400.0 and w.gen.on_gravel(t.nodes[k].p))
	t.near = 30.0  # there from the start, not from far off
	var alone := 0
	var middle := 0
	var met := {}
	var tight := INF
	for i in 3600:  # 3 min
		t.tick(.05, Vector3(-1253, 0, 1075), false, true)
		for c in t.cars:
			if not c.has("track") or c.has("wheels") or not w.gen.on_gravel(c.pos) or c.pos.distance_to(Vector2(-1253, 1075)) > TR.FAR: continue
			var fwd := Vector2(sin(c.yaw), cos(c.yaw))
			if c.get("mid", 0.0) == 1.0:
				alone += 1
				var front: Vector2 = c.pos + fwd * t.hubs[c.type][2].z
				var least := INF
				for s in w.gen.seg_grid.get(Vector2i((front / WorldGenerator.CELL).floor()), []): if WorldGenerator.CARS.has(s[2]): least = minf(least, WorldGenerator.seg_dist(front, s[0], s[1]))
				middle += int(least < .6)
			for o in t.cars:
				if is_same(o, c) or o.has("wheels") or Vector2(sin(o.yaw), cos(o.yaw)).dot(fwd) > -.9 or absf((o.pos - c.pos).dot(fwd)) > 2.0 or o.pos.distance_to(c.pos) > 6.0: continue
				if absf(c.curvature) > .03 or absf(o.curvature) > .03: continue  # turning round at a dead end
				met[[mini(c.node.get_instance_id(), o.node.get_instance_id()), maxi(c.node.get_instance_id(), o.node.get_instance_id())]] = true
				tight = minf(tight, absf((o.pos - c.pos).dot(Vector2(-fwd.y, fwd.x))))
	print("gravel: in the middle %d of %d, %d meetings, closest abreast %.2f m" % [middle, alone, met.size(), tight])
	t.free()
	if alone < 1000 or middle < alone * .95 or met.is_empty() or tight < 1.85: print("FAIL cars on gravel"); return 1
	return 0


func _initialize() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	await process_frame # nodes added during _initialize() enter the scene tree on the first frame
	var w := WorldView.new(holder, ShaderMaterial.new())
	w.build("moheda")
	var t = TR.new(w)
	var cam := w.spawn
	var bad := _check_wheels()
	if bad: print("FAIL wheel rig")
	if _check_fleet(): bad += 1; print("FAIL car selection or glass")
	var foot := AABB()
	for q in TR._footprint(2.55, 1.2): foot = foot.expand(q)
	if foot.size.z < 5.0 or foot.size.x > 2.5 or TR.CONTACT_UP.S < 0.0: bad += 1; print("FAIL the dark under a car lies across it or in the road ", foot.size)
	if _check_ride(): bad += 1; print("FAIL suspension response")
	bad += _check_turns(t)
	bad += _check_one_way(t)
	bad += _check_fuel(w)  # first: the others leave their cars standing at the pumps
	bad += _check_visit(w, 0) + _check_visit(w, 1)
	bad += _check_buses(w)
	bad += _check_trucks(w)
	bad += _check_country(w)
	bad += _check_gravel(w)
	var vrigstad := Node3D.new()
	root.add_child(vrigstad)
	bad += _check_osm_line(vrigstad)
	vrigstad.queue_free()
	var previous := {}
	var sideways := 0.0
	var tilted := false
	var turned := false
	var moved := 0.0
	var closest := 1e9
	var off_road := 0
	var seen := 0
	var tails := 0
	var behind := 0
	var axle := func(c: Dictionary) -> Vector2: return c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * t.hubs[c.type][0].z
	for i in 1800:  # 90 s at 20 fps
		t.tick(.05, cam, i > 900, false)
		for q in w.dyn_tails:  # lit (the last 45 s): each car's tail-lamp lights sit behind it, for world.gdshader's TL
			tails += 1
			for c in t.cars:
				var rel := Vector2(q.x - c.pos.x, q.z - c.pos.y)
				if rel.length() < 12.0 and rel.dot(Vector2(sin(c.yaw), cos(c.yaw))) < -1.5: behind += 1; break
		for c in t.cars:
			seen += 1
			var id: int = c.node.get_instance_id()
			if previous.has(id):
				var velocity: Vector2 = (axle.call(c) - previous[id]) / .05  # the rear axle: the car swings about it
				sideways = maxf(sideways, absf(velocity.dot(Vector2(cos(c.yaw), -sin(c.yaw)))))
			previous[id] = axle.call(c)
			if absf(c.ride.z) > .01 and absf(c.curvature) > .02: tilted = true
			if absf(c.curvature) > .05 and absf(c.spin[0]) > .1: turned = true
			moved = maxf(moved, c.speed)
			if not c.has("pump") and not w.gen.near_road(c.pos.x, c.pos.y, 6.0): off_road += 1
			for o in t.cars:
				if o != c: closest = minf(closest, c.pos.distance_to(o.pos))
	print("ways ", w.gen.drive_ways.size(), " nodes ", t.nodes.size(), " cars ", t.cars.size(), " max speed ", moved, " off-road samples ", off_road, "/", seen, " closest ", closest)
	if sideways > 1.5: bad += 1; print("FAIL sideways slide (m/s) ", sideways)
	if tails == 0 or behind != tails: bad += 1; print("FAIL tail-lamp lights ", tails, " behind ", behind)
	var bridges := 0  # car bridges are part of the network, and a car on one stands on its deck, not down in the valley
	for wi in w.gen.drive_ways.size():
		for b in w.gen.decks:
			if b[0] != w.gen.drive_ways[wi][1]: continue
			bridges += 1
			var m: Vector2 = (b[0][0] + b[0][b[0].size() - 1]) / 2
			var car := {pos = m, yaw = 0.0, node = Node3D.new(), speed = 0.0}
			t._pose(car, PackedVector3Array(), 0.0, 0.0, 0.0)
			if car.node.transform.origin.y < b[2].call(m): bad += 1; print("FAIL a car mid-bridge stands below the deck")
			car.node.free()
	if bridges != 3: bad += 1; print("FAIL car bridges in the network: ", bridges)
	if not tilted: bad += 1; print("FAIL body never rolls in a bend")
	if not turned: bad += 1; print("FAIL traffic never steers and rolls")
	if not t.cars.is_empty():
		var car: Dictionary = t.cars[0]
		var spin: PackedFloat32Array = car.spin.duplicate()
		var curvature: float = car.curvature
		var body: Transform3D = car.node.transform
		t.tick(0.0, cam, false, true)
		if body != car.node.transform: bad += 1; print("FAIL body moves on pause")
		if spin != car.spin or curvature != car.curvature: bad += 1; print("FAIL wheels move on pause")
	if t.cars.size() < 3: bad += 1; print("FAIL few cars")
	if moved < 3.0: bad += 1; print("FAIL cars do not move")
	if off_road > seen / 50: bad += 1; print("FAIL off the road")
	if closest < 1.5: bad += 1; print("FAIL cars overlap")
	print("PASS" if bad == 0 else "FAILED")
	quit(bad)
