extends Node3D
## Le thorax, l’abdomen et les pattes restent solidaires de la tour.

const Body := preload("res://assets/giants/moth.glb")
# Contacts du maillage dans le plan des vitres, par paire du haut vers le bas.
const FEET := [
	Vector3(-3.513, 18.647, 0), Vector3(3.500, 19.147, 0),
	Vector3(-2.838, 16.682, 0), Vector3(2.825, 17.182, 0),
	Vector3(-3.783, 15.347, 0), Vector3(3.770, 15.847, 0),
]
const PERIOD := 8.6
static var _scales: ShaderMaterial
var _rig: Skeleton3D


func _init(office_height: float) -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	var mesh := _rig.get_node("Body") as MeshInstance3D
	if not _scales:
		var surface := mesh.get_active_material(0) as StandardMaterial3D
		_scales = ShaderMaterial.new()
		_scales.shader = preload("res://view/giants/cat.gdshader")
		_scales.set_shader_parameter(&"albedo_texture", surface.albedo_texture)
		_scales.set_shader_parameter(&"office_height", office_height)
	mesh.material_override = _scales
	mesh.extra_cull_margin = 48.0


func sample(seconds: float, reduced_motion: bool) -> void:
	# La première antenne frémit avant l’autre. Chaque paire d’ailes pivote
	# d’un bloc autour du thorax, puis reste au repos pendant quatre secondes.
	var t := 0.0 if reduced_motion else fposmod(seconds, PERIOD)
	var spread := smoothstep(0.65, 2.4, t) * (1.0 - smoothstep(2.75, 4.6, t))
	_turn(&"PlumeNear", Vector3.RIGHT, _twitch(t))
	_turn(&"PlumeFar", Vector3.RIGHT, -_twitch(t - 0.27))
	_turn(&"WingNear", Vector3(0.6, 0, -0.8), 0.14 * spread)
	_turn(&"WingFar", Vector3(0.6, 0, 0.8), 0.14 * spread)


func _twitch(t: float) -> float:
	if t <= 0.0 or t >= 1.65:
		return 0.0
	var u := t / 1.65
	return 0.16 * sin(TAU * u) * sin(PI * u)


func _turn(bone: StringName, axis: Vector3, angle: float) -> void:
	_rig.set_bone_pose_rotation(_rig.find_bone(bone), Quaternion(axis, angle))
