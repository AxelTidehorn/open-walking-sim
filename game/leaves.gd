# Autumn leaves: falling (all in shaders/leaves.gdshader) and lying on the ground, scattered round the camera and re-placed on the far side as
# it walks. Only where the ground is soft: not on roads, water or boards. The amounts come from the season (`leaf`, `litter`, in atmosphere.gd).
class_name Leaves
extends Node3D

const N_FALL := 700
const N_LIE := 500
const BOX := 26.0

var fall: MultiMeshInstance3D
var lie: MultiMeshInstance3D
var pos: Array[Vector2] = []
var seeded := false
var fall_base := 0.0  # the season's falling amount; the trees and the wind decide how much of it reaches the camera
var fall_now := 0.0
var rng := RandomNumberGenerator.new()


func _init() -> void:
	fall = _mm(N_FALL, 0.0)
	fall.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))  # the shader puts the leaves round the camera
	lie = _mm(N_LIE, 1.0)
	lie.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e5), Vector3(2e5, 2e5, 2e5))
	rng.seed = 33
	for i in N_LIE: pos.append(Vector2(1e9, 1e9))
	visible = false


func _mm(n: int, mode: float) -> MultiMeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/leaves.gdshader")
	mat.set_shader_parameter("mode", mode)
	qm.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func set_amounts(falling: float, litter: float) -> void:
	visible = falling > 0.0 or litter > 0.0
	fall_base = falling
	(lie.multimesh.mesh.material as ShaderMaterial).set_shader_parameter("amount", litter)


# tile: the world's piece of map there (WorldView._at); cam: the camera's place. Cheap: only leaves that have left the box move.
func update(tile: Dictionary, cam: Vector3, wind: float) -> void:
	if not visible: return
	var gen: WorldGenerator = tile.gen
	var o: Vector2 = tile.o
	var near := 0
	for t in gen.leafy_at:  # shortcut: a plain scan (a few thousand trees, every 15 frames), a grid if it ever shows up in a profile
		if absf(t.x + o.x - cam.x) < 22.0 and absf(t.y + o.y - cam.z) < 22.0: near += 1
	var want := fall_base * maxf(smoothstep(0.0, 6.0, float(near)), .6 * smoothstep(.5, .65, wind))  # trees drop leaves; a strong wind carries some from further off
	fall_now = lerpf(fall_now, want, .2)
	(fall.multimesh.mesh.material as ShaderMaterial).set_shader_parameter("amount", fall_now)
	var mm := lie.multimesh
	var c := Vector2(cam.x, cam.z)
	for i in N_LIE:
		var p := pos[i]
		if absf(p.x - c.x) > BOX * .5 or absf(p.y - c.y) > BOX * .5 or p.x > 1e8:
			var r := (.2 + .8 * sqrt(rng.randf())) * BOX * .48 if not seeded else (.75 + .23 * rng.randf()) * BOX * .5  # first the whole disc, then only the rim, so none pop up in front of you
			var q := c + Vector2.from_angle(rng.randf() * TAU) * r
			var kind := gen.ground_kind(q.x - o.x, q.y - o.y)
			if kind == "road" or kind == "boards" or kind == "rock" or gen._wet(q.x - o.x, q.y - o.y):
				pos[i] = Vector2(1e9, 1e9)  # no leaf here: try another place next time round
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
				continue
			pos[i] = q
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3.ONE * (.09 + rng.randf() * .05))
			mm.set_instance_transform(i, Transform3D(b, Vector3(q.x, gen.height(q.x - o.x, q.y - o.y) + tile.y + .02, q.y)))
	seeded = true
