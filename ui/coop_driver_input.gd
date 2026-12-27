extends RefCounted

const Keyboard := preload("res://ui/keyboard_bindings.gd")
const SPELL_ACTION := &"release_spell"
const RIGHT_SPELL_ACTION := &"release_spell_right"

# Rejouer un appui par pas, même quand plusieurs arrivent dans la même image
# ou le même lot de messages LAN. Six appuis suffisent pour trois doubles sauts.
class SpellPresses:
	const LIMIT := 6
	var pending: Array[bool] = []
	var brake := false

	func record(braking: bool) -> void:
		if pending.size() < LIMIT:
			pending.append(braking)

	func consume() -> bool:
		if pending.is_empty():
			return false
		brake = pending.pop_front()
		return true

	func clear() -> void:
		pending.clear()
		brake = false


var keyboard_player := -1
var gamepad := -1

var _keys: Dictionary[Key, int] = {}
var _previous_slowdown := false
var _stop_requested := false
var _spell_presses := SpellPresses.new()
var _dodge_requested := 0
var _bindings: Dictionary = {}


func _init() -> void:
	for action in Keyboard.LEFT.slice(0, Keyboard.MOVEMENT_COUNT):
		_bindings[action] = InputMap.action_get_events(action).filter(func(e): return not e is InputEventKey)


func observe(event: InputEvent, enabled: bool) -> void:
	if enabled and ((event is InputEventKey and _uses_keyboard())
			or (event is InputEventJoypadButton and gamepad >= 0 and event.device == gamepad)):
		var direction := dodge_direction(event, keyboard_player if event is InputEventKey else -1)
		if direction != 0:
			_dodge_requested = direction
	if enabled and is_spell_event(event):
		if event is InputEventJoypadButton and gamepad >= 0 and event.device == gamepad:
			_spell_presses.record(_strength(4) > 0.0)
		elif event is InputEventKey and _uses_keyboard():
			var action := RIGHT_SPELL_ACTION if keyboard_player == 1 else SPELL_ACTION
			if keyboard_player == -1 or event.is_action_pressed(action):
				_spell_presses.record(_strength(4) > 0.0)
	if not event is InputEventKey or not _uses_keyboard():
		return
	# Deux touches d’une même action peuvent être maintenues indépendamment.
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if not event.pressed:
		_keys.erase(code)
	elif not event.is_echo() and not _keys.has(code):
		var index := movement(event, keyboard_player)
		if index >= 0:
			_keys[code] = index
		if enabled and index == 2:
			_stop_requested = true


func sample(enabled: bool) -> Vector4:
	if not enabled:
		_previous_slowdown = false
		_stop_requested = false
		_spell_presses.clear()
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
	return _spell_presses.consume()


func spell_braking() -> bool:
	return _spell_presses.brake


func reset() -> void:
	_keys.clear()
	_previous_slowdown = false
	_stop_requested = false
	_spell_presses.clear()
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


static func movement(event: InputEventKey, player: int) -> int:
	for index in Keyboard.MOVEMENT_COUNT:
		if player != 1 and event.is_action(Keyboard.LEFT[index]):
			return index
		if player != 0 and event.is_action(Keyboard.RIGHT[index]):
			return index
	return -1


static func is_spell_event(event: InputEvent) -> bool:
	return event.is_action_pressed(SPELL_ACTION) or event.is_action_pressed(RIGHT_SPELL_ACTION)


func _uses_keyboard() -> bool:
	return keyboard_player >= -1


func _strength(index: int) -> float:
	if _uses_keyboard() and _keys.find_key(index) != null:
		return 1.0
	if gamepad < 0:
		return 0.0
	var action: StringName = Keyboard.LEFT[index]
	var strength := 0.0
	for binding: InputEvent in _bindings[action]:
		if binding is InputEventJoypadButton and Input.is_joy_button_pressed(gamepad, binding.button_index):
			return 1.0
		if binding is InputEventJoypadMotion:
			var deadzone := InputMap.action_get_deadzone(action)
			var value := Input.get_joy_axis(gamepad, binding.axis) * signf(binding.axis_value)
			strength = maxf(strength, inverse_lerp(deadzone, 1.0, value))
	return clampf(strength, 0.0, 1.0)
