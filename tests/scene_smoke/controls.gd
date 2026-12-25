extends "../support/check_group.gd"


func _key(code: Key, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(control: Control) -> void:
	var center := control.get_global_rect().get_center()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = center
		_tree.root.push_input(event, true)


func _more_button(arcade: Node, node_name: String) -> Button:
	if not arcade.get_node("%MoreBack").is_visible_in_tree():
		var more: Button = arcade.get_node("%More")
		_check(more.is_visible_in_tree() and not more.disabled, "Plus est accessible avant %s" % node_name)
		more.pressed.emit()
	var button: Button = arcade.get_node("%" + node_name)
	_check(button.is_visible_in_tree() and not button.disabled, "%s est accessible dans Plus" % node_name)
	return button
