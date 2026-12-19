# Ducks on the water (Experiment): the generator's mallards (WorldGenerator._ducks), swimming and taking off. Plain surroundings: nothing
# counts or lists them. Each swims slow, uneven loops round its spot on still water, or faces upstream and sways across a current. Come
# within FLUSH of one and its group takes off, one after another: wings beating, away from you and climbing, out of sight in ~15 s.
# They are back on their spots once you have been BACK away for a while. Gone while the water is frozen. One MultiMesh per part
# (body, head, the two wings), drawn by the world's shader with instance colours like the parked cars.
extends Node3D

const FLUSH := 12.0  # m: closer than this and they fly
const BACK := 100.0  # m: they come back once you are this far from their spot, after RETURN s
const RETURN := 90.0
const FLAP := 6.0  # wing beats a second

var ducks := []  # {spot, y, r, male, group, u (upstream, 0 if still), k (how much current), state 0 swim / 1 fly / 2 gone, t, pos, vel, heading}
var parts := {}  # name -> MultiMesh
var clock := 0.0
var ground := Callable()  # the ground's height at x, z (the generator's): a flying duck keeps over it


static func meshes() -> Dictionary:  # facing +z, ~0.5 m long; a wing's hinge at its origin, spread along +x
	var ico := MeshKit.icosphere(true)
	var blob := func(x: float, y: float, z: float, sx: float, sy: float, sz: float) -> PackedVector3Array: return MeshKit.xf(ico, Transform3D(Basis.from_scale(Vector3(sx, sy, sz)), Vector3(x, y, z)))
	var body: PackedVector3Array = blob.call(0, .07, 0, .13, .09, .24) + blob.call(0, .1, -.21, .06, .05, .08)  # and the tail
	var head: PackedVector3Array = blob.call(0, .25, .17, .06, .065, .07) + blob.call(0, .235, .25, .028, .014, .05) + MeshKit.bar(Vector3(0, .1, .12), Vector3(0, .24, .16), .045)  # head, bill, neck
	return {body = body, head = head, wing_r = MeshKit.box(0, .34, -.008, .008, -.09, .07), wing_l = MeshKit.box(-.34, 0, -.008, .008, -.09, .07)}


func _init(world: WorldView = null, list := []) -> void:
	var flow: Array = world.gen.terrain.flow_segs(Vector2.ZERO) if world else []
	for d in list:
		var spot := Vector2(d[0], d[1])
		var u := Vector2.ZERO
		var k := 0.0
		for sg in flow:  # in a river or stream: its current here
			var c := Geometry2D.get_closest_point_to_segment(spot, sg[0], sg[1])
			if c.distance_to(spot) < sg[2] + 2.0:
				u = (sg[0] - sg[1]).normalized()
				k = smoothstep(.05, .2, sg[3])
				break
		ducks.append({spot = spot, y = d[2], r = d[3], male = d[4], group = d[5], u = u, k = k, state = 0, t = 0.0, pos = Vector3(spot.x, d[2], spot.y), vel = Vector3.ZERO, heading = Vector2(0, 1)})
	if world == null or ducks.is_empty(): return
	ground = world.gen.height
	var m := meshes()
	var mat := world.material(WorldGenerator.SOLID, true, false)
	for name in ["body", "head", "wing_l", "wing_r"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = world._mesh(Mesh.PRIMITIVE_TRIANGLES, m[name], PackedColorArray())
		mm.instance_count = ducks.size()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # they swim and fly off: no tight box
		add_child(mi)
		parts[name] = mm
		for i in ducks.size():  # duck, drake: brown, or grey with a green head; the wings brown or grey-brown
			var dk: Dictionary = ducks[i]
			var col: String = {body = ["#5a4e40", "#827d72"], head = ["#5a4e40", "#1f3d27"]}.get(name, ["#4c4236", "#5e584e"])[int(dk.male)]
			mm.set_instance_custom_data(i, Color(col))
	world.root.add_child(self)


static func swim_at(spot: Vector2, r: float, t: float, u: Vector2, k: float) -> Vector2:  # a duck's place: slow uneven loops (~0.15 m/s), or a sway across the current
	var ph := WorldGenerator._hash(spot.x, spot.y, 91) * TAU
	var a := (-.15 if WorldGenerator._hash(spot.x, spot.y, 92) < .5 else .15) * t / r + ph
	var still := r * (.65 + .35 * sin(.43 * a + ph)) * Vector2(cos(a), sin(a))
	var n := Vector2(u.y, -u.x)
	return spot + still.lerp(n * r * sin(.05 * t + ph) + u * r * .4 * sin(.031 * t + 2 * ph), k)


func tick(dt: float, cam: Vector3, frozen: bool) -> void:
	clock += dt
	var me := Vector2(cam.x, cam.z)
	for d in ducks:
		if d.state == 0 and not frozen and Vector2(d.pos.x, d.pos.z).distance_to(me) < FLUSH:
			for o in ducks:  # the whole group goes, one after another
				if o.group == d.group and o.state == 0:
					o.state = 1
					o.t = -WorldGenerator._hash(o.spot.x, o.spot.y, 93) * .8
					var away: Vector2 = (Vector2(o.pos.x, o.pos.z) - me).normalized().rotated((WorldGenerator._hash(o.spot.x, o.spot.y, 94) - .5) * .9)
					o.heading = away
	for i in ducks.size():
		var d: Dictionary = ducks[i]
		var flap := 0.0
		var fold := 1.0
		var pitch := 0.0
		match d.state:
			0:
				var p := swim_at(d.spot, d.r, clock, d.u, d.k)
				var h: Vector2 = swim_at(d.spot, d.r, clock + 1.0, d.u, d.k) - p + d.u * .15 * d.k
				if h.length() > 1e-4: d.heading = h.normalized()
				d.pos = Vector3(p.x, d.y + .006 * sin(clock * 1.7 + i), p.y)
			1:
				d.t += dt
				if d.t > 0.0:  # running on the water, then up: faster and higher
					var sp := minf(2.0 + 5.0 * d.t, 14.0)
					d.pos += Vector3(d.heading.x * sp, minf(1.0 + 3.0 * d.t, 4.0) * float(d.t > .3), d.heading.y * sp) * dt
					if ground.is_valid() and d.t > .6: d.pos.y = maxf(d.pos.y, ground.call(d.pos.x, d.pos.z) + 1.5 * smoothstep(.6, 1.5, d.t))
					fold = 0.0
					flap = sin(d.t * FLAP * TAU) * .95
					pitch = -.35 * smoothstep(0.0, .6, d.t) * (1.0 - smoothstep(2.0, 4.0, d.t))
				if d.t > 15.0:
					d.state = 2
					d.t = 0.0
			2:
				d.t += dt
				if d.t > RETURN and d.spot.distance_to(me) > BACK: d.state = 0
		var gone: bool = d.state == 2 or frozen
		var yaw := atan2(d.heading.x, d.heading.y)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis.from_scale(Vector3.ONE * (0.0001 if gone else 1.0))
		if parts.is_empty(): continue  # tests: no world
		parts.body.set_instance_transform(i, Transform3D(b, d.pos))
		parts.head.set_instance_transform(i, Transform3D(b, d.pos))
		for side in [1.0, -1.0]:  # folded back along the body when swimming, beating when flying
			var hinge: Vector3 = d.pos + b * Vector3(.07 * side, .12, .04)
			var w := b * Basis(Vector3.UP, side * fold * 1.45) * Basis(Vector3.BACK, side * (flap - .25 * fold))
			parts["wing_r" if side > 0 else "wing_l"].set_instance_transform(i, Transform3D(w, hinge))
