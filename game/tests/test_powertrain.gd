# Pure automatic + DriveFeel checks, no world/assets. Numbers are experiment targets.
extends SceneTree
const Powertrain := preload("res://experiments/powertrain.gd")
const Feel := preload("res://experiments/drive_feel.gd")
const DT := 1.0 / 60.0
const V80 := 80.0 / 3.6
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL ", what)


func launch(dt: float, throttle: float, target: float) -> Dictionary:
	var f := Feel.new()
	var engine := Powertrain.new()
	var speed := 0.0
	var elapsed := 0.0
	var distance := 0.0
	var min_coupling := 1.0
	var max_rpm := Powertrain.IDLE
	var shift_rpm := []
	var gears := [engine.gear]
	while speed < target and elapsed < 70.0:
		var old := engine.gear
		var previous_rpm := engine.rpm
		var next := f.step(dt, speed, throttle, 0.0, 0.0, Feel.ROAD, engine).x
		if old != engine.gear:
			gears.append(engine.gear)
			shift_rpm.append(previous_rpm)
		min_coupling = minf(min_coupling, engine.coupling())
		max_rpm = maxf(max_rpm, engine.rpm)
		distance += .5 * (speed + next) * dt
		speed = next
		elapsed += dt
	return {seconds = elapsed, kmh = speed * 3.6, meters = distance, gears = gears,
		min_coupling = min_coupling, peak_rpm = max_rpm, rpm_before_shift = shift_rpm}


func _initialize() -> void:
	var road := launch(DT, 1.0, V80)
	var at_30 := launch(1.0/30, 1.0, V80)
	var at_120 := launch(1.0/120, 1.0, V80)
	var gentle := launch(DT, .45, 50.0/3.6)
	check(road.seconds > 7.0 and road.seconds < 18.0 and road.kmh >= 80.0, "reasonable full-pedal start")
	check(road.gears == [1,2,3], "full-pedal sequential shifts: %s" % [road.gears])
	check(road.min_coupling < .25 and road.min_coupling > .16, "shift torque reduction")
	check(gentle.gears.size() >= 3 and gentle.rpm_before_shift[0] < road.rpm_before_shift[0], "gentle throttle shifts earlier")
	check(road.peak_rpm <= Powertrain.REDLINE, "rpm bound")
	check(absf(at_30.seconds - at_120.seconds) < .06 and absf(at_30.meters - at_120.meters) < 1.5, "step-size agreement")

	# Bench-held speed: check shift decisions (not self-maintaining cruise).
	var e := Powertrain.new()
	for i in 900: e.step(DT, V80, .35)
	check(e.gear == 5 and absf(e.rpm - V80 * 1000.0 / Powertrain.RATIOS[4]) < 3.0, "settles in fifth at 80")
	var cruise_rpm := e.rpm
	var cruise_gain := e.gain_db(V80)
	var cruising_shifts := 0
	for i in 900:
		var was := e.gear
		e.step(DT, V80, .36 + .10 * sin(TAU * i / 90.0))
		cruising_shifts += int(was != e.gear)
	check(cruising_shifts == 0, "no hunting at steady cruise")
	# At the appropriate partial pedal the model can actually balance
	# resistance in fifth, not just show the correct rpm on a held bench.
	var holding := e.drag(V80, Feel.ROAD.z) / e.pull()
	var cruise_feel := Feel.new()
	var cruise_speed := V80
	for i in 1800: cruise_speed = cruise_feel.step(DT, cruise_speed, holding, 0.0, 0.0, Feel.ROAD, e).x
	check(e.gear == 5 and absf(cruise_speed - V80) < .5, "partial pedal balance near 80")
	# Keyboard-style short taps must not be interpreted as sustained kickdown.
	var taps := Powertrain.new()
	taps.gear = 5
	taps.target_gear = 5
	taps.rpm = cruise_rpm
	var tapped_feel := Feel.new()
	var tapped_speed := V80
	var tapped_shifts := 0
	for i in 900:
		var old := taps.gear
		var pedal := 1.0 if i % 30 < 18 else 0.0
		tapped_speed = tapped_feel.step(DT, tapped_speed, pedal, 0.0, 0.0, Feel.ROAD, taps).x
		tapped_shifts += int(old != taps.gear)
	check(tapped_shifts == 0 and absf(tapped_speed * 3.6 - 80.0) < 5.0, "short keyboard taps at road speed")
	var coast := e.engine_brake(V80)
	for i in 120: e.step(DT, V80, 0.0)
	var coast_gain := e.gain_db(V80)
	check(e.gear == 5 and coast_gain < cruise_gain - 1.5, "coast audio gain lower")
	# Hold full pedal: single adjacent kickdown, then dwell.
	var downshifts := 0
	for i in 120:
		var was := e.gear
		e.step(DT, V80, 1.0)
		if e.gear < was: downshifts += 1
	check(downshifts == 1 and e.gear == 4 and e.rpm > cruise_rpm + 500.0, "one kickdown at 80")
	var fourth_brake := e.engine_brake(V80)
	check(fourth_brake > coast, "more overrun in lower gear")
	check(e.gain_db(V80) > coast_gain + 5.0 and e.gain_db(V80) <= -5.0, "engine load changes bounded gain")
	var kickdown_rpm := e.rpm

	var f := Feel.new()
	var v := 0.0
	e.reset()
	for i in 60:
		v = f.step(DT, v, 0.0, 0.0, -.2, Feel.ROAD, e).x
	check(v == 0.0 and e.rpm == Powertrain.IDLE, "no downhill creep from rest")
	for i in 180: v = f.step(DT, v, 1.0, 0.0, 0.0, Feel.ROAD, e).x
	check(v > 3.0 and e.gear > 0, "forward")
	var stopped := false
	for i in 360:
		var old := v
		v = f.step(DT, v, -1.0, 0.0, 0.0, Feel.ROAD, e).x
		if old > 0.0: check(e.gear > 0 and v >= 0.0, "no reverse selection while moving forward")
		if v == 0.0: stopped = true
		if v < 0.0: check(stopped and e.gear == -1, "reverse only after stop")
	check(v < -1.0 and v >= -Feel.BACK, "reverse speed cap")
	for i in 600: v = f.step(DT, v, 0.0, 0.0, 0.0, Feel.ROAD, e).x
	check(v == 0.0, "coast to standstill")
	# Powertrain braking and drag are actually applied to vehicle speed.
	e.reset()
	f.reset()
	e.gear = 4
	e.target_gear = 4
	e.cooldown = 2.0
	v = V80
	for i in 60: v = f.step(DT, v, 0.0, 0.0, 0.0, Feel.ROAD, e).x
	check(V80-v > .8, "overrun slows chassis")
	# Grade changes coast speed without introducing motion from standstill.
	var grades := []
	for grade in [-.023, .023]:
		var hill_f := Feel.new()
		var hill_e := Powertrain.new()
		hill_e.gear = 5
		hill_e.target_gear = 5
		hill_e.rpm = cruise_rpm
		hill_e.cooldown = 2.0
		var hill_speed := V80
		for i in 60:
			hill_speed = hill_f.step(DT, hill_speed, 0.0, 0.0, grade, Feel.ROAD, hill_e).x
		grades.append(hill_speed)
	check(V80 > grades[0] and grades[0] > grades[1], "coast on gentle descent vs climb")
	# Brake and surface caps are still the weighted contact model, not bypassed
	# by the automatic; recover from road speed on the off-road profile.
	var field_f := Feel.new()
	var field_e := Powertrain.new()
	v = V80
	for i in 600: v = field_f.step(DT, v, 1.0, 0.0, 0.0, Feel.GRASS, field_e).x
	check(v > 0.0 and v <= Feel.FIELD + .1, "off-road speed recovery")
	var before := e.rpm
	var state := e.gear
	e.step(0.0, v, 1.0)
	check(e.rpm == before and e.gear == state, "paused unchanged")
	e.reset()
	check(e.rpm == Powertrain.IDLE and e.gear == 1 and e.remaining == 0.0 and e.load == 0.0, "park reset")
	print("POWERTRAIN_TEST ", JSON.stringify({full = road, full_30hz = at_30, full_120hz = at_120,
		gentle = gentle, cruise_80_rpm = cruise_rpm, kickdown_80_rpm = kickdown_rpm,
		cruise_shifts = cruising_shifts, tapped_shifts = tapped_shifts, tapped_speed_kmh = tapped_speed * 3.6, holding_pedal = holding, held_speed_kmh = cruise_speed * 3.6, coast_mix_db = coast_gain,
		cruise_mix_db = cruise_gain, engine_brake_fifth = coast,
		engine_brake_fourth = fourth_brake, failures = bad}))
	quit(1 if bad else 0)
