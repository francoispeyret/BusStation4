extends Node3D
## Le Cerf étire le cou vers la route, les quatre sabots au sol.

const Body := preload("res://assets/giants/stag.glb")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
# Ancrages sur les plages de mousse de chaque bois au repos (XYZ, hauteur en mètres).
const SAPLINGS := [
	Vector4(9.3, 23.3, 4.1, 1.65), Vector4(8.5, 23.9, 6.3, 1.25),
	Vector4(6.9, 25.0, 7.8, 3.1), Vector4(6.1, 25.3, 9.0, 1.25),
	Vector4(4.6, 25.6, 10.4, 2.0), Vector4(4.0, 25.5, 12.3, 1.25),
	Vector4(5.9, 30.8, 14.3, 1.65), Vector4(4.5, 30.1, 15.0, 2.85),
	Vector4(3.2, 29.1, 16.2, 1.35), Vector4(2.1, 28.6, 16.7, 2.15),
	Vector4(0.7, 28.6, 17.8, 3.25), Vector4(0.3, 28.8, 18.9, 1.1),
	Vector4(14.5, 21.2, -2.8, 1.25), Vector4(16.6, 22.1, -4.3, 2.1),
	Vector4(17.0, 22.1, -5.7, 1.35), Vector4(19.5, 22.6, -7.8, 2.85),
	Vector4(20.3, 23.0, -10.0, 1.35), Vector4(21.8, 22.5, -11.5, 2.35),
	Vector4(23.5, 27.7, -10.0, 1.4), Vector4(24.0, 27.0, -11.4, 2.65),
	Vector4(24.5, 25.8, -13.1, 1.35), Vector4(24.9, 24.7, -14.8, 1.85),
	Vector4(26.1, 24.5, -15.8, 3.0),
]

static var _coat: ShaderMaterial
static var _grove: MultiMesh
static var _swarm: MultiMesh

var _rig: Skeleton3D
var _head: int
var _chest: int
var _tail: int
var _trees := MultiMeshInstance3D.new()
var _lights := MultiMeshInstance3D.new()


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_head = _rig.find_bone("Head")
	_chest = _rig.find_bone("Chest")
	_tail = _rig.find_bone("Tail")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _coat:
		# Comme pour le Chat, le shader recalcule les normales des triangles
		# après l’animation et la projection sur la courbure de la route.
		var fur := body.get_active_material(0) as StandardMaterial3D
		_coat = ShaderMaterial.new()
		_coat.shader = preload("res://view/giants/cat.gdshader")
		_coat.set_shader_parameter(&"albedo_texture", fur.albedo_texture)
		_coat.set_shader_parameter(&"edge_color", Color("#ffcc6d", 0.52))
		_grove = _make_grove()
		_swarm = _make_swarm()
	body.material_override = _coat
	body.extra_cull_margin = 48.0
	_trees.name = "Sapins"
	_trees.multimesh = _grove
	_trees.extra_cull_margin = 48.0
	add_child(_trees)
	_lights.name = "Lucioles"
	_lights.multimesh = _swarm
	_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lights.extra_cull_margin = 48.0
	add_child(_lights)


func sample(seconds: float, reduced_motion: bool) -> void:
	# La tête se relève à l’inspiration, s’oriente vers le bus, marque
	# un arrêt, puis retrouve sa pose basse avant le prochain passage.
	var t := 0.0 if reduced_motion else fposmod(seconds, 10.0)
	var breath := smoothstep(1.0, 3.9, t) * (1.0 - smoothstep(4.3, 7.8, t))
	var lift := smoothstep(1.55, 3.9, t) * (1.0 - smoothstep(4.65, 7.4, t))
	var turn := smoothstep(2.25, 4.2, t) * (1.0 - smoothstep(4.75, 6.9, t))
	var rest := _rig.get_bone_rest(_head)
	var tilt := Basis(Vector3.UP, -0.075 * turn) * Basis(Vector3.BACK, 0.15 * lift)
	var head := Transform3D(tilt, rest.origin + Vector3.UP * 0.45 * lift)
	_rig.set_bone_pose(_head, head)
	_trees.transform = head * rest.affine_inverse()
	_rig.set_bone_pose_scale(_chest, Vector3(1.0, 1.0 + 0.025 * breath, 1.0 + 0.02 * breath))
	var swish := smoothstep(3.1, 4.05, t) * (1.0 - smoothstep(4.05, 5.6, t))
	_rig.set_bone_pose_rotation(_tail, Quaternion(Vector3.UP, 0.23 * swish))
	_lights.visible = not reduced_motion


static func _make_grove() -> MultiMesh:
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = Conifers.make("forest", 0)
	trees.instance_count = SAPLINGS.size()
	for i in SAPLINGS.size():
		var tree: Vector4 = SAPLINGS[i]
		var base := Vector3(tree.x, tree.y - 0.12, tree.z)
		var orientation := Basis(Vector3.UP, 2.4 * i).scaled(Vector3.ONE * tree.w)
		trees.set_instance_transform(i, Transform3D(orientation, base))
	return trees


static func _make_swarm() -> MultiMesh:
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://view/giants/fireflies.gdshader")
	var sprite := QuadMesh.new()
	sprite.material = glow
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.mesh = sprite
	swarm.instance_count = 48
	var rng := RandomNumberGenerator.new()
	rng.seed = 243
	for i in swarm.instance_count:
		var point := Vector3(rng.randf_range(19, 30), rng.randf_range(2, 20), rng.randf_range(-6, 13))
		swarm.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
	return swarm
