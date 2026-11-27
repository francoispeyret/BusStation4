extends Control

const ATLAS := preload("res://assets/hearts.png")
const CELL := 96.0
const SIZE := 37.0
const DURATION := 0.69
var _health := 3
var _ages := [DURATION, DURATION, DURATION]

func update_lives(value: int, dt: float, animate: bool) -> void:
	for i in 3:
		if (i < value) != (i < _health):
			_ages[i] = 0.0
		_ages[i] = minf(DURATION, _ages[i] + dt) if animate else DURATION
	_health = value
	tooltip_text = "Vies du bus, %d sur 3" % value
	queue_redraw()

func _draw() -> void:
	for i in 3:
		var origin := Vector2(i * SIZE, (size.y - SIZE) * 0.5)
		draw_set_transform(origin)
		_layer(0)
		var t: float = _ages[i] / DURATION
		if i < _health:
			var rise := smoothstep(0, 0.68, t)
			var wave := sin(clampf((t - 0.48) / 0.52, 0, 1) * TAU) * 0.10 * (1 - t)
			draw_set_transform(origin + Vector2.ONE * SIZE * 0.5, -wave, Vector2.ONE * (1 + 2 * wave))
			var filled := Rect2(-SIZE * 0.5, SIZE * (0.5 - rise), SIZE, SIZE * rise)
			draw_texture_rect_region(ATLAS, filled, Rect2(CELL, CELL * (1 - rise), CELL, CELL * rise))
			if t < 1:
				_layer(4, -Vector2.ONE * SIZE * 0.5, sin(clampf((t - 0.45) / 0.55, 0, 1) * PI))
		elif t < 1:
			for side: int in [-1, 1]:
				var fall := Vector2(side * 8 * t, -sin(PI*t)*4 + 7*t*t)
				draw_set_transform(origin + Vector2.ONE * SIZE * 0.5 + fall, side * t * 0.64, Vector2.ONE * (1.0 - 0.18*t))
				_layer(2 if side == -1 else 3, -Vector2.ONE * SIZE * 0.5, 1.0 - smoothstep(0.43, 1, t))

func _layer(column: int, pos := Vector2.ZERO, alpha := 1.0) -> void:
	draw_texture_rect_region(ATLAS, Rect2(pos, Vector2.ONE * SIZE), Rect2(column*CELL, 0, CELL, CELL), Color(1,1,1,alpha))
