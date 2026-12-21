# Chimney smoke: a few puffs rising from the chimneys of houses near the camera, in the cold months, more on cold mornings and evenings.
# A MultiMesh like Swarm and Leaves; the shader (shaders/smoke.gdshader) works the puffs out from the chimney's place and the clock. Experiment.
class_name Smoke
extends MultiMeshInstance3D

const CHIMNEYS := 24
const PUFFS := 14
const RANGE := 110.0
var heat := 0.0  # 0..1, the season's (atmosphere.gd SEASONS heat) by the hour of day


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	qm.material = ShaderMaterial.new()
	qm.material.shader = load("res://shaders/smoke.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = qm
	multimesh.instance_count = CHIMNEYS * PUFFS
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


# season_heat: the season's heat; hour: the clock. Cold nights and mornings light the fires, a winter noon fewer.
func set_heat(season_heat: float, hour: float, wind: Vector2) -> void:
	var cold := .6 + .4 * maxf(smoothstep(15.0, 20.0, hour), 1.0 - smoothstep(7.0, 11.0, hour))
	heat = season_heat * cold
	visible = heat > .01
	(multimesh.mesh.material as ShaderMaterial).set_shader_parameter("wind", wind)


# chimneys: the chimney tops (WorldView.chimneys); every 15 frames or so. Which have a fire is a hash of where they stand, so it stays the same.
func update(chimneys: Array[Vector3], cam: Vector3) -> void:
	if not visible: return
	var n := 0
	for c in chimneys:
		if n >= CHIMNEYS: break
		if absf(c.x - cam.x) > RANGE or absf(c.z - cam.z) > RANGE: continue
		var h := fposmod(sin(c.x * 12.9898 + c.z * 78.233) * 43758.5453, 1.0)
		if h > heat * .6: continue  # at most three in five, in the coldest weather
		for i in PUFFS:
			multimesh.set_instance_transform(n * PUFFS + i, Transform3D(Basis.IDENTITY, c))
			multimesh.set_instance_custom_data(n * PUFFS + i, Color(h, float(i) / PUFFS, 1.0, 0.0))
		n += 1
	for j in range(n * PUFFS, CHIMNEYS * PUFFS): multimesh.set_instance_custom_data(j, Color(0, 0, 0, 0))  # b = 0: not drawn
