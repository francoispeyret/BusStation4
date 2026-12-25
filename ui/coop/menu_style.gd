extends RefCounted
## Palette et composants graphiques communs aux écrans coop.

const PLAYER_COLORS := [Color("#ffce73"), Color("#76e1af")]
const INK := Color("#111e24")
const PANEL := Color("#1a3039")
const EDGE := Color("#38535e")
const CELL_COLOR := Color("#243b45")
const MUTED := Color("#b7cacc")


static func make_backdrop() -> TextureRect:
	var rect := TextureRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#203640"), INK])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0.65, 1)
	rect.texture = texture
	return rect


static func style_mode_button(button: Button, color: Color) -> void:
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", color.lightened(0.2))
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", color)
	button.add_theme_stylebox_override("normal", box(Color("#25414c"), EDGE, 8))
	button.add_theme_stylebox_override("hover", box(Color("#304f59"), color, 8))
	var pressed := box(color, Color.TRANSPARENT, 8)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)


static func label(text: String, size_px: int, color := Color("#fff1d9")) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	return label


static func box(fill: Color, outline := Color.TRANSPARENT, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(0 if outline.a == 0 else 1)
	style.set_corner_radius_all(8)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style


static func tint_action(action: Button, color: Color) -> void:
	action.add_theme_font_size_override("font_size", 14)
	action.add_theme_color_override("font_color", INK)
	action.add_theme_color_override("font_hover_color", INK)
	action.add_theme_color_override("font_pressed_color", INK)
	action.add_theme_color_override("font_disabled_color", MUTED)
	action.add_theme_stylebox_override("normal", box(color, Color.TRANSPARENT, 6))
	action.add_theme_stylebox_override("hover", box(color.lightened(0.18), Color.TRANSPARENT, 6))
	action.add_theme_stylebox_override("pressed", box(color.darkened(0.12), Color.TRANSPARENT, 6))
	action.add_theme_stylebox_override("disabled", box(INK, EDGE, 6))
