extends RefCounted
## Repères du village en mètres, avec l'entrée principale tournée vers +Z.

const Town := preload("res://view/biomes/town_scenery.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const LIMESTONE := Color("#c9b698")
const TRIM := Color("#ded0b3")
const SLATE := Color("#535967")
const TILE := Color("#a5533c")
const OAK := Color("#654936")
const IRON := Color("#504743")

var _body := Shape.new()

static func make(key: String) -> Mesh:
	var building := new()
	match key:
		"villageArcadeEast": building._loggia(1)
		"villageArcadeWest": building._loggia(-1)
		"villageChurch": building._church()
		"villageMarket": building._market()
		"villageLavoir": building._lavoir()
		"villageBarn": building._barn()
		_:
			if not (key.begins_with("home") or key.begins_with("shop")):
				return null
			building._frontage(key)
	var result := building._body.mesh()
	result.resource_name = key
	return result

func _frontage(key: String) -> void:
	var shop := key.begins_with("shop")
	var variant := int(key.right(1))
	var front := Vector3.RIGHT if key.contains("-") else Vector3.LEFT
	var wall: Color = [Color("#f1c583"), Color("#e6a492"), Color("#b4d7b6")][variant]
	var paint: Color = [Color("#317f80"), Color("#9c3d56"), Color("#356582")][variant]
	var tile: Color = [Color("#cf603d"), SLATE, Color("#bc4e43")][variant]
	var height := 5.57 if variant == 1 else 3.64
	var width := 7.72 if shop else 6.46
	var arch := 2.40 if variant == 2 else 1.94
	var roof := Vector3.UP * height
	_body.box(roof * 0.5, Vector3(5.62, height, width), wall)
	_body.box(Vector3.UP * 0.18, Vector3(5.76, 0.36, width + 0.14), LIMESTONE)
	_body.box(roof - Vector3.UP * 0.11, Vector3(5.78, 0.22, width + 0.16), OAK)
	if variant == 2:
		_gable(roof, Vector2(width + 0.64, 6.38), arch, tile, wall, PI / 2.0)
		_arch(roof + front * 2.83 + Vector3.UP * 0.25, front, 0.88, 0.58, 0.14, SLATE, TRIM)
	else:
		_gable(roof, Vector2(6.26, width + 0.76), arch, tile, wall)
		var dormer := roof + front * 1.83 + Vector3.UP * 1.14
		_body.box(dormer - Vector3.UP * 0.34, Vector3(1.38, 0.70, 1.54), wall)
		_gable(dormer, Vector2(1.89, 2.14), 0.76, tile, wall, PI / 2.0)
		_arch(dormer + front * 0.71 - Vector3.UP * 0.44, front, 0.62, 0.56, 0.10, paint, TRIM)
	var chimney := roof - front * 0.72 + Vector3.BACK * (width * 0.24)
	_body.box(chimney + Vector3.UP * 1.61, Vector3(0.68, 2.48, 0.57), TILE)
	_body.box(chimney + Vector3.UP * 2.85, Vector3(0.85, 0.23, 0.77), TRIM)
	for edge: int in [-1, 1]:
		var corner := Vector3.BACK * edge * (width * 0.50 - 0.11)
		for side: int in [-1, 1]:
			_body.box(corner + front * 2.74 * side + roof * 0.5, Vector3(0.22, height, 0.23), TRIM)
		var gable := Vector3.BACK * edge * (width * 0.50 + 0.013)
		_window(gable + Vector3.UP * 1.68, Vector3.BACK * edge, paint)
		if variant == 1:
			_window(gable + Vector3.UP * 4.23, Vector3.BACK * edge, paint)
	var door := front * 2.835
	_arch(door, front, 1.26, 1.87, 0.14, paint, TRIM)
	_body.box(door + Vector3.UP * 0.09 + front * 0.22, Vector3(0.53, 0.18, 1.78), LIMESTONE)
	_body.lamp_box(door + Vector3(0, 1.57, 0) + front * 0.022, Vector3(0.044, 0.54, 0.74), Color("#ffd593"), Shape.Lens.WINDOW)
	for edge: int in [-1, 1]:
		var sill := door + Vector3.BACK * (edge * width * 0.29)
		if shop:
			_body.box(sill + Vector3.UP * 1.47, Vector3(0.15, 2.06, 2.36), paint)
			_body.lamp_box(sill + front * 0.09 + Vector3.UP * 1.47, Vector3(0.071, 1.78, 2.14),
				Color("#ffda9d"), Shape.Lens.WINDOW)
		else:
			_window(sill + Vector3.UP * 1.62, front, paint)
		if variant == 1:
			_window(sill + Vector3.UP * 4.22, front, paint)
	if shop:
		Town.awning(_body, door + Vector3.UP * 3.18, front, width * 0.95, 1.46, paint)


func _window(center: Vector3, outward: Vector3, shutters: Color) -> void:
	var across := outward.cross(Vector3.UP)
	var pane := across.abs() * 1.06 + Vector3.UP * 1.30 + outward.abs() * 0.12
	_body.box(center, pane + across.abs() * 0.21 + Vector3.UP * 0.18, TRIM)
	_body.lamp_box(center + outward * 0.075, pane, Color("#ffd394"), Shape.Lens.WINDOW)
	for side: int in [-1, 1]:
		var pivot := center + across * (side * 0.84) + outward * 0.10
		_body.box(pivot, across.abs() * 0.39 + Vector3.UP * 1.44 + outward.abs() * 0.12, shutters, -side * 0.18)
	_body.box(center + outward * 0.147, across.abs() * 1.12 + Vector3.ONE * 0.053, TRIM)
	_body.box(center + outward * 0.147, Vector3.UP * 1.29 + Vector3.ONE * 0.053, TRIM)
	var bed := center - Vector3.UP * 0.84 + outward * 0.17
	_body.box(bed, across.abs() * 1.42 + outward.abs() * 0.40 + Vector3.UP * 0.24, Town.CLAY)
	for i in 4:
		var root := bed + across * (i - 1.5) * 0.33 + Vector3.UP * 0.11
		var tip := root + Vector3.UP * (0.25 + 0.097 * sin(i * 2.35)) + outward * 0.11
		_body.leaf(root, tip + across * 0.26, 0.22, Color("#47865d"), Vector2(0, 0.06))
		_body.leaf(root, tip - across * 0.23, 0.20, Color("#7db958"), Vector2(0, 0.06))
		var fold := root + outward * 0.32 - Vector3.UP * 0.20
		_body.leaf(root, fold, 0.22, Color("#4b8b58"), Vector2(0, 0.06))
		var color: Color = Town.BLOOMS[(i + 1) % 4]
		var petals := Shape.ring(tip, Vector2.ONE * 0.19, 5, i)
		_body.cap(petals, root, color.darkened(0.18), false, 0.06)
		_body.cap(petals, tip + Vector3.UP * 0.10, color, true, 0.06)


func _church() -> void:
	_body.box(Vector3(0, 0.18, -1.55), Vector3(8.22, 0.36, 12.88), LIMESTONE.darkened(0.20))
	_body.box(Vector3(0, 3.13, -1.52), Vector3(7.7, 6.26, 12.5), LIMESTONE)
	_gable(Vector3(0, 6.23, -1.52), Vector2(8.5, 13.12), 2.66, SLATE, LIMESTONE)
	for side: int in [-1, 1]:
		var outward := Vector3.RIGHT * side
		for z: float in [-5.9, -2.05, 1.8]:
			_body.box(Vector3(4.0 * side, 1.96, z - 1.42), Vector3(0.96, 3.92, 0.71), TRIM)
			_body.box(Vector3(4.0 * side, 3.87, z - 1.42), Vector3(1.09, 0.23, 0.84), LIMESTONE.darkened(0.16))
			var window := Vector3(side * 3.865, 2.67, z)
			_arch(window, outward, 0.87, 1.47, 0.17, Color("#465463"), TRIM)
			_panel(window + outward * 0.01, outward, Vector2(-0.035, 0.08), Vector2(0.035, 1.63), Color("#aa8e74"))
		_masonry(outward * 3.86 + Vector3(0, 0, -0.75), outward, 11.8, 6, 0.87, LIMESTONE)
	_arch(Vector3(0, 2.0, -7.786), Vector3.FORWARD, 1.35, 2.35, 0.19, Color("#536773"), TRIM)

	const TOWER_Z := 5.05
	_body.box(Vector3(0, 5.47, TOWER_Z), Vector3(4.72, 10.94, 4.72), LIMESTONE.lightened(0.04))
	_body.box(Vector3(0, 10.87, TOWER_Z), Vector3(5.1, 0.33, 5.1), TRIM)
	_body.box(Vector3(0, 7.58, TOWER_Z), Vector3(4.86, 0.18, 4.86), TRIM)
	for side: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		var facade := Vector3(0, 8.07, TOWER_Z) + 2.37 * side
		_arch(facade, side, 1.51, 1.38, 0.21, Color("#423d39"), TRIM)
		for slat in 5:
			var y := 0.21 + slat * 0.26
			_panel(facade + side * 0.014, side, Vector2(-0.69, y), Vector2(0.69, y + 0.095), OAK)
		_masonry(Vector3(0, 0, TOWER_Z) + 2.366 * side, side, 4.5, 7, 0.96, LIMESTONE)
	for x: float in [-2.29, 2.29]:
		for z: float in [-2.29, 2.29]:
			for course in 8:
				_body.box(Vector3(x, 0.55 + course * 1.12, TOWER_Z + z), Vector3(0.40, 0.29, 0.40), TRIM)
	var portal := Vector3(0, 0.29, 7.426)
	_arch(portal, Vector3.BACK, 1.97, 2.12, 0.31, OAK, TRIM)
	for x: float in [-0.71, -0.47, -0.24, 0.0, 0.24, 0.47, 0.71]:
		_panel(portal + Vector3.BACK * 0.014, Vector3.BACK, Vector2(x, 0.0), Vector2(x + 0.024, 2.04), OAK.darkened(0.28))
	_body.box(Vector3(0, 0.08, 7.89), Vector3(3.04, 0.16, 0.91), LIMESTONE.darkened(0.19))
	_body.box(Vector3(0, 0.218, 7.72), Vector3(2.69, 0.136, 0.57), LIMESTONE)
	_clock(Vector3(0, 6.09, 7.425))
	for x: float in [-1.52, 1.52]:
		_body.lamp_box(Vector3(x, 2.63, 7.46), Vector3(0.19, 0.30, 0.23), Color("#f4cd90"))
	var roof := Shape.ring(Vector3(0, 11.035, TOWER_Z), Vector2.ONE * 3.68, 4, PI * 0.25)
	var shoulder := Shape.ring(Vector3(0, 11.63, TOWER_Z), Vector2.ONE * 3.21, 4, PI * 0.25)
	_body.bands(roof, shoulder, SLATE.lightened(0.13))
	for side in 4:
		_body.face(shoulder[side], shoulder[(side + 1) % 4], Vector3(0, 14.68, TOWER_Z), SLATE.lightened(0.035 * side))
	_body.oval(Vector3(0, 14.72, TOWER_Z), Vector3(0.14, 0.17, 0.14), Color("#665848"))
	_body.box(Vector3(0, 15.20, TOWER_Z), Vector3(0.08, 0.82, 0.08), IRON)
	_body.box(Vector3(0, 15.33, TOWER_Z), Vector3(0.60, 0.08, 0.08), IRON)

func _clock(center: Vector3) -> void:
	_body.tube(center, center + Vector3.BACK * 0.085, 0.78, 0.78, SLATE, 16)
	_body.tube(center + Vector3.BACK * 0.085, center + Vector3.BACK * 0.10, 0.66, 0.66, TRIM, 16)
	var face := center + Vector3.BACK * 0.107
	for tick in 12:
		var angle := tick * TAU / 12
		var direction := Vector3(sin(angle), cos(angle), 0)
		_body.tube(face + direction * 0.53, face + direction * 0.61, 0.018, 0.018, IRON, 4)
	_body.tube(face, face + Vector3(-0.29, 0.16, 0), 0.048, 0.018, IRON, 4)
	_body.tube(face, face + Vector3(0.10, 0.49, 0), 0.034, 0.015, IRON, 4)

func _market() -> void:
	_body.box(Vector3(0, 0.09, 0), Vector3(10.65, 0.18, 7.32), LIMESTONE)
	for x: float in [-4.6, -1.54, 1.54, 4.6]:
		for z: float in [-2.95, 2.95]:
			_body.box(Vector3(x, 0.37, z), Vector3(0.58, 0.38, 0.58), TRIM)
			_body.box(Vector3(x, 1.94, z), Vector3(0.28, 2.85, 0.28), OAK)
			var brace := Vector3(x, 2.48, z)
			_body.tube(brace, brace + Vector3(-signf(x) * 0.83, 0.8, 0), 0.12, 0.10, OAK, 4)
			_body.tube(brace, brace + Vector3(0, 0.8, -signf(z) * 0.79), 0.12, 0.10, OAK, 4)
		_body.box(Vector3(x, 3.34, 0), Vector3(0.23, 0.21, 6.51), OAK)
	for z: float in [-2.95, 2.95]:
		_body.box(Vector3(0, 3.37, z), Vector3(10.37, 0.25, 0.28), OAK)
	_gable(Vector3(0, 3.48, 0), Vector2(7.46, 10.88), 1.55, TILE, Color.TRANSPARENT, PI * 0.5)
	for x: float in [-4.82, 4.82]:
		_body.tube(Vector3(x, 3.43, -3.32), Vector3(x, 4.88, 0), 0.135, 0.135, OAK, 4)
		_body.tube(Vector3(x, 4.88, 0), Vector3(x, 3.43, 3.32), 0.135, 0.135, OAK, 4)
		_body.box(Vector3(x, 4.05, 0), Vector3(0.24, 1.28, 0.23), OAK)
	for x: float in [-3.1, 0.0, 3.1]:
		_body.box(Vector3(x, 3.03, 0), Vector3(0.05, 0.60, 0.05), IRON)
		_body.lamp_box(Vector3(x, 2.68, 0), Vector3(0.33, 0.18, 0.33), Color("#ffdda1"))
	for bay in 3:
		var start := Vector3(-4.60 + 3.067 * bay, 3.24, 3.08)
		var prev := start
		for i in range(1, 8):
			var t := i / 7.0
			var point := start + Vector3(3.067 * t, -0.39 * sin(PI * t), 0.0)
			_body.tube(prev, point, 0.019, 0.019, OAK, 3)
			var tip := (prev + point) * 0.5 + Vector3(0, -0.45, 0.14)
			_body.face(prev, point, tip, Town.BLOOMS[(i + bay) % 4], Vector3(0, 0, 0.16))
			prev = point
	_market_table(Vector3(-2.95, 0.18, 1.41), Color("#b05341"), Color("#d09444"))
	_market_table(Vector3(0.0, 0.18, -1.25), Color("#626c54"), Color("#b77843"))
	_market_table(Vector3(2.95, 0.18, 1.41), Color("#6c7377"), Color("#c19a5e"))

func _market_table(origin: Vector3, cloth: Color, produce: Color) -> void:
	for x: float in [-0.73, 0.73]:
		for z: float in [-0.30, 0.30]:
			_body.box(origin + Vector3(x, 0.45, z), Vector3(0.11, 0.90, 0.11), OAK)
	_body.box(origin + Vector3(0, 0.88, 0), Vector3(1.78, 0.14, 0.88), OAK.lightened(0.16))
	_body.box(origin + Vector3(0, 0.82, 0.445), Vector3(1.81, 0.38, 0.05), cloth)
	for i in 3:
		var x := -0.57 + i * 0.57
		_body.box(origin + Vector3(x, 1.00, -0.08), Vector3(0.47, 0.12, 0.51), OAK.lightened(0.20))
		_body.oval(origin + Vector3(x, 1.113, -0.07), Vector3(0.19, 0.101, 0.20), produce.lightened(0.07 * i))

func _lavoir() -> void:
	var stone := LIMESTONE.darkened(0.07)
	_body.box(Vector3(0, 0.07, 0), Vector3(6.76, 0.14, 4.87), TRIM)
	_body.box(Vector3(0, 0.69, -1.9), Vector3(6.48, 1.10, 0.42), stone)
	_body.box(Vector3(0, 1.27, -1.9), Vector3(6.62, 0.14, 0.54), TRIM)
	for x: float in [-2.97, 2.97]:
		for z: float in [-1.89, 1.72]:
			_body.box(Vector3(x, 0.39, z), Vector3(0.58, 0.51, 0.58), stone)
			_body.box(Vector3(x, 1.54, z), Vector3(0.22, 1.96, 0.22), OAK)
		_body.box(Vector3(x, 2.45, -0.09), Vector3(0.18, 0.19, 4.47), OAK)
	_gable(Vector3(0, 2.51, -0.08), Vector2(4.88, 6.89), 0.89, TILE.lightened(0.08), Color.TRANSPARENT, PI * 0.5)
	_body.box(Vector3(0, 0.54, 0.11), Vector3(4.74, 0.81, 2.58), stone)
	# Glisser les quatre bords sous la margelle.
	var center := Vector3(0, 0.971, 0.11)
	_body.basin(center, PackedVector3Array([
		center + Vector3(-2.17, 0, -0.98), center + Vector3(2.17, 0, -0.98),
		center + Vector3(2.17, 0, 0.98), center + Vector3(-2.17, 0, 0.98),
	]), Color("#759d96"))
	for z: float in [-1.07, 1.28]:
		_body.box(Vector3(0, 0.97, z), Vector3(4.97, 0.18, 0.42), TRIM)
	for x: float in [-2.32, 2.32]:
		_body.box(Vector3(x, 0.97, 0.11), Vector3(0.32, 0.18, 2.06), TRIM)
	_body.box(Vector3(0, 0.63, 2.01), Vector3(1.17, 0.15, 0.32), OAK.lightened(0.20))
	for x: float in [-0.44, 0.44]:
		_body.box(Vector3(x, 0.35, 2.01), Vector3(0.13, 0.41, 0.19), OAK)

func _barn() -> void:
	var stone := Color("#a89678")
	var door := Color("#745342")
	_body.box(Vector3(0, 2.30, 0), Vector3(11.02, 4.60, 7.37), stone)
	_body.box(Vector3(0, 0.23, 0), Vector3(11.15, 0.46, 7.61), stone.darkened(0.16))
	_gable(Vector3(0, 4.56, 0), Vector2(8.12, 11.76), 1.83, TILE, stone, PI * 0.5)
	for side: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var long_wall := is_zero_approx(side.x)
		_masonry(side * (3.692 if long_wall else 5.516), side, 10.81 if long_wall else 7.25, 6, 0.73, stone)
	for x: float in [-5.42, 5.42]:
		for z: float in [-3.61, 3.61]:
			for row in 6:
				_body.box(Vector3(x, 0.54 + row * 0.70, z), Vector3(0.51, 0.29, 0.51), TRIM.darkened(0.13))
	_body.lamp_box(Vector3(2.34, 2.62, 3.74), Vector3(0.26, 0.21, 0.22), Color("#f2c385"))
	var entry := Vector3(0, 0.04, 3.702)
	_arch(entry, Vector3.BACK, 3.86, 2.36, 0.22, door, LIMESTONE)
	for i in range(-5, 6):
		var x := i * 0.332
		_panel(entry + Vector3.BACK * 0.012, Vector3.BACK, Vector2(x, 0.01), Vector2(x + 0.035, 2.34), door.darkened(0.26))
	for x: float in [-1.91, 1.91]:
		for y: float in [0.85, 2.1]:
			_panel(entry + Vector3.BACK * 0.017, Vector3.BACK, Vector2(minf(x, x * 0.68), y), Vector2(maxf(x, x * 0.68), y + 0.10), IRON)
	_body.box(Vector3(0, 0.045, 3.91), Vector3(4.07, 0.09, 0.54), stone.darkened(0.20))
	for x: float in [-3.7, 3.7]:
		var shutter := Vector3(x, 1.66, 3.70)
		_panel(shutter, Vector3.BACK, Vector2(-0.62, -0.12), Vector2(0.62, 1.34), LIMESTONE)
		_panel(shutter + Vector3.BACK * 0.010, Vector3.BACK, Vector2(-0.51, 0), Vector2(0.51, 1.22), Color("#646d62"))
		for y: float in [0.17, 0.92]:
			_panel(shutter + Vector3.BACK * 0.015, Vector3.BACK, Vector2(-0.51, y), Vector2(0.51, y + 0.085), Color("#899384"))
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT]:
		_arch(side * 5.526 + Vector3.UP * 4.21, side, 1.13, 0.81, 0.15, door.darkened(0.25), LIMESTONE)

func _gable(origin: Vector3, size: Vector2, height: float, tile: Color, wall: Color, yaw := 0.0) -> void:
	# Aplats de tuiles dans le sens du rampant, interrompus par les nuances des rangées.
	const ROWS := 5
	const BAYS := 5
	var half := size * 0.5
	for side: int in [-1, 1]:
		for row in ROWS:
			var low := float(row) / ROWS
			var high := float(row + 1) / ROWS
			for bay in BAYS:
				var from := lerpf(-half.y, half.y, float(bay) / BAYS)
				var to := lerpf(-half.y, half.y, float(bay + 1) / BAYS)
				var a := Vector3(side * half.x * (1.0 - low), height * low, from)
				var b := Vector3(side * half.x * (1.0 - high), height * high, from)
				var c := Vector3(b.x, b.y, to)
				var d := Vector3(a.x, a.y, to)
				var color := tile.lightened(0.043 * sin(row * 1.53 + bay * 1.28 + side))
				if side < 0:
					_roof_quad(origin, a, b, c, d, color, yaw)
				else:
					_roof_quad(origin, d, c, b, a, color, yaw)
		var eave := Vector3(side * half.x, -0.058, 0)
		_body.box(origin + eave.rotated(Vector3.UP, yaw), Vector3(0.105, 0.13, size.y), tile.darkened(0.2), yaw)
	_body.box(origin + Vector3.UP * height, Vector3(0.13, 0.12, size.y + 0.03), tile.lightened(0.10), yaw)
	for end: int in [-1, 1]:
		var z := end * half.y
		var peak := Vector3(0, height, z)
		var rim := tile.darkened(0.23)
		var left := Vector3(-half.x * end, 0, z)
		var right := Vector3(half.x * end, 0, z)
		_roof_quad(origin, left, peak, peak - Vector3.UP * 0.12, left - Vector3.UP * 0.12, rim, yaw)
		_roof_quad(origin, peak, right, right - Vector3.UP * 0.12, peak - Vector3.UP * 0.12, rim, yaw)
		if wall.a > 0.0:
			var inset := Vector3(0, -0.04, -end * 0.38)
			_body.face(origin + (right * Vector3(0.94, 1, 1) + inset).rotated(Vector3.UP, yaw),
				origin + (left * Vector3(0.94, 1, 1) + inset).rotated(Vector3.UP, yaw),
				origin + (peak + inset).rotated(Vector3.UP, yaw), wall)
	if wall.a == 0.0:
		var a := Vector3(-half.x, -0.12, -half.y)
		var b := Vector3(0, height - 0.12, -half.y)
		var c := Vector3(half.x, -0.12, -half.y)
		var length := Vector3.BACK * size.y
		_roof_quad(origin, a, a + length, b + length, b, OAK, yaw)
		_roof_quad(origin, b, b + length, c + length, c, OAK, yaw)

func _roof_quad(origin: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, yaw: float) -> void:
	_body.quad(origin + a.rotated(Vector3.UP, yaw), origin + b.rotated(Vector3.UP, yaw),
		origin + c.rotated(Vector3.UP, yaw), origin + d.rotated(Vector3.UP, yaw), color)

func _masonry(origin: Vector3, outward: Vector3, width: float, courses: int, step: float, stone: Color) -> void:
	var half := width * 0.5
	for row in courses:
		var y := (row + 0.44) * step
		for i in 5:
			var x := half * (0.36 * (i - 2) + 0.11 * sin(row * 3.6 + i * 4.86))
			var wide := 0.12 + 0.16 * absf(cos(i * 1.83 + row * 0.8))
			var shade := 0.047 * sin(row * 5.7 + i * 2.1)
			_panel(origin, outward, Vector2(x - wide, y), Vector2(x + wide, y + 0.15), stone.lightened(shade))

func _arch(origin: Vector3, outward: Vector3, width: float, spring: float, frame: float, opening: Color, stone: Color) -> void:
	var half := width * 0.5
	_panel(origin, outward, Vector2(-half, 0), Vector2(half, spring), opening)
	_panel(origin, outward, Vector2(-half - frame, 0), Vector2(-half, spring), stone)
	_panel(origin, outward, Vector2(half, 0), Vector2(half + frame, spring), stone)
	var top := origin + Vector3.UP * spring
	var across := outward.cross(Vector3.UP)
	for i in 8:
		var a := PI * i / 8.0
		var b := PI * (i + 1) / 8.0
		var left := cos(a) * across + sin(a) * Vector3.UP
		var right := cos(b) * across + sin(b) * Vector3.UP
		_body.face(top, top + left * half, top + right * half, opening)
		var joint := outward * 0.003
		_body.quad(top + joint + left * half, top + joint + left * (half + frame),
			top + joint + right * (half + frame), top + joint + right * half, stone.lightened(0.06 * sin(i * 3.1 + 1)))

func _panel(origin: Vector3, outward: Vector3, lower: Vector2, upper: Vector2, color: Color) -> void:
	var across := outward.cross(Vector3.UP)
	_body.quad(origin + across * lower.x + Vector3.UP * lower.y, origin + across * upper.x + Vector3.UP * lower.y,
		origin + across * upper.x + Vector3.UP * upper.y, origin + across * lower.x + Vector3.UP * upper.y, color)


# Une loggia ouverte, orientée vers la rue. L'étage est en retrait du nez des arcades.
func _loggia(side: int) -> void:
	var front := -side * Vector3.RIGHT
	var wall := Color("#eda065") if side > 0 else Color("#ffcc8f")
	var roof := Vector3.UP * 7.23
	_body.box(roof * 0.5 - front * 0.49, Vector3(4.83, roof.y, 7.64), wall)
	_body.box(roof * 0.67, Vector3(5.86, 2.95, 7.67), wall)
	_gable(roof, Vector2(6.51, 8.33), 2.10, TILE, wall)
	for j in 4:
		var pillar := front * 2.81 + Vector3.BACK * (j - 1.5) * 2.43
		_body.box(pillar + Vector3.UP * 1.6, Vector3(0.48, 3.2, 0.44), LIMESTONE)
		_body.box(pillar + Vector3.UP * 2.10, Vector3(0.65, 0.23, 0.62), TRIM)
		if j == 3:
			break
		var bay := pillar + Vector3.BACK * 1.215
		for i in 8:
			var a := i * PI / 8.0
			var b := (i + 1) * PI / 8.0
			var low := bay + front * 0.22 + Vector3.UP * 2.1
			var u := low + Vector3(0, sin(a), cos(a))
			var v := low + Vector3(0, sin(b), cos(b))
			_body.quad(u, v, v - front * 0.42, u - front * 0.42, OAK)
			_body.quad(u, v, Vector3(v.x, 3.46, v.z), Vector3(u.x, 3.46, u.z), TRIM if i % 2 else LIMESTONE)
		_body.lamp_box(bay - front * 0.85 + Vector3.UP * 1.49, Vector3(0.11, 2.20, 1.52), Color("#ffb160"), Shape.Lens.WINDOW)
		_body.box(bay - front * 0.74 + Vector3.UP * 1.48, Vector3(0.11, 2.33, 0.09), OAK)
		_window(bay + front * 0.14 + Vector3.UP * 5.03, front, Color("#266c67"))
	for s: float in [-1, 1]:
		var back := Vector3.BACK * s
		for j: float in [-1.17, 1.17]:
			_window(back * 3.85 + Vector3(j, 5.02, 0), back, Color("#45685a"))
	_body.box(Vector3(-0.88, 8.53, 1.87), Vector3(0.64, 2.96, 0.65), LIMESTONE)
	_body.box(Vector3(-0.88, 10.07, 1.87), Vector3(0.82, 0.19, 0.82), TILE)
