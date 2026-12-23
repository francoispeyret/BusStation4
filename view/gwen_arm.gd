extends RefCounted
## Cinématique du bras dans le repère du tracteur. Le disque suit la cible de
## la simulation, même quand la route se courbe ou que la partie est rechargée.

const Gwen := preload("res://arcade/bosses/gwen.gd")
const MODEL_RADIUS := 1.84
const CONTACT_SCALE := Gwen.SAW_RADIUS / MODEL_RADIUS
const GUARD := Vector3(-1.04, 7.94, 2.37)
const SWEEP := Basis(Vector3.RIGHT, -0.38) * Basis(Vector3.BACK, 1.08)
const RELEASE := Basis(Vector3.UP, PI)
const BLADE_PATH := ^"Tourelle/Fleche/Avant_bras/Coulisse/Poignet/Lame_24_dents"

var _turret: Node3D
var _boom: Node3D
var _elbow: Node3D
var _slide: Node3D
var _sleeve: MeshInstance3D
var _extension: MeshInstance3D
var _wrist: Node3D
var _blade: MeshInstance3D
var _cylinder: MeshInstance3D
var _rod: MeshInstance3D
var _balancer: MeshInstance3D
var _hoses: MeshInstance3D
var _upper: Vector3
var _mount: Vector3
var _axis: Basis
var _blade_mount: Basis
var _rest: Vector3
var _sleeve_length: float
var _reach: float


func _init(front: Node3D) -> void:
	_turret = front.get_node("Tourelle")
	_boom = _turret.get_node("Fleche")
	_elbow = _boom.get_node("Avant_bras")
	_slide = _elbow.get_node("Coulisse")
	_sleeve = _elbow.get_node("Fourreau")
	_extension = _slide.get_node("Rallonge")
	_wrist = _slide.get_node("Poignet")
	_blade = front.get_node(BLADE_PATH)
	_cylinder = _boom.get_node("Verin_Chemise")
	_rod = _elbow.get_node("Verin_Tige")
	_balancer = _boom.get_node("Balancier")
	_hoses = _boom.get_node("Flexibles_pied")
	_upper = _elbow.position
	_mount = _turret.position + _boom.position
	_axis = _slide.basis
	_blade_mount = _blade.basis * Basis(Vector3.UP, PI * 0.5)
	_sleeve_length = _slide.position.length()
	_reach = _sleeve_length - _wrist.position.z
	_rest = _mount + _elbow.position - _axis.z * _reach + _blade.position


static func cutting(boss: Gwen) -> bool:
	return boss.arm in [Gwen.Arm.REACH, Gwen.Arm.CUT] or (
		boss.arm == Gwen.Arm.RETRACT and boss.saw_target.y < Gwen.SAW_HEIGHT)


static func spin(time: float, reduced: bool) -> float:
	return 0.0 if reduced else fposmod(time * 21.0, TAU)


func pose(boss: Gwen, tip: Vector3, time: float, reduced: bool) -> Vector3:
	# La tête haute de la planche se replie derrière le pare-brise en fin d'entrée.
	var ready := smoothstep(0.78, 1.0, boss.entrance_progress)
	var parked := _rest.lerp(GUARD, ready)
	parked.y += 2.8 * sin(PI * ready)
	var guard := _blade_mount.slerp(Basis(Vector3.BACK, 0.92), ready)
	var amount := boss.arm_extension
	var strike := SWEEP
	if cutting(boss):
		# La coupe s'effectue à plat. Le poignet suit le côté de l'arbre.
		var yaw := atan2(tip.z, -tip.x)
		strike = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)
	var end := parked.lerp(tip, amount)
	end.y += 4.9 * sin(PI * amount)
	var disc := guard.slerp(strike, amount)
	var size := lerpf(1.0, CONTACT_SCALE, amount)
	var loose := boss.loose_saw
	var returning := not loose.is_empty() and not loose.has("origin")
	if returning:
		var t := smoothstep(0.0, Gwen.SAW_RELEASE_SECONDS, loose.age)
		end = tip.lerp(Gwen.SAW_RELEASE, t) + Vector3.UP * (7.5 * sin(PI * t))
		disc = SWEEP.slerp(RELEASE, t)
		size = CONTACT_SCALE
	elif boss.arm == Gwen.Arm.STUNNED and not loose.is_empty():
		var t := smoothstep(0.0, Gwen.RETRACT_SECONDS, loose.age - Gwen.SAW_RELEASE_SECONDS)
		end = Gwen.SAW_RELEASE.lerp(parked, t) + Vector3.UP * (4.8 * sin(PI * t))
		disc = RELEASE.slerp(guard, t)
		size = lerpf(CONTACT_SCALE, 1.0, t)
	elif boss.arm == Gwen.Arm.READY:
		var age := time - boss.blocked_at
		if age < 0.26:
			end = end.lerp(Vector3(0, Gwen.CAB_GUARD.y, 2.12), 1.0 - smoothstep(0.0, 0.26, age))
		elif not reduced:
			end.y += 0.055 * sin(time * 3.2)
	if boss.crash_progress > 0.0:
		end = end.lerp(Vector3(6.6, 4.65, 1.1), boss.crash_progress)
		disc = disc.rotated(Vector3.BACK, -0.79 * boss.crash_progress)
	_blade.visible = returning or (boss.arm != Gwen.Arm.STUNNED and not loose.has("origin"))
	_blade.basis = _blade_mount * Basis(Vector3.BACK, spin(time, reduced)) * Basis(Vector3.UP, -PI * 0.5)
	_solve(end, disc * _blade_mount.inverse(), size, amount)
	return end


func _solve(end: Vector3, head: Basis, size: float, amount: float) -> void:
	var wrist := end - head * (_blade.position * size)
	# Le pivot se penche vers la coupe. Le coude reste au-dessus du toit et de la charge.
	var direction := (wrist - _mount).normalized()
	_turret.rotation.y = -0.76 * direction.x * amount
	var lift := Vector3(direction.x * 1.55, _upper.length(), minf(direction.z * 1.55, 0.0))
	var joint := _upper.lerp(lift, amount).normalized() * _upper.length()
	# Quand le bras revient vers les bus, passer au-dessus du quatrième rang de bois.
	joint += Vector3(0, 2.75, 3.1) * smoothstep(7.0, 18.0, wrist.z)
	var along := Basis.looking_at(_upper)
	var stretch := joint.length() / _upper.length()
	_balancer.basis = along * Basis.from_scale(Vector3(1, 1, stretch)) * along.inverse()
	_hoses.basis = _balancer.basis
	_elbow.position = _upper * stretch
	_boom.basis = _turret.basis.inverse() * Basis(Quaternion(_upper.normalized(), joint.normalized()))
	var boom_basis := _turret.basis * _boom.basis
	var delta := wrist - (_mount + boom_basis * _elbow.position)
	var length := delta.length()
	var axis := Basis.looking_at(delta, Vector3.BACK if absf(delta.normalized().y) > 0.99999 else Vector3.UP)
	var forearm := axis * _axis.inverse()
	_elbow.basis = boom_basis.inverse() * forearm
	# La course dépasse la longueur du modèle lors des balayages. Ajuster seulement
	# l'axe longitudinal des deux tubes, sans déformer ni les pivots ni la lame.
	var housing := minf(1.0, length / _reach)
	var travel := _sleeve_length * housing
	var piston := maxf(housing, (length - travel) / (_reach - _sleeve_length + 2.35))
	_sleeve.basis = _axis * Basis.from_scale(Vector3(1, 1, housing)) * _axis.inverse()
	_slide.position = -_axis.z * travel
	_extension.basis = Basis.from_scale(Vector3(1, 1, piston)) * _axis.inverse()
	_extension.position.z = -(length - travel - (_reach - _sleeve_length) * piston)
	_wrist.position.z = -(length - travel)
	_wrist.basis = axis.inverse() * head.scaled(Vector3.ONE * size)
	# Les deux ancrages restent solidaires de leur propre section.
	var ram := _elbow.position + _elbow.basis * _rod.position - _cylinder.position
	var scale_y := Basis.from_scale(Vector3(1, ram.length() / 4.4, 1))
	_cylinder.basis = Basis(Quaternion(Vector3.UP, ram.normalized())) * scale_y
	_rod.basis = _elbow.basis.inverse() * Basis(Quaternion(Vector3.UP, -ram.normalized())) * scale_y
