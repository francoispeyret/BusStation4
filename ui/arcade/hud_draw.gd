extends "res://ui/pixel_draw.gd"
## La maquette du HUD est en 1536 × 864, le canevas Readings en 3200 × 1800.

const UNIT := 3200.0 / 1536.0
const FACE := preload("res://ui/arcade/hud_font.tres")
const CREAM := Color("ffedc8")
const SHADOW := Color("100c1eaa")


## Les positions sont relatives au point d’ancrage du groupe dans Readings.
func number(value: String, baseline: Vector2, height: float, limit: float, color := CREAM, shadow := true) -> void:
	var px := roundi(height * UNIT)
	var length := FACE.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if length > limit * UNIT:
		px = floori(px * limit * UNIT / length)
		length = FACE.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var pos := (baseline * UNIT - Vector2(length * 0.5, 0)).round()
	var weight := maxi(2, roundi(px * 0.054))
	if shadow:
		draw_string_outline(FACE, pos + Vector2(0, 4), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px,
			weight + 7, Color(SHADOW, 0.38))
	draw_string_outline(FACE, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, weight, color)
	draw_string(FACE, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
