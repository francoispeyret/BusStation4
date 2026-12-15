extends RefCounted
## Rives, cabanes et fête du port. Les étoffes et palmes s'animent dans le vent du parcours.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const NAVY := Color("#315169")
const LAGOON := Color("#3d9d9a")
const IVORY := Color("#fff1c9")
const CORAL := Color("#e75d4c")
const SUN := Color("#ffc44d")
const WOOD := Color("#a16b50")
const FLAGS := [CORAL, SUN, Color("#6bccbd"), IVORY]

static func make(key: String) -> ArrayMesh:
	match key:
		"oasis_palm", "beach_palm": return _palm(key == "beach_palm")
		"beach_twins", "oasis_cluster": return _palms(key == "beach_twins")
		"sea_stacks", "beacon_rock": return _skerries(key == "beacon_rock")
		"lifeguard_station": return _lifeguard()
		"driftwood": return _driftwood()
		"seaCliff0", "seaCliff1", "seaCliff2": return _cliff(int(key.right(1)))
		"beach_stones": return _cobbles()
		"beach_parasol": return _parasol()
		"bridge_pier": return _pier()
		"bridgePortal0": return _portal()
		"bridgePost0": return _post()
		"bridge_pennant": return _pennant()
		"channel_buoy": return _buoy()
		"fishingBoat0": return _boat(true, CORAL)
		"sailboat1", "sailboat2": return _boat(false, SUN if key == "sailboat1" else CORAL)
	return null

# Relier les sections du profil sans fermer les faces à l'intérieur du modèle.
static func _profile(m: Shape, center: Vector3, sections: Array[Vector2], colors: Array[Color],
		stretch := Vector2.ONE, sides := 8) -> void:
	var rim := PackedVector3Array()
	for i in sections.size():
		var point := center + Vector3.UP * sections[i].y
		var next := Shape.ring(point, stretch * sections[i].x, sides, PI / sides)
		if i == 0:
			m.cap(next, point, colors[0], false)
		else:
			m.bands(rim, next, colors[i - 1])
		rim = next
	m.cap(rim, center + Vector3.UP * sections[-1].y, colors[-1], true)

static func _palm(coast: bool) -> ArrayMesh:
	var m := Shape.new()
	var length_ := 5.7 if coast else 6.35
	var lean := Vector3(1.05, 0, 0.41) if coast else Vector3(-0.49, 0, 0.12)
	var crown := Vector3.ZERO
	var rim := Shape.ring(crown, Vector2(0.39, 0.41), 7)
	for i in range(1, 11):
		var t := i * 0.10
		crown = lean * (t * t) + Vector3(0, length_ * t, 0.36 * sin(t * PI))
		var radius := 0.29 - 0.11 * t + 0.09 * pow(t, 6)
		var lower := Shape.ring(crown - Vector3.UP * 0.11, Vector2.ONE * radius, 7, 0.16 * i)
		var upper := Shape.ring(crown, Vector2.ONE * radius * 1.17, 7, 0.16 * i)
		m.bands(rim, lower, WOOD.lightened(0.09 + 0.07 * (i % 3)))
		m.bands(lower, upper, WOOD.darkened(0.15))
		rim = upper
	m.cap(rim, crown, WOOD, true)
	var shadow := Color("#267c67") if coast else Color("#4c7857")
	var light := Color("#a9cf60") if coast else Color("#d0c367")
	for i in (12 if coast else 15):
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var high := i % 3
		var reach := (2.36 if coast else 2.06) + 0.19 * cos(i * 5.0) - 0.31 * high
		var drop := (1.34 if coast else 0.94) - high * 0.81
		var width := (0.53 if coast else 0.37) - 0.055 * high
		_frond(m, crown, ray, reach, drop, width, shadow.lerp(light, high * 0.35 + (i % 2) * 0.16))
	for i in 5:
		var fruit := crown + Vector3(0.28, -0.21 - 0.13 * (i % 2), 0).rotated(Vector3.UP, 1.26 * i)
		m.oval(fruit, Vector3(0.18, 0.26, 0.18), WOOD.darkened(0.28) if coast else SUN.darkened(0.15), 5, i)
	return m.mesh()

# Chaque foliole s'évase puis retombe de part et d'autre d'une nervure arquée.
static func _frond(m: Shape, root: Vector3, ray: Vector3, reach: float, drop: float, width: float, color: Color) -> void:
	var axis := ray.cross(Vector3.UP)
	for side: float in [-1, 1]:
		var previous := root
		var edge := root
		var tint := color.lightened(0.08) if side > 0 else color.darkened(0.08)
		for j in range(1, 7):
			var t := j / 6.0
			var tip := root + ray * reach * t + Vector3.UP * (2.6 * t * (1.0 - t) - drop * t * t)
			var spread := width * (0.12 + sin(PI * pow(t, 0.77)))
			var wing := tip + (axis * side + ray * 0.62 - Vector3.UP * 0.54) * spread
			var flex := 0.27 * t
			var old := 0.27 * (t - 1.0 / 6.0)
			var notch := previous.lerp(edge, 0.65)
			if j > 1:
				m.face(previous, tip, notch, tint, Vector3(old, flex, old))
			m.face(tip, wing, notch, tint.lightened(0.08), Vector3(flex, flex, old))
			previous = tip
			edge = wing

# Fanion à deux pointes, avec une ondulation plus ample au bord libre.
static func _flag(m: Shape, at: Vector3, size: float, color: Color) -> void:
	var a := at
	var b := at - Vector3.UP * size * 0.46
	for i in range(1, 6):
		var t := i * 0.2
		var c := at + size * Vector3(t, 0.06 * sin(7.0 * t) - 0.08 * t, 0.13 * sin(5.0 * t))
		var d := c - Vector3.UP * size * (0.46 - 0.14 * t)
		var pigment := IVORY if i == 2 else color
		var flex := 0.20 * size * t
		var old := 0.20 * size * (t - 0.2)
		if i == 5:
			var notch := a.lerp(b, 0.5)
			m.face(a, c, notch, pigment, Vector3(old, flex, old))
			m.face(notch, d, b, pigment, Vector3(old, flex, old))
		else:
			m.face(a, c, d, pigment, Vector3(old, flex, flex))
			m.face(a, d, b, pigment, Vector3(old, flex, old))
		a = c
		b = d

static func _lifebuoy(m: Shape, center: Vector3, up: Vector3, radius: float) -> void:
	var rim := PackedVector3Array()
	var normal := Vector3.RIGHT.cross(up)
	for i in 13:
		var angle := i * TAU / 12
		var ray := Vector3.RIGHT * cos(angle) + up * sin(angle)
		var next := PackedVector3Array()
		for j in 5:
			var t := j * TAU / 5
			next.append(center + radius * (ray * (1.0 + 0.32 * cos(t)) + normal * 0.32 * sin(t)))
		if i > 0:
			m.bands(rim, next, IVORY if i % 3 == 0 else CORAL)
		rim = next

static func _lifeguard() -> ArrayMesh:
	var m := Shape.new()
	var deck := Vector3(0, 1.37, 0.20)
	for s: float in [-1, 1]:
		for z: float in [-0.86, 0.86]:
			var foot := Vector3(s * 1.03, 0, z)
			m.tube(foot, Vector3(0.85 * s, 1.42, z), 0.12, 0.09, WOOD, 5)
			m.tube(foot + Vector3.UP * 0.40, Vector3(0, 1.42, z), 0.05, 0.05, WOOD.lightened(0.14), 4)
	_profile(m, deck, [Vector2(1.36, -0.09), Vector2(1.47, 0.04), Vector2(1.47, 0.12)], [WOOD, IVORY], Vector2(1.10, 1.08))
	var hut := Vector3(0, 0, -0.20)
	_profile(m, hut, [Vector2(1.03, 1.49), Vector2(1.09, 2.18), Vector2(1.13, 2.29),
		Vector2(1.22, 3.04), Vector2(1.27, 3.14)], [LAGOON, IVORY, NAVY, LAGOON], Vector2(1.21, 0.84))
	for corner in Shape.ring(Vector3.ZERO, Vector2(1.21, 0.84), 8, PI / 8):
		m.tube(hut + corner * 1.09 + Vector3.UP * 2.18, hut + corner * 1.27 + Vector3.UP * 3.14, 0.052, 0.058, IVORY, 4)
	_profile(m, hut, [Vector2(1.46, 3.14), Vector2(1.48, 3.24), Vector2(1.14, 3.52),
		Vector2(0.34, 3.82)], [IVORY, CORAL, CORAL.lightened(0.10)], Vector2(1.21, 0.90))
	m.tube(hut + Vector3.UP * 3.77, hut + Vector3.UP * 5.22, 0.046, 0.034, NAVY)
	_flag(m, hut + Vector3.UP * 5.19, 1.18, SUN)
	m.box(Vector3(0.36, 2.2, 0.727), Vector3(0.65, 1.42, 0.11), LAGOON.darkened(0.25))
	m.lamp_box(Vector3(0.36, 2.96, 0.80), Vector3(0.37, 0.13, 0.20), IVORY)
	_lifebuoy(m, Vector3(-0.52, 2.08, 0.83), Vector3.UP, 0.36)
	for s: float in [-1, 1]:
		var end := Vector3(0.36 + s * 0.38, 0, 2.16)
		m.tube(end, end + Vector3(0, 1.43, -1.02), 0.065, 0.065, WOOD, 4)
	for i in 7:
		m.box(Vector3(0.36, 0.13 + i * 0.21, 2.13 - 0.15 * i), Vector3(0.87, 0.086, 0.22), WOOD.lightened(0.29))
	return m.mesh()

static func _parasol() -> ArrayMesh:
	var m := Shape.new()
	var peak := Vector3(0.17, 2.47, 0)
	m.tube(Vector3.ZERO, peak + Vector3.UP * 0.06, 0.049, 0.036, WOOD)
	for i in 10:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 10)
		var b := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / 10)
		var left := peak + a * 1.28 - Vector3.UP * 0.64
		var right := peak + b * 1.28 - Vector3.UP * 0.64
		var mid := peak + (a + b) * 0.39 - Vector3.UP * 0.16
		var hem := left.lerp(right, 0.5) + Vector3(0, -0.2, 0)
		var color := CORAL if i % 2 else IVORY
		m.face(peak, left, mid, color)
		m.face(mid, right, peak, color)
		m.face(mid, left, right, color.lightened(0.05))
		m.face(left, hem, right, color.darkened(0.08), Vector3(0, 0.095, 0))
	_lifebuoy(m, Vector3(-0.54, 0.17, 0.36), Vector3.BACK, 0.39)
	var bag := Vector3(0.54, 0, -0.23)
	_profile(m, bag, [Vector2(0.29, 0), Vector2(0.37, 0.16), Vector2(0.39, 0.32),
		Vector2(0.38, 0.44)], [WOOD, SUN, LAGOON], Vector2(1, 0.65))
	var handle := bag + Vector3(0.24, 0.42, 0)
	for i in range(1, 6):
		var tip := bag + Vector3(0.24 * cos(i * PI / 5), 0.42 + 0.25 * sin(i * PI / 5), 0)
		m.tube(handle, tip, 0.027, 0.027, WOOD, 4)
		handle = tip
	return m.mesh()

static func _driftwood() -> ArrayMesh:
	var m := Shape.new()
	var pale := Color("#ca9978")
	var spine := [Vector3(-1.21, 0.31, -0.32), Vector3(-0.57, 0.16, -0.1),
		Vector3(0.16, 0.22, -0.15), Vector3(0.78, 0.15, 0.14), Vector3(1.22, 0.23, 0.12)]
	for i in 4:
		m.tube(spine[i], spine[i + 1], 0.23 - 0.033 * i, 0.20 - 0.035 * i, pale, 6)
	m.tube(spine[1], Vector3(-0.84, 0.55, 0.26), 0.14, 0.093, pale.darkened(0.13))
	m.tube(Vector3(-0.84, 0.55, 0.26), Vector3(-0.79, 0.87, 0.4), 0.093, 0.042, pale)
	m.tube(spine[2], Vector3(0.66, 0.69, -0.40), 0.12, 0.034, pale)
	for i in 7:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var root := Vector3(-0.94, 0.01, 0.14)
		m.leaf(root, root + ray * 0.32 + Vector3.UP * (0.31 + 0.11 * (i % 3)), 0.096, LAGOON.darkened(0.23), Vector2(0, 0.11))
	var star := Vector3(0.19, 0.41, -0.08)
	for i in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 5)
		var left := star + a.rotated(Vector3.UP, PI / 5) * 0.13
		var right := star + a.rotated(Vector3.UP, -PI / 5) * 0.13
		var tip := star + a * 0.30 - Vector3.UP * 0.12
		m.face(left, star + Vector3.UP * 0.06, tip, SUN)
		m.face(right, tip, star + Vector3.UP * 0.06, CORAL)
	return m.mesh()

static func _pier() -> ArrayMesh:
	var m := Shape.new()
	var concrete := Color("#a5bcbc")
	for s: float in [-1, 1]:
		_profile(m, Vector3(6.0 * s, 0, 0), [Vector2(1.48, -5.24), Vector2(1.31, -3.95),
			Vector2(0.94, -3.48), Vector2(0.80, -2.36), Vector2(1.16, -1.34),
			Vector2(1.77, -0.83), Vector2(1.77, -0.50)],
			[NAVY, LAGOON, concrete.darkened(0.16), concrete, concrete, NAVY], Vector2(1.16, 0.87))
	return m.mesh()

# Sous l'arche, les guirlandes relient chaque lanterne à la bouée centrale.
static func _portal() -> ArrayMesh:
	var m := Shape.new()
	var edge := 9.91
	var crown := Vector3(0, 10.81, 0)
	var previous := PackedVector3Array()
	for i in 17:
		var theta := PI * i / 16.0
		var point := Vector3(edge * cos(theta), 6.30 + 4.52 * sin(theta), 0)
		var normal := Vector3(4.52 * cos(theta), edge * sin(theta), 0).normalized()
		var section := PackedVector3Array()
		for j in 8:
			var phase := TAU * (j + 0.5) / 8.0
			section.append(point + normal * (0.50 * cos(phase)) + Vector3.BACK * (0.51 * sin(phase)))
		if i > 0:
			m.bands(previous, section, LAGOON if i % 4 != 1 else LAGOON.lightened(0.24))
		previous = section
	for s: float in [-1, 1]:
		var p := Vector3(edge * s, 0, 0)
		_profile(m, p, [Vector2(1.05, -5.15), Vector2(0.96, -3.87), Vector2(0.72, -3.32),
			Vector2(0.62, -0.02), Vector2(0.62, 1.58), Vector2(0.54, 1.75),
			Vector2(0.48, 4.27), Vector2(0.43, 6.18), Vector2(0.64, 6.67), Vector2(0.74, 7.63),
			Vector2(0.48, 8.96), Vector2(0.87, 9.12), Vector2(0.87, 9.36)],
			[NAVY, LAGOON, NAVY, NAVY, SUN, LAGOON, LAGOON.lightened(0.19), NAVY, CORAL, IVORY, CORAL, NAVY],
			Vector2(1, 1.28))
		m.lamp_box(p + Vector3.UP * 9.82, Vector3(0.80, 0.94, 0.81), IVORY)
		for corner in Shape.ring(p, Vector2(0.60, 0.60), 4, PI / 4):
			m.tube(corner + Vector3.UP * 9.31, corner + Vector3.UP * 10.35, 0.066, 0.055, NAVY)
		_profile(m, p, [Vector2(0.79, 10.30), Vector2(0.74, 10.46), Vector2(0.23, 11.02),
			Vector2(0.08, 11.26)], [NAVY, CORAL, SUN])
		var anchor := p + Vector3(0, 9.18, 0.72)
		var end := crown + Vector3(0, 0.09, 0.72)
		var a := anchor
		for i in range(1, 10):
			var t := i / 9.0
			var b := anchor.lerp(end, t) - Vector3.UP * (1.07 * sin(t * PI))
			m.tube(a, b, 0.034, 0.034, WOOD, 4)
			var tip := a.lerp(b, 0.50) + Vector3(0.04, -0.78, 0.11)
			var fold := a.lerp(b, 0.48) + Vector3(0, -0.21, 0.10)
			var color: Color = FLAGS[posmod(i + int(s), FLAGS.size())]
			m.face(a, b, fold, color, Vector3(0, 0, 0.05))
			m.face(a, fold, tip, color, Vector3(0, 0.05, 0.19))
			m.face(fold, b, tip, color.darkened(0.08), Vector3(0.05, 0, 0.19))
			a = b
	m.lamp_box(Vector3(0, 10.27, 0), Vector3(1.93, 0.14, 0.42), IVORY)
	_lifebuoy(m, crown + Vector3.BACK * 0.64, Vector3.UP, 0.77)
	return m.mesh()

static func _post() -> ArrayMesh:
	var m := Shape.new()
	_profile(m, Vector3.ZERO, [Vector2(0.24, 0), Vector2(0.20, 0.24), Vector2(0.14, 0.37),
		Vector2(0.12, 0.86), Vector2(0.17, 1.05), Vector2(0.17, 1.31),
		Vector2(0.085, 1.41)], [NAVY, LAGOON, NAVY, LAGOON, NAVY, SUN], Vector2.ONE, 6)
	m.lamp_box(Vector3.UP * 1.53, Vector3(0.18, 0.84, 0.22), Color("#93fff9"))
	m.box(Vector3.UP * 1.98, Vector3(0.22, 0.08, 0.26), NAVY)
	return m.mesh()

static func _pennant() -> ArrayMesh:
	var m := Shape.new()
	_profile(m, Vector3.ZERO, [Vector2(0.22, 0), Vector2(0.19, 1.28), Vector2(0.37, 1.48),
		Vector2(0.39, 1.64), Vector2(0.40, 1.71)], [NAVY, LAGOON, CORAL, SUN])
	_profile(m, Vector3.ZERO, [Vector2(0.10, 1.71), Vector2(0.058, 4.49),
		Vector2(0.13, 4.53), Vector2(0.04, 4.66)], [NAVY, SUN, SUN], Vector2.ONE, 6)
	_flag(m, Vector3.UP * 4.41, 1.81, CORAL)
	_flag(m, Vector3.UP * 3.46, 1.24, LAGOON)
	for i in 12:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var root := Vector3.UP * 1.67 + ray * 0.14
		var tip := root + ray * (0.30 + 0.10 * (i % 3)) + Vector3.UP * (0.6 - 0.14 * (i % 4))
		var color := Color("#7db946") if i % 2 else Color("#389476")
		m.leaf(root, tip, 0.155, color, Vector2(0, 0.13))
	return m.mesh()

static func _buoy() -> ArrayMesh:
	var m := Shape.new()
	_profile(m, Vector3.ZERO, [Vector2(0.39, -0.52), Vector2(0.79, 0.14), Vector2(0.75, 0.38),
		Vector2(0.52, 0.65), Vector2(0.35, 1.05), Vector2(0.47, 1.14)],
		[NAVY, CORAL, IVORY, CORAL, SUN])
	for corner in Shape.ring(Vector3.ZERO, Vector2(0.41, 0.41), 4, PI / 4):
		m.tube(corner + Vector3.UP * 1.14, corner * 0.76 + Vector3.UP * 1.81, 0.044, 0.044, NAVY, 4)
	m.lamp_box(Vector3.UP * 1.47, Vector3(0.34, 0.52, 0.34), Color("#ff9c56"))
	_profile(m, Vector3.ZERO, [Vector2(0.43, 1.78), Vector2(0.44, 1.88),
		Vector2(0.09, 2.13)], [NAVY, CORAL])
	return m.mesh()

static func _boat(fishing: bool, trim: Color) -> ArrayMesh:
	var m := Shape.new()
	# Étrave relevée, maître-bau renflé et poupe tronquée.
	var plan := [Vector2(0, -2.94), Vector2(0.75, -1.92), Vector2(1.14, -0.38),
		Vector2(1.04, 1.39), Vector2(0.78, 2.22), Vector2(-0.78, 2.22),
		Vector2(-1.04, 1.39), Vector2(-1.14, -0.38), Vector2(-0.75, -1.92)]
	var rim := PackedVector3Array()
	var colors := [NAVY, trim, IVORY, LAGOON]
	for i in 5:
		var scale_x: float = [0.48, 0.87, 1.0, 1.03, 1.0][i]
		var y: float = [-0.46, 0.14, 0.53, 0.69, 0.79][i]
		var next := PackedVector3Array()
		for p: Vector2 in plan:
			next.append(Vector3(scale_x * p.x, y + maxf(-p.y - 1.4, 0.0) * 0.20, p.y * (0.59 + scale_x * 0.41)))
		if i > 0:
			m.bands(rim, next, colors[i - 1])
		rim = next
	m.cap(rim, Vector3.UP * 0.83, WOOD.lightened(0.24), true)
	for s: float in [-1, 1]:
		var light := CORAL if s < 0 else Color("#79ffc5")
		m.lamp_box(Vector3(1.06 * s, 0.78, 0.34), Vector3(0.15, 0.14, 0.19), light)
	var mast := Vector3(0, 0, 0.30)
	var height := 3.86 if fishing else 6.82
	m.tube(mast + Vector3.UP * 0.82, mast + Vector3.UP * height, 0.083, 0.037, NAVY, 6)
	m.lamp_box(mast + Vector3.UP * height, Vector3.ONE * 0.14, IVORY)
	_flag(m, mast + Vector3.UP * (height - 0.06), 0.91, trim)
	if fishing:
		_profile(m, mast, [Vector2(0.95, 0.79), Vector2(0.89, 1.31), Vector2(0.87, 1.44),
			Vector2(0.91, 2.19), Vector2(1.07, 2.26), Vector2(1.03, 2.42)],
			[IVORY, CORAL, NAVY, IVORY, LAGOON], Vector2(1.0, 1.33))
		_lifebuoy(m, Vector3(0, 1.35, 1.50), Vector3.UP, 0.33)
		m.tube(Vector3(-0.65, 2.37, 0.87), Vector3(-0.68, 3.04, 0.91), 0.21, 0.18, NAVY)
	else:
		_sail(m, mast, Vector3(-0.75, 0, 1.85), 1.71, 6.29, trim)
		_sail(m, mast, Vector3(0.41, 0, -2.96), 1.07, 5.84, LAGOON)
	return m.mesh()

# Une poche gonflée, dont les coutures restent solidaires du mât.
static func _sail(m: Shape, mast: Vector3, direction: Vector3, low: float, high: float, color: Color) -> void:
	var a := mast + Vector3.UP * low
	var b := a + direction + Vector3.UP * 0.17
	var middle := a.lerp(b, 0.52) + Vector3.RIGHT * 0.42
	for i in range(1, 6):
		var t := i / 6.0
		var c := mast + Vector3.UP * lerpf(low, high, t)
		var d := c + direction * (1.0 - t) + Vector3.UP * 0.17
		var fold := c.lerp(d, 0.52) + Vector3.RIGHT * (0.42 * (1.0 - t * t))
		var tint := IVORY if i % 3 != 1 else color
		m.quad(a, c, fold, middle, tint)
		m.quad(middle, fold, d, b, tint.darkened(0.06))
		a = c
		b = d
		middle = fold
	m.face(a, mast + Vector3.UP * high, middle, color)
	m.face(middle, mast + Vector3.UP * high, b, color)

static func _cliff(kind: int) -> ArrayMesh:
	var m := Shape.new()
	match kind:
		0: # Promontoire en surplomb, un pin maritime couché par le vent.
			var cape := _bluff(m, Vector3.ZERO, Vector3(4.5, 6.43, 3.63), Vector2(-1.09, -0.66), 0.1)
			_bluff(m, Vector3(2.4, 0, 1.9), Vector3(2.64, 3.05, 2.26), Vector2(0.31, 0.14), 2.1)
			_pine(m, cape, 1.16)
		1: # Aiguilles jumelles séparées par une faille.
			_bluff(m, Vector3(-1.49, 0, -0.8), Vector3(2.95, 9.02, 3.46), Vector2(-0.88, 0.48), 0.76)
			_bluff(m, Vector3(1.81, 0, 0.64), Vector3(2.52, 6.42, 2.86), Vector2(0.82, 0.82), 1.73)
			_bluff(m, Vector3(-0.18, 0, 2.23), Vector3(2.45, 3.75, 1.96), Vector2(0.06, 0.75), 2.5)
		2: # Escalier d'érosion, bosquet de deux générations.
			var high := _bluff(m, Vector3(1.84, 0, -0.61), Vector3(3.21, 5.38, 3.02), Vector2(-0.11, 0.13), 1.1)
			var low := _bluff(m, Vector3(-1.67, 0, 0.12), Vector3(3.12, 3.43, 3.69), Vector2(-0.78, 0.23), 0.3)
			_pine(m, high, 1.44)
			_pine(m, low, 0.79)
	return m.mesh()

# Un même contour ébréché se retrouve dans les strates. Les corniches et le tapis
# végétal débordent de la veine tendre creusée par les embruns.
static func _bluff(m: Shape, base: Vector3, size: Vector3, drift: Vector2, phase: float) -> Vector3:
	var tints := [Color("#775d69"), Color("#a07677"), Color("#d79780"), Color("#b37e72"),
		Color("#d8a189"), Color("#f0ba87"), Color("#568968")]
	var levels := [Vector2(1.0, 0), Vector2(0.91, 0.28), Vector2(0.73, 0.52),
		Vector2(0.84, 0.60), Vector2(0.64, 0.82), Vector2(0.68, 0.90),
		Vector2(0.61, 0.93), Vector2(0.53, 0.97)]
	var previous := PackedVector3Array()
	for i in levels.size():
		var level: Vector2 = levels[i]
		var t := level.y
		var rim := PackedVector3Array()
		for j in 8:
			var angle := j * PI / 4 + phase + 0.19 * t
			var radius := level.x * (0.94 + 0.13 * sin(1.63 * j + phase))
			var y := size.y * (t + 0.045 * sin(2.41 * j + phase + t))
			var point := Vector3(radius * size.x * cos(angle), y if i else -2.6, radius * size.z * sin(angle))
			rim.append(base + point + Vector3(drift.x, 0, drift.y) * t)
		if i:
			m.bands(previous, rim, tints[i - 1])
		previous = rim
	var peak := base + Vector3(drift.x, size.y, drift.y)
	m.cap(previous, peak, Color("#97b258"), true)
	for j in 8:
		var root := previous[j]
		var ray := (root - peak) * Vector3(1, 0, 1)
		var length_ := 0.51 + 0.71 * sin(j * 2.4 + phase) ** 2
		m.leaf(root, root + ray * 0.25 - Vector3.UP * length_, 0.39, Color("#6d9c54"), Vector2(0, 0.12))
		m.leaf(root, root + ray * 0.13 + Vector3.UP * length_ * 0.46, 0.21, Color("#a9bd5c"), Vector2(0, 0.08))
	return peak

static func _pine(m: Shape, root: Vector3, size: float) -> void:
	var bend := root + Vector3(-0.31, 0.92, 0.03) * size
	var fork := root + Vector3(0.46, 1.46, 0.06) * size
	m.tube(root - Vector3.UP * 0.29, bend, 0.19 * size, 0.13 * size, WOOD.darkened(0.40), 6)
	m.tube(bend, fork, 0.14 * size, 0.09 * size, WOOD.darkened(0.34), 5)
	var knots := [Vector3(-1.05, 1.30, 0.39), Vector3(1.33, 1.66, 0.46),
		Vector3(0.71, 2.14, -0.53), Vector3(-0.05, 2.42, 0.03)]
	for i in knots.size():
		var center: Vector3 = root + knots[i] * size
		m.tube(bend if i < 2 else fork, center, 0.084 * size, 0.048 * size, WOOD.darkened(0.28), 5)
		var radii := size * Vector2(1.16 - 0.18 * (i % 2), 0.76)
		var low := Shape.ring(center, radii, 9, 0.91 * i)
		var high := Shape.ring(center + Vector3(0.21, 0.31, 0.03) * size, radii * 0.66, 9, 0.24 + 0.91 * i)
		for j in low.size():
			var wind := sin(j * 2.71 + i * 0.86)
			low[j] = center + (low[j] - center) * (1.0 + 0.23 * wind) + Vector3.UP * 0.12 * wind * size
			high[j] += Vector3(0.08, 0.17, 0.07) * size * wind
		m.cap(low, center - Vector3.UP * 0.23 * size, Color("#246658"), false)
		m.bands(low, high, Color("#38835f").lightened(0.033 * i), Vector2(0, 0.07))
		m.cap(high, center + Vector3(0.52, 0.53, 0) * size, Color("#70a649"), true, 0.07)

static func _cobbles() -> ArrayMesh:
	var m := Shape.new()
	var colors := [Color("#805e74"), Color("#af7e80"), Color("#d8a78a"), Color("#648981")]
	for i in 6:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.40 * i)
		var point := ray * i * 0.142
		var size := Vector3(1.05, 0.77, 0.89) * (1.0 - 0.13 * i)
		var color: Color = colors[i % 4]
		m.stone(point, size, color, 0.67 * i, color.lightened(0.23))
	for i in 8:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, i * 2.40)
		var root := Vector3(-0.25, 0.23, -0.16)
		var end := root + ray * (0.41 + 0.14 * (i % 2)) + Vector3.UP * (0.56 + 0.17 * cos(i * 2.12))
		m.leaf(root, end, 0.15, Color("#498271").lightened(0.09 * (i % 3)), Vector2(0, 0.11))
	return m.mesh()


# Deux ou trois couronnes à des hauteurs différentes partagent le même point d'eau.
static func _palms(coast: bool) -> ArrayMesh:
	var m := Shape.new()
	for i in (2 if coast else 3):
		var angle := i * 2.4 + (0.27 if coast else 1.8)
		var lean := Vector3(cos(angle), 0.0, sin(angle))
		var h := (8.8 if coast else 9.7) - 2.08 * i
		var foot := lean * 0.63
		var previous := foot - Vector3.UP * 1.8
		for j in 6:
			var t := (j + 1) / 6.0
			var point := foot + Vector3.UP * h * t + lean * (t * (2.9 - t))
			m.tube(previous, point, 0.37 - 0.14 * t, 0.31 - 0.14 * t, WOOD.darkened(0.11 * (j % 2)), 5)
			previous = point
		var shade := Color("#135054") if coast else Color("#385541")
		for j in 10:
			var ray := Vector3.RIGHT.rotated(Vector3.UP, angle + j * 2.4)
			var tier := j % 3
			var color := shade.lerp(Color("#ccd354"), 0.31 * tier)
			_frond(m, previous, ray, 3.04 - 0.40 * tier - 0.16 * i, 1.69 - 1.1 * tier, 0.66, color)
	return m.mesh()


# L'écume et la roche sont centrées sur le niveau local de l'eau.
static func _skerries(beacon: bool) -> ArrayMesh:
	var m := Shape.new()
	var slate := Color("#3d495b")
	for i in 9:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.40 * i)
		var base := ray * sqrt(float(i)) * Vector3(3.28, 0, 2.37)
		var h := (5.8 if beacon else 20.4) * (1.0 - 0.088 * i)
		var width := (6.6 if beacon else 3.9) * (1.0 - 0.065 * i)
		var rim := Shape.ring(base + Vector3.DOWN * 3.5, Vector2.ONE * width * 1.52, 6, i)
		var brow := Shape.ring(base + Vector3.UP * h * 0.68, Vector2.ONE * width * 0.79, 6, i + 0.18)
		var top := base + Vector3.UP * h - ray * 0.63
		var crown := Shape.ring(top, Vector2.ONE * width * (0.62 if beacon else 0.36), 6, i + 0.13)
		m.bands(rim, brow, slate)
		m.bands(brow, crown, slate.lightened(0.12 + 0.04 * (i % 3)))
		m.cap(crown, top + Vector3.UP * 0.29, Color("#738773") if beacon else Color("#b3896d"), true)
		var foam := base + Vector3.UP * 0.092
		var outer := Shape.ring(foam, Vector2(1.62, 1.74) * width, 7, 0.2 * i)
		m.cap(outer, foam + Vector3.UP * 0.42, Color("#98dace"), true)
	if beacon:
		var red := Color("#cf4239")
		_profile(m, Vector3.ZERO, [Vector2(3.31, 4.65), Vector2(2.75, 6.62), Vector2(2.34, 11.0),
			Vector2(2.13, 14.4), Vector2(1.96, 17.8), Vector2(2.61, 18.2), Vector2(2.61, 18.66)],
			[NAVY, IVORY, red, IVORY, red, NAVY], Vector2.ONE, 10)
		m.lamp_box(Vector3.UP * 19.65, Vector3(2.41, 2.08, 2.41), Color("#ffd086"))
		for i in 8:
			var root := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 1.74 + Vector3.UP * 18.65
			m.tube(root, root + Vector3.UP * 2.11, 0.11, 0.10, NAVY, 4)
		m.tube(Vector3.UP * 20.72, Vector3.UP * 22.58, 2.39, 0.29, red, 10)
		for y: float in [8.44, 12.22, 16.02]:
			m.box(Vector3(0, y, 0), Vector3(0.58, 0.91, 5.2 - (y - 8.44) * 0.13), NAVY)
	return m.mesh()
