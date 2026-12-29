extends RefCounted
## Un seul maillage par motif du Canyon. Les animaux regardent vers +X.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const SANDSTONE := preload("res://view/biomes/arid_scenery.gd").SANDSTONE
const BARK := Color("#67413b")
const INK := Color("#302235")
const HONEY := Color("#ffb236")
const IVORY := Color("#fff1cc")

static var _sandstone: ShaderMaterial


static func sandstone() -> ShaderMaterial:
	# Le fond encaissé reçoit une part de la lumière réfléchie par le grès.
	if not _sandstone:
		_sandstone = Shape.PAINT.duplicate()
		_sandstone.set_shader_parameter("pigment_fill", 0.35)
	return _sandstone


static func make(key: String) -> ArrayMesh:
	var m := Shape.new()
	match key:
		"canyon_goat": _goat(m)
		"canyon_vulture": _vulture(m, Vector3.ZERO)
		"canyon_nest": _nest(m)
		"canyon_tree", "canyon_tree_vulture": _tree(m, key == "canyon_tree_vulture")
		"canyon_grass": _grass(m)
		"canyon_scree": _scree(m)
		"canyon_thorn": _thorn(m)
		"canyon_spire": _spire(m)
		"canyon_bridge": _bridge(m)
		_: return null
	var mesh := m.mesh()
	if key in ["canyon_spire", "canyon_bridge", "canyon_thorn"]:
		mesh.surface_set_material(0, sandstone())
	return mesh


static func _goat(m: Shape) -> void:
	var coat := Color("#ead4aa")
	m.oval(Vector3(-0.09, 0.84, 0), Vector3(0.68, 0.37, 0.32), coat, 8)
	m.tube(Vector3(-0.62, 0.97, 0), Vector3(-0.91, 1.24, 0), 0.097, 0.075, IVORY)
	m.tube(Vector3(0.31, 0.86, 0), Vector3(0.62, 1.38, 0), 0.30, 0.17, IVORY, 7)
	m.oval(Vector3(0.66, 1.38, 0), Vector3(0.23, 0.22, 0.205), IVORY, 7)
	m.tube(Vector3(0.74, 1.39, 0), Vector3(0.95, 1.24, 0), 0.157, 0.108, coat, 6)
	m.oval(Vector3(0.958, 1.24, 0), Vector3(0.08, 0.069, 0.116), INK)
	m.tube(Vector3(0.84, 1.19, 0), Vector3(0.77, 0.91, 0), 0.094, 0.014, BARK)
	for s: float in [-1, 1]:
		# Le jarret arrière est plus saillant que le genou avant.
		for rear: bool in [true, false]:
			var hip := Vector3(-0.44 if rear else 0.35, 0.82, s * 0.184)
			var knee := Vector3(-0.54 if rear else 0.39, 0.36, s * 0.21)
			var foot := Vector3(-0.49 + s * 0.107 if rear else 0.39 - s * 0.12, 0.08, s * 0.235)
			m.tube(hip, knee, 0.194 if rear else 0.13, 0.07, coat)
			m.tube(knee, foot, 0.074, 0.055, BARK)
			m.tube(foot, foot - Vector3.UP * 0.08, 0.074, 0.094, INK)
		m.tube(Vector3(0.56, 1.40, 0.12 * s), Vector3(0.36, 1.47, 0.34 * s), 0.074, 0.027, coat)
		m.oval(Vector3(0.76, 1.40, 0.166 * s), Vector3(0.044, 0.053, 0.032), INK, 5)
		# Deux cornes annelées en arc, écartées au sommet.
		var point := Vector3(0.61, 1.51, 0.11 * s)
		for j in 6:
			var a := (j + 1) * 0.34
			var tip := Vector3(0.61 - 0.43 * (1.0 - cos(a)), 1.51 + 0.40 * sin(a), s * (0.11 + 0.088 * a))
			m.tube(point, tip, 0.093 - j * 0.014, 0.071 - j * 0.013, INK.lightened(0.11 * (j % 2)))
			point = tip


static func _vulture(m: Shape, perch: Vector3) -> void:
	var wing := Color("#413749")
	var neck := Color("#e76556")
	var body := perch + Vector3(-0.04, 0.55, 0)
	m.tube(body, body + Vector3(-0.64, -0.39, 0), 0.19, 0.107, INK)
	m.oval(body, Vector3(0.355, 0.417, 0.306), wing, 7)
	m.oval(body + Vector3(0.11, 0.29, 0), Vector3(0.324, 0.134, 0.308), IVORY, 8)
	m.tube(body + Vector3(0.11, 0.29, 0), body + Vector3(0.24, 0.62, 0), 0.13, 0.093, neck, 6)
	var head := body + Vector3(0.31, 0.61, 0)
	m.oval(head, Vector3(0.201, 0.18, 0.16), neck, 7)
	var hook := head + Vector3(0.364, -0.086, 0)
	m.tube(head + Vector3.RIGHT * 0.127, hook, 0.096, 0.066, HONEY)
	m.tube(hook, hook + Vector3(-0.046, -0.125, 0), 0.067, 0.009, Color("#c36238"))
	for s: float in [-1, 1]:
		var foot := perch + Vector3(0.0, 0.038, 0.119 * s)
		m.tube(foot, foot + Vector3(-0.044, 0.21, 0), 0.039, 0.061, HONEY)
		m.tube(foot - Vector3.RIGHT * 0.056, foot + Vector3.RIGHT * 0.135, 0.048, 0.036, HONEY)
		m.oval(head + Vector3(0.087, 0.043, 0.132 * s), Vector3(0.047, 0.049, 0.028), INK, 5)
		# Les rémiges repliées pointent vers la queue.
		for j in 4:
			var start := body + Vector3(0.121 - 0.067 * j, 0.021 + j * 0.046, 0.24 * s)
			var end := body + Vector3(-0.314 - 0.102 * j, -0.39 + j * 0.062, 0.16 * s)
			m.tube(start, end, 0.091, 0.025, wing.lightened(0.045 * j))
		m.oval(body + Vector3(0, 0.077, 0.24 * s), Vector3(0.26, 0.18, 0.119), Color("#655061"))


static func _nest(m: Shape) -> void:
	# La coupe s’évase. Des brindilles dépassent du rebord tressé.
	m.tube(Vector3.DOWN * 0.035, Vector3.UP * 0.324, 0.43, 0.736, BARK, 10)
	for layer in 3:
		var rim := Shape.ring(Vector3.UP * (0.107 + layer * 0.121),
			Vector2.ONE * (0.565 + layer * 0.106), 9, layer * 0.51)
		for i in rim.size():
			var a := rim[i]
			var b := rim[(i + 1) % rim.size()]
			var twig := BARK.lerp(Color("#eaa150"), 0.17 + 0.20 * ((i + layer) % 4))
			m.tube(a.lerp(b, -0.23), b.lerp(a, -0.32) + Vector3.UP * sin(i * 2.4) * 0.083,
				0.071, 0.043, twig, 4)
	# Les deux poussins dépassent du nid, visibles depuis le fond du ravin.
	for s: float in [-1, 1]:
		var head := Vector3(s * 0.265, 0.60 + 0.091 * s, 0)
		m.oval(head - Vector3.UP * 0.205, Vector3(0.226, 0.24, 0.19), Color("#b7a39a"))
		m.oval(head, Vector3(0.184, 0.163, 0.156), IVORY)
		m.tube(head + Vector3.RIGHT * s * 0.116, head + Vector3(0.325 * s, 0.062, 0),
			0.094, 0.017, HONEY, 4)
		for z: float in [-0.133, 0.133]:
			m.oval(head + Vector3(0.064 * s, 0.033, z), Vector3.ONE * 0.036, INK, 4)


static func _tree(m: Shape, occupied: bool) -> void:
	for i in 5:
		var root := Vector3.RIGHT.rotated(Vector3.UP, 1.26 * i)
		m.tube(Vector3.UP * 0.16, root * 0.57 - Vector3.UP * 0.12, 0.152, 0.054, BARK)
	var fork := Vector3(-0.34, 1.52, -0.093)
	var crook := Vector3(-0.99, 2.27, 0.06)
	var perch := Vector3(0.95, 2.08, 0.064)
	_branch(m, [Vector3.DOWN * 0.24, Vector3(0.21, 0.63, 0.086), Vector3(-0.38, 1.02, 0.081),
		fork, Vector3(-0.88, 1.73, 0.03), crook, Vector3(-0.55, 2.57, -0.16),
		Vector3(-0.73, 3.13, -0.28), Vector3(-0.49, 3.46, -0.39)], 0.249)
	_branch(m, [fork, Vector3(0.34, 1.77, 0.18), Vector3(0.49, 2.05, 0.094),
		perch, Vector3(1.43, 2.10, 0.041), Vector3(1.77, 2.56, 0.12)], 0.157)
	_branch(m, [crook, Vector3(-1.43, 2.17, 0.092), Vector3(-1.78, 2.65, 0.21)], 0.082)
	_branch(m, [crook, Vector3(-0.86, 2.71, 0.55), Vector3(-0.10, 2.95, 0.45)], 0.087)
	_branch(m, [Vector3(-0.73, 3.13, -0.28), Vector3(-1.09, 3.09, -0.18), Vector3(-1.24, 3.36, -0.12)], 0.042)
	_branch(m, [Vector3(-1.43, 2.17, 0.092), Vector3(-1.61, 2.42, -0.06), Vector3(-1.44, 2.53, -0.28)], 0.043)
	_branch(m, [Vector3(1.43, 2.10, 0.041), Vector3(1.71, 2.16, -0.29), Vector3(1.93, 2.08, -0.24)], 0.042)
	_branch(m, [Vector3(0.34, 1.77, 0.18), Vector3(0.50, 1.80, -0.37),
		Vector3(0.63, 2.36, -0.65)], 0.068)
	for tip: Vector3 in [Vector3(-1.78, 2.65, 0.21), Vector3(-0.49, 3.46, -0.39),
			Vector3(1.77, 2.56, 0.12), Vector3(-0.10, 2.95, 0.45)]:
		for i in 6:
			var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
			var tint := Color("#719043").lerp(Color("#e4c143"), 0.18 * i)
			m.leaf(tip, tip + ray * 0.355 + Vector3.UP * (0.19 - i * 0.057), 0.13, tint, Vector2(0, 0.091))
	if occupied:
		_vulture(m, perch + Vector3.UP * 0.064)


# Un même anneau lie deux segments, même au coude d’une branche.
static func _branch(m: Shape, points: Array[Vector3], width: float) -> void:
	var previous := PackedVector3Array()
	for i in points.size():
		var a := points[maxi(i - 1, 0)]
		var b := points[mini(i + 1, points.size() - 1)]
		var axis := (b - a).normalized()
		var right := axis.cross(Vector3.FORWARD).normalized()
		var radius := lerpf(width, 0.023, float(i) / (points.size() - 1))
		var ring := PackedVector3Array()
		for j in 6:
			ring.append(points[i] + right.rotated(axis, -j * TAU / 6) * radius)
		if i > 0:
			m.bands(previous, ring, BARK.lightened(0.035 * (i % 3)))
		previous = ring
	m.cap(previous, points.back(), BARK.lightened(0.31), true)


static func _grass(m: Shape) -> void:
	for i in 17:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i)
		var base := ray * (0.011 * i) - Vector3.UP * 0.097
		var knee := base + ray * 0.118 + Vector3.UP * (0.34 - i * 0.009)
		var edge := ray.cross(Vector3.UP) * 0.046
		var tip := knee + ray * (0.052 + 0.016 * i) + Vector3.UP * (0.35 - i * 0.016)
		var straw := Color("#e69c36").lerp(Color("#ffe8a0"), 0.22 * (i % 5))
		m.face(base, knee - edge, knee + edge, straw.darkened(0.12), Vector3(0, 0.023, 0.023))
		m.face(knee + edge, knee - edge, tip, straw, Vector3(0.023, 0.023, 0.086))


static func _scree(m: Shape) -> void:
	# Les gros blocs s’adossent à la paroi, les éclats roulent vers +Z.
	m.stone(Vector3(-0.32, -0.32, -0.23), Vector3(2.04, 1.87, 1.71), SANDSTONE[4], 0.7, SANDSTONE[2])
	m.stone(Vector3(0.97, -0.24, -0.35), Vector3(1.42, 1.21, 1.37), SANDSTONE[1], 0.4, SANDSTONE[6])
	for i in 15:
		var t := float(i) / 14.0
		var size := lerpf(0.93, 0.14, t)
		var root := Vector3(sin(2.4 * i) * (1.33 + 0.54 * t), -size * 0.23, 0.22 + 1.05 * t + 0.28 * cos(4.3 * i))
		var pigment: Color = SANDSTONE[(i * 3) % 7]
		m.stone(root, Vector3(1.13, 0.83, 1.0) * size, pigment, 0.58 * i, pigment.lightened(0.25))


static func _thorn(m: Shape) -> void:
	# Les rameaux vert tendre laissent dépasser les épines ivoire par paires.
	for i in 7:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i)
		var across := ray.cross(Vector3.UP)
		var crown := ray * (0.09 * i) + Vector3.UP * (0.78 - 0.071 * i)
		var green := Color("#298451").lerp(Color("#9fcc3c"), 0.17 * (i % 5))
		m.tube(Vector3.DOWN * 0.12, crown, 0.074, 0.039, BARK, 4)
		m.oval(crown, Vector3(0.32, 0.27, 0.29), green, 5, i)
		for side: int in [-1, 1]:
			var sprig := ray * 0.22 + across * (side * 0.16) + Vector3.UP * 0.18
			var tip := crown + sprig
			m.tube(crown, tip + sprig * 0.65, 0.059, 0.003, IVORY, 4)
			m.leaf(crown, tip + Vector3.UP * 0.27, 0.15, green.lightened(0.19), Vector2(0, 0.061))
			m.leaf(crown, tip + across * (side * 0.31), 0.17, green, Vector2(0, 0.073))


static func _spire(m: Shape) -> void:
	# Hauteur, rayon et déport de chaque banc. L’épaulement s’interrompt
	# à mi-hauteur, puis la pointe se décale sur la dernière corniche.
	var profile := [Vector3(-0.8, 4.45, 0), Vector3(1.7, 3.94, 0), Vector3(2.9, 3.21, -0.31),
		Vector3(3.3, 3.48, -0.29), Vector3(4.1, 3.01, -0.37), Vector3(8.6, 2.73, -0.21),
		Vector3(9.8, 2.07, 0.16), Vector3(10.3, 2.31, 0.37), Vector3(10.7, 2.26, 0.40),
		Vector3(11.5, 1.67, 0.59), Vector3(15.7, 1.25, 1.11), Vector3(16.2, 1.46, 1.12),
		Vector3(16.7, 1.05, 1.26)]
	var bands := [0, 1, 5, 6, 4, 2, 0, 5, 3, 1, 4, 6]
	var rim := PackedVector3Array()
	var center := Vector3.ZERO
	for i in profile.size():
		var level: Vector3 = profile[i]
		center = Vector3(level.z, level.x, 0.24 * sin(0.39 * level.x))
		var next := Shape.ring(center, Vector2(level.y, level.y * 0.82), 12, 0.27)
		for j in next.size():
			var radius := 0.96 + 0.19 * sin(2.4 * j) + 0.07 * cos(0.8 * level.x + j)
			var rise := 0.44 * sin(j * 3.4) + 0.24 * cos(level.x * 0.4 + j)
			next[j] = center.lerp(next[j], radius) + Vector3.UP * rise
		if i > 0:
			m.bands(rim, next, SANDSTONE[bands[i - 1]])
		rim = next
	m.cap(rim, center + Vector3.UP * 0.66, SANDSTONE[7], true)
	for i in 9:
		var foot := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9) * 3.30
		m.stone(foot - Vector3.UP * 0.26, Vector3(1.67, 1.74 + sin(i * 2.6), 1.56),
			SANDSTONE[4], i, SANDSTONE[2])


static func _bridge(m: Shape) -> void:
	# Deux arcs en treillis supportent le platelage. Les traverses saillantes
	# et les nœuds dorés restent visibles depuis le fond du Canyon.
	var steel := Color("#235064")
	var patina := Color("#398582")
	var gold := Color("#ffb742")
	m.box(Vector3(0, -0.13, 0), Vector3(54.0, 0.36, 4.12), BARK)
	for i in 19:
		var x := 3.0 * (i - 9)
		m.box(Vector3(x, -0.37, 0), Vector3(0.34, 0.35, 4.94), steel)
		for side: int in [-1, 1]:
			m.box(Vector3(x, 0.52, side * 1.86), Vector3(0.17, 1.36, 0.19), steel)
	for side: int in [-1, 1]:
		var z := side * 2.05
		m.box(Vector3(0, 1.18, side * 1.86), Vector3(54.0, 0.17, 0.22), gold)
		m.box(Vector3(0, 0.58, side * 1.86), Vector3(54.0, 0.12, 0.14), patina)
		m.box(Vector3(0, -0.18, z), Vector3(54.0, 0.45, 0.23), patina)
		var last := Vector3.ZERO
		for i in 17:
			var x := 3.0 * (i - 8)
			var node := Vector3(x, -1.32 - 4.9 * pow(absf(x) / 24.0, 3.0), z)
			if i > 0:
				m.tube(last, node, 0.37, 0.37, steel, 6)
			var top := Vector3(x, -0.37, z)
			m.tube(node, top, 0.143, 0.143, patina, 4)
			if x != 0.0:
				m.tube(node, top - Vector3.RIGHT * signf(x) * 3.0, 0.18, 0.18, patina, 4)
			m.box(node, Vector3(0.60, 0.60, 0.75), gold)
			last = node
