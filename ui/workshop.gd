extends Control
## Les zones de sélection sont pleines et stables. Le masque 3D ne sert qu’à
## tracer les contours blancs, qui suivent les mouvements des pièces.

signal closed
signal panel_toggled(opened: bool)

const Pixel := preload("res://ui/pixel.gd")
const Depot := preload("res://view/garage/depot.gd")
const ObjectivesPanel := preload("res://ui/workshop_objectives.gd")
const TreePanel := preload("res://ui/talent_tree.gd")
const ResetPanel := preload("res://ui/workshop_reset.gd")
const Folder := preload("res://ui/cockpit/folder.gd")
enum Station { WHEELS, ENGINE, CABIN, AIRSTYLE, BOARD, PIT }
const STATION_NAMES := ["Esquive", "Vitesse de pointe", "File de pouvoirs", "AIRSTYLE", "Objectifs", "Réinitialiser les talents"]
const ORDER := [Station.WHEELS, Station.AIRSTYLE, Station.ENGINE, Station.BOARD, Station.CABIN]
# Le cadrage du poste s’effectue dans la scène 3D, derrière la pochette.
const EYES := [Vector3(-1.6, 1.92, 6.35), Vector3(1.7, 1.86, 3.8), Vector3(1.53, 1.61, 6.4),
	Vector3(-1.06, 2.1, 1.25), Vector3(2.4, 1.90, 1.60), Vector3(1.47, 2.76, 6.15)]
const TARGETS := [Vector3(-3.59, 0.87, 0.66), Vector3(-0.08, 1.34, -1.60), Vector3(3.43, 0.79, 0.50),
	Vector3(-2.78, 1.03, -3.2), Vector3(2.68, 1.47, -3.15), Vector3(-0.15, 0.21, 1.13)]
const OFFSETS := [640, 642, 653, 639, -917, 744]
const HALF_HEIGHT := [0.31, 0.315, 0.325, 0.385, 0.412, 0.33]
const REFERENCE := Vector2(1672, 941)
const FOCAL_LENGTH := 1500.0
const HIT_MARGIN := 18.0 # En pixels du cadrage de référence.

@onready var _points: Label = $Points
@onready var _scene: SubViewport = $Scene
@onready var _mask: SubViewport = $Mask
@onready var _garage: Node3D = $Scene/Garage
@onready var _camera: Camera3D = $Scene/Garage/Camera3D
@onready var _outline: ShaderMaterial = $Picture.material
@onready var _objectives: ObjectivesPanel = $ObjectivesPanel
@onready var _tree: TreePanel = $Talents
@onready var _reset: ResetPanel = $ResetPanel
@onready var _home := _camera.transform

var profile: Node
var exit_arrow: Button
var _folder := Folder.new()
var _station := -1
var _travel: Tween
var _room_fov: float
var reduced_motion := false:
	set(value):
		reduced_motion = value
		if is_node_ready():
			_garage.set_reduced_motion(value)
			_objectives.instant = value
			if value and _travel and _travel.is_running():
				_travel.custom_step(1.0)
			if value:
				_folder.present(_active_panel(), true)

var _copies: Dictionary[MeshInstance3D, MeshInstance3D] = {}
var _ink := StandardMaterial3D.new()
var _occluder: StandardMaterial3D
var _mask_camera: Camera3D
var _focus := -1
var _highlighted := -1
var _areas: Array[PackedVector2Array] = []
var _margins: Array[PackedVector2Array] = []
var _pointer := Vector2(-1, -1)


func _ready() -> void:
	_mask_camera = _camera.duplicate()
	_mask.add_child(_mask_camera)
	# Le poste choisi est blanc. Les autres cachent les parties situées derrière eux.
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	_occluder = _ink.duplicate()
	_occluder.albedo_color = Color.BLACK
	for i in _garage.stations.size():
		var station: Node3D = _garage.stations[i]
		if i != Station.PIT:
			var hull := _hit_area(station)
			_areas.append(hull)
			_margins.append(Geometry2D.offset_polygon(hull, HIT_MARGIN, Geometry2D.JOIN_SQUARE)[0])
		for part: MeshInstance3D in station.get_children():
			var copy := MeshInstance3D.new()
			copy.mesh = part.mesh
			copy.material_override = _occluder
			_mask.add_child(copy)
			_copies[part] = copy
	_garage.set_reduced_motion(reduced_motion)
	_garage.pose_changed.connect(_refresh_pose)
	$Picture.texture = _scene.get_texture()
	_outline.set_shader_parameter("zones", _mask.get_texture())
	_tree.dismissed.connect(_back)
	_objectives.dismissed.connect(_back)
	_reset.dismissed.connect(_back)
	$Back.pressed.connect(_back)
	$Back.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	$Back.mouse_entered.connect(_clear)
	$Back.focus_entered.connect(_clear)
	Pixel.button($Back, "dark", 22)
	$Back.visible = not exit_arrow
	_points.add_theme_stylebox_override("normal", Pixel.box("panel"))
	Pixel.label(_points, 29, 700, Pixel.MINT)
	visibility_changed.connect(_refresh_points)
	if profile:
		profile.talent_points_changed.connect(_refresh_points)
	_refresh_points()
	get_viewport().mouse_exited.connect(_clear)
	get_viewport().size_changed.connect(_resize)
	resized.connect(_resize)
	add_child(_folder)
	move_child(_folder, _tree.get_index())
	_resize()


func prepare_opening() -> void:
	# Sous l’écran de chargement, dessiner ensemble le décor, le masque et le
	# shader de contour. Le garage reste sans entrées ni animations jusqu’à la visite.
	show()
	_highlight(Station.ENGINE)
	await RenderingServer.frame_post_draw
	hide()
	_clear()
	_scene.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _refresh_points() -> void:
	var count: int = profile.talent_points if profile else 0
	_points.text = "%d point disponible" % count if count == 1 else "%d points disponibles" % count


func _refresh_pose() -> void:
	for part in _copies:
		_copies[part].transform = part.transform
	_scene.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Une lampe peut passer sous le pointeur immobile.
	if _pointer.x >= 0.0 and not $Dim.visible:
		_aim(_pointer, false)
	if _highlighted >= 0:
		_mask.render_target_update_mode = SubViewport.UPDATE_ONCE


func _resize() -> void:
	if not is_node_ready() or size.x < 1 or size.y < 1:
		return
	var factor := Pixel.fit(size)
	_points.scale = Vector2.ONE * factor
	_points.position = Vector2(32, 26) * factor
	$Back.scale = Vector2.ONE * factor
	$Back.position = Vector2(size.x - ($Back.size.x + 32) * factor, 26 * factor)
	var pixels := (size * get_viewport().get_stretch_transform().get_scale()).round()
	var ratio := pixels.aspect()
	var height := maxf(REFERENCE.y, REFERENCE.x / ratio)
	_room_fov = rad_to_deg(2 * atan(0.5 * height / FOCAL_LENGTH))
	var resolution := Vector2i((pixels * minf(1.3, 2560.0 / maxf(pixels.x, pixels.y))).round())
	_scene.size = resolution
	_mask.size = resolution
	_frame(false)
	_folder.arrange(size)
	_outline.set_shader_parameter("radius", Vector2.ONE * 2.45 / size)
	_clear()


func _station_pose(index: int) -> Transform3D:
	return _home if index < 0 else Transform3D(Basis.IDENTITY, EYES[index]).looking_at(TARGETS[index])


func preview_station(previous: int, station: int, weight: float, reduced: bool) -> void:
	# Sans pochette, le poste reste centré dans le cadre et dans le masque.
	_highlight(previous if weight < .5 else station)
	if reduced:
		return
	var pose := _station_pose(previous).interpolate_with(_station_pose(station), weight)
	_set_camera(_home.interpolate_with(pose, .70), _room_fov)


func _frame(animate: bool) -> void:
	if _travel:
		_travel.kill()
		_travel = null
	var goal := _station_pose(_station)
	var fov := _room_fov
	if _station >= 0:
		var half_height: float = HALF_HEIGHT[_station]
		goal.basis = Basis(Vector3.UP, atan(half_height * OFFSETS[_station] / 720.0)) * goal.basis
		fov = rad_to_deg(2.0 * atan(half_height * maxf(1, 1280.0 / (720 * size.aspect()))))
	if not animate or reduced_motion:
		_set_camera(goal, fov)
		$Dim.modulate.a = 1
		return
	var initial := _camera.transform
	var start_fov := _camera.fov
	_travel = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_travel.tween_method(func(t: float):
		_set_camera(initial.interpolate_with(goal, t), lerpf(start_fov, fov, t)), 0.0, 1.0, 0.6)
	if $Dim.visible:
		_travel.tween_property($Dim, "modulate:a", 1.0, 0.24).from(0.0)


func _set_camera(pose: Transform3D, fov: float) -> void:
	_camera.transform = pose
	_camera.fov = fov
	_mask_camera.transform = pose
	_mask_camera.fov = fov
	_refresh_pose()


func _set_modal(opened: bool) -> void:
	_pointer = Vector2(-1, -1)
	mouse_default_cursor_shape = CURSOR_ARROW
	_highlight(-1 if opened else _focus)
	$Back.visible = not opened and not exit_arrow
	_points.visible = not opened
	$Dim.visible = opened
	panel_toggled.emit(opened)


func _active_panel() -> Control:
	if _station < 0:
		return null
	if _station == Station.BOARD:
		return _objectives
	return _reset if _station == Station.PIT else _tree


func _open_station(index: int) -> void:
	_set_modal(true)
	_station = index
	match index:
		Station.BOARD:
			_objectives.open(profile.completed_quests if profile else {}, profile.quest_bests if profile else {},
				profile.seen_giant_count if profile else 0, reduced_motion, profile.power_collections() if profile else {})
		Station.PIT:
			_reset.open(profile)
		_:
			_tree.open(index, profile)
	_folder.present(_active_panel(), reduced_motion)
	_frame(true)


func leave_station() -> void:
	if $Dim.visible:
		_back()
	_folder.present(null, true)
	_frame(false)
	_clear()


func _back() -> void:
	if not $Dim.visible:
		closed.emit()
		return
	var zoomed := _station >= 0
	_objectives.hide()
	_reset.hide()
	_tree.hide()
	_station = -1
	_folder.present(null, reduced_motion)
	_set_modal(false)
	if zoomed:
		_frame(true)


# Coordonnées centrées sur l’axe optique de la caméra en vue d’ensemble.
func _project(p: Vector3) -> Vector2:
	return Vector2(p.x, -p.y) * (-FOCAL_LENGTH / p.z)


func _hit_area(station: Node3D) -> PackedVector2Array:
	# Une seule projection à l’ouverture. L’enveloppe inclut les espaces entre
	# les rayons, les chaînes et les accessoires, même quand les pièces oscillent.
	var points := PackedVector2Array()
	for part: MeshInstance3D in station.get_children():
		var view := _home.affine_inverse() * part.global_transform
		for surface in part.mesh.get_surface_count():
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				points.append(_project(view * vertex))
	return Geometry2D.convex_hull(points)


func _pick_station(ray: Vector3) -> int:
	if Depot.hits_pit(_home.origin, ray):
		return Station.PIT
	var point := _project(_home.basis.inverse() * ray)
	# La silhouette du tableau ou du compresseur prime sur la marge du premier plan.
	for shapes in [_areas, _margins]:
		for i in shapes.size():
			if Geometry2D.is_point_in_polygon(point, shapes[i]):
				return i
	return -1


func _highlight(station: int) -> void:
	if _highlighted == station:
		return
	if _highlighted >= 0:
		for part in _garage.stations[_highlighted].get_children():
			_copies[part].material_override = _occluder
	_highlighted = station
	accessibility_name = STATION_NAMES[station] if station >= 0 else "Garage"
	if station >= 0:
		for part in _garage.stations[station].get_children():
			_copies[part].material_override = _ink
	# Une sélection peut commencer même quand les animations sont coupées.
	_mask.render_target_update_mode = SubViewport.UPDATE_ONCE if station >= 0 else SubViewport.UPDATE_DISABLED
	_outline.set_shader_parameter("active", station >= 0)


func _clear() -> void:
	_focus = -1
	_pointer = Vector2(-1, -1)
	mouse_default_cursor_shape = CURSOR_ARROW
	_highlight(-1)


func _aim(point: Vector2, click: bool) -> void:
	var pixel := point / size * Vector2(_scene.size)
	var ray := _camera.project_ray_normal(pixel)
	var lamp: int = _garage.lamp_at(_home.origin, ray)
	var station := _pick_station(ray) if lamp < 0 else -1
	var interactive := station >= 0 or (lamp >= 0 and not reduced_motion)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if interactive else CURSOR_ARROW
	_highlight(station)
	if not click:
		return
	if lamp >= 0 and not reduced_motion:
		var center := _camera.unproject_position(_garage.lamp_center(lamp))
		_garage.kick_lamp(lamp, 1.0 if pixel.x <= center.x else -1.0)
	elif station >= 0:
		_open_station(station)


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var click: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
		or (event is InputEventScreenTouch and event.index == 0 and event.pressed and not event.canceled)
	if click:
		accept_event()
		if $Dim.visible:
			_back()
			return
	elif not (event is InputEventMouseMotion or event is InputEventScreenDrag):
		return
	if $Dim.visible or (_travel and _travel.is_running()):
		return
	_focus = -1
	_pointer = event.position
	_aim(_pointer, click)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()
	elif $Dim.visible:
		return
	elif exit_arrow and get_viewport().gui_get_focus_owner() and not is_ancestor_of(get_viewport().gui_get_focus_owner()):
		if event.is_action_pressed("ui_down"):
			get_viewport().gui_get_focus_owner().release_focus()
			_select_station(Station.WHEELS)
			get_viewport().set_input_as_handled()
		return
	elif event.is_action_pressed("ui_accept") and _focus >= 0:
		get_viewport().set_input_as_handled()
		_open_station(_focus)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") \
			or event.is_action_pressed("ui_down"):
		if event.is_action_pressed("ui_down"):
			_select_station(Station.PIT if _focus >= 0 else Station.WHEELS)
		else:
			var direction := -1 if event.is_action_pressed("ui_left") else 1
			var index := ORDER.find(Station.ENGINE if _focus == Station.PIT else _focus)
			if index < 0:
				index = -1 if direction > 0 else 0
			_select_station(ORDER[posmod(index + direction, ORDER.size())])
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		if _focus == Station.PIT:
			_select_station(Station.ENGINE)
		else:
			_clear()
			(exit_arrow if exit_arrow else $Back).grab_focus()
		get_viewport().set_input_as_handled()


func _select_station(index: int) -> void:
	$Back.release_focus()
	_focus = index
	_pointer = Vector2(-1, -1)
	mouse_default_cursor_shape = CURSOR_ARROW
	_highlight(_focus)
