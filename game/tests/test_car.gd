# The player's own car (car.gd), headless: where it stands from the start, that the keys drive it, that it stops at a house, and that one gets out on free ground.
# Run: godot --headless --path game --script res://tests/test_car.gd [-- area]
extends SceneTree

const Traffic := preload("res://traffic.gd")
const Car := preload("res://car.gd")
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
