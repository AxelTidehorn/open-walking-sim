# Your breath in the cold: a few small puffs in front of the camera now and then, from the same cold the chimneys smoke in (smoke.gd heat).
# A MultiMesh like Smoke; the shader (shaders/breath.gdshader) places the puffs from the camera and the clock. Not in photo mode. Experiment.
class_name Breath
extends MultiMeshInstance3D

const N := 10


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/breath.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = qm
	multimesh.instance_count = N
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # the shader puts the puffs in front of the camera
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


# cold: 0..1; effort: 0..1 (walking fast breathes deeper and more often, in the shader); wind: m/s on x, z
func set_cold(cold: float, effort: float, wind: Vector2, photo: bool) -> void:
	visible = cold > .05 and not photo
	var m := multimesh.mesh.material as ShaderMaterial
	m.set_shader_parameter("cold", cold)
	m.set_shader_parameter("effort", effort)
	m.set_shader_parameter("wind", wind)
