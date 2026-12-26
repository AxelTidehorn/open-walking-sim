# Pure camera experiment checks: deterministic synthetic road/body poses, no assets.
extends SceneTree
const View := preload("res://experiments/driver_view.gd")
const EYE := Vector3(.36, 1.18, -.28) # current Cabin.EYE
const LOOK := Basis(Vector3.UP, PI)
const DT := 1.0 / 60.0
var bad := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("FAIL ", what)


func angle(a: Basis, b: Basis) -> float:
	return View.separation(a.orthonormalized().get_rotation_quaternion(), b.orthonormalized().get_rotation_quaternion())


func frame(yaw: float, pitch: float, roll: float, origin := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(pitch, 0, roll)), origin)


func wave(dt: float, frequency: float, body_only: bool) -> Dictionary:
	var view := View.new()
	var old_sq := 0.0
	var new_sq := 0.0
	var old_rate_sq := 0.0
	var new_rate_sq := 0.0
	var correction := 0.0
	var eye_error := 0.0
	var old_prev := LOOK
	var new_prev := LOOK
	var n := 0
	# Discard the first two seconds of settling, then measure six seconds.
	for i in int(8.0 / dt):
		var time := i * dt
		var pitch := deg_to_rad(2.4) * sin(TAU * frequency * time)
		var roll := deg_to_rad(1.7) * cos(TAU * frequency * time)
		var road := frame(0.0, 0.0 if body_only else pitch, 0.0 if body_only else roll, Vector3(0, .02 * sin(time * 7.0), time * 10.0))
		var body := frame(0.0, pitch, roll, road.origin + Vector3(0, .004 * cos(time * 11.0), 0))
		var old := body * Transform3D(LOOK, EYE)
		var steady := view.pose(dt, 0.0, road, body, LOOK, EYE)
		eye_error = maxf(eye_error, old.origin.distance_to(steady.origin))
		correction = maxf(correction, angle(steady.basis, old.basis))
		if time >= 2.0:
			old_sq += angle(LOOK, old.basis) ** 2
			new_sq += angle(LOOK, steady.basis) ** 2
			old_rate_sq += (angle(old_prev, old.basis) / dt) ** 2
			new_rate_sq += (angle(new_prev, steady.basis) / dt) ** 2
			n += 1
		old_prev = old.basis
		new_prev = steady.basis
	return {body_only = body_only, hz = frequency, dt = dt, original_rms_deg = rad_to_deg(sqrt(old_sq / n)),
		steady_rms_deg = rad_to_deg(sqrt(new_sq / n)), original_rate_rms_deg_s = rad_to_deg(sqrt(old_rate_sq / n)),
		steady_rate_rms_deg_s = rad_to_deg(sqrt(new_rate_sq / n)), peak_correction_deg = rad_to_deg(correction),
		eye_error_m = eye_error}


func _initialize() -> void:
	var spring := wave(DT, 3.0, true)
	var bump := wave(DT, 3.0, false)
	var slope_wave := wave(DT, .25, false)
	var spring30 := wave(1.0/30, 3.0, true)
	var spring120 := wave(1.0/120, 3.0, true)
	check(spring.steady_rms_deg < spring.original_rms_deg * .30, "spring tilt attenuation")
	check(spring.steady_rate_rms_deg_s < spring.original_rate_rms_deg_s * .30, "spring angular speed attenuation")
	check(bump.steady_rms_deg < bump.original_rms_deg * .55, "fast road tilt attenuation")
	check(slope_wave.steady_rms_deg > slope_wave.original_rms_deg * .85, "retain slow grade")
	check(spring.eye_error_m < .00001 and bump.eye_error_m < .00001, "eye stays inside cabin")
	check(absf(spring30.steady_rms_deg - spring120.steady_rms_deg) < .02, "30/120 Hz spring response")
	for report in [spring, bump, slope_wave, spring30, spring120]:
		check(report.peak_correction_deg <= 5.05, "view correction stays bounded")

	var view := View.new()
	var hill := frame(1.0, deg_to_rad(-12.0), deg_to_rad(6.0), Vector3(4, 3, 10))
	var first := view.pose(DT, 1.0, hill, hill, LOOK, EYE)
	check(first.is_equal_approx(hill * Transform3D(LOOK, EYE)), "first frame on a slope exactly original")
	var flat := frame(1.0, 0.0, 0.0)
	var instant := view.pose(DT, 1.0, flat, flat, LOOK, EYE)
	check(angle(instant.basis, flat.basis * LOOK) <= deg_to_rad(5.05), "bound on sudden road grade")
	var settled := instant
	for i in 180: settled = view.pose(DT, 1.0, flat, flat, LOOK, EYE)
	check(angle(settled.basis, flat.basis * LOOK) < .001, "settles to new road")
	for i in 180: settled = view.pose(DT, 1.0, hill, hill, LOOK, EYE)
	check(angle(settled.basis, hill.basis * LOOK) < .001, "steady hill/bank is followed")

	# Large yaw changes, including wrap, cannot be delayed by tilt filtering.
	view.reset()
	for yaw in [0.0, 1.3, PI - .01, -PI + .01, -1.5]:
		var car := frame(yaw, .05, -.03)
		var got := view.pose(DT, yaw, car, car, LOOK, EYE)
		check(angle(got.basis, car.basis * LOOK) < .001, "heading follows instantly through wrap")
	# Composition of look incl. handheld photography drift is independent of smoothing.
	var car := frame(-1.5, .15, .12)
	var before := view.pose(0.0, -1.5, car, car, LOOK, EYE)
	var look := Basis.from_euler(Vector3(.24, PI + .8, -.008))
	var looked := view.pose(0.0, -1.5, car, car, look, EYE)
	check(angle(looked.basis, before.basis * LOOK.inverse() * look) < .001, "look/drift are immediate")
	var held := looked
	for i in 180: held = view.pose(0.0, -1.5, car, car, look, EYE)
	check(held.is_equal_approx(looked), "paused view has no continued settling")
	view.reset()
	check(view.pose(DT, 1.0, hill, hill, look, EYE).is_equal_approx(hill * Transform3D(look, EYE)), "reentry has no previous view memory")
	# Live report is time-based, ignores held frames and excludes heading/look.
	var live := View.new(true)
	var level := frame(0.0, 0.0, 0.0)
	live.pose(DT, 0, level, level, LOOK, EYE)
	for i in 180: live.pose(0.0, 0, level, level, LOOK, EYE)
	check(live.report_seconds == 0.0 and live.last_report.is_empty(), "held frames not reported")
	for i in 310:
		var yaw := float(i) * .05
		var r := frame(yaw, 0.0, 0.0)
		var b := frame(yaw, .03 * sin(i * DT * TAU * 3.0), 0.0)
		live.pose(DT, yaw, r, b, Basis(Vector3.UP, PI + sin(i * .05)), EYE)
	check(not live.last_report.is_empty(), "live report emitted")
	if not live.last_report.is_empty():
		check(live.last_report.view_rms_deg_s < live.last_report.body_rms_deg_s * .30, "live report excludes heading/look")
		check(live.last_report.max_correction_deg <= 5.01, "live report correction bound")
	live.reset()
	check(live.last_report.is_empty() and live.report_seconds == 0.0, "park/reset clears report")
	print("DRIVER_VIEW ", JSON.stringify({spring = spring, rough_road = bump, slow_grade = slope_wave,
		spring_30hz = spring30, spring_120hz = spring120, failures = bad}))
	quit(1 if bad else 0)
