extends Node

signal mode_changed
signal initials_editing_changed(editing: bool)

const Store := preload("res://ui/cabinet_store.gd")
const INITIALS_ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const FOCUS_COLOR := Color("#ffe19b")

var _device := -1
var _playstation := false
var _axis_values := {}
var _dialogs: Array[Window] = []
var _option_popups: Array[PopupMenu] = []
var _prompt := Control.new()
var _outline := StyleBoxFlat.new()
var _initials: LineEdit
var _original_initials := ""
var _letter_slot := 0


func _ready() -> void:
	set_process(false)
	_prompt.name = "GamepadPrompt"
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.z_index = 1
	_prompt.draw.connect(_draw_prompt)
	_outline.bg_color = Color.TRANSPARENT
	_outline.border_color = FOCUS_COLOR
	_outline.set_border_width_all(2)
	_outline.set_corner_radius_all(6)
	get_window().window_input.connect(_on_window_input)
	Input.joy_connection_changed.connect(_on_connection_changed)


func _exit_tree() -> void:
	if is_instance_valid(_prompt) and _prompt.get_parent() == null:
		_prompt.free()


func watch_dialog(dialog: Window) -> void:
	dialog.window_input.connect(_on_window_input)
	dialog.visibility_changed.connect(_on_dialog_visibility.bind(dialog))
	for option: OptionButton in dialog.find_children("*", "OptionButton", true, false):
		var popup := option.get_popup()
		_option_popups.append(popup)
		popup.window_input.connect(_observe_input)


func _on_window_input(event: InputEvent) -> void:
	_observe_input(event)
	if not (event is InputEventJoypadButton and event.is_action_pressed("ui_cancel")) or _dialogs.is_empty():
		return
	for popup: PopupMenu in _option_popups:
		if popup.visible:
			return
	# Les fenêtres intégrées reçoivent l'événement via la fenêtre principale.
	# Fermer après sa propagation pour que Retour n'atteigne pas le menu dessous.
	_close_dialog.call_deferred(_dialogs.back())


func _close_dialog(dialog: Window) -> void:
	if not dialog.visible:
		return
	if dialog is AcceptDialog:
		dialog.hide()
		dialog.canceled.emit()
	else:
		dialog.close_requested.emit()


func _on_dialog_visibility(dialog: Window) -> void:
	if dialog.visible:
		_dialogs.append(dialog)
	else:
		_dialogs.erase(dialog)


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
		_finish_initials()
	set_process(device >= 0)
	_prompt.queue_redraw()
	mode_changed.emit()
	_refresh_prompt()


func _process(_dt: float) -> void:
	if is_instance_valid(_initials) and not _initials.has_focus():
		_finish_initials()
	_refresh_prompt()


func _refresh_prompt() -> void:
	var window := get_window() if _dialogs.is_empty() else _dialogs.back() as Window
	var focus := window.gui_get_focus_owner() if _device >= 0 else null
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


func handle_initials(event: InputEvent, field: LineEdit, save_button: Button) -> bool:
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion) or not field.has_focus():
		return false
	if event.is_action_pressed("ui_accept"):
		if _initials == null:
			_initials = field
			_original_initials = field.text
			_letter_slot = 0
			var cleaned := ""
			for letter: String in Store.initials(field.text):
				if INITIALS_ALPHABET.contains(letter):
					cleaned += letter
			field.text = cleaned.rpad(3, "A")
			_select_letter()
			initials_editing_changed.emit(true)
		else:
			_finish_initials()
			save_button.grab_focus()
		return true
	if _initials == null:
		return false
	if event.is_action_pressed("ui_cancel"):
		field.text = _original_initials
		_finish_initials()
		return true
	for direction: StringName in [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]:
		if not event.is_action_pressed(direction):
			continue
		if event is InputEventJoypadMotion and not Input.is_action_just_pressed_by_event(direction, event):
			return true
		match direction:
			&"ui_left": _letter_slot = maxi(0, _letter_slot - 1)
			&"ui_right": _letter_slot = mini(2, _letter_slot + 1)
			&"ui_up": _cycle_letter(1)
			&"ui_down": _cycle_letter(-1)
		_select_letter()
		return true
	return false


func _select_letter() -> void:
	_initials.caret_column = _letter_slot + 1
	_initials.select(_letter_slot, _letter_slot + 1)


func _cycle_letter(step: int) -> void:
	var index := INITIALS_ALPHABET.find(_initials.text[_letter_slot])
	var letter := INITIALS_ALPHABET[posmod(index + step, INITIALS_ALPHABET.length())]
	_initials.text = _initials.text.substr(0, _letter_slot) + letter + _initials.text.substr(_letter_slot + 1)


func _finish_initials() -> void:
	if _initials == null:
		return
	_initials.deselect()
	_initials.caret_column = _initials.text.length()
	_initials = null
	initials_editing_changed.emit(false)
