extends Node3D
## Le déplacement est échantillonné dans les mètres du parcours. Le même
## instant de conduite redonne exactement la même pose et les mêmes gouttes.

const Body := preload("res://assets/giants/whale.glb")
const Spray := preload("res://view/giants/whale_water.gd")
const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const WATER_Y: float = Terrain.WATER_LEVELS["bridge"] + Terrain.GROUND_Y
const EMERGENCE := 150.0
const SPAN := 180.0
const HALF_WIDTH := 70.0
const APEX := 37.0
const RISE := 73.0

static var _skin: ShaderMaterial
var _body := Body.instantiate() as Node3D
var _water := Spray.new()
var _rig: Skeleton3D
var _rest: Vector3


func _init() -> void:
	_body.name = "Corps"
	add_child(_body)
	_rig = _body.get_node("Rig/Skeleton3D")
	var mesh: MeshInstance3D = _rig.get_node("Body")
	if not _skin:
		var surface := mesh.get_active_material(0) as StandardMaterial3D
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://view/giants/cat.gdshader")
		_skin.set_shader_parameter(&"albedo_texture", surface.albedo_texture)
		_skin.set_shader_parameter(&"whale", true)
		_skin.set_shader_parameter(&"water_height", WATER_Y)
	mesh.material_override = _skin
	mesh.extra_cull_margin = 42.0
	add_child(_water)


func configure(center_z: float) -> void:
	_rest = Vector3(Road.road_x(center_z + 12.0) - Road.road_x(center_z) - 55.0, WATER_Y + 2.4, -12.0)
	# Les remous restent aux deux intersections de la parabole avec la mer.
	var impact := HALF_WIDTH * sqrt((APEX - WATER_Y) / RISE)
	_water.configure(Vector3(-impact, WATER_Y, 0.0), Vector3(impact, WATER_Y, 0.0))


static func phase(ahead: float) -> float:
	return (EMERGENCE - ahead) / SPAN


func sample(ahead: float, reduced_motion: bool) -> void:
	var t := phase(ahead)
	_water.visible = not reduced_motion
	if reduced_motion:
		# La tête et le dos émergent à gauche, visibles depuis la caméra de conduite.
		_body.show()
		_body.position = _rest
		_body.basis = Basis(Vector3.UP, 0.48) * Basis(Vector3.BACK, 0.27)
		_pose(0.5)
		return
	_water.sample(t)
	_body.visible = t >= -0.10 and t <= 1.10
	if not _body.visible:
		return
	# Dans le plan vertical du saut, le corps suit la tangente à la parabole.
	var u := 2.0 * t - 1.0
	_body.position = Vector3(HALF_WIDTH * u, APEX - RISE * u * u, 0.0)
	_body.basis = Basis(Vector3.BACK, atan2(-2.0 * RISE * u, HALF_WIDTH))
	_pose(t)


func _pose(t: float) -> void:
	# Maintenir la poussée jusqu’à la sortie de la queue pour que ses
	# deux lobes traversent la même gerbe que le corps.
	var stroke := smoothstep(-0.09, 0.075, t) - smoothstep(0.075, 0.48, t)
	var arch := sin(PI * clampf(t, 0.0, 1.0))
	var dive := smoothstep(0.46, 0.8, t)
	var beat := sin(TAU * (t - 0.04))
	_turn("Chest", Vector3.BACK, -0.12 * arch - 0.09 * dive + 0.04 * beat)
	_turn("Spine", Vector3.BACK, 0.13 * arch - 0.21 * stroke)
	_turn("Peduncle", Vector3.BACK, 0.10 * arch - 0.32 * stroke + 0.10 * beat)
	_turn("Flukes", Vector3.BACK, 0.36 * sin(TAU * (t - 0.19)) - 0.57 * stroke)
	var sweep := 0.27 * cos(2.0 * TAU * t) + 0.03
	var curl := 0.23 * cos(2.0 * TAU * (t - 0.08))
	_turn("NearFin", Vector3.RIGHT, sweep + 0.085 * beat)
	_turn("FarFin", Vector3.RIGHT, -sweep + 0.085 * beat)
	_turn("NearTip", Vector3.RIGHT, curl)
	_turn("FarTip", Vector3.RIGHT, -curl)


func _turn(bone: StringName, axis: Vector3, angle: float) -> void:
	_rig.set_bone_pose_rotation(_rig.find_bone(bone), Quaternion(axis, angle))
