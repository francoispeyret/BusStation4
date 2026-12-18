extends RefCounted
## Petits massifs. Un même poids de vent relie la tige aux pétales et aux épis.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const GRASS_UV := 5.0
const GREEN := Color("#6ca746")
const STRAW := Color("#ffca4f")
const PETALS := [Color("#ff5345"), Color("#fff3c1"), Color("#ffa12d")]
const HEATHER := [Color("#ec7eb1"), Color("#a674e2"), Color("#ffc6d9")]
const COAST := [Color("#fc785e"), Color("#fff5cf"), Color("#ee9daf")]

static func bouquet(m: Shape, center: Vector3, radius: float, color: Color, sway: float) -> void:
	var weights := Vector3.ONE * sway
	var middle := center + Vector3.UP * radius * 0.41
	for i in 5:
		var angle := TAU * i / 5
		var ray := Vector3(cos(angle), 0, sin(angle))
		var across := ray.cross(Vector3.UP) * radius * 0.41
		var lobe := center + (ray * 0.78 + Vector3.UP * (0.32 + 0.20 * sin(i * 1.8))) * radius
		var tip := lobe + ray * radius * 0.33 + Vector3.UP * radius * 0.18
		m.face(center, lobe - across, lobe + across, color, weights)
		m.face(lobe - across, tip, lobe + across, color.lightened(0.19), weights)
		m.face(center + ray * radius * 0.48 - across * 0.72, center + ray * radius * 0.48 + across * 0.72,
			middle, STRAW, weights)

static func grass(biome: String) -> ArrayMesh:
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	blades.set_material(Shape.PAINT)
	var palette: Array = Terrain.PIGMENTS[biome]
	var base: Color = palette[0]
	var sway := 0.0
	# Deux petites touffes inégales. Seules les pointes prennent le vent.
	for i in 9:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var root := Vector3(-0.15, 0, 0) if i < 6 else Vector3(0.20, 0, 0.08)
		root += ray * (0.024 + 0.013 * (i % 3))
		var height := (0.225 if i < 6 else 0.16) + 0.046 * sin(i * 1.65)
		var tip := root + Vector3.UP * height + ray * (0.057 + 0.024 * (i % 3))
		var across := ray.cross(Vector3.UP) * (0.019 + 0.004 * (i % 2))
		# La touffe prend la lumière du talus, même sur les brins presque verticaux.
		blades.set_normal((Vector3.UP + ray * 0.28).normalized())
		blades.set_color(base.lerp(palette[1], 0.48))
		blades.set_uv(Vector2(0, GRASS_UV))
		blades.add_vertex(root + across)
		blades.add_vertex(root - across)
		blades.set_color(base.lerp(palette[2], 0.34 + 0.18 * cos(i)))
		blades.set_uv(Vector2(height * 0.12, GRASS_UV))
		blades.add_vertex(tip)
		sway = maxf(sway, height * 0.12)
	var mesh := blades.commit()
	mesh.set_meta(&"wind_reach", sway)
	return mesh

static func patch(kind: String) -> ArrayMesh:
	var m := Shape.new()
	var grain := kind == "meadow_wheat"
	var coast := kind == "sea_pink"
	var violet := kind == "heather"
	var height := 1.18 if grain else (0.61 if coast else 0.87)
	var stems := Color("#bb9b36") if grain else (Color("#318778") if coast else GREEN)
	var flowers := COAST if coast else (HEATHER if violet else PETALS)
	# Un tapis de feuilles relie les tiges à la pente.
	for i in 12:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var root := ray * (0.18 + 0.045 * (i % 3)) + Vector3.DOWN * 0.10
		var point := root + ray * (0.36 + 0.12 * sin(i)) + Vector3.UP * (0.40 + 0.13 * cos(i * 2.4))
		m.leaf(root, point, 0.13, stems.lerp(Color("#196e57"), 0.12 * (i % 4)), Vector2(0, 0.07))
	for i in (11 if grain else 8):
		var angle := i * 2.4
		var ray := Vector3(cos(angle), 0, sin(angle))
		var root := ray * (0.036 + 0.054 * i) - Vector3.UP * 0.04
		var high := height * (1.0 - 0.045 * i + 0.14 * sin(i * 4.0))
		var knot := root + ray * 0.064 + Vector3.UP * high * 0.47
		var tip := root + ray * (0.14 + 0.026 * (i % 3)) + Vector3.UP * high
		var axis := (tip - knot).normalized()
		var tint := stems.lightened(0.08 * (i % 3))
		for s: float in [-1, 1]:
			var blade := knot + ray * 0.25 + ray.cross(Vector3.UP) * s * 0.17
			m.leaf(root, blade - Vector3.UP * (0.11 * s), 0.064 if grain else 0.125, tint, Vector2(0, 0.09))
		m.tube(root, knot, 0.025, 0.018, stems.darkened(0.20), 3, Vector2(0, 0.05))
		m.tube(knot, tip, 0.018, 0.014, tint, 3, Vector2(0.05, 0.13))
		if grain or violet:
			var ink: Color = STRAW if grain else flowers[i % 3]
			for j in 3:
				var p := tip + axis * (0.091 * j)
				var direction := ray.rotated(Vector3.UP, j * 2.4)
				for s: float in [-1, 1]:
					m.leaf(p - axis * 0.035, p + direction * s * 0.092 + axis * 0.15,
						0.054 if grain else 0.083, ink.lightened(0.15 * j), Vector2(0.13, 0.13))
		else:
			bouquet(m, tip, 0.211 - 0.019 * (i % 3), flowers[i % 3], 0.13)
	return m.mesh()

static func fern() -> ArrayMesh:
	var m := Shape.new()
	for frond in 8:
		var angle := frond * 2.4
		var ray := Vector3(cos(angle), 0, sin(angle))
		var cross := ray.cross(Vector3.UP)
		var prev := Vector3.ZERO
		var color := Color("#27886c").lerp(Color("#b2cf45"), float(frond % 4) * 0.28)
		for j in range(1, 6):
			var t := j * 0.2
			var point := ray * (t * (0.71 + 0.09 * (frond % 3))) + Vector3.UP * (0.28 * t + sin(t * PI) * (0.51 + 0.052 * frond))
			var flex := Vector2(0.12 * (t - 0.2), 0.12 * t)
			var edge := point + cross * 0.058
			m.face(prev, edge, point - cross * 0.058, color, Vector3(flex.x, flex.y, flex.y))
			for side: float in [-1, 1]:
				var tip := point + cross * side * (0.24 * sin(t * PI) + 0.05) + ray * 0.22 - Vector3.UP * 0.078
				m.leaf(prev.lerp(point, 0.55), tip, 0.13 * (1.12 - 0.71 * t),
					color.lightened(0.12 * t), Vector2(flex.x + 0.013, flex.y + 0.04))
			prev = point
	return m.mesh()

static func cap(m: Shape, root: Vector3, h: float, spin: float) -> void:
	var ray := Vector3(cos(spin), 0, sin(spin))
	var center := root + (Vector3.UP + ray * 0.16) * h
	var w := h * 0.60
	var cream := Color("#ffdeaa")
	var cap_color := Color("#e73a39") if h > 0.41 else Color("#ff8537")
	var foot := Shape.ring(root, Vector2.ONE * w * 0.49, 5, spin)
	var neck := Shape.ring(center, Vector2.ONE * w * 0.27, 5, spin + 0.24)
	m.bands(foot, neck, cream)
	var rim := Shape.ring(center, Vector2(w, w * 0.93), 8, spin)
	var crown := Shape.ring(center + Vector3.UP * w * 0.47 + ray * w * 0.12, Vector2.ONE * w * 0.72, 8, spin + 0.15)
	for i in rim.size():
		rim[i].y += sin(i * 2.4) * w * 0.081
	m.cap(rim, center - Vector3.UP * w * 0.18, cream, false)
	m.bands(rim, crown, cap_color)
	var top := center + Vector3.UP * w * 0.82
	m.cap(crown, top, cap_color.lightened(0.12), true)
	for i in [0, 3, 5]:
		var a: Vector3 = crown[i]
		var b: Vector3 = crown[i + 1]
		var c: Vector3 = (a + b + top) / 3.0 + Vector3.UP * w * 0.018
		m.face(c.lerp(a, 0.44), c.lerp(b, 0.44), c.lerp(top, 0.36), Color("#fff1da"))

static func mushrooms() -> ArrayMesh:
	var m := Shape.new()
	for i in 5:
		var angle := i * 2.4
		var ray := Vector3(cos(angle), 0, sin(angle))
		var root := ray * (0.14 + i * 0.099)
		cap(m, root, 0.65 - 0.088 * i, angle)
		m.leaf(root, root + ray * 0.35 + Vector3.UP * 0.29, 0.13, GREEN, Vector2(0, 0.072))
	return m.mesh()

# Trois masses feuillues reliées par un couvert de feuilles larges.
static func bramble(forest: bool) -> ArrayMesh:
	var m := Shape.new()
	var deep := Color("#21675d") if forest else Color("#528544")
	var light := Color("#7dbf66") if forest else Color("#b4ce4b")
	for i in 3:
		var root := Vector3((i - 1) * 0.79, -0.12, 0.21 * sin(i * 2.0))
		var h := 1.21 - 0.33 * absf(i - 1) + i * 0.064
		var wide := Vector2(0.92, 0.75) * h
		var base := Shape.ring(root, wide * 0.68, 7, i)
		var mid := Shape.ring(root + Vector3.UP * h * 0.56, wide, 7, i + 0.18)
		var crown := Shape.ring(root + Vector3.UP * h * 0.87, wide * 0.69, 7, i + 0.43)
		for j in 7:
			crown[j].y += h * 0.16 * sin(j * 2.4 + i)
			mid[j].y += h * 0.12 * cos(j * 1.41 + i)
		m.bands(base, mid, deep, Vector2(0, 0.037))
		m.bands(mid, crown, deep.lerp(light, 0.46 + i * 0.11), Vector2(0.037, 0.088))
		m.cap(crown, root + Vector3(0.08, h * 1.09, 0.12), light, true, 0.12)
		for j in 7:
			var ray := (crown[j] - root).normalized()
			m.leaf(crown[j], crown[j] + ray * 0.35, 0.18, light.lightened(0.12), Vector2(0.088, 0.15))
			if j % 3 == 0:
				bouquet(m, crown[j], 0.22, HEATHER[i] if forest else PETALS[i], 0.088)
	return m.mesh()
