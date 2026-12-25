extends ScrollContainer
## Saisie de l’adresse LAN au clavier ou à la manette.

signal join_requested(address: String)
signal warning_changed(message: String)

const Style := preload("res://ui/coop/menu_style.gd")

var _join_frame: PanelContainer
var _address: LineEdit
var _keypad_toggle: Button
var _keypad: GridContainer


func _ready() -> void:
	name = "RejoindreLAN"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(center)
	_join_frame = PanelContainer.new()
	_join_frame.add_theme_stylebox_override("panel", Style.box(Style.PANEL, Style.EDGE, 20))
	center.add_child(_join_frame)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 12)
	_join_frame.add_child(form)
	form.add_child(Style.label("Adresse de la machine hôte", 18))
	var instructions := Style.label("Recopie l’adresse affichée dans le salon LAN de l’hôte.", 15, Style.MUTED)
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	form.add_child(instructions)
	_address = LineEdit.new()
	_address.name = "AdresseHote"
	_address.accessibility_name = "Adresse de la machine hôte"
	_address.placeholder_text = "192.168.1.20"
	_address.custom_minimum_size.y = 48
	_address.add_theme_font_size_override("font_size", 17)
	_address.add_theme_stylebox_override("normal", Style.box(Style.INK, Style.EDGE, 9))
	_address.max_length = 96
	_address.clear_button_enabled = true
	_address.text_submitted.connect(_submit_address)
	form.add_child(_address)
	_build_keypad(form)
	var connect_button := Button.new()
	connect_button.name = "ConnexionLAN"
	connect_button.text = "Rejoindre"
	connect_button.theme_type_variation = &"ExpressCoop"
	connect_button.custom_minimum_size.y = 46
	connect_button.icon = preload("res://ui/icons/express-duo.svg")
	connect_button.pressed.connect(func(): _submit_address(_address.text))
	form.add_child(connect_button)


func _build_keypad(form: VBoxContainer) -> void:
	_keypad_toggle = Button.new()
	_keypad_toggle.name = "ClavierAdresse"
	_keypad_toggle.theme_type_variation = &"MenuBack"
	_keypad_toggle.custom_minimum_size.y = 34
	_keypad_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_keypad_toggle.pressed.connect(func(): _set_keypad_open(not _keypad.visible))
	form.add_child(_keypad_toggle)
	_keypad = GridContainer.new()
	_keypad.columns = 3
	_keypad.add_theme_constant_override("h_separation", 8)
	_keypad.add_theme_constant_override("v_separation", 8)
	form.add_child(_keypad)
	for digit: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "Effacer"]:
		var button := Button.new()
		button.text = digit
		button.custom_minimum_size.y = 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_press_address_key.bind(digit))
		_keypad.add_child(button)


func _set_keypad_open(open: bool) -> void:
	_keypad.visible = open
	_keypad_toggle.text = "Fermer le clavier" if open else "Clavier à l’écran"
	if open:
		_keypad.get_child(0).grab_focus()


func _press_address_key(digit: String) -> void:
	if digit == "Effacer":
		_address.text = _address.text.left(-1)
	elif _address.text.length() < _address.max_length:
		_address.text += digit
	_address.caret_column = _address.text.length()


func _submit_address(value: String) -> void:
	var address := value.strip_edges()
	if address.is_empty():
		warning_changed.emit("Saisis l’adresse affichée sur l’ordinateur hôte.")
		_address.grab_focus()
	else:
		join_requested.emit(address)


func arrange(available_width: float) -> void:
	_join_frame.custom_minimum_size.x = clampf(available_width - 20.0, 300.0, 478.0)


func focus_address() -> void:
	_set_keypad_open(false)
	_address.grab_focus()


func handle_shortcut(event: InputEventJoypadButton) -> bool:
	if event.button_index == JOY_BUTTON_A and _address.has_focus():
		_set_keypad_open(true)
	elif event.button_index == JOY_BUTTON_B and _keypad.visible:
		_set_keypad_open(false)
		_address.grab_focus()
	elif event.button_index == JOY_BUTTON_START:
		_submit_address(_address.text)
	else:
		return false
	return true
