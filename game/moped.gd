# Moheda's 1189. Shares the car's kerb search, parking save format and interaction.
extends "res://car.gd"

const Model := preload("res://world/flakmoped.gd")
const LIMIT := 30.0 / 3.6
var motor: AudioStreamPlayer3D


func _init(w: WorldView, t) -> void:
	world = w
	traffic = t
	c = {own = true, parked = true, from = NOWHERE, to = NOWHERE, pos = Vector2.ZERO,
		yaw = 0.0, speed = 0.0, half = 1.1, ext = -1.15, rpm = 1200.0}
	home = _kerb(Vector2(world.spawn.x, world.spawn.y))
	if home.is_empty(): return
	motor = AudioStreamPlayer3D.new()
	c.node = Model.new(world)
	world.root.add_child(c.node)
	traffic.moped = c
	motor.stream = _two_stroke()
	motor.position = Vector3(0, .28, -.28)
	c.node.add_child(motor)
	put(home)


func get_in() -> void:
	world.unblock(box)
	c.parked = false
	motor.volume_db = -20
	motor.play()


func get_out() -> void:
	if not c.parked: _park()


func _park() -> void:
	motor.stop()
	c.parked = true
	c.speed = 0.0
	c.rpm = 1200.0
	gas = 0.0
	turn = 0.0
	steer = 0.0
	box = {x = c.pos.x, z = c.pos.y, r = c.yaw, hl = 1.1, hw = .49}
	world.block(box)
	_pose(0.0, 0.0)


func door() -> Vector2:
	return c.pos + Vector2(cos(c.yaw), -sin(c.yaw)) - Vector2(sin(c.yaw), cos(c.yaw)) * .45


func tick(dt: float, mute: bool) -> void:
	if c.parked: return
	motor.stream_paused = mute
	while dt > 0.0:
		var step := minf(dt, .03)
		drive(step)
		dt -= step


func drive(dt: float) -> void:
	var v: float = c.speed
	var grass := world.ground_kind(c.pos.x, c.pos.y) == "grass"
	var target := gas * ((3.0 if grass else LIMIT) if gas > 0 else .85)
	var rate := 4.2 if gas * v < 0 else .65 if gas == 0 else 1.55
	if grass and v > 3.0: rate = 2.5
	if gas > 0 and v >= 0: rate = maxf(.35, rate - 5.0 * c.node.basis.z.y)
	v = move_toward(v, target, rate * dt)
	steer = move_toward(steer, turn, dt * 2.6)
	var angle := steer * .55 / (1.0 + .095 * v * v)
	var bend := tan(angle) / Model.BASE
	var yaw: float = c.yaw + v * bend * dt
	# Roll along the rear wheel's tangent. The deck stays fixed to the frame.
	var pos: Vector2 = c.pos - Vector2(sin(c.yaw), cos(c.yaw)) * Model.REAR + Vector2(sin(yaw), cos(yaw)) * (Model.REAR + v * dt)
	if v != 0 and _hits(pos, yaw, c.foot) and not _hits(c.pos, c.yaw, c.foot):
		v = 0
	else:
		c.pos = pos
		c.yaw = yaw
	c.speed = v
	_pose(v * dt, bend)
	# Automatic shifts in place of the original twist selector.
	var ratio := 1600.0 if v < 3.0 else 920.0 if v < 5.3 else 620.0
	c.rpm = move_toward(c.rpm, maxf(1200, v * ratio), 6800 * dt)
	motor.pitch_scale = c.rpm / 2400.0
	motor.volume_db = -17 if gas > 0 else -23


func _pose(distance: float, bend: float) -> void:
	var basis := Basis(Vector3.UP, c.yaw)
	var p := Vector3(c.pos.x, 0, c.pos.y)
	var heights := PackedFloat32Array()
	for hub: Vector3 in Model.HUBS:
		var q := p + basis * hub
		heights.append(world.walk_height(q.x, q.z, c.get("foot", INF)) + traffic.ROAD_HEIGHT)
	var grade := ((heights[1] + heights[2]) * .5 - heights[0]) / Model.BASE
	var bank := (heights[2] - heights[1]) / (2 * Model.TRACK_HALF)
	p.y = heights[0] + grade * Model.REAR
	c.foot = p.y
	c.node.transform = Transform3D(basis * Basis(Vector3.RIGHT, -atan(grade)) * Basis(Vector3.BACK, atan(bank)), p)
	c.node.roll(distance, bend)


func _hits(p: Vector2, yaw: float, foot: float) -> bool:
	var f := Vector2(sin(yaw), cos(yaw))
	var side := Vector2(f.y, -f.x)
	for along: float in [-.73, -.22, .28, .8]:
		var centre := p + f * along
		for across: float in [-.2, .2]:
			var q := centre + side * across
			if not world.inside(q.x, q.y) or world.blocked(q.x, q.y, foot): return true
		var water := world.near_water(centre)
		if water and water[0] < 0 and world.walk_height(centre.x, centre.y, foot) < water[1] + .1: return true
	for o in traffic.cars:
		var rel: Vector2 = o.pos - p
		var half: float = o.get("half", 2.25)
		if rel.length() > half + 2.1: continue
		var dir := Vector2(sin(o.yaw), cos(o.yaw))
		for along: float in [-.95, 0, 1.05]:
			var d := rel - f * along
			if absf(d.dot(dir)) < half + .2 and absf(d.cross(dir)) < 1.4: return true
	return false


func sit(_dt: float, cam: Camera3D, player: Dictionary, was: float, _hour: float, _rain: float, shake: Vector3) -> void:
	var look := clampf(wrapf(player.yaw - was - PI, -PI, PI), -LOOK, LOOK)
	player.yaw = c.yaw + PI + look
	cam.transform = c.node.transform * Transform3D(Basis.from_euler(Vector3(player.pitch, PI + look, 0) + shake), Vector3(0, 1.48, -.51))
	player.x = cam.position.x
	player.z = cam.position.z


static func _two_stroke() -> AudioStreamWAV:
	# Eight firing pulses, slightly different each turn, at 2400 rpm.
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 24000
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 4800
	var data := PackedByteArray()
	data.resize(wav.loop_end * 2)
	for i in wav.loop_end:
		var phase := TAU * (i % 600) / 600.0
		var pulse := sin(phase) * .22 + exp(-phase * .65) * (.55 * sin(phase * 5) + .28 * sin(phase * 13))
		data.encode_s16(i * 2, int(30000 * pulse * (.9 + .1 * sin(TAU * i / wav.loop_end))))
	wav.data = data
	return wav
