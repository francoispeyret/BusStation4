extends Node

signal mode_changed
signal text_editing_changed(editing: bool)

const Store := preload("res://ui/cabinet_store.gd")
const INITIALS_ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const NAME_ALPHABET := INITIALS_ALPHABET + "0123456789-ÉÈÀÇ "
const FOCUS_COLOR := Color("#ffe19b")

var _device := -1
var _playstation := false
var _axis_values := {}
var _option_popups: Array[PopupMenu] = []
var _prompt: Control
var _outline := StyleBoxFlat.new()
var _field: LineEdit
var _original_text := ""
var _letter_slot := 0
var _alphabet := INITIALS_ALPHABET


func _ready() -> void:
	set_process(false)
	_outline.bg_color = Color.TRANSPARENT
	_outline.border_color = FOCUS_COLOR
	_outline.set_border_width_all(2)
	get_window().window_input.connect(_observe_input)
	Input.joy_connection_changed.connect(_on_connection_changed)


func _exit_tree() -> void:
	if is_instance_valid(_prompt) and _prompt.get_parent() == null:
		_prompt.free()


func watch_options(settings: Control) -> void:
	for option: OptionButton in settings.find_children("*", "OptionButton", true, false):
		var popup := option.get_popup()
		_option_popups.append(popup)
		popup.window_input.connect(_observe_input)


func is_option_open() -> bool:
	for popup: PopupMenu in _option_popups:
		if popup.visible:
			return true
	return false


func confirm_glyph() -> String:
	return ("×" if _playstation else "A") if _device >= 0 else ""


func playstation_active() -> bool:
	return _device >= 0 and _playstation


static func is_playstation(controller_name: String, guid: String, info: Dictionary) -> bool:
	if info.get("vendor_id", 0) == 0x054c or guid.substr(8, 4).to_lower() == "4c05":
		return true
	var names := (controller_name + " " + str(info.get("raw_name", ""))).to_lower()
	for identifier: String in ["playstation", "dualshock", "dualsense", "sixaxis", "ps3 controller", "ps4 controller", "ps5 controller"]:
		if identifier in names:
			return true
	return false


func _observe_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_set_device(event.device)
	elif event is InputEventJoypadMotion:
		_observe_axis(event)
	elif (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch) and event.is_pressed():
		_set_device(-1)
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and not event.relative.is_zero_approx():
		_set_device(-1)


func _observe_axis(event: InputEventJoypadMotion) -> void:
	var key := Vector2i(event.device, event.axis)
	var previous: float = _axis_values.get(key, 0.0)
	var magnitude := absf(event.axis_value)
	if magnitude < 0.12:
		_axis_values.erase(key)
	elif magnitude >= 0.20 and (signf(previous) != signf(event.axis_value) or magnitude >= absf(previous) + 0.15):
		_axis_values[key] = event.axis_value
		_set_device(event.device)


func _on_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	for key: Vector2i in _axis_values.keys():
		if key.x == device:
			_axis_values.erase(key)
	if _device == device:
		_set_device(-1)


func _set_device(device: int) -> void:
	if _device == device:
		return
	_device = device
	_playstation = device >= 0 and is_playstation(Input.get_joy_name(device), Input.get_joy_guid(device), Input.get_joy_info(device))
	if device < 0:
		_finish_text()
	set_process(device >= 0)
	mode_changed.emit()
	_refresh_prompt()
	_prompt.queue_redraw()


func _process(_dt: float) -> void:
	if is_instance_valid(_field) and not _field.has_focus():
		_finish_text()
	_refresh_prompt()


func _refresh_prompt() -> void:
	# Un bouton temporaire, comme une ligne de sauvegarde, peut avoir été
	# supprimé avec son indicateur entre deux images.
	if not is_instance_valid(_prompt):
		_prompt = Control.new()
		_prompt.name = "GamepadPrompt"
		_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_prompt.z_index = 1
		_prompt.draw.connect(_draw_prompt)
	var focus := get_viewport().gui_get_focus_owner() if _device >= 0 else null
	if focus is BaseButton and focus.disabled:
		focus = null
	if focus != null and not focus.is_visible_in_tree():
		focus = null
	if _prompt.get_parent() == focus:
		return
	if _prompt.get_parent() != null:
		_prompt.get_parent().remove_child(_prompt)
	if focus != null:
		focus.add_child(_prompt)
		_prompt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_prompt.queue_redraw()


func _draw_prompt() -> void:
	# Le liseré manette est à l’intérieur du bouton, au même rayon que le fond.
	var button := _prompt.get_parent() as Button
	var fill := button.get_theme_stylebox("normal") as StyleBoxFlat if button else null
	for corner in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]:
		_outline.set_corner_radius(corner, fill.get_corner_radius(corner) if fill else 6)
	_prompt.draw_style_box(_outline, Rect2(Vector2.ZERO, _prompt.size))
	if not (_prompt.get_parent() is BaseButton or _prompt.get_parent() is LineEdit):
		return
	var center := Vector2(_prompt.size.x - 5.0, 3.0)
	var face := Color("#1c4b87") if _playstation else Color("#265b34")
	_prompt.draw_circle(center, 12.0, FOCUS_COLOR, true, -1.0, true)
	_prompt.draw_circle(center, 10.0, face, true, -1.0, true)
	if _playstation:
		_prompt.draw_line(center - Vector2(4, 4), center + Vector2(4, 4), Color.WHITE, 2.0, true)
		_prompt.draw_line(center - Vector2(4, -4), center + Vector2(4, -4), Color.WHITE, 2.0, true)
	else:
		var font := _prompt.get_theme_default_font()
		var width := font.get_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_prompt.draw_string(font, center + Vector2(-width * 0.5, 4.5), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func handle_text(event: InputEvent, field: LineEdit, next: Button, initials := false) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion) or not field.has_focus():
		return false
	if event.is_action_pressed("ui_accept"):
		if _field == null:
			_field = field
			_original_text = field.text
			_letter_slot = 0
			_alphabet = INITIALS_ALPHABET if initials else NAME_ALPHABET
			var cleaned := ""
			if initials:
				for letter: String in Store.initials(field.text):
					if INITIALS_ALPHABET.contains(letter):
						cleaned += letter
			elif not field.has_selection():
				cleaned = field.text
			field.text = cleaned.rpad(3, "A") if initials else ("A" if cleaned.is_empty() else cleaned)
			_select_letter()
			text_editing_changed.emit(true)
		else:
			_finish_text()
			next.grab_focus()
		return true
	if _field == null:
		return false
	if event.is_action_pressed("ui_cancel"):
		field.text = _original_text
		_finish_text()
		return true
	for direction: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if not event.is_action_pressed(direction):
			continue
		if event is InputEventJoypadMotion and not Input.is_action_just_pressed_by_event(direction, event):
			return true
		match direction:
			&"ui_left": _letter_slot = maxi(0, _letter_slot - 1)
			&"ui_right":
				_letter_slot = mini(field.max_length - 1, _letter_slot + 1)
				if _letter_slot == field.text.length():
					field.text += " "
			&"ui_up": _cycle_letter(1)
			&"ui_down": _cycle_letter(-1)
		_select_letter()
		return true
	return false


func _select_letter() -> void:
	_field.caret_column = _letter_slot + 1
	_field.select(_letter_slot, _letter_slot + 1)


func _cycle_letter(step: int) -> void:
	var index := _alphabet.find(_field.text[_letter_slot].to_upper())
	var letter := _alphabet[posmod(index + step, _alphabet.length())]
	_field.text = _field.text.substr(0, _letter_slot) + letter + _field.text.substr(_letter_slot + 1)


func _finish_text() -> void:
	if _field == null:
		return
	_field.deselect()
	_field.text = _field.text.strip_edges()
	_field.caret_column = _field.text.length()
	_field = null
	text_editing_changed.emit(false)
