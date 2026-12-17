@tool
extends "res://view/garage/geometry.gd"
## Atelier central. Axe X du moteur du ventilateur vers la boîte, face visible en +Z.

const OCHRE := Color("ffaf12")
const RUBBER := Color("241f2e")
const IRON := Color("514958")
const STEEL := Color("a39ba6")
const ALLOY := Color("d3c7c7")
const RED := Color("d91f25")
const CAST := Color("a51b26")
const EYE := Vector3(-0.28, 2.92, -1.92)
const PIVOT := EYE + Vector3.DOWN * 0.045
const CENTER := Vector3(-0.14, 1.235, -1.84)


func build() -> void:
	_hoist()
	_spares()


func build_load() -> void:
	# La charge entière, maillons compris, est exprimée par rapport au crochet.
	var engine := Transform3D(Basis(Vector3.UP, 0.68), CENTER - PIVOT)
	for lug: Vector3 in [Vector3(-0.66, 0.72, -0.37), Vector3(0.52, 0.72, 0.08)]:
		var anchor: Vector3 = engine * lug
		torus(anchor, Vector3.BACK, 0.05, 0.024, IRON, 12)
		_chain(anchor + Vector3.UP * 0.045, Vector3.ZERO)
	frame = engine
	_engine()
	_fan()
	frame = Transform3D.IDENTITY


func _hoist() -> void:
	# Pieds divergents sur roulettes et traverse arrière.
	for side: int in [-1, 1]:
		var start := Vector3(1.25, 0.39, -3.32) * Vector3(side, 1, 1)
		var end := Vector3(1.85 * side, 0.39, -1.32)
		var angle := atan2(end.x - start.x, end.z - start.z)
		box((start + end) / 2, Vector3(0.24, 0.19, start.distance_to(end) + 0.23),
				OCHRE, Basis(Vector3.UP, angle), 0.012)
		for p: Vector3 in [start, end]:
			var hub: Vector3 = p - Vector3.UP * 0.245
			cylinder(hub - Vector3.BACK * 0.074, hub + Vector3.BACK * 0.074, 0.145, RUBBER, 14)
			cylinder(hub, hub + Vector3.BACK * 0.098, 0.066, STEEL, 10)
			box(hub + Vector3(0, 0.09, 0.083), Vector3(0.13, 0.19, 0.024), STEEL)
	box(Vector3(0, 0.39, -3.32), Vector3(2.5, 0.19, 0.22), OCHRE)
	box(Vector3(1.5, 1.47, -2.3), Vector3(0.22, 2.35, 0.26), OCHRE,
			Basis(Vector3.BACK, 0.055), 0.012)
	# Flèche télescopique et anneau de levage.
	var pivot := Vector3(1.465, 2.59, -2.29)
	var tip := Vector3(EYE.x, 3.36, EYE.z)
	var joint := pivot.lerp(tip, 0.305)
	beam(pivot, joint, 0.3, 0.29, OCHRE)
	beam(joint, tip, 0.222, 0.235, OCHRE)
	for p: Vector3 in [pivot, joint, tip]:
		cylinder(p, p + Vector3.BACK * 0.17, 0.052, IRON)
	box(tip, Vector3(0.18, 0.22, 0.26), IRON, Basis(Vector3.BACK, -0.41), 0.017)
	cylinder(tip, EYE + Vector3.UP * 0.065, 0.064, RUBBER, 8)
	torus(EYE, Vector3.BACK, 0.1, 0.037, OCHRE, 12)
	# Vérin avec sa tige chromée et le levier de pompe.
	var foot := Vector3(1.2, 0.76, -2.12)
	var piston := foot.lerp(joint, 0.6)
	box(Vector3(1.36, 0.74, -2.21), Vector3(0.54, 0.14, 0.32), OCHRE)
	cylinder(foot, piston, 0.114, RUBBER, 8)
	cylinder(piston, piston + Vector3.UP * 0.078, 0.125, IRON, 8)
	cylinder(piston, joint, 0.057, STEEL)
	box(Vector3(1.56, 0.79, -2.07), Vector3(0.24, 0.54, 0.2), OCHRE, Basis.IDENTITY, 0.014)
	var pump := Vector3(1.56, 0.98, -1.96)
	var grip := Vector3(2.01, 1.84, -1.96)
	cylinder(pump, grip, 0.033, OCHRE, 8)
	cylinder(pump.lerp(grip, 0.72), grip, 0.054, RUBBER, 8)
	cylinder(pump, pump + Vector3.BACK * 0.05, 0.06, IRON, 10)


func _chain(a: Vector3, b: Vector3) -> void:
	var along := a.direction_to(b)
	var across := along.cross(Vector3.BACK).normalized()
	var orientation := Basis(across, along, across.cross(along))
	var count := roundi(a.distance_to(b) / 0.112)
	for i in count:
		var axis := orientation.rotated(along, 1.02 if i % 2 else -0.25)
		axis.y *= 2.0
		frame = Transform3D(axis, a.lerp(b, (i + 0.5) / count))
		torus(Vector3.ZERO, Vector3.BACK, 0.04, 0.016, STEEL, 12, 5)
	frame = Transform3D.IDENTITY


func _engine() -> void:
	box(Vector3.ZERO, Vector3(1.35, 1.05, 1.01), CAST, Basis.IDENTITY, 0.06)
	box(Vector3(0, -0.55, 0), Vector3(1.23, 0.34, 0.8), CAST.darkened(0.1), Basis.IDENTITY, 0.08)
	box(Vector3(0, 0.56, 0), Vector3(1.39, 0.32, 1.09), RED, Basis.IDENTITY, 0.075)
	box(Vector3(0, 0.445, 0), Vector3(1.42, 0.058, 1.12), CAST)
	cylinder(Vector3(0, 0.72, -0.24), Vector3(0, 0.8, -0.24), 0.15, ALLOY)
	for i in 4:
		var x := -0.43 + i * 0.285
		cylinder(Vector3(x, 0.71, 0.32), Vector3(x, 0.775, 0.32), 0.075, STEEL, 8)
		box(Vector3(x, 0.53, 0.546), Vector3(0.095, 0.08, 0.035), RED)
		box(Vector3(x, -0.239, 0.513), Vector3(0.27, 0.255, 0.079), RED)
		cylinder(Vector3(x, -0.24, 0.54), Vector3(x, -0.24, 0.598), 0.057, CAST, 8)
		# Tubulures coudées du collecteur.
		var port := Vector3(x, 0.263, 0.5)
		cylinder(port, port + Vector3.BACK * 0.066, 0.112, IRON)
		_pipe([port, port + Vector3(0, 0, 0.145), port + Vector3(0, -0.09, 0.245),
				port + Vector3(0, -0.215, 0.245), port + Vector3(0, -0.3, 0.155),
				port + Vector3(0, -0.3, 0)], 0.067, STEEL)
	cylinder(Vector3(-0.445, 0.177, 0.75), Vector3(0.445, 0.177, 0.75), 0.079, STEEL)
	box(Vector3(-0.56, -0.21, 0.51), Vector3(0.244, 0.49, 0.246), RED, Basis.IDENTITY, 0.03)
	for z: float in [-0.28, 0.31]:
		cylinder(Vector3(-0.685, 0.42, z), Vector3(-0.813, 0.42, z), 0.092, RED, 10)


func _pipe(points: Array[Vector3], radius: float, color: Color) -> void:
	for i in range(1, points.size()):
		var axis := points[i - 1].direction_to(points[i])
		cylinder(points[i - 1] - axis * radius * 0.3, points[i] + axis * radius * 0.3,
				radius, color, 10)


func _fan() -> void:
	# Poulies à gradins, deux brins de courroie et arbre.
	var front := Vector3.LEFT
	for yz: Vector3 in [Vector3(0.38, -0.318, 0.202), Vector3(0.461, 0.087, 0.14),
			Vector3(-0.17, -0.45, 0.12), Vector3(-0.26, 0.28, 0.128)]:
		var p := Vector3(-0.648, yz.y, yz.x)
		cylinder(p, p + front * 0.179, yz.z, RUBBER, 18)
		cylinder(p + front * 0.179, p + front * 0.21, yz.z * 0.87, IRON, 18)
		cylinder(p + front * 0.21, p + front * 0.24, yz.z * 0.42, STEEL)
		cylinder(p + front * 0.24, p + front * 0.248, 0.029, IRON, 6)
	var belt: Array[Vector3] = [Vector3(-0.778, 0.403, -0.28), Vector3(-0.778, 0.215, 0.5),
			Vector3(-0.778, -0.35, 0.568), Vector3(-0.778, -0.568, -0.18),
			Vector3(-0.778, 0.276, -0.384), Vector3(-0.778, 0.403, -0.28)]
	for i in range(1, belt.size()):
		beam(belt[i - 1], belt[i], 0.057, 0.035, RUBBER)
	var hub := Vector3(-1.154, 0.18, -0.102)
	cylinder(hub, hub + Vector3.RIGHT * 0.53, 0.084, IRON)
	for i in 6:
		var spin := Basis(Vector3.RIGHT, i * TAU / 6.0 - 0.08)
		var blade := spin * Basis(Vector3.UP, 0.25)
		var foot := hub + spin.y * 0.121
		var tip := hub + spin.y * 0.536 + spin.z * 0.033
		quad(foot - blade.z * 0.076, foot + blade.z * 0.076, tip + blade.z * 0.157,
				tip - blade.z * 0.157, ALLOY)
		beam(tip - blade.z * 0.157, tip + blade.z * 0.157, 0.014, 0.01, STEEL)
	cylinder(hub - front * 0.042, hub + front * 0.044, 0.19, ALLOY, 12)
	cylinder(hub + front * 0.044, hub + front * 0.068, 0.124, IRON, 12)
	cylinder(hub + front * 0.068, hub + front * 0.09, 0.078, STEEL, 10)


func _spares() -> void:
	_oil_can(Vector3(-1.306, 0, 0.172), 1.0, OCHRE)
	_oil_can(Vector3(-0.88, 0, 0.0), 0.98, Color("287997"))
	_oil_can(Vector3(-1.0, 0, 0.36), 0.795, RED)
	# Culasse déposée, chambres, lumières et trous de fixation.
	frame = Transform3D(Basis(Vector3.UP, 0.129), Vector3(-0.07, 0, 0.07))
	box(Vector3(0, 0.113, 0), Vector3(0.815, 0.226, 0.397), STEEL, Basis.IDENTITY, 0.022)
	box(Vector3(0, 0.225, 0), Vector3(0.835, 0.031, 0.421), ALLOY)
	for i in 5:
		var x := (i - 2) * 0.154
		cylinder(Vector3(x, 0.24, 0), Vector3(x, 0.244, 0), 0.065, RUBBER, 16)
		for z: float in [-0.143, 0.143]:
			cylinder(Vector3(x, 0.24, z), Vector3(x, 0.244, z), 0.023, IRON, 8)
		box(Vector3(x, 0.13, 0.198), Vector3(0.096, 0.083, 0.023), RUBBER, Basis.IDENTITY, 0.011)
		box(Vector3(x, 0.03, 0.198), Vector3(0.054, 0.044, 0.01), IRON)
	frame = Transform3D.IDENTITY
	# Silencieux et sortie coudée à embout creux.
	var start := Vector3(0.53, 0.18, -0.22)
	var end := Vector3(1.116, 0.18, 0.169)
	cylinder(start, end, 0.18, ALLOY, 8)
	var pipe := Vector3(1.23, 0.176, 0.8)
	var outlet := Vector3(0.874, 0.103, 1.038)
	_pipe([start + Vector3(-0.1, 0, -0.075), start, end, Vector3(1.337, 0.18, 0.316),
			Vector3(1.35, 0.18, 0.57), pipe], 0.073, STEEL)
	var sleeve := pipe.lerp(outlet, 0.38)
	cylinder(pipe, sleeve, 0.073, STEEL, 10)
	tube(sleeve, outlet, 0.103, 0.084, ALLOY, 10)
	cylinder(sleeve, outlet.lerp(sleeve, 0.072), 0.084, RUBBER, 10)


func _oil_can(at: Vector3, scale: float, color: Color) -> void:
	frame = Transform3D(Basis(Vector3.UP, 0.286).scaled(Vector3.ONE * scale), at)
	box(Vector3(0, 0.23, 0), Vector3(0.394, 0.46, 0.275), color, Basis.IDENTITY, 0.039)
	cylinder(Vector3(-0.12, 0.452, 0), Vector3(-0.12, 0.521, 0), 0.053, RUBBER)
	var a := Vector3(-0.042, 0.542, 0)
	var b := Vector3(0.136, 0.542, 0)
	beam(Vector3(-0.05, 0.439, 0), a, 0.085, 0.046, color)
	beam(a, b, 0.085, 0.046, color)
	beam(b, Vector3(0.177, 0.432, 0), 0.085, 0.046, color)
	frame = Transform3D.IDENTITY
