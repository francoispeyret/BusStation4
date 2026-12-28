extends RefCounted
## Les deux chemins partent de la fosse. L'entrée parcourt le sien à rebours,
## y compris pour le timon et les tours de roue. Distances en mètres.

const PARK := PI - .55
const STEP := .1
const RAMP := 1.2
const ENTRY_STRAIGHT := 1.5

class Pose:
	var center := Vector3.ZERO
	var yaw := PARK
	var hinge := 0.0
	var steer := PackedFloat32Array()
	var spin := PackedFloat32Array()

var departing: bool
var _arc: float
var _curvature: float
var _rear := 0.0
var _joint := 0.0
var _drawbar := 0.0
var _scale: float
var _wheels: Array
var _poses: Array[Pose] = []


func _init(spec: Dictionary, size: float, exit_right: bool) -> void:
	departing = exit_right
	_scale = size
	_wheels = spec.wheels
	# Le centre du tandem sert de pivot aux bus à deux essieux arrière.
	var count := 0
	_joint = spec.get("jointZ", 0.0) * size
	for wheel: Dictionary in _wheels:
		if spec.has("trailer") and wheel.z < spec.jointZ:
			_drawbar = _joint - wheel.z * size
		elif not wheel.front:
			_rear += wheel.z * size
			count += 1
	_rear /= count
	# Une fois le virage terminé, le car est parallèle à l'allée transversale.
	# Les longueurs des rampes et de l'arc sont des multiples du pas.
	_arc = 9.0 if departing else 8.3
	_curvature = ((1.5 * PI if departing else .5 * PI) - PARK) / _arc
	var start := Pose.new()
	start.spin.resize(_wheels.size())
	start.steer.resize(_wheels.size())
	_poses.append(start)


func at(distance: float) -> Pose:
	var index := floori(distance / STEP)
	while _poses.size() <= index + 1:
		_advance()
	var a := _poses[index]
	var b := _poses[index + 1]
	var t := distance / STEP - index
	var result := Pose.new()
	result.center = a.center.lerp(b.center, t)
	result.yaw = lerpf(a.yaw, b.yaw, t)
	result.hinge = lerpf(a.hinge, b.hinge, t)
	for i in _wheels.size():
		result.spin.append(lerpf(a.spin[i], b.spin[i], t))
		result.steer.append(lerpf(a.steer[i], b.steer[i], t))
	return result


func _bend(s: float) -> float:
	# À l'entrée, passer devant la servante et les affiches puis finir
	# en ligne droite dans l'axe de la fosse. La courbe s'étend de 1,5 à 11 m.
	if not departing:
		s -= ENTRY_STRAIGHT
	# Braquer puis redresser progressivement, sans cassure en sortie de courbe.
	return _curvature * smoothstep(0, RAMP, minf(s, _arc + RAMP - s))


func _advance() -> void:
	var a: Pose = _poses.back()
	var b := Pose.new()
	var s := _poses.size() * STEP
	var bend := _bend(s)
	b.yaw = a.yaw + STEP * _bend(s - STEP * .5)
	var forward := Vector3.FORWARD.rotated(Vector3.UP, a.yaw)
	var next := Vector3.FORWARD.rotated(Vector3.UP, b.yaw)
	var turn := next - forward
	var travel := (forward + next).normalized() * STEP
	b.center = a.center + travel - turn * _rear
	var hitch := Vector3.ZERO
	var tail_turn := Vector3.ZERO
	if _drawbar > 0.0:
		var tail := forward.rotated(Vector3.UP, a.hinge)
		hitch = b.center - a.center + turn * _joint
		b.hinge = next.signed_angle_to(tail * _drawbar + hitch, Vector3.UP)
		tail_turn = next.rotated(Vector3.UP, b.hinge) - tail
	# Chaque pneu parcourt son propre arc. Le braquage d'Ackermann oriente
	# chaque roue avant selon sa tangente, plus serrée du côté intérieur.
	for i in _wheels.size():
		var wheel: Dictionary = _wheels[i]
		var x: float = wheel.x * _scale
		var z: float = wheel.z * _scale
		var delta := travel + turn * (z - _rear) + turn.cross(Vector3.UP) * x
		if _drawbar > 0.0 and z < _joint:
			delta = hitch + tail_turn * (z - _joint) + tail_turn.cross(Vector3.UP) * x
		b.spin.append(a.spin[i] - delta.length() / (wheel.radius * _scale))
		b.steer.append(atan2((z - _rear) * bend, 1.0 + x * bend) if wheel.front else 0.0)
	_poses.append(b)
