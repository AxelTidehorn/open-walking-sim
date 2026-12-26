class_name Walker
extends RefCounted
# How the walker moves: speed with a little inertia, no faster on the diagonal, slower uphill, backwards and sideways, three stances
# (standing, crouching, lying: eye height and pace follow) and a gentle sway of the eye with each step. main.gd feeds it the keys.

const EYE: Array[float] = [1.65, 1.05, .32]  # eye height above the ground per stance
const PACE: Array[float] = [1.0, .5, .2]  # share of the walking speed per stance
const WALK := 2.2
const RUN := 6.0

# Per-instance tuning for controlled experiments. Defaults reproduce the game.
var walk_speed := WALK
var run_speed := RUN
var acceleration := 14.0
var braking := 18.0
var sway_scale := 1.0

var stance := 0  # 0 standing, 1 crouching, 2 lying
var vel := Vector2.ZERO  # world metres per second
var eye := EYE[0]
var phase := 0.0
var bob := 0.0  # how much of the sway shows, 0..1.5

func toggle_crouch() -> void: stance = 0 if stance > 0 else 1
func toggle_lie() -> void: stance = 1 if stance == 2 else 2

# input: x right, y forward (-1..1 each); yaw: the heading; slope: height gain per metre along the intended direction (+ uphill).
# Returns the step in metres for this frame.
func step(dt: float, input: Vector2, run: bool, yaw: float, slope: float) -> Vector2:
	if input.length() > 1.0: input = input.normalized()  # the diagonal is no longer faster
	var pace: float = (run_speed if run and stance == 0 else walk_speed) * PACE[stance]
	var want: Vector2 = Vector2(input.x * .85, input.y * (1.0 if input.y > 0 else .65)) * pace  # sideways and backwards a little slower
	want *= clampf(1.0 - maxf(slope, 0.0) * .9 + maxf(-slope, 0.0) * .25, .45, 1.15)
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var target: Vector2 = fwd * want.y + right * want.x
	vel = vel.move_toward(target, (acceleration if target.length() > vel.length() else braking) * dt)  # a quick start, a slightly longer stop
	var stride := 2.6 + 2.0 * smoothstep(walk_speed, run_speed, vel.length())  # metres per full cycle (two steps): about 1.7 steps a second walking, 2.6 running
	phase = fposmod(phase + vel.length() * dt / stride, 1.0)
	bob = move_toward(bob, clampf(vel.length() / walk_speed, 0.0, 1.5) * (1.0 if stance < 2 else .35), 4.0 * dt)
	eye = lerpf(eye, EYE[stance], 1.0 - exp(-8.0 * dt))
	return vel * dt

# the eye's offset from its place: (sideways, up, roll) in metres/radians; zero when the camera is at the eyepiece
func sway(eyepiece: float) -> Vector3:
	var k := bob * (1.0 - eyepiece) * sway_scale
	var a := phase * TAU
	return Vector3(sin(a) * .003 * k, -sin(a) * sin(a) * .012 * k, 0.0)  # barely there: a larger sway and any roll read as drunk

func stop() -> void: vel = Vector2.ZERO
