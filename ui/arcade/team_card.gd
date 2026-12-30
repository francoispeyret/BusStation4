extends Panel
## Une ligne par pilote, même quand les deux jouent sur le même clavier.

const Pixel := preload("res://ui/pixel.gd")
const CareerUI := preload("res://ui/career_ui.gd")


func setup(index: int, state, distance: String, coach_name: String) -> void:
	size = Vector2(364, 128)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Pixel.box("panel"))
	var number := Label.new()
	Pixel.label(number, 48, 700, Pixel.GOLD if index == 0 else Pixel.BLUE)
	number.text = "J%d" % (index + 1)
	number.position = Vector2(16, 16)
	number.size = Vector2(95, 96)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(number)
	_line(coach_name, 11, 24, Pixel.GOLD if index == 0 else Pixel.BLUE)
	_line(CareerUI.format_stat(state.score) + " pts", 45, 32, Pixel.PAPER)
	_line(distance, 83, 23, Pixel.PAPER)


func _line(value: String, y: int, px: int, color: Color) -> void:
	var label := Label.new()
	label.text = value
	Pixel.label(label, px, 700, color)
	px = label.get_theme_font_size("font_size")
	while px > 14 and Pixel.font(700).get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 215:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.position = Vector2(133, y)
	label.size = Vector2(216, 36)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(label)
