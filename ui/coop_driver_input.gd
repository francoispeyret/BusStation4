extends RefCounted

const ACTIONS := [&"drive_left", &"drive_right", &"speed_down", &"speed_up", &"brake"]
const SPELL_ACTION := &"release_spell"
const RIGHT_SPELL_ACTION := &"release_spell_right"
const SHARED_KEYBOARD := [
	[[KEY_A], [KEY_D], [KEY_S], [KEY_Z, KEY_W], [KEY_B]],
	[[KEY_LEFT], [KEY_RIGHT], [KEY_DOWN], [KEY_UP], [KEY_ENTER, KEY_KP_ENTER]],
]

var keyboard_player := -1
var gamepad := -1

var _keys: Array[Key] = []
var _previous_slowdown := false
var _stop_requested := false
var _spell_requested := false
var _dodge_requested := 0
var _bindings: Dictionary = {}


func _init() -> void:
	for action in ACTIONS:
		_bindings[action] = InputMap.action_get_events(action)


func observe(event: InputEvent, enabled: bool) -> void:
	if enabled and ((event is InputEventKey and _uses_keyboard())
			or (event is InputEventJoypadButton and gamepad >= 0 and event.device == gamepad)):
		var direction := dodge_direction(event, keyboard_player if event is InputEventKey else -1)
		if direction != 0:
			_dodge_requested = direction
	if enabled and is_spell_event(event):
		if event is InputEventJoypadButton and gamepad >= 0 and event.device == gamepad:
			_spell_requested = true
		elif event is InputEventKey and _uses_keyboard():
			var action := RIGHT_SPELL_ACTION if keyboard_player == 1 else SPELL_ACTION
			if keyboard_player == -1 or event.is_action_pressed(action):
				_spell_requested = true
	if not event is InputEventKey or not _uses_keyboard():
		return
	# Les mêmes positions physiques servent au braquage sur ZQSD et WASD.
	var code: Key = event.physical_keycode if event.physical_keycode in [KEY_A, KEY_Q] else event.keycode
	if not event.pressed:
		_keys.erase(code)
	elif not event.is_echo() and not _keys.has(code):
		_keys.append(code)
		if enabled and code in _keyboard_keys(2):
			_stop_requested = true


func sample(enabled: bool) -> Vector4:
	if not enabled:
		_previous_slowdown = false
		_stop_requested = false
		_spell_requested = false
		_dodge_requested = 0
		return Vector4.ZERO
	var slowdown := _strength(2)
	var stop := _stop_requested or (slowdown > 0.0 and not _previous_slowdown)
	_previous_slowdown = slowdown > 0.0
	_stop_requested = false
	return Vector4(_strength(1) - _strength(0), float(_strength(4) > 0.0),
		_strength(3) - slowdown, float(stop))


func consume_dodge_request() -> int:
	var direction := _dodge_requested
	_dodge_requested = 0
	return direction


func consume_spell_request() -> bool:
	var requested := _spell_requested
	_spell_requested = false
	return requested


func reset() -> void:
	_keys.clear()
	_previous_slowdown = false
	_stop_requested = false
	_spell_requested = false
	_dodge_requested = 0


static func dodge_direction(event: InputEvent, keyboard := -1) -> int:
	if keyboard != 1:
		if event.is_action_pressed("dodge_left"):
			return -1
		if event.is_action_pressed("dodge_right"):
			return 1
	if keyboard != 0:
		if event.is_action_pressed("dodge_left_p2"):
			return -1
		if event.is_action_pressed("dodge_right_p2"):
			return 1
	return 0


static func dodge_key(physical: Key) -> String:
	if DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(physical)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(physical))


static func is_spell_event(event: InputEvent) -> bool:
	return event.is_action_pressed(SPELL_ACTION) or event.is_action_pressed(RIGHT_SPELL_ACTION)


func _uses_keyboard() -> bool:
	return keyboard_player >= -1


func _keyboard_keys(index: int) -> Array:
	if keyboard_player >= 0:
		return SHARED_KEYBOARD[keyboard_player][index]
	var keys := []
	for binding: InputEvent in _bindings[ACTIONS[index]]:
		if binding is InputEventKey:
			keys.append(binding.physical_keycode if binding.physical_keycode else binding.keycode)
	return keys


func _strength(index: int) -> float:
	if _uses_keyboard():
		for code: Key in _keyboard_keys(index):
			if code in _keys:
				return 1.0
	if gamepad < 0:
		return 0.0
	var action: StringName = ACTIONS[index]
	var strength := 0.0
	for binding: InputEvent in _bindings[action]:
		if binding is InputEventJoypadButton and Input.is_joy_button_pressed(gamepad, binding.button_index):
			return 1.0
		if binding is InputEventJoypadMotion:
			var deadzone := InputMap.action_get_deadzone(action)
			var value := Input.get_joy_axis(gamepad, binding.axis) * signf(binding.axis_value)
			strength = maxf(strength, inverse_lerp(deadzone, 1.0, value))
	return clampf(strength, 0.0, 1.0)
