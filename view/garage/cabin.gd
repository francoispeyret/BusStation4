@tool
extends "res://view/garage/geometry.gd"
## Poste cabine. Une banquette arrière et deux assises individuelles sur piétements.

const Geometry := preload("res://view/garage/geometry.gd")
const RED := Color("ad1d2b")
const SEAT := Color("d4232c")
const STEEL := Color("b4b1bf")
const FOOT := Color("302a38")
const WHEEL := Color("252030")
const ORANGE := Color("ff5914")
const YELLOW := Color("fffc06")

var flaps := [Geometry.new(), Geometry.new()]
var seams: Array[Transform3D] = []


func build() -> void:
	frame = Transform3D(Basis(Vector3.UP, -0.55), Vector3(5.08, 0, -1.68))
	_bench()
	for i in 2:
		var pair := Transform3D(Basis(Vector3.UP, -0.77), Vector3(2.84, 0, 0.47))
		frame = pair.translated_local(Vector3((i - 0.5) * 0.72, 0, 0))
		_passenger_seat(i == 1)
	_steering_wheel(Vector3(2.36, 0.35, 2.03), -0.16)
	_steering_wheel(Vector3(2.88, 0.35, 2.3), -0.46)
	_cone(Vector3(3.545, 0, 2.71), 0.24)
	_cone(Vector3(4.46, 0, 1.06), -0.31)
	frame = Transform3D.IDENTITY


func _bench() -> void:
	for x: float in [-0.62, 0.0, 0.62]:
		box(Vector3(x, 0.70, 0.05), Vector3(0.61, 0.21, 0.69), SEAT, Basis.IDENTITY, 0.027)
		box(Vector3(x, 1.18, -0.299), Vector3(0.61, 0.99, 0.224), RED,
			Basis(Vector3.RIGHT, -0.138), 0.051)
	for x: float in [-0.33, 0.33]:
		cylinder(Vector3(x, 0.65, -0.48), Vector3(x, 1.84, -0.48), 0.03, STEEL, 8)
	box(Vector3(0, 0.548, 0), Vector3(1.86, 0.10, 0.77), FOOT)
	for x: float in [-0.86, -0.18, 0.57, 0.86]:
		for z: float in [-0.29, 0.29]:
			box(Vector3(x, 0.25, z), Vector3(0.058, 0.50, 0.063), FOOT)
	box(Vector3(0, 0.074, -0.29), Vector3(1.76, 0.06, 0.06), FOOT)
	_handle(0.97, 0.57, 1.84, -0.48)
	for x: float in [-0.97, 0.97]:
		cylinder(Vector3(x, 0.57, -0.48), Vector3(x, 0.57, 0.39), 0.04, STEEL, 8)


func _passenger_seat(with_vest: bool) -> void:
	box(Vector3(0, 0.346, 0), Vector3(0.65, 0.09, 0.68), FOOT)
	for x: float in [-0.256, 0.256]:
		for z: float in [-0.21, 0.25]:
			box(Vector3(x, 0.157, z), Vector3(0.054, 0.314, 0.055), FOOT)
	box(Vector3(0, 0.504, 0.05), Vector3(0.70, 0.232, 0.68), SEAT, Basis.IDENTITY, 0.034)
	_handle(0.228, 1.22, 1.55, -0.413)
	frame = frame * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 0.955, -0.302))
	box(Vector3.ZERO, Vector3(0.696, 0.89, 0.216), RED, Basis.IDENTITY, 0.052)
	if with_vest:
		_vest()


# Barre cintrée, commune à la banquette et aux deux poignées.
func _handle(half_width: float, base: float, top: float, z: float) -> void:
	const RADIUS := 0.118
	var span := half_width - RADIUS
	cylinder(Vector3(-span, top, z), Vector3(span, top, z), 0.034, STEEL, 8)
	for side: float in [-1, 1]:
		var center := Vector3(side * span, top - RADIUS, z)
		var prev := center + Vector3.UP * RADIUS
		for i in range(1, 6):
			var angle := i * PI / 10
			var point := center + Vector3(side * sin(angle), cos(angle), 0) * RADIUS
			cylinder(prev, point, 0.034, STEEL, 8)
			prev = point
		cylinder(prev, Vector3(side * half_width, base, z), 0.034, STEEL, 8)


func _vest() -> void:
	# Plis dans le repère du dossier. Chaque coupe donne hauteur, profondeur,
	# distance au bord du col et distance à la couture extérieure.
	var cuts := [
		Vector4(0.312, -0.125, 0.088, 0.215),
		Vector4(0.433, -0.105, 0.091, 0.216),
		Vector4(0.471, -0.025, 0.087, 0.215),
		Vector4(0.467, 0.070, 0.087, 0.215),
		Vector4(0.412, 0.125, 0.079, 0.206),
		Vector4(0.228, 0.127, 0.030, 0.177),
		Vector4(0.141, 0.133, 0.008, 0.227),
		Vector4(0.012, 0.147, 0.006, 0.254),
		Vector4(-0.070, 0.148, 0.006, 0.252),
		Vector4(-0.169, 0.155, 0.006, 0.251),
		Vector4(-0.251, 0.17, 0.006, 0.25),
		Vector4(-0.329, 0.232, 0.012, 0.26),
		Vector4(-0.363, 0.31, 0.020, 0.26),
	]
	# Le haut reste sur le dossier. Chaque pan pivote autour de sa couture,
	# légèrement oblique du fait du pli central.
	for side: float in [-1, 1]:
		var shoulder: Vector4 = cuts[4]
		var inside := Vector3(side * shoulder.z, shoulder.x, shoulder.y + 0.021)
		var seam := Vector3(side * (shoulder.w - shoulder.z), 0, -0.021).normalized() * side
		var pivot := Transform3D(Basis(seam, Vector3.UP, seam.cross(Vector3.UP)), inside)
		var flap: Geometry = flaps[seams.size()]
		seams.append(frame * pivot)
		flap.frame = pivot.inverse()
		for i in range(1, cuts.size()):
			var a: Vector4 = cuts[i - 1]
			var b: Vector4 = cuts[i]
			var fabric := Color("dedcdb") if i == 8 or i == 10 else YELLOW
			var left := Vector3(side * a.z, a.x, a.y + 0.021)
			var right := Vector3(side * a.w, a.x, a.y)
			var lower_left := Vector3(side * b.z, b.x, b.y + 0.021)
			var lower_right := Vector3(side * b.w, b.x, b.y)
			var part: Geometry = self if i <= 4 else flap
			if side > 0.0:
				part.quad(left, lower_left, lower_right, right, fabric)
			else:
				part.quad(right, lower_right, lower_left, left, fabric)


func _steering_wheel(center: Vector3, yaw: float) -> void:
	frame = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.28), center)
	torus(Vector3.ZERO, Vector3.BACK, 0.32, 0.042, WHEEL, 32, 8)
	for angle: float in [-1.22, 1.12, 3.40]:
		var axis := Basis(Vector3.BACK, angle)
		box(axis.y * 0.18, Vector3(0.092, 0.265, 0.06), Color("453e50"), axis, 0.009)
	cylinder(Vector3.FORWARD * 0.075, Vector3.BACK * 0.041, 0.117, FOOT, 6)
	cylinder(Vector3.BACK * 0.041, Vector3.BACK * 0.056, 0.109, Color("817681"), 6, 0.098)


func _cone(pos: Vector3, yaw: float) -> void:
	frame = Transform3D(Basis(Vector3.UP, yaw), pos)
	box(Vector3.UP * 0.055, Vector3(0.532, 0.11, 0.532), ORANGE, Basis.IDENTITY, 0.018)
	cylinder(Vector3.UP * 0.11, Vector3.UP * 0.46, 0.236, ORANGE, 8, 0.151)
	cylinder(Vector3.UP * 0.46, Vector3.UP * 0.64, 0.151, Color("fff4df"), 8, 0.107)
	cylinder(Vector3.UP * 0.64, Vector3.UP * 0.81, 0.107, ORANGE, 8, 0.066)
	cylinder(Vector3.UP * 0.81, Vector3.UP * 0.812, 0.037, Color("942614"), 8)
