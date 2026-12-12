extends RefCounted
## Petits refuges et jardins de neige. La position des porches suit les éclairages du parcours.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const SNOW := Color("#edf8fc")
const ICE := Color("#adcce7")
const BARK := Color("#754553")
const WOOD := Color("#bf7150")
const RED := Color("#e33e43")
const MINT := Color("#47baa9")
const HONEY := Color("#ffb545")
const TRIM := [RED, MINT, HONEY]

static func make(key: String) -> ArrayMesh:
	match key:
		"snowChalet0", "snowChalet1", "snowChalet2": return _chalet(int(key.right(1)))
		"snow_rack": return _skis()
		"snow_grass": return _winterberry()
		"snow_rocks": return _drifts()
		"snowPole0": return _marker()
		"snow_bunny": return _snow_bunny()
	return null

static func _winterberry() -> ArrayMesh:
	var m := Shape.new()
	for i in 6:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i)
		var root := ray * i * 0.06
		var fork := root + ray * 0.12 + Vector3.UP * (0.32 + 0.18 * cos(2.1 * i))
		var tip := fork + ray * 0.13 + Vector3.UP * 0.30
		m.tube(root, fork, 0.028, 0.021, BARK, 3, Vector2(0, 0.035))
		m.tube(fork, tip, 0.022, 0.014, WOOD, 3, Vector2(0.035, 0.074))
		for s: float in [-1, 1]:
			var end := fork + ray.cross(Vector3.UP) * s * 0.28 + ray * 0.08 + Vector3.UP * 0.124
			m.leaf(fork, end, 0.126, Color("#367878"), Vector2(0.035, 0.098))
			m.leaf(root, end - Vector3.UP * 0.19, 0.149, Color("#5ba5a0"), Vector2(0, 0.081))
		var berry := Shape.ring(tip, Vector2.ONE * 0.086, 5, i)
		m.cap(berry, tip + Vector3.UP * 0.086, RED.lightened(0.12), true, 0.074)
		m.cap(berry, tip - Vector3.UP * 0.092, RED, false, 0.074)
	return m.mesh()

static func _drifts() -> ArrayMesh:
	var m := Shape.new()
	for i in 4:
		var p := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * i * 0.33
		var h := 1.15 - i * 0.23
		var stone := Color("#476482").lightened(0.087 * i)
		var foot := Shape.ring(p - Vector3.UP * 0.21, Vector2(0.74, 0.63) * h, 6, i)
		var edge := Shape.ring(p + Vector3.UP * h * 0.57, Vector2(0.56, 0.52) * h, 6, i + 0.22)
		var cap := Shape.ring(p + Vector3.UP * h * 0.68, Vector2(0.65, 0.58) * h, 6, i + 0.21)
		var crown := Shape.ring(p + Vector3(0.09, 0.89, 0.0) * h, Vector2(0.48, 0.44) * h, 6, i + 0.34)
		for j in 6:
			var drift := h * 0.133 * sin(i + j * 2.4)
			edge[j].y += drift
			cap[j].y += drift
		m.bands(foot, edge, stone)
		m.bands(edge, cap, ICE)
		m.bands(cap, crown, SNOW)
		m.cap(crown, p + Vector3.UP * h, SNOW, true)
	return m.mesh()

static func _skis() -> ArrayMesh:
	var m := Shape.new()
	for x: float in [-0.92, 0.92]:
		m.tube(Vector3(x, 0, 0.04), Vector3(x, 1.12, 0), 0.14, 0.11, BARK, 6)
		m.stone(Vector3(x, 1.06, 0), Vector3(0.34, 0.21, 0.32), SNOW, x)
	m.box(Vector3(0, 0.85, 0), Vector3(2.16, 0.16, 0.23), WOOD)
	for i in 6:
		var root := Vector3(-0.74 + i * 0.286, 0, 0.39)
		var tip := root + Vector3(0.08 * sin(i * 2.3), 1.62 + 0.12 * floorf(i * 0.5), -0.55)
		var color: Color = TRIM[i / 2]
		var last := root
		var half := Vector3.RIGHT * 0.10
		for point: Vector3 in [root.lerp(tip, 0.64), root.lerp(tip, 0.74), tip, tip + Vector3(0, 0.19, 0.12)]:
			var width := Vector3.RIGHT * (0.093 if point.y < tip.y else 0.118)
			var ink := SNOW if is_equal_approx(last.y, tip.y * 0.64) else color
			m.quad(last - half, point - width, point + width, last + half, ink)
			half = width
			last = point
		m.face(last - half, last + Vector3(0, 0.08, 0.09), last + half, color.lightened(0.16))
		m.box(root.lerp(tip, 0.47) + Vector3.BACK * 0.07, Vector3(0.16, 0.21, 0.14), BARK)
	return m.mesh()

static func _marker() -> ArrayMesh:
	var m := Shape.new()
	var rim := Shape.ring(Vector3.ZERO, Vector2.ONE * 0.15, 6)
	for i in 4:
		var edge := Shape.ring(Vector3.UP * (0.39 + 0.35 * i), Vector2.ONE * (0.14 - 0.013 * i), 6, 0.09 * i)
		m.bands(rim, edge, RED if i % 2 else SNOW)
		rim = edge
	m.stone(Vector3.UP * 1.39, Vector3(0.34, 0.21, 0.31), ICE, 0, SNOW)
	m.lamp_box(Vector3.UP * 1.31, Vector3(0.13, 0.10, 0.21), HONEY, Shape.Lens.REFLECTOR)
	return m.mesh()

static func _snow_bunny() -> ArrayMesh:
	var m := Shape.new()
	m.oval(Vector3.UP * 0.49, Vector3(0.65, 0.77, 0.62), SNOW, 8)
	var head := Vector3(0.05, 1.36, 0.04)
	m.oval(head, Vector3(0.54, 0.46, 0.46), SNOW, 8, 0.53)
	var scarf := Shape.ring(Vector3.UP * 0.969, Vector2(0.56, 0.56), 9)
	var fold := Shape.ring(Vector3.UP * 1.16, Vector2(0.54, 0.53), 9, 0.14)
	m.bands(scarf, fold, RED)
	m.cap(fold, Vector3.UP * 1.16, RED, true)
	m.quad(Vector3(0.12, 1.1, 0.55), Vector3(0.28, 1.1, 0.49),
		Vector3(0.52, 0.51, 0.57), Vector3(0.21, 0.46, 0.65), RED)
	for s: float in [-1, 1]:
		var root := head + Vector3(s * 0.16, 0.27, 0.0)
		var joint := root + Vector3(0.14 * s, 0.42, 0.0)
		var tip := joint + Vector3(s * 0.21, 0.22 + 0.15 * s, 0.0)
		var rim := Shape.ring(joint, Vector2(0.16, 0.111), 6)
		m.bands(Shape.ring(root, Vector2(0.121, 0.09), 6), rim, SNOW)
		m.cap(rim, tip, SNOW, true)
		m.face(root + Vector3(0, 0.10, 0.133), joint + Vector3(0.113, 0, 0.13), joint + Vector3(-0.081, 0.12, 0.101), Color("#fc9493"))
		m.oval(head + Vector3(0.206 * s, 0.023, 0.41), Vector3(0.047, 0.061, 0.041), BARK, 5)
		m.oval(head + Vector3(0.33 * s, -0.054, 0.337), Vector3(0.086, 0.038, 0.041), Color("#ffaca6"), 5)
		m.oval(Vector3(0.47 * s, 0.73, 0.33), Vector3(0.19, 0.21, 0.20), MINT, 6)
	m.tube(head + Vector3(0, 0, 0.41), head + Vector3(-0.032, 0.01, 0.69), 0.088, 0.026, Color("#f7822f"), 6)
	return m.mesh()

static func _chalet(variant: int) -> ArrayMesh:
	var m := Shape.new()
	var trim: Color = TRIM[variant]
	var door := -1.48 if variant == 1 else 1.48
	var rise := 2.15 + 0.24 * variant
	for i in 10:
		m.box(Vector3(0, 0.16 + 0.32 * i, 0), Vector3(5.10 + 0.14 * (i % 2), 0.34, 4.86 + 0.12 * (i % 2)), WOOD.darkened(0.12 * (i % 3)))
	for s: float in [-1, 1]:
		var eave := Vector3(0, 3.2, s * 2.46)
		m.face(eave + Vector3.LEFT * 2.61, eave + Vector3.UP * rise, eave + Vector3.RIGHT * 2.61, BARK)
		var p := Vector3(0, 3.2 + rise, 3.04)
		var back := Vector3.FORWARD * 6.08
		for j in 6:
			var t := (j + 1) / 6.0
			var edge := Vector3(s * 3.09 * t, 3.18 + rise * (1.0 - t) - 0.17 * sin(t * PI), 3.04)
			var glaze := Vector3.UP * 0.28
			m.quad(p, p + back, edge + back, edge, BARK)
			m.quad(p + glaze, p + back + glaze, edge + back + glaze, edge + glaze, SNOW)
			m.quad(p, edge, edge + glaze, p + glaze, ICE)
			m.quad(p + back, edge + back, edge + back + glaze, p + back + glaze, ICE)
			m.tube(p, edge, 0.103, 0.104, trim, 5)
			p = edge
		m.quad(p, p + back, p + back + Vector3.UP * 0.28, p + Vector3.UP * 0.28, ICE)
		for i in 6:
			var q := p + Vector3.FORWARD * (0.42 + i)
			m.stone(q - Vector3.UP * 0.105, Vector3(0.46, 0.47, 1.14), ICE, i, SNOW)
		for z: float in [-1.23, 1.20]:
			m.lamp_box(Vector3(s * 2.63, 1.63, z), Vector3(0.12, 1.03, 1.24), HONEY, Shape.Lens.WINDOW)
	var chimney := Vector3(-1.39, 3.76 + rise * 0.55, -1.35)
	m.box(chimney, Vector3(0.62, 1.91, 0.73), BARK)
	m.stone(chimney + Vector3.UP * 0.85, Vector3(1.02, 0.39, 1.00), ICE, 0.42, SNOW)
	m.box(Vector3(door, 1.02, 2.51), Vector3(1.12, 2.04, 0.15), trim)
	m.lamp_box(Vector3(door, 1.59, 2.61), Vector3(0.57, 0.58, 0.073), HONEY, Shape.Lens.WINDOW)
	for spot: Vector3 in [Vector3(-0.73 * door, 1.63, 2.51), Vector3(0, 3.83, 2.52)]:
		m.lamp_box(spot, Vector3(1.14, 1.02, 0.14), HONEY, Shape.Lens.WINDOW)
		for sign_: float in [-1, 1]:
			m.box(spot + Vector3(0.765 * sign_, 0, 0), Vector3(0.33, 1.1, 0.16), trim, 0.12 * sign_)
		m.stone(spot + Vector3(0, -0.61, 0.08), Vector3(2.04, 0.22, 0.51), ICE, 0, SNOW)
	for i in 9:
		var t := i / 8.0
		var bulb := Vector3(4.8 * (t - 0.5), 3.43 - 0.70 * sin(t * PI), 2.81)
		m.lamp_box(bulb, Vector3.ONE * 0.14, TRIM[i % 3])
		if i > 0:
			m.tube(bulb, Vector3(bulb.x - 0.6, 3.43 - 0.70 * sin((t - 0.125) * PI), 2.81), 0.022, 0.022, BARK, 3)
	return m.mesh()
