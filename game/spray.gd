# What the traffic throws up (Experiment, 2026-12-22): exhaust at the tailpipe, and behind the wheels water off a wet road or
# powder off snow. One MultiMesh of small dithered puffs shared by the nearest vehicles; shaders/spray.gdshader works each puff out
# from its vehicle's place, heading and speed, so the CPU only moves the emitters.
class_name Spray
extends MultiMeshInstance3D

const CARS := 8
const EXHAUST := 10  # puffs of exhaust a vehicle
const WHEELS := 70  # of spray
const PUFFS := EXHAUST + WHEELS
const RANGE := 70.0


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/spray.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = qm
	multimesh.instance_count = CARS * PUFFS
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


# wet, snow: 0..1 on the road; cold: 0..1, how much of the exhaust condenses; hubs: traffic.gd's wheels per type, rear pair first
func update(cars: Array, cam: Vector3, wet: float, snow: float, cold: float, hubs: Dictionary) -> void:
	var near := cars.filter(func(c: Dictionary) -> bool: return c.pos.distance_to(Vector2(cam.x, cam.z)) < RANGE and not c.get("parked", false))
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_squared_to(Vector2(cam.x, cam.z)) < b.pos.distance_squared_to(Vector2(cam.x, cam.z)))
	visible = not near.is_empty()
	if not visible: return
	var m := multimesh.mesh.material as ShaderMaterial
	m.set_shader_parameter("snowy", 1.0 if snow > .3 else 0.0)
	# Pack only the puffs the shader draws. Keep i local to the vehicle so its exhaust stays the same when the road dries.
	var at := 0
	for n in mini(CARS, near.size()):
		var c: Dictionary = near[n]
		var speed: float = c.get("speed", 0.0)
		var spray := maxf(wet, snow) * smoothstep(3.0, 11.0, speed)
		var basis := Basis(Vector3.UP, c.yaw)
		var wheels: PackedVector3Array = hubs.get(c.type, PackedVector3Array())
		var tail := 2.1 if wheels.is_empty() else .8 - wheels[0].z  # the rear axle and its overhang
		var emitter := Transform3D(basis, Vector3(c.pos.x, c.node.global_position.y, c.pos.y) - basis.z * tail)
		for i in (PUFFS if spray >= .001 else EXHAUST):  # spray.gdshader collapses the wheels' puffs below .001
			var exhaust := i < EXHAUST
			var amount := .25 + .75 * cold if exhaust else spray
			multimesh.set_instance_transform(at, emitter)
			multimesh.set_instance_custom_data(at, Color((i + .5) / PUFFS, speed / 40.0, amount, 0.0 if exhaust else 1.0))
			at += 1
	multimesh.visible_instance_count = at
