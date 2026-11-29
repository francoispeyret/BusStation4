extends MarginContainer

const TrailShader := preload("res://ui/combo_trail.gdshader")
const LONGEST_TRAIL_TENTHS := 50
const MIN_TRAIL_LENGTH := 36.0
const MAX_TRAIL_LENGTH := 172.0
const GAIN_DURATION := 0.60
const GAIN_OUTLINE := Color("#14262c")

var _tenths := 10
var _fire_image := Sprite2D.new()
var _fire_material := ShaderMaterial.new()
var _gain_text := ""
var _gain_started_at := 0.0
var _gain_progress := 0.0
var _reduced_motion := false

@onready var _value: Label = $Value


func _ready() -> void:
	var pixel := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	pixel.fill(Color.WHITE)
	_fire_material.shader = TrailShader
	_set_palette(1)
	_fire_image.texture = ImageTexture.create_from_image(pixel)
	_fire_image.material = _fire_material
	_fire_image.show_behind_parent = true
	_fire_image.hide()
	add_child(_fire_image)
	_value.resized.connect(_place_fire)


func add_trail_preview(viewport: SubViewport) -> void:
	var trail := _fire_image.duplicate() as Sprite2D
	trail.position = Vector2(viewport.size) * 0.5
	trail.scale = Vector2(24, 16)
	viewport.add_child(trail)
	trail.show()


func set_multiplier(tenths: int, run_time: float, reduced_motion: bool) -> void:
	var redraw := tenths != _tenths or not _gain_text.is_empty() or reduced_motion != _reduced_motion
	_reduced_motion = reduced_motion
	if tenths != _tenths:
		var gain := tenths - _tenths
		_gain_text = "+" + _format_tenths(gain) if gain > 0 else ""
		_gain_started_at = run_time
		_tenths = tenths
		@warning_ignore("integer_division")
		var tier := tenths / 10
		_value.text = "×" + _format_tenths(tenths)
		_set_palette(tier)
		_fire_image.visible = tenths > 10
	if not _gain_text.is_empty():
		_gain_progress = clampf((run_time - _gain_started_at) / GAIN_DURATION, 0.0, 1.0)
		if _gain_progress >= 1.0:
			_gain_text = ""
	if redraw:
		_place_fire()
		queue_redraw()
	if _fire_image.is_visible_in_tree():
		_fire_material.set_shader_parameter("trail_time", 0.0 if reduced_motion else run_time)


func _draw() -> void:
	if _gain_text.is_empty():
		return
	var font := get_theme_font("font", "StatValue")
	var travel := 0.0 if _reduced_motion else smoothstep(0.0, 1.0, _gain_progress)
	var opacity := 1.0 if _reduced_motion else 1.0 - smoothstep(0.38, 1.0, _gain_progress)
	var font_size := 23 + roundi(6.0 * _gain_burst())
	var frame := Rect2(_value.position, _value.size)
	var baseline := (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	var position := Vector2(frame.end.x + 16.0, frame.get_center().y + baseline)
	position += Vector2(23.0, -28.0) * travel
	draw_string_outline(font, position, _gain_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6,
		Color(GAIN_OUTLINE, opacity))
	var gain_ink := Color(_value.get_theme_color("font_color"), opacity)
	draw_string(font, position, _gain_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, gain_ink)


func _place_fire() -> void:
	var burst := _gain_burst()
	_value.pivot_offset = _value.size * 0.5
	_value.scale = Vector2.ONE * (1.0 + 0.20 * burst)
	if not _fire_image.visible:
		return
	var progress := clampf(inverse_lerp(10.0, LONGEST_TRAIL_TENTHS, _tenths), 0.0, 1.0)
	var length := lerpf(MIN_TRAIL_LENGTH, MAX_TRAIL_LENGTH, progress)
	var center_y := get_theme_constant("margin_top") + _value.size.y * 0.5
	var height := minf(lerpf(34.0, 86.0, sqrt(progress)) + 10.0 * burst, center_y * 2.0)
	var origin_x := _value.size.x * 0.39
	_fire_image.scale = Vector2(length, height)
	_fire_image.position = Vector2(origin_x + length * 0.5, center_y)
	_fire_material.set_shader_parameter("energy", progress)
	_fire_material.set_shader_parameter("surge", burst)


func _gain_burst() -> float:
	if _reduced_motion or _gain_text.is_empty():
		return 0.0
	return 1.0 - smoothstep(0.0, 0.56, _gain_progress)


func _set_palette(tier: int) -> void:
	# Espacer les teintes des paliers successifs sur le cercle chromatique.
	var hue := 0.029 if tier == 1 else fposmod(0.106 - (tier - 2) * 0.381966, 1.0)
	_value.add_theme_color_override("font_color", Color.from_hsv(hue, 0.27, 1.0))
	_fire_material.set_shader_parameter("flame_edge_color", Color.from_hsv(fposmod(hue - 0.052, 1.0), 0.92, 0.50))
	_fire_material.set_shader_parameter("flame_color", Color.from_hsv(hue, 0.85, 0.81))
	_fire_material.set_shader_parameter("flame_core_color", Color.from_hsv(fposmod(hue + 0.060, 1.0), 0.57, 0.92))


static func _format_tenths(tenths: int) -> String:
	@warning_ignore("integer_division")
	return "%d,%d" % [tenths / 10, tenths % 10]
