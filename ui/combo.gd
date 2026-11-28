extends MarginContainer

const FlameViewport := preload("res://ui/dial_fire.gd")
const FireComposite := preload("res://ui/dial_fire_composite.gdshader")
const BASE_COLOR := Color(1.0, 0.98, 0.93)
const FIRE_CROP := 0.4
const INTENSE_FIRE_TENTHS := 30
const INTENSE_FIRE_EXTRA_MARGIN := 24

var _tenths := 10
var _heat := 0.0
var _flames := FlameViewport.new()
var _fire_image := Sprite2D.new()
var _fire_material := ShaderMaterial.new()

@onready var _badge: PanelContainer = $Badge
@onready var _value: Label = $Badge/Line/Value
@onready var _normal_margin_top := get_theme_constant("margin_top")


func _ready() -> void:
	_flames.supersampling = 1
	add_child(_flames)
	_fire_material.shader = FireComposite
	_fire_image.texture = _flames.get_texture()
	_fire_image.material = _fire_material
	# Le haut de la couronne suffit à faire dépasser les flammes du panneau.
	_fire_image.region_enabled = true
	_fire_image.region_rect = Rect2(0.0, 0.0, _flames.size.x, _flames.size.y * FIRE_CROP)
	_fire_image.show_behind_parent = true
	_fire_image.hide()
	add_child(_fire_image)
	_badge.item_rect_changed.connect(_place_fire)


func set_multiplier(tenths: int, animation_time: float) -> void:
	if tenths != _tenths:
		var intense := tenths >= INTENSE_FIRE_TENTHS
		if intense != (_tenths >= INTENSE_FIRE_TENTHS):
			var margin := _normal_margin_top + (INTENSE_FIRE_EXTRA_MARGIN if intense else 0)
			add_theme_constant_override("margin_top", margin)
		_tenths = tenths
		@warning_ignore("integer_division")
		var tier := tenths / 10
		_value.text = "×%d,%d" % [tier, tenths % 10]
		_value.add_theme_color_override("font_color", _tier_color(tier))
		_heat = 1.0 - 1.0 / (1.0 + (tenths - 10) * 0.11)
		_fire_material.set_shader_parameter("opacity", 1.0 if intense else sqrt(_heat))
		_fire_image.visible = tenths > 10
		_place_fire()
	if _fire_image.is_visible_in_tree():
		_flames.render_at(animation_time)


func _place_fire() -> void:
	var frame := _badge.get_rect()
	var height := lerpf(30.0, 94.0, _heat)
	var width := frame.size.x + 28.0 * _heat
	if _tenths >= INTENSE_FIRE_TENTHS:
		height += 74.0
		width += 18.0
	var top := get_theme_constant("margin_top") - height * 0.26
	_fire_image.scale = Vector2(width, height) / Vector2(_flames.size)
	_fire_image.position = Vector2(frame.get_center().x, top + height * FIRE_CROP * 0.5)


static func _tier_color(tier: int) -> Color:
	if tier == 1:
		return BASE_COLOR
	# Espacer les teintes des paliers successifs sur le cercle chromatique.
	var hue := fposmod(0.106 - (tier - 2) * 0.381966, 1.0)
	return Color.from_hsv(hue, 0.55, 1.0)
