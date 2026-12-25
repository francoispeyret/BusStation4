extends RefCounted
## Traduit les commandes du catalogue en demandes propres à chaque pilote.

signal move_requested(player: int, direction: Vector2i)
signal activate_requested(player: int)
signal guidance_requested(player: int)

const CoopInput := preload("res://ui/coop_driver_input.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]
const PAD_DIRECTIONS := {JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
	JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN}

const AXIS_RELEASE := 0.35
const AXIS_PRESS := 0.63

var mode := ""
var _gamepads := []
var _axis_directions: Dictionary[Vector2i, int] = {}


func set_gamepads(devices: Array) -> bool:
	if _gamepads == devices:
		return false
	_gamepads = devices.duplicate()
	_axis_directions.clear()
	return true


func can_start() -> bool:
	return mode != "local_gamepads" or (_gamepads.size() == 2 and not _gamepads.has(-1))


func handle(event: InputEvent, local_players: Array, mouse_player: int) -> bool:
	if event is InputEventKey:
		return _handle_key(event, mouse_player)
	if mode == "local_keyboard" or local_players.is_empty():
		return false
	if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return false
	var player: int = local_players.front()
	if mode == "local_gamepads":
		player = _gamepads.find(event.device)
		if player not in local_players:
			return false
	elif not _gamepads.is_empty() and event.device not in _gamepads:
		return false
	if event is InputEventJoypadButton:
		return _handle_button(event, player)
	if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		_move_stick(event, player)
		return true
	return false


func _handle_key(event: InputEventKey, mouse_player: int) -> bool:
	if mode == "local_gamepads" or not event.pressed:
		return false
	if CoopInput.dodge_direction(event) != 0:
		var pilot := 0 if CoopInput.dodge_direction(event, 0) != 0 else 1
		guidance_requested.emit(pilot if mode == "local_keyboard" else mouse_player)
		return true
	var index := CoopInput.movement(event, 0)
	var left := index >= 0 or event.is_action("release_spell")
	if not left:
		index = CoopInput.movement(event, 1)
	var player := (0 if left else 1) if mode == "local_keyboard" else mouse_player
	if index >= 0 and index < DIRECTIONS.size():
		move_requested.emit(player, DIRECTIONS[index])
		return true
	if index == 4 or CoopInput.is_spell_event(event):
		if not event.echo:
			activate_requested.emit(player)
		return true
	return false


func _handle_button(event: InputEventJoypadButton, player: int) -> bool:
	if not event.pressed:
		return false
	if CoopInput.dodge_direction(event) != 0:
		guidance_requested.emit(player)
	elif event.button_index in PAD_DIRECTIONS:
		move_requested.emit(player, PAD_DIRECTIONS[event.button_index])
	elif event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
		activate_requested.emit(player)
	else:
		return false
	return true


func _move_stick(event: InputEventJoypadMotion, player: int) -> void:
	# Une impulsion par direction jusqu’au retour du stick vers le centre.
	var axis := Vector2i(event.device, event.axis)
	var previous: int = _axis_directions.get(axis, 0)
	if absf(event.axis_value) < AXIS_RELEASE:
		_axis_directions.erase(axis)
	elif absf(event.axis_value) > AXIS_PRESS and signf(event.axis_value) != previous:
		var value := signi(roundi(event.axis_value))
		_axis_directions[axis] = value
		var direction := Vector2i(value, 0) if event.axis == JOY_AXIS_LEFT_X else Vector2i(0, value)
		move_requested.emit(player, direction)


func hint(player: int) -> String:
	match mode:
		"local_keyboard":
			if player == 0:
				return "%s %s %s %s · %s\nGuidage · %s ou %s" % [
					Keyboard.names("speed_up")[0], Keyboard.names("drive_left")[0],
					Keyboard.names("speed_down")[0], Keyboard.names("drive_right")[0], Keyboard.names("brake")[0],
					Keyboard.names("dodge_left")[0], Keyboard.names("dodge_right")[0]]
			return "%s ou %s · %s\nGuidage · %s ou %s" % [
				_right_keys(0, 4), _right_keys(0, 4, 1), Keyboard.names("brake_p2")[0],
				_right_keys(5, 7), _right_keys(5, 7, 1)]
		"local_gamepads":
			return "Croix ou joystick · A / ✕\nGuidage · L1 / R1 ou LB / RB"
		_:
			return "%s · %s  /  Manette · A / ✕\nGuidage · %s / %s ou L1 / R1" % [
				_right_keys(0, 4),
				Keyboard.names("brake_p2")[0], Keyboard.names("dodge_left")[0], Keyboard.names("dodge_right")[0]]


func _right_keys(start: int, end: int, slot := 0) -> String:
	var keys := PackedStringArray()
	var keypad := true
	for index in range(start, end):
		var key := Keyboard.names(Keyboard.RIGHT[index])[slot]
		keys.append(key)
		keypad = keypad and key.begins_with("Pavé ")
	var separator := " / " if start == Keyboard.MOVEMENT_COUNT else " "
	var label := separator.join(keys)
	return "Pavé " + label.replace("Pavé ", "") if keypad else label
