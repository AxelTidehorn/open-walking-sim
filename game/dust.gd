# The dust a vehicle leaves behind it on a dry gravel road (Experiment, build 55): puffs that stay where they were stirred up, widen, drift with the wind and
# settle. One MultiMesh used as a ring; shaders/dust.gdshader works each puff out from its birth, so the CPU only lays new ones and takes away the old.
class_name Dust
extends MultiMeshInstance3D

const PUFFS := 480
const LIFE := 9.0  # seconds
const STEP := 1.1  # metres between puffs
const RANGE := 170.0
const WRAP := 64.0  # the clock starts over: Compatibility keeps an instance's data as 16-bit floats

var now := 0.0
var born := PackedFloat64Array()  # per puff, by the clock that does not start over; -INF for none
var next := 0


func _init() -> void:
	var qm := QuadMesh.new()
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/dust.gdshader")
	qm.material.set_shader_parameter("life", LIFE)
	qm.material.set_shader_parameter("wrap", WRAP)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = qm
	multimesh.instance_count = PUFFS
	born.resize(PUFFS)
	born.fill(-INF)
	for i in PUFFS: multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func alive() -> int: return Array(born).filter(func(b: float) -> bool: return b > -INF).size()


# dry: 0..1, how easily the road gives up its dust; ground: what knows on_gravel (WorldView); hubs: traffic.gd's wheels per type, rear pair first
func tick(dt: float, cars: Array, cam: Vector3, dry: float, ground: Object, hubs: Dictionary) -> void:
	now += dt
	var any := false
	for i in PUFFS:
		if now - born[i] > LIFE and born[i] > -INF:
			born[i] = -INF
			multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
		any = any or born[i] > -INF
	if dt > 0.0 and dry > .02:
		for c in cars:
			if c.speed < 3.0 or c.pos.distance_to(Vector2(cam.x, cam.z)) > RANGE or not ground.on_gravel(c.pos): continue
			c.dust = c.get("dust", 0.0) + c.speed * dt
			var wheels: PackedVector3Array = hubs.get(c.type, PackedVector3Array())
			var basis := Basis(Vector3.UP, c.yaw)
			while c.dust > STEP:
				c.dust -= STEP
				var at := Vector3(c.pos.x, c.node.position.y, c.pos.y) + basis * Vector3(.6 if next % 2 else -.6, 0, (wheels[0].z if wheels.size() else -1.3) - c.dust)
				multimesh.set_instance_transform(next, Transform3D(basis, at))
				multimesh.set_instance_custom_data(next, Color(fposmod(now, WRAP), WorldGenerator._hash(at.x, at.z, 130), dry * smoothstep(2.0, 9.0, c.speed), c.speed / 40.0))
				born[next] = now
				next = (next + 1) % PUFFS
				any = true
	visible = any
	if any: (multimesh.mesh.material as ShaderMaterial).set_shader_parameter("now", fposmod(now, WRAP))
