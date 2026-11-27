extends Control

const ATLAS := preload("res://assets/hearts.png")
const CELL := 96.0
const SIZE := 37.0
const DURATION := 0.69
var _health := 3.0
var _ages: Array[float] = [DURATION, DURATION, DURATION]
var _previous_fill: Array[float] = [1.0, 1.0, 1.0]

func update_lives(value: float, dt: float, animate: bool) -> void:
	value = clampf(snappedf(value, 0.25), 0.0, 3.0)
	for i in 3:
		var before := clampf(_health - i, 0.0, 1.0)
		if before != clampf(value - i, 0.0, 1.0):
			_previous_fill[i] = before
			_ages[i] = 0.0
		_ages[i] = minf(DURATION, _ages[i] + dt) if animate else DURATION
	if value != _health or tooltip_text.is_empty():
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
		accessibility_name = tooltip_text
	_health = value
	queue_redraw()

func _draw() -> void:
	var half_size := Vector2.ONE * SIZE * 0.5
	for i in 3:
		var center := Vector2((i + 0.5) * SIZE, size.y * 0.5)
		var fill := clampf(_health - i, 0.0, 1.0)
		var t := _ages[i] / DURATION
		var gained := fill > _previous_fill[i]
		var pulse := sin(PI * t) * (1.0 - t) * 0.12 if gained else 0.0
		draw_set_transform(center, 0, Vector2.ONE * (1.0 + pulse))
		_layer(0, -half_size)
		_layer(1, -half_size, 0.0, fill)
		if t >= 1.0:
			continue
		if gained:
			_layer(4, -half_size, 0.0, 1.0, sin(t * PI))
		else:
			# Seule la tranche perdue se détache. Le solde reste lisible dès le choc.
			for side: int in [-1, 1]:
				var fall := Vector2(side * (2.0 + 6.0 * t), -sin(PI * t) * 4.0 + 7.0 * t * t)
				draw_set_transform(center + fall, side * t * 0.64, Vector2.ONE * (1.0 - 0.18 * t))
				_layer(2 if side < 0 else 3, -half_size, fill, _previous_fill[i], 0.45 * (1.0 - t))

func _layer(column: int, pos: Vector2, start := 0.0, end := 1.0, alpha := 1.0) -> void:
	if end <= start:
		return
	var dest := Rect2(pos.x + start * SIZE, pos.y, (end - start) * SIZE, SIZE)
	var source := Rect2((column + start) * CELL, 0, (end - start) * CELL, CELL)
	draw_texture_rect_region(ATLAS, dest, source, Color(1, 1, 1, alpha))
