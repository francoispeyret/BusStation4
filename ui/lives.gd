extends Control

const ATLAS := preload("res://assets/hearts.png")
const BUMPER := preload("res://assets/bumper.svg")
const CELL := 96.0
const SIZE := 37.0
const DURATION := 0.69
const HEART_FILL := Color("#ff776b")
# Depuis midi, chaque quart perdu découvre le quadrant suivant dans le sens horaire.
const DAMAGE_ORDER: Array[Vector2] = [
	Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2.ZERO,
]
static var _colored_atlases: Dictionary[Color, Texture2D] = {}

var heart_color: Color = Color.WHITE:
	set(value):
		if heart_color != value:
			heart_color = value
			_heart_atlas = ATLAS if value == Color.WHITE else _colored_atlas(value)
			queue_redraw()
var bumper_on_left := false:
	set(value):
		bumper_on_left = value
		_update_minimum_width(_bumper)
		queue_redraw()

var _heart_atlas: Texture2D = ATLAS
var _health := 3.0
var _bumper := 0.0
var _ages: Array[float] = [DURATION, DURATION, DURATION]
var _previous_fill: Array[float] = [1.0, 1.0, 1.0]

func update_lives(value: float, dt: float, animate: bool, bumper := 0.0) -> void:
	value = clampf(snappedf(value, 0.25), 0.0, 3.0)
	bumper = clampf(snappedf(bumper, 0.25), 0.0, 1.0)
	for i in 3:
		var before := clampf(_health - i, 0.0, 1.0)
		if before != clampf(value - i, 0.0, 1.0):
			_previous_fill[i] = before
			_ages[i] = 0.0
		_ages[i] = minf(DURATION, _ages[i] + dt) if animate else DURATION
	if value != _health or bumper != _bumper or tooltip_text.is_empty():
		var whole := floori(value)
		var quarters := roundi((value - whole) * 4)
		var amount := "%d %s" % [whole, "cœur" if whole <= 1 else "cœurs"]
		if quarters > 0:
			var fractions := ["", "un quart", "un demi", "trois quarts"]
			if whole == 0:
				amount = "un demi-cœur" if quarters == 2 else "%s de cœur" % fractions[quarters]
			else:
				amount += " et demi" if quarters == 2 else " et %s" % fractions[quarters]
		tooltip_text = "Vie du bus, %s sur 3" % amount
		if bumper > 0.0:
			tooltip_text += " · Pare-choc à %d %%" % roundi(bumper * 100.0)
		accessibility_name = tooltip_text
		_update_minimum_width(bumper)
	_health = value
	_bumper = bumper
	queue_redraw()

func _draw() -> void:
	var half_size := Vector2.ONE * SIZE * 0.5
	var first_heart := 1.5 if bumper_on_left else 0.5
	for i in 3:
		var center := Vector2((i + first_heart) * SIZE, size.y * 0.5)
		var fill := clampf(_health - i, 0.0, 1.0)
		var missing := roundi((1.0 - fill) * 4)
		var previous_missing := roundi((1.0 - _previous_fill[i]) * 4)
		var t := _ages[i] / DURATION
		var gained := missing < previous_missing
		var pulse := sin(PI * t) * (1.0 - t) * 0.12 if gained else 0.0
		draw_set_transform(center, 0, Vector2.ONE * (1.0 + pulse))
		_layer(0, -half_size)
		_layer(1, -half_size, missing)
		if t >= 1.0:
			continue
		if gained:
			_layer(4, -half_size, 0, 4, sin(t * PI))
		else:
			# Les éclats proviennent uniquement des quadrants perdus lors de ce choc.
			for side: int in [-1, 1]:
				var fall := Vector2(side * (2.0 + 6.0 * t), -sin(PI * t) * 4.0 + 7.0 * t * t)
				draw_set_transform(center + fall, side * t * 0.64, Vector2.ONE * (1.0 - 0.18 * t))
				_layer(2 if side < 0 else 3, -half_size, previous_missing, missing, 0.45 * (1.0 - t))
	if _bumper > 0.0:
		var slot := 0.5 if bumper_on_left else 3.5
		draw_set_transform(Vector2(slot * SIZE, size.y * 0.5))
		_draw_bumper(-half_size)

func _update_minimum_width(bumper: float) -> void:
	custom_minimum_size.x = SIZE * (4.0 if bumper_on_left or bumper > 0.0 else 3.0)

func _draw_bumper(pos: Vector2) -> void:
	var rect := Rect2(pos, Vector2.ONE * SIZE)
	if _bumper == 1.0:
		draw_texture_rect(BUMPER, rect, false)
		return
	draw_texture_rect(BUMPER, rect, false, Color(0.34, 0.36, 0.39))
	var source_half := BUMPER.get_size() * 0.5
	var quarter := Vector2.ONE * SIZE * 0.5
	for i in range(roundi((1.0 - _bumper) * 4.0), 4):
		var quadrant := DAMAGE_ORDER[i]
		draw_texture_rect_region(BUMPER, Rect2(pos + quadrant * quarter, quarter),
			Rect2(quadrant * source_half, source_half), Color.WHITE, false, false)

func _layer(column: int, pos: Vector2, first := 0, end := 4, alpha := 1.0) -> void:
	var source_pos := Vector2(column * CELL, 0.0)
	var tint := Color(1, 1, 1, alpha)
	if first == 0 and end == 4:
		draw_texture_rect_region(_heart_atlas, Rect2(pos, Vector2.ONE * SIZE), Rect2(source_pos, Vector2.ONE * CELL), tint)
		return
	var quarter_size := Vector2.ONE * (SIZE * 0.5)
	var quarter_cell := Vector2.ONE * (CELL * 0.5)
	for q in range(first, end):
		var quadrant := DAMAGE_ORDER[q]
		draw_texture_rect_region(_heart_atlas, Rect2(pos + quadrant * quarter_size, quarter_size),
			Rect2(source_pos + quadrant * quarter_cell, quarter_cell), tint, false, false)


static func _colored_atlas(color: Color) -> Texture2D:
	if _colored_atlases.has(color):
		return _colored_atlases[color]
	var atlas := ATLAS.get_image().duplicate() as Image
	var hue := color.h
	var saturation_scale := color.s / HEART_FILL.s
	var value := color.v
	# Recolorer les cœurs et leurs éclats, en conservant les contours et les cases vides.
	for y in atlas.get_height():
		for x in range(int(CELL), int(CELL) * 4):
			var pixel := atlas.get_pixel(x, y)
			var hue_delta := wrapf(pixel.h - HEART_FILL.h, -0.5, 0.5)
			if absf(hue_delta) <= 0.11 and pixel.s >= 0.08:
				atlas.set_pixel(x, y, Color.from_hsv(fposmod(hue + 0.35 * hue_delta, 1.0),
					minf(1.0, pixel.s * saturation_scale), pixel.v * value, pixel.a))
	var texture := ImageTexture.create_from_image(atlas)
	_colored_atlases[color] = texture
	return texture
