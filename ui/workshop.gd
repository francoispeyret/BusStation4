extends Control
## Le décor et le masque d’identification partagent les mêmes maillages et la même caméra.
## Chaque pose du garage actualise en même temps ses silhouettes interactives.

signal closed

const CHANNELS := [Color.RED, Color.GREEN, Color.BLUE]
const REFERENCE := Vector2(1672, 941)
const FOCAL_LENGTH := 1500.0

@onready var _scene: SubViewport = $Scene
@onready var _mask: SubViewport = $Mask
@onready var _camera: Camera3D = $Scene/Garage/Camera3D
@onready var _outline: ShaderMaterial = $Picture.material
var reduced_motion := false:
	set(value):
		reduced_motion = value
		if is_node_ready():
			$Scene/Garage.set_reduced_motion(value)

var _copies: Dictionary[MeshInstance3D, MeshInstance3D] = {}
var _mask_camera: Camera3D
var _focus := -1


func _ready() -> void:
	_mask_camera = _camera.duplicate()
	_mask.add_child(_mask_camera)
	for i in CHANNELS.size():
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		ink.albedo_color = CHANNELS[i]
		for part: MeshInstance3D in $Scene/Garage.stations[i].get_children():
			var copy := MeshInstance3D.new()
			copy.mesh = part.mesh
			copy.material_override = ink
			_mask.add_child(copy)
			_copies[part] = copy
		if i == 1:
			var pit := MeshInstance3D.new()
			pit.mesh = $Scene/Garage.pit
			pit.material_override = ink
			_mask.add_child(pit)
	$Scene/Garage.set_reduced_motion(reduced_motion)
	$Scene/Garage.pose_changed.connect(_refresh_pose)
	$Picture.texture = _scene.get_texture()
	_outline.set_shader_parameter("zones", _mask.get_texture())
	$Back.pressed.connect(closed.emit)
	$Back.mouse_entered.connect(_clear)
	$Back.focus_entered.connect(_clear)
	get_viewport().mouse_exited.connect(_clear)
	get_viewport().size_changed.connect(_resize)
	resized.connect(_resize)
	_resize()


func _refresh_pose() -> void:
	for part in _copies:
		_copies[part].transform = part.transform
	_scene.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mask.render_target_update_mode = SubViewport.UPDATE_ONCE


func _resize() -> void:
	if not is_node_ready() or size.x < 1 or size.y < 1:
		return
	var pixels := (size * get_viewport().get_stretch_transform().get_scale()).round()
	var ratio := pixels.aspect()
	var height := maxf(REFERENCE.y, REFERENCE.x / ratio)
	_camera.fov = rad_to_deg(2 * atan(0.5 * height / FOCAL_LENGTH))
	_mask_camera.fov = _camera.fov
	var resolution := Vector2i((pixels * minf(1.3, 2560.0 / maxf(pixels.x, pixels.y))).round())
	_scene.size = resolution
	_mask.size = resolution
	_refresh_pose()
	_outline.set_shader_parameter("radius", Vector2.ONE * 2.45 / size)
	_clear()


func _clear() -> void:
	_focus = -1
	_outline.set_shader_parameter("channel", Vector3.ZERO)
	_outline.set_shader_parameter("pointer", Vector2(-1, -1))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton \
			or event is InputEventScreenTouch or event is InputEventScreenDrag:
		_focus = -1
		_outline.set_shader_parameter("channel", Vector3.ZERO)
		_outline.set_shader_parameter("pointer", event.position / size)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") \
			or event.is_action_pressed("ui_down"):
		var direction := -1 if event.is_action_pressed("ui_left") else 1
		_focus = (0 if direction > 0 else 2) if _focus < 0 else posmod(_focus + direction, 3)
		$Back.release_focus()
		var channel: Color = CHANNELS[_focus]
		_outline.set_shader_parameter("channel", Vector3(channel.r, channel.g, channel.b))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		_clear()
		$Back.grab_focus()
		get_viewport().set_input_as_handled()
