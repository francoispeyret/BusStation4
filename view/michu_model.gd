extends "res://view/boss_models.gd"
## Fourgon aux flancs extensibles pour les chaussées de trois et cinq voies.

const NAVY := Color("#163366")
const BLUE := Color("#28558b")
const INK := Color("#111c30")
const FROST := Color("#eaf5ff")
const RED := Color("#ed3d3f")
const CYAN := Color("#54c9ff")
const GOLD := Color("#ffb832")
const WHEEL_RADIUS := 1.15
const HINGE := Vector3(1.82, 3.64, 5.94)
const PUMP := Vector3(0, 7.24, 4.55)
const MOUTH := Vector3(0, 0, 2.85)
const SHOULDER := Vector3(0, 3.58, 5.86)
const CLUB_LENGTH := 3.4


static func _metal(source: ArrayMesh) -> Mesh:
	var mesh := PaintedMesh.standard(source)
	# Maintenir un reflet bleu sur les volumes en passant sous les immeubles.
	var paint := mesh.surface_get_material(0) as StandardMaterial3D
	paint.emission_enabled = true
	paint.emission = Color("#183a66")
	paint.emission_energy_multiplier = 0.29
	return mesh


static func van(half: float) -> MeshInstance3D:
	var body := _surface(_paint)
	var decals := _material(true)
	decals.cull_mode = BaseMaterial3D.CULL_DISABLED
	var signs := _surface(decals)
	_box_at(body, Vector3(0, 1.46, 0), Vector3(half * 2.0 - 1.65, 1.55, 11.6), INK)
	var base := _cab_ring(half - 0.12, 1.96, -6.5, 5.82, 0.52)
	var belt := _cab_ring(half - 0.06, 3.5, -6.58, 5.82, 0.58)
	var roof := _cab_ring(half - 0.39, 5.88, -5.68, 5.82, 0.49)
	var rim := _cab_ring(half - 0.62, 6.10, -5.32, 5.62, 0.32)
	_join_rings(body, base, belt, NAVY)
	_join_rings(body, belt, roof, NAVY)
	_join_rings(body, roof, rim, BLUE)
	_top(body, rim, NAVY)
	_box_at(body, Vector3(0, 1.4, 5.8), Vector3(half * 2.0, 0.76, 0.65), INK)
	_box_at(body, Vector3(0, 1.4, -6.5), Vector3(half * 2.0, 0.84, 0.62), INK)
	_box_at(body, Vector3(0, 3.66, 5.85), Vector3(3.82, 4.06, 0.10), RUBBER)
	_lettering(signs, "POLICE", Vector3(0, 2.94, -6.66), Vector2(4.35, 0.79), FROST, PI)
	_box_at(body, Vector3(0, 6.22, 4.55), Vector3(2.78, 0.34, 1.87), INK)
	_tube(body, Vector3(0, 6.35, 4.55), PUMP, 0.73, BLUE)
	for side: float in [-1, 1]:
		var edge := half - 0.77
		var span := edge - 2.06
		var center := (edge - span * 0.5) * side
		# Vitres et barreaux de la cabine avant et des deux baies arrière.
		_window_grid(body, signs, side * (half * 0.5 - 0.42), half - 1.23, -6.31, 0.32)
		_window_grid(body, signs, center, span, 5.87, 0.0)
		_box_at(body, Vector3(center, 2.90, 5.88), Vector3(span, 0.71, 0.13), BLUE)
		_box_at(signs, Vector3(center, 2.95, 5.96), Vector3(span, 0.32, 0.025), FROST)
		_box_at(signs, Vector3(center, 2.63, 5.96), Vector3(span, 0.13, 0.025), RED)
		_box_at(body, Vector3(side * (half - 0.13), 2.89, -0.3), Vector3(0.23, 0.74, 10.77), FROST)
		_box_at(body, Vector3(side * (half - 0.13), 2.58, -0.3), Vector3(0.24, 0.14, 10.77), RED)
		_lettering(signs, "POLICE", Vector3(side * (half - 0.08), 4.57, 1.6),
			Vector2(4.65, 0.84), FROST, side * PI * 0.5)
		_box_at(body, Vector3(side * (half - 0.24), 4.69, -3.81), Vector3(0.30, 1.63, 2.52), GLASS)
		for i in 5:
			_box_at(body, Vector3(side * (half - 0.08), 4.69, -4.92 + i * 0.55), Vector3(0.095, 1.65, 0.12), INK)
		_box_at(body, Vector3(side * (half - 0.68), 2.01, 5.91), Vector3(1.02, 0.79, 0.23), INK)
		for i in 2:
			_box_at(signs, Vector3(side * (half - 0.68), 1.87 + i * 0.31, 6.04),
				Vector3(0.79, 0.23, 0.08), GOLD if i == 0 else RED)
		_box_at(signs, Vector3(side * (half - 1.31), 2.84, -6.61), Vector3(1.26, 0.58, 0.16), FROST)
		_box_at(body, Vector3(side * (half - 1.45), 6.24, 4.87), Vector3(1.43, 0.34, 1.19), INK)
		for i in floori((half - 0.42) / 0.69):
			var x := side * (0.18 + i * 0.69)
			_quad(signs, Vector3(x, 1.16, 6.14), Vector3(x + side * 0.34, 1.16, 6.14),
				Vector3(x + side * 0.63, 1.62, 6.14), Vector3(x + side * 0.29, 1.62, 6.14), GOLD)
	var mesh := _commit(body)
	_commit(signs, mesh)
	return _instance(_metal(mesh))


static func _window_grid(body: SurfaceTool, signs: SurfaceTool, x: float, span: float, z: float, pitch: float) -> void:
	var pose := Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(x, 4.65, z))
	var outside := signf(z)
	_primitive(body, _box, pose.scaled_local(Vector3(span, 1.94, 0.18)), INK)
	_primitive(signs, _box, pose.translated_local(Vector3(0, 0, outside * 0.08))
		.scaled_local(Vector3(span - 0.30, 1.65, 0.09)), Color("#476987"))
	for i in 3:
		_primitive(body, _box, pose.translated_local(Vector3(0, 0.48 * (i - 1), outside * 0.14))
			.scaled_local(Vector3(span, 0.078, 0.12)), INK)
	var count := ceili(span / 0.45)
	for i in range(1, count):
		_primitive(body, _box, pose.translated_local(Vector3(span * (float(i) / count - 0.5), 0, outside * 0.14))
			.scaled_local(Vector3(0.083, 1.87, 0.12)), INK)


static func door(side: float) -> MeshInstance3D:
	var body := _surface(_paint)
	var signs := _surface(_lit_paint)
	var x := -side * 0.91
	_box_at(body, Vector3(x, 0.0, 0), Vector3(1.78, 3.93, 0.18), BLUE)
	_box_at(body, Vector3(x, 0.0, 0.10), Vector3(1.58, 3.69, 0.10), NAVY)
	_lettering(signs, "POL" if side < 0 else "ICE", Vector3(x, 0.36, 0.18), Vector2(1.67, 0.66), FROST)
	for y: float in [-1.4, 1.4]:
		_box_at(body, Vector3(0, y, 0.16), Vector3(0.53, 0.20, 0.18), CHROME)
	_box_at(body, Vector3(-side * 1.46, -0.92, 0.22), Vector3(0.17, 0.70, 0.18), CHROME)
	_box_at(signs, Vector3(x, -0.27, 0.18), Vector3(1.74, 0.19, 0.03), FROST)
	_box_at(signs, Vector3(x, -0.48, 0.18), Vector3(1.74, 0.09, 0.03), RED)
	var mesh := _commit(body)
	_commit(signs, mesh)
	return _instance(_metal(mesh))


static func wheel() -> Mesh:
	var body := _surface(_paint)
	_tube(body, Vector3.LEFT * 0.64, Vector3.RIGHT * 0.64, WHEEL_RADIUS, RUBBER)
	for side: float in [-1.0, 1.0]:
		var axis := Vector3.RIGHT * side
		_tube(body, axis * 0.62, axis * 0.67, 0.78, BLUE)
		_tube(body, axis * 0.66, axis * 0.72, 0.45, INK)
		for index in 6:
			var screw := (Vector3.UP * 0.57).rotated(axis, TAU * index / 6.0)
			_box_at(body, axis * 0.68 + screw, Vector3.ONE * 0.145, CHROME)
	return _metal(_commit(body))


static func nozzle() -> MeshInstance3D:
	var body := _surface(_paint)
	_tube(body, Vector3.LEFT * 1.06, Vector3.RIGHT * 1.06, 0.76, BLUE)
	_tube(body, Vector3.ZERO, MOUTH, 0.52, CHROME)
	_tube(body, Vector3.BACK, MOUTH * 0.88, 0.65, CYAN)
	_tube(body, MOUTH * 0.86, MOUTH, 0.72, INK)
	_tube(body, MOUTH, MOUTH + Vector3.BACK * 0.06, 0.52, CYAN)
	_tube(body, MOUTH, MOUTH + Vector3.BACK * 0.10, 0.34, INK)
	return _instance(_metal(_commit(body)))


static func floodlight() -> MeshInstance3D:
	var body := _surface(_paint)
	_tube(body, Vector3.BACK * 0.40, Vector3.FORWARD * 0.48, 0.58, BLUE)
	_tube(body, Vector3.FORWARD * 0.44, Vector3.FORWARD * 0.60, 0.60, INK)
	var mesh := _commit(body)
	var lens := _surface(_lit_paint)
	_tube(lens, Vector3.FORWARD * 0.59, Vector3.FORWARD * 0.62, 0.50, FROST)
	_commit(lens, mesh)
	return _instance(_metal(mesh))


static func link() -> Mesh:
	var body := _surface(_paint)
	_box_at(body, Vector3.ZERO, Vector3(0.76, 0.69, 1.0), BLUE)
	_box_at(body, Vector3.ZERO, Vector3(0.85, 0.74, 0.54), CHROME)
	for side: float in [-1, 1]:
		_box_at(body, Vector3(0, 0, side * 0.33), Vector3(0.85, 0.74, 0.06), GOLD)
	return _metal(_commit(body))


static func club() -> MeshInstance3D:
	var body := _surface(_paint)
	_tube(body, Vector3.DOWN * 0.6, Vector3.UP * CLUB_LENGTH, 0.38, INK)
	_tube(body, Vector3.UP * (CLUB_LENGTH - 0.51), Vector3.UP * (CLUB_LENGTH - 0.22), 0.40, GOLD)
	_place(body, _oval, Vector3.UP * CLUB_LENGTH, Vector3.ONE * 0.76, INK)
	_tube(body, Vector3.LEFT * 0.73, Vector3.RIGHT * 0.73, 0.62, CHROME)
	for i in range(-1, 2):
		_box_at(body, Vector3(i * 0.34, 0, 0.43), Vector3(0.29, 0.61, 0.46), GOLD)
	return _instance(_metal(_commit(body)))


static func grenade() -> MeshInstance3D:
	var body := _surface(_paint)
	_place(body, _oval, Vector3.ZERO, Vector3.ONE * 1.6, INK)
	_tube(body, Vector3.UP * 0.6, Vector3.UP, 0.34, CHROME)
	_box_at(body, Vector3(0.26, 1, 0), Vector3(0.94, 0.18, 0.42), GOLD)
	var mesh := _commit(body)
	var band := _surface(_lit_paint)
	_tube(band, Vector3.DOWN * 0.13, Vector3.UP * 0.13, 0.82, RED)
	_commit(band, mesh)
	return _instance(_metal(mesh))
