extends RefCounted
# A short walk replayed through the game's own input path (#63): main.gd feeds a fixture's segments to the walker as if keys were
# held, and this records the path, finds the first place it sticks, steps too high or misses a waypoint, and times the frames.
# Fixtures and commands: tests/routes/README.md. A test tool, not a framework: segments, waypoints, one step limit.

var r: Dictionary  # the fixture
var realtime := false  # false: the walk is simulated at 1/60 s a frame, so it is the same every run; true: the real frame time (timing)
var t := 0.0
var seg := -1
var trace := []  # one row a frame: [t, frame ms before clipping, x, z, ground y, heading, segment]
var events := []  # [t, key, x, z]
var fail = null  # the first failure: {kind, seg, t, at, heading, what}
var done := false
var wp := 0  # waypoints passed
var max_dy := 0.0  # largest change of ground height in one frame
var _last_y := NAN
var _anchor := Vector2.ZERO
var _anchor_t := 0.0
var _reanchor := true


func _init(fixture: Dictionary) -> void:
	r = fixture


func step(dt: float) -> Dictionary:  # this frame's input: {f, s, turn (radians, clockwise), keys pressed on entering a segment}
	t += dt
	var segs: Array = r.segments
	var t0 := 0.0
	var i := 0
	while i < segs.size() and t > t0 + float(segs[i].secs):
		t0 += float(segs[i].secs)
		i += 1
	if i >= segs.size():
		done = true
		return {f = 0.0, s = 0.0, turn = 0.0, keys = []}
	var S: Dictionary = segs[i]
	var keys: Array = []
	if i != seg:
		seg = i
		keys = S.get("keys", [])
		_reanchor = true
	return {f = float(S.get("f", 0)), s = float(S.get("s", 0)), turn = deg_to_rad(float(S.get("turn", 0))) * dt, keys = keys}


func record(frame_ms: float, p: Vector2, y: float, heading: float) -> void:  # after the walker has moved
	var S: Dictionary = r.segments[seg]
	trace.append([snappedf(t, .001), snappedf(frame_ms, .01), snappedf(p.x, .001), snappedf(p.y, .001), snappedf(y, .001), snappedf(heading, .1), seg])
	if not is_nan(_last_y):
		var dy := absf(y - _last_y)
		max_dy = maxf(max_dy, dy)
		if dy > float(r.get("expect", {}).get("max_dy", 1e9)): _fail("step", S, p, heading, "ground moved %.2f m in one frame" % dy)
	_last_y = y
	var through: Array = r.get("through", [])
	if wp < through.size() and p.distance_to(Vector2(through[wp][0], through[wp][1])) <= float(through[wp][2]): wp += 1
	if _reanchor:
		_anchor = p
		_anchor_t = t
		_reanchor = false
	elif t - _anchor_t >= 1.0:  # walking on, it must get somewhere each second; a segment with no input is a deliberate stop
		if absf(float(S.get("f", 0))) + absf(float(S.get("s", 0))) > 0 and p.distance_to(_anchor) < .15: _fail("stuck", S, p, heading, "moved %.2f m in 1 s" % p.distance_to(_anchor))
		_anchor = p
		_anchor_t = t


func _fail(kind: String, S: Dictionary, p: Vector2, heading: float, what: String) -> void:
	if fail == null: fail = {kind = kind, seg = S.get("name", str(seg)), t = snappedf(t, .01), at = [snappedf(p.x, .01), snappedf(p.y, .01)], heading = snappedf(heading, .1), what = what}


func finish() -> Dictionary:  # the result: ok, the first failure, the largest step, and frame times by segment
	var through: Array = r.get("through", [])
	if wp < through.size() and fail == null:
		var last: Array = trace[-1] if trace.size() else [0, 0, 0, 0, 0, 0, 0]
		fail = {kind = "missed", seg = "", t = snappedf(t, .01), at = [last[2], last[3]], heading = last[5], what = "waypoint %d of %d at %s" % [wp + 1, through.size(), str(through[wp])]}
	var phases := {}
	for row in trace:
		var n: String = r.segments[row[6]].get("name", str(row[6]))
		if not phases.has(n): phases[n] = []
		phases[n].append(row[1])
	for n in phases:
		var ms: Array = phases[n]
		ms.sort()
		var at := func(q: float) -> float: return ms[clampi(ceili(q * ms.size()) - 1, 0, ms.size() - 1)]
		phases[n] = {frames = ms.size(), median = at.call(.5), p95 = at.call(.95), p99 = at.call(.99), worst = ms[-1]}
	var want = r.get("expect", {}).get("fail")
	var ok: bool = fail == null if want == null else (fail != null and fail.kind == want and fail.seg == r.expect.get("seg", fail.seg))
	return {route = r.get("name", ""), ok = ok, fail = fail, expected_fail = want, max_dy = snappedf(max_dy, .001), waypoints = "%d/%d" % [wp, through.size()],
		end = trace[-1].slice(2, 6) if trace.size() else [], frames = trace.size(), mode = "realtime" if realtime else "fixed 1/60 s", phases = phases}
