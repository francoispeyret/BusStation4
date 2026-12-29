extends Node3D
## Les os des flancs et de la queue laissent le ventre et les doigts au repos.
## La volute se détache dans le repère du rocher, sans suivre le retour du cou.

const Body := preload("res://assets/giants/salamander.glb")
const Caldera := preload("res://view/biomes/caldera.gd")
const Steam := Caldera.Steam
const NOSE := Vector3(22.49, 13.17, 3.56)
const FEET := [Vector3(2.70, 2.44, 19.50), Vector3(-18.06, 0.66, 17.28),
	Vector3(15.47, 0.76, -4.87), Vector3(-5.14, 1.00, -6.58)]
const PERIOD := 5.4
const RELEASE := 1.55

static var _shelf: Mesh
static var _skin: ShaderMaterial
var _rig: Skeleton3D
var _head: int
var _chest: int
var _tail: int
var _tip: int
var _ring := Steam.new(Steam.Kind.RING)
var _thread := Steam.new(Steam.Kind.THREAD)


func _init() -> void:
	var model := Body.instantiate()
	model.name = "Corps"
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_head = _rig.find_bone("Head")
	_chest = _rig.find_bone("Chest")
	_tail = _rig.find_bone("Tail")
	_tip = _rig.find_bone("Tip")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _skin:
		var source := body.get_active_material(0) as StandardMaterial3D
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://view/giants/cat.gdshader")
		_skin.set_shader_parameter("albedo_texture", source.albedo_texture)
		_skin.set_shader_parameter("edge_color", Color("#ff9a45", 0.43))
		_shelf = _build_shelf()
	body.material_override = _skin
	body.extra_cull_margin = 48.0
	var shelf := MeshInstance3D.new()
	shelf.name = "Promontoire"
	shelf.mesh = _shelf
	shelf.extra_cull_margin = 48.0
	add_child(shelf)
	add_child(_ring)
	add_child(_thread)
	sample(0.0, true)


func _lift(t: float) -> float:
	return 0.116 * smoothstep(0.0, 1.15, t) * (1.0 - smoothstep(1.7, 3.5, t))


func nostrils(t: float) -> Vector3:
	var neck := _rig.get_bone_rest(_head).origin
	return neck + (NOSE - neck).rotated(Vector3.BACK, _lift(t))


func sample(seconds: float, reduced_motion: bool) -> void:
	var t := 0.0 if reduced_motion else fposmod(seconds + 2.15, PERIOD)
	var breath := sin(TAU * t / PERIOD)
	_rig.set_bone_pose_rotation(_head, Quaternion(Vector3.BACK, _lift(t)))
	_rig.set_bone_pose_scale(_chest, Vector3(1.0, 1.0 + 0.048 * breath, 1.0 + 0.022 * breath))
	_rig.set_bone_pose_rotation(_tail, Quaternion(Vector3.UP, 0.019 * breath))
	_rig.set_bone_pose_rotation(_tip, Quaternion(Vector3.UP, 0.068 * sin(2.0 * TAU * t / PERIOD)))
	_ring.visible = t > 0.86 and t < 4.65
	_thread.visible = t > 0.74 and t < RELEASE
	if not _ring.visible and not _thread.visible:
		return
	var age := maxf(0.0, t - RELEASE)
	var puff := smoothstep(0.74, RELEASE, t)
	var origin := nostrils(minf(t, RELEASE))
	var drift := Vector3(5.2, 2.5, -0.65) * puff + Vector3(2.98, 1.88, -0.71) * age
	var growth := (1.84 * puff + age * 1.02) * (1.0 - smoothstep(3.88, 4.65, t))
	var tilt := Basis(Vector3.UP, -0.56) * Basis(Vector3.RIGHT, 0.44 + 0.08 * age)
	_ring.transform = Transform3D(tilt.scaled(Vector3.ONE * maxf(0.001, growth)), origin + drift)
	if _thread.visible:
		var length := maxf(0.001, drift.length() * (1.0 - smoothstep(1.32, RELEASE, t)))
		var rotation := Basis(Quaternion(Vector3.RIGHT, drift.normalized()))
		_thread.transform = Transform3D(rotation.scaled(Vector3.ONE * length), origin)


static func _build_shelf() -> Mesh:
	var paint := Caldera.Paint.new()
	for i in range(-5, 5):
		for j in range(-5, 6):
			var top := Vector3(i * 5.0, 0, (j + 0.5 * (i & 1)) * 5.74)
			var radius := Vector2(top.x / 26.0, (top.z - 1.0) / 29.0).length()
			if radius > 1.06:
				continue
			var edge := smoothstep(0.55, 1.1, radius)
			top.y = -0.13 - edge * (3.4 + 0.98 * sin(i * 3 + j * 7))
			var support := false
			for foot: Vector3 in FEET:
				if Vector2(foot.x - top.x, foot.z - top.z).length() < 5.8:
					top.y = (foot.y - 0.104) / 1.013
					support = true
			Caldera.column(paint, top, 3.45, top.y + 8.0, posmod(i + j, 4), true)
			if not support and edge > 0.25 and posmod(i + j, 3) == 1:
				Caldera.cushion(paint, top, 2.65)
	var mesh := paint.mesh()
	var stone := Caldera.Paint.PAINT.duplicate() as ShaderMaterial
	stone.set_shader_parameter("pigment_fill", 0.40)
	mesh.surface_set_material(0, stone)
	return mesh
