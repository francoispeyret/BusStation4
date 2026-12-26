extends HBoxContainer
## Saisie de l’adresse LAN au clavier ou à la manette.

signal join_requested(address: String)
signal warning_changed(message: String)

const Style := preload("res://ui/coop/menu_style.gd")
const Pixel := preload("res://ui/pixel.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")

var on_paper := false
var _address := LineEdit.new()
var _keypad_toggle := Button.new()
var _keypad := GridContainer.new()
var _pad_column := VBoxContainer.new()


func _ready() -> void:
	name = "RejoindreLAN"
	if on_paper:
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", 126)
	var form := VBoxContainer.new()
	form.alignment = BoxContainer.ALIGNMENT_CENTER
	form.custom_minimum_size.x = 502
	form.add_theme_constant_override("separation", 20)
	add_child(form)
	var heading := Style.label("Adresse de l’hôte", 39, Pixel.MINT)
	var instruction := Style.label("Recopie l’adresse affichée dans le salon.", 24, Pixel.PAPER, 500)
	form.add_child(heading)
	form.add_child(instruction)
	_address.name = "AdresseHote"
	_address.accessibility_name = "Adresse de la machine hôte"
	_address.placeholder_text = "192.168.1.20"
	_address.custom_minimum_size.y = 81
	_address.add_theme_font_size_override("font_size", Pixel.font_size(44))
	_address.add_theme_font_override("font", Pixel.font())
	_address.add_theme_color_override("clear_button_color", Pixel.INK)
	_address.max_length = 96
	_address.clear_button_enabled = true
	_address.text_submitted.connect(_submit_address)
	form.add_child(_address)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	form.add_child(buttons)
	_keypad_toggle.name = "ClavierAdresse"
	_keypad_toggle.custom_minimum_size = Vector2(285, 58)
	_keypad_toggle.pressed.connect(func(): _set_keypad_open(not _keypad.visible))
	Pixel.button(_keypad_toggle, "cream", 25)
	buttons.add_child(_keypad_toggle)
	var connect_button := Button.new()
	connect_button.name = "ConnexionLAN"
	connect_button.text = "Rejoindre"
	connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Pixel.button(connect_button, "gold", 28)
	connect_button.pressed.connect(func(): _submit_address(_address.text))
	buttons.add_child(connect_button)
	if on_paper:
		Page.label(heading, 32, 700, Page.TEAL)
		Page.label(instruction, 21)
		_address.add_theme_color_override("font_color", Page.INK)
		_address.add_theme_color_override("caret_color", Page.INK)
		_address.add_theme_color_override("font_placeholder_color", Color(Page.INK, .65))
		_address.add_theme_stylebox_override("focus", Page.focus())
		var field := Page.box(Page.CREAM)
		field.set_content_margin_all(12)
		field.set_border_width_all(2)
		field.border_color = Color(Page.INK, .32)
		_address.add_theme_stylebox_override("normal", field)
		Page.button(_keypad_toggle, false, 22)
		Page.button(connect_button, true)
	else:
		add_spacer(false)
	_pad_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_pad_column.add_theme_constant_override("separation", 18)
	add_child(_pad_column)
	var title := Style.label("Saisie à la manette", 27, Pixel.MINT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pad_column.add_child(title)
	_keypad.columns = 3
	_keypad.add_theme_constant_override("h_separation", 16)
	_keypad.add_theme_constant_override("v_separation", 18)
	_pad_column.add_child(_keypad)
	for digit: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "Effacer"]:
		var button := Button.new()
		button.text = digit
		button.custom_minimum_size = Vector2(130, 68)
		button.pressed.connect(_press_address_key.bind(digit))
		if on_paper:
			Page.button(button, digit == "Effacer", 22 if digit == "Effacer" else 31)
		else:
			Pixel.button(button, "dark" if digit == "Effacer" else "cream", 24 if digit == "Effacer" else 36)
		_keypad.add_child(button)
	var help := Style.label("Valide avec A ou ×", 23, Pixel.PAPER, 500)
	if on_paper:
		Page.label(title, 24, 700, Page.TEAL)
		Page.label(help, 20)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pad_column.add_child(help)


func _set_keypad_open(open: bool) -> void:
	_pad_column.visible = open
	_keypad.visible = open
	_keypad_toggle.text = "Fermer le clavier" if open else "Clavier manette"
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
