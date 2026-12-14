extends Node3D
## Le bélier de la campagne regarde vers +X. Les quatre sabots reposent à Y = 0.

const Model := preload("res://assets/giants/ram.glb")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const HONEY := Color("#ffad31")
const LIPS := Vector3(21.9, 19.35, 0.0)

static var _paint: ShaderMaterial
static var _gold: ShaderMaterial
static var _breeze_mesh: Mesh

var _rig: Skeleton3D
var _head: int
var _fleece: int
var _neck := Node3D.new()
var _breeze := MeshInstance3D.new()


func _init() -> void:
	var model := Model.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_head = _rig.find_bone("Head")
	_fleece = _rig.find_bone("Fleece")
	var body: MeshInstance3D = _rig.get_node("Body")
	if not _paint:
		var wool := body.get_active_material(0) as StandardMaterial3D
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/giants/ram.gdshader")
		_paint.set_shader_parameter(&"albedo_texture", wool.albedo_texture)
		_gold = ShaderMaterial.new()
		_gold.shader = _paint.shader
		_gold.set_shader_parameter(&"golden_wind", true)
		_gold.set_shader_parameter(&"oil_brush", preload("res://view/biomes/oil_strokes.png"))
		_breeze_mesh = _breath()
	body.material_override = _paint
	body.extra_cull_margin = 48.0
	_neck.name = "Cou"
	add_child(_neck)
	_breeze.name = "Souffle"
	_breeze.mesh = _breeze_mesh
	_breeze.extra_cull_margin = 48.0
	_breeze.material_override = _gold
	_breeze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_neck.add_child(_breeze)
	sample(0.0, false)


func sample(seconds: float, reduced_motion: bool) -> void:
	var phase := fposmod(seconds / 7.5, 1.0)
	var lift := -cos(TAU * phase)
	var amount := 0.25 if reduced_motion else 1.0
	# La toison se gonfle au-dessus des pattes fixées à l'os racine.
	_rig.set_bone_pose_scale(_fleece, Vector3(1.0, 1.0 + 0.022 * amount * lift, 1.0 + 0.036 * amount * lift))
	# La tête et son souffle partagent le même pivot, même hors de l'arbre de scène.
	var pivot := _rig.get_bone_rest(_head).origin
	_neck.position = pivot + Vector3.UP * 0.25 * amount * lift
	_neck.rotation.z = amount * (0.095 * lift + 0.024 * sin(TAU * phase * 2.0))
	_rig.set_bone_pose(_head, _neck.transform)
	var exhale := smoothstep(0.25, 0.52, phase) * (1.0 - smoothstep(0.67, 0.92, phase))
	_breeze.visible = not reduced_motion and exhale > 0.01
	_breeze.position = LIPS - pivot + Vector3.RIGHT * 10.0 * smoothstep(0.64, 0.92, phase)
	_breeze.scale = Vector3.ONE * maxf(0.01, exhale)


# Relier les anneaux perpendiculaires à la tangente, sans coutures aux coudes.
static func _sweep(m: Paint, points: PackedVector3Array, widths: PackedFloat32Array, pigment: Color, sides: int) -> void:
	var last := PackedVector3Array()
	for i in points.size():
		var tangent := points[maxi(i - 1, 0)].direction_to(points[mini(i + 1, points.size() - 1)])
		var across := Vector3.BACK.cross(tangent).normalized()
		var outward := tangent.cross(across)
		var ring := PackedVector3Array()
		for j in sides:
			var theta := TAU * j / sides
			ring.append(points[i] + widths[i] * (cos(theta) * outward + sin(theta) * across))
		if i == 0:
			m.cap(ring, points[i], pigment, false)
		else:
			m.bands(last, ring, pigment)
		last = ring
	m.cap(last, points[-1], pigment, true)


static func _breath() -> Mesh:
	var m := Paint.new()
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 19:
		var t := float(i) / 18.0
		var point := Vector3(12.0 * t, 3.0 * sin(t * PI * 0.85) - 0.36, 0.4 * sin(t * TAU))
		points.append(point)
		widths.append(0.015 + 0.073 * sin(PI * t))
		if i > 2 and i < 17:
			var plume := 1.0 if i % 2 else -1.0
			var tip := point + Vector3(-1.04, plume * 0.48 * sin(t * PI), 0.27)
			m.leaf(point, tip, 0.145, Color("#ffdc7f"))
			if i % 3 == 0:
				m.oval(tip + Vector3(0, plume * 0.34, 0), Vector3(0.22, 0.08, 0.11), HONEY, 4)
	_sweep(m, points, widths, Color("#fffcdc"), 4)
	return m.mesh()
