extends Node3D

const BASE = preload("res://assets/people/npc_base.glb")
const FEMALE_BASE = preload("res://assets/people/npc_female.glb")
const Wardrobe = preload("res://people/wardrobe.gd")
enum Motion { IDLE, WALK, RUN }
var skeleton: Skeleton3D
var player: AnimationPlayer
var motion := -1
var phase: float
var cadence: float
var swing: float
var lean: float
var gait: int
var clock := 0.
var actor: Node3D
var female: bool


func build(identity: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = identity ^ 7391
	phase = rng.randf()
	cadence = rng.randf_range(.86, 1.14)
	swing = rng.randf_range(.6, 1.25)
	lean = rng.randf_range(-.035, .085)
	scale = Vector3.ONE*rng.randf_range(.91, 1.09)
	# Four movement profiles, with small individual differences in each.
	gait = rng.randi_range(0,3)
	cadence = clampf(cadence*[.94,1.,1.09,1.04][gait],.82,1.19)
	swing *= [.8,1.,1.15,.88][gait]
	lean += [-.02,0.,.04,.015][gait]
	female = Wardrobe.uses_female_base(identity)
	actor = FEMALE_BASE.instantiate() if female else BASE.instantiate()
	add_child(actor)
	skeleton = actor.find_children("*", "Skeleton3D", true, false)[0]
	player = actor.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	Wardrobe.new().dress(actor.find_children("*", "MeshInstance3D", true, false)[0], identity)
	set_motion(Motion.IDLE)


func set_motion(mode: int) -> void:
	motion = mode
	player.stop()
	skeleton.reset_bone_poses()
	if mode != Motion.IDLE:
		var clip := "Walking" if mode == Motion.WALK else "Running"
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		player.play(clip)
		player.seek(phase*player.current_animation_length, true)
	animate(0.)


func animate(delta: float) -> void:
	clock += delta*cadence
	var t := clock+phase*TAU
	if motion == Motion.IDLE:
		var breath := sin(t*1.86)
		var shift := sin(t*.91)*.025
		for side in [1,-1]:
			var leg := 16 if side == 1 else 20
			var hip := skeleton.get_bone_global_rest(0).basis
			var inward := hip.inverse()*Vector3.FORWARD
			var thigh := Basis(inward.normalized(),side*((.045 if female else .092)+.015*side))*skeleton.get_bone_rest(leg).basis
			skeleton.set_bone_pose_rotation(leg,thigh.get_rotation_quaternion())
			var arm := 9 if side == 1 else 13
			var pose := skeleton.get_bone_rest(arm).basis
			var parent := skeleton.get_bone_global_rest(arm-1).basis
			var axis := parent.inverse()*Vector3.FORWARD
			pose = Basis(axis.normalized(), side*((.32 if female else .379)+.015*breath+.031*sin(phase*TAU)))*pose
			skeleton.set_bone_pose_rotation(arm, pose.get_rotation_quaternion())
			var elbow := skeleton.get_bone_rest(arm+1).basis
			var bend := skeleton.get_bone_global_rest(arm).basis.inverse()*Vector3.LEFT
			skeleton.set_bone_pose_rotation(arm+1,(Basis(bend.normalized(),.14+.16*phase+.035*breath)*elbow).get_rotation_quaternion())
		var spine := skeleton.get_bone_rest(1).basis
		skeleton.set_bone_pose_rotation(1, (Basis(Vector3.BACK,shift)*spine*Basis(Vector3.RIGHT,lean+.018*breath)).get_rotation_quaternion())
		skeleton.set_bone_pose_rotation(5, skeleton.get_bone_rest(5).basis.get_rotation_quaternion()*Quaternion(Vector3.UP,.27*sin(t*.73)))
	else:
		player.advance(delta*cadence)
		for arm in [9,13]:
			var pose := skeleton.get_bone_pose_rotation(arm)
			var angles := pose.get_euler()
			angles.x *= swing
			skeleton.set_bone_pose_rotation(arm, Quaternion.from_euler(angles))
		if motion == Motion.WALK:
			for elbow in [10,14]:
				var pose := skeleton.get_bone_pose_rotation(elbow)
				var axis := skeleton.get_bone_global_rest(elbow).basis.inverse()*Vector3.LEFT
				var bend: float = [0.,.05,.23,.38][gait]
				skeleton.set_bone_pose_rotation(elbow,pose*Quaternion(axis.normalized(),bend))
		var spine := skeleton.get_bone_pose_rotation(1)
		skeleton.set_bone_pose_rotation(1, spine*Quaternion(Vector3.RIGHT,lean))
	ground_feet()


# Meshy animates in centimetres. Test the actual sole against the floor,
# retaining the airborne part of the run cycle.
func ground_feet() -> void:
	var lowest := INF
	for foot in [18,22]:
		var pose := skeleton.get_bone_global_pose(foot)
		var transform_to_pose := pose*skeleton.get_bone_global_rest(foot).affine_inverse()
		for q in Wardrobe.OUTLINE:
			var shoe := Wardrobe.sole_point(Wardrobe.shoe_outline(q,female), 1 if foot == 18 else -1, female)
			lowest = minf(lowest, (transform_to_pose*(100.*shoe)).y*.01)
	actor.position.y = -minf(lowest, 0.) if motion == Motion.RUN else -lowest
