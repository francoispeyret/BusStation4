extends ColorRect
## Lecture 16:9 dans un monde privé. L'horloge audio décide de l'image
## à afficher, y compris si une machine ne rend pas les 60 images par seconde.

signal finished

const Edit := preload("res://view/trailer_shots.gd")
const Shot := preload("res://view/trailer_shot.gd")
const Audio := preload("res://audio/arcade_audio.gd")
const TRACK := preload("res://audio/trailer.ogg")

var player := AudioStreamPlayer.new()
var road := preload("res://view/trailer_road.gd").new()
var frame := -1
var _viewport := SubViewport.new()
var _garage_view := SubViewport.new()
var _garage := preload("res://view/trailer_garage.gd").new()
var _image := preload("res://view/trailer_finish.gd").new()
var _index := -1
var _shot: Shot
var _upcoming: Dictionary[int, Shot] = {}
var _preparing := 1
var _start_usec: int
var _latency: float


func start(detail: int, reduced_motion: bool) -> void:
	color = Color.BLACK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.own_world_3d = true
	_viewport.msaa_3d = get_viewport().msaa_3d
	_viewport.scaling_3d_scale = get_viewport().scaling_3d_scale
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.setup(reduced_motion)
	_image.show_source(_viewport)
	# Préparer une fois l’atelier, sans détourner les commandes des crédits.
	_garage_view.disable_3d = true
	_garage_view.gui_disable_input = true
	_garage_view.size_2d_override = Vector2i(1138, 640)
	_garage_view.size_2d_override_stretch = true
	_garage_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_garage_view)
	_garage.reduced_motion = reduced_motion
	_garage_view.add_child(_garage)
	add_child(_image)
	resized.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()
	road.set_detail(detail)
	road.set_reduced_motion(reduced_motion)
	_viewport.add_child(road)
	seek_frame(0)

	player.bus = &"BossMusic"
	player.volume_linear = Audio.MASTER_GAIN
	add_child(player)
	player.stream = TRACK
	# Monter les deux modèles les plus coûteux pendant l'image noire initiale.
	# Conserver ces instances évite de réassembler leurs maillages à la coupe.
	for i in Edit.SHOTS.size():
		if Edit.SHOTS[i].id in ["spider", "michu"]:
			_upcoming[i] = Shot.new(i)
			road.prepare_encounter(_upcoming[i].run)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if is_queued_for_deletion():
			return
	road.hide_encounters()
	player.play()
	_latency = AudioServer.get_output_latency()
	_start_usec = Time.get_ticks_usec()


func _fit() -> void:
	var box := Vector2(16, 9) * minf(size.x / 16.0, size.y / 9.0)
	_image.size = box
	_image.position = (size - box) * 0.5
	var pixels := box * get_viewport().get_final_transform().get_scale()
	_viewport.size = Vector2i(pixels.round()).maxi(2)
	if is_instance_valid(_garage_view):
		_garage_view.size = _viewport.size


func _process(delta: float) -> void:
	if not _start_usec:
		return
	var seconds := (Time.get_ticks_usec() - _start_usec) / 1000000.0
	if player.playing and AudioServer.get_driver_name() != "Dummy":
		seconds = player.get_playback_position() + AudioServer.get_time_since_last_mix() - _latency
	seek_frame(floori(seconds * Edit.FPS))
	if not is_queued_for_deletion():
		_prepare_cuts(delta)


func _prepare_cuts(delta: float) -> void:
	# La plage et les géants demandent plus de travail qu'un plan de 0,45 s
	# ne le permet. Profiter des plans longs, sans charger tout le film.
	if _preparing >= Edit.SHOTS.size() - 1 or _preparing > _index + 4:
		return
	if Edit.SHOTS[_preparing].id == "garage":
		_preparing += 1
		return
	# Consacrer environ un quart du temps d'image à la construction du décor.
	var budget_usec := clampi(roundi(delta * 0.26 * 1000000), 1500, 11000)
	var deadline := Time.get_ticks_usec() + budget_usec
	if not _upcoming.has(_preparing):
		_upcoming[_preparing] = Shot.new(_preparing)
	if road.prepare_cut(_upcoming[_preparing].run, deadline):
		_preparing += 1


func seek_frame(n: int) -> void:
	if n <= frame:
		return
	if n >= Edit.FRAMES:
		finished.emit()
		return
	frame = n
	var index := _index
	while index + 1 < Edit.SHOTS.size() and Edit.SHOTS[index + 1].at <= n:
		index += 1
	var changed := index != _index
	if changed:
		_shot = null
		if _index >= 0 and Edit.SHOTS[_index].id == "garage":
			_image.show_source(_viewport)
			_garage_view.queue_free()
		match Edit.SHOTS[index].id:
			"garage":
				_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
				_garage_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				_image.show_source(_garage_view, false)
			"logo":
				_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_:
				_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				_shot = _upcoming[index] if _upcoming.has(index) else Shot.new(index)
				road.begin_shot(_shot.run, Edit.SHOTS[index].get("bus", "alpin"))
		_preparing = maxi(_preparing, index + 1)
		_index = index
	var cut: int = Edit.SHOTS[index].at
	if Edit.SHOTS[index].id == "garage":
		_garage.render(n - cut)
	else:
		if _shot:
			_shot.render(road, n - cut)
		_image.sample(frame, cut)
	if changed:
		for i: int in _upcoming.keys():
			if i <= index:
				road.discard_unused(_upcoming[i].run)
				_upcoming.erase(i)
