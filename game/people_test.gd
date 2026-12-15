# Experiment: the rigged Meshy figure (assets/people/npc_blocky.glb, Walking and Running in place) walking a 3 m circle 7 m ahead of
# Moheda's spawn, to see a person in the place. shortcut: the circle keeps the height of its centre and nobody avoids anything; real people
# need paths, which is its own design question.
extends RefCounted

const R := 3.0  # circle radius, m
const SPEED := 1.3  # m/s, about what the Walking cycle's stride covers


static func place(world: WorldView) -> Node3D:
	var yaw: float = world.spawn.z  # spawn: x, z, yaw
	var c := Vector2(world.spawn.x, world.spawn.y) + Vector2(-sin(yaw), -cos(yaw)) * 7.0
	var pivot := Node3D.new()
	pivot.position = Vector3(c.x, world.walk_height(c.x, c.y), c.y)
	var npc: Node3D = load("res://assets/people/npc_blocky.glb").instantiate()
	npc.position = Vector3(R, 0, 0)
	npc.rotation.y = PI  # the model faces +z; turning the pivot the positive way moves it along -z here
	pivot.add_child(npc)
	_flat(npc, world.material(WorldGenerator.SOLID, false, false))
	world.root.add_child(pivot)
	var ap: AnimationPlayer = npc.find_children("*", "AnimationPlayer", true, false)[0]
	ap.get_animation("Walking").loop_mode = Animation.LOOP_LINEAR
	ap.play("Walking")
	pivot.create_tween().set_loops().tween_property(pivot, "rotation:y", TAU, TAU * R / SPEED).from(0.0)
	return pivot


# Drawn like the world, not with the model's own lit texture (which the world's light leaves near black): each triangle takes the texture colour
# at its centre as a vertex colour (the texture is flat fields: jacket, trousers, skin, hair) and the world shader. Skin weights are kept.
static func _flat(npc: Node3D, mat: ShaderMaterial) -> void:
	for mi: MeshInstance3D in npc.find_children("*", "MeshInstance3D", true, false):
		var am := ArrayMesh.new()
		for si in mi.mesh.get_surface_count():
			var img: Image = (mi.mesh.surface_get_material(si) as BaseMaterial3D).albedo_texture.get_image()
			if img.is_compressed(): img.decompress()
			var a: Array = mi.mesh.surface_get_arrays(si)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			var out := {Mesh.ARRAY_VERTEX: PackedVector3Array(), Mesh.ARRAY_NORMAL: PackedVector3Array(), Mesh.ARRAY_BONES: PackedInt32Array(), Mesh.ARRAY_WEIGHTS: PackedFloat32Array()}
			var col := PackedColorArray()
			var bw: int = a[Mesh.ARRAY_BONES].size() / a[Mesh.ARRAY_VERTEX].size()  # bone influences per vertex
			for t in idx.size() / 3:
				var u := (uv[idx[t * 3]] + uv[idx[t * 3 + 1]] + uv[idx[t * 3 + 2]]) / 3.0
				var c := img.get_pixel(clampi(int(fposmod(u.x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
				for k in 3:
					var v := idx[t * 3 + k]
					out[Mesh.ARRAY_VERTEX].append(a[Mesh.ARRAY_VERTEX][v])
					out[Mesh.ARRAY_NORMAL].append(a[Mesh.ARRAY_NORMAL][v])
					for j in bw:
						out[Mesh.ARRAY_BONES].append(a[Mesh.ARRAY_BONES][v * bw + j])
						out[Mesh.ARRAY_WEIGHTS].append(a[Mesh.ARRAY_WEIGHTS][v * bw + j])
					col.append(c)
			for k in out: b[k] = out[k]
			b[Mesh.ARRAY_COLOR] = col
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if bw == 8 else 0)
		mi.mesh = am
		mi.material_override = mat
