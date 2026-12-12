extends RefCounted
## Plantations, fleurs et étals des places. Les racines, le feuillage et les
## ornements sont intégrés au maillage du mobilier qui les porte.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const BARK := Color("#755043")
const CLAY := Color("#c36a49")
const BLOOMS := [Color("#ff7468"), Color("#ffce51"), Color("#ffeac8"), Color("#e55679")]


static func make(key: String) -> ArrayMesh:
	var m := Shape.new()
	match key:
		"street_tree": tree(m, true, true)
		"village_garden": planter(m, 1.33, 0.53, 0.32)
		"market_kiosk": _kiosk(m)
		_: return null
	return m.mesh()


static func tree(m: Shape, village: bool, blossom: bool) -> void:
	var size := 0.64 if village else 1.0
	var soil := 0.43 if village else 0.21
	_bed(m, 0.78 if village else 0.93, 0.72, soil, CLAY if village else Color("#92a1a0"))
	var foot := Vector3.UP * soil
	var bend := foot + Vector3(-0.15, 1.08, 0.03) * size
	var fork := foot + Vector3(0.09, 2.06, -0.07) * size
	var previous := Shape.ring(foot, Vector2.ONE * (0.32 * size), 7)
	for p: Vector3 in [foot.lerp(bend, 0.24), bend, fork]:
		var radius := size * (0.22 - 0.043 * (p.y - soil) / size)
		var rim := Shape.ring(p, Vector2.ONE * radius, 7, p.y * 0.12)
		m.bands(previous, rim, BARK)
		previous = rim
	var bottom := Color("#b74564") if blossom else Color("#226561")
	var middle := Color("#f27f94") if blossom else Color("#559e64")
	var top := Color("#ffbca8") if blossom else Color("#a8cc54")
	# La cime s'ouvre en éventail sur la place. Les branches basses d'un
	# cerisier ploient, celles du tilleul remontent vers le sommet.
	for i in 6:
		var angle := 2.4 * i + 0.22
		var ray := Vector3(cos(angle), 0, sin(angle))
		var reach := 1.0 - 0.17 * i
		if village:
			reach *= 0.74 + 0.23 * sin(4.6 * i)
		var y := 2.72 + (0.31 if blossom and not village else 0.47) * i
		var center := foot + (ray * Vector3(1.02, 0, 0.77) * reach + Vector3.UP * y) * size
		var root := bend.lerp(fork, 0.54 + 0.095 * i)
		var joint := root.lerp(center, 0.48) + (ray * 0.20 - Vector3.UP * 0.11) * size
		m.tube(root, joint, 0.114 * size, 0.084 * size, BARK, 5)
		m.tube(joint, center, 0.089 * size, 0.05 * size, BARK.lightened(0.10), 5)
		var pigment := bottom.lerp(middle, 0.37 + 0.13 * i)
		var radii := Vector3(0.92 + 0.08 * (i % 3), 0.68 if blossom else 1.08, 0.85) * size
		if village:
			radii *= Vector3(0.92, 1.39, 0.94)
		_spray(m, center, radii, pigment, top, angle)
		if i % 2 == 0:
			var offset := ray.rotated(Vector3.UP, 0.89) * 0.80 - Vector3.UP * 0.34
			_spray(m, center + offset * radii, radii * 0.56, pigment, top, angle + 1.3)
	for i in 8:
		var a := i * TAU / 8.0
		var root := foot + Vector3(cos(a), 0, sin(a)) * 0.40
		sprig(m, root, a, 0.84, BLOOMS[i % 4])


static func _spray(m: Shape, center: Vector3, radii: Vector3, tone: Color, sun: Color, phase: float) -> void:
	var rim := PackedVector3Array()
	var colors := [tone.darkened(0.23), tone, tone.lerp(sun, 0.32)]
	for level in 3:
		var height := -0.55 + 0.56 * level
		var next := PackedVector3Array()
		for i in 8:
			var a := phase + TAU * i / 8.0 + 0.23 * (level % 2)
			var r := (1.0 if level == 1 else 0.74) * (1.0 + 0.14 * sin(phase + 2.7 * i))
			var point := Vector3(cos(a) * r, height + 0.15 * cos(2.4 * i + phase), sin(a) * r)
			next.append(center + point * radii)
		if level == 0:
			m.cap(next, center - Vector3.UP * radii.y * 0.86, colors[level], false, 0.025)
		else:
			m.bands(rim, next, colors[level], Vector2(0.025 * level, 0.025 * (level + 1)))
		rim = next
	m.cap(rim, center + Vector3(0.24, 1, -0.14) * radii, tone.lerp(sun, 0.69), true, 0.11)
	for i in range(0, 8, 2):
		var ray := (rim[i] - center).normalized()
		var tangent := ray.cross(Vector3.UP)
		for edge: int in [-1, 1]:
			var tip := rim[i] + (ray * 0.40 + edge * tangent * 0.24 - Vector3.UP * 0.24) * radii
			m.leaf(rim[i], tip, 0.15 * radii.x, sun if edge < 0 else tone, Vector2(0.075, 0.15))


static func _bed(m: Shape, width: float, depth: float, height: float, clay: Color) -> void:
	var bottom := Shape.ring(Vector3.ZERO, Vector2(width, depth) * 0.77, 10)
	var lip := Shape.ring(Vector3.UP * height * 0.75, Vector2(width, depth), 10)
	var rim := Shape.ring(Vector3.UP * height, Vector2(width, depth) * 0.96, 10)
	m.bands(bottom, lip, clay)
	m.bands(lip, rim, clay.lightened(0.25))
	m.cap(rim, Vector3.UP * height, BARK.darkened(0.30), true)


static func planter(m: Shape, width: float, depth: float, height: float) -> void:
	_bed(m, width, depth, height, CLAY)
	for i in 8:
		var root := Vector3((i - 3.5) * 0.21 * width, height, depth * 0.39 * sin(i * 2.4))
		sprig(m, root, i * 2.4, 1.0 + 0.22 * sin(i * 3.7), BLOOMS[(i + 1) % 4])


static func sprig(m: Shape, root: Vector3, angle: float, size: float, color: Color) -> void:
	var ray := Vector3(cos(angle), 0, sin(angle))
	var green := Color("#438557")
	for i in 4:
		var tip := root + (ray.rotated(Vector3.UP, 1.65 * i) * 0.33 + Vector3.UP * (0.17 + 0.08 * (i % 2))) * size
		m.leaf(root, tip, 0.15 * size, green.lightened(0.08 * i), Vector2(0, 0.055))
	var center := root + (Vector3.UP * 0.40 + ray * 0.16) * size
	m.tube(root, center, 0.022 * size, 0.013 * size, green, 3, Vector2(0, 0.065))
	# Les pétales et le cœur suivent exactement la pointe de la tige.
	for i in 5:
		var p := ray.rotated(Vector3.UP, i * TAU / 5.0)
		var offset := p.cross(Vector3.UP) * (size * 0.089)
		var end := center + (p * 0.14 + Vector3.UP * (0.057 - 0.06 * p.dot(ray))) * size
		m.face(center, end - offset, end + offset, color.lightened(0.07 * (i % 3)), Vector3(0.065, 0.08, 0.08))
	m.tube(center, center + Vector3.UP * 0.064 * size, size * 0.055, size * 0.037,
		Color("#ffb639"), 5, Vector2(0.065, 0.065))


static func _kiosk(m: Shape) -> void:
	var teal := Color("#207773")
	var coral := Color("#ed6150")
	var shade := Vector3(0, 2.20, -0.22)
	var countertop := Vector3(0, 1.0, -0.1)
	m.box(Vector3(0, 0.49, -0.13), Vector3(2.42, 0.98, 1.66), teal)
	m.box(countertop, Vector3(2.64, 0.16, 1.90), Color("#e6b778"))
	for x: float in [-0.79, 0.79]:
		for z: float in [-0.83, 0.39]:
			m.tube(Vector3(x, 1.07, z), Vector3(x, 2.63, z), 0.061, 0.048, BARK)
	m.lamp_box(Vector3(0, 2.08, 0.45), Vector3(1.68, 0.12, 0.10), Color("#ffe8b6"))
	var rim := Shape.ring(shade, Vector2(1.40, 1.27), 12)
	var shoulder := Shape.ring(shade + Vector3.UP * 0.39, Vector2(1.11, 0.98), 12)
	for i in 12:
		var j := (i + 1) % 12
		var cloth := coral if i % 2 else Color("#ffedc4")
		var low := (rim[i] + rim[j]) * 0.5 - Vector3.UP * 0.22
		m.face(shoulder[i], shoulder[j], shade + Vector3.UP * 0.93, cloth)
		m.quad(rim[i], rim[j], shoulder[j], shoulder[i], cloth.darkened(0.065))
		m.face(rim[j], rim[i], low, cloth.darkened(0.12), Vector3(0, 0, 0.09))
	m.tube(shade + Vector3.UP * 0.89, shade + Vector3.UP * 1.59, 0.038, 0.023, BARK, 5)
	m.face(Vector3(0, 3.78, -0.22), Vector3(0.85, 3.62, -0.14), Vector3(0, 3.36, -0.22),
		coral, Vector3(0, 0.18, 0))
	for i in 7:
		var base := Vector3((i - 3) * 0.29, 1.08, 0.57 - 0.25 * (i % 2))
		sprig(m, base, 1.61 * i, 1.08 + 0.18 * (i % 3), BLOOMS[i % 4])


# Stores festonnés. La largeur et la saillie sont en unités de la façade,
# le tombé en mètres (les lots de ville sont étirés uniquement en XZ).
static func awning(m: Shape, top: Vector3, outward: Vector3, width: float, reach: float, cloth: Color) -> void:
	var across := outward.cross(Vector3.UP)
	var span := across * width / 9.0
	for i in 9:
		var color := cloth if i % 2 == 0 else Color("#ffebc1")
		var seam := top + span * (i - 4.5)
		var knee := seam + outward * reach * 0.62 - Vector3.UP * 0.17
		var rim := seam + outward * reach - Vector3.UP * 0.46
		var edge := rim - Vector3.UP * 0.15
		m.quad(seam, seam + span, knee + span, knee, color)
		m.quad(knee, knee + span, rim + span, rim, color.darkened(0.06))
		m.quad(rim, rim + span, edge + span, edge, color.darkened(0.11))
		m.face(edge, edge + span, edge + span * 0.50 - Vector3.UP * 0.14,
			color.darkened(0.11), Vector3(0, 0, 0.055))
