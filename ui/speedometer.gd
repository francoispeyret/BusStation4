extends Control

const FLAMES := preload("res://ui/icons/speedometer-flames.svg")
const FLAME_STRIPS := 8
const MAX_KMH := 150
const FIRST_ANGLE := PI * 156.0 / 180.0
const LAST_ANGLE := PI * 384.0 / 180.0
const FACE := Color("#14262ced")
const MARK := Color("#d3dcd8")
const INK := Color("#fff8e8")
const AMBER := Color("#ffce74")
const ROCKET_FACE := Color("#842432")
const ROCKET_RED := Color("#ff796a")

var _speed := 0
var _rocket_active := false
var _rocket_time := 0.0

func set_speed(kmh: float, rocket_active := false, dt := 0.0, reduced_motion := false) -> void:
	var reading := clampi(roundi(kmh), 0, MAX_KMH)
	var elapsed := 0.0
	if rocket_active and _rocket_active and not reduced_motion:
		elapsed = _rocket_time + dt
	if reading == _speed and rocket_active == _rocket_active and elapsed == _rocket_time:
		return
	_speed = reading
	_rocket_active = rocket_active
	_rocket_time = elapsed
	queue_redraw()

func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 156.0
	draw_set_transform(size * 0.5, 0, Vector2.ONE * scale_factor)
	var heat := 0.0
	if _rocket_active:
		_draw_flames()
		var phase := fmod(_rocket_time, 1.0)
		heat = 1.0 - smoothstep(0.35, 0.5, phase) + smoothstep(0.85, 1.0, phase)
	var face := FACE.lerp(ROCKET_FACE, heat)
	var accent := AMBER.lerp(ROCKET_RED, heat)
	draw_circle(Vector2(0, 1.5), 77.0, Color("#101c234d"), true, -1, true)
	draw_circle(Vector2.ZERO, 76.0, face, true, -1, true)
	draw_circle(Vector2.ZERO, 76.0, Color("#e6f1e64d").lerp(ROCKET_RED, heat), false, 1.0, true)

	var speed_angle := _angle(_speed)
	draw_arc(Vector2.ZERO, 53.0, FIRST_ANGLE, LAST_ANGLE, 80, Color("#647577"), 2.0, true)
	if _speed > 0:
		draw_arc(Vector2.ZERO, 53.0, FIRST_ANGLE, speed_angle, 80, accent, 2.0, true)
	var font := get_theme_font("font", "Label")
	for value in range(0, MAX_KMH + 1, 5):
		var direction := Vector2.from_angle(_angle(value))
		var major := value % 25 == 0
		draw_line(direction * (44.0 if major else 49.0), direction * 52.0, MARK, 2.0 if major else 1.0, true)
		if major:
			_draw_centered(font, str(value), direction * 63.0, 11, INK)

	var needle := Vector2.from_angle(speed_angle)
	draw_line(-needle * 6.0, needle * 46.0, accent, 3.0, true)
	draw_circle(Vector2.ZERO, 4.5, accent, true, -1, true)
	draw_circle(Vector2.ZERO, 1.8, face, true, -1, true)
	_draw_centered(get_theme_font("font", "Dial"), str(_speed), Vector2(0, 32), 31, INK)
	_draw_centered(font, "km/h", Vector2(0, 55), 14, MARK)

func _angle(kmh: int) -> float:
	return lerpf(FIRST_ANGLE, LAST_ANGLE, float(kmh) / MAX_KMH)

func _draw_flames() -> void:
	# La base reste attachée au cadran, seules les pointes ondulent.
	var left_top := _flame_tip(0.0)
	for i in FLAME_STRIPS:
		var u := float(i) / FLAME_STRIPS
		var v := float(i + 1) / FLAME_STRIPS
		var right_top := _flame_tip(v)
		var left_bottom := Vector2(lerpf(-94.0, 94.0, u), 44.0)
		var right_bottom := Vector2(lerpf(-94.0, 94.0, v), 44.0)
		draw_primitive(PackedVector2Array([left_top, right_top, right_bottom, left_bottom]), PackedColorArray(),
			PackedVector2Array([Vector2(u, 0), Vector2(v, 0), Vector2(v, 1), Vector2(u, 1)]), FLAMES)
		left_top = right_top

func _flame_tip(u: float) -> Vector2:
	var x := lerpf(-94.0, 94.0, u) + 1.8 * sin(4.2 * _rocket_time + 9.0 * u)
	var y := -113.0 + 3.8 * sin(5.4 * _rocket_time - 13.0 * u)
	return Vector2(x, y)

func _draw_centered(font: Font, label: String, center: Vector2, px: int, color: Color) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := center + Vector2(-width * 0.5, font.get_ascent(px) - font.get_height(px) * 0.5)
	draw_string(font, baseline.round(), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
