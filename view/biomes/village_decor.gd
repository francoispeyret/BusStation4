extends RefCounted
## Mobilier de bourg et accessoires agricoles peints, assemblés par modèle.

const Town := preload("res://view/biomes/town_scenery.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const SIGN_FONT := preload("res://assets/archivo-black.woff2")
const IRON := Color("#3d4944")
const STONE := Color("#b5a68b")
const STRAW := Color("#e6bc62")
const LEAVES := Color("#67864d")
const CAB_GLASS := Color("#50727a")
static var _lamp_paint: ShaderMaterial


static func make(key: String) -> Mesh:
	var shape := Shape.new()
	match key:
		"villageTractor": _tractor(shape, Color("#ad4738"))
		"villageTractorBlue": _tractor(shape, Color("#3d7294"))
		"villageWheat": _wheat(shape)
		"villageWheatFar": _wheat(shape, true)
		"villageLamp": return _lamp(shape)
		"villageWall": _wall(shape)
		"villageFountain": _fountain(shape)
		"villagePlanter": Town.planter(shape, 0.99, 0.47, 0.45)
		"villageSign": _sign(shape)
		_: return null
	return shape.mesh()


static func _tractor(shape: Shape, paint: Color) -> void:
	shape.box(Vector3(0, 0.77, -0.02), Vector3(1.46, 0.38, 3.64), IRON)
	shape.box(Vector3(0, 0.52, 1.26), Vector3(1.93, 0.19, 0.28), IRON)
	shape.box(Vector3(0, 1.12, 0.99), Vector3(1.16, 0.66, 1.99), paint)
	shape.box(Vector3(0, 1.49, 0.97), Vector3(1.18, 0.16, 2.03), paint.lightened(0.20))
	shape.box(Vector3(0, 1.15, 2.02), Vector3(0.99, 0.62, 0.08), IRON.darkened(0.25))
	shape.box(Vector3(0, 0.66, 2.02), Vector3(1.50, 0.22, 0.24), IRON)
	shape.box(Vector3(0, 0.72, -2.02), Vector3(0.42, 0.15, 0.27), IRON)
	for slot in 5:
		shape.box(Vector3(0, 0.94 + slot * 0.105, 2.065), Vector3(0.87, 0.027, 0.014), Color("#859089"))
	shape.box(Vector3(0, 1.10, -0.82), Vector3(1.72, 0.32, 1.50), paint)
	shape.tube(Vector3(0.46, 1.50, 0.59), Vector3(0.46, 2.63, 0.59), 0.066, 0.048, IRON, 6)
	shape.box(Vector3(0.46, 2.65, 0.60), Vector3(0.15, 0.035, 0.21), IRON)
	_cab(shape, paint)
	for side: float in [-1, 1]:
		_wheel(shape, side, -1.02, 0.80, 1.00, 0.46)
		_wheel(shape, side, 1.27, 0.51, 0.89, 0.30)
		shape.box(Vector3(side * 0.95, 1.65, -1.02), Vector3(0.55, 0.15, 1.36), paint)
		shape.box(Vector3(side * 0.95, 1.51, -1.62), Vector3(0.52, 0.29, 0.12), paint)
		shape.lamp_box(Vector3(side * 0.95, 1.59, -1.691), Vector3(0.20, 0.12, 0.03), Color("#a64632"), Shape.Lens.REFLECTOR)
		shape.lamp_box(Vector3(side * 0.39, 1.28, 2.082), Vector3(0.23, 0.16, 0.039), Color("#b3aa87"), Shape.Lens.REFLECTOR)
		shape.box(Vector3(side * 0.87, 0.63, -0.12), Vector3(0.41, 0.11, 0.36), IRON)
		shape.box(Vector3(side * 0.80, 0.89, -0.12), Vector3(0.29, 0.08, 0.27), IRON)
		shape.tube(Vector3(side * 0.65, 2.29, -0.24), Vector3(side * 1.03, 2.36, -0.09), 0.025, 0.025, IRON, 4)
		shape.box(Vector3(side * 1.06, 2.34, -0.09), Vector3(0.17, 0.28, 0.07), IRON)


static func _wheel(shape: Shape, side: float, z: float, radius: float, x: float, width: float) -> void:
	var center := Vector3(side * x, radius, z)
	var half_axle := Vector3.RIGHT * (width * 0.5)
	var tire := Color("#303735")
	shape.tube(center - half_axle, center + half_axle, radius, radius, tire, 14)
	var hub := center + side * half_axle
	shape.tube(hub, hub + Vector3.RIGHT * side * 0.021, radius * 0.59, radius * 0.59, Color("#d4cbae"), 12)
	shape.tube(hub, hub + Vector3.RIGHT * side * 0.046, radius * 0.31, radius * 0.28, Color("#838b81"), 10)
	for i in 12:
		var angle := TAU * i / 12.0
		var rim := Vector3(0, cos(angle), sin(angle))
		var tip := Vector3(0, cos(angle + 0.10), sin(angle + 0.10))
		shape.tube(center - half_axle * 0.82 + rim * (radius - 0.035),
			center + half_axle * 0.83 + tip * (radius - 0.035), 0.035, 0.035, tire.lightened(0.08), 4)


static func _cab(shape: Shape, paint: Color) -> void:
	var sill := Shape.ring(Vector3(0, 1.31, -0.87), Vector2(1.00, 1.05), 4, PI * 0.25)
	var roof := Shape.ring(Vector3(0, 2.73, -0.95), Vector2(0.92, 0.96), 4, PI * 0.25)
	for i in 4:
		var j := (i + 1) % 4
		var outward := ((sill[i] + sill[j]) * 0.5 + Vector3.BACK * 0.87) * Vector3(1, 0, 1)
		var gleam := outward.normalized() * 0.006
		shape.quad(sill[i], sill[j], roof[j], roof[i], CAB_GLASS)
		shape.quad(sill[i].lerp(roof[i], 0.70) + gleam, sill[j].lerp(roof[j], 0.87) + gleam,
			sill[j].lerp(roof[j], 0.94) + gleam, sill[i].lerp(roof[i], 0.82) + gleam,
			CAB_GLASS.lightened(0.27))
		shape.tube(sill[i], roof[i], 0.054, 0.048, IRON, 5)
	shape.box(Vector3(0, 2.77, -0.95), Vector3(1.43, 0.13, 1.51), paint.lightened(0.20))
	shape.box(Vector3(0, 2.85, -0.95), Vector3(1.33, 0.03, 1.42), paint.lightened(0.34))
	shape.tube(Vector3(-0.49, 2.85, -1.30), Vector3(-0.49, 3.02, -1.30), 0.085, 0.062, Color("#e5ad51"), 7)


static func _wheat(shape: Shape, grouped := false) -> void:
	var stalk := Color("#ad8d48")
	# Au loin, un bouquet reprend la place de trois épis, dans la même emprise.
	for n in (22 if grouped else 64):
		var i := n * 3 if grouped else n
		var lane := i % 5
		var x := (lane - 2.0) * 0.223 + 0.085 * sin(i * 2.41)
		var z := (i - 31.5) * 0.155 + 0.13 * cos(i * 3.72)
		var root := Vector3(x, 0.0, z)
		if grouped:
			root *= Vector3(0.60, 1.0, 0.965)
		var middle := root + Vector3(0.05, 0.39, 0.035)
		var lean := 0.10 + 0.05 * sin(i * 0.48)
		var tip := root + Vector3(lean, 0.69 + 0.10 * cos(i * 1.73), 0.09)
		var cross := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		if grouped:
			cross *= 2.5
		shape.face(root - cross * 0.033, root + cross * 0.033, tip, stalk, Vector3(0, 0, 0.09))
		shape.face(middle, middle + cross * 0.145 + Vector3.UP * 0.028, tip, stalk.lightened(0.15),
			Vector3(0.04, 0.06, 0.09))
		var head := tip + Vector3(0.035, 0.095, 0.02)
		var awn := tip + Vector3(0.06, 0.23, 0.031)
		var gold := STRAW.lightened(0.10 * (n % 3))
		for axis: Vector3 in [cross, cross.cross(Vector3.UP)]:
			shape.face(tip, head - axis * 0.090, awn, gold, Vector3(0.09, 0.12, 0.14))
			shape.face(tip, awn, head + axis * 0.090, gold.darkened(0.08), Vector3(0.09, 0.14, 0.12))


static func _lamp(shape: Shape) -> Mesh:
	shape.tube(Vector3.ZERO, Vector3.UP * 0.14, 0.25, 0.20, STONE, 8)
	shape.tube(Vector3.UP * 0.14, Vector3.UP * 0.66, 0.15, 0.102, IRON, 8)
	shape.tube(Vector3.UP * 0.66, Vector3.UP * 3.11, 0.087, 0.045, IRON, 7)
	shape.tube(Vector3.UP * 3.05, Vector3.UP * 3.26, 0.102, 0.168, IRON, 4)
	var glass := Shape.new()
	glass.tube(Vector3.UP * 3.25, Vector3.UP * 3.61, 0.157, 0.234, Color("#e4c691"), 4)
	shape.tube(Vector3.UP * 3.61, Vector3.UP * 3.85, 0.29, 0.028, IRON, 4)
	shape.oval(Vector3.UP * 3.88, Vector3(0.045, 0.069, 0.045), IRON, 5)
	for i in 4:
		var direction := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5))
		shape.tube(Vector3.UP * 3.25 + direction * 0.16, Vector3.UP * 3.62 + direction * 0.24,
			0.019, 0.023, IRON, 4)
	# Corbeille de fleurs suspendue à la lanterne.
	var basket := Vector3(0, 2.12, 0)
	shape.tube(basket, basket + Vector3.UP * 0.23, 0.15, 0.36, Town.CLAY, 8)
	for i in 6:
		var angle := i * TAU / 6
		var ray := Vector3(cos(angle), 0, sin(angle))
		var root := basket + Vector3.UP * 0.22 + ray * 0.26
		Town.sprig(shape, root, angle, 0.78, Town.BLOOMS[i % 4])
		shape.leaf(root, root + ray * 0.22 - Vector3.UP * 0.25, 0.17, LEAVES)
	var result := shape.mesh()
	if not _lamp_paint:
		_lamp_paint = Shape.PAINT.duplicate()
		_lamp_paint.set_shader_parameter("luminous", true)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, glass.mesh().surface_get_arrays(0))
	result.surface_set_material(1, _lamp_paint)
	return result


static func _wall(shape: Shape) -> void:
	shape.box(Vector3.UP * 0.37, Vector3(0.49, 0.74, 3.95), STONE.darkened(0.23))
	for course in 3:
		var joints := [-2.0, -1.28, -0.43, 0.24, 1.18, 2.0] if course % 2 == 0 else [-2.0, -1.61, -0.90, -0.09, 0.63, 1.62, 2.0]
		for i in range(joints.size() - 1):
			var z: float = (joints[i] + joints[i + 1]) * 0.5
			var length: float = joints[i + 1] - joints[i] - 0.045
			var pigment := STONE.lightened(0.04 * ((i + 2 * course) % 4))
			shape.box(Vector3(0.022 * sin(i * 2.6), 0.128 + course * 0.242, z),
				Vector3(0.59 - course * 0.039 + 0.028 * cos(i), 0.224, length), pigment, 0.015 * sin(i))
	for i in 5:
		var root := Vector3(0, 0.72, -1.6 + i * 0.8)
		shape.stone(root, Vector3(0.76, 0.24, 0.91), STONE.lightened(0.14), 0.35 * i)
		if i == 1 or i == 4:
			continue
		for side: int in [-1, 1]:
			var start := root + Vector3(side * 0.21, 0.12, 0)
			var end := start + Vector3(side * 0.21, -0.56, 0.18)
			for j in 5:
				var p := start.lerp(end, 0.20 * j)
				shape.leaf(p, end + Vector3(0, 0, 0.17 * cos(j * PI)), 0.15, LEAVES.lightened(j * 0.05))
			Town.sprig(shape, start, 1.19 * i, 0.90, Town.BLOOMS[(i + 1) % 4])


static func _fountain(shape: Shape) -> void:
	const SIDES := 10
	var lime := STONE.lightened(0.11)
	shape.tube(Vector3.ZERO, Vector3.UP * 0.15, 1.93, 1.93, STONE, SIDES)
	var outside := Shape.ring(Vector3.UP * 0.62, Vector2.ONE * 1.81, SIDES)
	var inside := Shape.ring(Vector3.UP * 0.62, Vector2.ONE * 1.52, SIDES)
	shape.bands(Shape.ring(Vector3.UP * 0.15, Vector2.ONE * 1.74, SIDES), outside, STONE)
	shape.bands(inside, Shape.ring(Vector3.UP * 0.37, Vector2.ONE * 1.49, SIDES), STONE.darkened(0.09))
	for i in SIDES:
		var next := (i + 1) % SIDES
		shape.quad(outside[i], inside[i], inside[next], outside[next], lime)
	shape.tube(Vector3.UP * 0.39, Vector3.UP * 0.42, 1.51, 1.51, Color("#619e9b"), SIDES)
	shape.tube(Vector3.UP * 0.42, Vector3.UP * 0.70, 0.47, 0.34, lime, 8)
	shape.tube(Vector3.UP * 0.70, Vector3.UP * 1.66, 0.27, 0.20, STONE, 8)
	shape.tube(Vector3.UP * 1.64, Vector3.UP * 1.85, 0.32, 0.29, lime, 8)
	shape.oval(Vector3.UP * 2.00, Vector3(0.20, 0.17, 0.20), lime, 8)
	for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var lip := Vector3.UP * 1.43 + direction * 0.40
		shape.tube(Vector3.UP * 1.50 + direction * 0.25, lip, 0.066, 0.048, IRON, 6)
		var previous := lip
		for segment in range(1, 5):
			var t := segment * 0.25
			var point := lip + direction * (0.78 * t) + Vector3.DOWN * (1.01 * t * t)
			shape.tube(previous, point, 0.033, 0.024, Color("#a7cfc2"), 4)
			previous = point


static func _sign(shape: Shape) -> void:
	shape.tube(Vector3.ZERO, Vector3.UP * 2.63, 0.076, 0.051, IRON, 6)
	for i in 2:
		var direction := 1.0 if i == 0 else -1.0
		var p := Vector3(0.44 * direction, 2.4 - 0.37 * i, 0)
		var size_ := Vector3(1.24, 0.28, 0.062)
		shape.box(p, size_, IRON)
		shape.box(p + Vector3.BACK * 0.039, size_ - Vector3(0.07, 0.052, 0.049), Color("#e8dfc7"))
		var tip := p + Vector3(direction * 0.63, 0, 0.047)
		shape.face(tip + Vector3.DOWN * 0.13, tip + Vector3(direction * 0.19, 0, 0), tip + Vector3.UP * 0.13, IRON)
		_letters(shape, "MAIRIE" if i == 0 else "ÉGLISE", p + Vector3.BACK * 0.050)


static func _letters(shape: Shape, title: String, center: Vector3) -> void:
	var label := TextMesh.new()
	label.text = title
	label.font = SIGN_FONT
	label.font_size = 24
	label.pixel_size = 0.0065
	label.depth = 0.0
	label.curve_step = 4.0
	var arrays := label.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		shape.face(center + vertices[indices[i]], center + vertices[indices[i + 1]], center + vertices[indices[i + 2]], IRON)
