extends MarginContainer

signal changed(changes: Dictionary)

const Keyboard := preload("res://ui/keyboard_bindings.gd")
const HELP := "Choisis une touche, puis appuie sur la nouvelle."
const GOLD := Color("#ffce73")
const MINT := Color("#76e1af")

@onready var _help: Label = $Content/Tools/Help
@onready var _reset: Button = $Content/Tools/Reset
@onready var _grid: GridContainer = $Content/Scroll/Inset/Rows/Grid

var _changes := {}
var _buttons: Dictionary[String, Button] = {}
var _selected := ""
var _original: Dictionary[String, Key] = {}
var _owners := {}


func setup(changes: Dictionary) -> void:
	_add_label("Action", Color("#bfc8c7"))
	_add_label("J1 · Gauche", GOLD, true)
	_add_label("J2 · Droite", MINT, true)
	_add_label("J2 · Alternative", MINT, true)
	for i in Keyboard.TITLES.size():
		_add_label(Keyboard.TITLES[i], Color("#fff2d9"))
		var left := HBoxContainer.new()
		_grid.add_child(left)
		for j in Keyboard.defaults(Keyboard.LEFT[i]).size():
			_add_key(left, Keyboard.LEFT[i], j, "J1 · " + Keyboard.TITLES[i])
		for j in 2:
			_add_key(_grid, Keyboard.RIGHT[i], j, "J2 · " + Keyboard.TITLES[i])
	_reset.pressed.connect(func(): _save({}))
	visibility_changed.connect(_cancel)
	_apply(changes)


func _add_label(title: String, color: Color, header := false) -> void:
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	if header:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grid.add_child(label)


func _add_key(parent: Container, action: StringName, index: int, title: String) -> void:
	var id := Keyboard.slot(action, index)
	var button := Button.new()
	button.name = "%s_%d" % [action, index]
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.theme_type_variation = &"KeyBinding"
	button.clip_text = true
	button.tooltip_text = title + (" · Alternative" if index == 1 else "")
	button.pressed.connect(_listen.bind(id))
	button.focus_exited.connect(_cancel)
	parent.add_child(button)
	_buttons[id] = button
	_original[id] = Keyboard.code(Keyboard.defaults(action)[index])


func _apply(changes: Dictionary) -> void:
	_changes = changes
	Keyboard.apply(changes)
	_owners.clear()
	for id in _buttons:
		var key := int(changes.get(id, _original[id])) as Key
		_owners[key] = id
		var button := _buttons[id]
		button.text = Keyboard.label(key)
		button.accessibility_name = button.tooltip_text + " · " + button.text
		button.add_theme_color_override("font_color", MINT if changes.has(id) else Color("#fff2d9"))
	_reset.disabled = changes.is_empty()
	_cancel()


func _listen(id: String) -> void:
	_cancel()
	_buttons[id].grab_focus()
	_selected = id
	_buttons[id].text = "…"
	_help.text = "Appuie sur une touche · Échap pour annuler"
	_help.add_theme_color_override("font_color", GOLD)


func _cancel() -> void:
	if not _selected.is_empty():
		_buttons[_selected].text = Keyboard.label(int(_changes.get(_selected, _original[_selected])) as Key)
		_selected = ""
	_help.text = HELP
	_help.remove_theme_color_override("font_color")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and not _selected.is_empty():
		_cancel()


func _input(event: InputEvent) -> void:
	if _selected.is_empty():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()
		return
	if not event is InputEventKey:
		if event is InputEventMouseButton and event.pressed:
			_cancel()
		return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo:
		return
	var key := Keyboard.code(event)
	if key == KEY_P:
		_help.text = "P est réservé à la pause. Choisis une autre touche."
		return
	if not Keyboard.assignable(key) or event.get_modifiers_mask() != 0:
		_help.text = "Utilise une touche seule · Échap pour annuler"
		return
	if _owners.has(key) and _owners[key] != _selected:
		_help.text = "%s est déjà utilisé pour %s." % [Keyboard.label(key), _buttons[_owners[key]].tooltip_text]
		return
	var changes := _changes.duplicate()
	if key == _original[_selected]:
		changes.erase(_selected)
	else:
		changes[_selected] = key
	_save(changes)


func _save(changes: Dictionary) -> void:
	_apply(changes)
	changed.emit(changes)
