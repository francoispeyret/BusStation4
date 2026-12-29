extends RefCounted
## Les os des GLB sont orientés comme le corps au repos, museau vers -Z.

const Grid := preload("res://view/biomes/terrain_grid.gd")
const Legs := preload("res://view/biomes/wildlife_legs.gd")
# Demi-amplitude d'une foulée en mètres, avant la mise à l'échelle de l'individu.
const STEP := {
	"ewe": 0.075, "stag": 0.11, "dromedary": 0.40, "village_cat": 0.094,
	"fennec": 0.12, "snow_hare": 0.12, "rock_lizard": 0.078, "seaTurtle0": 0.16,
	"pigeon": 0.075, "shore_crab": 0.10,
}
const WING_RATE := {"swallow": 18.5, "condor": 4.3, "gull": 7.6, "cormorant": 10.1}

var rig: Skeleton3D
var feet: Legs
var _kind: String
var _origin: Vector3
var _step_size: float

func _init(skeleton: Skeleton3D, kind: String) -> void:
	rig = skeleton
	_kind = kind
	_origin = rig.get_bone_rest(0).origin
	# Les enfants ont une foulée plus courte à vitesse égale, proportionnelle à la hauteur du bassin.
	_step_size = 0.33 * _origin.y if kind.begins_with("walker") else STEP.get(kind, 0.25)
	feet = Legs.new(rig, kind)

func sample(t: float, phase: float, motion: String, stride: float, distance: float, rise: float,
		pose: Transform3D, grid: Grid) -> void:
	var clock := t + 0.73 * phase
	var cycle := distance * PI / (2.0 * _step_size) + phase
	if motion == "ski":
		cycle = clock * 2.8
	elif motion == "hop":
		cycle = t * 7.3 + phase
	if _kind in WING_RATE:
		_flight(clock)
	elif motion == "swim":
		_whale(clock)
	elif motion == "scuttle":
		_crab(clock, cycle)
	elif _kind == "pigeon":
		_pigeon(clock, cycle, stride)
	elif motion == "ski":
		_ski(cycle)
	else:
		_quadruped(clock, cycle, stride, rise)
	if not feet.legs.is_empty():
		feet.plant(pose, grid, motion, cycle, stride, _step_size, rise)

func _rotate(bone: StringName, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	rig.set_bone_pose_rotation(rig.find_bone(bone), Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func _body(shift: Vector3, pitch: float, yaw: float, roll: float) -> void:
	rig.set_bone_pose_position(0, _origin + shift)
	rig.set_bone_pose_rotation(0, Quaternion.from_euler(Vector3(pitch, yaw, roll)))

func _quadruped(t: float, cycle: float, stride: float, rise: float) -> void:
	var swing := sin(cycle) * stride
	var bounce := cos(2.0 * cycle) * stride
	var glance := sin(t * 1.49)
	var neck := 0.043 * sin(t * 2.2)
	var nod := -0.07 + 0.05 * bounce
	var tilt := 0.0
	var twist := 0.045 * swing
	var drop := _step_size * 0.13 * (bounce - 1.0)
	var roll := 0.035 * swing
	var tail := 0.30 * sin(t * 2.95)
	var flick := 0.33 * sin(t * 2.95 - 0.82)
	var ear := 0.0
	match _kind:
		"ewe", "stag":
			var graze := smoothstep(-0.4, 0.85, sin(t * (0.92 if _kind == "ewe" else 0.65)))
			neck *= 1.0 - graze
			neck -= (0.84 if _kind == "ewe" else 2.19) * graze
			nod += graze * (0.052 * sin(t * 7.4) + (0.35 if _kind == "ewe" else 1.28))
			tilt = -graze * 0.10
			drop = -graze * (0.035 if _kind == "ewe" else 0.085)
			glance *= 1.0 - 0.78 * graze
		"dromedary":
			neck += 0.093 * swing
			nod -= 0.14 * swing
			roll = 0.079 * swing
			tail *= 0.38
		"village_cat", "fennec":
			neck -= 0.17 * stride
			nod += 0.12 * stride
			tail *= 1.45
			glance *= 1.6
			ear = 0.13 * glance
		"snow_hare":
			tilt = 0.22 * cos(cycle) * smoothstep(0.0, 0.08, rise)
			roll = 0.0
			twist = 0.0
			ear = -1.32 * rise
			nod -= tilt
			drop = -0.03 * (1.0 - smoothstep(0.0, 0.13, rise))
		"rock_lizard":
			twist = 0.16 * swing
			neck += 0.17 * smoothstep(0.2, 0.9, sin(t * 2.6))
			tail = -0.48 * sin(cycle - 0.64)
			flick = -0.49 * sin(cycle - 1.57)
		"seaTurtle0":
			neck += 0.15 * sin(t * 1.6)
			roll = 0.06 * swing
			twist = 0.08 * swing
	_body(Vector3.UP * drop, tilt, twist, roll)
	_rotate(&"Neck", neck, 0.12 * glance - twist)
	_rotate(&"Head", nod, 0.14 * glance, -roll + 0.063 * sin(t * 1.2))
	_rotate(&"Tail", 0.09 * cos(t * 3.2), tail)
	_rotate(&"Tip", 0.14 * sin(t * 3.2), flick)
	if _kind not in ["rock_lizard", "seaTurtle0"]:
		for side: int in [-1, 1]:
			var twitch := pow(maxf(0.0, sin(t * 3.13 + side)), 12.0)
			_rotate("EarL" if side < 0 else "EarR", ear + 0.18 * twitch, 0.0, side * (0.08 - 0.22 * twitch))

func _flight(t: float) -> void:
	var beat: float = t * WING_RATE[_kind]
	var flap := smoothstep(-0.17, 0.52, sin(t * 1.75))
	match _kind:
		"condor": flap *= 0.56
		"swallow": flap = 0.30 + flap * 0.70
		"cormorant": flap = 0.57 + flap * 0.43
	_body(Vector3.UP * _origin.y * 0.16 * flap * sin(beat - 2.0), -0.046 * flap * cos(beat), 0.0, 0.0)
	_rotate(&"Neck", 0.046 * sin(t * 2.6), 0.10 * cos(t * 1.9))
	_rotate(&"Head", -0.15 + 0.06 * cos(beat) * flap, 0.22 * sin(t * 1.7), 0.11 * sin(t * 1.4))
	_rotate(&"Tail", 0.14 * sin(t * 2.5), 0.18 * cos(t * 1.75))
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		_rotate("Wing" + suffix, 0.07 * flap * cos(beat), 0.0, side * (0.11 + 0.62 * flap * sin(beat)))
		_rotate("Wrist" + suffix, 0.0, -side * 0.18 * flap * cos(beat), side * 0.47 * flap * sin(beat - 1.25))

func _pigeon(t: float, cycle: float, stride: float) -> void:
	var peck := pow(maxf(0.0, cos(t * 2.38)), 6.0) * (1.0 - stride)
	var nod := 0.19 * cos(cycle * 2.0) * stride
	_body(Vector3.UP * (-0.016 - 0.010 * cos(2.0 * cycle)), -0.35 * peck, 0.0, 0.08 * sin(cycle))
	_rotate(&"Neck", nod - 1.50 * peck, 0.0)
	_rotate(&"Head", -nod + 0.40 * peck, 0.43 * sin(t * 2.4))
	_rotate(&"Tail", -0.19 * peck + nod)
	var fold := 0.13 * sin(t * 3.5)
	_rotate(&"WingL", fold, 0.0, -fold)
	_rotate(&"WingR", fold, 0.0, fold)

func _crab(t: float, cycle: float) -> void:
	_body(Vector3.UP * (0.013 * cos(2.0 * cycle)), 0.0, 0.0, 0.065 * sin(cycle))
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		var click := sin(t * 5.2 + side * 1.17)
		_rotate("Claw" + suffix, 0.04 + 0.22 * click, side * 0.13 * cos(t * 4.1))
		_rotate("Pincer" + suffix, 0.0, 0.0, side * 0.28 * sin(t * 7.7 + side))
		_rotate("Eye" + suffix, 0.11 * click, 0.0, 0.17 * sin(t * 3.2))

func _whale(t: float) -> void:
	var wave := t * 1.98
	_rotate(&"Tail", 0.28 * sin(wave))
	_rotate(&"Tip", 0.39 * sin(wave - 1.03))
	_rotate(&"Jaw", -0.06 * smoothstep(0.1, 0.94, cos(wave)))
	_rotate(&"FlipperL", -0.15 * sin(wave), 0.0, -0.23 * sin(wave + 0.54))
	_rotate(&"FlipperR", -0.15 * sin(wave), 0.0, 0.23 * sin(wave - 0.54))

func walk(t: float, phase: float, stride: float, distance: float, ground: float) -> void:
	var cycle := distance * TAU / (4.0 * _step_size) + phase
	var swing := cos(cycle) * stride
	var support := sin(cycle - 0.18) * stride
	# Bassin bas au transfert de poids, puis haut au passage de la jambe libre.
	var drop := _step_size * (0.086 + 0.042 * cos(2.0 * cycle - 1.15) * stride)
	_body(Vector3(_step_size * 0.105 * support, -drop, 0.0), 0.0, 0.105 * swing, 0.041 * support)
	_rotate(&"Spine", -0.048, -0.20 * swing, -0.065 * support)
	_rotate(&"Head", 0.039 + 0.016 * sin(2.0 * cycle) * stride, 0.14 * sin(t * 1.6 + phase) + 0.09 * swing, 0.02 * support)
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		_rotate("Arm" + suffix, -0.12 - side * 0.32 * swing, 0.0, side * 0.045)
		_rotate("Elbow" + suffix, 0.20 + stride * (0.12 - side * 0.17 * cos(cycle - 0.38)))
	feet.walk(cycle, stride, _step_size, ground)

func _ski(cycle: float) -> void:
	var lean := sin(cycle)
	_body(Vector3(0.099 * lean, -0.15 - 0.043 * cos(2 * cycle), 0.14), -0.14, 0.06 * lean, -0.14 * lean)
	_rotate(&"Spine", -0.32 - 0.06 * cos(2 * cycle), -0.15 * lean)
	_rotate(&"Head", 0.39, -0.16 * lean, 0.13 * lean)
	for side: int in [-1, 1]:
		var suffix := "L" if side < 0 else "R"
		var push := side * cos(cycle)
		_rotate("Arm" + suffix, 0.36 + 0.45 * push, 0.0, side * 0.18)
		_rotate("Elbow" + suffix, 0.95 - 0.14 * push)
		_rotate("Pole" + suffix, -1.22 + 0.17 * push, 0.0, -side * 0.20)
