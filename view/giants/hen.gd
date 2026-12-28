extends Node3D
## La Poule chante par petites phrases. La pose de repos garde les ailes levées.

const Body := preload("res://assets/giants/hen.glb")
const CYCLE := 7.5
static var _plumage: ShaderMaterial
var _rig: Skeleton3D
var _chest: int
var _head: int
var _beak: int
var _left: int
var _right: int


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_chest = _rig.find_bone("Chest")
	_head = _rig.find_bone("Head")
	_beak = _rig.find_bone("LowerBeak")
	_left = _rig.find_bone("WingLeft")
	_right = _rig.find_bone("WingRight")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _plumage:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_plumage = ShaderMaterial.new()
		_plumage.shader = preload("res://view/giants/cat.gdshader")
		_plumage.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_plumage.set_shader_parameter(&"edge_color", Color("#ffcd78", 0.46))
	body.material_override = _plumage
	body.extra_cull_margin = 48.0


func sample(seconds: float, reduced_motion: bool) -> void:
	var t := 0.0 if reduced_motion else fposmod(seconds, CYCLE)
	var breath := smoothstep(0.3, 1.8, t) * (1.0 - smoothstep(2.4, 4.8, t))
	var call := smoothstep(1.0, 1.8, t) * (1.0 - smoothstep(3.2, 4.2, t))
	var flap := call * (0.04 + 0.12 * sin(6.6 * t))
	_rig.set_bone_pose_scale(_chest, Vector3.ONE + Vector3(0.011, 0.022, 0.016) * breath)
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.LEFT, 0.08 * call) * Quaternion(Vector3.UP, 0.05 * breath))
	_rig.set_bone_pose_rotation(_beak, Quaternion(Vector3.RIGHT, 0.12 * call * sin(9.1 * t)))
	_rig.set_bone_pose_rotation(_left, Quaternion(Vector3.BACK, flap))
	_rig.set_bone_pose_rotation(_right, Quaternion(Vector3.BACK, -flap))
