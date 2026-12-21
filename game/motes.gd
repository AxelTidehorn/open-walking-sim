# Dust and pollen in the sunlight: a cloud of small specks drifting round the camera that only light up in direct sun, most when you look towards it.
# A MultiMesh like Breath; the shader (shaders/motes.gdshader) does the placing, the drifting and the lighting. Experiment.
class_name Motes
extends MultiMeshInstance3D

const N := 90


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/motes.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = qm
	multimesh.instance_count = N
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # the shader puts the specks round the camera
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
