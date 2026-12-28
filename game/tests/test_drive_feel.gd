# Isolated #203 candidate checks; no game world/assets required.
extends SceneTree
const Feel := preload("res://experiments/drive_feel.gd")
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL ", what)


# Actual current Car.drive() longitudinal formula at flat grade, with steering
# omitted. Keep this explicit benchmark reference, never use it in the game.
func baseline(v: float, gas: float, dt: float, grass := false) -> float:
	var a := 0.0
	if gas > 0.0: a = gas * (7.0 if v < 0.0 else 3.4 * (1.0 - v / (5.0 if grass else 33.0)))
	elif gas < 0.0: a = gas * (7.0 if v > 0.0 else 2.0 * (1.0 + v / 4.0))
	if grass and absf(v) > 5.0: a -= signf(v) * 4.0
	if gas == 0.0: v = move_toward(v, 0.0, (.5 + .02 * absf(v)) * dt)
	var on := v + a * dt
	return 0.0 if v * on < 0.0 else on


func start_run(dt: float, profile: Vector3, legacy := false) -> Dictionary:
	var f := Feel.new()
	f.reset(profile)
	var v := 0.0
	var d := 0.0
	var t := 0.0
	var max_jerk := 0.0
	var last := 0.0
	while v < 80.0 / 3.6 and t < 45.0:
		var next := baseline(v, 1.0, dt) if legacy else f.step(dt, v, 1.0, 0.0, 0.0, profile).x
		var a := (next - v) / dt
		max_jerk = maxf(max_jerk, absf(a - last) / dt)
		last = a
		d += (v + next) * .5 * dt
		v = next
		t += dt
	return {seconds = t, meters = d, speed = v, max_jerk = max_jerk}


func stopping(dt: float, profile: Vector3, legacy := false) -> Dictionary:
	var f := Feel.new()
	f.reset(profile)
	var v := 80.0 / 3.6
	var d := 0.0
	var t := 0.0
	while v > 0.0 and t < 30.0:
		var next := baseline(v, -1.0, dt) if legacy else f.step(dt, v, -1.0, 0.0, 0.0, profile).x
		d += (v + next) * .5 * dt
		v = next
		t += dt
	return {seconds = t, meters = d, speed = v}


func check_steering() -> void:
	var f := Feel.new()
	var v := 70.0 / 3.6
	# A roughly 60 m bend on the 70 road in Hjälmseryd. Test steady speed
	# separately from the time it takes a held key to reach full lock.
	# a street corner at 50 km/h, off the gas and the wheel held over: round within a crossing's room
	var w := 50. / 3.6
	var wheel := 0.
	var yaw := 0.
	var on := 0.
	for i in 600:
		if yaw >= PI / 2: break
		wheel = move_toward(wheel, 1., Feel.steer_rate(w) * DT)
		w -= (Feel.scrub(wheel, w) + .5) * DT
		yaw += w * Feel.curvature(wheel, w) * DT
		on += w * cos(yaw) * DT
	check(yaw >= PI / 2 and on < 15., "a street corner at 50 km/h took %.1f m" % on)
	f.steer = 1.
	check(f.bend(v) >= 1. / 36., "cannot hold a 36 m radius at 70 km/h")
	check(f.bend(v) <= 11. / (v * v), "excessive lateral acceleration")
	check(is_equal_approx(f.bend(-3.), Feel.LOCK), "reverse lock changed")
	for speed: float in [3., 6., 12., v, Feel.TOP]:
		var last := 0.
		for i in 21:
			f.steer = i / 20.
			var turn := f.bend(speed)
			check(turn >= last and turn <= Feel.LOCK, "steering must increase up to lock")
			if i <= 5:
				check(is_equal_approx(turn, f.steer * minf(Feel.LOCK, 4.5 / (speed * speed))), "small correction changed")
			last = turn
			f.steer *= -1.
			check(is_equal_approx(f.bend(speed), -turn), "unequal left and right lock")
	for hz: int in [30, 60, 120]:
		f.reset()
		for i in hz: f.step(1. / hz, v, 0., 1., 0., Feel.ROAD)
		check(f.bend(v) >= 1. / 60., "held steering at %d Hz" % hz)
		for i in hz: f.step(1. / hz, v, 0., 0., 0., Feel.ROAD)
		check(f.bend(v) == 0., "steering did not centre")


func _initialize() -> void:
	check_steering()
	var old_start := start_run(DT, Feel.ROAD, true)
	var road := start_run(DT, Feel.ROAD)
	var at_30 := start_run(1.0/30, Feel.ROAD)
	var at_120 := start_run(1.0/120, Feel.ROAD)
	check(road.seconds < 20.0 and road.seconds > 8.0, "0–80 candidate time")
	check(road.max_jerk < 12.1, "throttle jerk must be limited")
	check(absf(at_30.seconds - at_120.seconds) < .05, "time-step comparison")
	check(absf(at_30.meters - at_120.meters) < 1.0, "distance time-step comparison")
	var old := stopping(DT, Feel.ROAD, true)
	var asphalt := stopping(DT, Feel.ROAD)
	var gravel := stopping(DT, Feel.GRAVEL)
	var grass := stopping(DT, Feel.GRASS)
	check(asphalt.speed == 0 and gravel.speed == 0 and grass.speed == 0, "exact stop before reverse")
	check(old.meters < asphalt.meters and asphalt.meters < gravel.meters and gravel.meters < grass.meters, "surface braking order")
	var f := Feel.new()
	# Stand still, including uphill/no pedal; acceleration cannot pull the
	# car opposite the intended direction at zero speed.
	for i in 120: check(f.step(DT, 0, 0, 0, .8, Feel.ROAD).x == 0, "standstill")
	check(f.step(DT, 0, .1, 0, .8, Feel.ROAD).x >= 0, "no rollback")
	f.reset()
	var v := 0.0
	for i in 120: v = f.step(DT, v, -1, 0, 0, Feel.ROAD).x
	check(v < -1.0 and v >= -Feel.BACK, "reverse")
	for i in 120: v = f.step(DT, v, 1, 0, 0, Feel.ROAD).x
	check(v > 0.0, "reverse to forward")
	f.reset()
	v = 8.0
	for i in 60: v = f.step(DT, v, 1, 0, 0, Feel.ROAD).x
	var before := f.acceleration
	f.step(DT, v, -1, 0, 0, Feel.ROAD)
	check(absf(f.acceleration - before) <= Feel.BRAKE_RESPONSE * DT + .001, "braking transition jerk")
	f.reset()
	v = 12.0
	for i in 600: v = f.step(DT, v, 0, 0, 0, Feel.ROAD).x
	for i in 1200: v = f.step(DT, v, 0, 0, 0, Feel.ROAD).x
	check(v == 0.0, "rolls to a stop and stays")
	# Low-speed curvature and high-speed lateral acceleration; softer
	# gravel limits blend instead of snapping at the road edge.
	f.reset()
	var b := 0.0
	for i in 60: b = f.step(DT, 3.0, 0, 1, 0, Feel.ROAD).y
	check(absf(b - Feel.LOCK) < .001, "parking lock")
	for i in 60: b = f.step(DT, 22.0, 0, 1, 0, Feel.ROAD).y
	var prior := 22.0 * 22.0 * b
	check(prior > 3.5 and prior <= Feel.ROAD.x, "lateral acceleration bound")
	var first := f.step(DT, 22.0, 0, 1, 0, Feel.GRAVEL).y * 22.0 * 22.0
	check(first < prior and first > Feel.GRAVEL.x, "blended surface transition")
	for i in 120: b = f.step(DT, 22.0, 0, 1, 0, Feel.GRAVEL).y
	check(22.0 * 22.0 * b <= Feel.GRAVEL.x, "gravel lateral bound")
	var coast := b
	for i in 60: b = f.step(DT, 22.0, -1, 1, 0, Feel.GRAVEL).y
	check(absf(b) < absf(coast) and absf(b) * 22.0 * 22.0 >= Feel.GRAVEL.x * .59, "steering reserve under brake")
	f.reset(Feel.GRASS)
	v = 22.0
	for i in 600: v = f.step(DT, v, 1, 0, 0, Feel.GRASS).x
	check(v <= Feel.FIELD + .1 and v >= 0.0, "field speed recovery")
	f.reset()
	check(f.step(0, 2.0, 1, 1, 0, Feel.ROAD).x == 2.0 and f.acceleration == 0.0, "paused unchanged")
	print("DRIVE_FEEL ", JSON.stringify({start_current = old_start, start_60hz = road, start_30hz = at_30, start_120hz = at_120,
		stop_80 = {current = old, asphalt = asphalt, gravel = gravel, grass = grass}, failures = bad}))
	quit(1 if bad else 0)
