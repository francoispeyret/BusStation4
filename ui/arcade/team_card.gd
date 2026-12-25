extends Panel
## Une ligne par pilote, même quand les deux jouent sur le même clavier.

const Pixel := preload("res://ui/pixel.gd")
const Portrait := preload("res://ui/driver_portrait.gd")
const CareerUI := preload("res://ui/career_ui.gd")


func setup(index: int, state, distance: String, local: bool, profile: MenuButton) -> void:
	size = Vector2(364, 128)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Pixel.box("panel"))
	var avatar := Portrait.new()
	avatar.portrait = profile.icon if local and profile.icon is AtlasTexture else Portrait.texture(index)
	avatar.position = Vector2(16, 17)
	avatar.size = Vector2(95, 95)
	add_child(avatar)
	var driver := profile.text if local and profile.text != "" else "Joueur %d" % (index + 1)
	_line("J%d  %s" % [index + 1, driver], 11, 24, Pixel.GOLD if index == 0 else Pixel.BLUE)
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
