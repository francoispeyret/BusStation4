extends Control

const CoopInput := preload("res://ui/coop_driver_input.gd")
const MOUSE := -1
const NONE := -2
const BRAKE := "brake"
const SPEED_DOWN := "speed_down"

var _driving := false
var _touchscreen := false
var _held := {}
var _drag_id := NONE
var _drag_origin := Vector2.ZERO
var _drag_range := 120.0
var _stop_requested := false
var _spell_requested := false
var _dodge_requested := 0

func _ready() -> void:
	_touchscreen = DisplayServer.is_touchscreen_available()
	$Buttons.visible = _driving and _touchscreen

func set_driving(active: bool) -> void:
	if _driving != active:
		release_all()
	_driving = active
	$Buttons.visible = active and _touchscreen

func release_all() -> void:
	_drag_id = NONE
	_held.clear()
	_stop_requested = false
	_spell_requested = false
	_dodge_requested = 0
	_update_buttons()

func steering() -> float:
	return _axis(0, "drive_left", "drive_right")

func depth_input() -> float:
	return _axis(1, SPEED_DOWN, "speed_up")

func _axis(index: int, negative_action: StringName, positive_action: StringName) -> float:
	if not _driving:
		return 0.0
	var negative := -_strength(negative_action)
	var positive := _strength(positive_action)
	for value in _held.values():
		if value is Vector2:
			negative = minf(negative, value[index])
			positive = maxf(positive, value[index])
	return negative + positive

func _strength(action: StringName) -> float:
	return maxf(Input.get_action_strength(action), Input.get_action_strength(action + "_p2"))

func consume_stop_request() -> bool:
	var requested := _stop_requested
	_stop_requested = false
	return requested

func consume_dodge_request() -> int:
	var direction := _dodge_requested
	_dodge_requested = 0
	return direction

func request_spell() -> void:
	_spell_requested = _driving

func consume_spell_request() -> bool:
	var requested := _spell_requested
	_spell_requested = false
	return requested

func braking() -> bool:
	return _driving and (_strength(BRAKE) > 0.0 or Input.is_action_just_pressed(BRAKE)
		or Input.is_action_just_pressed("brake_p2") or _held.values().has(BRAKE))

func _unhandled_input(event: InputEvent) -> void:
	if not _driving or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		_touchscreen = true
		$Buttons.show()
		_begin(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_begin(MOUSE, event.position)

# Une fois le pointeur capturé, recevoir aussi les mouvements et relâchements
# au-dessus du HUD. Un second doigt peut tenir le frein indépendamment.
func _input(event: InputEvent) -> void:
	if not _driving or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	var direction := CoopInput.dodge_direction(event)
	if direction != 0:
		_dodge_requested = direction
	elif event.is_action_pressed(SPEED_DOWN) or event.is_action_pressed("speed_down_p2"):
		# Un axe maintenu ne redemande pas l'arrêt.
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(SPEED_DOWN, event):
			_stop_requested = true
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
	elif event is InputEventMouseMotion:
		_move(MOUSE, event.position)
	elif event is InputEventScreenTouch and (not event.pressed or event.canceled):
		_release(event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release(MOUSE)

func _begin(id: int, pos: Vector2) -> void:
	if _held.has(id):
		return
	if $Buttons.visible and $Buttons/Left.get_global_rect().has_point(pos):
		_held[id] = Vector2.LEFT
	elif $Buttons.visible and $Buttons/Right.get_global_rect().has_point(pos):
		_held[id] = Vector2.RIGHT
	elif $Buttons.visible and $Buttons/Brake.get_global_rect().has_point(pos):
		_held[id] = BRAKE
	elif _drag_id == NONE:
		_drag_id = id
		_drag_origin = pos
		_drag_range = clampf(size.x * 0.16, 48.0, 120.0)
		_held[id] = Vector2.ZERO
	else:
		return
	_update_buttons()
	get_viewport().set_input_as_handled()

func _move(id: int, pos: Vector2) -> void:
	if id != _drag_id:
		return
	var offset := pos - _drag_origin
	_held[id] = Vector2(_drag_axis(offset.x), _drag_axis(-offset.y))
	_update_buttons()
	get_viewport().set_input_as_handled()

func _drag_axis(offset: float) -> float:
	return signf(offset) * clampf((absf(offset) - 3.0) / _drag_range, 0.0, 1.0)

func _release(id: int) -> void:
	if not _held.erase(id):
		return
	if _drag_id == id:
		_drag_id = NONE
	_update_buttons()
	get_viewport().set_input_as_handled()

func _update_buttons() -> void:
	var left := false
	var right := false
	for value in _held.values():
		if value is Vector2:
			left = left or value.x < 0
			right = right or value.x > 0
	$Buttons/Left.set_pressed_no_signal(left)
	$Buttons/Right.set_pressed_no_signal(right)
	$Buttons/Brake.set_pressed_no_signal(_held.values().has(BRAKE))
