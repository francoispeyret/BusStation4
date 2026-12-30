extends Control
## Cibles de navigation placées sur les clés du modèle, y compris au redimensionnement.
signal chosen(index: int)

const Building := preload("res://view/hangar/hangar.gd")
const Options := preload("res://ui/cabinet_options.gd")
const Choice := preload("res://ui/hangar/choice.gd")
const Pixel := preload("res://ui/pixel.gd")
const COUNT := 6

var hooks: Array[Choice] = []
var arrows: Array[Choice] = []
var page := 0
var _fleet: Array
var _preview := -1
var _described := -1
var _scene: Building
var _options: Options
var _caption := Label.new()


func setup(scene: Building, fleet: Array, options: Options) -> void:
	_scene = scene
	_scene.swap_progress.connect(_clear_passage)
	_fleet = fleet
	_options = options
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in COUNT:
		var hook := Choice.new(Choice.Kind.HOOK, i)
		hook.name = "Hook%d" % i
		add_child(hook)
		hooks.append(hook)
		hook.pressed.connect(func(): chosen.emit(page * COUNT + hook.index))
		hook.mouse_entered.connect(_describe.bind(i))
		hook.mouse_exited.connect(_describe)
		hook.focus_entered.connect(_describe.bind(i))
		hook.focus_exited.connect(_describe)
	for direction: int in [-1, 1]:
		var arrow := Choice.new(Choice.Kind.ARROW, direction)
		arrow.visible = _fleet.size() > COUNT
		arrow.accessibility_name = "Clés suivantes" if direction > 0 else "Clés précédentes"
		arrow.tooltip_text = arrow.accessibility_name
		add_child(arrow)
		arrows.append(arrow)
		arrow.pressed.connect(turn.bind(direction))
	add_child(_caption)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.clip_text = true
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	_caption.add_theme_font_override("font", Pixel.font(700))
	_caption.add_theme_color_override("font_color", Choice.CREAM)


func _clear_passage(t: float) -> void:
	# Les cibles suivent la caméra, y compris pendant son recul.
	arrange(size)
	modulate.a = 1.0 - smoothstep(.15, .22, t) + smoothstep(.55, .63, t)


func select(index: int) -> void:
	_preview = index
	page = floori(index / float(COUNT))
	_fill()


func turn(direction: int) -> void:
	page = posmod(page + direction, ceili(_fleet.size() / float(COUNT)))
	_fill()


func _fill() -> void:
	for i in COUNT:
		var n := page * COUNT + i
		var button := hooks[i]
		button.visible = n < _fleet.size()
		if not button.visible:
			_scene.set_key(i, -1, false, false)
			continue
		var locked := not _options.is_coach_unlocked(_fleet[n].id)
		button.chosen = n == _preview
		button.accessibility_name = _fleet[n].name + (" · Verrouillé" if locked else "")
		_scene.set_key(i, n, locked, button.chosen)
	_describe()


func _describe(slot := -1) -> void:
	_described = slot
	var start := page * COUNT
	var index := start + slot if slot >= 0 else _preview
	if index >= start and index < mini(start + COUNT, _fleet.size()):
		_caption.text = _fleet[index].name
	else:
		_caption.text = "Clés %02d – %02d" % [start + 1, mini(start + COUNT, _fleet.size())]
	var px := 23
	while px > 13 and Pixel.font(700).get_string_size(_caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > _caption.size.x:
		px -= 1
	_caption.add_theme_font_size_override("font_size", px)


func _project(p: Vector3) -> Vector2:
	var pixels := _scene.camera.unproject_position(_scene.board.to_global(p))
	return pixels * size / Vector2(_scene.get_viewport().size)


func arrange(area: Vector2) -> void:
	size = area
	for i in COUNT:
		var p := _scene.keys[i].position + Vector3(0, -.49, .08)
		var center := _project(p)
		var span := _project(p + Vector3(.9, -1.12, 0)) - center
		hooks[i].size = span
		hooks[i].position = center - span * .5
	var a := _project(Vector3(-1.59, -1.23, .247))
	var b := _project(Vector3(1.59, -1.23, .247))
	for i in 2:
		arrows[i].size = Vector2(56, 51)
		arrows[i].position = (a if i == 0 else b) - arrows[i].size * .5
	_caption.size = Vector2(b.distance_to(a) - 53, 48)
	_caption.pivot_offset = _caption.size * .5
	_caption.position = (a + b - _caption.size) * .5
	_caption.rotation = a.angle_to_point(b)
	_describe(_described)
