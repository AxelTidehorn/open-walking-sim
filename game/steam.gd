# Steam off the road when the sun comes out on warm wet asphalt after a summer shower (build 42, Experiment). The post pass draws it (post.gdshader, steam_at);
# this keeps the small map of the ground round the walker that tells it where the road is and how high.
class_name Steam
extends RefCounted

const CELL := 1.5  # metres
const N := 48  # cells across: 36 m each way
const FILL := 300  # new cells looked up at a time, so it never costs a frame
var _known := {}  # cell -> [road 0/1, height]
var _of := 0  # the world they are true of
var _at := Vector2i(1 << 30, 0)
var _tex: ImageTexture


# amount: 0..1 (Atmosphere.steam); every other frame
func update(world: WorldView, post: ShaderMaterial, x: float, z: float, foot: float, amount: float) -> void:
	post.set_shader_parameter("steam", amount)
	if amount <= 0.0:
		_known.clear()
		_at = Vector2i(1 << 30, 0)
		return
	if _of != world.get_instance_id() or _known.size() > 20000: _known.clear(); _at = Vector2i(1 << 30, 0)
	_of = world.get_instance_id()
	var c0 := Vector2i(floori(x / CELL), floori(z / CELL)) - Vector2i(N / 2, N / 2)
	var left := FILL
	for j in N:
		for i in N:
			var c := c0 + Vector2i(i, j)
			if left == 0 or _known.has(c): continue
			left -= 1
			var p := (Vector2(c) + Vector2(.5, .5)) * CELL
			_known[c] = [float(world.ground_kind(p.x, p.y) == "road"), world.walk_height(p.x, p.y)]
	if c0 == _at and left == FILL: return
	_at = c0
	var img := Image.create(N, N, false, Image.FORMAT_RGH)
	for j in N:
		for i in N:
			var k: Array = _known.get(c0 + Vector2i(i, j), [0.0, foot])
			img.set_pixel(i, j, Color(k[0], k[1] - foot, 0))  # heights from the walker's feet: half floats are coarse far from zero
	if _tex: _tex.update(img)
	else: _tex = ImageTexture.create_from_image(img)
	post.set_shader_parameter("steam_map", _tex)
	post.set_shader_parameter("steam_rect", Vector4(c0.x * CELL, c0.y * CELL, 1.0 / (N * CELL), foot))
