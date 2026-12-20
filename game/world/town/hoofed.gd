# The three larger mammals have a continuous weighted skin. All six meshes
# share bone names and rest axes. +Z points forward and +X pitches down.
extends RefCounted

# Neck pitch and absolute skull pitch with the muzzle just above level grass.
const GRAZE := {"radjur": Vector2(1.732, 1.132), "ko": Vector2(1.354, .598), "hast": Vector2(1.513, .46)}

var skeleton: Skeleton3D
var skin: MeshInstance3D
var bones := {}
var grazing: Vector2
var neck := 0.0


func _init(model: Node3D, kind: String, material: Material, reach: float) -> void:
	grazing = GRAZE[kind]
	skeleton = model.find_children("*", "Skeleton3D")[0]
	skin = model.find_children("*", "MeshInstance3D")[0]
	skin.material_override = material
	skin.visibility_range_end = reach
	for i in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(i)] = i


func reset() -> void:
	skeleton.reset_bone_poses()
	neck = 0.0


func turn(joint: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	skeleton.set_bone_pose_rotation(bones[joint], Quaternion.from_euler(Vector3(pitch, yaw, roll)))


func graze(dt: float, t: float, down: float, glance: float) -> void:
	neck = lerpf(neck, grazing.x * down + .013 * sin(4.5 * t), 1.0 - exp(-dt * 4.3))
	turn("head", neck, glance * (1.0 - .82 * down))
	turn("skull", (grazing.y - grazing.x) * neck / grazing.x + .019 * sin(t * 6.27), .043 * sin(t))
	# Short, independent ear flicks. The tail swishes in occasional bursts.
	turn("ear_l", -.21 * pow(maxf(0, sin(1.89 * t)), 22), .092 * sin(1.63 * t))
	turn("ear_r", -.27 * pow(maxf(0, cos(1.59 * t)), 19), .084 * cos(2.07 * t))
	if bones.has("tail"):
		turn("tail", 0, 0, .34 * sin(t * 4.27) * pow(maxf(0, sin(t * .94)), 3))


func bound(dt: float, phase: float, lift: float) -> void:
	neck = lerpf(neck, .089 * sin(phase), minf(1, dt * 16))
	turn("head", neck)
	turn("skull", (grazing.y - grazing.x) * neck / grazing.x)
	for i in 4:
		var swing := sin(phase + .33 * (i % 2)) * sqrt(lift)
		# Fold the legs under the chest and extend just before landing.
		var arc := swing * (.24 if swing > 0 else 1.22)
		turn("leg" + str(i), arc if i < 2 else -arc)
		turn("shin" + str(i), lift * (.431 if i < 2 else -.374))
