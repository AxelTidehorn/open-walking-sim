# The player's own car (Experiment, D-035): it stands by a street near the start, one gets in, drives, parks and walks on. It is one of the traffic's
# cars (traffic.gd: the same model, springs, lamps, engine, dust and spray, and the others keep their distance), but moved from here by the keys.
# Only its inside is its own (world/cabin.gd), drawn while one sits in it.
# shortcut: other cars wait behind one left in their lane, for as long as it stands there; let them pass when that gets in the way.
extends RefCounted

const Cabin := preload("res://world/cabin.gd")
const DriveFeel := preload("res://experiments/drive_feel.gd")
const DriverView := preload("res://experiments/driver_view.gd")
const Powertrain := preload("res://experiments/powertrain.gd")
const DriveAudio := preload("res://experiments/drive_audio.gd")
const TYPE := "estate90"  # another type needs a cabin of its own measures
const PAINT := "#5a1e22"
const DOOR := Vector3(1.5, 0, 0)  # where one stands having got out
const REACH := 2.6  # metres from the car's middle within which one can get in
const TOP := 33.0  # m/s
const BACK := 4.0  # and in reverse
const FIELD := 5.0  # and on grass
const GRIP := 4.5  # m/s2 sideways: how tight it turns at speed
const LOCK := .19  # the tightest curve, 1/m
const RATIO := 13.0  # turns of the steering wheel to one of the front wheels
const IDLE := 850.0  # rpm
const GEARS := [7.0, 12.0, 18.0, 25.0, 36.0]  # m/s at 6000 rpm in each
const LOOK := 2.5  # radians one can turn one's head to either side
const NOWHERE := Vector2i(1 << 30, 1 << 30)

var c: Dictionary  # its entry in traffic.cars; c.parked: nobody in it, engine and lamps off
var world: WorldView
var traffic
var home := []  # [x, z, yaw] where it stands when a walk begins; [] a place with no room for it
var gas := 0.0  # the keys, -1..1: forward, and to the left
var turn := 0.0
var steer := 0.0
var box := {}  # the obstacle it is while parked
var cabin: Node3D
# Experiment #203: use the same car/world/traffic; default remains unchanged.
var powertrain = Powertrain.new("--drive-powertrain-report" in OS.get_cmdline_user_args()) if "--drive-powertrain=auto" in OS.get_cmdline_user_args() else null
# The automatic is an extension of the weighted dynamics, not just a sound effect.
var feel = DriveFeel.new() if powertrain != null or "--drive-feel=weighted" in OS.get_cmdline_user_args() else null
var gaze = DriverView.new("--drive-view-report" in OS.get_cmdline_user_args()) if "--drive-view=steady" in OS.get_cmdline_user_args() else null


func _init(world_: WorldView, traffic_) -> void:
	world = world_
	traffic = traffic_
	c = {type = TYPE, paint = PAINT, own = drive, parked = true, from = NOWHERE, to = NOWHERE, takes = {}, d = 0.0, speed = 0.0, pos = Vector2.ZERO, yaw = 0.0,
		curvature = 0.0, rpm = IDLE, spin = PackedFloat32Array([0, 0, 0, 0]), dirt = .3}
	home = _kerb(Vector2(world.spawn.x, world.spawn.y))
	if home.is_empty(): return
	traffic.enter(c)
	c.player.unit_size = 1.5  # one sits a metre from the engine
	c.player.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	if "--drive-audio=layered" in OS.get_cmdline_user_args(): enable_layered_audio()
	else: c.player.play()
	put(home)


func enable_layered_audio() -> void:
	# Player car only. Keep the existing player object for traffic, but
	# never play the old composite sound in parallel with the four layers.
	if c.has("drive_audio"): return
	c.player.stop()
	c.player.volume_db = DriveAudio.FLOOR_DB
	c.drive_audio = DriveAudio.new("--drive-audio-report" in OS.get_cmdline_user_args())
	c.audio_surface = "road"
	c.audio_load = 0.0
	c.node.add_child(c.drive_audio)


func put(at) -> void:  # parked at [x, z, yaw]: a saved walk's; anything else, or a place it cannot stand: where it starts from
	if home.is_empty(): return
	get_out()
	world.unblock(box)
	var ok: bool = at is Array and at.size() == 3 and at.all(func(v) -> bool: return (v is float or v is int) and is_finite(float(v)))
	if ok: ok = not _hits(Vector2(at[0], at[1]), at[2], INF)
	if not ok: at = home
	c.pos = Vector2(at[0], at[1])
	c.yaw = float(at[2])
	c.erase("road")
	c.erase("ride")
	c.erase("foot")
	_park()


func where() -> Array:  # shortcut: no level, so one parked under a bridge comes back on top of it; keep c.foot too if anybody parks there
	return [] if home.is_empty() else [c.pos.x, c.pos.y, c.yaw]


func near(p: Vector2) -> bool: return not home.is_empty() and p.distance_to(c.pos) < REACH


func driving() -> bool: return not c.parked


func get_in() -> void:
	if gaze: gaze.reset()
	world.unblock(box)
	c.parked = false
	if cabin == null:
		cabin = Cabin.new(world)
		var model := CarModels.model(TYPE, true)
		for part: Array in [["B", WorldGenerator.CARBODY], ["K", WorldGenerator.SOLID]]: cabin.body(model, part[0], part[1], traffic._colour(part[0], c, false))
		c.node.add_child(cabin)
	cabin.visible = true
	cabin.awake = 0.0
	cabin.moved = false


func get_out() -> void:
	if c.parked: return
	cabin.visible = false
	_park()


func _park() -> void:
	if c.has("drive_audio"): c.drive_audio.reset()
	if gaze: gaze.reset()
	c.parked = true
	c.speed = 0.0
	gas = 0.0
	turn = 0.0
	if feel:
		feel.reset()
		steer = 0.0
	if powertrain:
		powertrain.reset()
		c.rpm = powertrain.rpm
		c.gear = 0  # parked; no drive state persisted to saves
		c.engine_load = 0.0
		c.engine_gain_db = powertrain.gain_db(0.0)
	box = {x = c.pos.x, z = c.pos.y, r = c.yaw, hl = 2.25, hw = .9}
	world.block(box)
	traffic._pose(c, traffic.hubs[TYPE], 0, 0, 0)


func door() -> Vector2:
	var q := Vector3(c.pos.x, 0, c.pos.y) + Basis(Vector3.UP, c.yaw) * DOOR
	return Vector2(q.x, q.z)


func drive(dt: float) -> void:  # one frame, from Traffic.tick
	if c.parked: return
	c.foot = c.road.origin.y  # the level it is on: over or under a bridge
	var v: float = c.speed
	var grass := world.ground_kind(c.pos.x, c.pos.y) == "grass"
	var gravel := not grass and (feel != null or c.has("drive_audio")) and world.on_gravel(c.pos)
	if c.has("drive_audio"):
		c.audio_surface = "grass" if grass else "gravel" if gravel else "road"
		c.audio_load = absf(gas) if gas * v >= 0.0 else 0.0
	var bend := 0.0
	if feel:
		var surface := DriveFeel.GRASS if grass else DriveFeel.GRAVEL if gravel else DriveFeel.ROAD
		var next: Vector2 = feel.step(dt, v, gas, turn, c.road.basis.z.y, surface, powertrain)
		v = next.x
		bend = next.y
		steer = feel.steer
	else:
		var a := 0.0
		if gas > 0.0: a = gas * (7.0 if v < 0.0 else 3.4 * (1.0 - v / (FIELD if grass else TOP)))
		elif gas < 0.0: a = gas * (7.0 if v > 0.0 else 2.0 * (1.0 + v / BACK))
		if grass and absf(v) > FIELD: a -= signf(v) * 4.0
		if gas == 0.0: v = move_toward(v, 0.0, (.5 + .02 * absf(v)) * dt)  # it rolls to a stop, and stands: nobody has to hold the brake on a hill
		else: a -= 4.0 * c.road.basis.z.y  # uphill it is slower
		var on := v + a * dt
		v = 0.0 if v * on < 0.0 else on  # it stops before it goes the other way
		steer = move_toward(steer, turn, (1.6 if turn != 0.0 else 2.6) * dt)
		bend = steer * minf(LOCK, GRIP / maxf(v * v, .1))
	# the rear axle rolls straight on, and the car turns about it
	var rear: float = traffic.hubs[TYPE][0].z
	var yaw: float = c.yaw + v * bend * dt
	var pos: Vector2 = c.pos + Vector2(sin(c.yaw), cos(c.yaw)) * rear + Vector2(sin(yaw), cos(yaw)) * (v * dt - rear)
	if v != 0.0 and _hits(pos, yaw, c.foot) and not _hits(c.pos, c.yaw, c.foot): # already in something: let it out
		v = 0.0
		if feel: feel.acceleration = 0.0
	else:
		c.pos = pos
		c.yaw = yaw
	c.speed = v
	if powertrain:
		c.rpm = powertrain.rpm
		c.gear = powertrain.gear
		c.engine_load = powertrain.load
		c.engine_gain_db = powertrain.gain_db(v)
	else: c.rpm = move_toward(c.rpm, _revs(absf(v), gas != 0.0), 5000.0 * dt)


static func _revs(v: float, pulling: bool) -> float:  # shortcut: it changes gear by itself, earlier when it only rolls; give the player the lever if driving is to be more than getting there
	for g: float in GEARS: if 6000.0 * v / g < (3400.0 if pulling else 2600.0): return maxf(6000.0 * v / g, IDLE)
	return 6000.0 * v / GEARS[-1]


func sit(dt: float, cam: Camera3D, player: Dictionary, was: float, hour: float, rain: float, shake: Vector3, held := false) -> void:  # the driver's eyes, after the car has moved; was: its yaw before
	var ahead: float = c.yaw + PI
	player.yaw = ahead + clampf(wrapf(player.yaw + c.yaw - was - ahead, -PI, PI), -LOOK, LOOK)
	var look := Basis.from_euler(Vector3(player.pitch, player.yaw - c.yaw, 0) + shake)
	if gaze:
		# Only the gaze's tilt is filtered; the eye, car heading, cabin and
		# player's input / camera exposure drift use the original pose path.
		cam.transform = gaze.pose(0.0 if held else dt, c.yaw, c.road, c.node.transform, look, Cabin.EYE)
	else: cam.transform = c.node.transform * Transform3D(look, Cabin.EYE)
	player.x = cam.position.x
	player.z = cam.position.z
	var bend: float = feel.bend(c.speed) if feel else steer * minf(LOCK, GRIP / maxf(c.speed * c.speed, .1))
	cabin.tick(dt, atan(bend * 2.53) * RATIO, absf(c.speed) * 3.6, c.rpm, hour, rain)


func _hits(p: Vector2, yaw: float, foot: float) -> bool:  # would it stand in something there: a house, a fence, a post, another car, water, or off the map
	var f := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(f.y, -f.x)
	for along: float in [-1.95, -1.0, 0.0, 1.0, 1.95]:
		for across: float in [-.55, .55]:  # blocked() adds the walker's radius
			var q := p + f * along + side * across
			if not world.inside(q.x, q.y) or world.blocked(q.x, q.y, foot): return true
	for along: float in [-1.6, 1.6]:
		var q := p + f * along
		var w := world.near_water(q)
		if not w.is_empty() and w[0] < 0.0 and world.walk_height(q.x, q.y, foot) < w[1] + .1: return true
	for o in traffic.cars:
		if is_same(o, c): continue
		var rel: Vector2 = o.pos - p
		var half: float = o.get("half", 2.25)  # a bus or truck is longer
		if rel.length() > half + 2.6: continue
		var of := Vector2(sin(o.yaw), cos(o.yaw))
		for along: float in [-2.2, -1.1, 0.0, 1.1, 2.2]:
			for across: float in [-.85, .85]:
				var q: Vector2 = p + f * along + side * across - o.pos
				if absf(q.dot(of)) < half and absf(q.cross(of)) < .9: return true
	return false


func _kerb(near_: Vector2) -> Array:  # the nearest free place beside a street, on the right as one drives, clear of the lane, of other streets and of driveways
	var best := []
	var least := 120.0
	for k in traffic.nodes:
		var a: Vector2 = traffic.nodes[k].p
		for e in traffic.nodes[k].to:
			var b: Vector2 = traffic.nodes[e.k].p
			if e.cls == "service" or Geometry2D.get_closest_point_to_segment(near_, a, b).distance_to(near_) > least: continue
			var f := a.direction_to(b)
			var yaw := atan2(f.x, f.y)
			var off := maxf(e.w / 2.0 + .2, e.w / 4.0 + 1.8)
			for i in int(a.distance_to(b) / 3.0):
				var on := a + f * (1.5 + i * 3.0)
				var p := on + Vector2(-f.y, f.x) * off
				var d := p.distance_to(near_)
				if d < 8.0 or d > least or not _roomy(p, f, on, e.w) or _hits(p, yaw, INF): continue
				least = d
				best = [p.x, p.y, yaw]
	return best


func _roomy(p: Vector2, f: Vector2, on: Vector2, w: float) -> bool:
	var g: WorldGenerator = traffic.gen
	var side := Vector2(-f.y, f.x)
	for along: float in [-5.0, -2.2, 0.0, 2.2, 5.0]:
		var q := p + f * along
		if g._on_drive(q, 1.0) or absf(world.height(q.x, q.y) - world.height(on.x + f.x * along, on.y + f.y * along)) > .25: return false
		if g.in_street(q + side * 1.2, 0.0, true, false): return false  # another street's mouth, or a path
	return absf(world.height(p.x + side.x * .9, p.y + side.y * .9) - world.height(p.x - side.x * .9, p.y - side.y * .9)) < .2  # no ditch
