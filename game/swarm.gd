# Midges and mosquitoes: hovering swarms that stay put in the world, and a few round your head when they are thick.
# Like Snow, a MultiMesh whose positions the shader works out (shaders/swarm.gdshader); only the amount is set from here. Experiment.
class_name Swarm
extends MultiMeshInstance3D

const N := 2000


# 0..1: high summer, still, dry evenings and mornings; most in the fjäll (by latitude), in the south mostly near water
static func amount(day: int, hour: float, wind: float, rain: float, lat: float, water: float) -> float:
	var season := clampf(1.0 - absf(day - 195) / 45.0, 0.0, 1.0)
	var dusk := maxf(clampf(1.0 - absf(hour - 21.0) / 4.0, 0.0, 1.0), clampf(1.0 - absf(hour - 5.0) / 3.0, 0.0, 1.0))
	var still := clampf(1.0 - (wind - 2.0) / 5.0, 0.0, 1.0)
	var place := clampf((lat - 55.0) / 13.0 + .5 * water, 0.0, 1.0)  # Moheda (57 N) .15, Sälka (68 N) 1
	return season * (.45 + .55 * dusk) * still * (1.0 - rain) * place


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/swarm.gdshader")
	qm.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = qm
	multimesh.instance_count = N
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # the shader puts them round the camera
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func set_ground(y: float, near_water: float) -> void:
	var m := multimesh.mesh.material as ShaderMaterial
	m.set_shader_parameter("ground", y)
	m.set_shader_parameter("wet", near_water)


func set_amount(a: float) -> void:
	visible = a > .01
	(multimesh.mesh.material as ShaderMaterial).set_shader_parameter("amount", a)
