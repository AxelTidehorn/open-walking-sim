# The water of the nearest fountain (Gardens): drops thrown from its two bowls and its spout, worked out by the shader from the clock, as Smoke's puffs are.
# On from May to September. Experiment.
class_name Fountain
extends MultiMeshInstance3D

const RANGE := 180.0
const JETS := [[40, 26], [30, 14], [14, 10]]  # jets and drops in each: the lower bowl, the upper, the spout (fountain.gdshader has their throw)


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/fountain.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = qm
	multimesh.instance_count = JETS.reduce(func(n: int, j: Array) -> int: return n + j[0] * j[1], 0)
	var i := 0
	for kind in JETS.size(): for jet in JETS[kind][0]: for drop in JETS[kind][1]:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(float(jet) / JETS[kind][0], (drop + .6 * WorldGenerator._hash(jet, drop, kind)) / JETS[kind][1], kind, WorldGenerator._hash(jet, drop, kind + 3)))
		i += 1
	custom_aabb = AABB(Vector3(-5, 0, -5), Vector3(10, 7, 10))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


# at: the nearest fountain's foot (WorldView.fountain), INF if there is none; day of the year
func update(at: Vector3, cam: Vector3, day: int) -> void:
	visible = runs(day) and at.is_finite() and at.distance_to(cam) < RANGE
	if visible: position = at


static func runs(day: int) -> bool: return day >= 121 and day <= 273


static func sound(at: Vector3, q: Vector2, day: int) -> float:  # as WorldView.water_sound
	return .7 * pow(clampf(1.0 - (Vector2(at.x, at.z).distance_to(q) - 4.0) / 45.0, 0.0, 1.0), 2.0) if at.is_finite() and runs(day) else 0.0
