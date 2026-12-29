extends RefCounted
## Remorqueur de huit mètres. L'origine est sous la quille, au contact du poignet.

const Paint := preload("res://view/biomes/faceted_mesh.gd")
const YELLOW := Color("#ffba1c")
const CREAM := Color("#fff5d5")
const RED := Color("#e74422")
const RUBBER := Color("#1c2131")
const GLASS := Color("#126283")


static func hull() -> ArrayMesh:
	var m := Paint.new()
	var bottom := _rib(0.0, 0.79, 0.62)
	var chine := _rib(0.42, 0.95, 0.91)
	var belt := _rib(1.37, 1.0, 1.0)
	var rim := _rib(1.58, 1.01, 1.02)
	m.cap(bottom, Vector3.ZERO, RUBBER, false)
	m.bands(bottom, chine, Color("#983335"))
	m.bands(chine, belt, YELLOW)
	m.bands(belt, rim, RUBBER)
	m.cap(rim, Vector3.UP * 1.58, YELLOW, true)
	m.box(Vector3(0.53, 2.15, 0), Vector3(3.55, 1.21, 2.08), CREAM)
	m.box(Vector3(0.65, 3.09, 0), Vector3(2.56, 1.15, 2.26), CREAM)
	m.box(Vector3(0.65, 3.75, 0), Vector3(2.91, 0.24, 2.64), RED)
	for side: int in [-1, 1]:
		for i in 3:
			m.box(Vector3(-0.15 + 0.8 * i, 3.13, 1.14 * side), Vector3(0.69, 0.78, 0.055), GLASS)
			m.box(Vector3(0.65 + 1.29 * side, 3.13, (i - 1) * 0.71), Vector3(0.06, 0.78, 0.58), GLASS)
			_tire(m, Vector3(-2.39 + 2.16 * i, 1.05, side * 1.48))
		m.lamp_box(Vector3(1.42, 3.95, 1.07 * side), Vector3(0.22, 0.22, 0.22),
			RED if side < 0 else Color("#4cffa2"))
	for i in 2:
		var y := 2.6 + i * 0.54
		m.tube(Vector3(-1.88, y, 0), Vector3(-1.88, y + 0.55, 0), 0.46, 0.46, RED if i == 0 else RUBBER, 8)
	m.tube(Vector3(-1.88, 1.58, 0), Vector3(-1.88, 2.6, 0), 0.53, 0.46, YELLOW, 8)
	m.tube(Vector3(0.42, 3.86, 0), Vector3(0.42, 5.85, 0), 0.095, 0.042, CREAM)
	m.box(Vector3(0.42, 5.02, 0), Vector3(1.35, 0.09, 0.10), RUBBER)
	m.lamp_box(Vector3(0.42, 5.87, 0), Vector3(0.21, 0.17, 0.21), CREAM)
	m.tube(Vector3(1.3, 3.86, 0.5), Vector3(1.1, 4.9, 0.5), 0.05, 0.033, RUBBER)
	return m.mesh()


static func _rib(y: float, length: float, width: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for p: Vector2 in [Vector2(4, 0), Vector2(3.47, 0.98), Vector2(2.08, 1.54),
			Vector2(-2.88, 1.54), Vector2(-3.78, 1.14), Vector2(-3.94, 0),
			Vector2(-3.78, -1.14), Vector2(-2.88, -1.54), Vector2(2.08, -1.54), Vector2(3.47, -0.98)]:
		ring.append(Vector3(p.x * length, y, p.y * width))
	return ring


static func _tire(m: Paint, center: Vector3) -> void:
	var previous := center + 0.39 * Vector3.RIGHT
	for i in range(1, 11):
		var angle := TAU * i / 10.0
		var point := center + 0.39 * Vector3(cos(angle), sin(angle), 0.0)
		m.tube(previous, point, 0.155, 0.155, RUBBER)
		previous = point


static func wake() -> ArrayMesh:
	var foam := Paint.new()
	for side: int in [-1, 1]:
		var start := Vector3(3.86, 0, 0)
		var edge := start
		for i in range(1, 18):
			var t := i / 17.0
			var point := Vector3(3.86 - 13.0 * t, 0.0, side * (0.46 + 4.6 * pow(t, 0.74)))
			var crest := point + Vector3.BACK * (0.35 + 0.33 * sin(13.0 * t) + 0.34 * t) * side
			foam.quad(start, point, crest, edge, CREAM)
			start = point
			edge = crest
	return foam.mesh()
