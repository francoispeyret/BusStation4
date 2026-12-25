extends "res://ui/pixel_draw.gd"

const BUMPER := preload("res://assets/bumper.svg")
const DURATION := 0.69
const DAMAGE_ORDER: Array[Vector2] = [Vector2.RIGHT, Vector2.ONE, Vector2.DOWN, Vector2.ZERO]

var coop := false
var _health := 3.0
var _bumper := 0.0
var _ages: Array[float] = [DURATION, DURATION, DURATION]
var _previous_fill: Array[float] = [1.0, 1.0, 1.0]

func update_lives(value: float, dt: float, animate: bool, bumper := 0.0) -> void:
	value = clampf(snappedf(value, 0.25), 0.0, 3.0)
	bumper = clampf(snappedf(bumper, 0.25), 0.0, 1.0)
	var changed := value != _health or bumper != _bumper or tooltip_text.is_empty()
	if not changed and _ages.min() >= DURATION:
		return
	for i in 3:
		var before := clampf(_health - i, 0.0, 1.0)
		if before != clampf(value - i, 0.0, 1.0):
			_previous_fill[i] = before
			_ages[i] = 0.0
		_ages[i] = minf(DURATION, _ages[i] + dt) if animate else DURATION
	if changed:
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
	_health = value
	_bumper = bumper
	queue_redraw()

func _draw() -> void:
	var step := 60.0 if coop else 81.0
	var center := size * 0.25
	for i in 3:
		var t := _ages[i] / DURATION
		var fill := clampf(_health - i, 0.0, 1.0)
		var pulse := sin(PI * t) * (1.0 - t) * 0.22 * signf(fill - _previous_fill[i])
		heart(center.x + (i - 1) * step, center.y, (2.9 if coop else 3.5) * (1.0 + pulse), fill)
	if _bumper > 0.0:
		# Laisser l'odomètre au milieu des deux joueurs.
		var side := -1.0 if coop and position.x < get_parent_area_size().x * 0.5 else 1.0
		_draw_bumper(center * 2.0 + Vector2(side * 4.0 * step, 0), step * 1.24)


func _draw_bumper(center: Vector2, width_px: float) -> void:
	var pos := center - Vector2.ONE * width_px * 0.5
	var rect := Rect2(pos, Vector2.ONE * width_px)
	draw_texture_rect(BUMPER, rect, false, Color(0.34, 0.36, 0.39))
	var source_half := BUMPER.get_size() * 0.5
	var quarter := rect.size * 0.5
	for i in range(roundi((1.0 - _bumper) * 4.0), 4):
		var quadrant := DAMAGE_ORDER[i]
		draw_texture_rect_region(BUMPER, Rect2(pos + quadrant * quarter, quarter),
			Rect2(quadrant * source_half, source_half), Color.WHITE, false, false)
