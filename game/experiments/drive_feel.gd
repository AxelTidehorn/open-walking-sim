# Experiment #203: player-car longitudinal response and limited lateral
# acceleration. Pure, no nodes or clock; existing Car owns position/collision.
# This is a kinematic candidate, not a RigidBody or a measured tire model.
extends RefCounted

const TOP := 33.0
const BACK := 4.0
const FIELD := 5.0
const LOCK := .19
# [lateral acceleration, braking acceleration, rolling decel] in m/s².
# Candidate comfort targets, not measurements of the depicted car.
const ROAD := Vector3(10.9, 6.0, .5)
const GRAVEL := Vector3(7.0, 4.4, .75)
const GRASS := Vector3(4.6, 3.2, 1.15)
const SCRUB := 5.0  # m/s² the front tyres take off the speed at full lock
const RESPONSE := 12.0  # m/s³ at throttle onset, 0 to full pull in ~0.3 s
const BRAKE_RESPONSE := 24.0
const RELEASE_RESPONSE := 18.0
const SURFACE_RESPONSE := 8.0  # blend limits at boundaries, per second

var acceleration := 0.0
var steer := 0.0
var limits := ROAD


func reset(surface := ROAD) -> void:
	acceleration = 0.0
	steer = 0.0
	limits = surface


# x: signed next speed (m/s), y: steering curvature (1/m). grade is the
# road's forward-axis vertical component (positive uphill in forward gear).
func step(dt: float, speed: float, gas: float, turn: float, grade: float, surface: Vector3, engine = null) -> Vector2:
	if dt <= 0.0: return Vector2(speed, bend(speed))
	# Keep control integration bounded even when a caller has an uneven frame.
	var count := maxi(1, ceili(dt * 120.0))
	var h := dt / count
	var v := speed
	gas = clampf(gas, -1.0, 1.0)
	turn = clampf(turn, -1.0, 1.0)
	for i in count:
		limits = limits.lerp(surface, 1.0 - exp(-SURFACE_RESPONSE * h))
		steer = move_toward(steer, turn, steer_rate(v, turn != 0.0) * h)
		var braking := gas * v < 0.0
		if engine: engine.step(h, v, gas)
		var goal := 0.0
		if braking:
			# Faster response than throttle, so braking passes through
			# zero pull quickly but doesn't jump at the first key press.
			goal = gas * limits.y
		elif gas == 0.0:
			goal = -signf(v) * (limits.z + .02 * absf(v))
			if engine and v != 0.0:
				goal = -signf(v) * (engine.drag(v, limits.z) + engine.engine_brake(v)) - 4.0 * grade
			if v == 0.0: acceleration = 0.0
		else:
			var top := FIELD if surface == GRASS else TOP
			var target_speed := top if gas > 0.0 else BACK
			var pull := 3.4 if gas > 0.0 else 2.0
			# A held pedal cannot cause an unintended rollback on a slope.
			goal = signf(gas) * maxf(0.0, absf(gas) * pull * (1.0 - absf(v) / target_speed) - 4.0 * grade * signf(gas))
			if engine:
				var limiter := clampf(1.0 - absf(v) / target_speed, 0.0, 1.0) if surface == GRASS or gas < 0.0 else 1.0 - smoothstep(26.0, TOP, absf(v))
				var net: float = absf(gas) * engine.pull() * limiter - engine.drag(v, limits.z) - 4.0 * grade * signf(gas)
				goal = signf(gas) * (maxf(0.0, net) if v == 0.0 else net)
			if surface == GRASS and absf(v) > FIELD:
				goal = -signf(v) * minf(limits.y, (absf(v) - FIELD) * 2.0)
		var response := BRAKE_RESPONSE if braking else RELEASE_RESPONSE if gas == 0.0 else RESPONSE
		acceleration = move_toward(acceleration, goal, response * h)
		# Reserve some lateral grip for steering while braking. Sharing
		# the budget means a turn costs stopping force, not all steering.
		var reserve := minf(limits.x * .60, absf(steer) * LOCK * v * v) / maxf(limits.x, .01) if braking else 0.0
		var longitudinal := limits.y * sqrt(1.0 - reserve * reserve)
		acceleration = clampf(acceleration, -longitudinal, longitudinal)
		var next := clampf(v + acceleration * h, -BACK, TOP)
		if (v * next < 0.0) or (v == 0.0 and gas * next <= 0.0):
			next = 0.0
			acceleration = 0.0
		# Release/negative input stops here, not infinitesimally beyond zero.
		if braking and is_zero_approx(next):
			acceleration = 0.0
			return Vector2(0.0, bend(0.0))
		v = next
	return Vector2(v, bend(v))


# All three modes use the same response, including the wheel in the cabin.
# Keep the old 4.5 m/s² road limit for small corrections, then progressively
# allow tighter bends. Both curves meet at mechanical lock when parking.
static func curvature(input: float, speed: float, lateral: float = ROAD.x) -> float:
	var limit := lateral / maxf(speed * speed, .1)
	var fine := minf(LOCK, 4.5 / ROAD.x * limit)
	return input * lerpf(fine, minf(LOCK, limit), smoothstep(.25, 1., absf(input)))


static func steer_rate(speed: float, turning := true) -> float: return lerpf(3.2, 2.4 if turning else 2.8, smoothstep(13.0, 25.0, absf(speed)))  # full lock in .3 s in town, .4 on the open road


static func scrub(input: float, speed: float) -> float:  # the wheel turned further than the tyres hold slows the car, so the bend tightens
	return SCRUB * smoothstep(.6, 1.0, absf(input)) if curvature(absf(input), speed) < LOCK * absf(input) * .999 else 0.0


func bend(speed: float) -> float:
	# Leave lateral acceleration in reserve when loading the longitudinal
	# axis. No lateral-slip state; this limits steering, not tire friction.
	var load := minf(absf(acceleration) / maxf(limits.y, .01), 1.0)
	var available := limits.x * sqrt(maxf(0.0, 1.0 - load * load))
	return curvature(steer, speed, available)
