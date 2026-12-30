extends Control
## Chaque bus a son atelier. Seule une clé débloquée change le bus de la prochaine course.
signal closed
signal panel_toggled(opened: bool)

const Building := preload("res://view/hangar/hangar.gd")
const Garage := preload("res://ui/arcade/garage.gd")
const Options := preload("res://ui/cabinet_options.gd")
const Catalogue := preload("res://ui/hangar/catalogue.gd")
const Choice := preload("res://ui/hangar/choice.gd")
const KeyBoard := preload("res://ui/hangar/key_board.gd")
const Pixel := preload("res://ui/pixel.gd")
const Station := preload("res://ui/hangar/station.gd")
const NO_DRAG := -1
const MOUSE := -2
const SPEED_WINDOW := .04

var rack := KeyBoard.new()
var actions: Array[Station] = []
var powers := Station.new()
var outline := preload("res://ui/hangar/station_outline.gd").new()
var book := preload("res://ui/hangar/power_book.gd").new()
var _overlay := ColorRect.new()
var samples: Array[Choice] = []
var back := Choice.new(Choice.Kind.BACK, -1)
var category := -1
var _scene: Building
var _garage: Garage
var _options: Options
var _preview := -1
var _id: String
var _catalogue: Array
var _refresh_pending := false
var _controls := Control.new()
var _hints := Label.new()
var _dim := ColorRect.new()
var _picker := Panel.new()
var _heading := Label.new()
var _description := Label.new()
var _pointer := NO_DRAG
var _last_x := 0.0
var _last_move_ms := 0
var _turn_speed := 0.0


func setup(scene: Building, garage: Garage, options: Options) -> void:
	hide()
	_scene = scene
	_scene.swap_progress.connect(_clear_aisle)
	_garage = garage
	_options = options
	mouse_filter = MOUSE_FILTER_STOP
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	add_child(outline)
	outline.setup(scene)
	var shade := ColorRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.material = ShaderMaterial.new()
	shade.material.shader = preload("res://ui/hangar/vignette.gdshader")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_controls)
	_controls.mouse_filter = MOUSE_FILTER_IGNORE
	for i in 4:
		var action := Station.new() if i < 3 else powers
		_controls.add_child(action)
		outline.register(action, scene.stations.groups[i], scene.camera)
		action.name = ["Paint", "Wheels", "Stickers", "Powers"][i]
		action.accessibility_name = Choice.CATEGORIES[i] if i < 3 else "Pouvoirs"
		if i < 3:
			action.pressed.connect(open.bind(i))
			actions.append(action)
	powers.blocked = _coach_at
	_controls.move_child(actions[0], -1)
	_controls.visibility_changed.connect(outline.highlight.bind(null))
	_controls.add_child(_hints)
	_hints.size = Vector2(323, 124)
	_hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var card := Choice.frame(Color("142635ed"), Color.TRANSPARENT, 15, 0)
	card.set_content_margin_all(9)
	_hints.add_theme_stylebox_override("normal", card)
	Pixel.label(_hints, 26, 700, Choice.CREAM)
	_dim.color = Color("14102255")
	add_child(_dim)
	_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dim.gui_input.connect(_dismiss)
	add_child(_picker)
	_picker.add_theme_stylebox_override("panel", Choice.frame(Choice.SURFACE, Choice.EDGE, 22, 3))
	_picker.add_child(_heading)
	_heading.position = Vector2(25, 16)
	Pixel.label(_heading, 36, 700, Choice.MINT)
	_picker.add_child(_description)
	Pixel.label(_description, 26, 700, Choice.CREAM)
	add_child(back)
	back.size = Vector2(193, 60)
	back.accessibility_name = "Retour"
	back.pressed.connect(go_back)
	add_child(rack)
	rack.setup(scene, garage.fleet, options)
	rack.chosen.connect(select)
	for action in actions + [powers]:
		action.focus_neighbor_right = action.get_path_to(rack.hooks[0])
	actions[0].focus_neighbor_top = actions[0].get_path_to(powers)
	actions[0].focus_neighbor_bottom = actions[0].get_path_to(actions[2])
	actions[2].focus_neighbor_top = actions[2].get_path_to(actions[0])
	actions[2].focus_neighbor_right = actions[2].get_path_to(actions[1])
	actions[2].focus_neighbor_bottom = actions[2].get_path_to(back)
	actions[1].focus_neighbor_left = actions[1].get_path_to(actions[2])
	powers.focus_neighbor_bottom = powers.get_path_to(actions[0])
	back.focus_neighbor_right = back.get_path_to(rack.arrows[0] if rack.arrows[0].visible else rack.hooks[0])
	powers.pressed.connect(_open_book)
	_overlay.color = Color("14102291")
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.hide()
	_overlay.gui_input.connect(_dismiss)
	_overlay.add_child(book)
	book.closed.connect(_close_book)
	get_parent().resized.connect(_arrange)


func _coach_at(point: Vector2) -> bool:
	return _scene.can_turn(point / size * Vector2(_scene.get_viewport().size))


func _dismiss(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		go_back()


func _open_book() -> void:
	if _refresh_pending or category >= 0:
		return
	_release()
	_controls.hide()
	back.hide()
	rack.hide()
	panel_toggled.emit(true)
	_overlay.show()
	book.open(_options.unlocked_powers, _options.reduced_motion)


func _close_book() -> void:
	_overlay.hide()
	panel_toggled.emit(false)
	_controls.show()
	back.show()
	rack.show()
	powers.grab_focus()


func _press(point: Vector2, device: int) -> void:
	if _pointer != NO_DRAG:
		return
	var pixel := point / size * Vector2(_scene.get_viewport().size)
	var lamp := _scene.lamp_at(pixel)
	if lamp >= 0:
		if not _options.reduced_motion:
			var center := _scene.camera.unproject_position(_scene.lamp_center(lamp))
			_scene.kick_lamp(lamp, 1.0 if pixel.x <= center.x else -1.0)
	elif _scene.can_turn(pixel):
		_scene.stop_inertia()
		_pointer = device
		_last_x = point.x
		_last_move_ms = Time.get_ticks_msec()
		_turn_speed = 0.0
		mouse_default_cursor_shape = CURSOR_MOVE


func _drag(x: float, device: int, now := Time.get_ticks_msec()) -> void:
	if device != _pointer or is_equal_approx(x, _last_x):
		return
	var angle := (x - _last_x) * TAU / 820.0
	if device == MOUSE:
		# Lisser la vitesse en radians/s sans conserver l’élan d’un geste en sens inverse.
		var dt := clampf((now - _last_move_ms) * .001, .001, .08)
		if _turn_speed * angle < 0.0:
			_turn_speed = 0.0
		_turn_speed = lerpf(_turn_speed, angle / dt, minf(dt / SPEED_WINDOW, 1.0))
		_last_move_ms = now
	_scene.turn_by(angle)
	_last_x = x


func _release(with_inertia := false, now := Time.get_ticks_msec()) -> void:
	if with_inertia and not _options.reduced_motion:
		# Laisser le temps de lâcher le bouton, puis oublier le geste si la souris s’arrête.
		var idle_ms := now - _last_move_ms
		_scene.start_inertia(_turn_speed * (1.0 - smoothstep(25.0, 100.0, idle_ms)))
	elif _scene:
		_scene.stop_inertia()
	_pointer = NO_DRAG
	mouse_default_cursor_shape = CURSOR_ARROW


func _gui_input(event: InputEvent) -> void:
	# La capture du Control suit le doigt ou la souris jusque hors du plateau.
	# Les boutons et les clés, enfants du menu, reçoivent leurs propres clics.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position, MOUSE)
		elif _pointer == MOUSE:
			_release(not event.canceled)
	elif event is InputEventMouseMotion:
		if _pointer == MOUSE:
			if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_drag(event.position.x, MOUSE)
			else:
				_release()
		elif _pointer == NO_DRAG:
			outline.highlight(null)
			var pixel: Vector2 = event.position / size * Vector2(_scene.get_viewport().size)
			if not _options.reduced_motion and _scene.lamp_at(pixel) >= 0:
				mouse_default_cursor_shape = CURSOR_POINTING_HAND
			else:
				mouse_default_cursor_shape = CURSOR_HSIZE if _scene.can_turn(pixel) else CURSOR_ARROW
	elif event is InputEventScreenTouch:
		if event.pressed:
			_press(event.position, event.index)
		elif event.index == _pointer:
			_release()
	elif event is InputEventScreenDrag:
		_drag(event.position.x, event.index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release()


func prepare() -> void:
	_scene.reset_view()
	_preview = _garage.fleet.find_custom(func(spec: Dictionary): return spec.id == _garage.preview_coach)
	_show_bus(true)


func arrive() -> void:
	show()
	_arrange()
	actions[0].grab_focus()


func leave() -> void:
	if _overlay.visible:
		_close_book()
	hide()
	_release()
	_scene.reset_lamps()
	_scene.finish_motion()


func select(index: int) -> void:
	if index == _preview:
		if category != -1:
			go_back()
		return
	_release()
	_preview = index
	var id: String = _garage.fleet[index].id
	if _options.is_coach_unlocked(id):
		_garage.preview_coach = id
		_options.set_coach(id)
	_show_bus(false)


func _show_bus(instant: bool) -> void:
	var spec: Dictionary = _garage.fleet[_preview]
	_overview(instant or _options.reduced_motion)
	_id = spec.id
	_scene.display(spec, _options.coach_style(_id), instant or _options.reduced_motion)
	rack.select(_preview)
	_refresh_pending = not (instant or _options.reduced_motion)
	if not _refresh_pending:
		_refresh_hint()
	if not instant:
		rack.hooks[_preview % KeyBoard.COUNT].grab_focus()


func _refresh_hint() -> void:
	_refresh_pending = false
	_hints.visible = not _options.is_coach_unlocked(_id)
	if _hints.visible:
		_hints.text = "Conduite verrouillée\n" + _garage.lock_reason(_id)


func _clear_aisle(t: float) -> void:
	# Laisser voir l'arrivée depuis la gauche et le braquage des roues.
	if _refresh_pending and t >= .09:
		_refresh_hint()
	var opacity := 1.0 - smoothstep(.0, .09, t) + smoothstep(.86, .98, t)
	_controls.modulate.a = opacity
	_controls.visible = category < 0 and opacity > .0 and not _overlay.visible
	back.modulate.a = opacity
	back.visible = opacity > .0 and not _overlay.visible


func _overview(instant: bool) -> void:
	category = -1
	_picker.hide()
	_dim.hide()
	panel_toggled.emit(false)
	_controls.visible = _controls.modulate.a > .0
	_scene.inspect(false, instant)
	for sample in samples:
		sample.queue_free()
	samples.clear()
	_arrange()


func go_back() -> void:
	if _overlay.visible:
		if book.hint.visible:
			book.clear_hint()
		else:
			book.go_back()
		return
	if category < 0:
		closed.emit()
		return
	var last := category
	_overview(_options.reduced_motion)
	actions[last].grab_focus()


func open(which: int) -> void:
	if category != -1 or _refresh_pending or _overlay.visible:
		return
	_release()
	category = which
	_scene.inspect(category != 0, _options.reduced_motion)
	_controls.hide()
	_heading.text = Choice.CATEGORIES[which]
	var columns: int = [6, 5, 2][which]
	var tile: Vector2 = [Vector2(64, 64), Vector2(79, 79), Vector2(216, 88)][which]
	_catalogue = Catalogue.options(_id, which)
	var count := _catalogue.size()
	var step := tile + Vector2(12, 12)
	_picker.size = Vector2(40, 125) + step * Vector2(columns, ceili(count / float(columns)))
	panel_toggled.emit(true)
	_dim.show()
	_picker.show()
	_description.position = Vector2(25, _picker.size.y - 51)
	_description.clip_text = true
	_description.size.x = _picker.size.x - 50
	for i in count:
		var sample := Choice.new(Choice.Kind.SWATCH if which == 0 else Choice.Kind.MODEL, i)
		sample.size = tile
		sample.position = Vector2(26, 72) + step * Vector2(i % columns, floori(i / float(columns)))
		if which == 0:
			sample.pigment = _catalogue[i].color
		else:
			sample.thumbnail = Catalogue.preview(_id, which, i)
		_picker.add_child(sample)
		samples.append(sample)
		sample.accessibility_name = _title(i)
		sample.pressed.connect(apply.bind(i))
		sample.mouse_entered.connect(_describe.bind(i))
		sample.mouse_exited.connect(_describe)
		sample.focus_entered.connect(_describe.bind(i))
		sample.focus_exited.connect(_describe)
	_arrange()
	_mark_selection()
	samples[_options.coach_style(_id)[which]].grab_focus()


func _title(index: int) -> String:
	if category == 0:
		var paint: Dictionary = _catalogue[index]
		return "%s   ·   %s" % [paint.name, paint.finish]
	return _catalogue[index]


func _describe(index := -1) -> void:
	if category >= 0:
		_description.text = _title(index if index >= 0 else _options.coach_style(_id)[category])


func apply(index: int) -> void:
	var style := _options.coach_style(_id)
	if category == -1 or style[category] == index:
		return
	style[category] = index
	_options.set_coach_style(_id, style)
	_scene.display(_garage.fleet[_preview], _options.coach_style(_id), true)
	_mark_selection()


func _mark_selection() -> void:
	var selected := _options.coach_style(_id)[category]
	for sample in samples:
		sample.chosen = sample.index == selected
	_describe()


func _arrange() -> void:
	if not visible:
		return
	var area: Vector2 = get_parent().size
	scale = Vector2.ONE * Pixel.fit(area)
	size = area / scale
	book.arrange(size)
	_controls.size = size
	_hints.position = Vector2((size.x - _hints.size.x) * .5, 28)
	outline.arrange(area, _scene.camera)
	for action in actions + [powers]:
		action.arrange(size, _scene.camera)
	_picker.position = Vector2(size.x * .03, minf(size.y * .32, size.y - _picker.size.y - 25))
	back.kind = Choice.Kind.BACK if category < 0 else Choice.Kind.CLOSE
	back.size = Vector2(193, 60) if category < 0 else Vector2(104, 37)
	back.position = Vector2(32, size.y - 96) if category < 0 else _picker.position + Vector2(_picker.size.x - 126, 16)
	rack.arrange(size)
