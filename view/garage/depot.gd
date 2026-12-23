@tool
extends "res://view/garage/geometry.gd"
## Hangar du service de nuit. Les ouvertures de la verrière et de la fosse sont réelles.

const Geometry := preload("res://view/garage/geometry.gd")
const STEEL := Color("303562")
const EDGE := Color("50508a")
const IRON := Color("20213f")
const GOLD := Color("ffac1d")
const LAMP := Color("ffdf8c")
const FLOOR := Color("736484")
# Centre des abat-jours au repos. Les deux suspensions du fond sont plus hautes
# pour s’aligner à l’écran sur la rangée du premier plan.
const SHADES := [
	Vector3(-4.16, 3.76, -1.0), Vector3(0, 3.76, -1.0), Vector3(4.16, 3.76, -1.0),
	Vector3(-2.92, 4.12, -4.7), Vector3(2.92, 4.12, -4.7),
]
const CEILING := 6.58
const SOCKET_HEIGHT := 0.54
const SHADE_CENTER := 0.18
const LEFT := -1.0
const RIGHT := 0.55
const LIP := 0.65
const RIM_WIDTH := 0.144
const RIM_DEPTH := 0.105
var luminous := Geometry.new()
var pavement := Geometry.new()
var pit := Geometry.new()


func build() -> void:
	_foundation()
	_hall()
	_skyline()
	_mezzanine()
	_furniture()


# Le marquage au sol fait partie de la zone de sélection de la fosse.
static func hits_pit(origin: Vector3, direction: Vector3) -> bool:
	var hit = Plane(Vector3.UP, 0.008).intersects_ray(origin, direction)
	return hit != null and hit.z >= LIP - RIM_DEPTH and hit.x >= LEFT - RIM_WIDTH and hit.x <= RIGHT + RIM_WIDTH


func _foundation() -> void:
	# La bande peinte et les marches bordent la fosse ouverte vers la caméra.
	for interval: Vector2 in [Vector2(-15, LEFT), Vector2(RIGHT, 15)]:
		pavement.box(Vector3(interval.x + interval.y, -0.2, 1) * 0.5,
			Vector3(interval.y - interval.x, 0.2, 21), FLOOR)
	pavement.box(Vector3((LEFT + RIGHT) * 0.5, -0.1, (LIP - 10) * 0.5),
		Vector3(RIGHT - LEFT, 0.2, 10 + LIP), FLOOR)
	for i in 2:
		var x := LEFT if i == 0 else RIGHT
		var side := -1 if i == 0 else 1
		pit.box(Vector3(x + side * RIM_WIDTH * 0.5, 0.003, LIP + 5), Vector3(RIM_WIDTH, 0.008, 10), GOLD)
		pit.box(Vector3(x + side * 0.062, -1.06, LIP + 5), Vector3(0.12, 2.12, 10), Color("4a3a57"))
		pit.box(Vector3(x, -0.175, LIP + 5), Vector3(0.05, 0.06, 10), IRON)
		pit.box(Vector3(x - side * 0.05, -0.36, 1.32), Vector3(0.07, 0.235, 0.68), IRON)
		luminous.box(Vector3(x - side * 0.09, -0.36, 1.32), Vector3(0.055, 0.155, 0.59), LAMP)
	var middle := (LEFT + RIGHT) * 0.5
	pit.box(Vector3(middle, 0.003, LIP - RIM_DEPTH * 0.5), Vector3(RIGHT - LEFT + 2.0 * RIM_WIDTH, 0.008, RIM_DEPTH), GOLD)
	pit.box(Vector3(middle, -1.1, LIP - 0.045), Vector3(RIGHT - LEFT, 2.2, 0.10), IRON)
	pit.box(Vector3(middle, -1.95, LIP + 5), Vector3(1.55, 0.1, 10), IRON)
	for i in 8:
		var y := -0.18 * (i + 2.5)
		var z := LIP + 0.15 + i * 0.29
		pit.box(Vector3(middle, y - 0.1, z), Vector3(0.97, 0.2, 0.3), STEEL)
		pit.box(Vector3(middle, y, z + 0.106), Vector3(0.97, 0.012, 0.08), Color("d27d1f"))


func _hall() -> void:
	# Les travellings vers les pneus et la cabine révèlent les murs latéraux.
	for side: int in [-1, 1]:
		box(Vector3(side * 14.85, 3.3, 0), Vector3(0.35, 6.6, 21), Color("3a3655"))
		box(Vector3(side * 14.65, 1.52, 0), Vector3(0.06, 0.43, 21), Color("9a4a2a"))
		box(Vector3(side * 14.65, 0.645, 0), Vector3(0.06, 1.31, 21), Color("272a54"))
		for z in [-8.0, -3.0, 2.0, 7.0]:
			box(Vector3(side * 14.5, 3.3, z), Vector3(0.36, 6.6, 0.34), STEEL)
	box(Vector3(0, 2.1, -9.35), Vector3(31, 4.2, 0.45), Color("3a3655"))
	box(Vector3(0, 1.52, -9.1), Vector3(31, 0.43, 0.04), Color("9a4a2a"))
	box(Vector3(0, 0.645, -9.1), Vector3(31, 1.31, 0.04), Color("272a54"))
	box(Vector3(0, 6.15, -9.35), Vector3(31, 1.1, 0.45), STEEL)
	box(Vector3(0, 6.65, 0), Vector3(32, 0.2, 23), IRON)
	for i in range(-4, 5):
		var x := 3.95 + i * 7.9
		box(Vector3(x, 3.3, -8.75), Vector3(0.34, 6.6, 0.36), STEEL)
		box(Vector3(x - 0.07, 3.3, -8.94), Vector3(0.58, 6.6, 0.1), IRON)
		for j in 8:
			cylinder(Vector3(x, 0.4 + j * 0.48, -8.6), Vector3(x, 0.4 + j * 0.48, -8.52), 0.076, EDGE, 6)
		for side in [-1, 1]:
			beam(Vector3(x, 4.95, -8.68), Vector3(x + side * 1.5, 6.45, -8.68), 0.2, 0.2, STEEL)
		box(Vector3(x, 6.38, 0), Vector3(0.28, 0.38, 20), STEEL)
		box(Vector3(x, 6.65, 0), Vector3(0.48, 0.1, 20), EDGE)
	for z in [-8.0, -3.0, 2.0, 7.0]:
		box(Vector3(0, 6.14, z), Vector3(31, 0.26, 0.32), STEEL)
		box(Vector3(0, 6.02, z), Vector3(31, 0.07, 0.38), EDGE)
	for y in [4.2, 5.62]:
		box(Vector3(0, y, -8.94), Vector3(31, 0.16, 0.26), IRON)
	box(Vector3(0, 4.93, -9.06), Vector3(31, 0.09, 0.13), STEEL)
	for x in [-9.7, -7.52, 9.09]:
		box(Vector3(x, 1.57, -8.72), Vector3(0.21, 3.14, 0.25), IRON)
	for i in range(-19, 20):
		box(Vector3(i * 0.79, 4.90, -9.04), Vector3(0.075, 1.42, 0.115), IRON)


func _skyline() -> void:
	# Plans successifs derrière la baie vitrée, sans lumière de l’atelier.
	var rng := RandomNumberGenerator.new()
	rng.seed = 419
	for i in 60:
		var tint := Color("fd7fb0").lerp(Color("283cd3"), minf(1, i / 47.0))
		luminous.box(Vector3(0, 5.28 + i * 0.063, -24), Vector3(52, 0.066, 0.1), tint)
	for i in 17:
		var origin := Vector3(rng.randf_range(-18, 18), rng.randf_range(5.5, 7.5), -23 + i * 0.1)
		var tint := Color("745ac1").lerp(Color("cb71b9"), rng.randf())
		luminous.quad(origin, origin + Vector3(2.1, 0.16, 0), origin + Vector3(6, 1, 0),
			origin + Vector3(2.8, 0.71, 0), tint)
		luminous.tri(origin + Vector3(0.9, 0.22, 0), origin + Vector3(3.2, 0.6, 0),
			origin + Vector3(1.7, 0.58, 0), tint)
	for row in 2:
		var z := -18.0 + row * 4
		for i in range(-12, 13):
			var x := i * 1.88 + row * 0.6
			var h := rng.randf_range(4.87, 6.31) - 0.74 * row + (0.50 if i in [-6, -1, 1, 4] else 0.0)
			var shade := Color("353772") if row == 0 else Color("242858")
			luminous.box(Vector3(x, 0.5 * h, z), Vector3(1.48, h, 0.86), shade)
			luminous.box(Vector3(x + 0.56, 0.5 * h, z + 0.43), Vector3(0.37, h, 0.06), shade.lightened(0.08))
			luminous.box(Vector3(x - 0.14, h, z), Vector3(0.76, 0.15, 0.66), shade)
			for j in 4:
				for k in 4:
					if rng.randf() > 0.48:
						continue
					var tint := Color("ffb56e") if rng.randf() > 0.3 else Color("8582ce")
					luminous.box(Vector3(x - 0.51 + k * 0.32, h - 0.34 - j * 0.42, z + 0.48),
						Vector3(0.156, 0.213, 0.028), tint)


func _mezzanine() -> void:
	box(Vector3(2.95, 3.1, -8.02), Vector3(23.37, 0.2, 1.8), IRON)
	box(Vector3(3.38, 3.1, -7.09), Vector3(22.5, 0.19, 0.08), EDGE)
	for h in [3.49, 3.82]:
		box(Vector3(3.38, h, -7.08), Vector3(22.5, 0.067, 0.064), GOLD)
	for i in 17:
		box(Vector3(-7.77 + i * 1.38, 3.5, -7.075), Vector3(0.092, 0.65, 0.084), GOLD)
	var top := Vector3(-8.43, 3.2, -7.9)
	var slope := Vector3(0, -0.2, 0.235)
	for i in 16:
		box(top + slope * i, Vector3(1.23, 0.092, 0.24), STEEL)
	for h: float in [0.34, 0.70]:
		var start := top + Vector3(-0.62, h, 0)
		beam(start, start + Vector3(0.91, 0, 0), 0.064, 0.064, GOLD)
	for side in [-1, 1]:
		var start := top + Vector3(side * 0.62, -0.08, 0)
		beam(start, start + slope * 16, 0.12, 0.18, EDGE)
		for h: float in [0.42, 0.78]:
			var rail := start + Vector3.UP * h
			beam(rail, rail + slope * 16, 0.063, 0.063, GOLD)
		for i in range(0, 17, 4):
			box(start + slope * i + Vector3.UP * 0.36, Vector3(0.072, 0.82, 0.07), GOLD)


func _furniture() -> void:
	var enamel := Color("206479")
	for x in [-3.1, 3.56]:
		box(Vector3(x, 0.49, -8.24), Vector3(1.12, 0.84, 0.74), enamel, Basis.IDENTITY, 0.025)
		for j in 4:
			box(Vector3(x, j * 0.17 + 0.28, -7.86), Vector3(0.93, 0.14, 0.04), Color("2c7489"))
			box(Vector3(x, j * 0.17 + 0.32, -7.81), Vector3(0.85, 0.032, 0.064), Color("c6bec9"))
		for dx in [-0.44, 0.44]:
			box(Vector3(x + dx, 0.07, -8.08), Vector3(0.086, 0.14, 0.22), IRON)
	for x in [4.35, 5.92]:
		box(Vector3(x, 1.12, -8.07), Vector3(0.09, 2.24, 0.4), enamel)
	for j in 4:
		box(Vector3(5.14, 2.17 - j * 0.57, -8.06), Vector3(1.58, 0.074, 0.56), enamel)
		if j > 0:
			box(Vector3(4.76, 2.38 - j * 0.57, -8.04), Vector3(0.49, 0.35, 0.41), Color("ab663a"))
			box(Vector3(5.51, 2.35 - j * 0.57, -8.04), Vector3(0.45, 0.28, 0.37), Color("92503a"))


func build_pendant() -> void:
	# Le câble se déforme séparément, l’origine est au centre de l’abat-jour.
	var p := Vector3.DOWN * SHADE_CENTER
	cylinder(p + Vector3.UP * 0.32, p + Vector3.UP * SOCKET_HEIGHT, 0.17, IRON, 10, 0.125)
	cylinder(p, p + Vector3.UP * 0.2, 0.52, GOLD, 12, 0.42)
	cylinder(p + Vector3.UP * 0.2, p + Vector3.UP * 0.38, 0.42, GOLD, 12, 0.19)
	luminous.cylinder(p, p - Vector3.UP * 0.015, 0.505, LAMP)
	luminous.cylinder(p, p - Vector3.UP * 0.083, 0.206, Color("fffbed"), 12, 0.17)
