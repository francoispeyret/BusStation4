extends MarginContainer

const FlameViewport := preload("res://ui/dial_fire.gd")
const FireComposite := preload("res://ui/dial_fire_composite.gdshader")
const BASE_COLOR := Color(1.0, 0.98, 0.93)
const INTENSE_FIRE_TENTHS := 30
const INTENSE_FIRE_EXTRA_MARGIN := 84
const GAIN_DURATION := 0.60
const GAIN_INK := Color("#ffe1a4")
const GAIN_OUTLINE := Color("#14262c")

var _tenths := 10
var _heat := 0.0
var _flames := FlameViewport.new()
var _fire_image := Sprite2D.new()
var _fire_material := ShaderMaterial.new()
var _gain_text := ""
var _gain_started_at := 0.0
var _gain_progress := 0.0
var _reduced_motion := false

@onready var _value: Label = $Value
@onready var _normal_margin_top := get_theme_constant("margin_top")


func _ready() -> void:
	_flames.supersampling = 1
	_flames.flat_base = true
	add_child(_flames)
	_fire_material.shader = FireComposite
	_fire_material.set_shader_parameter("root_fade", Vector2(0.71, 0.94))
	_fire_image.texture = _flames.get_texture()
	_fire_image.material = _fire_material
	_fire_image.show_behind_parent = true
	_fire_image.hide()
	add_child(_fire_image)
	_value.resized.connect(_place_fire)


func set_multiplier(tenths: int, run_time: float, reduced_motion: bool) -> void:
	var redraw := tenths != _tenths or not _gain_text.is_empty() or reduced_motion != _reduced_motion
	_reduced_motion = reduced_motion
	if tenths != _tenths:
		var gain := tenths - _tenths
		_gain_text = "+" + _format_tenths(gain) if gain > 0 else ""
		_gain_started_at = run_time
		var intense := tenths >= INTENSE_FIRE_TENTHS
		if intense != (_tenths >= INTENSE_FIRE_TENTHS):
			var margin := _normal_margin_top + (INTENSE_FIRE_EXTRA_MARGIN if intense else 0)
			add_theme_constant_override("margin_top", margin)
		_tenths = tenths
		@warning_ignore("integer_division")
		var tier := tenths / 10
		_value.text = "×" + _format_tenths(tenths)
		_value.add_theme_color_override("font_color", _tier_color(tier))
		_heat = 1.0 - 1.0 / (1.0 + (tenths - 10) * 0.11)
		_fire_image.visible = tenths > 10
	if not _gain_text.is_empty():
		_gain_progress = clampf((run_time - _gain_started_at) / GAIN_DURATION, 0.0, 1.0)
		if _gain_progress >= 1.0:
			_gain_text = ""
	if redraw:
		_place_fire()
		queue_redraw()
	if _fire_image.is_visible_in_tree():
		_flames.render_at(0.0 if reduced_motion else run_time * 1.6)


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
	draw_string(font, position, _gain_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(GAIN_INK, opacity))


func _place_fire() -> void:
	var burst := _gain_burst()
	_value.pivot_offset = _value.size * 0.5
	_value.scale = Vector2.ONE * (1.0 + 0.20 * burst)
	if not _fire_image.visible:
		return
	var intense := _tenths >= INTENSE_FIRE_TENTHS
	var height := lerpf(24.0, 66.0, _heat) + 14.0 * burst
	var width := _value.size.x + lerpf(9.0, 32.0, _heat) + 16.0 * burst
	if intense:
		height += 55.0 + 26.0 * _heat + 23.0 * burst
		width += 34.0 + 30.0 * _heat
	var bottom := get_theme_constant("margin_top") + _value.size.y + 10.0
	height = minf(height, bottom)
	var center_x := maxf(_value.size.x * 0.5, width * 0.5 - 18.0)
	_fire_image.scale = Vector2(width, height) / Vector2(_flames.size)
	_fire_image.position = Vector2(center_x, bottom - height * 0.5)
	_fire_material.set_shader_parameter("opacity", 1.0 if intense else minf(1.0, sqrt(_heat) + 0.24 * burst))
	_fire_material.set_shader_parameter("halo_strength", 0.12 + 0.09 * _heat + 0.11 * burst)


func _gain_burst() -> float:
	if _reduced_motion or _gain_text.is_empty():
		return 0.0
	return 1.0 - smoothstep(0.0, 0.56, _gain_progress)


static func _format_tenths(tenths: int) -> String:
	@warning_ignore("integer_division")
	return "%d,%d" % [tenths / 10, tenths % 10]


static func _tier_color(tier: int) -> Color:
	if tier == 1:
		return BASE_COLOR
	# Espacer les teintes des paliers successifs sur le cercle chromatique.
	var hue := fposmod(0.106 - (tier - 2) * 0.381966, 1.0)
	return Color.from_hsv(hue, 0.55, 1.0)
