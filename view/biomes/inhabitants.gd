extends MeshInstance3D
## Les trajectoires et les articulations suivent le même temps que la course.

const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")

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
	"sail": Vector3(1.60, 0.18, 4.2),
	"swim": Vector3(1.6, 0.68, 3.5),
	"bob": Vector3(0.14, 0.19, 0.20),
	"ski": Vector3(0.0, 0.07, 3.8),
	"hop": Vector3(0.22, 0.29, 1.50),
}
const TURNING := ["stroll", "walk", "prowl", "desert_walk", "soar", "glide", "dart", "ski", "hop"]

var motion: String
var phase: float
var base: Vector3
var along: float
var offset: float
var yaw: float
var elevation: float
var body_scale := 1.0
var on_water: bool
var _model: Wildlife.Model
var _pieces: Array[MeshInstance3D] = []

func rig(model: Wildlife.Model) -> void:
	_model = model
	if _model == null:
		return
	for part in model.parts:
		var node := MeshInstance3D.new()
		node.mesh = part.mesh
		node.position = part.origin
		node.extra_cull_margin = 48.0
		add_child(node)
		_pieces.append(node)

func animate(t: float, grid: TerrainGrid) -> void:
	var p := phase
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var pitch := 0.0
	var roll := 0.0
	var heading := yaw
	var stride := 0.0
	match motion:
		"graze":
			x = 0.13 * sin(0.41 * t + p)
			z = 0.23 * sin(0.37 * t + p)
			heading += 0.15 * sin(0.48 * t + p)
			stride = 0.18
		"stroll", "walk", "prowl", "desert_walk", "ski", "hop":
			var travel := t * (0.73 if motion == "hop" else 0.38) + p
			var forward := cos(travel)
			var reach: Vector3 = EXCURSIONS[motion]
			z = reach.z * sin(travel)
			x = reach.x * cos(travel * 1.35)
			heading += PI * 0.5 * (1.0 - tanh(5.5 * forward))
			stride = 0.36 + 0.64 * absf(forward)
			if motion == "hop":
				var push := maxf(0.0, sin(t * 4.5 + p)) * stride
				y = 0.29 * push * push
				pitch = 0.13 * push
			elif _model == null:
				y = 0.035 * absf(sin(t * 4.6 + p)) * stride
		"crawl":
			x = 0.55 * sin(t * 0.23 + p)
			z = 0.84 * sin(t * 0.31 + p)
			roll = 0.025 * sin(t * 3.0 + p)
			stride = 0.62
		"scuttle":
			var sweep := t * 0.96 + p
			x = 0.82 * sin(sweep)
			z = 0.56 * sin(sweep * 0.63)
			heading += 0.29 * sin(sweep)
			stride = absf(cos(sweep))
		"soar", "glide", "dart":
			var speed := 0.89 if motion == "dart" else 0.39
			var track := t * speed + p
			var reach: Vector3 = EXCURSIONS[motion]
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
			x = 1.6 * sin(t * 0.26 + p)
			z = 3.5 * sin(t * 0.23 + p)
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
	var ground_y := grid.height(world_x, absolute_z, not on_water)
	position = Vector3(world_x, ground_y + elevation + y, base.z - z)
	var attitude := Vector3(-pitch, -heading, roll)
	var posed := Basis.from_euler(attitude)
	if not on_water and elevation < 0.25 and (_model or motion == "ski"):
		var step := 0.27
		var dx := (grid.height(world_x + step, absolute_z) - ground_y) / step
		var dz := (grid.height(world_x, absolute_z + step) - ground_y) / step
		var up := Vector3(-dx, 1.0, dz).normalized()
		var right := up.cross(posed.z).normalized()
		posed = Basis(right, up, right.cross(up))
	basis = posed.scaled(Vector3.ONE * body_scale)
	if _model:
		_articulate(t, stride, y, grid)

func _articulate(t: float, stride: float, rise: float, grid: TerrainGrid) -> void:
	var step := (4.1 if motion == "desert_walk" else 7.6) * t + phase
	var vertical := basis.inverse() * Vector3.UP
	for i in _pieces.size():
		var part := _model.parts[i]
		var node := _pieces[i]
		match part.joint:
			Wildlife.Joint.LEG:
				var swing := part.sign_ * sin(step) * stride
				var knee := maxf(0.0, part.sign_ * cos(step)) * stride
				node.basis = Basis(Vector3.RIGHT, swing * (0.21 if motion == "scuttle" else 0.36))
				var clearance := rise + 0.13 * knee * part.origin.y * basis.y.length() - 0.013
				_plant_leg(node, part.foot, clearance, vertical, grid)
			Wildlife.Joint.HEAD:
				var nod := -0.96 * maxf(0.0, sin(t * 0.74 + phase)) if motion == "graze" else 0.10 * sin(step)
				node.rotation = Vector3(nod, 0.14 * sin(t * 0.68 + phase), 0.0)
			Wildlife.Joint.TAIL:
				node.rotation.y = 0.24 * sin(t * 2.65 + phase)
			Wildlife.Joint.WING:
				if motion == "walk":
					node.rotation = Vector3(0.0, -1.32 * part.sign_, 0.18 * part.sign_)
				else:
					var burst := 0.26 + 0.69 * smoothstep(0.10, 0.67, sin(t * 0.96 + phase))
					var beat := 14.0 if motion == "dart" else (6.2 if motion == "soar" else 9.1)
					node.rotation.z = part.sign_ * (0.12 + 0.64 * burst * sin(t * beat + phase))
			Wildlife.Joint.CLAW:
				node.rotation.x = 0.18 + 0.26 * sin(step * 0.51 + part.sign_)

func _plant_leg(leg: MeshInstance3D, sole: Vector3, clearance: float, vertical: Vector3, grid: TerrainGrid) -> void:
	# Ajuster sous la hanche sans déplacer l'articulation ni faire glisser la patte.
	var pose := transform * leg.transform
	var tip := pose * sole
	var floor_y := grid.height(tip.x, grid.start - tip.z)
	var length_ := -pose.basis.y.y * sole.y
	var correction := clampf(floor_y + clearance - tip.y, -0.60 * length_, 0.70 * length_)
	leg.basis.y += vertical * (correction / sole.y)
