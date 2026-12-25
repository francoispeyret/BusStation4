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
	button.draw.connect(_arrow.bind(button, step))
	button.pressed.connect(turn.bind(step))
	return button


static func _arrow(button: Button, direction: int) -> void:
	for i in 5:
		var pos := button.size / 2 + Vector2((4 - i * 2) * direction - 1, -3 - i * 2)
		button.draw_rect(Rect2(pos, Vector2(2, 2 + i * 4)), Pixel.INK)


static func draw_lock(tile: Button) -> void:
	var shape := ["...#####...", "..##www##..", ".##w###w##.", ".#ww#.#ww#.", ".#ww#.#ww#.",
		"###########", "#wyyyyyyyy#", "#wyyy#yyyy#", "#yyy###yyy#", "#yyyy#yyyy#", "#yyyy#yyyy#",
		"#bbbbbbbbb#", "###########"]
	var palette := {"#": Pixel.INK, "w": Pixel.PAPER, "y": Pixel.GOLD, "b": Color("ef9a37")}
	for y in shape.size():
		for x in shape[y].length():
			var key: String = shape[y][x]
			if key != ".":
				tile.draw_rect(Rect2(tile.size.x - 41 + x * 2, 14 + y * 2, 2, 2), palette[key])
