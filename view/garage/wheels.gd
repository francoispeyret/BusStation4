@tool
extends "res://view/garage/geometry.gd"
## Poste pneus. L'axe local des roues et des jantes est +Z.

const RUBBER := Color("29252f")
const STEEL := Color("b6a6a4")
const DARK := Color("222034")


func build(with_tools := true) -> void:
	for i in 3:
		frame = Transform3D(Basis(Vector3.RIGHT, -PI / 2),
			Vector3(-4.22 + 0.045 * i, 0.275 + 0.55 * i, 0.62 - 0.03 * i))
		_tire(0.71, 0.275)

	frame = Transform3D(Basis(Quaternion(Vector3.BACK, Vector3(0.92, 0.30, 0.25).normalized())),
		Vector3(-3.11, 0.745, 1.28))
	_tire(0.745, 0.24)
	_rim(0.235)
	if not with_tools:
		return
	frame = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-3.84, 0.215, 1.77))
	_rim(0.215)
	frame = Transform3D.IDENTITY

	# Clé à douille et poignée coulissante.
	var socket := Vector3(-3.20, 0.093, 3.12)
	var grip := Vector3(-2.39, 0.052, 2.37)
	cylinder(socket, grip, 0.036, STEEL, 8)
	tube(socket + Vector3.LEFT * 0.07, socket + Vector3.RIGHT * 0.07, 0.10, 0.074, STEEL, 6)
	cylinder(grip + Vector3.FORWARD * 0.14, grip + Vector3.BACK * 0.14, 0.052, STEEL, 8)


# Révolution du profil du caoutchouc, avec épaulement biseauté et flanc creux.
func _tire(radius: float, half_width: float) -> void:
	var profile := [
		Vector2(0.39, -half_width), Vector2(radius * 0.87, -half_width),
		Vector2(radius, -half_width + 0.105), Vector2(radius, half_width - 0.105),
		Vector2(radius * 0.87, half_width), Vector2(0.46, half_width),
		Vector2(0.39, half_width - 0.032),
	]
	const SECTIONS := 16
	for i in SECTIONS:
		var a := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / SECTIONS)
		var b := Vector3.RIGHT.rotated(Vector3.BACK, TAU * (i + 1) / SECTIONS)
		for j in profile.size():
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[(j + 1) % profile.size()]
			quad(a * p.x + Vector3.BACK * p.y, b * p.x + Vector3.BACK * p.y,
				b * q.x + Vector3.BACK * q.y, a * q.x + Vector3.BACK * q.y, RUBBER)


func _rim(half_width: float) -> void:
	var edge := Vector3.BACK * half_width
	tube(-edge, edge, 0.397, 0.365, STEEL, 24)
	for sign_z in [-1.0, 1.0]:
		var lip: Vector3 = edge * sign_z
		tube(lip, lip - lip.normalized() * 0.045, 0.426, 0.366, STEEL, 24)
	var disk := edge - Vector3.BACK * 0.085
	tube(disk - Vector3.BACK * 0.045, disk, 0.37, 0.13, STEEL, 24)
	cylinder(disk - Vector3.BACK * 0.09, disk - Vector3.BACK * 0.06, 0.146, DARK, 20)
	for i in 8:
		var radial := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 8)
		var hole := disk + radial * 0.275
		cylinder(hole, hole + Vector3.BACK * 0.004, 0.048, DARK)
		cylinder(radial * 0.39, radial * 0.403, 0.046, DARK)
