extends Node3D
## Le Chat assis de la place garde ses pattes au sol en suivant le bus.

const Body := preload("res://assets/giants/seated_cat.glb")
static var _fur: ShaderMaterial
static var _iris: ShaderMaterial
static var _shade: Mesh
var _rig: Skeleton3D
var _chest: int
var _head: int
var _tail: int


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_chest = _rig.find_bone("Chest")
	_head = _rig.find_bone("Head")
	_tail = _rig.find_bone("Tail")
	var body := _rig.get_node("Body") as MeshInstance3D
	var eyes := _rig.get_node("Eyes") as MeshInstance3D
	if not _fur:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_fur = ShaderMaterial.new()
		_fur.shader = preload("res://view/giants/cat.gdshader")
		_fur.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_fur.set_shader_parameter(&"edge_color", Color("#ffa95e", 0.45))
		# Les iris portent leurs couleurs aux sommets et gardent leurs normales lisses.
		_iris = ShaderMaterial.new()
		_iris.shader = preload("res://view/passenger.gdshader")
		_iris.set_shader_parameter(&"scenery", true)
		_iris.set_shader_parameter(&"daylight_fill", 0.60)
		_shade = _make_shade()
	body.material_override = _fur
	body.extra_cull_margin = 48.0
	eyes.material_override = _iris
	eyes.extra_cull_margin = body.extra_cull_margin
	var contact := MeshInstance3D.new()
	contact.mesh = _shade
	contact.extra_cull_margin = 48.0
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)


func sample(seconds: float, reduced_motion: bool, bus: Vector3) -> void:
	var t := 0.0 if reduced_motion else seconds
	var breath := sin(TAU * t / 5.6)
	var sway := sin(TAU * t / 7.8)
	_rig.set_bone_pose_scale(_chest, Vector3(1.0 + 0.014 * breath, 1.0 + 0.019 * breath, 1.0 + 0.025 * breath))
	_rig.set_bone_pose_rotation(_tail, Quaternion(Vector3.UP, 0.075 * sway))
	# Au repos, le museau est déjà légèrement tourné vers l’approche du bus.
	var toward := bus - _rig.get_bone_rest(_head).origin
	var yaw := clampf(atan2(toward.x, toward.z) + 0.18, -0.42, 0.55)
	var pitch := clampf(atan2(-toward.y, Vector2(toward.x, toward.z).length()) - 0.16, -0.10, 0.30)
	var look := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.BACK, 0.055 * sway)
	_rig.set_bone_pose_rotation(_head, Quaternion.IDENTITY if reduced_motion else look)


# Une ombre courte sous les appuis reste visible au crépuscule. La queue
# pivote sur le dallage sans déplacer le bassin ni les pattes avant.
static func _make_shade() -> Mesh:
	var shade := SurfaceTool.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/giants/moth_contacts.gdshader")
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	shade.set_material(paint)
	_spot(shade, Vector2(0, -3), Vector2(10, 8), 0.36)
	_spot(shade, Vector2(-1.3, 1.8), Vector2(3.2, 3.1), 0.54)
	_spot(shade, Vector2(2.4, 4.6), Vector2(3.2, 3.6), 0.80)
	_spot(shade, Vector2(5.9, 4.1), Vector2(3.2, 3.6), 0.80)
	for point: Vector2 in [Vector2(-8.4, 0.0), Vector2(-8.5, 4.0), Vector2(-7.3, 7.8), Vector2(-5.3, 10.8)]:
		_spot(shade, point, Vector2(3.6, 4.0), 0.66)
	return shade.commit()


static func _spot(shade: SurfaceTool, center: Vector2, radii: Vector2, opacity: float) -> void:
	shade.set_color(Color(1.0, 1.0, 1.0, opacity))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point := center + radii * corner
		shade.set_uv(corner)
		shade.add_vertex(Vector3(point.x, 0.045, point.y))
