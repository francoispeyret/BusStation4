@tool
extends "res://view/garage/geometry.gd"
## Chevalet du garage. Toute l’illustration est dessinée dans le plan de la feuille.

const RAIL := Color("433545")
const METAL := Color("928389")
const PAPER := Color("fff4db")
const INK := Color("302942")
const AMBER := Color("b45712")
const GOLD := Color("ffb11a")
const SHINE := Color("fff287")


func build() -> void:
	frame = Transform3D(Basis(Vector3.UP, -0.29), Vector3(3.11, 0.0, -4.55))
	for side: int in [-1, 1]:
		var foot := Vector3(0.58 * side, 0.025, 0.11)
		beam(foot, Vector3(0.48 * side, 1.92, -0.04), 0.053, 0.055, RAIL)
		box(foot, Vector3(0.09, 0.05, 0.13), INK)
	beam(Vector3(0, 0.0, -0.75), Vector3(0, 2.36, -0.09), 0.075, 0.07, RAIL)
	box(Vector3(0, 1.65, 0), Vector3(1.20, 1.92, 0.105), RAIL, Basis.IDENTITY, 0.034)
	box(Vector3(0, 1.65, 0.06), Vector3(1.09, 1.8, 0.034), PAPER)
	for y in [0.746, 2.56]:
		box(Vector3(0, y, 0.071), Vector3(1.16, 0.073, 0.10), METAL, Basis.IDENTITY, 0.018)
		for side in [-1, 1]:
			box(Vector3(side * 0.556, y, 0.068), Vector3(0.11, 0.133, 0.124), RAIL, Basis.IDENTITY, 0.023)
	for side in [-1, 1]:
		var pin := Vector3(0.439 * side, 2.405, 0.08)
		var enamel := Color("d1232e") if side < 0 else Color("2669c9")
		cylinder(pin, pin + Vector3.BACK * 0.055, 0.063, enamel, 12, 0.046)
		cylinder(pin + Vector3.BACK * 0.055, pin + Vector3.BACK * 0.066, 0.046, enamel.lightened(0.22))
	_trophy()
	_checklist()


func _checklist() -> void:
	for i in 3:
		var y := 1.405 - i * 0.207
		_stroke([Vector2(-0.406, y + 0.063), Vector2(-0.282, y + 0.06),
			Vector2(-0.277, y - 0.061), Vector2(-0.402, y - 0.065), Vector2(-0.406, y + 0.063)], INK)
		var line: Array[Vector2] = [Vector2(-0.18, y)]
		for j in 8 - i % 2:
			line.append(Vector2(-0.11 + 0.073 * j, y + 0.011 * sin(i + j * 2.6)))
		_stroke(line, INK)
	_stroke([Vector2(-0.402, 1.412), Vector2(-0.344, 1.365), Vector2(-0.235, 1.513)],
		Color("00895e"), 0.043, 0.093)


func _trophy() -> void:
	# La silhouette de la coupe et ses deux anses sont lisibles de loin.
	for side: int in [-1, 1]:
		var handle: Array[Vector2] = [Vector2(0.168 * side, 2.134), Vector2(0.264 * side, 2.165),
			Vector2(0.307 * side, 2.124), Vector2(0.292 * side, 2.022),
			Vector2(0.235 * side, 1.955), Vector2(0.106 * side, 1.912)]
		_stroke(handle, AMBER, 0.064)
		_stroke(handle, GOLD, 0.032, 0.09)
		for i in 4:
			var ray := Vector2.from_angle(0.53 * i - 0.58) * Vector2(side, 1)
			_stroke([Vector2(0, 2.00) + 0.368 * ray, Vector2(0, 2.00) + 0.477 * ray], GOLD)
	_stroke([Vector2(0, 2.28), Vector2(0, 2.44)], GOLD)
	var rim: Array[Vector2] = [Vector2(0.185, 2.215), Vector2(0.155, 1.988), Vector2(0.104, 1.9),
		Vector2(0.035, 1.85), Vector2(0.035, 1.72), Vector2(0.126, 1.689),
		Vector2(0.15, 1.613)]
	for i in range(1, rim.size()):
		var p: Vector2 = rim[i - 1]
		var q: Vector2 = rim[i]
		quad(Vector3(-p.x, p.y, 0.093), Vector3(-q.x, q.y, 0.093),
			Vector3(q.x, q.y, 0.093), Vector3(p.x, p.y, 0.093), GOLD)
	var outline := rim.duplicate()
	for i in range(rim.size() - 1, -1, -1):
		outline.append(Vector2(-rim[i].x, rim[i].y))
	outline.append(rim[0])
	_stroke(outline, AMBER, 0.024, 0.098)
	_stroke([Vector2(-0.137, 2.17), Vector2(-0.111, 2.024), Vector2(-0.079, 1.96)], SHINE, 0.032, 0.101)
	_stroke([Vector2(-0.095, 1.655), Vector2(0.055, 1.655)], SHINE, 0.024, 0.101)
	var center := Vector3(0.016, 2.053, 0.101)
	for i in 10:
		var r := 0.098 if i % 2 == 0 else 0.042
		var point := Vector3.UP.rotated(Vector3.BACK, TAU * i / 10)
		var next := Vector3.UP.rotated(Vector3.BACK, TAU * (i + 1) / 10)
		tri(center, center + point * r, center + next * (0.14 - r), SHINE)


func _stroke(points: Array[Vector2], ink: Color, width := 0.024, z := 0.085) -> void:
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var step := a.direction_to(b) * width * 0.5
		var side := Vector3(-step.y, step.x, 0.0)
		var begin := Vector3(a.x - step.x, a.y - step.y, z)
		var end := Vector3(b.x + step.x, b.y + step.y, z)
		quad(begin - side, end - side, end + side, begin + side, ink)
