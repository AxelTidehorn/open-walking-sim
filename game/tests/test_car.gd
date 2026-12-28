# The player's own car (car.gd), headless: where it stands from the start, that the keys drive it, that it stops at a house, and that one gets out on free ground.
# Run: godot --headless --path game --script res://tests/test_car.gd [-- area]
extends SceneTree

const Traffic := preload("res://traffic.gd")
const Car := preload("res://car.gd")
const Cabin := preload("res://world/cabin.gd")
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok: bad += 1; print("FAIL ", what)


func _init() -> void:
	await process_frame  # car audio needs a running scene tree
	for area in OS.get_cmdline_user_args() if OS.get_cmdline_user_args() else PackedStringArray(["moheda"]):
		var vp := SubViewport.new()
		root.add_child(vp)
		var w := WorldView.new(vp, ShaderMaterial.new())
		w.build(area)
		var t = Traffic.new(w)
		await one(area, w, t)
		w.close()
		vp.free()
	await process_frame
	print("bad ", bad)
	quit(1 if bad else 0)


func one(area: String, w: WorldView, t) -> void:
	t.near = INF  # no other cars: they have test_traffic.gd
	var t0 := Time.get_ticks_msec()
	var car = Car.new(w, t)
	var ms := Time.get_ticks_msec() - t0
	check(not car.home.is_empty(), "%s: no place for the car" % area)
	if car.home.is_empty(): return
	var cam := Vector3(car.c.pos.x, 0, car.c.pos.y)
	var go := func(gas: float, turn: float, s: float) -> void:
		for i in int(s / DT):
			car.gas = gas
			car.turn = turn
			car.drive(DT)
			t._pose(car.c, t.hubs[car.TYPE], DT, 0.0, 0.0)
	var at: Vector2 = car.c.pos
	print("%s: %d ms, at %s, %.0f m from the start, on %s" % [area, ms, at, at.distance_to(Vector2(w.spawn.x, w.spawn.y)), w.ground_kind(at.x, at.y)])
	check(w.blocked(at.x, at.y), "one walks through the parked car")
	check(car.near(car.door()) and not w.blocked(car.door().x, car.door().y), "cannot get to the door")
	go.call(1.0, 0.0, 1.0)
	check(car.c.pos == at, "it drove with nobody in it")
	car.set_cabin_style("nordic")
	check(car.cabin == null, "selecting trim on foot built a cabin early")
	car.get_in()
	check(car.cabin.style == "nordic", "lost the cabin selected before getting in")
	car.set_cabin_style("original")
	car.cabin.hang("horse")  # independent of the profile
	check(not w.blocked(at.x, at.y), "the parked car's obstacle stayed")
	# straight on: it moves the way it points, and turns to the side asked for
	var f := Vector2(sin(car.c.yaw), cos(car.c.yaw))
	go.call(1.0, 0.0, 1.5)
	check((car.c.pos - at).dot(f) > 2.0 and absf((car.c.pos - at).cross(f)) < .01 and car.c.speed > 3.0, "it did not drive straight on: %s" % (car.c.pos - at))
	check(car.c.rpm > Car.IDLE and car.c.rpm < 6500.0, "the revs: %s" % car.c.rpm)
	for v in int(Car.TOP): check(Car._revs(v, true) >= Car.IDLE and Car._revs(v, true) < 6000.0 and Car._revs(v, false) <= Car._revs(v, true), "the revs at %d m/s" % v)
	# the engine's lamp comes on by itself, blinks, and goes out again; the others only when one has just got in
	var cabin = car.cabin
	check(cabin.charm.rotation.x > 0, "the charm did not swing back under acceleration")
	cabin._instruments(.1, 0.0, Car.IDLE)
	check(cabin.lamps.values().all(func(l) -> bool: return l.visible), "the lamps are not tested")
	cabin.awake = 9.0
	cabin.moved = true
	cabin.fault = 1.0
	var seen := ""
	for i in 120:
		cabin._instruments(.1, 0.0, Car.IDLE)
		if seen == "" or seen[-1] != str(int(cabin.lamps.engine.visible)): seen += str(int(cabin.lamps.engine.visible))
	check(seen.begins_with("0101") and seen.ends_with("0") and not cabin.lamps.oil.visible, "the engine lamp: " + seen)
	# the wipers keep to the windscreen all the way, clear of the posts
	for i in 2:
		var wiper: Node3D = cabin.wipers[i]
		for k in 11:
			var b: Basis = wiper.get_meta("rest") * Basis(Vector3.BACK, -k / 10.0 * Cabin.ARMS.z)
			var tip: Vector3 = wiper.position + b * Vector3(-Cabin.REACH[i], Cabin.BESIDE[i], 0)
			var up: float = (tip.y - Cabin.SCREEN[0].y) / (Cabin.SCREEN[1].y - Cabin.SCREEN[0].y)
			check(up > -.05 and up < .95 and absf(tip.x) < lerpf(Cabin.SCREEN[0].x, Cabin.SCREEN[1].x, up), "a wiper leaves the glass: %s" % tip)
	var yaw: float = car.c.yaw
	go.call(0.0, 1.0, .5)
	check(cabin.charm.rotation.z < 0, "the charm did not swing out of the turn")
	check(car.c.yaw > yaw, "left was not left")
	go.call(-1.0, 0.0, 1.5)
	check(car.c.speed < 0.0 and car.c.speed > -5.0, "no reverse: %s" % car.c.speed)
	go.call(0.0, 0.0, 12.0)
	check(car.c.speed == 0.0, "it never rolled to a stop: %s" % car.c.speed)
	# into a house, from every side it can: never through it
	var hit := 0
	for k in 24:
		car.c.pos = at
		car.c.yaw = k * TAU / 24.0
		car.c.speed = 0.0
		car.c.erase("road")
		if car._hits(at, car.c.yaw, INF): continue
		t._pose(car.c, t.hubs[car.TYPE], 0, 0, 0)
		for i in 60:
			go.call(1.0, 0.0, .25)
			if car.c.speed == 0.0 and i > 2: break
		check(not car._hits(car.c.pos, car.c.yaw, car.c.foot), "it stands in something at %s" % car.c.pos)
		hit += int(car.c.speed == 0.0)
	check(hit > 3, "nothing ever stopped it: %d" % hit)
	# saved, and back there; a damaged save: home
	var kept: Array = JSON.parse_string(JSON.stringify(car.where()))
	car.put(null)
	check(car.c.parked and car.where() == car.home, "not home")
	car.put(kept)
	check(car.c.pos.distance_to(Vector2(kept[0], kept[1])) < .01, "not where it was left")
	for junk in [[1.0], "x", ["a", 1, 2], [NAN, 0.0, 0.0], [1e9, 0.0, 0.0]]:
		car.put(junk)
		check(car.where() == car.home, "took %s" % [junk])

	# One frame of a 70 km/h bend from the same road position, in all three modes.
	for mode: String in ["original", "weighted", "auto"]:
		car.put(null)
		car.get_in()
		car.c.speed = 70.0 / 3.6
		car.steer = 1.
		car.set_drive_mode(mode)
		var heading: float = car.c.yaw
		go.call(0., 1., DT)
		var yaw_step := angle_difference(heading, car.c.yaw)
		var distance: float = car.c.speed * DT
		check(distance > 0. and yaw_step >= distance / 42. and yaw_step <= distance / 33., "turning radius at 70 in " + mode)
		car.set_drive_mode("original")
	car.put(null)

	# Switch at speed, exercise both candidates through Car.drive, then park and switch back.
	car.get_in()
	car.c.speed = 80.0 / 3.6
	car.steer = .2
	car.set_drive_mode("weighted")
	check(car.feel.steer == car.steer, "lost steering on switching")
	car.set_drive_mode("auto")
	check(car.powertrain.gear == 5, "automatic starts in a low gear at 80")
	go.call(0., 0., .05)
	check(car.c.rpm == car.powertrain.rpm and car.c.speed > 0., "automatic did not drive")
	car.put(null)
	check(car.powertrain.gear == 1 and car.c.rpm == Car.IDLE, "park did not reset the automatic")
	car.get_in()
	car.set_drive_mode("weighted")
	go.call(-1., 0., .35)
	check(car.c.speed < 0 and not car.c.has("engine_gain_db"), "weighted reverse")
	car.set_drive_mode("auto")
	check(car.powertrain.gear == -1, "wrong gear when reversing")
	car.set_drive_mode("original")
	check(not car.feel and not car.powertrain and not car.c.has("engine_gain_db"), "did not restore original")
	car.get_out()
