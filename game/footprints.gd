# Your footprints in deep snow: a flat, slightly bluer print every 0.75 m behind you, left and right, the last 100 kept. Experiment.
# Drawn with the world shader's snow-bank class (SNOWBANK): it sinks under the ground until there is snow, so they appear only in deep winter.
class_name Footprints
extends MultiMeshInstance3D

const N := 100
const STEP := .75
var idx := 0
var walked := 0.0
var side := 1.0
var _world: WorldView


func _init() -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = qm
	multimesh.instance_count = N
	for i in N: multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# at: where the feet are; moved: this frame's step on the ground (x, z); snowy: the season has deep snow; kind: ground_kind (none on a road)
func tick(world: WorldView, at: Vector3, moved: Vector2, snowy: bool, kind: String) -> void:
	if world != _world:  # a new place: new material, no old prints
		_world = world
		material_override = world.material(WorldGenerator.SNOWBANK, true, false)
		for i in N: multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	if not snowy or kind == "road" or moved.length() < .001: return
	walked += moved.length()
	if walked < STEP: return
	walked = 0.0
	side = -side
	var dir := moved.normalized()
	var yaw := atan2(dir.x, dir.y)
	var p := at + Vector3(-dir.y, 0, dir.x) * .11 * side
	p.y = at.y + .05  # the feet's level (a bridge deck too); one step is flat enough
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3(.12, .3, 1.0))
	multimesh.set_instance_transform(idx, Transform3D(b, p))
	multimesh.set_instance_custom_data(idx, Color(.6, .68, .9))  # shaded, packed snow: bluer and a little darker than the snow round it
	idx = (idx + 1) % N
