extends Control
## L’aperçu d’une clé verrouillée reste local au hangar.
signal closed

const Building := preload("res://view/hangar/hangar.gd")
const Garage := preload("res://ui/arcade/garage.gd")
const Options := preload("res://ui/cabinet_options.gd")
const Style := preload("res://view/alpin_style.gd")
const Choice := preload("res://ui/hangar/choice.gd")
const KeyBoard := preload("res://ui/hangar/key_board.gd")
const Pixel := preload("res://ui/pixel.gd")

var rack := KeyBoard.new()
var actions: Array[Choice] = []
var samples: Array[Choice] = []
var back := Choice.new(Choice.Kind.BACK, -1)
var category := -1
var _scene: Building
var _garage: Garage
var _options: Options
var _preview := -1
var _refresh_pending := false
var _controls := Control.new()
var _hints := Label.new()
var _picker := Panel.new()
var _heading := Label.new()
var _description := Label.new()
var _logo := TextureRect.new()


func setup(scene: Building, garage: Garage, options: Options, logo: Texture2D) -> void:
	hide()
	_scene = scene
	_scene.swap_progress.connect(_clear_aisle)
	_garage = garage
	_options = options
	mouse_filter = MOUSE_FILTER_IGNORE
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	var shade := ColorRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	shade.material = ShaderMaterial.new()
	shade.material.shader = preload("res://ui/hangar/vignette.gdshader")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_logo.texture = logo
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.mouse_filter = MOUSE_FILTER_IGNORE
	_logo.position = Vector2(44, 31)
	_logo.size = Vector2(415, 104)
	add_child(_logo)
	add_child(_controls)
	_controls.mouse_filter = MOUSE_FILTER_IGNORE
	for i in 3:
		var action := Choice.new(Choice.Kind.ACTION, i)
		_controls.add_child(action)
		action.name = ["Paint", "Wheels", "Stickers"][i]
		action.accessibility_name = Choice.CATEGORIES[i]
		action.size = Vector2(323, 73)
		action.position.y = i * 83
		action.pressed.connect(open.bind(i))
		actions.append(action)
	_controls.add_child(_hints)
	_hints.position = Vector2(0, -139)
	_hints.size = Vector2(323, 124)
	_hints.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hints.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var card := Choice.frame(Color("142635ed"), Color.TRANSPARENT, 15, 0)
	card.set_content_margin_all(9)
	_hints.add_theme_stylebox_override("normal", card)
	Pixel.label(_hints, 26, 700, Choice.CREAM)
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
	for action in actions:
		action.focus_neighbor_right = action.get_path_to(rack.hooks[0])
	back.focus_neighbor_right = back.get_path_to(rack.arrows[0])
	get_parent().resized.connect(_arrange)


func prepare() -> void:
	_preview = _garage.fleet.find_custom(func(spec: Dictionary): return spec.id == _garage.preview_coach)
	_show_bus(true)


func arrive() -> void:
	show()
	_arrange()
	_focus_start()


func leave() -> void:
	hide()
	_scene.inspect(false, true)


func _focus_start() -> void:
	if not actions[0].disabled:
		actions[0].grab_focus()
	else:
		rack.hooks[_preview % KeyBoard.COUNT].grab_focus()


func select(index: int) -> void:
	if index == _preview:
		if category != -1:
			go_back()
		return
	_preview = index
	var id: String = _garage.fleet[index].id
	if _options.is_coach_unlocked(id):
		_garage.preview_coach = id
		_options.set_coach(id)
	_show_bus(false)


func _show_bus(instant: bool) -> void:
	var spec: Dictionary = _garage.fleet[_preview]
	_overview(instant or _options.reduced_motion)
	_scene.display(spec, _options.alpin_style, instant or _options.reduced_motion)
	rack.select(_preview)
	_refresh_pending = not (instant or _options.reduced_motion)
	if not _refresh_pending:
		_refresh_actions()
	if not instant:
		rack.hooks[_preview % KeyBoard.COUNT].grab_focus()


func _refresh_actions() -> void:
	_refresh_pending = false
	var spec: Dictionary = _garage.fleet[_preview]
	var locked := not _options.is_coach_unlocked(spec.id)
	for action in actions:
		action.disabled = spec.id != "alpin" or locked
		action.focus_mode = FOCUS_NONE if action.disabled else FOCUS_ALL
		action.mouse_default_cursor_shape = CURSOR_ARROW if action.disabled else CURSOR_POINTING_HAND
		action.queue_redraw()
	_hints.visible = actions[0].disabled
	_hints.text = ("Bus verrouillé\n" + _garage.lock_reason(spec.id)) if locked \
		else "Choisis L’Alpin pour le personnaliser."


func _clear_aisle(t: float) -> void:
	# Laisser voir l'arrivée depuis la gauche et le braquage des roues.
	if _refresh_pending and t >= .09:
		_refresh_actions()
	var opacity := 1.0 - smoothstep(.0, .09, t) + smoothstep(.86, .98, t)
	_controls.modulate.a = opacity
	_controls.visible = category < 0 and opacity > .0
	back.modulate.a = opacity
	back.visible = opacity > .0


func _overview(instant: bool) -> void:
	category = -1
	_picker.hide()
	_controls.visible = _controls.modulate.a > .0
	_scene.inspect(false, instant)
	for sample in samples:
		sample.queue_free()
	samples.clear()
	_arrange()


func go_back() -> void:
	if category < 0:
		closed.emit()
		return
	var last := category
	_overview(_options.reduced_motion)
	actions[last].grab_focus()


func open(which: int) -> void:
	if category != -1 or _refresh_pending or actions[which].disabled:
		return
	category = which
	_scene.inspect(category != 0, _options.reduced_motion)
	_controls.hide()
	_heading.text = Choice.CATEGORIES[which]
	var columns: int = [6, 5, 2][which]
	var tile: Vector2 = [Vector2(53, 53), Vector2(75, 75), Vector2(166, 75)][which]
	var count: int = [Style.PAINTS.size(), Style.WHEELS.size(), Style.STICKERS.size()][which]
	var step := tile + Vector2(12, 12)
	_picker.size = Vector2(40, 125) + step * Vector2(columns, ceili(count / float(columns)))
	_picker.show()
	_description.position = Vector2(25, _picker.size.y - 51)
	for i in count:
		var sample := Choice.new(Choice.Kind.SWATCH if which == 0 else Choice.Kind.MODEL, i)
		sample.size = tile
		sample.position = Vector2(26, 72) + step * Vector2(i % columns, floori(i / float(columns)))
		if which == 0:
			sample.pigment = Style.PAINTS[i].color
		else:
			sample.thumbnail = Style.thumbnail(which, i)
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
	samples[_options.alpin_style[which]].grab_focus()


func _title(index: int) -> String:
	if category == 0:
		var paint: Dictionary = Style.PAINTS[index]
		return "%s   ·   %s" % [paint.name, paint.finish]
	return Style.WHEELS[index] if category == 1 else Style.STICKERS[index]


func _describe(index := -1) -> void:
	if category >= 0:
		_description.text = _title(index if index >= 0 else _options.alpin_style[category])


func apply(index: int) -> void:
	var style := _options.alpin_style
	if category == -1 or style[category] == index:
		return
	style[category] = index
	_options.set_alpin_style(style)
	_scene.display(_garage.fleet[_preview], _options.alpin_style, true)
	_mark_selection()


func _mark_selection() -> void:
	for sample in samples:
		sample.chosen = sample.index == _options.alpin_style[category]
	_describe()


func _arrange() -> void:
	if not visible:
		return
	var area: Vector2 = get_parent().size
	scale = Vector2.ONE * Pixel.fit(area)
	size = area / scale
	var mid := size.y * .53
	var left := maxf(48, (size.x - 1600.0) * .5 + 48)
	_logo.position.x = left - 4
	_controls.position = Vector2(left, mid - 112)
	_picker.position = Vector2(left - 5, mid - _picker.size.y * .5)
	back.position = Vector2(left, _controls.position.y + 251 if category < 0 else _picker.position.y + _picker.size.y + 8)
	rack.arrange(size)
