extends RefCounted
## Composants communs aux catalogues et au salon.

const Pixel := preload("res://ui/pixel.gd")
const PLAYER_COLORS := [Pixel.GOLD, Pixel.MINT]
const MUTED := Pixel.MUTED


static func label(text: String, size_px: int, color := Pixel.PAPER, weight := 600, outline := 6) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Pixel.label(result, size_px, weight, color, outline)
	return result


static func page_button(step: int, turn: Callable) -> Button:
	var button := Button.new()
	button.name = "PrevPage" if step < 0 else "NextPage"
	button.accessibility_name = "Page précédente" if step < 0 else "Page suivante"
	button.custom_minimum_size = Vector2(48, 44)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Pixel.button(button)
	button.icon = preload("res://ui/icons/previous.svg") if step < 0 else preload("res://ui/icons/next.svg")
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.pressed.connect(turn.bind(step))
	return button


static func draw_lock(tile: Button) -> void:
	var center := Vector2(tile.size.x - 30, 26)
	tile.draw_arc(center + Vector2.UP * 4, 6, PI, TAU, 20, Pixel.PAPER, 3.5, true)
	var body := StyleBoxFlat.new()
	body.bg_color = Pixel.GOLD
	body.set_corner_radius_all(4)
	body.set_border_width_all(1)
	body.border_color = Pixel.INK
	tile.draw_style_box(body, Rect2(center - Vector2(11, 5), Vector2(22, 16)))
	tile.draw_circle(center + Vector2.DOWN * 2, 2.5, Pixel.INK, true, -1, true)
	tile.draw_line(center + Vector2.DOWN * 2, center + Vector2.DOWN * 7, Pixel.INK, 2.5, true)
