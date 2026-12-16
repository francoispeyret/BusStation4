extends Node3D
## La carapace et les trois pieds d'appui restent fixés à la racine du squelette.

const Body := preload("res://assets/giants/turtle.glb")
const Ripples := preload("res://view/giants/turtle_water.gd")
const WATERLINE := 1.45
const CYCLE := 12.0

static var _sandstone: ShaderMaterial
var _rig: Skeleton3D
var _neck: int
var _head: int
var _foreleg: int
var _paw: int
var _water := Ripples.new()


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_neck = _rig.find_bone("Neck")
	_head = _rig.find_bone("Head")
	_foreleg = _rig.find_bone("Foreleg")
	_paw = _rig.find_bone("Paw")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _sandstone:
		var shell := body.get_active_material(0) as StandardMaterial3D
		_sandstone = ShaderMaterial.new()
		_sandstone.shader = preload("res://view/giants/cat.gdshader")
		_sandstone.set_shader_parameter(&"albedo_texture", shell.albedo_texture)
		_sandstone.set_shader_parameter(&"edge_color", Color("#ff8e47", 0.52))
	body.material_override = _sandstone
	body.extra_cull_margin = 48.0
	add_child(_water)
	# Repères du bec et du dessous des griffes dans la pose de référence.
	for i in 6:
		_drop(2.2 + i * 0.84, _neck, _head, Vector3(23.26, 12.69, 6.23))
		_drop(2.9 + i * 0.75, _foreleg, _paw, Vector3(11.39, 3.57, 12.97))
		_drop(3.14 + i * 0.71, _foreleg, _paw, Vector3(13.59, 3.50, 9.38))
	_water.prepare()
	sample(0.0, false)


func _drop(t: float, base: int, tip: int, point: Vector3) -> void:
	_pose(t)
	var rest := _rig.get_bone_rest(base) * _rig.get_bone_rest(tip)
	var pose := _rig.get_bone_pose(base) * _rig.get_bone_pose(tip)
	_water.add_drop(t, pose * (rest.affine_inverse() * point))


func sample(seconds: float, reduced_motion: bool) -> void:
	var t := 0.0 if reduced_motion else fposmod(seconds, CYCLE)
	_pose(t)
	_water.visible = not reduced_motion
	if not reduced_motion:
		_water.sample(t, WATERLINE)


func _pose(t: float) -> void:
	# Le regard suit le bus un instant. Le menton se baisse après le cou.
	var neck := smoothstep(1.0, 4.4, t) * (1.0 - smoothstep(6.6, 10.1, t))
	var glance := smoothstep(2.2, 5.2, t) * (1.0 - smoothstep(7.5, 10.8, t))
	_rig.set_bone_pose_rotation(_neck, Quaternion(Vector3.UP, -0.13 * neck) * Quaternion(Vector3.BACK, 0.16 * neck))
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.UP, -0.21 * glance) * Quaternion(Vector3.BACK, -0.12 * glance))
	# L'épaule avance, le poignet se déplie avec un peu de retard puis la
	# patte revient effleurer l'eau. Les quatre rotations s'annulent au repos.
	var lift := smoothstep(1.8, 5.0, t) * (1.0 - smoothstep(5.8, 9.2, t))
	var curl := smoothstep(2.6, 5.6, t) * (1.0 - smoothstep(6.6, 9.7, t))
	_rig.set_bone_pose_rotation(_foreleg, Quaternion(Vector3(-0.6, 0.0, 0.8), 0.30 * lift))
	_rig.set_bone_pose_rotation(_paw, Quaternion(Vector3.BACK, 0.18 * curl))
