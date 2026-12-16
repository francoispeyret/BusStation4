extends Node3D
## Le Lapin écoute le vent. Les quatre appuis restent attachés à la racine du squelette.

const Body := preload("res://assets/giants/rabbit.glb")
const Terrain := preload("res://view/biomes/terrain.gd")
const CYCLE := 9.0
const AURORA := Vector3(-4.5, 35.0, 13.0)
const MOON := Vector3(20.0, 30.0, 6.5)

static var _fur: ShaderMaterial
var _rig: Skeleton3D
var _chest: int
var _head: int
var _left: int
var _right: int
var _muzzle: int
var _glow := OmniLight3D.new()
var _rim := OmniLight3D.new()


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_chest = _rig.find_bone("Chest")
	_head = _rig.find_bone("Head")
	_left = _rig.find_bone("EarLeft")
	_right = _rig.find_bone("EarRight")
	_muzzle = _rig.find_bone("Muzzle")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _fur:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_fur = ShaderMaterial.new()
		_fur.shader = preload("res://view/giants/cat.gdshader")
		_fur.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_fur.set_shader_parameter(&"rabbit", true)
	body.material_override = _fur
	body.extra_cull_margin = 48.0
	# Le reflet vert vient de la scène, le pelage reste blanc sous la lune.
	_glow.name = "RefletAurore"
	_glow.light_color = Color("#69ff93")
	_glow.light_specular = 0.0
	_glow.omni_range = 23.0
	_glow.omni_attenuation = 0.76
	add_child(_glow)
	# Contre-jour chaud sur le museau et la poitrine, du côté de la lune.
	_rim.name = "ClairDeLune"
	_rim.light_color = Color("#ffdbc1")
	_rim.light_specular = 0.0
	_rim.omni_range = 22.0
	_rim.omni_attenuation = 0.72
	_rim.light_energy = 9.0
	add_child(_rim)
	sample(0.0, true)


func sample(seconds: float, reduced_motion: bool) -> void:
	var clock := 0.0 if reduced_motion else seconds
	var t := fposmod(clock, CYCLE)
	var breath := smoothstep(0.6, 2.8, t) * (1.0 - smoothstep(3.1, 5.4, t))
	_rig.set_bone_pose_scale(_chest, Vector3(1.0 + 0.014 * breath, 1.0 + 0.023 * breath, 1.0 + 0.03 * breath))
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.BACK, 0.052 * breath))
	# Les oreilles s’orientent l’une après l’autre. Le museau entraîne les
	# moustaches avec lui, puis la pose de repos dure plus de quatre secondes.
	var listen := smoothstep(0.9, 2.0, t) * (1.0 - smoothstep(2.4, 4.1, t))
	var echo := smoothstep(1.9, 2.9, t) * (1.0 - smoothstep(3.2, 4.8, t))
	_rig.set_bone_pose_rotation(_left, Quaternion(Vector3.UP, -0.15 * listen) * Quaternion(Vector3.BACK, 0.104 * listen))
	_rig.set_bone_pose_rotation(_right, Quaternion(Vector3.UP, 0.16 * echo) * Quaternion(Vector3.FORWARD, 0.08 * echo))
	_rig.set_bone_pose_rotation(_muzzle, Quaternion(Vector3.BACK, 0.043 * echo * sin(11.0 * t)))
	# La source suit la même courbure que les facettes à l’approche du bus.
	_glow.position = AURORA
	_rim.position = MOON
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera:
		_glow.position.y += Terrain.ground_bend(_glow.global_position, camera)
		_rim.position.y += Terrain.ground_bend(_rim.global_position, camera)
	_glow.light_energy = 13.0 + 2.4 * sin(0.31 * clock)
