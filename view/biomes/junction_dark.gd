extends RefCounted
## Château gothique et cimetière de la branche droite.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Road := preload("res://arcade/road.gd")
const ROCK := Color("#35323e")
const STONE := Color("#3d3748")
const TRIM := Color("#665768")
const ROOF := Color("#261f34")
const RECESS := Color("#1b1524")
const EMBER := Color("#f4324b")
const BARK := Color("#32262c")
const GRAVE := Color("#776885")

static var _night_paint: ShaderMaterial
static var _castle_mesh: Mesh

static func build(grid, center: Vector3) -> Node3D:
	if not _night_paint:
		_night_paint = Shape.PAINT.duplicate()
		# Les panneaux de pierre restent sombres et les vitraux émissifs au soleil.
		_night_paint.set_shader_parameter("luminous", true)
	var root := Node3D.new()
	root.name = "ChâteauSombre"
	root.position = center
	if not _castle_mesh:
		_castle_mesh = _castle()
	root.add_child(_model("Citadelle", _castle_mesh))
	var grounds := Shape.new()
	_cemetery(grounds, grid, center)
	for i in 5:
		var z: float = center.z + [16.0, 27.0, 39.0, 48.0, 11.0][i]
		var x: float = [6.9, 15.0, 13.5, 6.0, 18.5][i]
		var site := _ground(grid, center, z, x)
		_tree(grounds, site, 0.84 + 0.14 * (i % 3), 1.3 + i * 1.91)
	root.add_child(_model("CimetièreEtArbres", grounds.mesh()))
	return root

static func _model(label: String, mesh: Mesh) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.name = label
	model.mesh = mesh
	model.material_override = _night_paint
	model.extra_cull_margin = 64.0
	return model

static func _castle() -> Mesh:
	var body := Shape.new()
	var central := Vector3(1.7, 11.7, -4.1)
	var west := Vector3(-8.8, 7.3, 0.4)
	var east := Vector3(11.25, 8.7, -1.65)
	var gate := Vector3(-1.6, 6.0, 7.0)
	_ledge(body, central, Vector2(9.7, 11.5), 1.42)
	_ledge(body, west, Vector2(5.4, 6.3), 0.1)
	_ledge(body, east, Vector2(6.7, 8.6), 0.74)
	_ledge(body, gate, Vector2(8.5, 6.2), 0.38)
	_tower(body, central, 13.1, 3.0, 7.1)
	_tower(body, west, 11.3, 2.55, 6.3)
	_tower(body, east, 14.0, 2.60, 6.7)
	_gatehouse(body, gate)
	_bridge(body, west + Vector3(1.4, 7.2, 0.45), central + Vector3(-2.1, 3.5, 0.7), 2.25, 5.2)
	_bridge(body, central + Vector3(1.9, 8.0, 0.5), east + Vector3(-1.3, 10.1, 0.7), 2.45, 5.1)
	_bridge(body, gate + Vector3(2.4, 3.6, -0.5), east + Vector3(-1.0, 1.4, 1.3), 1.95, 4.0)
	return body.mesh()

static func _ledge(body: Shape, top: Vector3, radii: Vector2, phase: float) -> void:
	var foot := PackedVector3Array()
	var seam := PackedVector3Array()
	var crest := PackedVector3Array()
	const SIDES := 9
	for i in SIDES:
		var angle := phase + TAU * i / SIDES + 0.16 * sin(i * 2.2)
		var ray := Vector3(cos(angle) * radii.x, 0, sin(angle) * radii.y)
		var width := 0.82 + 0.20 * sin(i * 2.6 + phase)
		foot.append(Vector3(top.x, -3.2, top.z) + ray * width)
		seam.append(top + ray * (width + 0.01 * sin(phase + i)) - Vector3.UP * top.y * (0.47 + 0.14 * cos(i * 2.15)))
		crest.append(top + ray * (0.61 + 0.11 * sin(phase - i * 2.6)) + Vector3.UP * (0.51 * sin(i * 1.83 + phase)))
	for i in SIDES:
		var j := (i + 1) % SIDES
		var vein := ROCK.lerp(Color("#5a4754"), 0.35 + 0.22 * sin(i * 2.05 + phase))
		body.quad(foot[i], foot[j], seam[j], seam[i], vein.darkened(0.13))
		body.face(seam[i], seam[j], crest[j], vein)
		body.face(seam[i], crest[j], crest[i], vein.lightened(0.08))
	body.cap(crest, top, ROCK, true)

static func _tower(body: Shape, base: Vector3, height: float, radius: float, spire: float) -> void:
	var crown := base + Vector3.UP * height
	var shoulders := crown + Vector3.UP * 0.41
	var ribs := Shape.ring(base, Vector2.ONE * radius, 8, PI / 8.0)
	var upper := Shape.ring(crown, Vector2.ONE * radius * 0.89, 8, PI / 8.0)
	body.bands(ribs, upper, STONE)
	for i in 8:
		body.tube(ribs[i], upper[i] + Vector3.UP * 0.25, 0.23, 0.14, TRIM, 5)
	body.tube(crown - Vector3.UP * 0.38, shoulders, radius * 0.88, radius * 1.14, TRIM, 8)
	var eaves := Shape.ring(shoulders, Vector2.ONE * radius * 1.15, 8, PI / 8.0)
	var roofline := shoulders + Vector3(0.17, spire * 0.47, 0.08)
	var roof_middle := Shape.ring(roofline, Vector2.ONE * radius * 0.48, 8, PI / 8.0)
	body.bands(eaves, roof_middle, ROOF)
	body.cap(roof_middle, shoulders + Vector3(0.48, spire, -0.16), ROOF.lightened(0.09), true)
	body.tube(shoulders + Vector3(0.48, spire - 0.13, -0.16), shoulders + Vector3(0.48, spire + 1.08, -0.16), 0.075, 0.021, TRIM, 4)
	for side: int in [1, 2, 3, 5, 6, 7]:
		var j := (side + 1) % ribs.size()
		var face := (ribs[side] + ribs[j]) * 0.5
		var face_normal := face.direction_to(base) * -1.0
		# Le mur s'amincit. Reculer chaque vitrail autant que le panneau de pierre.
		var floors := [height - 3.1] if radius < 1.5 else [4.1, height - 4.0]
		for floor_y: float in floors:
			var window := face + Vector3.UP * floor_y - face_normal * (0.11 * radius * floor_y / height - 0.037)
			_window(body, window, face_normal, minf(0.92, radius * 0.41), minf(2.60, height * 0.26))

static func _gatehouse(body: Shape, base: Vector3) -> void:
	body.box(base + Vector3(0, 3.8, -0.30), Vector3(6.9, 7.6, 5.4), STONE)
	body.box(base + Vector3(0, 7.62, -0.30), Vector3(7.5, 0.48, 5.93), TRIM)
	for x: float in [-3.16, -1.58, 0.0, 1.58, 3.16]:
		body.box(base + Vector3(x, 8.12, 2.38), Vector3(0.86, 0.81, 0.65), STONE.lightened(0.12))
	for x: float in [-3.0, 3.0]:
		var corner := base + Vector3(x, 0, -0.5)
		_tower(body, corner, 6.8, 1.13, 3.65)
		_window(body, base + Vector3(x * 0.73, 4.25, 2.43), Vector3.BACK, 0.73, 2.04)
	var front := base + Vector3(0, 0.10, 2.42)
	_lancet(body, front, Vector3.BACK, 3.1, 4.25, TRIM)
	_lancet(body, front + Vector3(0, 0, 0.032), Vector3.BACK, 2.62, 3.85, RECESS)
	_lancet(body, front + Vector3(0, 0, 0.065), Vector3.BACK, 2.14, 3.45, Color("#732033"))
	for x: float in [-0.66, 0.0, 0.66]:
		body.box(front + Vector3(x, 1.32, 0.09), Vector3(0.12, 2.65, 0.10), RECESS)
	_window(body, base + Vector3(0, 4.85, 2.42), Vector3.BACK, 1.30, 2.25)

static func _window(body: Shape, base: Vector3, normal: Vector3, width: float, height: float) -> void:
	_lancet(body, base - Vector3.UP * 0.07, normal, width * 1.43, height * 1.06, TRIM)
	_lancet(body, base + normal * 0.043, normal, width * 1.13, height, RECESS)
	_lancet(body, base + normal * 0.090 + Vector3.UP * 0.12, normal, width * 0.78, height * 0.88, Color("#b42138"))
	_lancet(body, base + normal * 0.113 + Vector3.UP * 0.24, normal, width * 0.45, height * 0.70, EMBER)
	var bar := Vector3(normal.z, 0, -normal.x) * width * 0.31
	var transom := base + normal * 0.123 + Vector3.UP * height * 0.48
	body.tube(transom - bar, transom + bar, 0.025, 0.025, RECESS, 4)

static func _lancet(body: Shape, base: Vector3, normal: Vector3, width: float, height: float, color: Color) -> void:
	var right := Vector3(normal.z, 0, -normal.x)
	var spring := height * 0.53
	var left_edge := base - right * width * 0.5
	var right_edge := base + right * width * 0.5
	body.quad(left_edge, left_edge + Vector3.UP * spring, right_edge + Vector3.UP * spring, right_edge, color)
	var pivot := base + Vector3.UP * spring
	for side: float in [-1, 1]:
		var previous := pivot + right * width * 0.5 * side
		for sample in range(1, 5):
			var angle := PI / 3.0 * float(sample) / 4.0
			var rise := (height - spring) * sin(angle) / 0.8660254
			var point := pivot + right * (width * (cos(angle) - 0.5) * side) + Vector3.UP * rise
			if side < 0:
				body.face(pivot, previous, point, color)
			else:
				body.face(pivot, point, previous, color)
			previous = point

static func _bridge(body: Shape, from: Vector3, to: Vector3, width: float, arch: float) -> void:
	var across := Vector3(from.z - to.z, 0, to.x - from.x).normalized() * width * 0.5
	const SPANS := 13
	for i in SPANS:
		var fraction := float(i) / SPANS
		var next := float(i + 1) / SPANS
		var a := from.lerp(to, fraction) + Vector3.UP * 0.72 * sin(fraction * PI)
		var b := from.lerp(to, next) + Vector3.UP * 0.72 * sin(next * PI)
		var ha := a - Vector3.UP * (0.66 + arch * (1.0 - pow(sin(fraction * PI), 0.63)))
		var hb := b - Vector3.UP * (0.66 + arch * (1.0 - pow(sin(next * PI), 0.63)))
		body.quad(a - across, a + across, b + across, b - across, STONE)
		body.quad(ha + across, ha - across, hb - across, hb + across, RECESS)
		for side: float in [-1, 1]:
			var rail := side * across
			body.quad(a + rail, ha + rail, hb + rail, b + rail, STONE.lightened(0.04 * (i % 3)))
			var inner := rail * 0.85
			var lip := Vector3.UP * 0.34
			body.quad(ha + rail, ha + rail + lip, hb + rail + lip, hb + rail, TRIM.darkened(0.09))
			body.quad(a + rail, a + rail + lip, b + rail + lip, b + rail, TRIM)
			body.quad(a + inner + lip, b + inner + lip, b + rail + lip, a + rail + lip, TRIM)
			if i % 2 == 0:
				body.box((a + b) * 0.5 + rail + Vector3.UP * 0.53, Vector3(0.36, 0.42, 0.37), TRIM)

static func _ground(grid, center: Vector3, local_z: float, beyond_road: float) -> Vector3:
	var z: float = grid.start - local_z
	var lap := Road.lap_at_z(z)
	var x: float = Road.road_x(z) + Road.junction_offset(z, lap) + grid.run.drivable_half_width + beyond_road
	return Vector3(x - center.x, grid.height(x, z, false) - center.y, local_z - center.z)

static func _cemetery(body: Shape, grid, center: Vector3) -> void:
	var entry := center.z + 45.0
	for row in 4:
		for column in 4:
			var z := entry - row * 3.85 - 0.25 * sin(column * 2.1 + row)
			var gap := 2.8 + column * 2.5 + 0.33 * sin(row * 2.62 + column)
			var base := _ground(grid, center, z, gap)
			var pigment := GRAVE.darkened(0.08 * ((column + row) % 4))
			_grave(body, base, 0.47 + 0.12 * sin(row + column * 2.31), pigment, (row + column) % 3 != 1)
	for i in 9:
		var z := entry + 1.9 - i * 2.2
		var point := _ground(grid, center, z, 1.24)
		body.box(point + Vector3.UP * 0.37, Vector3(0.47, 1.27, 0.54), STONE.lightened(0.10))
		body.stone(point + Vector3.UP * 0.92, Vector3(0.64, 0.48, 0.65), TRIM, i * 1.1)
		if i > 0:
			var previous := _ground(grid, center, z + 2.2, 1.24)
			for height: float in [0.46, 0.78]:
				body.tube(point + Vector3.UP * height, previous + Vector3.UP * height, 0.052, 0.052, RECESS, 4)

static func _grave(body: Shape, base: Vector3, width: float, color: Color, cross: bool) -> void:
	var angle := 0.08 * sin(base.x * 2.3 + base.z)
	body.box(base + Vector3.UP * 0.08, Vector3(width * 2.2, 0.32, 0.78), color.darkened(0.29), angle)
	if cross:
		var tall := 1.33 + 0.33 * sin(base.z * 1.77 + base.x)
		body.box(base + Vector3.UP * tall * 0.50, Vector3(0.17, tall, 0.20), color, angle)
		body.box(base + Vector3.UP * tall * 0.75, Vector3(width * 1.79, 0.17, 0.195), color, angle)
	else:
		body.box(base + Vector3.UP * 0.54, Vector3(width * 1.37, 1.16, 0.25), color, angle)
		_lancet(body, base + Vector3(0, 0.20, 0.129), Vector3.BACK, width * 0.91, 0.74, color.darkened(0.29))

static func _tree(body: Shape, base: Vector3, size: float, yaw: float) -> void:
	var roots := [Vector3(0.04, -0.26, 0), Vector3(-0.15, 1.12, 0.10),
		Vector3(0.42, 2.43, -0.17), Vector3(0.12, 3.48, -0.04), Vector3(-0.31, 4.46, 0.29), Vector3(0.03, 5.20, 0.49)]
	var trunk := PackedVector3Array()
	for point: Vector3 in roots:
		trunk.append(base + point.rotated(Vector3.UP, yaw) * size)
	_taper(body, trunk, PackedFloat32Array([0.49, 0.36, 0.27, 0.19, 0.085, 0.022]), size, BARK)
	for branch in 5:
		var start := trunk[1 + branch % 4]
		var direction := Vector3.RIGHT.rotated(Vector3.UP, yaw + branch * 2.43)
		var length_ := size * (2.65 - branch * 0.23)
		var joint := start + direction * length_ * 0.48 + Vector3.UP * (0.36 * size)
		var elbow := joint + direction.rotated(Vector3.UP, -0.24) * length_ * 0.40 + Vector3.UP * (0.61 * size)
		var tip := elbow + direction * length_ * 0.30 + Vector3.UP * (0.52 * size)
		_taper(body, PackedVector3Array([start, joint, elbow, tip]), PackedFloat32Array([0.15, 0.11, 0.065, 0.014]), size, BARK)
		var fork := joint + direction.rotated(Vector3.UP, 0.42) * length_ * 0.17 + Vector3.UP * (0.97 * size)
		var fork_tip := fork + direction * length_ * 0.38 + Vector3.UP * (0.77 * size)
		_taper(body, PackedVector3Array([joint, fork, fork_tip]), PackedFloat32Array([0.074, 0.047, 0.011]), size, BARK.lightened(0.08))
	body.oval(trunk[1].lerp(trunk[2], 0.3), Vector3(0.42, 0.29, 0.33) * size, BARK, 6, yaw)

static func _taper(body: Shape, points: PackedVector3Array, widths: PackedFloat32Array, size: float, color: Color) -> void:
	for i in range(1, points.size()):
		body.tube(points[i - 1], points[i], widths[i - 1] * size, widths[i] * size, color, 5)
