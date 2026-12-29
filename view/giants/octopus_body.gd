extends Node3D
## Le poignet porte la quille du remorqueur. L’origine est à la surface du bassin.

const Body := preload("res://assets/giants/octopus.glb")
const RAISED := Vector3(-10.706, 11.75, 10.43)
const PICKUP := Vector3(-17.568, -0.40, 10.43)
const SHOULDER_ANGLE := 0.8
const FOREARM_ANGLE := 1.14173852

static var _skin: ShaderMaterial

var _rig: Skeleton3D
var _head: int
var _shoulder: int
var _elbow: int
var _cup: int
var _rim: int
var _near_arm: PackedInt32Array
var _far_arm: PackedInt32Array
var _cradle := RAISED


func _init() -> void:
	var model := Body.instantiate()
	model.name = "Corps"
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_head = _rig.find_bone("Head")
	_shoulder = _rig.find_bone("Shoulder")
	_elbow = _rig.find_bone("Elbow")
	_cup = _rig.find_bone("Cup")
	_rim = _rig.find_bone("Rim")
	_near_arm = _chain("Near")
	_far_arm = _chain("Far")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _skin:
		var paint := body.get_active_material(0) as StandardMaterial3D
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://view/giants/cat.gdshader")
		_skin.set_shader_parameter(&"albedo_texture", paint.albedo_texture)
		_skin.set_shader_parameter(&"edge_color", Color("#ffb565", 0.44))
	body.material_override = _skin
	body.extra_cull_margin = 48.0


func _chain(prefix: String) -> PackedInt32Array:
	return PackedInt32Array([
		_rig.find_bone(prefix), _rig.find_bone(prefix + "Bend"), _rig.find_bone(prefix + "Tip")
	])


func cradle() -> Vector3:
	return _cradle


func ripples() -> PackedVector3Array:
	# Les deux arches replongent devant le manteau, loin du bras porteur.
	return PackedVector3Array([Vector3(-3.4, 0.0, 15.4), Vector3(14.2, 0.0, 11.9)])


func sample(time: float, lift: float, reduced_motion: bool) -> void:
	var amount := 0.0 if reduced_motion else 1.0
	var breath := amount * sin(TAU * time / 6.3)
	var sway := amount * sin(TAU * time / 8.6 + 0.8)
	var watch := Quaternion(Vector3.UP, -0.11 * lift + 0.021 * sway)
	var nod := Quaternion(Vector3.RIGHT, 0.092 * (1.0 - lift) + 0.026 * breath)
	_rig.set_bone_pose_rotation(_head, watch * nod)
	_rig.set_bone_pose_scale(_head, Vector3(1.0, 1.0 + 0.018 * breath, 1.0))
	_arch(_near_arm, Vector3.LEFT, 0.95 + 0.044 * sway, -0.35 + 0.05 * breath, -1.65)
	_arch(_far_arm, Vector3(-0.64, 0.0, 0.78).normalized(), 0.95 - 0.048 * breath, -1.0 + 0.032 * sway, -1.70)
	# Le poignet compense la rotation cumulée de l’épaule et du coude.
	# La coque est donc horizontale pendant tout le trajet.
	var drop := 1.0 - clampf(lift, 0.0, 1.0)
	var shoulder := Quaternion(Vector3.BACK, SHOULDER_ANGLE * drop)
	var forearm := Quaternion(Vector3.BACK, FOREARM_ANGLE * drop)
	_rig.set_bone_pose_rotation(_shoulder, shoulder)
	_rig.set_bone_pose_rotation(_elbow, shoulder.inverse() * forearm)
	_rig.set_bone_pose_rotation(_cup, forearm.inverse())
	_rig.set_bone_pose_rotation(_rim, Quaternion(Vector3.BACK, 0.5 * drop))
	_cradle = _compose(shoulder, forearm)


func cradle_at(lift: float) -> Vector3:
	var drop := 1.0 - lift
	return _compose(Quaternion(Vector3.BACK, SHOULDER_ANGLE * drop), Quaternion(Vector3.BACK, FOREARM_ANGLE * drop))


func _compose(shoulder: Quaternion, forearm: Quaternion) -> Vector3:
	# Composer les deux segments sans attendre le prochain tick de Skeleton3D.
	var upper := _rig.get_bone_rest(_elbow).origin
	var lower := _rig.get_bone_rest(_cup).origin
	return RAISED + (shoulder * upper - upper) + (forearm * lower - lower)


func _arch(chain: PackedInt32Array, axis: Vector3, rise: float, bend: float, tip: float) -> void:
	_rig.set_bone_pose_rotation(chain[0], Quaternion(axis, rise))
	_rig.set_bone_pose_rotation(chain[1], Quaternion(axis, bend - rise))
	_rig.set_bone_pose_rotation(chain[2], Quaternion(axis, tip - bend))
