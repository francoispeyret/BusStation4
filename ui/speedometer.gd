extends Control

const FlameViewport := preload("res://ui/dial_fire.gd")
const FireComposite := preload("res://ui/dial_fire_composite.gdshader")
const MAX_KMH := 150
const FIRST_ANGLE := PI * 156.0 / 180.0
const LAST_ANGLE := PI * 384.0 / 180.0
const FACE := Color("#14262ced")
const MARK := Color("#d3dcd8")
const INK := Color("#fff8e8")
const AMBER := Color("#ffce74")
const TARGET_YELLOW := Color("#ffeb3b")
const ROCKET_FACE := Color("#842432")
const ROCKET_RED := Color("#ff796a")

var _speed := 0
var _max_kmh := MAX_KMH
var _target_speed := -1
var _rocket_active := false
var _rocket_time := 0.0
var _flames := FlameViewport.new()
var _fire_image := Sprite2D.new()

func _ready() -> void:
	add_child(_flames)
	var composite := ShaderMaterial.new()
	composite.shader = FireComposite
	_fire_image.texture = _flames.get_texture()
	_fire_image.material = composite
	_fire_image.show_behind_parent = true
	_fire_image.visible = _rocket_active
	add_child(_fire_image)

func add_fire_preview(viewport: SubViewport) -> void:
	_flames.render_at(0.0)
	var sprite := _fire_image.duplicate() as Sprite2D
	sprite.position = Vector2(viewport.size) * 0.5
	viewport.add_child(sprite)
	sprite.show()

func set_speed(kmh: float, rocket_active := false, dt := 0.0, reduced_motion := false,
		target_kmh := -1.0, max_kmh := MAX_KMH) -> void:
	var range_max := maxi(MAX_KMH, max_kmh)
	var reading := clampi(roundi(kmh), 0, range_max)
	var target := clampi(roundi(target_kmh), -1, range_max)
	var elapsed := 0.0
	if rocket_active and _rocket_active and not reduced_motion:
		elapsed = _rocket_time + dt
	if reading == _speed and target == _target_speed and rocket_active == _rocket_active \
			and elapsed == _rocket_time and range_max == _max_kmh:
		return
	_speed = reading
	_max_kmh = range_max
	_target_speed = target
	_rocket_active = rocket_active
	_fire_image.visible = rocket_active
	_rocket_time = elapsed
	queue_redraw()

func _draw() -> void:
	var scale_factor := minf(size.x, size.y) / 156.0
	draw_set_transform(size * 0.5, 0, Vector2.ONE * scale_factor)
	var heat := 0.0
	if _rocket_active:
		_flames.render_at(_rocket_time)
		_fire_image.position = size * 0.5 + FlameViewport.FRAME.get_center() * scale_factor
		_fire_image.scale = Vector2.ONE * scale_factor * FlameViewport.FRAME.size / Vector2(_flames.size)
		heat = 0.82 + 0.12 * sin(_rocket_time * 4.0)
	var face := FACE.lerp(ROCKET_FACE, heat)
	var accent := AMBER.lerp(ROCKET_RED, heat)
	draw_circle(Vector2(0, 1.5), 77.0, Color("#101c234d"), true, -1, true)
	draw_circle(Vector2.ZERO, 76.0, face, true, -1, true)
	draw_circle(Vector2.ZERO, 76.0, Color("#e6f1e64d").lerp(ROCKET_RED, heat), false, 1.0, true)
	if _rocket_active:
		draw_arc(Vector2.ZERO, 76.0, PI * 0.91, TAU * 1.045, 88, Color("#ffd38b"), 1.5, true)

	var speed_angle := _angle(_speed)
	draw_arc(Vector2.ZERO, 53.0, FIRST_ANGLE, LAST_ANGLE, 80, Color("#647577"), 2.0, true)
	if _speed > 0:
		draw_arc(Vector2.ZERO, 53.0, FIRST_ANGLE, speed_angle, 80, accent, 2.0, true)
	var font := get_theme_font("font", "Label")
	var minor_step := 5 if _max_kmh == MAX_KMH else 10
	var major_step := 5 * minor_step
	for value in range(0, _max_kmh + 1, minor_step):
		var direction := Vector2.from_angle(_angle(value))
		var major := value % major_step == 0
		draw_line(direction * (44.0 if major else 49.0), direction * 52.0, MARK, 2.0 if major else 1.0, true)
		if major:
			_draw_centered(font, str(value), direction * 63.0, 11, INK)

	if _target_speed >= 0:
		var direction := Vector2.from_angle(_angle(_target_speed))
		var tangent := direction.orthogonal()
		draw_colored_polygon(PackedVector2Array([
			direction * 68.0,
			direction * 75.0 + tangent * 5.5,
			direction * 75.0 - tangent * 5.5,
		]), TARGET_YELLOW)

	var needle := Vector2.from_angle(speed_angle)
	draw_line(-needle * 6.0, needle * 46.0, accent, 3.0, true)
	draw_circle(Vector2.ZERO, 4.5, accent, true, -1, true)
	draw_circle(Vector2.ZERO, 1.8, face, true, -1, true)
	_draw_centered(get_theme_font("font", "Dial"), str(_speed), Vector2(0, 32), 31, INK)
	_draw_centered(font, "km/h", Vector2(0, 55), 14, MARK)

func _angle(kmh: int) -> float:
	return lerpf(FIRST_ANGLE, LAST_ANGLE, float(kmh) / _max_kmh)

func _draw_centered(font: Font, label: String, center: Vector2, px: int, color: Color) -> void:
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := center + Vector2(-width * 0.5, font.get_ascent(px) - font.get_height(px) * 0.5)
	draw_string(font, baseline.round(), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
