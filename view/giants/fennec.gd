extends Node3D
## Endormi autour du bassin, le Fennec écoute sans ouvrir les yeux.
## Les quatre pattes et la queue restent sur le sable pendant tout le cycle.

const Body := preload("res://assets/giants/fennec.glb")
const CYCLE := 10.0

static var _fur: ShaderMaterial
var _rig: Skeleton3D
var _chest: int
var _head: int
var _left: int
var _right: int


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_chest = _rig.find_bone("Chest")
	_head = _rig.find_bone("Head")
	_left = _rig.find_bone("EarLeft")
	_right = _rig.find_bone("EarRight")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _fur:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_fur = ShaderMaterial.new()
		# La normale de chaque facette est recalculée après les mouvements des oreilles.
		_fur.shader = preload("res://view/giants/cat.gdshader")
		_fur.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_fur.set_shader_parameter(&"edge_color", Color("#ffcd78", 0.52))
	body.material_override = _fur
	body.extra_cull_margin = 48.0


func sample(seconds: float, reduced_motion: bool) -> void:
	var t := 0.0 if reduced_motion else fposmod(seconds, CYCLE)
	# Une inspiration, puis le museau se repose sur le pinceau de la queue.
	var breath := smoothstep(0.7, 2.8, t) * (1.0 - smoothstep(3.0, 5.5, t))
	var lift := smoothstep(1.0, 3.1, t) * (1.0 - smoothstep(3.4, 5.7, t))
	_rig.set_bone_pose_rotation(_chest, Quaternion(Vector3.BACK, 0.052 * breath))
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.LEFT, 0.072 * lift) * Quaternion(Vector3.UP, -0.07 * lift))
	# Les pavillons pivotent l’un après l’autre. Il reste immobile pendant cinq secondes.
	var listen := smoothstep(1.4, 2.45, t) * (1.0 - smoothstep(2.65, 4.2, t))
	var echo := smoothstep(2.7, 3.55, t) * (1.0 - smoothstep(3.8, 5.2, t))
	_rig.set_bone_pose_rotation(_left, Quaternion(Vector3.UP, -0.31 * listen) * Quaternion(Vector3.BACK, 0.17 * listen))
	_rig.set_bone_pose_rotation(_right, Quaternion(Vector3.UP, 0.24 * echo) * Quaternion(Vector3.RIGHT, 0.13 * echo))
