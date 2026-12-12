extends Node3D
## Le déplacement vers la porte reste piloté par l'arrêt, en mètres.
const MODELS := [
	preload("res://assets/passenger-city.glb"),
	preload("res://assets/passenger-coast.glb"),
	preload("res://assets/passenger-sun.glb"),
	preload("res://assets/passenger-lina.glb"),
	preload("res://assets/passenger-kenji.glb"),
	preload("res://assets/passenger-maya.glb"),
	preload("res://assets/passenger-omar.glb"),
	preload("res://assets/passenger-ines.glb"),
	preload("res://assets/passenger-noah.glb"),
	preload("res://assets/passenger-ama.glb"),
	preload("res://assets/passenger-lucia.glb"),
	preload("res://assets/passenger-ravi.glb"),
]
const Style := preload("res://arcade/passengers.gd").Profile
const STEP := 0.62
static var _paint: ShaderMaterial

var profile: int
var step_length: float
var body: MeshInstance3D
var skeleton: Skeleton3D
var _hips: int
var _spine: int
var _head: int
var _rest: Vector3
var _leg_length: float
var _limbs: Array[Limb] = []


class Limb:
	var side: float
	var arm: int
	var elbow: int
	var thigh: int
	var knee: int
	var foot: int

	func _init(rig: Skeleton3D, sign_: int) -> void:
		side = sign_
		var suffix := "L" if sign_ < 0 else "R"
		arm = rig.find_bone("Arm" + suffix)
		elbow = rig.find_bone("Elbow" + suffix)
		thigh = rig.find_bone("Leg" + suffix)
		knee = rig.find_bone("Knee" + suffix)
		foot = rig.find_bone("Foot" + suffix)


func _init(index: int) -> void:
	profile = posmod(index, MODELS.size())
	var model := MODELS[profile].instantiate() as Node3D
	add_child(model)
	skeleton = model.get_node("Rig/Skeleton3D")
	body = skeleton.get_node("Passenger")
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/passenger.gdshader")
	body.material_override = _paint
	body.extra_cull_margin = 48.0
	_hips = skeleton.find_bone("Hips")
	_spine = skeleton.find_bone("Spine")
	_head = skeleton.find_bone("Head")
	_rest = skeleton.get_bone_rest(_hips).origin
	_limbs = [Limb.new(skeleton, -1), Limb.new(skeleton, 1)]
	_leg_length = -skeleton.get_bone_rest(_limbs[0].knee).origin.y - skeleton.get_bone_rest(_limbs[0].foot).origin.y
	step_length = minf(STEP, 0.90 * _leg_length)


func pose(time: float, side: int, distance: float, reduced: bool, settle := 0.0) -> void:
	# La phase dépend du chemin déjà parcouru, y compris en pause et en coop.
	var moving := 0.0 if reduced else smoothstep(0.0, 0.23, distance) * (1.0 - settle)
	var step := distance / step_length
	var waiting := maxf(settle, 1.0 - smoothstep(0.0, 0.36, distance))
	var breath := 0.0 if reduced else sin(time * 2.2 + profile * 2.1) * waiting
	# Pendant l’appui, le pied recule par rapport au bassin à la vitesse du trajet.
	var swing := (1.0 - 2.0 * absf(fposmod(step + 0.5, 2.0) - 1.0)) * moving
	var reach := 0.5 * step_length * swing + 0.055 * waiting
	var angle := asin(reach / _leg_length)
	var drop := _leg_length * (1.0 - cos(angle))
	skeleton.set_bone_pose_position(_hips, _rest - Vector3.UP * drop)
	skeleton.set_bone_pose_rotation(_spine, Quaternion.from_euler(Vector3(
		-0.12 * moving + 0.018 * breath, -0.10 * swing, 0.045 * (profile % 3 - 1) * waiting)))
	skeleton.set_bone_pose_rotation(_head, Quaternion.from_euler(Vector3(
		0.035 + 0.025 * breath, side * ((0.22 + 0.08 * (profile % 3)) * waiting + 0.06 * breath) + 0.09 * swing, 0.0)))
	for limb in _limbs:
		var s := limb.side
		# Le genou se plie pendant le retour du pied, la semelle reste à plat en appui.
		var lift := maxf(0.0, s * cos(PI * step)) * moving
		var knee := 0.88 * lift
		var thigh := s * angle + 0.5 * knee
		skeleton.set_bone_pose_rotation(limb.thigh, Quaternion(Vector3.RIGHT, thigh))
		skeleton.set_bone_pose_rotation(limb.knee, Quaternion(Vector3.RIGHT, -knee))
		skeleton.set_bone_pose_rotation(limb.foot, Quaternion.from_euler(Vector3(
			knee - thigh - 0.16 * lift, -s * 0.13 * waiting, 0.0)))
		var arm := -0.13 - s * (0.45 * swing + 0.085 * waiting)
		var elbow := 0.20 + 0.35 * moving
		var inward := 0.0
		# La main tient la bretelle du sac jusqu'au premier pas.
		if profile in [Style.SUN, Style.LINA, Style.INES, Style.NOAH] and s > 0.0:
			elbow += 1.65 * waiting
			inward = 0.54 * waiting
		skeleton.set_bone_pose_rotation(limb.arm, Quaternion(Vector3.RIGHT, arm))
		skeleton.set_bone_pose_rotation(limb.elbow, Quaternion.from_euler(Vector3(elbow, inward, 0.0)))
