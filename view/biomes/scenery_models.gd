extends RefCounted
## Modèles originaux. Les détails d'un même objet partagent le pigment et le maillage.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const BARK := Color("#765347")
const WOOD := Color("#a98061")
const NEEDLES := Color("#365e58")
const LEAVES := Color("#638654")
const STONE := Color("#858b7c")
const Flora := preload("res://view/biomes/ground_flora.gd")
const Alpine := preload("res://view/biomes/alpine_scenery.gd")
const Coastal := preload("res://view/biomes/coastal_scenery.gd")
const Arid := preload("res://view/biomes/arid_scenery.gd")
const Canyon := preload("res://view/biomes/canyon_models.gd")
const Town := preload("res://view/biomes/town_scenery.gd")
const HUB := Vector3(0, 5.85, 2.36)
const SAIL_RADIUS := 3.86
const WALL_LENGTH := 20.0


static func make(key: String) -> ArrayMesh:
	if key.begins_with("canyon_"):
		return Canyon.make(key)
	match key:
		"meadow_bloom", "meadow_wheat", "heather", "sea_pink": return Flora.patch(key)
		"wild_rose", "bilberry": return Flora.bramble(key == "bilberry")
		"fern_bank": return Flora.fern()
		"mushroom_ring": return Flora.mushrooms()
		"forest_log": return _log()
		"road_reflector": return _road_reflector()
		"oak": return _oak()
		"cypresses": return _cypresses()
		"paddock": return _paddock()
		"hay_bales": return _hay()
		"dry_wall": return _wall()
		"windmill": return _mill()
		"mill_sails": return _sails()
		"farm_barn": return _cottage(true)
		"flower_cottage": return _cottage(false, Color("#155beb"))
		"village_well": return _well()
		"village_cottage": return _cottage(false)
		"village_garden", "street_tree", "market_kiosk": return Town.make(key)
		"window_planter": return _planter()
		"cityTowerAnnex": return _arcade()
	var mesh := Arid.make(key)
	if not mesh:
		mesh = Coastal.make(key)
	return mesh if mesh else Alpine.make(key)

static func _road_reflector() -> ArrayMesh:
	var m := Shape.new()
	m.box(Vector3.UP * 0.42, Vector3(0.15, 0.84, 0.12), Color("#c0bba9"))
	m.box(Vector3.UP * 0.78, Vector3(0.16, 0.20, 0.13), Color("#484a4b"))
	for side: float in [-1.0, 1.0]:
		m.lamp_box(Vector3(0, 0.78, side * 0.071), Vector3(0.116, 0.118, 0.018),
			Color("#ffcf82") if side > 0.0 else Color("#dddcca"), Shape.Lens.REFLECTOR)
	return m.mesh()


static func _hay() -> ArrayMesh:
	var m := Shape.new()
	var honey := Color("#efad3f")
	for i in 3:
		var center := Vector3(-0.74 + 1.48 * i, 0.68, 0.0) if i < 2 else Vector3(0.0, 1.84, 0.03)
		var axis := Vector3(0.22 * (i - 1), 0.0, 1.0).normalized()
		var right := Vector3.UP.cross(axis)
		var rim := PackedVector3Array()
		for j in 8:
			var along := [-0.69, -0.57, -0.46, -0.42, 0.39, 0.43, 0.59, 0.71][j] as float
			var edge := PackedVector3Array()
			for k in 11:
				var a := TAU * k / 11.0
				var w := 0.70 + 0.043 * sin(2.4 * k + i) - (0.13 if j in [0, 7] else 0.0)
				edge.append(center + axis * along + (right * cos(a) + Vector3.UP * sin(a)) * w)
			if j == 0:
				m.cap(edge, center + axis * along, honey, false)
			else:
				m.bands(rim, edge, BARK if j in [3, 5] else honey.lightened(0.039 * (j % 4)))
			rim = edge
		var face := center + axis * 0.71
		m.cap(rim, face, honey, true)
		var last := face
		for j in range(1, 21):
			var edge := face + (right * cos(j * 0.73) + Vector3.UP * sin(j * 0.73)) * j * 0.025
			m.tube(last, edge, 0.026, 0.027, WOOD, 3)
			last = edge
	return m.mesh()

static func _mill() -> ArrayMesh:
	var m := Shape.new()
	var plaster := Color("#f1cb91")
	var tile := Color("#d94939")
	var rim := Shape.ring(Vector3.DOWN * 1.65, Vector2.ONE * 2.36, 10)
	var profile := [Vector2(2.19, 0.48), Vector2(1.65, 5.08), Vector2(1.79, 6.24),
		Vector2(2.15, 6.36), Vector2(2.05, 6.62), Vector2(1.36, 7.65), Vector2(0.34, 8.29)]
	var inks := [STONE, plaster, plaster.lightened(0.13), BARK, tile.darkened(0.24), tile, tile.lightened(0.12)]
	for i in profile.size():
		var edge := Shape.ring(Vector3.UP * profile[i].y, Vector2.ONE * profile[i].x, 10, 0.034 * i)
		m.bands(rim, edge, inks[i])
		rim = edge
	m.cap(rim, Vector3.UP * 8.53, tile, true)
	m.box(Vector3(0, 1.05, 2.08), Vector3(1.18, 2.1, 0.27), BARK)
	m.lamp_box(Vector3(0, 1.48, 2.23), Vector3(0.45, 0.46, 0.06), Color("#ffcd68"), Shape.Lens.WINDOW)
	for s: float in [-1, 1]:
		m.lamp_box(Vector3(1.92 * s, 2.87, 0), Vector3(0.18, 0.96, 0.62), Color("#ffd782"), Shape.Lens.WINDOW)
		m.stone(Vector3(s * 1.24, -0.08, 1.57), Vector3(1.56, 1.04, 1.35), LEAVES, s, Flora.GREEN)
		for j in 3:
			Flora.bouquet(m, Vector3(s * (0.98 + j * 0.27), 0.79, 1.94), 0.23, Flora.PETALS[j], 0.0)
	for i in 10:
		var angle := i * TAU / 10
		var ray := Vector3(cos(angle), 0, sin(angle))
		m.tube(ray * 1.79 + Vector3.UP * 4.93, ray * 1.6 + Vector3.UP * 5.14, 0.14, 0.11, BARK, 5)
	m.bands(Shape.ring(Vector3.UP * 4.69, Vector2.ONE * 1.85, 10, 0.06),
		Shape.ring(Vector3.UP * 4.94, Vector2.ONE * 1.86, 10, 0.06), tile)
	m.lamp_box(Vector3(0, 3.34, 1.88), Vector3(0.64, 0.88, 0.13), Color("#ffcd68"), Shape.Lens.WINDOW)
	for side: int in [-1, 1]:
		m.box(Vector3(side * 0.51, 3.32, 1.86), Vector3(0.31, 0.97, 0.14), Color("#3d9484"))
	m.tube(HUB - Vector3.BACK * 0.88, HUB, 0.26, 0.24, BARK, 8)
	return m.mesh()

static func _sails() -> ArrayMesh:
	var m := Shape.new()
	var linen := Color("#fff1ba")
	for i in 4:
		var ray := Vector3.UP.rotated(Vector3.BACK, PI * 0.5 * i)
		var side := ray.cross(Vector3.BACK)
		m.tube(Vector3.ZERO, ray * (SAIL_RADIUS - 0.18), 0.105, 0.064, BARK, 5)
		var a := ray * 0.91
		var b := ray * (SAIL_RADIUS - 0.23)
		var c := b + side * 0.92
		var d := a + side * 0.51
		m.quad(a, b, c, d, linen)
		m.tube(c, d, 0.04, 0.04, WOOD, 4)
		for j in 6:
			var t := j * 0.20
			m.tube(a.lerp(b, t), d.lerp(c, t), 0.03, 0.032, WOOD, 4)
	m.tube(Vector3.FORWARD * 0.12, Vector3.BACK * 0.25, 0.39, 0.23, Color("#cf503a"), 8)
	return m.mesh()

static func _wall() -> ArrayMesh:
	var m := Shape.new()
	for i in 10:
		var z := (i - 4.5) * WALL_LENGTH / 10.0
		m.box(Vector3(0.0, 0.16, z), Vector3(0.50, 0.62, WALL_LENGTH / 10.0), STONE.darkened(0.40))
	for level in 3:
		var count := 26 - level % 2
		var joint := -WALL_LENGTH * 0.5 + 0.035
		for i in count:
			var next := -WALL_LENGTH * 0.5 + (i + 1) * WALL_LENGTH / count
			next += 0.16 * sin(i * 2.4 + level * 1.7) if i < count - 1 else -0.035
			var z := (joint + next) * 0.5
			var block := STONE.lerp(Color("#a69b83"), 0.19 * posmod(i + 3 * level, 5))
			var cap := LEAVES.darkened(0.12) if level == 2 and i % 8 == 3 else block.lightened(0.09)
			var base := Vector3(0.036 * sin(i * 2.8), level * 0.23 - 0.085, z)
			var size := Vector3(0.80 - level * 0.075, 0.31 + 0.045 * cos(i * 2.8), next - joint + 0.05)
			m.stone(base, size, block, 0.8 * (i + level), cap)
			if level == 2 and i % 4 == 2:
				var tuft := base + Vector3.UP * 0.25
				for j in 5:
					var ray := Vector3.RIGHT.rotated(Vector3.UP, j * 2.4)
					m.leaf(tuft, tuft + ray * 0.52 + Vector3.UP * 0.15, 0.21, LEAVES, Vector2(0, 0.08))
				Flora.bouquet(m, tuft + Vector3.UP * 0.17, 0.19, Flora.PETALS[i % 3], 0.05)
			joint = next
	return m.mesh()

static func _cottage(barn: bool, door := BARK) -> ArrayMesh:
	var m := Shape.new()
	var plaster := Color("#ffcf90") if not barn else Color("#c94938")
	var roof := Color("#bb4f46") if not barn else Color("#346475")
	var body := Vector3(3.92, 3.2, 3.3) * (1.31 if barn else 1.0)
	var front := body.z * 0.5
	m.box(Vector3.UP * body.y * 0.5, body, plaster)
	m.box(Vector3(0, 0.17, 0), Vector3(body.x + 0.21, 0.34, body.z + 0.21), STONE)
	m.box(Vector3(0, 1.07, front + 0.055), Vector3(1.75 if barn else 0.87, 2.14, 0.11), door)
	for x: float in [-0.5, 0.5]:
		m.box(Vector3(x * body.x, 0.5 * body.y, front + 0.047), Vector3(0.16, body.y, 0.19), BARK)
		m.tube(Vector3(x * (body.x - 0.35), body.y - 0.45, front), Vector3(x * (body.x - 0.61), body.y - 0.05, front + 0.30), 0.071, 0.069, WOOD, 4)
		var window := Vector3(x * body.x * 0.67, body.y * 0.62, front + 0.058)
		if x > 0.0 or not barn:
			m.lamp_box(window, Vector3(0.77, 0.92, 0.10), Color("#e6bc84") if x < 0.0 else Color("#f7d599"), Shape.Lens.WINDOW)
		else:
			m.box(window, Vector3(0.77, 0.92, 0.10), Color("#678b8b"))
		m.box(window + Vector3.BACK * 0.066, Vector3(0.065, 0.88, 0.060), plaster.lightened(0.13))
		m.box(window + Vector3.BACK * 0.067, Vector3(0.74, 0.067, 0.05), plaster.lightened(0.09))
		for edge: float in [-1, 1]:
			m.box(window + Vector3(edge * 0.51, 0.0, 0.03), Vector3(0.24, 0.98, 0.11), LEAVES.darkened(0.25), 0.10 * edge)
		if not barn:
			m.box(window + Vector3(0, -0.59, 0.15), Vector3(0.88, 0.20, 0.36), WOOD)
			for i in 4:
				m.oval(window + Vector3(-0.31 + i * 0.20, -0.46 + 0.03 * (i % 2), 0.19), Vector3(0.12, 0.13, 0.10),
					Color("#d17076").lightened(0.08 * (i % 3)), 5)
	var ridge := Vector3.UP * body.y
	var rise := 1.19 if not barn else 1.51
	_roof(m, ridge, body.x + 0.46, body.z + 0.51, rise, roof)
	for side: float in [-1, 1]:
		var wall := ridge + Vector3(0, 0, side * front)
		m.face(wall + Vector3.LEFT * (body.x * 0.50), wall + Vector3.UP * rise, wall + Vector3.RIGHT * (body.x * 0.50), plaster.darkened(0.10))
	if barn:
		for s: float in [-1, 1]:
			m.tube(Vector3(-0.83, 1.02 - 0.95 * s, front + 0.16), Vector3(0.83, 1.02 + 0.95 * s, front + 0.16), 0.085, 0.085, Color("#ffdda4"), 4)
			for j in 3:
				m.lamp_box(Vector3(s * (body.x * 0.5 + 0.05), 2.53, 1.27 * (j - 1)), Vector3(0.12, 0.93, 0.72), Color("#ffc069"), Shape.Lens.WINDOW)
		m.box(ridge + Vector3.UP * 1.78, Vector3(0.83, 0.92, 0.83), plaster)
		_roof(m, ridge + Vector3.UP * 2.17, 1.13, 1.14, 0.56, roof)
	else:
		m.box(Vector3(0.90, body.y + 0.93, -0.71), Vector3(0.43, 1.43, 0.48), roof.darkened(0.19))
		m.box(Vector3(0.90, body.y + 1.66, -0.71), Vector3(0.53, 0.17, 0.57), roof.darkened(0.22))
	return m.mesh()

static func _well() -> ArrayMesh:
	var m := Shape.new()
	var ring := Shape.ring(Vector3.ZERO, Vector2(0.97, 0.97), 8, 0.2)
	for level in 3:
		for i in ring.size():
			var angle := 0.39 * (level % 2)
			var piece := ring[i].rotated(Vector3.UP, angle) + Vector3.UP * (0.29 * level)
			m.box(piece + Vector3.UP * 0.17, Vector3(0.77, 0.33, 0.26), STONE.lightened(0.08 * (i % 4)), -i * TAU / 8 + PI / 2 - angle)
	m.tube(Vector3.UP * 0.07, Vector3.UP * 0.14, 0.83, 0.83, Color("#385b60"), 8)
	for x: float in [-0.93, 0.93]:
		m.box(Vector3(x, 1.63, 0), Vector3(0.15, 3.26, 0.15), BARK)
	m.tube(Vector3(-0.95, 1.62, 0), Vector3(0.95, 1.62, 0), 0.12, 0.12, WOOD)
	m.tube(Vector3(0, 1.62, 0.1), Vector3(0, 0.64, 0.1), 0.025, 0.025, Color("#c9ac79"), 4)
	m.tube(Vector3(0, 0.43, 0.1), Vector3(0, 0.70, 0.1), 0.15, 0.19, Color("#718380"))
	_roof(m, Vector3(0, 2.91, 0), 2.86, 2.42, 0.85, Color("#8e514a"))
	return m.mesh()

static func _planter() -> ArrayMesh:
	var m := Shape.new()
	m.box(Vector3.UP * 0.19, Vector3(1.47, 0.38, 0.57), Color("#bc7f60"))
	m.box(Vector3.UP * 0.37, Vector3(1.58, 0.12, 0.65), Color("#db9b74"))
	m.box(Vector3.UP * 0.44, Vector3(1.37, 0.04, 0.48), BARK)
	for i in 9:
		var x := -0.64 + 0.16 * i
		var root := Vector3(x, 0.44, 0.07 * sin(i * 2.3))
		var tip := root + Vector3(0.05 * cos(i * 3.6), 0.31 + 0.14 * sin(i * 1.8), 0.13 * cos(i * 3.6))
		m.leaf(root, tip + Vector3(0.09, -0.14, -0.16), 0.12, LEAVES, Vector2(0, 0.10))
		m.leaf(root, tip + Vector3(-0.10, -0.16, 0.17), 0.10, LEAVES.darkened(0.19), Vector2(0, 0.09))
		m.tube(root, tip, 0.02, 0.019, LEAVES, 4, Vector2(0, 0.13))
		m.tube(tip - Vector3.UP * 0.04, tip + Vector3.UP * 0.08, 0.10, 0.078,
			Color("#d96876") if i % 3 == 1 else Color("#ecb3a0"), 5, Vector2(0.11, 0.16))
	return m.mesh()


static func _log() -> ArrayMesh:
	var m := Shape.new()
	var rim := PackedVector3Array()
	var center := Vector3.ZERO
	for i in 7:
		center = Vector3(-1.54 + 0.51 * i, 0.44 + 0.052 * sin(i), 0.15 * cos(0.65 * i))
		var edge := PackedVector3Array()
		for j in 9:
			var a := TAU * j / 9.0
			var radius := 0.51 - 0.015 * i + 0.042 * sin(2.4 * j)
			edge.append(center + Vector3(0.068 * sin(i + j), cos(a) * radius, sin(a) * radius))
		if i == 0 or i == 6:
			var cut := PackedVector3Array()
			for point in edge:
				cut.append(point.lerp(center, 0.17))
			m.bands(edge, cut, BARK)
			m.cap(cut, center, Color("#f0ad65"), i == 0)
		if i > 0:
			m.bands(edge, rim, BARK.lightened(0.043 * (i % 3)))
		rim = edge
		var moss := center + Vector3.UP * 0.34
		m.stone(moss, Vector3(0.92, 0.26, 0.89), NEEDLES, i, LEAVES)
		if i in [1, 2, 5]:
			Flora.cap(m, moss + Vector3.UP * 0.17, 0.56 - 0.04 * i, 3.3 * i)
		if i % 2:
			m.stone(center + Vector3.BACK * 0.35, Vector3(0.49, 0.14, 0.58), WOOD, i, Color("#f7bc84"))
	m.tube(Vector3(0.18, 0.36, -0.1), Vector3(0.61, 1.13, -0.53), 0.18, 0.09, BARK, 5)
	return m.mesh()

static func _arcade() -> ArrayMesh:
	var m := Shape.new()
	var brick := Color("#ad807d")
	var band := Color("#d1b3a5")
	m.box(Vector3(0, 3.07, 0), Vector3(5.28, 6.14, 4.65), brick)
	m.box(Vector3(0, 6.29, 0), Vector3(5.55, 0.31, 4.86), band)
	m.box(Vector3(0, 6.63, -0.67), Vector3(2.48, 0.52, 1.44), brick.darkened(0.17))
	for y: float in [0.26, 2.37, 4.17, 5.94]:
		m.box(Vector3(0, y, 0), Vector3(5.38, 0.15, 4.83), band)
	for i in 4:
		var x := -1.96 + i * 1.31
		for row in 2:
			var center := Vector3(x, 3.29 + 1.72 * row, 2.37)
			m.box(center, Vector3(0.91, 1.21, 0.06), band)
			m.box(center + Vector3.BACK * 0.04, Vector3(0.74, 1.04, 0.06), Color("#4d667c"))
			m.box(center + Vector3(0, -0.68, 0.17), Vector3(1.02, 0.10, 0.36), band)
		var base := Vector3(x, 1.14, 2.39)
		m.box(base, Vector3(1.20, 1.64, 0.14), Color("#365d64"))
		m.box(base + Vector3(0, 0.91, 0.17), Vector3(1.24, 0.24, 0.45), LEAVES.darkened(0.13))
		m.box(base + Vector3(0, -0.20, 0.095), Vector3(1.12, 0.066, 0.12), band)
	return m.mesh()

static func _roof(m: Shape, ridge: Vector3, width: float, depth: float, rise: float, tile: Color) -> void:
	var high_front := ridge + Vector3(0, rise, depth * 0.5)
	var high_back := ridge + Vector3(0, rise, -depth * 0.5)
	for side: float in [-1, 1]:
		var low_front := ridge + Vector3(side * width * 0.5, 0, depth * 0.5)
		var low_back := low_front - Vector3.BACK * depth
		for i in 5:
			var t := i / 5.0
			var span := 0.21
			m.quad(high_front.lerp(low_front, t), high_back.lerp(low_back, t),
				high_back.lerp(low_back, t + span), high_front.lerp(low_front, t + span), tile.lightened(0.036 * (i % 3)))
		m.tube(low_front, high_front, 0.065, 0.06, WOOD, 4)
		m.tube(low_back, high_back, 0.065, 0.06, WOOD, 4)
	m.tube(high_front, high_back, 0.09, 0.09, tile.darkened(0.22), 5)


# Les trois silhouettes se détachent à des distances différentes dans les prés.
static func _oak() -> ArrayMesh:
	var m := Shape.new()
	var fork := Vector3(0.57, 2.98, 0)
	m.tube(Vector3.DOWN * 0.94, fork, 0.97, 0.61, BARK, 8)
	for i in 7:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, 2.4 * i)
		var knee := fork + ray * (2.68 - 0.25 * i) + Vector3.UP * (0.32 + 0.54 * i)
		var top := knee + ray * (1.21 - 0.19 * i) + Vector3.UP * (1.63 + 0.28 * i)
		var leaves := Color("#376d51").lerp(Color("#b2be48"), 0.105 * i)
		m.tube(fork, knee, 0.52, 0.35, BARK, 5)
		m.tube(knee, top, 0.39, 0.21, BARK.lightened(0.11), 5)
		m.oval(top, Vector3(2.6, 1.65, 2.63), leaves, 7, i)
		m.oval(top + ray * 1.51 + Vector3.UP * 0.61, Vector3(1.69, 1.3, 1.73), leaves.lightened(0.17), 6, i)
	return m.mesh()


static func _cypresses() -> ArrayMesh:
	var m := Shape.new()
	for i in 4:
		var base := Vector3(0.46 * sin(i * 2.62), 0, (i - 1.5) * 2.95)
		var h := 10.36 + 2.5 * cos(i * 1.85)
		m.tube(base - Vector3.UP * 3.2, base + Vector3.UP * 3.1, 0.48, 0.24, BARK, 5)
		var root := Shape.ring(base + Vector3.UP * 1.24, Vector2.ONE * 0.74, 6)
		var widest := Shape.ring(base + Vector3.UP * 3.4, Vector2.ONE * 1.34, 6, 0.34)
		var high := Shape.ring(base + Vector3.UP * (h * 0.72), Vector2.ONE * 0.82, 6, 0.62)
		m.bands(root, widest, Color("#243942"))
		m.bands(widest, high, Color("#31584a"))
		m.cap(high, base + Vector3(0.36, h, 0), Color("#658346"), true)
	return m.mesh()


static func _paddock() -> ArrayMesh:
	var m := Shape.new()
	for i in 5:
		var z := (i - 2) * 2.56
		m.box(Vector3(0, 0.31, z), Vector3(0.25, 2.14, 0.24), WOOD)
		m.box(Vector3(0, 1.36, z), Vector3(0.26, 0.11, 0.25), Color("#edb66a"))
		if i == 4:
			continue
		for h: float in [0.51, 1.04]:
			m.box(Vector3(0.11, h, z + 1.28), Vector3(0.16, 0.20, 2.57), BARK.lightened(0.16))
		var root := Vector3(-0.49, 0, z + 1.05)
		m.oval(root, Vector3(0.69, 0.84 + 0.27 * cos(4.0 * i), 1.61), LEAVES, 5, i)
		m.oval(root + Vector3(0.22, 0.08, 0.77), Vector3(0.61, 0.65, 0.94), LEAVES.lightened(0.18), 5, i)
	return m.mesh()
