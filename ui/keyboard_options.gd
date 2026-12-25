extends MarginContainer

signal changed(changes: Dictionary)

const Pixel := preload("res://ui/pixel.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const HELP := "Choisis une touche pour la modifier. Pause avec P ou Échap."
const GOLD := Pixel.GOLD
const MINT := Pixel.BLUE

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

var _layout_buttons := HBoxContainer.new()
var _pad_grid := GridContainer.new()
var _stop_listening := Button.new()
var _gamepad := false
var _playstation := false
var _changes := {}
var _buttons: Dictionary[String, Button] = {}
var _selected := ""
var _defaults: Dictionary[String, InputEventKey] = {}
var _owners := {}


func setup(changes: Dictionary) -> void:
	_setup_commands()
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
	Pixel.label(label, 22, 600, color)
	if header:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grid.add_child(label)


func _add_key(action: StringName, index: int, title: String) -> void:
	var id := Keyboard.slot(action, index)
	var button := Button.new()
	button.name = "%s_%d" % [action, index]
	button.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
	button.custom_minimum_size = Vector2(148, 37)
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
	_layout_buttons.visible = is_visible_in_tree()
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
		Pixel.button(button, "mint" if _changes.has(id) else "cream", 21)
	_reset.disabled = _changes.is_empty()


func _listen(id: String) -> void:
	_cancel()
	_buttons[id].grab_focus()
	_selected = id
	_buttons[id].text = "…"
	Pixel.button(_buttons[id], "gold", 21)
	_reset.hide()
	_stop_listening.show()
	_help.text = "Appuie sur une touche · Échap pour annuler"
	_help.add_theme_color_override("font_color", GOLD)


func _cancel() -> void:
	if not _selected.is_empty():
		_buttons[_selected].text = Keyboard.label(_key(_selected))
		Pixel.button(_buttons[_selected], "mint" if _changes.has(_selected) else "cream", 21)
		_selected = ""
	_stop_listening.hide()
	_reset.visible = _grid.visible
	_help.text = HELP if _grid.visible else "Règle ta vitesse avec le stick gauche ou la croix directionnelle."
	_help.add_theme_color_override("font_color", Pixel.PAPER)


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
			if not _stop_listening.get_rect().has_point(_stop_listening.get_parent().get_local_mouse_position()):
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
	active = active or _pad_grid.visible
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


func _setup_commands() -> void:
	var tabs := get_parent() as TabContainer
	_layout_buttons.name = "CommandLayouts"
	_layout_buttons.visible = is_visible_in_tree()
	tabs.get_tab_bar().add_child(_layout_buttons)
	_layout_buttons.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_layout_buttons.offset_left = -296
	_layout_buttons.add_theme_constant_override("separation", 12)
	for title in ["Clavier", "Manette"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size.x = 142
		button.pressed.connect(_switch_layout.bind(title == "Manette"))
		_layout_buttons.add_child(button)
	$Content.move_child($Content/Tools, -1)
	$Content/Scroll/Inset/Rows.add_theme_constant_override("separation", 6)
	$Content/Scroll/Inset/Rows/Hint.hide()
	$Content/Scroll.add_theme_stylebox_override("panel", Pixel.box("panel"))
	_grid.add_theme_constant_override("v_separation", 5)
	_grid.get_parent().add_child(_pad_grid)
	_pad_grid.name = "Gamepads"
	_pad_grid.columns = 3
	_pad_grid.add_theme_constant_override("v_separation", 5)
	for row in [
		["Action", "Xbox", "PlayStation"],
		["Braquer", "Stick gauche", "Stick gauche"],
		["Ralentir", "LT", "L2"], ["Accélérer", "RT", "R2"], ["Freiner", "X", "Carré"],
		["Drift gauche", "LB", "L1"], ["Drift droite", "RB", "R1"],
		["Lancer un sort", "A", "Croix"], ["Pause", "Menu", "Options"],
	]:
		for i in 3:
			var cell := Label.new()
			cell.text = row[i]
			cell.size_flags_horizontal = SIZE_EXPAND_FILL
			var heading: bool = row[0] == "Action"
			if i != 0:
				cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if i == 0 or heading:
				Pixel.label(cell, 22, 600, [Pixel.MUTED, Pixel.MINT, Pixel.BLUE][i] if heading else Pixel.PAPER)
			else:
				var color := "mint" if row[i] == "A" else "blue" if row[i] in ["X", "Croix"] else "cream"
				cell.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
				cell.custom_minimum_size = Vector2(194 if row[i].length() > 9 else 126, 37)
				cell.add_theme_stylebox_override("normal", Pixel.box(color))
				Pixel.label(cell, 21, 600, Pixel.INK)
			_pad_grid.add_child(cell)
	Pixel.label(_help, 22, 500, Pixel.PAPER, 6)
	Pixel.button(_reset, "cream", 23)
	_reset.custom_minimum_size = Vector2(218, 46)
	_stop_listening.name = "CancelBinding"
	_stop_listening.text = "Annuler"
	_stop_listening.custom_minimum_size = _reset.custom_minimum_size
	_stop_listening.focus_mode = Control.FOCUS_NONE
	Pixel.button(_stop_listening, "cream", 23)
	_stop_listening.pressed.connect(_cancel)
	$Content/Tools.add_child(_stop_listening)
	_switch_layout(false)


func _switch_layout(pad: bool) -> void:
	_grid.visible = not pad
	_pad_grid.visible = pad
	if not _desktop_keys.is_empty():
		show_gamepad_keys(_gamepad, _playstation)
	$Content/Scroll.scroll_vertical = 0
	_cancel()
	for i in 2:
		Pixel.button(_layout_buttons.get_child(i), "gold" if bool(i) == pad else "dark", 24)
