extends Control
## Le décor et le masque d’identification partagent les mêmes maillages et la même caméra.
## Chaque pose du garage actualise en même temps ses silhouettes interactives.

signal closed

enum View { ROOM, STATION, TREE }

const TreePanel := preload("res://ui/talent_tree.gd")
# Le cadrage s’effectue dans la scène 3D. Le poste reste visible à côté du panneau.
const EYES := [Vector3(-1.6, 1.92, 6.35), Vector3(0, 2.04, 6.06), Vector3(1.33, 1.87, 6.45)]
const TARGETS := [Vector3(-3.59, 0.87, 0.66), Vector3(-0.08, 1.36, -1.60), Vector3(3.43, 0.67, 0.50)]
const CHANNELS := [Color.RED, Color.GREEN, Color.BLUE]
const REFERENCE := Vector2(1672, 941)
const FOCAL_LENGTH := 1500.0

@onready var _scene: SubViewport = $Scene
@onready var _mask: SubViewport = $Mask
@onready var _camera: Camera3D = $Scene/Garage/Camera3D
@onready var _outline: ShaderMaterial = $Picture.material
@onready var _tree: TreePanel = $Talents
@onready var _upgrade: Button = $Actions/Upgrade
@onready var _home := _camera.transform

var profile: Node
var _view := View.ROOM
var _station := -1
var _travel: Tween
var _room_fov: float
var reduced_motion := false:
	set(value):
		reduced_motion = value
		if is_node_ready():
			$Scene/Garage.set_reduced_motion(value)
			if value and _travel and _travel.is_running():
				_travel.custom_step(1.0)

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
	TreePanel.style_action(_upgrade)
	_upgrade.icon = TreePanel.icon(8)
	for state in ["normal", "hover", "pressed"]:
		_upgrade.get_theme_stylebox(state).content_margin_left = 44
	_upgrade.pressed.connect(_open_tree)
	_tree.dismissed.connect(_back)
	$Back.pressed.connect(_back)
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
	_room_fov = rad_to_deg(2 * atan(0.5 * height / FOCAL_LENGTH))
	var resolution := Vector2i((pixels * minf(1.3, 2560.0 / maxf(pixels.x, pixels.y))).round())
	_scene.size = resolution
	_mask.size = resolution
	_frame(false)
	_outline.set_shader_parameter("radius", Vector2.ONE * 2.45 / size)
	_clear()


func _frame(animate: bool) -> void:
	if _travel:
		_travel.kill()
		_travel = null
	var goal := _home
	var fov := _room_fov
	if _view != View.ROOM:
		var ratio := size.aspect()
		fov = rad_to_deg(2 * atan(maxf(0.31, 0.46 / ratio)))
		goal = Transform3D(Basis.IDENTITY, EYES[_station]).looking_at(TARGETS[_station])
		if _view == View.TREE:
			# En portrait, garder le poste dans la moitié haute de l’écran.
			var portrait := ratio < 1.22
			var left := _station == 0
			var margin := 26.0
			var span := _tree.size + Vector2.ONE * (margin * 2)
			# À mi-chemin entre portrait et paysage, élargir le champ pour
			# laisser au moteur la hauteur de la chèvre et la largeur du châssis.
			var half_height := tan(deg_to_rad(fov * 0.5))
			if portrait:
				half_height = maxf(half_height, 0.29 * size.y / (size.y - span.y))
				_tree.position = Vector2((size.x - _tree.size.x) / 2, size.y - _tree.size.y - margin)
				goal.basis *= Basis(Vector3.RIGHT, -atan(half_height * span.y / size.y))
			else:
				_tree.position = Vector2(margin if left else size.x - margin - _tree.size.x,
					(size.y - _tree.size.y) * 0.5)
				half_height = maxf(half_height, 0.30 * size.y / (size.x - span.x))
				var offset := atan(half_height * span.x / size.y)
				goal.basis = Basis(Vector3.UP, offset if left else -offset) * goal.basis
			fov = rad_to_deg(2.0 * atan(half_height))
	var overlay: Control = _tree if _view == View.TREE else $Actions
	if not animate or reduced_motion:
		_set_camera(goal, fov)
		overlay.modulate.a = 1
		$Dim.modulate.a = 1
		return
	var initial := _camera.transform
	var start_fov := _camera.fov
	var duration := 0.6 if _view == View.ROOM or initial.is_equal_approx(_home) else 0.36
	_travel = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_travel.tween_method(func(t: float):
		_set_camera(initial.interpolate_with(goal, t), lerpf(start_fov, fov, t)), 0.0, 1.0, duration)
	if _view != View.ROOM:
		overlay.modulate.a = 0.0
		_travel.tween_property(overlay, "modulate:a", 1.0, 0.24).set_delay(duration - 0.24)
		if _view == View.TREE:
			$Dim.modulate.a = 0.0
			_travel.tween_property($Dim, "modulate:a", 1.0, 0.24)


func _set_camera(pose: Transform3D, fov: float) -> void:
	_camera.transform = pose
	_camera.fov = fov
	_mask_camera.transform = pose
	_mask_camera.fov = fov
	_refresh_pose()


func _inspect(index: int) -> void:
	_clear()
	_station = index
	_view = View.STATION
	$Actions/Title.text = TreePanel.TITLES[index]
	$Back.accessibility_name = "Retour à la vue d’ensemble du garage"
	$Back.show()
	$Actions.show()
	_upgrade.grab_focus()
	_frame(true)


func _open_tree() -> void:
	_view = View.TREE
	$Actions.hide()
	$Back.hide()
	$Dim.show()
	_tree.open(_station, profile)
	_frame(true)


func _back() -> void:
	match _view:
		View.TREE:
			_tree.hide()
			$Dim.hide()
			_inspect(_station)
		View.STATION:
			_view = View.ROOM
			$Actions.hide()
			$Back.accessibility_name = "Retour à l’accueil"
			_clear()
			_frame(true)
		View.ROOM:
			closed.emit()


# Lire le tampon d’identification uniquement à l’appui. Le clic et le survol
# suivent les mêmes silhouettes, y compris les chaînes et la fosse.
func _pick(uv: Vector2) -> int:
	if DisplayServer.get_name() == "headless":
		return -1
	var mask := _mask.get_texture().get_image()
	if mask == null or mask.is_empty():
		return -1
	var pixel := Vector2i(uv * Vector2(mask.get_size())).clamp(Vector2i.ZERO, mask.get_size() - Vector2i.ONE)
	var color := mask.get_pixelv(pixel)
	for i in CHANNELS.size():
		if color[i] >= 0.5:
			return i
	return -1


func _clear() -> void:
	_focus = -1
	_outline.set_shader_parameter("channel", Vector3.ZERO)
	_outline.set_shader_parameter("pointer", Vector2(-1, -1))


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var click: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventScreenTouch and event.index == 0 and event.pressed)
	if click:
		accept_event()
		if _view == View.TREE:
			_back()
		elif _view == View.ROOM and (not _travel or not _travel.is_running()):
			var index := _pick(event.position / size)
			if index >= 0:
				_inspect(index)
	elif _view == View.ROOM and (event is InputEventMouseMotion or event is InputEventScreenDrag):
		_focus = -1
		_outline.set_shader_parameter("channel", Vector3.ZERO)
		_outline.set_shader_parameter("pointer", event.position / size)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
	elif _view != View.ROOM:
		return
	elif event.is_action_pressed("ui_accept") and _focus >= 0:
		get_viewport().set_input_as_handled()
		_inspect(_focus)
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
