extends RefCounted

const Shape := preload("res://view/biomes/faceted_mesh.gd")

static var _castles: Dictionary[bool, Mesh] = {}

static func castle(dark: bool) -> Mesh:
	if _castles.has(dark):
		return _castles[dark]
	var body := Shape.new()
	var stone := Color("#766c7f") if dark else Color("#e8c99e")
	var cliff := Color("#525765") if dark else Color("#a69076")
	var grass := Color("#616858") if dark else Color("#91a963")
	var slate := Color("#382c4b") if dark else Color("#434f83")
	var trim := stone.lightened(0.13)
	var foundation := 7.1 if dark else 5.2
	var foot := Shape.ring(Vector3(0, -3.4, 0), Vector2(11.9, 10.1), 8, 0.14)
	var ledge := Shape.ring(Vector3(0, foundation * 0.37, 0.3), Vector2(10.3, 8.9), 8, 0.09)
	var crest := Shape.ring(Vector3(0, foundation, 0), Vector2(9.8, 8.2), 8, 0.22)
	body.bands(foot, ledge, cliff.darkened(0.18))
	body.bands(ledge, crest, cliff)
	body.cap(crest, Vector3.UP * foundation, grass, true)
	var base := Vector3.UP * foundation
	body.box(base + Vector3(0, 3.0, -0.5), Vector3(10.3, 6.0, 7.4), stone)
	body.box(base + Vector3(0, 6.0, -0.5), Vector3(10.7, 0.48, 7.72), trim)
	for x in range(-4, 5, 2):
		body.box(base + Vector3(x, 6.56, 3.04), Vector3(1.0, 0.94, 0.79), trim)
	body.box(base + Vector3(0, 1.48, 3.25), Vector3(3.1, 2.96, 0.17), trim)
	body.box(base + Vector3(0, 1.25, 3.35), Vector3(2.48, 2.50, 0.16), stone.darkened(0.58))
	body.tube(base + Vector3(0, 2.43, 3.32), base + Vector3(0, 2.43, 3.48), 1.24, 1.24,
		stone.darkened(0.58), 12)
	for side: int in [-1, 1]:
		_turret(body, base + Vector3(side * 5.05, 0, 2.7), 7.3 + side * 0.37, 1.72, stone, slate, dark)
		_turret(body, base + Vector3(side * 4.22, 0, -3.9), 8.6 - side * 0.78, 1.54, stone, slate, dark)
	_turret(body, base + Vector3(0, 0, -1.6), 11.6, 2.10, stone, slate, dark)
	var result := body.mesh()
	result.resource_name = "Château sombre" if dark else "Château clair"
	_castles[dark] = result
	return result

static func _turret(body: Shape, base: Vector3, height: float, radius: float, stone: Color, slate: Color, dark: bool) -> void:
	var eaves := base + Vector3.UP * height
	var rim := eaves + Vector3.UP * 0.28
	body.tube(base, eaves, radius, radius, stone, 8)
	body.tube(eaves - Vector3.UP * 0.43, rim, radius, radius * 1.18, stone.lightened(0.13), 8)
	var tip := rim + Vector3.UP * radius * (2.65 if dark else 2.35)
	if dark:
		tip.x += 0.38
	body.tube(rim, tip, radius * 1.24, 0.064, slate, 8)
	var window := base + Vector3(0, height - 2.15, radius + 0.014)
	body.box(window, Vector3(0.52, 1.53, 0.12), Color("#463944") if dark else Color("#526274"))

static func arrow_tip(side: int, color: Color) -> Mesh:
	var body := Shape.new()
	var tip := Vector3(0.57 * side, 0, 0)
	var bottom := Vector3(0, -0.39, 0)
	var top := Vector3(0, 0.39, 0)
	if side < 0:
		body.face(tip, top, bottom, color)
	else:
		body.face(tip, bottom, top, color)
	return body.mesh()
