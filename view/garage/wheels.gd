@tool
extends "res://view/garage/geometry.gd"
## Poste pneus. L'axe local des roues et des jantes est +Z.

const Geometry := preload("res://view/garage/geometry.gd")
const RUBBER := Color("29252f")
const STEEL := Color("b6a6a4")
const DARK := Color("222034")
const GREEN := Color("67a58a")
const FRAME := Color("427969")
const HOSE := Color("ffbf16")

var needle := Geometry.new()
var gauge: Transform3D


func build() -> void:
	_compressor()
	for i in 3:
		frame = Transform3D(Basis(Vector3.RIGHT, -PI / 2),
			Vector3(-4.22 + 0.045 * i, 0.275 + 0.55 * i, 0.62 - 0.03 * i))
		_tire(0.71, 0.275)

	frame = Transform3D(Basis(Quaternion(Vector3.BACK, Vector3(0.92, 0.30, 0.25).normalized())),
		Vector3(-3.11, 0.745, 1.28))
	_tire(0.745, 0.24)
	_rim(0.235)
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


func _compressor() -> void:
	frame = Transform3D(Basis(Vector3.UP, 0.72), Vector3(-3.43, 0, -1.7))
	for x in [-0.46, 0.46]:
		for z in [-0.38, 0.38]:
			var hub := Vector3(x, 0.105, z)
			cylinder(hub - Vector3.RIGHT * 0.043, hub + Vector3.RIGHT * 0.043, 0.105, RUBBER)
			box(hub + Vector3.UP * 0.064, Vector3(0.105, 0.17, 0.042), FRAME)
			beam(hub + Vector3.UP * 0.12, Vector3(x, 0.58, z * 0.82), 0.094, 0.10, FRAME)
	box(Vector3(0, 0.23, 0), Vector3(1.13, 0.09, 0.91), FRAME)
	var tank := Vector3.UP * 0.87
	cylinder(tank + Vector3.LEFT * 0.56, tank + Vector3.RIGHT * 0.56, 0.54, GREEN, 14)
	for side in [Vector3.LEFT, Vector3.RIGHT]:
		cylinder(tank + side * 0.56, tank + side * 0.66, 0.54, GREEN, 14, 0.435)

	# Pompe à ailettes sur platine, carter et transmission.
	box(Vector3(0, 1.45, 0), Vector3(1.12, 0.10, 0.49), FRAME)
	var hub := Vector3(-0.31, 1.62, 0)
	cylinder(hub + Vector3.FORWARD * 0.24, hub + Vector3.BACK * 0.21, 0.17, DARK)
	box(hub + Vector3.BACK * 0.19, Vector3(0.33, 0.34, 0.20), GREEN, Basis.IDENTITY, 0.055)
	var plate := Vector3(0.34, 1.73, 0)
	cylinder(plate + Vector3.FORWARD * 0.23, plate + Vector3.BACK * 0.15, 0.22, DARK)
	torus(plate, Vector3.BACK, 0.285, 0.034, RUBBER, 16)
	for side in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, -0.46 * side)
		var piston := tilt.y
		cylinder(hub, hub + piston * 0.44, 0.126, DARK, 8)
		for i in 5:
			box(hub + piston * (0.18 + i * 0.048), Vector3(0.31, 0.025, 0.31), Color("555366"), tilt)
		box(hub + piston * 0.47, Vector3(0.32, 0.14, 0.31), Color("676479"), tilt, 0.018)

	_gauge()
	_hose()
	frame = Transform3D.IDENTITY


func _gauge() -> void:
	var center := Vector3(0.19, 1.91, 0.43)
	var face := Basis(Vector3.UP, -0.46)
	var stem := Vector3(0.19, 1.24, 0.43)
	cylinder(stem, center - Vector3.UP * 0.24, 0.032, STEEL, 8)
	box(Vector3(0.19, 1.25, 0.51), Vector3(0.14, 0.15, 0.23), DARK)
	cylinder(center - face.z * 0.12, center, 0.274, DARK, 24)
	tube(center, center + face.z * 0.05, 0.274, 0.23, Color("454156"), 24)
	cylinder(center, center + face.z * 0.015, 0.233, Color("fff0d4"), 24)
	for i in 9:
		var tick := face * Basis(Vector3.BACK, PI * (0.84 - 0.21 * i))
		box(center + face.z * 0.018 + tick.y * 0.203, Vector3(0.014, 0.053, 0.01), DARK, tick)
	gauge = frame * Transform3D(face, center + face.z * 0.032)
	needle.cylinder(Vector3.ZERO, Vector3(0.17, 0.17, 0), 0.018, Color("ea2b2a"), 6, 0.004)
	cylinder(center, center + face.z * 0.044, 0.035, Color("a42221"), 8)


func _hose() -> void:
	# Deux tours de flexible de plus en plus longs et un embout en laiton.
	var top := Vector3(0.14, 1.25, 0.65)
	cylinder(top, Vector3(0.19, 1.25, 0.51), 0.048, HOSE)
	var prev := top
	for i in range(1, 55):
		var angle := TAU * i / 24
		var point := top + Vector3(-sin(angle) * (0.16 + 0.0026 * i),
			(cos(angle) - 1) * (0.29 + 0.003 * i), 0.0024 * i)
		cylinder(prev, point, 0.029, HOSE, 7)
		prev = point
	cylinder(prev, prev + Vector3.DOWN * 0.16, 0.029, HOSE, 7)
	cylinder(prev + Vector3.DOWN * 0.16, prev + Vector3.DOWN * 0.29, 0.027, STEEL, 8)
