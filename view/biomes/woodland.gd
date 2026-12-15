extends RefCounted
## Les fûts de la lisière portent des racines et des branches cassées.
## Plus loin, les bouquets partagent un maillage et des troncs enterrés dans le talus.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const BARK := Color("#b86541")
const MOSS := Color("#7d9e45")
const SHADOW := Color("#1a4547")
const MODELS := ["cedar0", "cedar1", "cedar2", "pine_copse", "fir_copse", "moss_bank",
	"foxglove", "sedge", "buttercups", "frost_copse", "frost_fir"]

static func make(key: String) -> ArrayMesh:
	var m := Shape.new()
	match key:
		"cedar0", "cedar1", "cedar2":
			var variant := int(key.right(1))
			var height := 21.0 + variant * 2.45
			_trunk(m, variant, height)
			for side: int in [-1, 1]:
				var foot := Vector3(2.82 * side, -0.14, sin(variant * PI + side))
				_understory(m, (side == 1) != (variant == 1), foot)
			_crown(m, Vector3.ZERO, height, 4.38 - 0.29 * variant, variant, false, true)
		"pine_copse", "fir_copse", "frost_copse":
			var snowy := key == "frost_copse"
			var variant := 1 if key == "pine_copse" else 0
			for i in 4:
				var a := i * 2.40 + variant
				var foot := Vector3(cos(a) * 2.85, 0, sin(a) * 3.25)
				var h := (12.8 if snowy else 17.9) * (1.0 + 0.28 * cos(4.0 * i + variant))
				m.tube(foot + Vector3.DOWN * 4.8, foot + Vector3.UP * h * 0.84, 0.52, 0.14, BARK, 5)
				_crown(m, foot, h, h * 0.172, i + variant, snowy, false)
		"frost_fir":
			m.tube(Vector3.DOWN * 0.45, Vector3.UP * 8.2, 0.40, 0.13, BARK, 6)
			_crown(m, Vector3.ZERO, 9.5, 2.72, 1, true, true)
		"sedge", "buttercups":
			_verge(m, key == "buttercups")
		"moss_bank", "foxglove":
			_understory(m, key == "foxglove")
		_: return null
	return m.mesh()


static func _ray(a: float) -> Vector3:
	return Vector3(cos(a), 0.0, sin(a))


static func _trunk(m: Shape, variant: int, height: float) -> void:
	var radius := 1.31 + 0.21 * variant
	var last := Shape.ring(Vector3.DOWN * 0.63, Vector2.ONE * radius * 1.55, 9)
	for t: float in [0.07, 0.29, 0.53, 0.91]:
		var center := Vector3(0.35 * sin(7.0 * t + variant), height * t, 0.31 * sin(5.3 * t))
		var rim := Shape.ring(center, Vector2.ONE * radius * (1.11 - t), 9, t * 1.54)
		m.bands(last, rim, BARK.lightened(t * 0.12))
		last = rim
	for i in 7:
		var ray := _ray(i * TAU / 7.0 + variant)
		var side := ray.cross(Vector3.UP) * 0.42
		var knee := ray * radius * 1.36 + Vector3.UP * 0.76
		var tip := ray * (3.41 + 0.48 * cos(i * 4.37)) + Vector3.DOWN * 0.26
		var high := ray * radius * 0.62 + Vector3.UP * (4.4 + sin(3.77 * i))
		for s: float in [-1, 1]:
			var edge := ray * radius + side * s + Vector3.DOWN * 0.35
			m.face(high, knee, edge, BARK)
			m.face(edge, knee, tip, BARK.darkened(0.19))
		if i % 2 == 0:
			m.stone(ray * 2.45 - Vector3.UP * 0.45, Vector3(2.31, 1.69, 1.75), Color("#484553"), 1.9 * i, MOSS)
	for i in 4:
		var ray := _ray(2.4 * i + variant * 0.8)
		var start := Vector3.UP * (4.1 + 1.15 * i)
		var elbow := start + ray * 2.23 + Vector3.UP * 0.49
		m.tube(start, elbow, 0.34, 0.18, BARK, 5)
		m.tube(elbow, elbow + ray * 1.25 - Vector3.UP * 0.16, 0.18, 0.054, BARK.lightened(0.19), 4)


# Les pans de chaque étage se recouvrent, avec une cassure au milieu des rameaux.
# Le bord inférieur reste sombre sous la neige. Seules les pointes suivent le vent.
static func _crown(m: Shape, foot: Vector3, height: float, width: float, variant: int, snow: bool, near: bool) -> void:
	var levels := 7 if near else 5
	var count := 9 if near else 6
	var needle := Color("#226256") if variant % 2 == 0 else Color("#1c5357")
	var fall := 0.16 if snow else (0.394 if near else 0.24) + 0.034 * (variant % 3)
	for j in levels:
		var t := float(j) / (levels - 1)
		var y := lerpf(fall, 0.84, t)
		var center := foot + Vector3.UP * height * y
		var peak := center + Vector3.UP * height * minf(1.0 - y, 0.18)
		var span := width * (1.0 - 0.61 * t)
		var tint := needle.lerp(Color("#73a55b"), 0.12 + 0.39 * t)
		var cap := Color("#adcce8").lerp(Color("#fff9f1"), t) if snow else tint
		var phase := variant * 1.7 + j * 2.24
		var step := TAU / count
		var flex := 0.085 + 0.085 * t
		for i in count:
			var a := phase + i * step
			var axis := _ray(a)
			var spread := span * (0.90 + 0.16 * sin(3.3 * i + phase))
			var drop := height * (0.044 + 0.029 * cos(1.82 * i + phase))
			var tip := center + axis * spread - Vector3.UP * drop
			var a0 := center + _ray(a - step * 0.5) * span * 0.61
			var a1 := center + _ray(a + step * 0.5) * span * 0.61
			var back := tip.lerp(peak, 0.46) + axis * (0.24 * spread)
			m.face(peak, a0, back, cap)
			m.face(peak, back, a1, cap.lightened(0.065))
			m.face(a0, tip, back, cap.darkened(0.10), Vector3(0, flex, 0))
			m.face(back, tip, a1, cap, Vector3(0, flex, 0))
			m.face(a0, center, tip, SHADOW, Vector3(0, 0, flex))
			m.face(tip, center, a1, SHADOW, Vector3(flex, 0, 0))
			if not near:
				continue
			var side := axis.cross(Vector3.UP) * (0.17 * span)
			for s: float in [-1, 1]:
				var finger := tip + side * s + Vector3.UP * (0.05 * spread)
				var joint := back.lerp(a0 if s < 0 else a1, 0.60)
				var notch := tip.lerp(back, 0.33)
				m.face(joint, finger, notch, cap.darkened(0.12), Vector3(0, flex, 0))
				m.face(notch, finger, tip, needle if snow else tint, Vector3(0, flex, flex))


static func _understory(m: Shape, flowers: bool, foot := Vector3.ZERO) -> void:
	for i in 5:
		var root := foot + Vector3(0.29 * cos(4.1 * i), 0, (i - 2) * 0.74)
		if not flowers:
			m.stone(root - Vector3.UP * 0.29, Vector3(1.74, 0.95 + 0.53 * cos(i * 2.2), 1.45),
				Color("#494754"), i * 1.9, MOSS)
		for j in 7:
			var tip := root + _ray(j * 2.4 + i) * 0.81 + Vector3.UP * (0.93 + 0.49 * sin(j * 1.7))
			m.leaf(root, tip, 0.23, MOSS.lerp(Color("#225d44"), 0.12 * j), Vector2(0, 0.08))
		if flowers:
			var stalk := Vector3(0.12 * cos(i), 1.75 + 0.58 * sin(i * 2.1), 0.11)
			var petals := Color("#f3b443") if i < 2 else Color("#ff95cc")
			for j in 6:
				var base := root + stalk * (0.52 + j * 0.08)
				var ray := _ray(i + 2.4 * j)
				m.face(base, base + ray * 0.26, base + Vector3.UP * 0.27, petals.lightened(j * 0.065))
				m.face(base, base + ray * 0.26, base + ray * 0.22 - Vector3.UP * 0.12, petals)
			m.tube(root, root + stalk, 0.031, 0.017, Color("#6a922e"), 3)


# Une petite touffe inclinée selon la route. Les réservations des balises et
# des bornes restent prioritaires, y compris au raccord entre deux paysages.
static func _verge(m: Shape, flowers: bool) -> void:
	for i in 9:
		var root := Vector3(0.13 * cos(2.7 * i), -0.08, (i - 4.0) * 0.44)
		var height := 0.69 + 0.27 * sin(i * 1.7)
		for j in 6:
			var ray := _ray(i * 2.7 + j * 2.4)
			var tip := root + ray * 0.46 + Vector3.UP * height * (0.64 + 0.32 * cos(j))
			m.leaf(root, tip, 0.134, Color("#447e48").lerp(Color("#b1c745"), j / 5.0), Vector2(0, 0.06))
		if flowers and i % 3 != 1:
			var bud := root + Vector3(0.14, 1.07 * height, 0)
			m.tube(root, bud, 0.021, 0.014, MOSS, 3)
			for j in 5:
				var axis := _ray(i + j * TAU / 5)
				var end := bud + axis * 0.16 + Vector3.UP * 0.08
				var side := axis.cross(Vector3.UP) * 0.103
				m.face(bud, end - side, end + side, Color("#ffde44"))
		elif not flowers and i % 3 == 2:
			m.stone(root - Vector3.UP * 0.20, Vector3(0.83, height, 1.34), Color("#484553"), 1.9 * i, MOSS)
