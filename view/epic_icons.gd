extends RefCounted
## Figurines de collection orientées vers la caméra. Le toit et la route
## utilisent le même petit maillage, y compris les détails visibles de nuit.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const INK := Color("#17112d")
const MILK := Color("#ffefd6")
const GOLD := Color("#ffb22e")
const PINK := Color("#ff718b")
const SNOW := Color("#faffff")
const SAND := Color("#ff9837")
const LIME := Color("#70ec69")


static func make(kind: String, tint: Color, paint: Material) -> Mesh:
	var shape := Shape.new()
	match kind:
		"hen", "super_hen", "mega_hen":
			_hen(shape, kind)
		"easter_egg", "mega_egg":
			_egg(shape, Vector3(0, 1.05, 0), 0.63, kind == "mega_egg")
		"ultra_moth", "ultra_butterfly":
			_wings(shape, tint, kind == "ultra_moth")
		"ultra_turtle":
			_turtle(shape)
		"ultra_whale":
			_whale(shape, tint)
		"ultra_eagle", "giga_eagle":
			_eagle(shape, tint, kind == "giga_eagle")
		_:
			_muzzle(shape, kind)
	var mesh := shape.mesh()
	mesh.surface_set_material(0, paint)
	return mesh


static func _eyes(shape: Shape, x: float, y: float, z: float, radius := 0.13) -> void:
	for side: float in [-1, 1]:
		var eye := Vector3(side * x, y, z)
		shape.oval(eye, Vector3(1, 1.22, 0.74) * radius, INK, 8)
		shape.oval(eye + Vector3(-0.2, 0.44, 0.64) * radius, Vector3.ONE * 0.35 * radius, SNOW)


static func _hen(shape: Shape, kind: String) -> void:
	var mega := kind == "mega_hen"
	var triple := kind == "super_hen"
	var coat := Color("#ffcf16") if mega else MILK
	var crest := Color("#ff1265") if mega else Color("#ff2041")
	var trim := SAND if mega else (Color("#03efff") if triple else SNOW)
	shape.oval(Vector3(0, 0.94, -0.07), Vector3(0.62, 0.55, 0.50), coat, 10)
	shape.oval(Vector3(0, 1.38, 0.10), Vector3(0.55, 0.51, 0.49), coat, 10)
	for i in range(-1, 2):
		var curl := Vector3(i * 0.15, 1.89 - 0.08 * absi(i), 0.09)
		shape.oval(curl, Vector3(0.12, 0.22, 0.12), crest, 7)
	for side: float in [-1, 1]:
		if triple:
			shape.oval(Vector3(side * 0.21, 1.44, 0.51), Vector3(0.267, 0.196, 0.106), Color("#0063d8"), 8)
			_egg(shape, Vector3(side * 0.45, 0.68, 0.46), 0.215, false)
		for i in 3:
			var wing := Vector3(side * 0.48, 0.9 + i * 0.10, -0.10)
			var tip := Vector3(side * (0.76 + 0.10 * i), 0.78 + i * (0.42 if mega else 0.26), -0.06)
			shape.tube(wing, tip, 0.175, 0.035, coat if i == 1 else trim, 7)
	_eyes(shape, 0.21, 1.45, 0.59 if triple else 0.54, 0.103)
	shape.oval(Vector3(0, 1.11, 0.54), Vector3(0.12, 0.16, 0.09), crest)
	shape.tube(Vector3(0, 1.30, 0.54), Vector3(0, 1.20, 0.83), 0.164, 0.024, SAND, 5)
	_egg(shape, Vector3(0, 0.62, 0.57), 0.25 if triple else 0.303, mega)


static func _egg(shape: Shape, center: Vector3, radius: float, mega: bool) -> void:
	# Les frises épousent la coque des deux côtés, même quand l’œuf tourne en vol.
	const PROFILE := [-0.91, -0.67, -0.53, -0.21, 0.02, 0.40, 0.53, 0.88]
	var shell := Color("#5327b8") if mega else Color("#ff1a81")
	var gold := Color("#ffd000")
	var cyan := Color("#03efff")
	var palette := [shell, gold, shell, gold if mega else cyan, shell, cyan if mega else gold, shell]
	var rim := PackedVector3Array()
	for row in PROFILE.size():
		var ring := PackedVector3Array()
		for i in 16:
			var y: float = PROFILE[row]
			if row == 3 or row == 4:
				y += 0.15 if i % 2 else -0.15
			var width := sqrt(1.0 - y * y) * (1.0 - 0.15 * y)
			var angle := i * TAU / 16.0
			ring.append(center + Vector3(width * cos(angle), y * 1.32, width * sin(angle)) * radius)
		if row == 0:
			shape.cap(ring, center + Vector3.DOWN * (1.32 * radius), shell, false)
		else:
			shape.bands(rim, ring, palette[row - 1])
		rim = ring
	shape.cap(rim, center + Vector3.UP * (1.32 * radius), gold if mega else shell, true)
	for i in 8:
		var angle := i * TAU / 8.0
		var jewel := center + Vector3(0.94 * cos(angle), 0.29, 0.94 * sin(angle)) * radius
		shape.oval(jewel, Vector3(0.11, 0.15, 0.11) * radius, gold if mega else SNOW, 4)
	if mega:
		for side: float in [-1, 1]:
			var wing := center + Vector3(side * 0.83, 0.07, 0.0) * radius
			for i in 3:
				var tip := center + Vector3(side * (1.29 + i * 0.11), 0.12 + i * 0.32, 0) * radius
				shape.tube(wing, tip, 0.16 * radius, 0.02 * radius, GOLD if i == 1 else gold, 5)


static func _muzzle(shape: Shape, kind: String) -> void:
	var fox := kind == "ultra_fennec"
	var ram := kind == "ultra_ram"
	var cat := kind == "ultra_cat"
	var coat := SAND if fox else MILK
	shape.oval(Vector3(0, 0.96, 0), Vector3(0.69, 0.57, 0.48), coat, 10)
	if ram:
		shape.oval(Vector3(0, 0.92, 0.19), Vector3(0.49, 0.50, 0.39), Color("#5b3e50"), 9)
		for i in 5:
			shape.oval(Vector3((i - 2) * 0.20, 1.44 - absf(i - 2) * 0.05, 0.21),
				Vector3.ONE * (0.28 if i % 2 == 0 else 0.23), SNOW)
	if cat:
		shape.oval(Vector3(-0.31, 1.20, 0.20), Vector3(0.35, 0.34, 0.23), SAND, 8)
		shape.oval(Vector3(0.41, 1.25, 0.17), Vector3(0.26, 0.27, 0.18), INK, 8)
	for side: float in [-1, 1]:
		var root := Vector3(0.34 * side, 1.23, -0.07)
		if ram:
			var last := root
			for i in 11:
				var angle := 1.95 - i * 0.55
				var radius := 0.40 - 0.026 * i
				var point := Vector3(side * (0.67 + radius * cos(angle)), 1.04 + radius * sin(angle), 0.04 * i)
				shape.tube(last, point, 0.21 - 0.012 * i, 0.20 - 0.012 * i, GOLD.darkened(0.23 * (i % 2)), 7)
				last = point
		elif fox or cat:
			var tip := Vector3(side * (1.0 if fox else 0.64), 1.99 if fox else 1.78, -0.05)
			var hue := SAND if side < 0 or fox else INK
			shape.tube(root, tip, 0.37, 0.037, hue, 6)
			shape.tube(root + Vector3.BACK * 0.23, tip + Vector3.BACK * 0.05, 0.205, 0.01, PINK, 6)
		else:
			var tip := Vector3(side * 0.48, 1.99, -0.09)
			shape.tube(root, tip, 0.18, 0.19, MILK, 7)
			shape.oval(tip, Vector3(0.195, 0.23, 0.19), MILK, 8)
			shape.oval(tip + Vector3(-side * 0.05, -0.23, 0.16), Vector3(0.11, 0.37, 0.07), PINK, 7)
		shape.oval(Vector3(0.16 * side, 0.77, 0.40), Vector3(0.27, 0.21, 0.18), SNOW, 8)
		if cat:
			for slope: float in [-1, 1]:
				shape.tube(Vector3(side * 0.38, 0.83, 0.41), Vector3(side * 0.88, 0.83 + slope * 0.12, 0.41),
					0.035, 0.02, INK)
	_eyes(shape, 0.28, 1.04, 0.49 if ram else 0.43)
	shape.oval(Vector3(0, 0.84, 0.58), Vector3(0.13, 0.095, 0.07), INK if fox or ram else PINK, 6)


static func _wings(shape: Shape, tint: Color, moth: bool) -> void:
	var edge := Color("#291458") if moth else Color("#bc195b")
	var jewel := Color("#49f7fb") if moth else Color("#ffe666")
	for side: float in [-1, 1]:
		var root := Vector3(0, 1.07, 0)
		for high in [true, false]:
			var tip := Vector3(side * (1.15 if high else 0.91), 1.95 if high else 0.29, -0.08)
			var span := 0.42 if high else 0.33
			var elbow := root.lerp(tip, 0.64)
			shape.tube(root, elbow, 0.08, span, edge, 6)
			shape.tube(elbow, tip, span, 0.06, edge, 6)
			shape.oval(elbow + Vector3.BACK * 0.18, Vector3(0.36, span, 0.27), tint, 8)
			var spot := elbow + Vector3.BACK * 0.44
			shape.oval(spot, Vector3(0.18, 0.19, 0.07), jewel, 8)
			if moth:
				shape.oval(spot + Vector3.BACK * 0.07, Vector3(0.096, 0.105, 0.04), INK, 7)
		var end := Vector3(side * 0.28, 1.77, 0.27)
		shape.tube(root, end, 0.046, 0.032, edge)
		shape.oval(end, Vector3.ONE * 0.09, jewel)
	shape.oval(Vector3(0, 0.98, 0.29), Vector3(0.16, 0.53, 0.17), edge, 7)
	shape.oval(Vector3(0, 1.31, 0.32), Vector3.ONE * 0.23, MILK, 8)
	_eyes(shape, 0.104, 1.33, 0.50, 0.079)


static func _turtle(shape: Shape) -> void:
	var pine := Color("#116966")
	shape.oval(Vector3(0, 1.24, -0.09), Vector3(0.81, 0.69, 0.44), pine, 10)
	shape.oval(Vector3(0, 1.55, 0.22), Vector3(0.30, 0.35, 0.23), GOLD, 6)
	for side: float in [-1, 1]:
		shape.oval(Vector3(side * 0.48, 1.39, 0.15), Vector3(0.26, 0.31, 0.19), LIME, 6)
		shape.tube(Vector3(side * 0.29, 0.86, 0.01), Vector3(side * 0.95, 0.51, 0.03), 0.22, 0.14, LIME, 7)
		shape.oval(Vector3(side * 0.26, 1.04, 0.39), Vector3.ONE * 0.25, LIME, 8)
	shape.oval(Vector3(0, 0.80, 0.36), Vector3(0.55, 0.40, 0.34), LIME, 9)
	shape.oval(Vector3(0, 0.62, 0.48), Vector3(0.43, 0.20, 0.24), MILK, 9)
	_eyes(shape, 0.26, 1.04, 0.60)


static func _whale(shape: Shape, tint: Color) -> void:
	shape.oval(Vector3(0, 1.0, 0), Vector3(0.81, 0.59, 0.52), Color("#2752d6"), 10)
	shape.oval(Vector3(0, 0.77, 0.20), Vector3(0.70, 0.34, 0.39), tint, 10)
	shape.oval(Vector3(0, 0.67, 0.25), Vector3(0.63, 0.28, 0.37), MILK, 10)
	for side: float in [-1, 1]:
		shape.tube(Vector3(side * 0.61, 0.91, 0), Vector3(side * 1.08, 0.68, 0.12), 0.18, 0.08, tint, 7)
		shape.tube(Vector3(0, 1.38, 0), Vector3(side * 0.34, 1.94, 0), 0.095, 0.065, tint)
		shape.oval(Vector3(side * 0.45, 1.93, 0), Vector3(0.21, 0.15, 0.15), tint, 8)
		shape.oval(Vector3(side * 0.70, 1.70, 0), Vector3.ONE * 0.09, tint)
	_eyes(shape, 0.39, 1.06, 0.44)


static func _eagle(shape: Shape, tint: Color, griffin: bool) -> void:
	var plumage := MILK if griffin else INK
	shape.oval(Vector3(0, 1.06, 0), Vector3(0.60, 0.60, 0.47), plumage, 8)
	for side: float in [-1, 1]:
		for i in 3:
			var root := Vector3(side * 0.29, 0.69 + i * 0.15, -0.13)
			var tip := Vector3(side * (0.84 + i * 0.18), 0.74 + i * 0.48, -0.19)
			shape.tube(root, tip, 0.23, 0.025, tint if i != 1 else plumage, 6)
		shape.tube(Vector3(side * 0.08, 1.28, 0.45), Vector3(side * 0.52, 1.48, 0.23), 0.085, 0.13, tint)
		if griffin:
			shape.tube(Vector3(side * 0.24, 1.47, 0), Vector3(side * 0.45, 1.94, 0), 0.20, 0.04, GOLD, 6)
		shape.oval(Vector3(side * 0.25, 1.13, 0.40), Vector3(0.17, 0.15, 0.10), SNOW)
	_eyes(shape, 0.23, 1.12, 0.48, 0.094)
	shape.tube(Vector3(0, 1.0, 0.38), Vector3(0, 0.72, 0.78), 0.235, 0.044, GOLD, 5)
	if griffin:
		shape.tube(Vector3(0, 1.51, 0.14), Vector3(0, 2.08, 0.12), 0.22, 0.035, tint, 5)
