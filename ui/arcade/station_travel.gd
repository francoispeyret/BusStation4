extends Control
## Un seul trajet pour les trois cadrages. Les environnements 3D de la route
## et des bâtiments gardent chacun leur éclairage et leur profondeur.
signal framed(station: float, approach: float)
signal arrived(index: int)

const Building := preload("res://view/hangar/hangar.gd")
const DURATION := 1.0
const SPACING := 1.075
const DEPTH := [9.4, 5.75, 13.4]

var cursor := 0.0
var destination := 0
var moving := false
var _origin := 0.0
var _approach := 0.0
var _start_approach := 0.0
var _started_at := 0
var _road: Node3D
var _workshop: Control
var _garage: SubViewport
var _hangar: SubViewport
var building: Building
var _cameras: Array[Camera3D] = []


func setup(road: Node3D, workshop: Control, road_camera: Camera3D) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_road = road
	_workshop = workshop
	_garage = workshop.get_node("Scene")
	_cameras.assign([road_camera, _garage.get_node("Garage/Camera3D")])
	resized.connect(_resize)
	set_process(false)
	hide()
	_build()
	refresh_render_scale()


func refresh_render_scale() -> void:
	# Ces deux vues ont déjà leur propre plafond de qualité. Les masques restent nets.
	var factor := minf(1.0, get_viewport().scaling_3d_scale)
	_garage.scaling_3d_scale = factor
	_hangar.scaling_3d_scale = factor


func _build() -> void:
	_hangar = SubViewport.new()
	_hangar.own_world_3d = true
	_hangar.msaa_3d = Viewport.MSAA_4X
	_hangar.positional_shadow_atlas_size = 4096
	add_child(_hangar)
	building = Building.new()
	_hangar.add_child(building)
	_cameras.append(building.camera)
	_hangar.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_resize()


func prepare_opening() -> void:
	# Dessiner le faisceau et le garage dans la même image sous l’affiche.
	_hangar.render_target_update_mode = SubViewport.UPDATE_ONCE
	await _workshop.prepare_opening()
	_hangar.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _resize() -> void:
	if _hangar:
		var pixels := size * get_viewport().get_stretch_transform().get_scale()
		_hangar.size = Vector2i((pixels * minf(1.0, 2560.0 / maxf(1, pixels.x))).round())
	if moving or destination == 2:
		_frame()


func go(index: int, instant: bool, started_at := 0) -> void:
	if moving and destination == index and not instant:
		return
	_workshop.leave_station()
	_workshop.hide()
	_workshop.process_mode = PROCESS_MODE_DISABLED
	_origin = cursor
	_start_approach = _approach
	destination = index
	_started_at = started_at if started_at > 0 else Time.get_ticks_usec()
	moving = not instant and (not is_equal_approx(cursor, float(index))
		or not is_equal_approx(_approach, minf(1.0, index)))
	set_process(moving)
	if moving:
		show()
		_frame()
	else:
		_finish()


func _process(_delta: float) -> void:
	# La première image peut inclure le temps passé avant le clic dans son delta.
	seek((Time.get_ticks_usec() - _started_at) / 1000000.0)


func seek(elapsed: float) -> void:
	if not moving:
		return
	if elapsed >= DURATION:
		_finish()
		return
	var t := 0.5 - 0.5 * cos(PI * elapsed / DURATION)
	cursor = lerpf(_origin, destination, t)
	# Même horloge pour le premier plan, y compris si le joueur fait demi-tour.
	# Entre les deux bâtiments, la caméra reprend du recul devant le montant.
	var target := minf(1.0, destination)
	var distance := minf(1.0, absf(_origin - destination))
	var retreat := .32 * distance * _start_approach * target
	_approach = lerpf(_start_approach, target, t) - retreat * 4.0 * t * (1.0 - t)
	_frame()


func _finish() -> void:
	moving = false
	set_process(false)
	cursor = destination
	_approach = minf(1.0, destination)
	_frame()
	visible = destination == 2
	if destination == 1:
		_workshop.process_mode = PROCESS_MODE_INHERIT
		_workshop.show()
		_workshop._resize()
	arrived.emit(destination)


func refresh_motion() -> void:
	if destination == 2 and not moving:
		if _workshop.reduced_motion:
			building.finish_motion()
			building.reset_lamps()
		_frame()


func _frame() -> void:
	# h_offset déplace l’origine optique en mètres le long de l’axe local X.
	# La caméra du bus reste libre de suivre les virages pendant le travelling.
	for i in _cameras.size():
		var camera := _cameras[i]
		var offset := cursor - i
		var field := 2.0 * tan(deg_to_rad(camera.fov) * 0.5) * size.aspect()
		camera.h_offset = field * SPACING * offset * DEPTH[i] if moving else 0.0
		var in_frame := absf(offset) < 1.0
		if i == 0:
			_road.visible = in_frame
		else:
			var view := _garage if i == 1 else _hangar
			var animate: bool = moving or (i == 2 and not _workshop.reduced_motion)
			view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if in_frame and animate else (
				SubViewport.UPDATE_ONCE if in_frame else SubViewport.UPDATE_DISABLED)
	if moving:
		framed.emit(cursor, _approach)
	queue_redraw()


func _draw() -> void:
	# Raccorder les vues à hauteur des montants du garage, sans étirer les images.
	for i in [2, 1]:
		var view := _garage if i == 1 else _hangar
		var left := clampf((i - 0.5 - cursor) * SPACING + 0.5, 0.0, 1.0)
		var right := clampf((i + 0.5 - cursor) * SPACING + 0.5, 0.0, 1.0)
		if right > left:
			var region := Rect2(left, 0, right - left, 1)
			draw_texture_rect_region(view.get_texture(), Rect2(region.position * size, region.size * size),
				Rect2(region.position * Vector2(view.size), region.size * Vector2(view.size)))
	if moving:
		for edge in [0.5, 1.5]:
			var x: float = ((edge - cursor) * SPACING + 0.5) * size.x
			var width := size.x * 0.045
			draw_rect(Rect2(x - width * 0.5, 0, width, size.y), Color("343859"))
			draw_rect(Rect2(x - width * 0.43, 0, width * 0.86, size.y), Color("141932"))
			for k in 6:
				draw_rect(Rect2(x - width * 0.35, (k + 0.5) * size.y / 6, width * 0.7, size.y * 0.012), Color("f88709"))
