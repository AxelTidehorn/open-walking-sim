extends SceneTree
# The map of what stands on the ground (world_view.gd _foot_image): the biggest in a cell comes first, a wide one lies in every cell it reaches,
# its middle reads back within a few centimetres; where there are no stones it takes the round obstacles on the ground, and no fence or bridge post.
# godot --headless --script tests/test_foot.gd

func _init() -> void:
	var at := func(x: float, z: float, r: float) -> Transform3D: return Transform3D(Basis.from_scale(Vector3.ONE * r), Vector3(x, 0, z))
	var rock := Color(0, 0, 0, FjallGenerator.ROCK + 1)
	var ball := PackedVector3Array([Vector3(-1, -1, -1), Vector3(1, 1, 1)])
	var xs: Array[Transform3D] = [at.call(1.0, 1.0, .3), at.call(2.0, 3.0, 1.0), at.call(-9.0, -9.0, 4.0), at.call(99.0, 0.0, 1.0)]
	var other: Array[Transform3D] = [at.call(13.0, 13.0, 1.0)]
	var f: Array = WorldView._foot_image({walls = [], inst = [{cls = WorldGenerator.SOLID, verts = ball, xforms = xs, cols = PackedColorArray([rock, rock, rock, rock])},
		{cls = WorldGenerator.SOLID, verts = ball, xforms = other, cols = PackedColorArray([Color.WHITE])}]}, 16.0)
	var img: Image = f[0]
	var n := int(f[1].z)
	var read := func(c: Vector2i, k: int, of: Image) -> Vector3:  # as the shader does: middle x, z and radius
		var t := of.get_pixel(c.x, c.y + k * n)
		return Vector3(f[1].x + (c.x + t.r * 4.0 - 1.5) * 4.0, f[1].y + (c.y + t.g * 4.0 - 1.5) * 4.0, t.b * 8.0)
	var bad := 0
	for c in [[Vector2i(4, 4), 0, Vector3(2, 3, 1)], [Vector2i(4, 4), 1, Vector3(1, 1, .3)], [Vector2i(1, 1), 0, Vector3(-9, -9, 4)], [Vector2i(2, 2), 0, Vector3(-9, -9, 4)]]:
		if (read.call(c[0], c[1], img) as Vector3).distance_to(c[2]) > .08: bad += 1; print(c, " read ", read.call(c[0], c[1], img))
	if img.get_pixel(7, 7).b > 0.0 or img.get_pixel(4, 4 + 2 * n).b > 0.0: bad += 1
	if WorldView._foot_image({walls = [], inst = []}, 16.0)[0] != null: bad += 1
	var post := Vector2(6, 6)
	f = WorldView._foot_image({inst = [], walls = [[post, post, .2], [-post, Vector2(-6, 0), .1], [Vector2(-10, 10), Vector2(-10, 10), .1, 3.0]]}, 16.0)
	img = f[0]
	if (read.call(Vector2i(5, 5), 0, img) as Vector3).distance_to(Vector3(6, 6, .44)) > .08 or img.get_pixel(2, 2).b > 0.0 or img.get_pixel(1, 6).b > 0.0: bad += 1; print("walls")
	print("PASS" if bad == 0 else "FAIL: %d" % bad)
	quit(bad)
