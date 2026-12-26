# Experiment #203: stabilize gaze independently of the visible suspension.
# Input / car heading are never filtered; only the heading-local road/body tilt.
extends RefCounted

const ROAD_TAU := .18  # seconds: keep steady hills and banking, soften bumps
const BODY_SHARE := .24  # retain some sprung-body rotation
const MAX_CORRECTION := 5.0 * PI / 180.0  # stay close to the cabin's orientation

var road_tilt := Quaternion.IDENTITY
var initialized := false
# Optional real-route comparison on the same body pose. No location or input log.
var report_enabled := false
var previous_body := Quaternion.IDENTITY
var previous_view := Quaternion.IDENTITY
var report_seconds := 0.0
var body_rate_sq := 0.0
var view_rate_sq := 0.0
var max_correction := 0.0
var last_report := {}


func _init(enable_report := false) -> void:
	report_enabled = enable_report


func reset() -> void:
	road_tilt = Quaternion.IDENTITY
	initialized = false
	report_seconds = 0.0
	body_rate_sq = 0.0
	view_rate_sq = 0.0
	max_correction = 0.0
	last_report = {}


static func separation(a: Quaternion, b: Quaternion) -> float:
	# q and -q represent the same orientation.
	# Relative quaternion vector is accurate even when very near identity.
	var q := a.inverse() * b
	return 2.0 * atan2(Vector3(q.x, q.y, q.z).length(), absf(q.w))


func pose(dt: float, yaw: float, road: Transform3D, body: Transform3D, look: Basis, eye: Vector3) -> Transform3D:
	var heading := Basis(Vector3.UP, yaw)
	var inverse := heading.transposed()
	var road_local := (inverse * road.basis).orthonormalized().get_rotation_quaternion()
	var body_local := (inverse * body.basis).orthonormalized().get_rotation_quaternion()
	# First frame is exactly the original car view, even on a steep hill.
	if not initialized:
		road_tilt = body_local
		initialized = true
		if report_enabled:
			previous_body = body_local
			previous_view = body_local
		return body * Transform3D(look, eye)
	if dt > 0.0:
		road_tilt = road_tilt.slerp(road_local, 1.0 - exp(-dt / ROAD_TAU)).normalized()
	var target := road_tilt.slerp(body_local, BODY_SHARE).normalized()
	var offset := separation(body_local, target)
	if offset > MAX_CORRECTION:
		target = body_local.slerp(target, MAX_CORRECTION / offset).normalized()
	if report_enabled and dt > 0.0: _record(dt, body_local, target)
	# The eye remains physically attached to the seat (including heave).
	# The steering wheel, mirrors and windshield remain on the actual body.
	# Compose the original free-look/photographic drift immediately, afterwards.
	return Transform3D(heading * Basis(target) * look, body * eye)


# Time-weighted angular-rate RMS for matching road/body poses. Subtracts
# car heading and excludes free look / exposure drift; not a comfort score.
func _record(dt: float, body: Quaternion, view: Quaternion) -> void:
	body_rate_sq += (separation(previous_body, body) / dt) ** 2 * dt
	view_rate_sq += (separation(previous_view, view) / dt) ** 2 * dt
	max_correction = maxf(max_correction, separation(body, view))
	report_seconds += dt
	previous_body = body
	previous_view = view
	if report_seconds < 5.0: return
	last_report = {seconds = report_seconds, body_rms_deg_s = rad_to_deg(sqrt(body_rate_sq / report_seconds)),
		view_rms_deg_s = rad_to_deg(sqrt(view_rate_sq / report_seconds)), max_correction_deg = rad_to_deg(max_correction)}
	print("DRIVER_VIEW_LIVE ", JSON.stringify(last_report))
	report_seconds = 0.0
	body_rate_sq = 0.0
	view_rate_sq = 0.0
	max_correction = 0.0
