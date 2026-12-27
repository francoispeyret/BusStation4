extends RefCounted
## Feuilletage commun au dossier des pouvoirs et au tableau des objectifs.
const Choice := preload("res://ui/hangar/choice.gd")


static func configure(leaf: Control, right: bool) -> void:
	leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := ShaderMaterial.new()
	face.shader = preload("res://ui/hangar/leaf.gdshader")
	face.set_shader_parameter("hinge", 0.0 if right else leaf.size.x)
	face.set_shader_parameter("center_y", leaf.size.y * .5)
	leaf.material = face


static func direction(event: InputEvent) -> int:
	var step := 0
	if event is InputEventKey and not event.echo and not event.alt_pressed and not event.ctrl_pressed and not event.meta_pressed:
		if event.keycode in [KEY_LEFT, KEY_PAGEUP]:
			step = -1
		elif event.keycode in [KEY_RIGHT, KEY_PAGEDOWN]:
			step = 1
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	return step


static func flip(old: Array, leaves: Array, reverse: bool) -> Tween:
	# La face sortante masque la nouvelle page jusqu'au passage sur la tranche.
	var front: Control = old[0 if reverse else 1]
	var verso: Control = leaves[1 if reverse else 0]
	front.z_index = 2
	verso.z_index = 2
	verso.hide()
	var tween := front.get_parent().create_tween()
	tween.tween_method(func(t: float):
		front.visible = t < .5
		verso.visible = t >= .5
		var leaf := front if t < .5 else verso
		(leaf.material as ShaderMaterial).set_shader_parameter("angle", PI * minf(t, 1.0 - t))
	, 0.0, 1.0, .68).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_callback(func():
		for leaf in old:
			leaf.queue_free()
		verso.z_index = 0
	)
	return tween


static func draw_arrows(canvas: Control, arrows: Array[BaseButton]) -> void:
	for i in 2:
		var arrow: BaseButton = arrows[i]
		var color := Color("a89c87") if arrow.disabled else Color("46233e")
		var fill := Color("efe4cd") if arrow.disabled else Color("ffcb54")
		canvas.draw_style_box(Choice.frame(fill, Color("007979") if not arrow.disabled and (arrow.is_hovered() or arrow.has_focus()) else fill, 11, 3), arrow.get_rect())
		var tip := arrow.get_rect().get_center() + Vector2(-5 if i == 0 else 5, 0)
		var dx := 10 if i == 0 else -10
		canvas.draw_polyline(PackedVector2Array([tip + Vector2(dx, -10), tip, tip + Vector2(dx, 10)]), color, 4, true)
