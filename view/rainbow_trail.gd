extends MeshInstance3D
## Ruban des bus Néon Disco et Licorne, mesuré le long du trajet du pare-chocs.

const Run := preload("res://arcade/run.gd")
const LENGTH := 5.0
const SAMPLE_SPACING := 0.18

var _strip := ImmediateMesh.new()
var _paint := ShaderMaterial.new()
var _path: Array[Transform3D] = []
var _run_id := 0
var _sequence := -1
var _last_z := 0.0


func _ready() -> void:
	mesh = _strip
	_paint.shader = preload("res://view/rainbow_trail.gdshader")
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	hide()


func reset() -> void:
	_path.clear()
	hide()


func render_run(run: Run, chassis: Transform3D, rear_z: float, opacity: float) -> void:
	var travel := run.road_z - _last_z
	if _run_id != run.get_instance_id() or _sequence != run.sequence or travel < 0.0 or travel > LENGTH:
		_path.clear()
		_run_id = run.get_instance_id()
		_sequence = run.sequence
	_last_z = run.road_z
	_paint.set_shader_parameter(&"opacity", opacity * smoothstep(0.0, 7.0, run.speed))
	var head := Transform3D(chassis.basis.orthonormalized(), chassis * Vector3(0, 0.59, rear_z))
	if travel == 0.0 and not _path.is_empty() and _path[0].is_equal_approx(head):
		return
	# Rester dans le repère local de chaque joueur, même loin du départ.
	for i in _path.size():
		_path[i].origin.z += travel
	# À basse vitesse, ne garder qu’un échantillon par intervalle parcouru.
	if _path.size() > 1 and _path[0].origin.distance_to(_path[1].origin) < SAMPLE_SPACING:
		_path.pop_front()
	_path.push_front(head)
	_strip.clear_surfaces()
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	_row(head, 0.0)
	var distance := 0.0
	for i in range(1, _path.size()):
		var before := _path[i - 1]
		var after := _path[i]
		var step := before.origin.distance_to(after.origin)
		if distance + step >= LENGTH:
			_row(before.interpolate_with(after, (LENGTH - distance) / step), 1.0)
			_path.resize(i + 1)
			distance = LENGTH
			break
		distance += step
		_row(after, distance / LENGTH)
	# Au premier dessin, prolonger le dernier cap connu jusqu’à cinq mètres.
	if distance < LENGTH:
		var last: Transform3D = _path.back()
		last.origin += last.basis.z * (LENGTH - distance)
		_row(last, 1.0)
	_strip.surface_end()
	show()


func _row(pose: Transform3D, progress: float) -> void:
	var right := pose.basis.x * lerpf(0.93, 1.08, progress)
	_strip.surface_set_uv(Vector2(0, progress))
	_strip.surface_add_vertex(pose.origin - right)
	_strip.surface_set_uv(Vector2(1, progress))
	_strip.surface_add_vertex(pose.origin + right)
