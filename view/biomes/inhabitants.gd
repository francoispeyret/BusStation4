extends MeshInstance3D
## Pose échantillonnée sur l'horloge de la course, comme biomeActorPose dans BS3.

const Terrain = preload("res://view/biomes/terrain.gd")
const Road = preload("res://arcade/road.gd")

var motion: String
var phase: float
var base: Vector3
var along: float
var yaw: float
var lift: float

func animate(t: float, run) -> void:
	var p := phase
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var pitch := 0.0
	var roll := 0.0
	var turn := 0.0
	match motion:
		"graze":
			pitch = 0.055 * sin(0.8 * t + p)
			turn = 0.11 * sin(0.48 * t + p)
		"stroll":
			var travel := 0.32 * t + p
			z = 2.1 * sin(travel)
			turn = atan2(0.12, cos(travel))
			y = 0.045 * absf(sin(3 * t + p))
		"walk":
			var travel := 0.48 * t + p
			z = 2.15 * sin(travel)
			y = 0.025 * absf(sin(5.6 * t + p))
			turn = PI * 0.5 * (1 - tanh(5 * cos(travel)))
		"soar":
			x = 2.3 * sin(t * 0.43 + p)
			z = 5 * sin(t * 0.28 + p)
			y = 0.62 * sin(t * 0.72 + p)
			roll = 0.21 * sin(t * 0.46 + p)
		"desert_walk":
			z = 1.65 * sin(t * 0.30 + p)
			y = 0.055 * absf(sin(t * 3.7 + p))
			pitch = 0.027 * sin(t * 3.7 + p)
		"glide":
			x = 1.9 * sin(t * 0.43 + p)
			z = 2.35 * sin(t * 0.37 + p)
			y = 0.46 * sin(t * 0.73 + p)
			roll = 0.20 * sin(t * 0.62 + p)
		"crawl":
			x = 0.55 * sin(t * 0.23 + p)
			z = 0.84 * sin(t * 0.31 + p)
			roll = 0.035 * sin(t * 2 + p)
		"sail":
			x = 1.60 * sin(t * 0.17 + p)
			z = 4.2 * sin(t * 0.23 + p)
			y = 0.09 * sin(t * 0.97 + p)
			roll = 0.060 * sin(t * 0.81 + p)
			pitch = 0.025 * sin(t * 1.13 + p)
		"swim":
			x = 1.6 * sin(t * 0.26 + p)
			z = 3.5 * sin(t * 0.23 + p)
			y = -0.06 + 0.66 * sin(t * 0.78 + p)
			pitch = 0.19 * sin(t * 0.78 + p + 0.9)
			roll = 0.08 * cos(t * 0.78 + p)
		"ski":
			var track := t * 0.34 + p
			z = 3.8 * sin(track)
			y = 0.026 * absf(sin(t * 2.1 + p))
			turn = PI * 0.5 * (1 - tanh(6 * cos(track)))
			pitch = 0.038 * sin(t * 2.1 + p)
		"hop":
			var track := t * 0.73 + p
			var h := maxf(0, sin(track * 3))
			z = 1.1 * sin(track)
			y = h * h * 0.27
			turn = PI * 0.5 * (1 - tanh(5 * cos(track)))
			pitch = h * 0.09
	position = base + Vector3(x, y, -z)
	if x != 0.0 or z != 0.0:
		position.y = Terrain.height_at(base.x + x - Road.road_x(along + z), along + z, run) + lift + y
	rotation = Vector3(-pitch, -yaw - turn, roll)
