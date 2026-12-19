# Falling snow: see shaders/snow.gdshader. A MultiMesh of flake quads whose positions the shader works out, so only the density is set from here.
class_name Snow
extends MultiMeshInstance3D

const N := 9000


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/snow.gdshader")
	qm.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = qm
	multimesh.instance_count = N
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # the shader puts the flakes round the camera, wherever this node is
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func set_fall(f: float, rain := 0.0, drop := .5, wind := Vector2.ZERO) -> void:  # snowfall, or rain as streaks; drop: the kind's drop or flake size (Atmosphere.RAINS)
	visible = f > 0.0 or rain > 0.0
	var m := multimesh.mesh.material as ShaderMaterial
	m.set_shader_parameter("fall", maxf(f, rain))
	m.set_shader_parameter("rain", 1.0 if rain > f else 0.0)
	m.set_shader_parameter("drop", drop)
	m.set_shader_parameter("wind", wind)
