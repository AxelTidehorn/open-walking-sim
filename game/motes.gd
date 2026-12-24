# Dust and pollen in the sunlight: a cloud of small specks drifting round the camera that only light up in direct sun, most when you look towards it.
# A MultiMesh like Smoke; the shader (shaders/motes.gdshader) does the placing, the drifting and the lighting. Experiment.
class_name Motes
extends MultiMeshInstance3D

const N := 90
const THICK := 260  # on a hot dusty day, or as ice crystals in hard cold


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/motes.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = qm
	multimesh.instance_count = THICK
	multimesh.visible_instance_count = N
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # the shader puts the specks round the camera
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_air(dusty: float, bitter: float) -> void:  # 0..1 each (Atmosphere)
	multimesh.visible_instance_count = roundi(lerpf(N, THICK, maxf(dusty, bitter)))
	(multimesh.mesh.material as ShaderMaterial).set_shader_parameter("ice", bitter)
