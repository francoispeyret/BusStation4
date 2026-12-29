extends RefCounted
## Mobilier de Grande ville. Chaque modèle partage ses surfaces entre ses instances.

const Town := preload("res://view/biomes/town_scenery.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const SIGN_FONT := preload("res://assets/archivo-black.woff2")
const METAL := "#39464c"
const STONE := "#a4a59e"
static var _light_paint: ShaderMaterial
static var _signal_paint: ShaderMaterial


static func mesh(key: String) -> Mesh:
	var solid := Shape.new()
	var lights := Shape.new()
	match key:
		"citySignal": _signal(solid, lights)
		"cityStreetLamp": _lamp(solid, lights)
		"cityStreetBlade": _street_blade(solid)
		"cityHydrant": _hydrant(solid)
		"cityMailbox": _mailbox(solid)
		"cityNewspaper": _newspaper(solid)
		"cityTree", "cityTreeBloom": Town.tree(solid, false, key == "cityTreeBloom")
		"cityBench0": _bench(solid)
		"cityBollard": _bollard(solid)
		"cityMeter": _meter(solid)
		"cityFountain": _fountain(solid)
		"cityParkedCar0": _parked_car(solid, "#497c81", "#70999b")
		"cityParkedCar1": _parked_car(solid, "#ad6c4a", "#c9835e")
		_: return null
	var model := solid.mesh()
	if key in ["citySignal", "cityStreetLamp"]:
		if _light_paint == null:
			_light_paint = Shape.PAINT.duplicate()
			_light_paint.set_shader_parameter("luminous", true)
			_signal_paint = _light_paint.duplicate()
			_signal_paint.set_shader_parameter("always_lit", true)
		model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lights.mesh().surface_get_arrays(0))
		model.surface_set_material(1, _signal_paint if key == "citySignal" else _light_paint)
	return model


static func _signal(solid: Shape, lights: Shape) -> void:
	_box(solid, Vector3(0, 0.06, 0), Vector3(0.39, 0.12, 0.39), STONE)
	_round(solid, Vector3(0, 2.58, 0), 0.11, 0.16, 5.16, METAL)
	_beam(solid, Vector3(0, 5.05, 0), Vector3(0.65, 5.31, 0), 0.092, METAL)
	_beam(solid, Vector3(0.65, 5.31, 0), Vector3(4.68, 5.31, 0), 0.075, METAL)
	for x: float in [1.73, 4.38]:
		_box(solid, Vector3(x, 5.18, 0), Vector3(0.18, 0.36, 0.18), METAL)
		_signal_head(solid, lights, Vector3(x, 4.75, 0))
	_box(solid, Vector3(0, 2.77, 0.14), Vector3(0.35, 0.38, 0.18), "#cc9851")
	_box(solid, Vector3(0, 2.77, 0.238), Vector3(0.28, 0.29, 0.018), "#212b30")
	_box(lights, Vector3(0, 2.78, 0.253), Vector3(0.15, 0.06, 0.01), "#f4af64")


static func _signal_head(solid: Shape, lights: Shape, p: Vector3) -> void:
	_box(solid, p, Vector3(0.42, 0.96, 0.29), "#d8a747")
	_box(solid, p + Vector3(0, 0, 0.154), Vector3(0.33, 0.87, 0.02), "#272c2a")
	for i in 3:
		var lens := p + Vector3(0, 0.28 - 0.28 * i, 0.18)
		_round(solid, lens, 0.121, 0.121, 0.035, ["#442d2a", "#574a2f", "#294139"][i], Vector3.BACK)
		_box(solid, lens + Vector3(0, 0.12, 0.065), Vector3(0.242, 0.06, 0.19), "#333a35")
		lights.signal_channel = i
		_round(lights, lens + Vector3.BACK * 0.022, 0.105, 0.105, 0.018,
			["#ff4b32", "#ffc53c", "#63ef98"][i], Vector3.BACK)
	lights.signal_channel = -1


static func _lamp(solid: Shape, lights: Shape) -> void:
	_box(solid, Vector3(0, 0.08, 0), Vector3(0.31, 0.16, 0.31), STONE)
	_round(solid, Vector3(0, 2.34, 0), 0.066, 0.126, 4.68, METAL)
	var prev := Vector3(0, 4.52, 0)
	for i in range(1, 6):
		var angle := i * PI * 0.10
		var point := Vector3(1.11 * (1.0 - cos(angle)), 4.52 + 0.75 * sin(angle), 0)
		solid.tube(prev, point, 0.074, 0.066, Color(METAL))
		prev = point
	solid.tube(prev, Vector3(1.11, 5.05, 0), 0.092, 0.36, Color("#37646a"), 8)
	lights.tube(Vector3(1.11, 4.94, 0), Vector3(1.11, 5.05, 0), 0.143, 0.30, Color("#ffe4a8"), 8)
	# Le fanion reste entièrement côté trottoir, derrière la crosse.
	var pole := Vector3(0, 4.13, 0)
	solid.tube(pole, pole + Vector3.LEFT * 1.14, 0.042, 0.034, Color("#ca9551"))
	var cloth := Color("#d35852")
	var top := Vector3(-0.60, 4.13, 0)
	var fold := Vector3(-0.60, 3.18, 0.085)
	var bottom := Vector3(-0.60, 2.46, 0.15)
	for side: int in [-1, 1]:
		var edge := Vector3.RIGHT * side * 0.47
		var mid := fold + edge
		var end := bottom + edge + Vector3(0, 0.31, -0.16)
		solid.quad(top, top + edge, mid, fold, cloth)
		solid.face(fold, mid, end, cloth, Vector3(0, 0, 0.075))
		solid.face(fold, end, bottom, Color("#f9bd56"), Vector3(0, 0.075, 0.14))
	for i in 10:
		var center := top.lerp(fold, 0.5)
		var a := TAU * i / 10.0
		var b := TAU * (i + 1) / 10.0
		for side: int in [-1, 1]:
			var p := center + Vector3.BACK * side * 0.009
			solid.face(p, p + Vector3(cos(a), sin(a), -0.0895 * sin(a)) * 0.26,
				p + Vector3(cos(b), sin(b), -0.0895 * sin(b)) * 0.26, Color("#ffe59a"))


static func _street_blade(solid: Shape) -> void:
	_round(solid, Vector3(0, 1.68, 0), 0.057, 0.075, 3.36, "#78857e")
	_box(solid, Vector3(0, 3.26, 0), Vector3(1.56, 0.25, 0.072), "#3b725d")
	_box(solid, Vector3(0, 2.96, 0), Vector3(0.072, 0.25, 1.23), "#3b725d")
	for direction in [0.0, PI]:
		var across := Basis(Vector3.UP, direction)
		var along := Basis(Vector3.UP, direction + PI / 2.0)
		_letters(solid, "BROADWAY", Vector3(0, 3.26, 0) + across.z * 0.039, across)
		_letters(solid, "5 AV", Vector3(0, 2.96, 0) + along.z * 0.039, along)


static func _hydrant(solid: Shape) -> void:
	const RED := "#ad4939"
	const CAP := "#d15e46"
	_round(solid, Vector3(0, 0.06, 0), 0.20, 0.23, 0.12, RED)
	_round(solid, Vector3(0, 0.39, 0), 0.137, 0.16, 0.60, RED)
	_round(solid, Vector3(0, 0.68, 0), 0.17, 0.17, 0.08, CAP)
	_round(solid, Vector3(0, 0.76, 0), 0.092, 0.16, 0.10, CAP)
	_box(solid, Vector3(0, 0.83, 0), Vector3(0.085, 0.06, 0.085), RED)
	for angle: float in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var direction := Vector3(sin(angle), 0, cos(angle))
		_beam(solid, Vector3(0, 0.46, 0) + direction * 0.12, Vector3(0, 0.46, 0) + direction * 0.25, 0.087, CAP)


static func _mailbox(solid: Shape) -> void:
	for x: float in [-0.22, 0.22]:
		_box(solid, Vector3(x, 0.15, 0), Vector3(0.075, 0.30, 0.47), "#354c5b")
	_box(solid, Vector3(0, 0.66, 0), Vector3(0.63, 0.73, 0.52), "#396482")
	_round(solid, Vector3(0, 1.00, 0), 0.26, 0.26, 0.63, "#447697", Vector3.RIGHT)
	_box(solid, Vector3(0, 0.89, 0.268), Vector3(0.52, 0.21, 0.025), "#2e506a")
	_box(solid, Vector3(0, 0.92, 0.285), Vector3(0.32, 0.043, 0.02), "#233c4d")
	_letters(solid, "MAIL", Vector3(0, 0.65, 0.266), Basis.IDENTITY)


static func _newspaper(solid: Shape) -> void:
	_box(solid, Vector3(0, 0.50, 0), Vector3(0.52, 1.00, 0.46), "#b3a051")
	_box(solid, Vector3(0, 1.02, 0), Vector3(0.57, 0.08, 0.52), "#d1b561")
	_box(solid, Vector3(0, 0.69, 0.236), Vector3(0.40, 0.41, 0.04), "#4e554f")
	_box(solid, Vector3(0, 0.71, 0.259), Vector3(0.32, 0.30, 0.024), "#eee1bd")
	_box(solid, Vector3(0, 0.80, 0.273), Vector3(0.25, 0.048, 0.01), "#544e42")
	for y: float in [0.72, 0.67, 0.62]:
		_box(solid, Vector3(0, y, 0.273), Vector3(0.24, 0.012, 0.01), "#aaa187")
	_box(solid, Vector3(0, 0.44, 0.265), Vector3(0.15, 0.055, 0.05), METAL)


static func _bench(m: Shape) -> void:
	var iron := Color("#315359")
	var wood := Color("#cb7542")
	for x: float in [-0.74, 0.74]:
		var seat := Vector3(x, 0.42, 0)
		m.tube(seat + Vector3(0, -0.42, 0.27), seat, 0.074, 0.042, iron)
		m.tube(seat + Vector3(0, -0.42, -0.27), seat, 0.074, 0.042, iron)
		m.tube(seat + Vector3.BACK * 0.31, seat - Vector3.BACK * 0.28, 0.048, 0.048, iron)
		m.tube(seat - Vector3.BACK * 0.26, seat + Vector3(0, 0.63, -0.41), 0.045, 0.032, iron)
		var prev := seat + Vector3.BACK * 0.23 + Vector3.UP * 0.057
		for i in range(1, 6):
			var a := PI * i / 5.0
			var point := seat + Vector3(0, 0.057 + 0.25 * sin(a), 0.23 * cos(a))
			m.tube(prev, point, 0.033, 0.033, iron)
			prev = point
	for i in 4:
		m.box(Vector3(0, 0.47, 0.235 - 0.15 * i), Vector3(2.06, 0.069, 0.133), wood.lightened(0.06 * (i % 3)))
	for i in 3:
		var y := 0.62 + 0.155 * i
		m.box(Vector3(0, y, -0.24 - 0.04 * i), Vector3(2.03, 0.125, 0.063), wood.lightened(0.07 * i))


static func _bollard(solid: Shape) -> void:
	_round(solid, Vector3(0, 0.06, 0), 0.116, 0.12, 0.12, METAL)
	_round(solid, Vector3(0, 0.46, 0), 0.079, 0.079, 0.81, METAL)
	_round(solid, Vector3(0, 0.86, 0), 0.061, 0.08, 0.08, "#ebd099")


static func _meter(solid: Shape) -> void:
	_round(solid, Vector3(0, 0.59, 0), 0.046, 0.059, 1.18, "#728082")
	_box(solid, Vector3(0, 1.23, 0), Vector3(0.25, 0.31, 0.19), "#7d8c8d")
	_box(solid, Vector3(0, 1.29, 0.102), Vector3(0.19, 0.12, 0.021), METAL)
	_box(solid, Vector3(0, 1.29, 0.115), Vector3(0.13, 0.045, 0.009), "#a7c39e")


static func _fountain(solid: Shape) -> void:
	_round(solid, Vector3(0, 0.12, 0), 3.32, 3.40, 0.24, "#a9a092", Vector3.UP, 24)
	var basin_base := Shape.ring(Vector3.UP * 0.24, Vector2.ONE * 3.23, 24)
	var outer_rim := Shape.ring(Vector3.UP * 0.62, Vector2.ONE * 3.27, 24)
	var inner_rim := Shape.ring(Vector3.UP * 0.62, Vector2.ONE * 3.01, 24)
	var inner_wall := Shape.ring(Vector3.UP * 0.38, Vector2.ONE * 2.96, 24)
	solid.bands(basin_base, outer_rim, Color("#beb09a"))
	solid.bands(inner_rim, inner_wall, Color("#a59d8e"))
	for i in outer_rim.size():
		var next := (i + 1) % outer_rim.size()
		solid.quad(outer_rim[i], outer_rim[next], inner_rim[next], inner_rim[i], Color("#c9bdab"))
	solid.round_basin(0.4495, 3.0, 24, Color("#5b9295"))
	_round(solid, Vector3(0, 0.62, 0), 0.67, 0.91, 0.37, "#b7b0a2", Vector3.UP, 12)
	_round(solid, Vector3(0, 0.91, 0), 0.25, 0.58, 0.31, STONE)
	_round(solid, Vector3(0, 1.11, 0), 0.69, 0.42, 0.17, "#c5bfac", Vector3.UP, 12)
	solid.bands(Shape.ring(Vector3.UP * 1.19, Vector2.ONE * 0.58, 12),
		Shape.ring(Vector3.UP * 1.211, Vector2.ONE * 0.58, 12), Color("#c5bfac"))
	solid.round_basin(1.211, 0.58, 12, Color("#6aa8aa"))
	_beam(solid, Vector3(0, 1.18, 0), Vector3(0, 2.05, 0), 0.073, "#a5cfca")
	for i in 8:
		var angle := TAU * i / 8.0
		var outward := Vector3(cos(angle), 0, sin(angle))
		var previous := Vector3(0, 1.85, 0) + outward * 0.09
		for step in range(1, 6):
			var progress := step / 5.0
			var point := outward * (0.09 + progress * 2.19) + Vector3.UP * (1.85 + progress * (0.85 - 2.25 * progress))
			_beam(solid, previous, point, 0.042, "#9ac7c7")
			previous = point
		_round(solid, outward * 2.25 + Vector3.UP * 0.454, 0.20, 0.20, 0.012, "#87b6b4")
		if i % 2 == 0:
			solid.lamp_box(outward * 2.76 + Vector3.UP * 0.456, Vector3(0.23, 0.024, 0.23), Color("#96ddcc"))


static func _parked_car(solid: Shape, body: String, trim: String) -> void:
	_box(solid, Vector3(0, 0.58, 0), Vector3(1.78, 0.52, 4.34), body)
	_box(solid, Vector3(0, 0.76, 1.46), Vector3(1.72, 0.18, 1.34), trim)
	_box(solid, Vector3(0, 0.77, -1.65), Vector3(1.73, 0.20, 1.02), trim)
	_box(solid, Vector3(0, 0.43, 2.17), Vector3(1.80, 0.18, 0.14), METAL)
	_box(solid, Vector3(0, 0.43, -2.17), Vector3(1.80, 0.18, 0.14), METAL)
	_box(solid, Vector3(0, 0.64, 2.182), Vector3(0.59, 0.12, 0.04), "#364347")
	for side: float in [-1.0, 1.0]:
		var x := side * 0.82
		for z: float in [-1.36, 1.36]:
			_round(solid, Vector3(x, 0.34, z), 0.34, 0.34, 0.22, "#2f3437", Vector3.RIGHT, 10)
			_round(solid, Vector3(side * 0.936, 0.34, z), 0.16, 0.16, 0.018, "#abb1ac", Vector3.RIGHT)
		solid.lamp_box(Vector3(side * 0.61, 0.68, 2.184), Vector3(0.36, 0.12, 0.04), Color("#938774"), Shape.Lens.REFLECTOR)
		solid.lamp_box(Vector3(side * 0.62, 0.68, -2.183), Vector3(0.34, 0.11, 0.04), Color("#8e3531"), Shape.Lens.REFLECTOR)
		_box(solid, Vector3(side * 0.855, 1.00, 0.67), Vector3(0.20, 0.13, 0.23), body)
	var base := [Vector3(-0.83, 0.82, -1.42), Vector3(0.83, 0.82, -1.42), Vector3(0.83, 0.82, 1.03), Vector3(-0.83, 0.82, 1.03)]
	var roof := [Vector3(-0.67, 1.38, -1.02), Vector3(0.67, 1.38, -1.02), Vector3(0.67, 1.38, 0.46), Vector3(-0.67, 1.38, 0.46)]
	for i in 4:
		var next := (i + 1) % 4
		solid.quad(base[i], base[next], roof[next], roof[i], Color("#465c64"))
	_box(solid, Vector3(0, 1.38, -0.28), Vector3(1.38, 0.10, 1.53), trim)
	for side: float in [-1.0, 1.0]:
		_beam(solid, Vector3(side * 0.837, 0.81, -0.35), Vector3(side * 0.675, 1.38, -0.35), 0.045, body)
		_beam(solid, Vector3(side * 0.83, 0.82, 1.03), Vector3(side * 0.67, 1.38, 0.46), 0.035, body)


static func _letters(surface: Shape, title: String, center: Vector3, basis: Basis) -> void:
	var label := TextMesh.new()
	label.text = title
	label.font = SIGN_FONT
	label.font_size = 24
	label.pixel_size = 0.007
	label.depth = 0.0
	label.curve_step = 4.0
	var arrays := label.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ink := Color("#f1eee0")
	for i in range(0, indices.size(), 3):
		surface.face(center + basis * vertices[indices[i]], center + basis * vertices[indices[i + 1]],
			center + basis * vertices[indices[i + 2]], ink)


static func _box(surface: Shape, center: Vector3, size_: Vector3, hex: String) -> void:
	surface.box(center, size_, Color(hex))


static func _beam(surface: Shape, from: Vector3, to: Vector3, radius: float, hex: String) -> void:
	surface.tube(from, to, radius, radius, Color(hex), 6)


static func _round(surface: Shape, center: Vector3, top: float, bottom: float, height: float, hex: String, axis := Vector3.UP, segments := 9) -> void:
	var half := axis * (height * 0.5)
	surface.tube(center - half, center + half, bottom, top, Color(hex), segments)
