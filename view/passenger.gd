extends Node3D
## Les gens du quai utilisent les mêmes corps, matières et pas que ceux des rues.
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const WalkPose := preload("res://view/biomes/wildlife_pose.gd")
const Profile := preload("res://arcade/passengers.gd").Profile
# Ordre de Wildlife.WALKERS. Le randonneur (walker2) reprend le profil urbain.
const WALKER_PROFILES := [
	Profile.COAST, Profile.LINA, Profile.MAYA, Profile.RAVI, Profile.AMA,
	Profile.INES, Profile.LUCIA, Profile.OMAR, Profile.KENJI, Profile.SUN,
	Profile.NOAH, Profile.SAKURA, Profile.JADE, Profile.STELLA, Profile.CITY,
]

var profile: int
var body: MeshInstance3D
var skeleton: Skeleton3D
var _pose: WalkPose
var _head: int


func _init(index: int) -> void:
	profile = posmod(index, Profile.size())
	var kind := "walker%d" % WALKER_PROFILES.find(profile)
	var model := Wildlife.instantiate(kind)
	add_child(model)
	body = Wildlife.body_of(model)
	body.extra_cull_margin = 48.0
	skeleton = model.get_node("Rig/Skeleton3D")
	_pose = WalkPose.new(skeleton, kind)
	_head = skeleton.find_bone("Head")


func pose(time: float, side: int, distance: float, reduced: bool, settle := 0.0) -> void:
	# La marche suit la distance réellement parcourue vers la porte ou la sortie.
	var stride := 0.0 if reduced else smoothstep(0.0, 0.23, distance) * (1.0 - settle)
	var clock := 0.0 if reduced else time + profile * 1.1
	_pose.walk(clock, 0.0, stride, distance, 0.0)
	# Pendant l’attente, regarder du côté où le bus arrive.
	var glance := side * 0.28 * (1.0 - smoothstep(0.0, 0.36, distance))
	if glance != 0.0:
		skeleton.set_bone_pose_rotation(_head, Quaternion(Vector3.UP, glance) * skeleton.get_bone_pose_rotation(_head))
