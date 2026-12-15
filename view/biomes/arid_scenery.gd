extends RefCounted
## Plantes grasses, mesas érodées et vestiges de grès. Un seul maillage par motif.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const CORAL := Color("#eb5069")
const HONEY := Color("#ffb63d")
const JADE := Color("#348979")
const AGAVE := Color("#4c9990")
const TURQUOISE := Color("#32868a")

static func make(key: String) -> ArrayMesh:
	match key:
		"cactus0", "cactus1", "cactus2": return _cactus(int(key.right(1)))
		"wind_arch": return _wind_arch()
		"mesa_mushroom": return _mushroom()
		"mesa_scrub": return _rosette(true)
		"dune_grass": return _rosette(false)
		"oasis_reeds": return _papyrus()
		"sandstone_scree": return _scree()
		"mesa_hoodoo", "mesa_hoodoo_alt": return _hoodoos(key.ends_with("_alt"))
		"sandstoneButte0", "sandstoneButte1", "sandstoneButte2": return _butte(int(key.right(1)))
		"desert_ruin": return _arch()
		"desert_jars": return _jars()
		"pyramid0": return _temple()
	return null

static func _ray(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))

# Pétales en coupe. Le cœur suit le même mouvement que la tige.
static func _flower(m: Shape, base: Vector3, size: float, color: Color, flex := 0.0) -> void:
	var center := base + Vector3.UP * size * 0.34
	for i in 5:
		var ray := _ray(i * TAU / 5.0 + base.x)
		var edge := base + (ray * 0.58 + Vector3.UP * 0.38) * size
		var side := ray.cross(Vector3.UP) * size * 0.47
		var tip := base + (ray * 0.92 + Vector3.UP * (0.89 + 0.2 * (i % 2))) * size
		var lip := side * 0.73
		m.face(base, edge - side, edge + side, color, Vector3.ONE * flex)
		m.face(edge - side, tip - lip, edge + side, color.lightened(0.09), Vector3.ONE * flex)
		m.face(edge + side, tip - lip, tip + lip, color.lightened(0.17), Vector3.ONE * flex)
	var rim := Shape.ring(center, Vector2.ONE * size * 0.43, 5)
	m.cap(rim, center + Vector3.UP * size * 0.36, HONEY, true, flex)
	m.cap(rim, base, HONEY.darkened(0.20), false, flex)

# Chaque nœud donne le centre et la largeur d'une section du bras ou de la raquette.
static func _stem(m: Shape, nodes: Array[Vector4], skin: Color, petal: Color, depth := 1.0, yaw := 0.0) -> void:
	var last := PackedVector3Array()
	var center := Vector3.ZERO
	for j in nodes.size():
		var node := nodes[j]
		center = Vector3(node.x, node.y, node.z)
		var ring := PackedVector3Array()
		for i in 10:
			var ray := _ray(i * TAU / 10 + 0.24) * Vector3(1.0, 0.0, depth)
			ring.append(center + ray.rotated(Vector3.UP, yaw) * node.w * (1.0 if i % 2 else 0.88))
		if j > 0:
			var paint := skin.lightened(0.18 * float(j) / nodes.size())
			for i in 10:
				var k := (i + 1) % 10
				var shade := paint if i % 2 else paint.darkened(0.19)
				m.quad(last[i], last[k], ring[k], ring[i], shade)
				if i % 2 and node.w > 0.25 and center.y > 0.5:
					var seam := ring[i].lerp(last[i], 0.38)
					var across := (ring[k] - ring[i]).normalized() * 0.036
					var spike := seam + (ring[i] - center).normalized() * 0.070 + Vector3.UP * 0.075
					m.face(seam - across, seam + across, spike, Color("#ffdda1"))
		last = ring
	var crest := center + Vector3.UP * nodes[-1].w * 0.57
	m.cap(last, crest, skin.lightened(0.26), true)
	_flower(m, crest - Vector3.UP * 0.034, 0.14 + nodes.back().w * 0.7, petal)

static func _cactus(kind: int) -> ArrayMesh:
	var m := Shape.new()
	match kind:
		0: # Saguaro, avec deux coudes à des hauteurs différentes.
			_stem(m, [Vector4(0, -0.32, 0, 0.32), Vector4(0.14, 1.38, 0, 0.39),
				Vector4(-0.02, 3.14, 0, 0.42), Vector4(-0.08, 3.99, 0, 0.33),
				Vector4(-0.06, 4.12, 0, 0.21)], JADE, CORAL)
			_stem(m, [Vector4(0.03, 1.17, 0, 0.21), Vector4(-0.53, 1.46, 0.08, 0.43),
				Vector4(-0.92, 1.88, 0.17, 0.31), Vector4(-1.03, 2.92, 0.18, 0.27),
				Vector4(-1.02, 3.10, 0.17, 0.16)], JADE, CORAL)
			_stem(m, [Vector4(0.12, 1.85, 0, 0.23), Vector4(0.63, 2.16, -0.16, 0.36),
				Vector4(0.83, 2.48, -0.20, 0.27), Vector4(0.92, 3.46, -0.24, 0.16)], JADE, HONEY)
		1: # Oponce aux raquettes aplaties.
			var sage := Color("#669e55")
			_stem(m, [Vector4(0, -0.19, 0, 0.22), Vector4(0.07, 0.79, 0, 0.57),
				Vector4(0.04, 1.17, 0, 0.48), Vector4(0.04, 1.36, 0, 0.24)], sage, HONEY, 0.48)
			for s: float in [-1, 1]:
				var top := 1.97 + s * 0.31
				_stem(m, [Vector4(s * 0.20, 0.72, 0, 0.17), Vector4(s * 0.78, top - 0.50, 0, 0.48),
					Vector4(s * 0.90, top - 0.15, 0, 0.37), Vector4(s * 0.91, top, 0, 0.17)],
					sage.lightened(0.06), CORAL, 0.52, s * 0.32)
			_stem(m, [Vector4(-0.65, 1.48, 0, 0.11), Vector4(-0.43, 2.21, 0.07, 0.41),
				Vector4(-0.37, 2.50, 0.13, 0.34), Vector4(-0.35, 2.64, 0.15, 0.16)], sage, CORAL, 0.54, -0.6)
		2: # Bouquet de cierges turquoise.
			for i in 4:
				var ray := _ray(i * 2.4)
				var h := 3.24 - i * 0.54
				var tip := ray * (0.22 + 0.26 * i)
				_stem(m, [Vector4(0, -0.3, 0, 0.21), Vector4(tip.x * 0.71, h * 0.48, tip.z * 0.71, 0.35),
					Vector4(tip.x, h - 0.18, tip.z, 0.30), Vector4(tip.x, h, tip.z, 0.15)],
					Color("#2d8388").lerp(JADE, i * 0.3), HONEY if i % 2 else CORAL)
	_blades(m, Vector3(0.04, 0.0, 0.28), 0.46, 8, AGAVE)
	return m.mesh()

# Le pli médian remonte. Les deux bords se recourbent vers le sable.
static func _blades(m: Shape, root: Vector3, radius: float, count: int, color: Color) -> void:
	for i in count:
		var t := float(i) / count
		var ray := _ray(i * 2.4)
		var width := ray.cross(Vector3.UP) * radius * (0.105 + 0.092 * t)
		var length_ := radius * (1.32 - 0.96 * t + 0.09 * sin(7.7 * i))
		var middle := root + ray * radius * (0.10 + 0.27 * t) + Vector3.UP * (length_ * 0.54)
		var bend := root + ray * radius * (0.14 + 0.65 * t) + Vector3.UP * (length_ * 0.84 + radius * t * 0.21)
		var tip := root + ray * radius * (0.22 + 0.91 * t) + Vector3.UP * length_
		var spine := middle + Vector3.UP * radius * 0.115 - ray * radius * 0.09
		var fold := bend + Vector3.UP * radius * 0.058 - ray * radius * 0.04
		var paint := color.lerp(Color("#bfd36f"), 0.14 * (i % 4))
		for s: float in [-1, 1]:
			var edge := middle + width * s
			var lip := bend + width * s * 0.74
			var tint := paint if s > 0 else paint.darkened(0.16)
			m.face(root, edge, spine, tint.darkened(0.12), Vector3(0.0, 0.035, 0.035))
			m.face(spine, edge, lip, tint, Vector3(0.035, 0.035, 0.064))
			m.face(spine, lip, fold, tint, Vector3(0.035, 0.064, 0.064))
			m.face(fold, lip, tip, tint.lightened(0.08), Vector3(0.064, 0.064, 0.09))

static func _rosette(agave: bool) -> ArrayMesh:
	var m := Shape.new()
	var root := Vector3.DOWN * 0.07
	var green := AGAVE if agave else Color("#829655")
	_blades(m, root, 0.64, 15, green)
	if agave:
		_blades(m, Vector3(0.41, -0.06, 0.31), 0.28, 8, JADE)
	var height := 1.13 if agave else 1.46
	var tip := root + Vector3(0.19, height, -0.09)
	m.tube(root, tip, 0.043, 0.020, green, 4, Vector2(0, 0.14))
	for i in 4:
		var t := 1.0 - i * 0.088
		var point := root.lerp(tip, t)
		var flower := point + _ray(i * 2.4) * 0.052 * i
		if i > 0:
			m.tube(point, flower, 0.021, 0.012, green, 3, Vector2.ONE * t * 0.14)
		_flower(m, flower, 0.13 + i * 0.016, Color("#f46f46") if agave else Color("#fff1ac"), t * 0.14)
	return m.mesh()

static func _papyrus() -> ArrayMesh:
	var m := Shape.new()
	var green := Color("#4e9864")
	_blades(m, Vector3.ZERO, 0.58, 9, green)
	for i in 5:
		var ray := _ray(2.4 * i)
		var root := ray * (i * 0.046)
		var top := root + ray * (0.09 + i * 0.06) + Vector3.UP * (1.70 - i * 0.19)
		m.tube(root, top, 0.041, 0.024, green, 4, Vector2(0, 0.16))
		for j in 8:
			var edge := top + _ray(j * TAU / 8 + i) * (0.31 + (j % 3) * 0.04)
			m.leaf(top, edge - Vector3.UP * (0.13 + 0.12 * (j % 2)), 0.112,
				Color("#9cbf4f").lerp(green, (j % 3) * 0.22), Vector2(0.16, 0.22))
		_flower(m, top, 0.093, HONEY, 0.16)
	return m.mesh()

const SANDSTONE := [Color("#97435a"), Color("#c45951"), Color("#ed8055"), Color("#ffc17c"),
	Color("#b44c49"), Color("#e66c48"), Color("#ffb569"), Color("#ffe299")]
# Profil des corniches, du bas vers le haut. Les cotes sont relatives à la formation.
const CHIMNEY := [Vector2(0, 1.16), Vector2(0.17, 0.79), Vector2(0.28, 0.62),
	Vector2(0.32, 0.69), Vector2(0.39, 0.62), Vector2(0.72, 0.44),
	Vector2(0.82, 0.91), Vector2(0.94, 1.0), Vector2(0.99, 0.68)]
const PLATEAU := [Vector2(0, 1.19), Vector2(0.25, 0.88), Vector2(0.49, 0.65),
	Vector2(0.55, 0.68), Vector2(0.59, 0.74), Vector2(0.63, 0.66),
	Vector2(0.87, 0.61), Vector2(0.95, 0.64), Vector2(1.0, 0.49)]

# Les veines suivent la même cassure sur toute la hauteur du rocher.
static func _crag(m: Shape, foot: Vector3, size: Vector3, lean: float, phase: float, profile: Array) -> void:
	var rim := PackedVector3Array()
	var sides := 7 if size.x < 3.0 else 10
	var center := foot
	for level in profile.size():
		var h: float = profile[level].x
		var r: float = profile[level].y
		var previous := rim
		rim = PackedVector3Array()
		center = foot + Vector3(lean * h + 0.10 * sin(h * 6.0), h, 0.1 * h * cos(phase)) * size
		for i in sides:
			var angle := phase + TAU * i / sides + 0.088 * sin(i * 5.3 + 3.6 * h)
			var span := r * (0.95 + 0.13 * cos(phase + 2.4 * i) + 0.09 * sin(7.5 * h + i))
			var rise := 0.023 * cos(i * 1.63 + phase) + 0.021 * sin(angle + h)
			var point := center + (_ray(angle) * span + Vector3.UP * rise) * size
			if level == 0:
				point.y -= 0.64 * size.x
			rim.append(point)
		if level > 0:
			m.bands(previous, rim, SANDSTONE[level - 1])
	m.cap(rim, center + Vector3.UP * size.y * 0.027, SANDSTONE.back(), true)

static func _hoodoos(alternate: bool) -> ArrayMesh:
	var m := Shape.new()
	if alternate:
		_crag(m, Vector3(0.72, 0, 0), Vector3(1.49, 5.12, 1.29), 0.43, 0.6, PLATEAU)
		_crag(m, Vector3(-0.88, 0, 0.35), Vector3(1.13, 3.51, 0.85), -0.37, 2.4, CHIMNEY)
		_crag(m, Vector3(0.0, 0, 0.79), Vector3(0.88, 1.82, 0.86), 0.23, 3.1, PLATEAU)
	else:
		_crag(m, Vector3(0.23, 0, 0), Vector3(1.28, 6.84, 1.07), -0.48, 1.2, CHIMNEY)
		_crag(m, Vector3(1.58, 0, -0.27), Vector3(1.15, 3.74, 0.92), 0.20, 3.1, PLATEAU)
		_crag(m, Vector3(-1.27, 0, 0.34), Vector3(0.75, 2.35, 0.73), -0.49, 4.9, CHIMNEY)
	return m.mesh()

static func _butte(kind: int) -> ArrayMesh:
	var m := Shape.new()
	var h := 17.0 + kind * 3.68
	_crag(m, Vector3.ZERO, Vector3(10.73 - kind, h, 11.4), -0.21, 0.3 + kind, PLATEAU)
	_crag(m, Vector3(-4.81, 0, 6.8), Vector3(5.3, h * 0.63, 5.3), -0.39, 1.98, PLATEAU)
	if kind != 1:
		_crag(m, Vector3(6.76, 0, 0.38), Vector3(3.21, h * 0.82, 4.79), 0.34, 3.6, CHIMNEY)
	return m.mesh()

static func _scree() -> ArrayMesh:
	var m := Shape.new()
	for i in 4:
		var root := _ray(i * 2.4) * i * 0.23 + Vector3.DOWN * 0.17
		var size := Vector3(1.1, 0.96, 0.91) * (1.0 - i * 0.18)
		m.stone(root, size, SANDSTONE[i + 1], 0.64 * i, SANDSTONE[6])
	_blades(m, Vector3(0.22, -0.09, 0.46), 0.33, 6, AGAVE)
	return m.mesh()

# Pièces de grès aux arêtes usées. Les faces avant et arrière suivent le cintre.
static func _block(m: Shape, a: Vector3, b: Vector3, c: Vector3, d: Vector3, depth: float, color: Color) -> void:
	var corners := [a, b, c, d]
	var center := (a + b + c + d) * 0.25
	var thickness := Vector3.BACK * depth * 0.43
	for i in 4:
		var current: Vector3 = corners[i]
		var next: Vector3 = corners[(i + 1) % 4]
		m.quad(current - thickness, next - thickness, next + thickness, current + thickness, color)
	for sign_: float in [-1, 1]:
		var inner := PackedVector3Array()
		for i in 4:
			var previous: Vector3 = corners[i] + thickness * sign_
			var next: Vector3 = corners[(i + 1) % 4] + thickness * sign_
			var lip := Vector3.BACK * depth * sign_ * 0.50
			var edge: Vector3 = center.lerp(corners[i], 0.87) + lip
			var other: Vector3 = center.lerp(corners[(i + 1) % 4], 0.87) + lip
			m.quad(previous, next, other, edge, color.lightened(0.12))
			inner.append(edge)
		if sign_ > 0:
			inner.reverse()
		m.quad(inner[0], inner[1], inner[2], inner[3], color)

static func _arch() -> ArrayMesh:
	var m := Shape.new()
	var sandstone := Color("#d88e61")
	for side: float in [-1, 1]:
		var x := 1.39 * side
		var levels := [0.0, 0.49, 1.25, 1.92, 2.07, 2.41]
		var widths := [0.70, 0.47, 0.43, 0.45, 0.57, 0.62]
		for i in 5:
			var base := Vector3(x, levels[i], 0)
			var top := Vector3(x, levels[i + 1], 0)
			var dark := TURQUOISE if i == 3 else sandstone.lightened(i * 0.055)
			var span: Vector3 = Vector3.RIGHT * widths[i]
			var edge: Vector3 = Vector3.RIGHT * widths[i + 1]
			_block(m, base - span, base + span, top + edge, top - edge, 1.28 - 0.07 * (i % 3), dark)
	var axis := Vector3.UP * 2.41
	for i in 9:
		var theta := i * PI / 9.0
		var inner := Vector3(cos(theta), sin(theta), 0)
		var outer := Vector3(cos(theta + PI / 9), sin(theta + PI / 9), 0)
		var height := 2.17 if i == 4 else 1.86 + 0.12 * sin(i * 4.8)
		var radius := 0.89 if i == 4 else 1.04
		var tint := TURQUOISE if i == 4 else sandstone.lightened(0.12 * (i % 3))
		_block(m, axis + inner * radius, axis + inner * height,
			axis + outer * height, axis + outer * radius, 1.42 if i == 4 else 1.12, tint)
	# Le soleil en losange évoque les frises peintes des jarres.
	for side: float in [-1, 1]:
		var sun := Vector3(0.0, 3.97, side * 0.72)
		var gold := Color("#ffd16b")
		var ray := Vector3.RIGHT * 0.17
		m.face(sun - ray, sun + ray, sun + Vector3.UP * 0.36, gold)
		m.face(sun - ray, sun + ray, sun - Vector3.UP * 0.36, gold.darkened(0.16))
	_blades(m, Vector3(-1.83, 0, 0.64), 0.51, 9, JADE)
	m.stone(Vector3(1.93, 0, 0.59), Vector3(0.70, 0.38, 0.59), sandstone, 1.3, SANDSTONE[6])
	return m.mesh()

static func _jars() -> ArrayMesh:
	var m := Shape.new()
	var colors := [Color("#924b50"), Color("#dd7853"), Color("#ffbf6a"), TURQUOISE,
		Color("#ffc071"), Color("#c85344"), TURQUOISE, Color("#ffc071")]
	var profile := [Vector2(0.00, 0.26), Vector2(0.25, 0.42), Vector2(0.58, 0.48),
		Vector2(0.65, 0.47), Vector2(0.82, 0.42), Vector2(0.88, 0.38),
		Vector2(1.02, 0.21), Vector2(1.18, 0.23), Vector2(1.26, 0.31)]
	for i in 2:
		var scale := 1.0 if i == 0 else 0.75
		var base := Vector3(-0.26, -0.09, 0.0) if i == 0 else Vector3(0.34, -0.05, 0.15)
		var tilt := 0.13 if i == 0 else -0.68
		var previous := PackedVector3Array()
		var center := base
		for j in profile.size():
			var layer: Vector2 = profile[j] * scale
			var rim := Shape.ring(Vector3.UP * layer.x, Vector2.ONE * layer.y, 9)
			center = base + Vector3.UP.rotated(Vector3.BACK, tilt) * layer.x
			for k in rim.size():
				rim[k] = base + rim[k].rotated(Vector3.BACK, tilt)
			if j > 0:
				m.bands(previous, rim, colors[j - 1])
			previous = rim
		m.cap(previous, center - Vector3.UP * 0.07, Color("#613c4a"), true)
	_blades(m, Vector3(-0.46, 0, 0.40), 0.32, 8, AGAVE)
	_blades(m, Vector3(0.31, 0, -0.05), 0.61, 10, JADE)
	return m.mesh()

static func _temple() -> ArrayMesh:
	var m := Shape.new()
	var sunset := Color("#d5885b")
	var previous := PackedVector3Array()
	# Les pans du sanctuaire sont interrompus par des terrasses et une longue volée de marches.
	for i in 7:
		var radius := 9.41 - i * 1.11
		var top := 1.94 * (i + 1)
		for level in 3:
			var h := [top - 1.94, top - 0.31, top][level] as float
			if i == 0 and level == 0:
				h = -8.0
			var span := radius - [0.0, 0.48, 0.33][level] as float
			var rim := PackedVector3Array()
			for j in 4:
				var ray := _ray(j * PI / 2)
				var edge := ray.cross(Vector3.UP)
				rim.append((ray - edge * 0.85) * span + Vector3.UP * h)
				rim.append((ray + edge * 0.85) * span + Vector3.UP * h)
			if not previous.is_empty():
				var shade := sunset.lightened(0.28) if level != 1 else sunset
				m.bands(previous, rim, TURQUOISE if level == 2 and i in [3, 6] else shade)
			previous = rim
	m.cap(previous, Vector3.UP * 13.82, Color("#ffc473"), true)
	var span := Vector3.RIGHT * 1.65
	var tread := Vector3.FORWARD * 0.36
	for i in 24:
		var a := Vector3(0.0, i * 0.485, 11.7) + tread * i
		var b := a + Vector3.UP * 0.485
		var low := a if i > 0 else a - Vector3.UP * 8.0
		m.quad(low + span, low - span, b - span, b + span, sunset.darkened(0.18))
		m.quad(b + span, b - span, b - span + tread, b + span + tread, SANDSTONE[6])
		for side: float in [-1, 1]:
			var edge := b + span * side
			var bottom := Vector3(edge.x, -8.0, edge.z)
			m.quad(bottom, edge, edge + tread, bottom + tread, sunset)
	var sill := Vector3(0.0, 11.64, 2.77)
	var lintel := Vector3(0.0, 13.28, 2.29)
	m.quad(sill + Vector3.RIGHT, sill - Vector3.RIGHT, lintel - Vector3.RIGHT * 0.78,
		lintel + Vector3.RIGHT * 0.78, Color("#6a394c"))
	return m.mesh()


# Le col étroit et le plateau en porte-à-faux dessinent la même silhouette de loin.
static func _mushroom() -> ArrayMesh:
	var m := Shape.new()
	const LEDGES := [Vector2(0, 1.28), Vector2(0.19, 0.71), Vector2(0.36, 0.56),
		Vector2(0.39, 0.67), Vector2(0.43, 0.54), Vector2(0.71, 0.33),
		Vector2(0.82, 1.16), Vector2(0.94, 1.29), Vector2(1.0, 1.02)]
	_crag(m, Vector3.ZERO, Vector3(3.63, 13.45, 3.23), -0.22, 1.68, LEDGES)
	_crag(m, Vector3(2.83, 0, 1.14), Vector3(1.45, 6.1, 1.64), 0.29, 0.29, CHIMNEY)
	_crag(m, Vector3(-2.41, 0, 2.04), Vector3(2.38, 3.3, 1.47), -0.37, 1.33, PLATEAU)
	return m.mesh()


# Arche naturelle percée par le vent. Les deux appuis se prolongent dans la dune.
static func _wind_arch() -> ArrayMesh:
	var m := Shape.new()
	var rim := PackedVector3Array()
	for i in 15:
		var a := PI * clampf((i - 1) / 12.0, 0.0, 1.0)
		var buried := i == 0 or i == 14
		var center := Vector3(cos(a) * 12.4, -10.0 if buried else 1.55 + 12.6 * sin(a), 1.25 * sin(3.1 * a))
		var width := 5.3 - 3.1 * sin(a) + 0.42 * cos(4.62 * i)
		var outward := Vector3(cos(a), sin(a), 0)
		var ring := PackedVector3Array()
		for j in 8:
			var b := j * PI * 0.25
			var ray := outward * cos(b) + Vector3.BACK * (1.34 * sin(b))
			ring.append(center + ray * width * (1.0 + 0.15 * sin(j * 3.7 + i)))
		if i > 0:
			m.bands(rim, ring, Color("#c48059").lightened(0.18 * sin(a) + 0.046 * (i % 3)))
		rim = ring
	return m.mesh()
