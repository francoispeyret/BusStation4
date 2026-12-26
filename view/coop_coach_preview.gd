extends TextureRect
## Vue de catalogue issue des mêmes maillages et du même masque que le garage.

const AlpinStyle := preload("res://view/alpin_style.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const SILHOUETTE := preload("res://view/garage_silhouette.gdshader")

var _stage := SubViewport.new()
var _body := Node3D.new()
var _camera := Camera3D.new()
var _mask := ShaderMaterial.new()
var _coach := ""
var _style := Vector3i.ZERO
var _locked := false
var viewpoint := Vector3(15, 9.5, -12)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_mask.shader = SILHOUETTE
	_stage.size = Vector2i(300, 144)
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_stage)
	_stage.add_child(_body)
	_stage.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d7e9ef")
	environment.ambient_light_energy = 0.63
	_camera.environment = environment
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -145, 0)
	light.light_color = Color("#fff3da")
	light.light_energy = 1.15
	_stage.add_child(light)
	texture = _stage.get_texture()


func show_coach(spec: Dictionary, locked: bool, style := Vector3i.ZERO) -> void:
	var id: String = spec.get("id", "")
	if id != "alpin":
		style = Vector3i.ZERO
	if id == _coach and locked == _locked and _style == style:
		return
	_coach = id
	_locked = locked
	_style = style
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if not id.is_empty():
		_add_part(id)
		for joint: Dictionary in spec.get("joints", {}).values():
			_add_part(joint.key)
		if spec.has("trailer"):
			_add_part(spec.trailer)
		for wheel: Dictionary in spec.wheels:
			_add_part(wheel.key, Vector3(wheel.x, wheel.y, -wheel.z))
		_frame_bus()
	_stage.render_target_update_mode = SubViewport.UPDATE_ONCE


func _add_part(key: String, offset := Vector3.ZERO) -> void:
	var part := MeshInstance3D.new()
	part.mesh = PaintedMesh.standard(AlpinStyle.mesh(key, _style))
	part.position = offset
	if _locked:
		part.material_override = _mask
	_body.add_child(part)


func _frame_bus() -> void:
	var bounds: AABB = _body.get_child(0).get_aabb()
	for part: MeshInstance3D in _body.get_children():
		bounds = bounds.merge(part.transform * part.get_aabb())
	var pivot := bounds.get_center()
	_camera.look_at_from_position(pivot + viewpoint, pivot)
	var projected := _camera.transform.affine_inverse() * bounds
	_camera.size = maxf(projected.size.y, projected.size.x / Vector2(_stage.size).aspect()) * 1.12
