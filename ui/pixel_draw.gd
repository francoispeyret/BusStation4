extends Control
## Dessin dans les coordonnées logiques du HUD (1280 × 720, deux pixels par unité).

const Pixel := preload("res://ui/pixel.gd")
const INK := Pixel.INK
const PAPER := Pixel.PAPER
const MINT := Pixel.MINT
const GOLD := Pixel.GOLD
const RED := Pixel.RED
const BLUE := Pixel.BLUE
const MUTED := Pixel.MUTED
const PLUM := Pixel.PLUM

var _surface := StyleBoxFlat.new()


func width(text: String, weight: int, points: float) -> float:
	var px := Pixel.font_size(roundi(points * 2.0))
	return Pixel.font(weight).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5


func txt(text: String, x: float, y: float, points := 26.0, weight := 600, color := PAPER,
		align := "l", outline := -1.0, max_width := 0.0) -> void:
	if text.is_empty():
		return
	var face := Pixel.font(weight)
	var px := Pixel.font_size(roundi(points * 2.0))
	var length := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if max_width > 0 and length > max_width * 2:
		px = maxi(1, floori(px * max_width * 2 / length))
		length = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while px > 1 and length > max_width * 2:
			px -= 1
			length = face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var offset := length if align == "r" else (length * 0.5 if align == "c" else 0.0)
	var pos := Vector2(2 * x - offset, 2 * y + 0.34 * px).round()
	var stroke := clampi(roundi(px * 0.14), 4, 12) if outline < 0 else roundi(outline * 1.9)
	if stroke > 0:
		draw_string_outline(face, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, stroke, INK)
	draw_string(face, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func panel(x: float, y: float, w: float, h: float, radius: float, color: Color, border := 0.0) -> void:
	if w <= 0 or h <= 0:
		return
	_surface.bg_color = color
	_surface.border_color = INK
	_surface.set_border_width_all(roundi(2 * border))
	_surface.set_corner_radius_all(roundi(2 * radius))
	draw_style_box(_surface, Rect2(x * 2, y * 2, w * 2, h * 2))


func bubble(x: float, y: float, w: float, h: float, tail: float) -> void:
	panel(x, y, w, h, 14, PAPER, 2)
	var origin := Vector2(2 * x + w, 2 * (y if tail < 0 else y + h))
	var tip := origin + Vector2(0, 2 * tail)
	var end := Vector2(absf(tail) * 2, 0)
	draw_colored_polygon(PackedVector2Array([origin - end, tip, origin + end]), INK)
	origin.y -= 5 * signf(tail)
	draw_colored_polygon(PackedVector2Array([origin - end, tip - Vector2(0, signf(tail) * 6), origin + end]), PAPER)


func card(x: float, y: float, w: float, h: float, alpha := 0.86) -> void:
	panel(x, y, w, h, 12, Color(PLUM, alpha))


func line(x: float, y: float, w: float) -> void:
	draw_line(Vector2(x, y) * 2, Vector2(x + w, y) * 2, Color(PAPER, 0.22), 2)


func bar(x: float, y: float, w: float, h: float, value: float, color := MINT, steps := 10) -> void:
	# La jauge forme un seul aplat. Les repères conservent les paliers de jeu.
	panel(x, y, w, h, h * 0.5, Color("58405b"), 1.5)
	var fill := (w - 3) * clampf(value, 0, 1)
	panel(x + 1.5, y + 1.5, fill, h - 3, (h - 3) * 0.5, color)
	for i in range(1, steps):
		var tick := 2 * (x + 1.5 + (w - 3) * i / steps)
		draw_line(Vector2(tick, 2 * y + 3), Vector2(tick, 2 * (y + h) - 3), Color(INK, 0.6), 2)
