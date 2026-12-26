# Experiment #203: five-speed automatic for the existing fictional estate.
# Ratios and delivered accelerations are candidate values; no make-specific
# drivetrain, engine torque map, tire slip, or physical torque converter.
extends RefCounted

const IDLE := 850.0
const REDLINE := 5800.0
# Metres/second per 1000 rpm, increasing with gear (80 km/h in 5th ~2137 rpm).
const RATIOS := [2.4, 4.0, 5.8, 7.8, 10.4]
const PULL := [3.35, 2.70, 2.15, 1.80, 1.35]  # acceleration before losses, m/s²
const REVERSE_RATIO := 2.0
const SHIFT_TIME := .32
const SHIFT_LOCK := .85

var gear := 1  # -1 = reverse, 1..5 = automatic forward
var target_gear := 1
var remaining := 0.0
var cooldown := 0.0
var rpm := IDLE
var pedal := 0.0  # filtered demand for shift decisions
var load := 0.0  # filtered delivered drive demand (audio proxy)
var full_pedal_time := 0.0
var report := false
var report_time := 0.0


func _init(enable_report := false) -> void:
	report = enable_report


func reset() -> void:
	gear = 1
	target_gear = 1
	remaining = 0.0
	cooldown = 0.0
	rpm = IDLE
	pedal = 0.0
	load = 0.0
	full_pedal_time = 0.0
	report_time = 0.0


func linked_rpm(speed: float, selected: int) -> float:
	var ratio: float = REVERSE_RATIO if selected < 0 else RATIOS[selected - 1]
	return absf(speed) * 1000.0 / ratio


func coupling() -> float:
	if remaining <= 0.0: return 1.0
	# A brief reduction in wheel torque, smooth at the ends. Shift midpoint
	# changes gear; the engaged ratio can never jump through multiple gears.
	var phase := clampf(1.0 - remaining / SHIFT_TIME, 0.0, 1.0)
	return lerpf(.18, 1.0, absf(cos(PI * phase)) ** 2)


func _choose(selected: int) -> void:
	gear = selected
	target_gear = selected
	remaining = 0.0
	cooldown = 0.0


# Enter the automatic at cruising speed without winding through first to fifth.
func join_drive(speed: float, current_rpm: float) -> void:
	var selected := -1 if speed < 0. else 1
	while selected > 0 and selected < RATIOS.size() and linked_rpm(speed, selected) >= 2250. and linked_rpm(speed, selected + 1) > 1250.:
		selected += 1
	_choose(selected)
	rpm = clampf(current_rpm, IDLE, REDLINE)


func _shift(selected: int) -> void:
	target_gear = selected
	remaining = SHIFT_TIME
	if report: print("POWERTRAIN_SHIFT ", JSON.stringify({from = gear, to = selected, rpm = rpm}))


func step(dt: float, speed: float, gas: float) -> void:
	if dt <= 0.0: return
	gas = clampf(gas, -1.0, 1.0)
	# Opposite pedal while moving is the brake, not a simultaneous selection
	# of the opposite drive direction. DriveFeel stops before changing sign.
	var demand := absf(gas) if speed * gas >= 0.0 else 0.0
	if speed == 0.0:
		var selected := -1 if gas < 0.0 or (gas == 0.0 and gear < 0) else 1
		if gear != selected or target_gear != selected: _choose(selected)
	elif speed < 0.0 and gear > 0: _choose(-1)
	elif speed > 0.0 and gear < 0: _choose(1)

	pedal = lerpf(pedal, demand, 1.0 - exp(-dt / .22))
	full_pedal_time = full_pedal_time + dt if demand > .85 else 0.0
	cooldown = maxf(0.0, cooldown - dt)
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - dt)
		if remaining <= SHIFT_TIME * .5: gear = target_gear
		if remaining <= 0.0: cooldown = SHIFT_LOCK
	elif gear > 0 and speed > .0001 and cooldown <= 0.0:
		# Later upshifts with load; lower threshold separated by hysteresis.
		# Sustained high throttle allows one kickdown at a time.
		var up := lerpf(2250.0, 4450.0, pow(pedal, 1.8))
		var down := lerpf(1150.0, 2050.0, pedal)
		if full_pedal_time > .45 and pedal > .80: down = 2700.0
		var linked := linked_rpm(speed, gear)
		if gear < RATIOS.size() and linked >= up and linked_rpm(speed, gear + 1) > 1250.0:
			_shift(gear + 1)
		elif gear > 1 and linked < down and linked_rpm(speed, gear - 1) < up - 250.0:
			_shift(gear - 1)

	# Torque converter approximation: a little throttle flare at walking
	# pace, gradually coupled to wheel speed. No free-rev/neutral control.
	var slip := 950.0 * demand * clampf(1.0 - absf(speed) / 4.5, 0.0, 1.0)
	var wanted := clampf(maxf(linked_rpm(speed, gear), IDLE + slip), IDLE, REDLINE)
	rpm = move_toward(rpm, wanted, (4600.0 if wanted > rpm else 5800.0) * dt)
	load = lerpf(load, demand * coupling(), 1.0 - exp(-dt / .10))
	if report:
		report_time += dt
		if report_time >= 1.0:
			print("POWERTRAIN ", JSON.stringify({speed_kmh = speed * 3.6, gear = gear, rpm = rpm,
				load = load, shifting = remaining > 0.0}))
			report_time = 0.0


func pull() -> float:
	# Positive available acceleration (before pedal, grade and resistance).
	var torque := lerpf(.65, 1.0, smoothstep(IDLE, 2000.0, rpm)) * (1.0 - .35 * smoothstep(4100.0, REDLINE, rpm))
	var available: float = 2.0 if gear < 0 else PULL[gear - 1]
	return available * torque * coupling()


func engine_brake(speed: float) -> float:
	# Lower gears retain more overrun drag; the converter decouples near rest.
	var strength := .85 if gear < 0 else lerpf(.95, .38, (gear - 1) / 4.0)
	return strength * clampf((linked_rpm(speed, gear) - 1050.0) / 2600.0, 0.0, 1.0) * smoothstep(.5, 3.0, absf(speed)) * coupling()


func drag(speed: float, rolling: float) -> float:
	# Small rolling term plus a quadratic resistance proxy.
	return .65 * rolling + .0009 * speed * speed


func gain_db(speed: float) -> float:
	# The existing combined engine/road loop: reduced gain on overrun,
	# stronger under load, bounded so it stays within the present mix.
	return -18.0 + 4.0 * clampf(absf(speed) / 12.0, 0.0, 1.0) + 2.0 * clampf((rpm - IDLE) / 4000.0, 0.0, 1.0) + 7.0 * load
