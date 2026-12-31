extends "res://ui/arcade/hud_draw.gd"
## Cadran partagé en coop. La vitesse est celle du bus, y compris au freinage et en vol.

const Run := preload("res://arcade/run.gd")
const DIAL := Color("a2ffbc")
const EDGE := Color("21152a")

var speed := -1


func refresh(kmh: float) -> void:
	var current := maxi(0, roundi(kmh))
	if speed == current:
		return
	speed = current
	accessibility_name = "%d km/h" % speed
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, 85.0 * UNIT)
	var arc := deg_to_rad(102.0)
	draw_arc(center, 80 * UNIT, -PI * 0.5 - arc, -PI * 0.5 + arc, 80, DIAL, 6 * UNIT, true)
	for i in 11:
		var axis := Vector2.UP.rotated(lerpf(-arc, arc, i / 10.0))
		draw_line(center + axis * 68 * UNIT, center + axis * 79 * UNIT, Color("fffae5"), 3 * UNIT, true)
	# Réserver les trois dernières graduations aux talents, au turbo et à la fusée.
	var fraction := 0.7 * minf(speed / Run.MAX_TARGET_SPEED, 1.0)
	fraction += 0.3 * clampf(inverse_lerp(Run.MAX_TARGET_SPEED, Run.ROCKET_SPEED, speed), 0.0, 1.0)
	var direction := Vector2.UP.rotated(lerpf(-arc, arc, fraction))
	var base := center + direction * lerpf(24, 57, absf(direction.x) ** 4) * UNIT
	var normal := direction.orthogonal() * 6 * UNIT
	var tip := center + direction * 76 * UNIT
	var needle := PackedVector2Array([base + normal, tip, base - normal])
	draw_circle(base, 7.3 * UNIT, EDGE, true, -1.0, true)
	draw_colored_polygon(needle, Color("ffb400"))
	draw_polyline(needle, EDGE, 2.6 * UNIT, true)
	draw_circle(tip, 1.3 * UNIT, EDGE, true, -1.0, true)
	draw_circle(base, 4.7 * UNIT, Color("ffb400"), true, -1.0, true)
	draw_set_transform(center)
	number(str(speed), Vector2(0, 19), 49, 108)
	number("km/h", Vector2(0, 43), 24, 90)
