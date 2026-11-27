extends Control

const Run = preload("res://arcade/run.gd")
const FIRST_ANGLE := PI * 156.0 / 180.0
const LAST_ANGLE := PI * 384.0 / 180.0
const FACE := Color("#14262ced")
const MARK := Color("#d3dcd8")
const INK := Color("#fff8e8")
const AMBER := Color("#ffce74")

var _speed := 0

func set_speed(kmh: float) -> void:
	var reading := maxi(0, roundi(kmh))
	if reading != _speed:
		_speed = reading
		queue_redraw()

func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 156.0
	draw_set_transform(size * 0.5, 0, Vector2.ONE * scale_factor)
	draw_circle(Vector2(0, 1.5), 77.0, Color("#101c234d"), true, -1, true)
	draw_circle(Vector2.ZERO, 76.0, FACE, true, -1, true)
	draw_circle(Vector2.ZERO, 76.0, Color("#e6f1e64d"), false, 1.0, true)

	var speed_angle := _angle(_speed)
	draw_arc(Vector2.ZERO, 53.0, FIRST_ANGLE, LAST_ANGLE, 80, Color("#647577"), 2.0, true)
	if _speed > 0:
		draw_arc(Vector2.ZERO, 53.0, FIRST_ANGLE, speed_angle, 80, AMBER, 2.0, true)
	var font := get_theme_font("font", "Label")
	for value in range(0, int(Run.ROCKET_SPEED) + 1, 10):
		var direction := Vector2.from_angle(_angle(value))
		var major := value % 50 == 0
		draw_line(direction * (44.0 if major else 49.0), direction * 52.0, MARK, 2.0 if major else 1.0, true)
		if major:
			_draw_centered(font, str(value), direction * 63.0, 11, INK)

	var needle := Vector2.from_angle(speed_angle)
	draw_line(-needle * 6.0, needle * 46.0, AMBER, 3.0, true)
	draw_circle(Vector2.ZERO, 4.5, AMBER, true, -1, true)
	draw_circle(Vector2.ZERO, 1.8, FACE, true, -1, true)
	_draw_centered(get_theme_font("font", "Dial"), str(_speed), Vector2(0, 32), 31, INK)
	_draw_centered(font, "km/h", Vector2(0, 55), 14, MARK)

func _angle(kmh: int) -> float:
	return lerpf(FIRST_ANGLE, LAST_ANGLE, clampf(kmh / Run.ROCKET_SPEED, 0.0, 1.0))

func _draw_centered(font: Font, label: String, center: Vector2, px: int, color: Color) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := center + Vector2(-width * 0.5, font.get_ascent(px) - font.get_height(px) * 0.5)
	draw_string(font, baseline.round(), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
