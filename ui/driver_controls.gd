extends Control

const MOUSE := -1
const NONE := -2
const BRAKE := "brake"
const SPEED_DOWN := "speed_down"

var _driving := false
var _touchscreen := false
var _held := {}
var _drag_id := NONE
var _drag_start_x := 0.0
var _drag_range := 120.0
var _stop_requested := false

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
	_update_buttons()

func steering() -> float:
	if not _driving:
		return 0.0
	var left := -Input.get_action_strength("drive_left")
	var right := Input.get_action_strength("drive_right")
	for value in _held.values():
		if value is float:
			left = minf(left, value)
			right = maxf(right, value)
	return left + right

func speed_input() -> float:
	return Input.get_axis(SPEED_DOWN, "speed_up") if _driving else 0.0

func consume_stop_request() -> bool:
	var requested := _stop_requested
	_stop_requested = false
	return requested

func braking() -> bool:
	return _driving and (Input.is_action_pressed(BRAKE) or Input.is_action_just_pressed(BRAKE) or _held.values().has(BRAKE))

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
	if event.is_action_pressed(SPEED_DOWN):
		# Une gâchette tenue règle la vitesse sans redemander l'arrêt.
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(SPEED_DOWN, event):
			_stop_requested = true
	elif event is InputEventScreenDrag:
		_move(event.index, event.position.x)
	elif event is InputEventMouseMotion:
		_move(MOUSE, event.position.x)
	elif event is InputEventScreenTouch and (not event.pressed or event.canceled):
		_release(event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_release(MOUSE)

func _begin(id: int, pos: Vector2) -> void:
	if _held.has(id):
		return
	if $Buttons.visible and $Buttons/Left.get_global_rect().has_point(pos):
		_held[id] = -1.0
	elif $Buttons.visible and $Buttons/Right.get_global_rect().has_point(pos):
		_held[id] = 1.0
	elif $Buttons.visible and $Buttons/Brake.get_global_rect().has_point(pos):
		_held[id] = BRAKE
	elif _drag_id == NONE:
		_drag_id = id
		_drag_start_x = pos.x
		_drag_range = clampf(size.x * 0.16, 48.0, 120.0)
		_held[id] = 0.0
	else:
		return
	_update_buttons()
	get_viewport().set_input_as_handled()

func _move(id: int, x: float) -> void:
	if id != _drag_id:
		return
	var dx := x - _drag_start_x
	_held[id] = signf(dx) * clampf((absf(dx) - 3.0) / _drag_range, 0.0, 1.0)
	_update_buttons()
	get_viewport().set_input_as_handled()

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
		if value is float:
			left = left or value < 0
			right = right or value > 0
	$Buttons/Left.set_pressed_no_signal(left)
	$Buttons/Right.set_pressed_no_signal(right)
	$Buttons/Brake.set_pressed_no_signal(_held.values().has(BRAKE))
