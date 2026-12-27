extends TextureRect
## Réutilise le masque de profondeur et le shader de contour du garage.
const Building := preload("res://view/hangar/hangar.gd")
const Station := preload("res://ui/hangar/station.gd")
var mask := SubViewport.new()
var active: Station
var _scene: Building
var _camera := Camera3D.new()
var _white := StandardMaterial3D.new()
var _black: StandardMaterial3D
var _outline := ShaderMaterial.new()
var _cover: StandardMaterial3D
var _coach: Node3D
var _body := Node3D.new()


func setup(scene: Building) -> void:
	_scene = scene
	_scene.parked.connect(_cover_board)
	var camera := scene.camera
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mask.own_world_3d = true
	mask.transparent_bg = true
	mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(mask)
	mask.add_child(_camera)
	_camera.transform = camera.transform
	_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_white.cull_mode = BaseMaterial3D.CULL_DISABLED
	_black = _white.duplicate()
	_black.albedo_color = Color.BLACK
	_cover = _white.duplicate()
	_cover.albedo_color = Color.GREEN
	mask.add_child(_body)
	texture = camera.get_viewport().get_texture()
	_outline.shader = preload("res://ui/workshop.gdshader")
	_outline.set_shader_parameter("zones", mask.get_texture())
	_outline.set_shader_parameter("active", true)
	material = _outline
	hide()


# Le toit du bus peut cacher un coin du panneau. En vert dans le masque,
# il coupe le trait sans devenir lui-même une source de contour.
func _cover_board() -> void:
	if not active or not active.blocked.is_valid():
		return
	var coach := _scene.coach
	if _coach != coach:
		_coach = coach
		for old in _body.get_children():
			old.free()
		for part: MeshInstance3D in coach.find_children("*", "MeshInstance3D", true, false):
			if part.mesh is PlaneMesh:
				continue
			var copy := MeshInstance3D.new()
			copy.mesh = part.mesh
			copy.material_override = _cover
			copy.transform = coach.global_transform.affine_inverse() * part.global_transform
			_body.add_child(copy)
	_body.transform = coach.global_transform
	mask.render_target_update_mode = SubViewport.UPDATE_ONCE


func register(action: Station, group: Node3D, camera: Camera3D) -> void:
	action.setup(group, camera, mask)
	action.mouse_entered.connect(highlight.bind(action))
	action.mouse_exited.connect(clear.bind(action))
	action.focus_entered.connect(highlight.bind(action))
	action.focus_exited.connect(clear.bind(action))
	action.ink(_black)


func arrange(area: Vector2, camera: Camera3D) -> void:
	mask.size = camera.get_viewport().size
	_camera.fov = camera.fov
	_outline.set_shader_parameter("radius", Vector2.ONE * 2.45 / area)
	if active:
		mask.render_target_update_mode = SubViewport.UPDATE_ONCE


func highlight(action: Station) -> void:
	if active == action:
		return
	if active:
		active.ink(_black)
	active = action
	visible = active != null
	_body.visible = visible and active.blocked.is_valid()
	if active:
		active.ink(_white)
		_cover_board()
	mask.render_target_update_mode = SubViewport.UPDATE_ONCE if active else SubViewport.UPDATE_DISABLED


func clear(action: Station) -> void:
	if active == action:
		highlight(null)
