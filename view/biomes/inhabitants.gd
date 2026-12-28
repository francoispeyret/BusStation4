extends Node3D
## Les trajectoires et les articulations suivent le même temps que la course.

const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const Pose := preload("res://view/biomes/wildlife_pose.gd")

const EXCURSIONS := {
	"graze": Vector3(0.13, 0.12, 0.23),
	"stroll": Vector3(0.0, 0.07, 2.1),
	"walk": Vector3(0.0, 0.07, 2.15),
	"prowl": Vector3(0.27, 0.08, 1.65),
	"desert_walk": Vector3(0.14, 0.10, 2.65),
	"crawl": Vector3(0.55, 0.06, 0.84),
	"scuttle": Vector3(0.82, 0.10, 0.56),
	"soar": Vector3(2.3, 0.75, 4.5),
	"glide": Vector3(1.9, 0.66, 2.35),
	"dart": Vector3(2.2, 0.65, 2.75),
	"flutter": Vector3(0.55, 0.47, 0.75),
	"sail": Vector3(1.60, 0.18, 4.2),
	"swim": Vector3(1.6, 0.68, 3.5),
	"bob": Vector3(0.14, 0.19, 0.20),
	"ski": Vector3(0.74, 0.07, 3.8),
	"hop": Vector3(0.22, 0.29, 1.50),
}
const TURNING := ["stroll", "walk", "prowl", "desert_walk", "soar", "glide", "dart", "flutter", "ski", "hop", "crawl", "swim"]

var motion: String
var phase: float
var base: Vector3
var along: float
var offset: float
var yaw: float
var elevation: float
var body_scale := 1.0
var on_water: bool

var body: MeshInstance3D
var _second_wing: MeshInstance3D
var puppet: Pose
var _last_time := -INF
var _pedestrian := false

func setup(key: String, prop: Mesh) -> void:
	if prop:
		body = MeshInstance3D.new()
		body.mesh = prop
		add_child(body)
	else:
		var model := Wildlife.instantiate(key)
		add_child(model)
		var rig: Skeleton3D = model.get_node("Rig/Skeleton3D")
		body = Wildlife.body_of(model)
		_pedestrian = key.begins_with("walker")
		puppet = Pose.new(rig, key)
	body.extra_cull_margin = 48.0
	if elevation > 0.25:
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if motion == "flutter":
		_second_wing = body.duplicate()
		add_child(_second_wing)

func _enter_tree() -> void:
	# La peau vient d'être associée au squelette. Réappliquer la pose préchargée.
	_last_time = -INF

func animate(t: float, grid: TerrainGrid) -> void:
	if t == _last_time:
		return
	_last_time = t
	var p := phase
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var pitch := 0.0
	var roll := 0.0
	var heading := yaw
	var stride := 0.0
	var distance := 0.0
	var reach: Vector3 = EXCURSIONS[motion]
	match motion:
		"graze":
			var forage := sin(0.37 * t + p)
			x = reach.x * forage * sin(yaw)
			z = reach.z * forage * cos(yaw)
			heading += 0.15 * sin(0.48 * t + p)
			stride = 0.25 * absf(cos(0.37 * t + p))
			distance = reach.z * forage
		"stroll", "walk", "prowl", "desert_walk", "ski", "hop", "crawl":
			var speed := 0.38
			if _pedestrian:
				speed = (0.50 if motion == "stroll" else 0.57) * body_scale + 0.075 * cos(2.0 * p)
			elif motion == "hop":
				speed = 0.73
			elif motion == "ski":
				speed = 0.74
			var travel := t * speed + p
			var radius := reach.z
			var lateral := 0.0
			if motion == "hop":
				# Un bond dure une demi-période. L'abscisse se fige pendant l'appui.
				var jump := fposmod(t * 7.3 + p, TAU)
				var air := minf(PI, jump)
				travel += (2.0 * air - sin(2.0 * air) - jump) * speed / 7.3
				y = reach.y * 4.0 * air * (PI - air) / (PI * PI)
			elif motion == "crawl":
				lateral = reach.x * sin(yaw)
				reach.z *= cos(yaw)
				radius = Vector2(lateral, reach.z).length()
				heading = atan2(lateral, reach.z)
			var forward := cos(travel)
			z = reach.z * sin(travel)
			x = reach.x * cos(travel)
			heading += PI * 0.5 * (1.0 - tanh(5.5 * forward))
			stride = smoothstep(0.0, 0.53, absf(forward))
			# Distance cumulée, continue aux demi-tours de la trajectoire sinusoïdale.
			var turns := floorf((travel + PI * 0.5) / PI)
			distance = radius * (2.0 * turns + sin(travel) * signf(forward))
			if motion == "hop":
				y *= stride
			elif motion == "ski":
				x = reach.x * sin(travel * 3.0)
				heading += 0.35 * cos(travel * 3.0) * forward
			elif motion == "crawl":
				x = lateral * sin(travel)
				heading += 0.15 * sin(2.0 * travel)
		"scuttle":
			var sweep := t * 0.96 + p
			x = reach.x * sin(sweep)
			z = reach.z * sin(sweep * 0.63)
			heading += 0.29 * sin(sweep)
			stride = smoothstep(0.0, 0.55, absf(cos(sweep)))
			distance = x
		"flutter":
			var turn := t * 1.12 + p
			x = reach.x * cos(turn)
			z = reach.z * sin(turn)
			y = 0.18 * sin(2.8 * t + p) + 0.05 * cos(5.5 * t + p)
			heading = atan2(-reach.x * sin(turn), reach.z * cos(turn))
			var flap := 0.46 + 0.69 * sin(22.0 * t + p)
			body.rotation.z = flap
			_second_wing.basis = Basis(Vector3.BACK, -flap) * Basis.FLIP_X
		"soar", "glide", "dart":
			var speed := 0.89 if motion == "dart" else 0.39
			var track := t * speed + p
			x = reach.x * cos(track)
			z = reach.z * sin(track)
			y = reach.y * sin(t * 0.81 + p)
			heading = atan2(-reach.x * sin(track), reach.z * cos(track))
			roll = 0.21 * sin(track + 0.5)
			pitch = 0.063 * cos(t * 0.81 + p)
		"sail":
			x = 1.60 * sin(t * 0.17 + p)
			z = 4.2 * sin(t * 0.23 + p)
			y = 0.09 * sin(t * 0.97 + p)
			roll = 0.055 * sin(t * 0.81 + p)
			pitch = 0.025 * sin(t * 1.13 + p)
		"swim":
			var track := t * 0.28 + p
			x = reach.x * cos(track)
			z = reach.z * sin(track)
			heading = atan2(-reach.x * sin(track), reach.z * cos(track))
			y = -0.07 + 0.57 * sin(t * 0.78 + p)
			pitch = 0.17 * sin(t * 0.78 + p + 0.9)
			roll = 0.08 * cos(t * 0.78 + p)
		"bob":
			x = 0.14 * sin(t * 0.69 + p)
			z = 0.20 * sin(t * 0.51 + p)
			y = 0.08 * sin(t * 1.62 + p)
			roll = 0.13 * sin(t * 1.18 + p)
			pitch = 0.06 * cos(t * 1.52 + p)
	var absolute_z := along + z
	var world_x := TerrainGrid.center_at(absolute_z) + offset + x
	# Les piétons restent sur un trottoir plat. Éviter trois sondages du relief par image.
	var ground_y := base.y - elevation if _pedestrian else grid.height(world_x, absolute_z, not on_water)
	position = Vector3(world_x, ground_y + elevation + y, base.z - z)
	var attitude := Vector3(-pitch, -heading, roll)
	var posed := Basis.from_euler(attitude)
	if not _pedestrian and not on_water and elevation < 0.25 and puppet:
		var step := 0.27
		var dx := (grid.height(world_x + step, absolute_z) - ground_y) / step
		var dz := (grid.height(world_x, absolute_z + step) - ground_y) / step
		var up := Vector3(-dx, 1.0, dz).normalized()
		var right := up.cross(posed.z).normalized()
		posed = Basis(right, up, right.cross(up))
	basis = posed.scaled(Vector3.ONE * body_scale)
	if puppet:
		puppet.sample(t, phase, motion, stride, distance / body_scale, y, transform, grid)
