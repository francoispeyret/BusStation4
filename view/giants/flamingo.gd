extends Node3D
## Le pied droit reste sur le fond. Le bec décrit sa propre trajectoire
## en suivant l'empilement des huit vertèbres et de la tête.

const Body := preload("res://assets/giants/flamingo.glb")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const Ripples := preload("res://view/giants/turtle_water.gd")
const WATERLINE := 1.96224
const PERIOD := 8.0
const DIP := 2.8
const RISE := 5.35
# Rotations locales de Chest à Head. Les changements de signe conservent
# la double courbure du cou devant le poitrail, même au ras de la saumure.
const DRINK := [10.0, 56.0, 66.0, 63.0, 8.0, -51.0, -53.0, 7.0, 9.0, -63.0]
# Sommet le plus bas du bord noir, dans le repère de la tête inclinée.
const TIP := Vector3(-0.010, -5.838, 6.202)
const ANKLE := Vector3(-2.575, WATERLINE, -2.302)
static var _plumage: ShaderMaterial
static var _salt: Mesh
var _rig: Skeleton3D
var _chain := PackedInt32Array()
var _crystals := MeshInstance3D.new()
var _waves := Ripples.new()
var _foot := Ripples.new()
var beak: Vector3
var impact: Vector3


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Flamant/Skeleton3D")
	model.get_node("Flamant").name = "Rig"
	var plumage: MeshInstance3D = _rig.get_node("Plumage")
	plumage.name = "Body"
	if not _plumage:
		var source := plumage.get_active_material(0) as StandardMaterial3D
		_plumage = ShaderMaterial.new()
		_plumage.shader = preload("res://view/giants/cat.gdshader")
		_plumage.set_shader_parameter(&"albedo_texture", source.albedo_texture)
		_plumage.set_shader_parameter(&"edge_color", Color("#ffb995", 0.35))
		_salt = _make_salt(plumage.mesh)
	plumage.material_override = _plumage
	plumage.extra_cull_margin = 48.0
	# La copie projetée partage la peau, le maillage et la pose de l'oiseau.
	var mirror := MeshInstance3D.new()
	mirror.name = "Reflet"
	mirror.mesh = plumage.mesh
	mirror.skin = plumage.skin
	mirror.skeleton = plumage.skeleton
	mirror.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mirror.extra_cull_margin = 84.0
	var reflection := ShaderMaterial.new()
	reflection.shader = preload("res://view/giants/flamingo_reflection.gdshader")
	reflection.set_shader_parameter(&"albedo_texture", _plumage.get_shader_parameter(&"albedo_texture"))
	reflection.set_shader_parameter(&"waterline", WATERLINE)
	mirror.material_override = reflection
	_rig.add_child(mirror)
	_crystals.name = "FleurDeSel"
	_crystals.mesh = _salt
	_crystals.extra_cull_margin = 48.0
	add_child(_crystals)
	_chain.append(_rig.find_bone("Chest"))
	for i in range(1, 9):
		_chain.append(_rig.find_bone("Neck%02d" % i))
	_chain.append(_rig.find_bone("Head"))
	# La jambe proche du spectateur remonte vers l'arrière. La palme
	# revient sous l'aile, à l'écart de la cheville d'appui.
	_rig.set_bone_pose_rotation(_rig.find_bone("ThighL"), Quaternion(Vector3.RIGHT, deg_to_rad(68.0)))
	_rig.set_bone_pose_rotation(_rig.find_bone("ShinL"), Quaternion(Vector3.RIGHT, deg_to_rad(-119.0)))
	_rig.set_bone_pose_rotation(_rig.find_bone("FootL"), Quaternion(Vector3.RIGHT, deg_to_rad(111.0)))
	_pose(1.0)
	impact = Vector3(beak.x, WATERLINE, beak.z)
	add_child(_waves)
	for i in 5:
		_waves.add_drop(DIP + i * 0.54, impact)
	_waves.prepare()
	_foot.name = "Cheville"
	_foot.position = ANKLE
	_foot.scale = Vector3.ONE * 0.36
	add_child(_foot)
	for i in 5:
		_foot.add_drop(i * 0.89, Vector3.ZERO)
	_foot.prepare()
	sample(0.0, true)


func sample(seconds: float, reduced_motion: bool) -> void:
	# La pose des animations réduites garde le contact, sans mouvement.
	var t := DIP + 1.72 if reduced_motion else fposmod(seconds + 0.6, PERIOD)
	var dip := smoothstep(0.4, DIP, t) * (1.0 - smoothstep(RISE, 7.56, t))
	_pose(lerpf(0.64, 1.0, dip))
	_waves.sample(t, WATERLINE)
	_foot.sample(1.61 if reduced_motion else 1.79 + fposmod(seconds, 1.78), 0.0)


func _pose(amount: float) -> void:
	var pose := Transform3D.IDENTITY
	for i in _chain.size():
		var bone := _chain[i]
		var angle := deg_to_rad(float(DRINK[i])) * amount
		_rig.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, angle))
		pose = pose * _rig.get_bone_pose(bone)
		if i == 0:
			_crystals.transform = pose
	beak = pose * TIP


static func _make_salt(mesh: Mesh) -> Mesh:
	# S'ancrer sur les sommets du dos du GLB, dans le repère du thorax.
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var positions := {}
	for v in vertices:
		if absf(v.x) < 3.2 and absf(v.z) < 4.1 and v.y > 28.1 and v.y < 29.3:
			positions[v] = true
	var candidates := positions.keys()
	var paint := Paint.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1909
	for i in mini(52, candidates.size()):
		var point: Vector3 = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		var size := rng.randf_range(0.21, 0.54)
		paint.box(point - Vector3.UP * 17.8, Vector3(size, size * 1.2, size), Color("#fff9eb"), i * 0.57)
	var result := paint.mesh()
	var light := Paint.PAINT.duplicate() as ShaderMaterial
	light.set_shader_parameter("pigment_fill", 0.74)
	result.surface_set_material(0, light)
	return result
