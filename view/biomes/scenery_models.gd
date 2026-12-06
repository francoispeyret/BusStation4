extends RefCounted
## Modèles originaux. Les détails d'un même objet partagent le pigment et le maillage.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const BARK := Color("#765347")
const WOOD := Color("#a98061")
const NEEDLES := Color("#365e58")
const LEAVES := Color("#638654")
const STONE := Color("#858b7c")
const SNOW := Color("#d9ece8")
const WALL_LENGTH := 20.0

static func make(key: String) -> ArrayMesh:
	match key:
		"meadow_bloom": return _tufts(Color("#788c47"), Color("#e9c66c"), Color("#d26458"), 0.67, 8)
		"meadow_wheat": return _tufts(Color("#8b8b49"), Color("#e5bf74"), Color("#c89e56"), 0.95, 10)
		"heather": return _tufts(Color("#527456"), Color("#a5688e"), Color("#d4a0ab"), 0.55, 7)
		"mesa_scrub": return _tufts(Color("#688983"), Color("#adab69"), Color("#d7c590"), 0.62, 7)
		"oasis_reeds": return _tufts(Color("#7f955e"), Color("#c19562"), Color("#a88057"), 1.08, 11)
		"dune_grass": return _tufts(Color("#a49158"), Color("#e2cb87"), Color("#c5ad70"), 0.79, 10)
		"snow_grass": return _tufts(Color("#829b9a"), Color("#b9aaa0"), Color("#dddbd0"), 0.47, 6)
		"road_reflector": return _road_reflector()
		"hay_bales": return _hay()
		"dry_wall": return _wall()
		"farm_barn": return _cottage(true)
		"village_well": return _well()
		"village_cottage": return _cottage(false)
		"village_garden": return _garden()
		"window_planter": return _planter()
		"fern_bank": return _fern()
		"forest_log": return _log()
		"mushroom_ring": return _mushrooms()
		"mesa_hoodoo": return _hoodoo()
		"sandstone_scree": return _stones(Color("#b67661"), Color("#dc9d79"))
		"desert_ruin": return _ruin()
		"oasis_palm": return _palm()
		"lifeguard_station": return _lifeguard()
		"driftwood": return _driftwood()
		"beach_stones": return _stones(Color("#a07976"), Color("#d2ad98"))
		"channel_buoy": return _buoy()
		"bridge_pier": return _pier()
		"bridge_pennant": return _pennant()
		"market_kiosk": return _kiosk()
		"cityTowerAnnex": return _arcade()
		"street_tree": return _street_tree()
		"snow_rack": return _ski_rack()
		"snow_rocks": return _stones(Color("#5e7a8a"), SNOW)
	return null

static func _tufts(stems: Color, seed: Color, accent: Color, height: float, count: int) -> ArrayMesh:
	var m := Shape.new()
	for i in count:
		var angle := i * 2.4
		var ray := Vector3(cos(angle), 0, sin(angle))
		var root := ray * (0.04 + 0.036 * i)
		var tall := height * (1.0 - 0.43 * float(i) / count)
		var joint := root + ray * 0.11 + Vector3.UP * (0.48 * tall)
		var tip := root + ray * (0.17 + 0.034 * (i % 3)) + Vector3.UP * tall
		m.leaf(root, joint + ray * 0.15, 0.038, stems, Vector2(0, 0.09))
		m.leaf(root, joint + Vector3(-ray.z, 0.08, ray.x) * 0.18, 0.028, stems.lightened(0.10), Vector2(0, 0.10))
		m.tube(root, joint, 0.018, 0.011, stems.darkened(0.13), 3, Vector2(0, 0.06))
		m.tube(joint, tip, 0.011, 0.009, stems, 3, Vector2(0.06, 0.16))
		m.tube(tip - Vector3.UP * 0.06, tip + Vector3.UP * 0.065, 0.038, 0.021,
			accent if i % 3 == 0 else seed, 4, Vector2(0.13, 0.18))
	return m.mesh()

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
	var gold := Color("#cea45d")
	for center: Vector3 in [Vector3(-0.68, 0.57, 0.24), Vector3(0.62, 0.57, 0.13), Vector3(0.02, 1.51, 0.12)]:
		var axis := Vector3(0.13, 0.0, 0.48)
		m.tube(center - axis, center + axis, 0.57, 0.57, gold, 9)
		var face := center + axis * 1.001
		m.tube(face, face + axis * 0.035, 0.38, 0.33, gold.darkened(0.15), 8)
		m.tube(face + axis * 0.036, face + axis * 0.045, 0.23, 0.18, gold.lightened(0.21), 7)
		for tie: float in [-0.69, 0.65]:
			m.tube(center + axis * (tie - 0.025), center + axis * (tie + 0.028), 0.582, 0.582, BARK.lightened(0.20), 9)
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
			joint = next
	return m.mesh()

static func _cottage(barn: bool) -> ArrayMesh:
	var m := Shape.new()
	var plaster := Color("#cbaa85") if not barn else Color("#a68065")
	var roof := Color("#9b6154") if not barn else Color("#746671")
	var body := Vector3(3.92, 3.2, 3.3) * (1.31 if barn else 1.0)
	var front := body.z * 0.5
	m.box(Vector3.UP * body.y * 0.5, body, plaster)
	m.box(Vector3(0, 0.17, 0), Vector3(body.x + 0.21, 0.34, body.z + 0.21), STONE)
	m.box(Vector3(0, 1.07, front + 0.055), Vector3(1.31 if barn else 0.87, 2.14, 0.11), BARK)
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
	if not barn:
		m.box(Vector3(0.90, body.y + 0.93, -0.71), Vector3(0.43, 1.43, 0.48), roof.darkened(0.19))
		m.box(Vector3(0.90, body.y + 1.66, -0.71), Vector3(0.53, 0.17, 0.57), roof.darkened(0.22))
	return m.mesh()

static func _garden() -> ArrayMesh:
	var m := Shape.new()
	for side: float in [-1, 1]:
		m.box(Vector3(0, 0.13, side * 0.43), Vector3(2.61, 0.27, 0.19), STONE.lightened(0.17))
		m.box(Vector3(side * 1.24, 0.13, 0), Vector3(0.17, 0.27, 0.85), STONE.lightened(0.14))
	m.box(Vector3(0.0, 0.215, 0), Vector3(2.35, 0.10, 0.72), BARK.darkened(0.21))
	for i in 8:
		var center := Vector3(-1.04 + i * 0.29, 0.24, 0.073 * sin(i * 2.4))
		var height := 0.32 + 0.11 * (i % 3)
		var color := Color("#c9788e") if i % 2 == 0 else Color("#d6a96a")
		m.oval(center + Vector3.UP * 0.16, Vector3(0.23, 0.18, 0.25), LEAVES.lightened(0.06 * (i % 3)), 5)
		for j in 3:
			var tip := center + Vector3(0.11 * (j - 1), height + 0.05 * j, 0.11 * (j - 1))
			m.tube(center, tip, 0.014, 0.010, LEAVES, 3, Vector2(0, 0.11))
			m.tube(tip - Vector3.UP * 0.065, tip, 0.068, 0.055, color.lightened(0.12 * j), 5, Vector2(0.09, 0.11))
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

static func _fern() -> ArrayMesh:
	var m := Shape.new()
	for frond in 7:
		var angle := frond * 2.4
		var ray := Vector3(cos(angle), 0.0, sin(angle))
		var cross := Vector3(-ray.z, 0, ray.x)
		var previous := Vector3.ZERO
		var color := Color("#699c60").lerp(Color("#aeb56b"), float(frond % 3) * 0.26)
		for i in range(1, 7):
			var t := i / 6.0
			var point := ray * (t * (0.76 + 0.10 * (frond % 3))) + Vector3.UP * (0.17 * t + sin(t * PI) * (0.38 + 0.03 * frond))
			m.tube(previous, point, 0.025 - t * 0.019, 0.021 - t * 0.017, color, 3, Vector2(0.18 * (t - 1.0 / 6.0), 0.18 * t))
			for side: float in [-1, 1]:
				var tip := point + cross * side * (0.22 * sin(t * PI) + 0.034) + ray * 0.17 - Vector3.UP * 0.05
				m.leaf(point, tip, 0.095 * (1.05 - t) + 0.014, color, Vector2(0.18 * t, 0.23 * t))
			previous = point
	return m.mesh()

static func _log() -> ArrayMesh:
	var m := Shape.new()
	var root := Vector3(-1.48, 0.41, 0.16)
	var end := Vector3(1.40, 0.35, -0.24)
	m.tube(root, end, 0.42, 0.34, BARK, 8)
	var direction := (end - root).normalized()
	m.tube(end, end + direction * 0.037, 0.30, 0.295, WOOD.lightened(0.19), 8)
	m.tube(end + direction * 0.038, end + direction * 0.044, 0.188, 0.185, BARK.lightened(0.25), 7)
	m.tube(Vector3(0.18, 0.36, -0.1), Vector3(0.51, 0.89, -0.53), 0.18, 0.09, BARK, 5)
	for i in 5:
		m.stone(Vector3(-1.02 + i * 0.39, 0.68, 0.07 * sin(i * 3.2)), Vector3(0.66, 0.13, 0.44), NEEDLES, 0.5 * i, LEAVES)
	return m.mesh()

static func _mushrooms() -> ArrayMesh:
	var m := Shape.new()
	for i in 7:
		var angle := i * 2.4
		var root := Vector3(cos(angle), 0.0, sin(angle)) * (0.13 + i * 0.056)
		var h := 0.23 + 0.26 * (1.0 - absf(sin(i * 2.3)))
		var tip := root + Vector3.UP * h
		m.tube(root, tip, 0.06, 0.05, Color("#eed0a6"), 5)
		m.oval(tip, Vector3(h * 0.44, h * 0.30, h * 0.42), Color("#ba5d50") if i % 3 == 0 else Color("#bc8766"), 6, 0.3 * i)
	return m.mesh()

static func _hoodoo() -> ArrayMesh:
	var m := Shape.new()
	var palette := [Color("#a6615a"), Color("#d89b70"), Color("#af6658"), Color("#ecc187"), Color("#b47a68")]
	for i in 3:
		var root := Vector3(1.58 * (i - 1), 0, 0.41 * (i % 2))
		var tall := [2.83, 5.85, 3.92][i] as float
		var rim := Shape.ring(root, Vector2(1.05, 0.84) * (0.7 + 0.14 * i), 6, 0.82 * i)
		for layer in 5:
			var scale := [0.83, 0.57, 0.69, 0.51, 1.04][layer] as float
			var along := root + Vector3((i - 1) * 0.24 * layer, tall * (0.17 + 0.19 * layer), -0.12 * layer)
			var next := Shape.ring(along, Vector2(0.89, 0.72) * scale, 6, 0.82 * i + 0.09 * layer)
			m.bands(rim, next, palette[layer])
			rim = next
		m.cap(rim, root + Vector3((i - 1) * 0.93, tall + 0.21, -0.53), palette[3], true)
	return m.mesh()

static func _stones(stone: Color, cap: Color) -> ArrayMesh:
	var m := Shape.new()
	for i in 5:
		var angle := i * 2.4
		var span := float(i) * 0.14
		var size := 1.0 - 0.13 * i
		m.stone(Vector3(cos(angle) * span, 0, sin(angle) * span), Vector3(1.11, 0.68, 0.93) * size,
			stone.lightened(0.06 * i), 0.8 * i, cap)
	return m.mesh()

static func _ruin() -> ArrayMesh:
	var m := Shape.new()
	var tan := Color("#c98e69")
	for x: float in [-1.36, 1.36]:
		for i in 4:
			m.box(Vector3(x + 0.06 * sin(i * 1.2), (i + 0.5) * 0.53, 0), Vector3(0.80, 0.55, 1.08), tan.lightened(i * 0.053), 0.085 * sin(i * 2.3))
	for i in 7:
		var theta := (i + 0.5) * PI / 7.0
		var center := Vector3(1.36 * cos(theta), 2.12 + 1.36 * sin(theta), 0)
		var radial := Vector3(cos(theta), sin(theta), 0)
		var tangent := Vector3(-sin(theta), cos(theta), 0)
		var slab := [center - radial * 0.29 - tangent * 0.34, center + radial * 0.34 - tangent * 0.41,
			center + radial * 0.34 + tangent * 0.41, center - radial * 0.29 + tangent * 0.34]
		for side: float in [-1, 1]:
			var z := Vector3(0, 0, side * 0.54)
			m.quad(slab[0] + z, slab[1] + z, slab[2] + z, slab[3] + z, tan.lightened(0.08 * (i % 3)))
		for j in 4:
			var k := (j + 1) % 4
			m.quad(slab[j] - Vector3.BACK * 0.54, slab[k] - Vector3.BACK * 0.54, slab[k] + Vector3.BACK * 0.54, slab[j] + Vector3.BACK * 0.54, tan)
	m.stone(Vector3(-2.01, 0, 0.63), Vector3(1.08, 0.50, 0.86), tan, 0.4)
	return m.mesh()

static func _palm() -> ArrayMesh:
	var m := Shape.new()
	var previous := Vector3.ZERO
	for i in range(1, 10):
		var point := Vector3(0.012 * i * i, 0.59 * i, 0.05 * i)
		m.tube(previous, point, 0.26 - i * 0.014, 0.24 - i * 0.013, WOOD.lightened(0.025 * (i % 4)), 6)
		m.tube(point - Vector3.UP * 0.07, point, 0.277 - i * 0.014, 0.25 - i * 0.013, BARK, 6)
		previous = point
	var crown := previous
	for i in 11:
		var angle := i * 2.4
		var ray := Vector3(cos(angle), 0, sin(angle))
		var cross := Vector3(-ray.z, 0, ray.x)
		var stem := crown
		var reach := 1.39 + 0.91 * (1.0 - float(i) / 11)
		var color := Color("#537855").lerp(Color("#b2b969"), (i % 4) * 0.21)
		for j in range(1, 6):
			var t := j / 5.0
			var next := crown + ray * reach * t + Vector3.UP * (sin(t * PI) * 0.65 + t * (0.44 - i * 0.105))
			m.tube(stem, next, 0.064 - t * 0.041, 0.045 - t * 0.04, LEAVES, 4, Vector2(0.34 * (t - 0.2), 0.34 * t))
			for side: float in [-1, 1]:
				m.leaf(next, next + cross * side * (0.47 - 0.29 * t) + ray * 0.42 - Vector3.UP * (0.25 + 0.24 * t),
					0.154 - 0.083 * t, color, Vector2(0.34 * t, 0.39 * t))
			stem = next
	for i in 3:
		m.oval(crown + Vector3(0.26 * cos(i * 2.1), -0.14, 0.26 * sin(i * 2.1)), Vector3(0.19, 0.24, 0.17), BARK, 5)
	return m.mesh()

static func _lifeguard() -> ArrayMesh:
	var m := Shape.new()
	var blue := Color("#548f96")
	var trim := Color("#f0c897")
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.87, 0.87]:
			m.box(Vector3(x, 0.70, z), Vector3(0.16, 1.43, 0.16), BARK)
	m.box(Vector3(0, 1.43, 0.26), Vector3(2.85, 0.20, 2.96), WOOD)
	m.box(Vector3(0, 2.31, -0.20), Vector3(2.26, 1.66, 1.72), blue)
	m.box(Vector3(0.36, 2.32, 0.671), Vector3(0.57, 1.34, 0.08), blue.darkened(0.28))
	m.box(Vector3(-0.54, 2.49, 0.674), Vector3(0.72, 0.62, 0.11), trim)
	m.box(Vector3(-0.54, 2.49, 0.74), Vector3(0.58, 0.48, 0.06), Color("#366275"))
	m.lamp_box(Vector3(0.36, 3.00, 0.78), Vector3(0.34, 0.12, 0.17), Color("#ffe4b2"))
	for i in 6:
		m.box(Vector3(0.36, 0.12 + 0.22 * i, 2.14 - i * 0.13), Vector3(0.72, 0.15, 0.28), WOOD)
	_roof(m, Vector3(0, 3.09, -0.18), 2.84, 2.30, 0.77, Color("#d47d67"))
	return m.mesh()

static func _driftwood() -> ArrayMesh:
	var m := Shape.new()
	var pale := Color("#b08c78")
	m.tube(Vector3(-1.12, 0.19, -0.16), Vector3(1.27, 0.16, 0.11), 0.24, 0.18, pale, 6)
	m.tube(Vector3(-0.51, 0.18, -0.11), Vector3(-0.27, 0.66, 0.54), 0.14, 0.048, pale.darkened(0.22), 5)
	m.tube(Vector3(0.59, 0.16, 0.05), Vector3(0.38, 0.52, -0.43), 0.13, 0.043, pale, 5)
	for i in 3:
		m.stone(Vector3(-0.35 + i * 0.37, 0, 0.53 - i * 0.09), Vector3(0.33, 0.19, 0.30), pale.lightened(0.17), 0.4 * i)
	return m.mesh()

static func _buoy() -> ArrayMesh:
	var m := Shape.new()
	var red := Color("#b65255")
	var pearl := Color("#e5ddba")
	m.tube(Vector3.UP * -0.45, Vector3.UP * 0.16, 0.43, 0.65, red.darkened(0.14), 8)
	m.tube(Vector3.UP * 0.16, Vector3.UP * 0.43, 0.65, 0.48, pearl, 8)
	m.tube(Vector3.UP * 0.43, Vector3.UP * 0.84, 0.48, 0.22, red, 8)
	for i in 3:
		var ray := Vector3(cos(i * TAU / 3), 0, sin(i * TAU / 3))
		m.tube(ray * 0.29 + Vector3.UP * 0.69, ray * 0.15 + Vector3.UP * 1.43, 0.039, 0.033, red, 4)
	m.lamp_box(Vector3.UP * 1.46, Vector3(0.28, 0.24, 0.28), Color("#ff8d57"))
	m.tube(Vector3.UP * 1.58, Vector3.UP * 1.70, 0.21, 0.05, red, 6)
	return m.mesh()

static func _pier() -> ArrayMesh:
	var m := Shape.new()
	var concrete := Color("#8e9b9d")
	for x: float in [-6.0, 6.0]:
		m.box(Vector3(x, -4.25, 0), Vector3(2.19, 1.9, 2.38), concrete.darkened(0.26))
		m.box(Vector3(x, -2.29, 0), Vector3(1.46, 4.0, 1.71), concrete)
		m.box(Vector3(x, -0.42, 0), Vector3(2.47, 0.70, 2.30), concrete.lightened(0.16))
	return m.mesh()

static func _pennant() -> ArrayMesh:
	var m := Shape.new()
	m.tube(Vector3.ZERO, Vector3.UP * 3.61, 0.062, 0.047, Color("#9da9a7"), 5)
	m.oval(Vector3.UP * 3.61, Vector3(0.09, 0.11, 0.09), Color("#d9b971"), 5)
	var previous := Vector3(0, 3.48, 0)
	for i in range(1, 6):
		var t := i / 5.0
		var next := Vector3(1.29 * t, 3.48 - t * 0.11, 0.12 * sin(t * 3.9))
		var lower := next - Vector3.UP * (0.42 * (1.0 - t) + 0.02)
		var base := previous - Vector3.UP * (0.42 * (1.2 - t) + 0.02)
		var flex := 0.31 * t
		var earlier := 0.31 * (t - 0.2)
		m.face(previous, next, lower, Color("#d48952"), Vector3(earlier, flex, flex))
		m.face(previous, lower, base, Color("#dcac66"), Vector3(earlier, flex, earlier))
		previous = next
	return m.mesh()

static func _kiosk() -> ArrayMesh:
	var m := Shape.new()
	var paint := Color("#3a7776")
	m.box(Vector3(0, 1.05, -0.22), Vector3(2.56, 2.1, 1.51), paint)
	m.box(Vector3(0, 2.19, -0.21), Vector3(2.78, 0.23, 1.77), Color("#c58b67"))
	m.box(Vector3(0, 1.52, 0.558), Vector3(2.18, 0.89, 0.05), paint.darkened(0.39))
	m.box(Vector3(0, 1.05, 0.70), Vector3(2.33, 0.14, 0.43), WOOD.lightened(0.20))
	m.lamp_box(Vector3(0, 2.02, 0.62), Vector3(1.86, 0.08, 0.10), Color("#ffe8b6"))
	for i in 8:
		var x := -1.30 + 0.325 * i
		var a := Vector3(x, 2.19, 0.54)
		var b := a + Vector3.RIGHT * 0.325
		var c := b + Vector3(0, -0.27, 0.86)
		var d := a + Vector3(0, -0.27, 0.86)
		var color := Color("#d49773") if i % 2 == 0 else Color("#ebd1a5")
		m.face(a, b, c, color, Vector3(0, 0, 0.09))
		m.face(a, c, d, color, Vector3(0, 0.09, 0.09))
	for i in 5:
		m.box(Vector3(-0.76 + i * 0.34, 1.22, 0.72), Vector3(0.23, 0.19 + 0.10 * (i % 2), 0.23), Color("#e6b46f").lerp(Color("#b3625d"), 0.19 * i))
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

static func _street_tree() -> ArrayMesh:
	var m := Shape.new()
	m.box(Vector3.UP * 0.28, Vector3(1.59, 0.56, 1.61), Color("#a49e91"))
	m.box(Vector3.UP * 0.56, Vector3(1.68, 0.16, 1.71), Color("#c7beab"))
	m.box(Vector3.UP * 0.65, Vector3(1.45, 0.045, 1.47), BARK)
	m.tube(Vector3.UP * 0.65, Vector3(0.09, 2.63, 0), 0.12, 0.083, BARK, 6)
	for i in 5:
		var angle := i * TAU / 5.0
		var ray := Vector3(cos(angle), 0, sin(angle))
		var crown := Vector3(0.10, 2.51 + 0.13 * (i % 3), 0) + ray * 0.54
		m.tube(Vector3.UP * 1.65, crown, 0.075, 0.037, BARK, 5)
		m.oval(crown, Vector3(0.67, 0.84 + 0.08 * (i % 3), 0.64), LEAVES.lightened(0.085 * (i % 4)), 6, angle)
		m.leaf(crown + ray * 0.38, crown + ray * 0.96 - Vector3.UP * 0.33, 0.24, LEAVES, Vector2(0.055, 0.16))
	return m.mesh()

static func _ski_rack() -> ArrayMesh:
	var m := Shape.new()
	for x: float in [-0.87, 0.87]:
		m.box(Vector3(x, 0.55, 0.04), Vector3(0.20, 1.1, 0.34), BARK)
	m.box(Vector3(0, 0.81, 0), Vector3(2.1, 0.15, 0.22), WOOD)
	m.box(Vector3(0, 0.86, 0.01), Vector3(2.15, 0.065, 0.23), SNOW)
	for i in 6:
		var root := Vector3(-0.75 + i * 0.25, 0, 0.39)
		var tip := root + Vector3(0.08 * sin(i * 2.3), 1.55 + 0.17 * (i % 3), -0.55)
		var color := Color("#7f6a97").lerp(Color("#d8a169"), float(i) / 5.0)
		m.tube(root, tip, 0.052, 0.050, color, 4)
		m.tube(tip, tip + Vector3(0, 0.16, 0.08), 0.05, 0.032, color.lightened(0.2), 4)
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
