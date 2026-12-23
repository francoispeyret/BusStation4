extends Node3D
## Les pivots, la pose au repos et la cinématique de repli viennent du GLB.
## Les appuis et les attaques suivent la distance et l’horloge de la simulation.

const Spider := preload("res://arcade/bosses/spider.gd")
const Road := preload("res://arcade/road.gd")
const SCENE := preload("res://assets/spider-boss.glb")
const STEEL_SHADER := preload("res://view/spider_steel.gdshader")
const WIDTH_SCALE := Spider.BOSS_WIDTH / (4.0 * Road.LANE_WIDTH)
const STRIDE_METRES := 8.1
const STEP_TRAVEL := 4.80
const STEP_LIFT := 1.55
const SWING_FRACTION := 0.40
const EYES := [&"Optique_G_laterale", &"Optique_G_centrale", &"Optique_D_centrale", &"Optique_D_laterale"]

var _rig := SCENE.instantiate() as Node3D
var _body := _rig.get_node("Araignee_40/Chassis") as Node3D
var _height := _body.position.y
var _fold := (_rig.get_node("AnimationPlayer") as AnimationPlayer).get_animation(&"Repli du dard")
var _cannon := _rig.find_child("Pointage", true, false) as Node3D
var _barrel := _cannon.get_node("Canon_recul") as Node3D
var _muzzle := _barrel.get_node("Bouche") as Node3D
var _steel := ShaderMaterial.new()
var _legs: Array[Leg] = []
var _tail: Array[Node3D] = []
var _lenses: Array[MeshInstance3D] = []


func _init() -> void:
	add_child(_rig)
	_steel.shader = STEEL_SHADER
	for piece: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		piece.material_override = _steel
	for lens in EYES:
		_lenses.append(_body.get_node(NodePath(lens)))
	for i in _fold.get_track_count():
		_tail.append(_rig.get_node(_fold.track_get_path(i)))
	for side in [-1, 1]:
		for i in 4:
			_legs.append(Leg.new(_body, side, i))


func animate_model(distance: float, gait: float, collapse: float, glow: float, charge: float,
		recoil: float, hit_age: float, reduced_motion: bool, ground_height: Callable,
		stomp_side: float, stomp_target: Vector3, stomp_weight: float, night: float) -> void:
	var phase := fposmod(distance, STRIDE_METRES) * TAU / STRIDE_METRES
	var tuck := smoothstep(0.0, 1.0, collapse)
	var motion := gait * (0.55 if reduced_motion else 1.0) * (1.0 - tuck)
	var hit := (1.0 - smoothstep(0.0, 0.35, hit_age)) * (0.33 if reduced_motion else 1.0)
	# Le plastron descend jusqu'au ras du sol, sans enterrer les volutes.
	_body.position = Vector3(0.10 * cos(phase) * motion,
		lerpf(_height, 3.13, tuck) + cos(phase * 2.0) * motion * 0.24,
		-0.22 * hit - 0.14 * recoil)
	_body.rotation = Vector3(motion * sin(phase) * 0.049 + tuck * 0.035,
		motion * cos(phase) * 0.022, motion * cos(phase) * 0.042 + tuck * 0.023)
	_steel.set_shader_parameter("night", night)
	_steel.set_shader_parameter("heat", maxf(charge, recoil))
	_steel.set_shader_parameter("hit", hit)
	_steel.set_shader_parameter("overload", glow * tuck)
	_steel.set_shader_parameter("flow", 0.0 if reduced_motion else 21.0 * charge + 4.0 * recoil)
	for leg in _legs:
		var weight := stomp_weight if leg.side == stomp_side and leg.index == 1 else 0.0
		_pose_leg(leg, phase, motion, tuck, ground_height, stomp_target, weight)
	# Échantillonnage explicite, y compris si plusieurs pas LAN arrivent ensemble.
	for i in _tail.size():
		var part := _tail[i]
		part.basis = Basis(_fold.rotation_track_interpolate(i, _fold.length * tuck).normalized())
		if part == _cannon:
			continue
		var sway := sin(phase - 0.17 * i) * motion
		part.rotate_object_local(Vector3.FORWARD, 0.019 * sway)
		part.rotate_object_local(Vector3.RIGHT, (0.009 * cos(phase - i) * motion
			+ (0.012 * recoil - 0.009 * charge) * (1.0 - tuck)))
	_barrel.position.y = charge * 0.19 - recoil * 1.10


func aim_cannon(target: Vector3, collapse: float) -> void:
	# La bouche du GLB est sur +Y local. Le berceau retrouve la pose du clip à la chute.
	var span := target - _cannon.global_position
	if span.length_squared() < 0.01 or collapse >= 1.0:
		return
	var direction := span.normalized()
	var right := global_basis.y.cross(direction)
	if right.length_squared() < 0.0001:
		right = global_basis.x.slide(direction)
	right = right.normalized()
	var sight := Basis(right, direction, right.cross(direction))
	# Les sept rotations successives du dard accumulent des erreurs d'arrondi.
	if collapse > 0.0:
		sight = sight.slerp(_cannon.global_basis.orthonormalized(), smoothstep(0.0, 1.0, collapse))
	_cannon.global_basis = sight


func fragments() -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	for leg in _legs:
		pieces.append(leg.shoe)
		if leg.index % 2 == 0:
			pieces.append(leg.piston)
	for link in _tail:
		if link != _cannon:
			pieces.append(link)
	return pieces


func muzzle() -> Vector3:
	return _muzzle.global_position


func eye(index: int) -> Vector3:
	var lens := _lenses[index]
	return lens.to_global(Vector3.UP * lens.get_aabb().end.y)


func _pose_leg(leg: Leg, phase: float, gait: float, collapse: float, ground_height: Callable,
		stomp_target: Vector3, stomp_weight: float) -> void:
	var step_phase := fposmod(phase / TAU + leg.offset, 1.0)
	var swing := smoothstep(0.0, SWING_FRACTION, step_phase)
	var stance := clampf((step_phase - SWING_FRACTION) / (1.0 - SWING_FRACTION), 0.0, 1.0)
	var stride := (0.5 - swing + stance) * STEP_TRAVEL * gait
	var lift := sin(PI * swing) * gait
	var hip := _body.transform * leg.socket
	var pole := leg.knee_home
	pole.x += leg.side * (0.46 * lift + 0.35 * collapse)
	pole.y = lerpf(pole.y + lift * 0.83, 1.59 + leg.index * 0.14, collapse)
	pole.z += stride * 0.59 - 0.36 * collapse
	var toe := leg.sole_home
	toe.x += leg.side * (0.17 * lift + 1.25 * collapse)
	toe.z += stride - (leg.index - 1.5) * collapse * 0.88
	var contact := to_global(toe)
	contact.y = ground_height.call(contact) + STEP_LIFT * lift
	var extension := to_local(stomp_target) - to_local(contact)
	pole += extension * (0.32 * stomp_weight)
	contact = contact.lerp(stomp_target, stomp_weight)
	var ankle := to_local(contact) + leg.foot_offset
	# Les longueurs restent proches des bielles d'origine. Le vérin absorbe le
	# reste de la course, notamment quand la deuxième patte passe en frappe.
	var reach := ankle - hip
	var length := maxf(reach.length(), 0.001)
	var axis := reach / length
	var bend := (pole - hip).slide(axis).normalized()
	var a := clampf(hip.distance_to(pole), leg.arm.length * 0.94, leg.arm.length * 1.08)
	var b := clampf(ankle.distance_to(pole), leg.shin.length * 0.87, leg.shin.length * 1.08)
	var along := (a * a - b * b + length * length) / (2.0 * length)
	var height := sqrt(maxf(0.0, a * a - along * along))
	var joint := (hip + axis * along + bend * height).lerp(pole, collapse)
	leg.arm.place(global_transform, hip, joint)
	leg.shin.place(global_transform, joint, ankle)
	leg.shoe.global_transform = global_transform * Transform3D(leg.shoe_basis, ankle)
	var travel := 0.16 * (lift + stomp_weight) + 0.11 * collapse
	leg.piston.position = leg.piston_home + leg.piston.basis.y * travel


class Link:
	var node: Node3D
	var length: float
	var direction: Vector3
	var frame: Basis
	var mount: Basis

	func _init(piece: Node3D, rest: Transform3D, end: Vector3) -> void:
		node = piece
		length = rest.origin.distance_to(end)
		direction = rest.origin.direction_to(end)
		frame = Basis.looking_at(direction)
		mount = frame.transposed() * rest.basis

	func place(pose: Transform3D, start: Vector3, end: Vector3) -> void:
		var span := end - start
		var turn := Basis(Quaternion(direction, span.normalized())) * frame
		var slide := turn.scaled_local(Vector3(1.0, 1.0, span.length() / length))
		node.global_transform = pose * Transform3D(slide * mount, start)


class Leg:
	var side: int
	var index: int
	var offset: float
	var socket: Vector3
	var knee_home: Vector3
	var sole_home: Vector3
	var foot_offset: Vector3
	var arm: Link
	var shin: Link
	var shoe: Node3D
	var shoe_basis: Basis
	var piston: Node3D
	var piston_home: Vector3

	func _init(body: Node3D, sign_x: int, number: int) -> void:
		side = sign_x
		index = number
		offset = 0.49 * float((index + int(side > 0)) % 2) + 0.033 * index
		var suffix := ("G" if side < 0 else "D") + str(index + 1)
		var upper := body.get_node("Hanche_" + suffix) as Node3D
		var lower := upper.get_node("Genou_" + suffix) as Node3D
		piston = lower.get_node("Verin_" + suffix)
		piston_home = piston.position
		shoe = lower.get_node("Cheville_" + suffix)
		var sole := shoe.get_node("Appui_" + suffix) as Node3D
		socket = upper.position
		var hip := body.transform * upper.transform
		var knee := hip * lower.transform
		var ankle := knee * shoe.transform
		shoe_basis = ankle.basis
		knee_home = knee.origin
		sole_home = ankle * sole.position
		foot_offset = ankle.origin - sole_home
		arm = Link.new(upper, hip, knee.origin)
		shin = Link.new(lower, knee, ankle.origin)
