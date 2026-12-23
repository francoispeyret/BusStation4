extends MarginContainer

signal changed(changes: Dictionary)

const Keyboard := preload("res://ui/keyboard_bindings.gd")
const HELP := "Choisis une touche, puis appuie sur la nouvelle."
const GOLD := Color("#ffce73")
const MINT := Color("#76e1af")

const STICK_ICON := preload("res://ui/icons/controls/pad-stick.svg")
const XBOX_KEYS := [
	[STICK_ICON, "Stick gauche"],
	[preload("res://ui/icons/controls/xbox-rt.svg"), "RT"],
	[preload("res://ui/icons/controls/xbox-lt.svg"), "LT"],
	[preload("res://ui/icons/controls/xbox-x.svg"), "X"],
	[preload("res://ui/icons/controls/xbox-menu.svg"), "Menu"],
]
const PLAYSTATION_KEYS := [
	[STICK_ICON, "Stick gauche"],
	[preload("res://ui/icons/controls/ps-r2.svg"), "R2"],
	[preload("res://ui/icons/controls/ps-l2.svg"), "L2"],
	[preload("res://ui/icons/controls/ps-square.svg"), "Carré"],
	[preload("res://ui/icons/controls/ps-options.svg"), "Options"],
]

@onready var _help: Label = $Content/Tools/Help
@onready var _reset: Button = $Content/Tools/Reset
@onready var _grid: GridContainer = $Content/Scroll/Inset/Rows/Grid

@onready var _key_icons: Array[TextureRect] = [
	%CommandHints/Steer/Key1, %CommandHints/Speed/Key1, %CommandHints/Speed/Key2,
	%CommandHints/Brake/Key1, %CommandHints/Pause/Key1,
]
@onready var _keyboard_icons: Dictionary[StringName, TextureRect] = {
	&"drive_left_p2": %CommandHints/Steer/Key1, &"drive_right_p2": %CommandHints/Steer/Key2,
	&"speed_up_p2": %CommandHints/Speed/Key1, &"speed_down_p2": %CommandHints/Speed/Key2,
	&"brake": %CommandHints/Brake/Key1,
}

var _desktop_keys: Array[Array] = []
var _custom_keys: Dictionary[StringName, Label] = {}

var _gamepad := false
var _playstation := false
var _changes := {}
var _buttons: Dictionary[String, Button] = {}
var _selected := ""
var _defaults: Dictionary[String, InputEventKey] = {}
var _owners := {}


func setup(changes: Dictionary) -> void:
	for icon: TextureRect in _key_icons:
		_desktop_keys.append([icon.texture, icon.accessibility_name])
	for action in _keyboard_icons:
		var cap: Label = %CommandHints/Dodge/Key1.duplicate()
		_keyboard_icons[action].add_sibling(cap)
		_custom_keys[action] = cap
	_add_label("Action", Color("#bfc8c7"))
	_add_label("J1 · Gauche", GOLD, true)
	_add_label("J2 · Droite", MINT, true)
	_add_label("J2 · Alternative", MINT, true)
	for i in Keyboard.TITLES.size():
		_add_label(Keyboard.TITLES[i], Color("#fff2d9"))
		_add_key(Keyboard.LEFT[i], 0, "J1 · " + Keyboard.TITLES[i])
		for j in 2:
			_add_key(Keyboard.RIGHT[i], j, "J2 · " + Keyboard.TITLES[i])
	_reset.pressed.connect(func(): _save({}))
	visibility_changed.connect(_on_visibility_changed)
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


func _add_key(action: StringName, index: int, title: String) -> void:
	var id := Keyboard.slot(action, index)
	var button := Button.new()
	button.name = "%s_%d" % [action, index]
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.theme_type_variation = &"KeyBinding"
	button.clip_text = true
	button.tooltip_text = title + (" · Alternative" if index == 1 else "")
	button.pressed.connect(_listen.bind(id))
	button.focus_exited.connect(_cancel)
	_grid.add_child(button)
	_buttons[id] = button
	_defaults[id] = Keyboard.defaults(action)[index]


func _apply(changes: Dictionary) -> void:
	_changes = changes
	Keyboard.apply(changes)
	_refresh()


func _key(id: String) -> Key:
	if _changes.has(id):
		return int(_changes[id]) as Key
	return Keyboard.code(_defaults[id])


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		# Les raccourcis au-dessus de la grille ne prennent pas le focus à la manette.
		$Content/Scroll.scroll_vertical = 0
	_refresh()


func _refresh() -> void:
	# Relire la disposition active à l’ouverture du panneau et à la réinitialisation.
	show_gamepad_keys(_gamepad, _playstation)
	_cancel()
	_owners.clear()
	for id in _buttons:
		var key := _key(id)
		_owners[key] = id
		var button := _buttons[id]
		button.text = Keyboard.label(key)
		button.accessibility_name = button.tooltip_text + " · " + button.text
		button.add_theme_color_override("font_color", MINT if _changes.has(id) else Color("#fff2d9"))
	_reset.disabled = _changes.is_empty()


func _listen(id: String) -> void:
	_cancel()
	_buttons[id].grab_focus()
	_selected = id
	_buttons[id].text = "…"
	_help.text = "Appuie sur une touche · Échap pour annuler"
	_help.add_theme_color_override("font_color", GOLD)


func _cancel() -> void:
	if not _selected.is_empty():
		_buttons[_selected].text = Keyboard.label(_key(_selected))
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
	if key == Keyboard.code(_defaults[_selected]):
		changes.erase(_selected)
	else:
		changes[_selected] = key
	_save(changes)


func _save(changes: Dictionary) -> void:
	_apply(changes)
	changed.emit(changes)


func show_gamepad_keys(active: bool, playstation: bool) -> void:
	_gamepad = active
	_playstation = playstation
	%CommandHints/Dodge/Key1.text = ("L1" if playstation else "LB") if active else Keyboard.names("dodge_left")[0]
	%CommandHints/Dodge/Key2.text = ("R1" if playstation else "RB") if active else Keyboard.names("dodge_right")[0]
	var keys: Array = _desktop_keys
	if active:
		keys = PLAYSTATION_KEYS if playstation else XBOX_KEYS
	for i in _key_icons.size():
		_key_icons[i].texture = keys[i][0]
		_key_icons[i].accessibility_name = keys[i][1]

	var steer := _key_icons[0]
	var second_steer: TextureRect = %CommandHints/Steer/Key2
	var cap_width := second_steer.custom_minimum_size.x
	var arrow_gap := second_steer.get_parent_control().get_theme_constant("separation")
	steer.custom_minimum_size.x = 2.0 * cap_width + arrow_gap if active else cap_width
	for action in _custom_keys:
		var cap := _custom_keys[action]
		var icon := _keyboard_icons[action]
		cap.text = Keyboard.names(action)[0]
		cap.visible = not active and cap.text != Keyboard.label(Keyboard.code(Keyboard.defaults(action)[0]))
		icon.visible = not cap.visible and (icon != second_steer or not active)
