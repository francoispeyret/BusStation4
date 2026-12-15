extends Node3D
## Le point d’appui du chat est le faîtage. La patte se replie puis revient au cadran.

const Body := preload("res://assets/giants/cat.glb")
const Shape := preload("res://view/biomes/faceted_mesh.gd")

static var _fur: ShaderMaterial
static var _whiskers: Mesh

var _rig: Skeleton3D
var _head: int
var _muzzle := MeshInstance3D.new()
var _chest: int
var _tail: int
var _foreleg: int
var _paw: int


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_head = _rig.find_bone("Head")
	_chest = _rig.find_bone("Chest")
	_tail = _rig.find_bone("Tail")
	_foreleg = _rig.find_bone("Foreleg")
	_paw = _rig.find_bone("Paw")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _fur:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_fur = ShaderMaterial.new()
		_fur.shader = preload("res://view/giants/cat.gdshader")
		_fur.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_fur.set_shader_parameter(&"edge_color", Color("#ffa95e", 0.52))
		_whiskers = _make_whiskers()
	body.material_override = _fur
	body.extra_cull_margin = 48.0
	_muzzle.name = "Moustaches"
	_muzzle.mesh = _whiskers
	_muzzle.extra_cull_margin = 48.0
	_muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_muzzle)


func sample(seconds: float, reduced_motion: bool) -> void:
	var breath := sin(TAU * seconds / 6.0)
	var sway := sin(TAU * seconds / 9.0)
	var amount := 0.0 if reduced_motion else 1.0
	_rig.set_bone_pose_scale(_chest, Vector3(1.0, 1.0 + 0.035 * amount * breath, 1.0 + 0.018 * amount * breath))
	_rig.set_bone_pose_rotation(_tail, Quaternion(Vector3.BACK, 0.115 * amount * sway))
	# Il lève le menton, marque un bref arrêt, puis repose la tête sur
	# les tuiles pendant 3,9 s. Les moustaches suivent le même pivot.
	var t := fposmod(seconds, 7.2)
	var nod := amount * smoothstep(1.7, 3.05, t) * (1.0 - smoothstep(3.3, 5.0, t))
	var rest := _rig.get_bone_rest(_head)
	var tilt := Quaternion(Vector3(-0.94, 0.0, -0.34).normalized(), 0.16 * nod)
	var head := Transform3D(Basis(tilt), rest.origin + Vector3.UP * 0.56 * nod)
	_rig.set_bone_pose(_head, head)
	_muzzle.transform = head * rest.affine_inverse()
	# Le coude ramène l’avant-bras vers le museau. Le poignet suit avec
	# un léger retard. La patte reste ensuite tendue pendant la pause.
	var phase := TAU * minf(t / 4.5, 1.0)
	var lift := amount * smoothstep(0.04, 1.0, 0.5 - 0.5 * cos(phase))
	var curl := amount * smoothstep(0.04, 1.0, 0.5 - 0.5 * cos(phase - 0.32))
	var hinge := Vector3(0.6, 0.0, 0.8)
	var turn := Quaternion(Vector3.UP, 0.42 * lift) * Quaternion(hinge, -0.26 * lift)
	_rig.set_bone_pose_rotation(_foreleg, turn)
	_rig.set_bone_pose_rotation(_paw, Quaternion(hinge, curl))


static func _make_whiskers() -> Mesh:
	var shape := Shape.new()
	for side: int in [-1, 1]:
		for row in 3:
			var start := Vector3(-7.12 + side * 0.88, 0.17 + row * 0.22, 7.18)
			var last := start
			for i in range(1, 6):
				var t := i / 5.0
				var next := start + Vector3(side * 5.3 * t, (row - 1.45) * t + 0.45 * sin(t * PI), 1.4 * t)
				shape.tube(last, next, 0.046 - 0.006 * (i - 1), 0.046 - 0.006 * i, Color("#ffeac9"), 4)
				last = next
	return shape.mesh()
