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
	for area in OS.get_cmdline_user_args() if OS.get_cmdline_user_args() else PackedStringArray(["moheda"]):
		var vp := SubViewport.new()
		root.add_child(vp)
		var w := WorldView.new(vp, ShaderMaterial.new())
		w.build(area)
		var t = Traffic.new(w)
		await one(area, w, t)
		w.close()
		w.root.free()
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
	car.get_in()
	check(not w.blocked(at.x, at.y), "the parked car's obstacle stayed")
	# straight on: it moves the way it points, and turns to the side asked for
	var f := Vector2(sin(car.c.yaw), cos(car.c.yaw))
	go.call(1.0, 0.0, 1.5)
	check((car.c.pos - at).dot(f) > 2.0 and absf((car.c.pos - at).cross(f)) < .01 and car.c.speed > 3.0, "it did not drive straight on: %s" % (car.c.pos - at))
	check(car.c.rpm > Car.IDLE and car.c.rpm < 6500.0, "the revs: %s" % car.c.rpm)
	for v in int(Car.TOP): check(Car._revs(v, true) >= Car.IDLE and Car._revs(v, true) < 6000.0 and Car._revs(v, false) <= Car._revs(v, true), "the revs at %d m/s" % v)
	# the engine's lamp comes on by itself, blinks, and goes out again; the others only when one has just got in
	var cabin = car.cabin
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
	_check_driver_view(car)
	_check_powertrain(car, t)
	_check_layered_audio(car, t)


func _check_driver_view(car) -> void:
	car.get_in()
	var cam := Camera3D.new()
	var yaw: float = car.c.yaw
	var p := {yaw = yaw + PI, pitch = -.08, x = 0.0, z = 0.0}
	var look := Basis.from_euler(Vector3(p.pitch, PI, 0))
	var body: Transform3D = car.c.node.transform
	var road: Transform3D = car.c.road
	car.gaze = null
	car.sit(DT, cam, p, yaw, 12.0, 0.0, Vector3.ZERO)
	var original := cam.transform
	car.gaze = Car.DriverView.new()
	car.sit(DT, cam, p, yaw, 12.0, 0.0, Vector3.ZERO)
	check(cam.transform.is_equal_approx(original), "first steady driving view matches original")
	var sprung := body * Transform3D(Basis.from_euler(Vector3(.035, 0, -.025)), Vector3(0, .01, 0))
	car.c.node.transform = sprung
	car.sit(DT, cam, p, yaw, 12.0, 0.0, Vector3.ZERO)
	var full := sprung * Transform3D(look, Cabin.EYE)
	var distance_from := func(a: Basis, b: Basis) -> float:
		return Car.DriverView.separation(a.get_rotation_quaternion(), b.get_rotation_quaternion())
	check(cam.position.distance_to(full.origin) < .0001, "steady eye stays on sprung body")
	check(distance_from.call(cam.basis, original.basis) < distance_from.call(full.basis, original.basis), "steady view dampens extra sprung tilt")
	var held_pose := cam.transform
	for i in 30: car.sit(DT, cam, p, yaw, 12.0, 0.0, Vector3.ZERO, true)
	check(cam.transform.is_equal_approx(held_pose), "held driving view stops settling")
	car.c.node.transform = body
	car.c.road = road
	car.get_out()
	check(not car.gaze.initialized, "parking clears gaze history")
	cam.free()


# Run against the actual player car and current world in CI, after original
# behavior is checked. The numerical gearbox test needs no generated world.
func _check_powertrain(car, traffic) -> void:
	car.powertrain = Car.Powertrain.new()
	car.feel = Car.DriveFeel.new()
	car.get_in()
	car.gas = 1.0
	for i in 90:
		var old: float = car.c.speed
		car.drive(DT)
		traffic._pose(car.c, traffic.hubs[car.TYPE], DT, (float(car.c.speed) - old) / DT, 0.0)
	check(car.c.speed > 0.5 and car.c.gear == 1, "powertrain actually drives in first")
	check(car.c.rpm == car.powertrain.rpm and car.c.rpm > Car.IDLE, "tachometer follows simulated motor")
	check(car.c.engine_load > 0.5 and is_equal_approx(car.c.engine_gain_db, car.powertrain.gain_db(car.c.speed)), "publishes engine load and mix")
	traffic.tick(0.0, car.c.node.position, false, false)
	check(is_equal_approx(car.c.player.volume_db, car.c.engine_gain_db - traffic.muffle), "traffic uses opt-in motor gain")
	car.get_out()
	check(car.c.gear == 0 and car.c.rpm == Car.IDLE and car.c.engine_load == 0.0, "parked drivetrain reset")


# Real world/traffic path, not just the pure audio target calculation.
func _check_layered_audio(car, traffic) -> void:
	car.enable_layered_audio()
	var layers = car.c.drive_audio
	check(layers.players.size() == 4 and not car.c.player.playing, "layered player replaces old composite loop")
	car.get_in()
	car.gas = 1.0
	for i in 12: traffic.tick(DT, car.c.node.position, false, false)
	check(layers.started and layers.gain.x > 0.01 and not car.c.player.playing, "traffic updates new motor and not old loop")
	var held: Vector4 = layers.gain
	traffic.tick(0.0, car.c.node.position, false, true)
	check(layers.gain == held and layers.players.all(func(p): return p.volume_db <= -80.0), "muted tick freezes and silences layers")
	car.get_out()
	check(not layers.started and layers.gain == Vector4.ZERO, "park stops layered sound")
