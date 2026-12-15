extends MultiMeshInstance3D
## Une empreinte par pneu et par caisse, regroupées pour chaque joueur.

const Grid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const LIFT := 0.022 # Au-dessus du marquage, sous le châssis.

var _paint := ShaderMaterial.new()
var _body_z := 0.0
var _trailer_z := 0.0


func _ready() -> void:
	_paint.shader = preload("res://view/coach_contact.gdshader")
	_paint.render_priority = -98
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	var plane := PlaneMesh.new()
	plane.subdivide_width = 1
	plane.subdivide_depth = 2
	multimesh.mesh = plane
	# Le shader agrandit les plans et les courbe dans les cadrages lointains.
	extra_cull_margin = 6.0
	hide()


func mount(model: Dictionary) -> void:
	var count: int = model.wheels.size()
	multimesh.instance_count = count + (2 if model.has("trailer") else 1)
	for i in count:
		var scale_factor := clampf(float(model.wheels[i].radius) / 0.44, 0.8, 1.45)
		multimesh.set_instance_custom_data(i, Color(0.52 * scale_factor, 0.68 * scale_factor, 1.0))
	# Les deux caisses partagent la même origine avant la rotation de l’attelage.
	var width := 0.47 * float(model.width)
	var end := 0.485 * float(model.length)
	var joint := -float(model.jointZ) if model.has("trailer") else end
	_body_z = (joint - end) * 0.5
	multimesh.set_instance_custom_data(count, Color(width, (joint + end) * 0.5, 0.0))
	if model.has("trailer"):
		_trailer_z = (joint + end) * 0.5
		multimesh.set_instance_custom_data(count + 1, Color(width, (end - joint) * 0.5, 0.0))


func sample(run: Run, coach: Node3D, trailer: Node3D, wheels: Array[Node3D], opacity: float) -> void:
	_paint.set_shader_parameter(&"strength", opacity)
	var local := global_transform.affine_inverse()
	for i in wheels.size():
		_place(i, run, local * wheels[i].global_transform, 0.0)
	_place(wheels.size(), run, coach.transform, _body_z)
	if trailer:
		_place(wheels.size() + 1, run, local * trailer.global_transform, _trailer_z)


func _place(index: int, run: Run, pose: Transform3D, offset: float) -> void:
	# La chaussée défile dans le repère du joueur, y compris pour le second bus.
	var point := pose.origin + pose.basis.z * offset
	var z := run.road_z - point.z
	point.y = Grid.road_height(point.x - Road.road_x(z), z, run) + LIFT
	# Conserver le braquage sans faire tourner le plan avec la bande de roulement.
	var right := Vector3(pose.basis.x.x, 0.0, pose.basis.x.z).normalized()
	var flat := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	multimesh.set_instance_transform(index, Transform3D(flat, point))
