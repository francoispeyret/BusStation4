extends RefCounted
## Chaque motif couvre une parcelle de quatre mètres. Le feuillage et les
## corolles partagent la même prise au vent au sommet des tiges.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Flora := preload("res://view/biomes/ground_flora.gd")
const VERGE := ["poppies", "daisies", "cornflowers"]
const DISTANT := "wild_meadow"
const WILD := VERGE + [DISTANT]
const TULIPS := ["tulip_red", "tulip_cream", "tulip_pink", "tulip_purple", "tulip_orange", "tulip_gold"]
const TINTS := [Color("#fa2644"), Color("#fff9d9"), Color("#ff62ae"), Color("#ae47d5"), Color("#ff6524"), Color("#ffcf24")]
const CROPS := ["lavender", "sunflower"] + TULIPS
const WINGS := ["butterfly_blue", "butterfly_amber"]
const PETALS := [Color("#ff3929"), Color("#fffadf"), Color("#5076ff"), Color("#ffb618"), Color("#ff6ba7")]
const HERB := Color("#559638")
const SWAY := 0.066

static var _paint: ShaderMaterial

static func make(key: String) -> ArrayMesh:
	if not _paint:
		_paint = Shape.PAINT.duplicate()
		_paint.set_shader_parameter(&"pigment_fill", 0.54)
	var mesh: ArrayMesh
	if key in WINGS:
		mesh = _wing(key == WINGS[0])
	elif key in WILD:
		mesh = _wildflowers(VERGE.find(key))
	elif key == "lavender":
		mesh = _lavender()
	else:
		mesh = _rows(TINTS[TULIPS.find(key)] if key in TULIPS else Color.TRANSPARENT)
	mesh.surface_set_material(0, _paint)
	return mesh


static func _stem(m: Shape, root: Vector3, top: Vector3, width: float, tone: Color) -> void:
	var side := Vector3.RIGHT * width
	var base := root + Vector3.DOWN * 0.19
	m.face(base - side, top, base + side, tone, Vector3(0, SWAY, 0))
	m.face(base + Vector3.FORWARD * width, base + Vector3.BACK * width, top, tone, Vector3(0, 0, SWAY))
	for s: float in [-1, 1]:
		var edge := root.lerp(top, 0.42) + side * 4.0 * s
		var tip := edge + Vector3(0, 0.36, 0.13 * s)
		m.face(root, tip, edge + Vector3.FORWARD * 0.15, tone.lightened(0.14), Vector3(0, SWAY, SWAY))


static func _cup(m: Shape, base: Vector3, tint: Color, radius: float, height: float) -> void:
	var rim := Shape.ring(base + Vector3.UP * height, Vector2.ONE * radius, 6)
	for i in range(0, 6, 2):
		rim[i].y += radius * 0.44
	if height > radius:
		var low := Shape.ring(base + Vector3.UP * 0.07, Vector2.ONE * radius * 0.81, 6)
		m.cap(low, base, tint.darkened(0.14), false, SWAY)
		m.bands(low, rim, tint, Vector2.ONE * SWAY)
	else:
		m.cap(rim, base, tint, false, SWAY)
	m.cap(rim, base + Vector3.UP * height * 0.76, tint.lightened(0.16), true, SWAY)


static func _wildflowers(variant: int) -> ArrayMesh:
	var m := Shape.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 611 + variant
	for i in 42:
		var root := Vector3(rng.randf_range(-1.53, 1.53), 0.0, rng.randf_range(-1.54, 1.54))
		var top := root + Vector3(rng.randf_range(-0.09, 0.09), rng.randf_range(0.48, 1.02), 0)
		var kind := variant if variant >= 0 and i % 3 == 0 else rng.randi_range(0, PETALS.size() - 1)
		var color: Color = PETALS[kind]
		var leaf := HERB.lerp(Color("#318875"), rng.randf())
		if variant < 0:
			# À plus de vingt mètres de l’axe, une tige et une coupe à quatre faces suffisent.
			var side := Vector3(0.06, 0.0, 0.04)
			var base := root + Vector3.DOWN * 0.19
			m.face(base - side, top, base + side, leaf, Vector3(0, SWAY, 0))
			var rim := Shape.ring(top + Vector3.UP * 0.16, Vector2.ONE * 0.205, 4)
			m.cap(rim, top, color, false, SWAY)
			continue
		_stem(m, root, top, 0.037, leaf)
		match kind:
			1, 4:
				Flora.bouquet(m, top, 0.19, color, SWAY)
			2:
				var rim := Shape.ring(top + Vector3.UP * 0.12, Vector2.ONE * 0.13, 4)
				m.cap(rim, top, color.darkened(0.26), false, SWAY)
				m.cap(rim, top + Vector3.UP * 0.37, color.lightened(0.22), true, SWAY)
			_:
				_cup(m, top, color, 0.196, 0.12)
	return m.mesh()


static func _rows(tint: Color) -> ArrayMesh:
	var m := Shape.new()
	var sunflower := tint.a == 0.0
	var count := 5 if sunflower else 8
	for row in (4 if sunflower else 7):
		for i in count:
			var root := Vector3((row - (1.5 if sunflower else 3.0)) * (0.96 if sunflower else 0.516),
				0.0, (i - (count - 1) * 0.5) * (0.74 if sunflower else 0.45))
			var variation := sin(7.7 * i + 2.4 * row)
			var head := root + Vector3(0.03 * variation, (1.48 if sunflower else 0.66) + 0.085 * variation, 0)
			_stem(m, root, head, 0.06 if sunflower else 0.042, HERB.darkened(0.12))
			if sunflower:
				_sunflower(m, head, variation)
			else:
				_cup(m, head, tint.lightened(0.055 * (1.0 + variation)), 0.225, 0.26)
	return m.mesh()


static func _sunflower(m: Shape, head: Vector3, turn: float) -> void:
	var face := Vector3(0.28 * turn, 0.44, 1.0).normalized()
	var axis := Vector3.UP.cross(face).normalized()
	var across := face.cross(axis)
	for i in 10:
		var a := i * TAU / 10
		var petal := axis * cos(a) + across * sin(a)
		var edge := petal.cross(face) * 0.135
		var outer := head + petal * 0.32
		var tint := Color("#ffcc13") if i % 2 else Color("#ffad03")
		m.face(head, outer - edge, outer + edge, tint, Vector3.ONE * SWAY)
		m.face(outer - edge, outer + petal * 0.08, outer + edge, tint.lightened(0.15), Vector3.ONE * SWAY)
		var hub := head + face * 0.024
		m.face(hub - edge * 0.5 + petal * 0.18, hub + edge * 0.5 + petal * 0.18,
			hub + face * 0.046, Color("#713725"), Vector3.ONE * SWAY)


static func _lavender() -> ArrayMesh:
	var m := Shape.new()
	# Trois buttes parallèles, avec une ombre violette au pied des épis.
	for row in 3:
		var x := (row - 1) * 1.29
		var prev := PackedVector3Array()
		for i in 11:
			var z := (i - 5) * 0.365
			var arch := PackedVector3Array()
			for j in 7:
				var ray := Vector3(cos(j * PI / 6), sin(j * PI / 6), 0)
				var point := Vector3(x, -0.15, z) + ray * Vector3(0.52, 1.07 + 0.07 * sin(1.7 * i + j), 0)
				arch.append(point)
				if i and j:
					var hue := Color("#51764e") if j in [1, 6] else Color("#6a36cc").lightened(0.17 * sin(i * j) + 0.09)
					m.face(prev[j - 1], prev[j], point, hue, Vector3.ONE * SWAY)
					m.face(prev[j - 1], point, arch[j - 1], hue, Vector3.ONE * SWAY)
				if j in [2, 3, 4]:
					m.face(point - Vector3.RIGHT * 0.08, point + Vector3.RIGHT * 0.08,
						point + ray * 0.25, Color("#bc88ff"), Vector3.ONE * SWAY)
			prev = arch
	return m.mesh()


static func _wing(blue: bool) -> ArrayMesh:
	var m := Shape.new()
	var tint := Color("#2de1ff") if blue else Color("#ffb52e")
	var rim := Color("#302544")
	for side: int in [-1, 1]:
		var tip := Vector3(0.24 if side < 0 else 0.18, 0.04, 0.17 * side)
		var edge := Vector3(0.21, 0.02, 0.018 * side)
		var base := Vector3(0.0, 0, 0.09 * side)
		m.face(Vector3.ZERO, tip, edge, tint)
		m.face(Vector3.ZERO, base, tip, tint.lightened(0.33))
		m.face(edge, tip, edge + Vector3.RIGHT * 0.05, rim)
	m.tube(Vector3.FORWARD * 0.13, Vector3.BACK * 0.13, 0.02, 0.01, rim, 4)
	return m.mesh()
