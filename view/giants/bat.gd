extends Node3D
## Les coordonnées locales restent celles du GLB. Retourner toute l’armature
## autour des deux crochets laisse le thorax et la tête libres en dessous.

const Body := preload("res://assets/giants/bat.glb")
const HOOK := 1.5115
const FOLD := {"WingRight": -80.0, "ElbowRight": 55.0, "WristRight": 80.0, "TipRight": 74.0}

static var _paint: ShaderMaterial
var _rig: Skeleton3D
var _head: int
var _wrist: int
var _tip: int
var _body := Body.instantiate() as Node3D


func _init() -> void:
	name = "Roussette"
	_body.rotation.z = PI
	_body.name = "Corps"
	add_child(_body)
	_rig = _body.get_node("Rig/Skeleton3D")
	_head = _rig.find_bone("Head")
	_wrist = _rig.find_bone("WristLeft")
	_tip = _rig.find_bone("TipLeft")
	for joint: String in FOLD:
		_rig.set_bone_pose_rotation(_rig.find_bone(joint), Quaternion(Vector3.UP, deg_to_rad(FOLD[joint])))
	var skin := _rig.get_node("Body") as MeshInstance3D
	skin.extra_cull_margin = 48.0
	if not _paint:
		var source := skin.get_active_material(0) as StandardMaterial3D
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/giants/bat.gdshader")
		_paint.set_shader_parameter(&"albedo_texture", source.albedo_texture)
	skin.material_override = _paint
	sample(0.0, true)


func sample(time: float, reduced_motion: bool, distance := 0.0) -> void:
	var phase := 0.0 if reduced_motion else time * 1.13
	var glance := 0.0 if reduced_motion else 1.0 - smoothstep(-24.0, 62.0, distance)
	var yaw := -0.105 - 0.32 * glance + 0.025 * sin(phase * 0.55)
	var pitch := -0.105 + 0.044 * sin(phase)
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch)
		* Quaternion(Vector3.BACK, -0.07 + 0.043 * sin(phase * 0.5)))
	# La membrane tendue ondule au poignet. Les griffes sont liées à Root.
	_rig.set_bone_pose_rotation(_wrist, Quaternion(Vector3.UP, 0.024 * sin(phase)))
	_rig.set_bone_pose_rotation(_tip, Quaternion(Vector3.UP, 0.061 * sin(phase - 0.57)))
