extends Node3D
## La place de l’horloge et le pouvoir ULTRA partagent le même chat tricolore.

const Body := preload("res://assets/giants/seated_cat.glb")
static var _fur: ShaderMaterial
static var _shade: Mesh
var _rig: Skeleton3D
var _chest: int
var _head: int
var _tail: int
var _foreleg: int
var _paw: int


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_chest = _rig.find_bone("Chest")
	_head = _rig.find_bone("Head")
	_tail = _rig.find_bone("Tail")
	_foreleg = _rig.find_bone("Foreleg")
	_paw = _rig.find_bone("Paw")
	var body := _rig.get_node("Body") as MeshInstance3D
	if not _fur:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_fur = ShaderMaterial.new()
		_fur.shader = preload("res://view/giants/cat.gdshader")
		_fur.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_fur.set_shader_parameter(&"edge_color", Color("#ffa95e", 0.45))
	body.material_override = _fur
	body.extra_cull_margin = 48.0


func add_contact_shadow() -> void:
	if not _shade:
		_shade = _make_shade()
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


func sample_spell(seconds: float, reduced_motion: bool, strike: float) -> void:
	var t := 0.0 if reduced_motion else seconds
	var breath := sin(TAU * t / 6.0)
	var sway := sin(TAU * t / 9.0)
	_rig.set_bone_pose_scale(_chest, Vector3(1.0, 1.0 + 0.035 * breath, 1.0 + 0.018 * breath))
	_rig.set_bone_pose_rotation(_tail, Quaternion(Vector3.UP, 0.115 * sway))
	var phase := fposmod(t, 7.2)
	var nod := smoothstep(1.7, 3.05, phase) * (1.0 - smoothstep(3.3, 5.0, phase))
	_rig.set_bone_pose_position(_head, _rig.get_bone_rest(_head).origin + Vector3.UP * 0.56 * nod)
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.LEFT, 0.16 * nod))
	var swing := 0.0 if reduced_motion else strike
	var lift := Quaternion(Vector3.FORWARD, 0.62 * swing) * Quaternion(Vector3.LEFT, 0.55 * swing)
	_rig.set_bone_pose_rotation(_foreleg, lift)
	_rig.set_bone_pose_rotation(_paw, Quaternion(Vector3.DOWN, 0.57 * swing))


# Bout de la patte dans le repère du chat, avant la symétrie du second pilote.
func paw_position() -> Vector3:
	var wrist := _rig.get_bone_pose(_foreleg) * _rig.get_bone_pose(_paw)
	return wrist * Vector3(1.03, -0.65, 2.42)


# Une ombre courte sous les appuis reste visible au crépuscule. La queue
# pivote sur le dallage sans déplacer le bassin ni les pattes avant.
static func _make_shade() -> Mesh:
	var shade := SurfaceTool.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/giants/moth_contacts.gdshader")
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	shade.set_material(paint)
	_spot(shade, Vector2(0, -3), Vector2(10, 8), 0.36)
	_spot(shade, Vector2(-0.2, 3.4), Vector2(3.2, 3.1), 0.54)
	_spot(shade, Vector2(4.1, 8.0), Vector2(3.2, 3.6), 0.80)
	_spot(shade, Vector2(7.4, 6.5), Vector2(3.2, 3.6), 0.80)
	for point: Vector2 in [Vector2(-7.7, -7.0), Vector2(-8.7, -3.2), Vector2(-8.7, 0.5), Vector2(-6.9, 3.8)]:
		_spot(shade, point, Vector2(3.6, 4.0), 0.66)
	return shade.commit()


static func _spot(shade: SurfaceTool, center: Vector2, radii: Vector2, opacity: float) -> void:
	shade.set_color(Color(1.0, 1.0, 1.0, opacity))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point := center + radii * corner
		shade.set_uv(corner)
		shade.add_vertex(Vector3(point.x, 0.045, point.y))
