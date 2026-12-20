extends RefCounted
## Les lots redimensionnent le plan (centré, de 1 × 1), les étages restent en mètres.

const Town := preload("res://view/biomes/town_scenery.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const RoadsideLights := preload("res://view/roadside_lights.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const SIDES := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
const GLASS := Color("#40545f")
const LIGHT := Color("#ffce88")
const OFFICE_LIGHT := Color("#d0e5df")
const ROOF := Color("#645d62")

static var _cache: Dictionary[String, Mesh] = {}
static var _lit_paint: ShaderMaterial
static var _shop_paint: ShaderMaterial

var _body := Shape.new()
var _lit := SurfaceTool.new()

static func mesh(key: String) -> Mesh:
	if _cache.has(key):
		return _cache[key]
	if key == "cityShopLight":
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://view/biomes/shop_light.gdshader")
		paint.set_shader_parameter(&"tint", LIGHT.darkened(0.15))
		paint.set_shader_parameter(&"boulevard_fade", RoadsideLights.BOULEVARD_FADE)
		var spill := PlaneMesh.new()
		spill.size = Vector2(2.0, 2.0)
		spill.material = paint
		_cache[key] = spill
		return spill
	var model := new()
	match key:
		"cityHotel": model._hotel()
		"cityCafe": model._cafe()
		"cityShop0": model._shop(Color("#e5ad74"), Color("#db574c"), 2)
		"cityShop1": model._shop(Color("#bccb99"), Color("#318b89"), 3)
		"cityLoft0": model._loft(Color("#a06655"), Color("#cba58b"), 5, true)
		"cityLoft1": model._loft(Color("#b79c84"), Color("#e0c3a4"), 6, false)
		"cityOffice0": model._office(Color("#829795"), Color("#416077"), 7, false)
		"cityOffice1": model._office(Color("#a6a6a0"), Color("#4b5e76"), 8, true)
		"cityTowerNew0": model._tower(Color("#a9a197"), Color("#c2b4a1"), 8, false)
		"cityTowerNew1": model._tower(Color("#6d888d"), Color("#93a6a1"), 12, true)
		"cityCivic0": model._civic(Color("#b8aa91"), Color("#d3c3a6"), false)
		"cityCivic1": model._civic(Color("#a58680"), Color("#ddb398"), true)
		_: return null
	var result := model._body.mesh()
	if key.begins_with("cityShop") or key.begins_with("cityLoft") or key in ["cityCafe", "cityHotel"]:
		if _shop_paint == null:
			_shop_paint = PAINT.duplicate()
			_shop_paint.set_shader_parameter(&"boulevard_fade", RoadsideLights.BOULEVARD_FADE)
		result.surface_set_material(0, _shop_paint)
	model._lit.index()
	model._lit.commit(result)
	result.resource_name = key
	_cache[key] = result
	return result

func _init() -> void:
	if _lit_paint == null:
		_lit_paint = PAINT.duplicate()
		_lit_paint.set_shader_parameter("luminous", true)
		_lit_paint.set_shader_parameter("window_glass", true)
	_lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lit.set_material(_lit_paint)

func _shop(stone: Color, accent: Color, floors: int) -> void:
	const WIDTH := 0.92
	var top := 4.0 + floors * 2.45
	_block(WIDTH, 0.0, top, stone)
	_block(0.94, 0.0, 0.29, stone.darkened(0.20))
	_block(0.95, 3.80, 4.17, accent)
	_windows(WIDTH, 4.0, floors, 4, 2.45, Vector2(0.60, 0.60), GLASS)
	_cornice(WIDTH, top, stone.lightened(0.16))
	for side: Vector3 in SIDES:
		_entrance(side, WIDTH, 3.60, accent, 3)
	Town.awning(_body, Vector3(0, 3.78, -0.46), Vector3.FORWARD, 0.81, 0.037, accent)
	_window_boxes(4.44, 4, accent)
	_roof_plant(top, stone.darkened(0.53))


# Jardin suspendu sur la façade du boulevard. Les feuilles restent en deçà
# du nez de corniche de la parcelle, même sur les étages les plus étroits.
func _window_boxes(y: float, count: int, petals: Color) -> void:
	var spacing := 0.80 / count
	for bay in count:
		var x := spacing * (bay + 0.5 - count * 0.5)
		var center := Vector3(x, y, -0.475)
		_body.box(center, Vector3(0.78 * spacing, 0.28, 0.039), Color("#b16c52"))
		for i in 4:
			var root := center + Vector3((i - 1.5) * spacing * 0.18, 0.11, -0.005)
			var tip := root + Vector3(0.012, 0.29 + 0.13 * sin(i * 2.4 + bay), -0.003)
			var side := Vector3.RIGHT * spacing * 0.15
			_body.face(root - side, tip, root + side, Color("#539359"))
			_body.face(root - side, root + side, root + Vector3(0.01, -0.56, -0.019), Color("#377760"))
			var color := petals if i % 2 else Color("#ffcb73")
			_body.face(tip, tip + side * 0.76 + Vector3.UP * 0.20, tip - side * 0.60 + Vector3.UP * 0.16, color)


func _loft(brick: Color, stone: Color, floors: int, stairs: bool, cafe := false) -> void:
	const WIDTH := 0.91
	var top := 3.55 + floors * 2.64
	_block(WIDTH, 0.0, top, brick)
	_block(0.94, 0.0, 0.68, brick.darkened(0.22))
	_block(0.94, 3.42, 3.73, stone)
	_windows(WIDTH, 3.55, floors, 5, 2.64, Vector2(0.60, 0.60), GLASS)
	_cornice(WIDTH, top, stone)
	for side: Vector3 in SIDES:
		_entrance(side, WIDTH, 3.40, brick.darkened(0.30), 3)
	_window_boxes(4.07 if stairs else 6.71, 5, Color("#fa6873"))
	var awning := Color("#337d80") if stairs else Color("#d98642")
	if not cafe:
		for x: float in [-0.256, 0.256]:
			Town.awning(_body, Vector3(x, 3.40, -0.46), Vector3.FORWARD, 0.24, 0.035, awning)
	if stairs:
		var iron := Color("#4f4546")
		for floor_index in floors:
			var y := 3.90 + floor_index * 2.64
			_body.box(Vector3(0.475, y, -0.18), Vector3(0.042, 0.13, 0.31), iron)
			_panel(Vector3.RIGHT, 0.496, Vector2(-0.334, y + 0.76), Vector2(-0.026, y + 0.84), iron)
			for post in 4:
				var x := -0.33 + post * 0.10
				_panel(Vector3.RIGHT, 0.496, Vector2(x, y), Vector2(x + 0.008, y + 0.78), iron)
			if floor_index + 1 < floors:
				_body.quad(Vector3(0.494, y, 0.02), Vector3(0.494, y, 0.04),
					Vector3(0.494, y + 2.64, -0.24), Vector3(0.494, y + 2.64, -0.26), iron)
	var tank := Vector3(-0.18, top, 0.14)
	var wood := Color("#82695a")
	_body.box(tank + Vector3.UP * 0.65, Vector3(0.19, 1.3, 0.19), Color("#585355"))
	_body.tube(tank + Vector3.UP * 1.1, tank + Vector3.UP * 2.9, 0.105, 0.105, wood, 8)
	_body.tube(tank + Vector3.UP * 2.9, tank + Vector3.UP * 3.3, 0.113, 0.055, ROOF, 8)

func _office(concrete: Color, glass: Color, floors: int, ribbons: bool) -> void:
	const WIDTH := 0.92
	var top := 4.4 + floors * 3.15
	_block(WIDTH, 0.0, top, concrete if ribbons else glass.darkened(0.26))
	_block(0.955, 4.08, 4.48, concrete)
	_windows(WIDTH, 4.4, floors, 6, 3.15, Vector2(0.92, 0.59) if ribbons else Vector2(0.71, 0.86), glass)
	for side: Vector3 in SIDES:
		_entrance(side, WIDTH, 4.05, concrete.darkened(0.28), 4)
		var corner := WIDTH * 0.46
		for edge: float in [-corner, corner]:
			_panel(side, WIDTH * 0.5 + 0.004, Vector2(edge - 0.016, 4.4), Vector2(edge + 0.016, top), concrete.lightened(0.10))
	_cornice(WIDTH, top, concrete.darkened(0.16))
	_roof_plant(top, concrete.darkened(0.30))

func _tower(stone: Color, trim: Color, floors: int, spire: bool) -> void:
	const WIDTH := 0.92
	var podium := 5.2 + 3 * 3.1
	var shoulder := podium + floors * 3.02
	var crown := shoulder + 3 * 2.85
	_block(WIDTH, 0.0, podium, stone)
	_block(0.79, podium, shoulder, stone)
	_block(0.58, shoulder, crown, trim.darkened(0.14))
	_windows(WIDTH, 5.2, 3, 5, 3.1, Vector2(0.65, 0.68), GLASS)
	_windows(0.79, podium, floors, 5, 3.02, Vector2(0.65, 0.79), GLASS)
	_windows(0.58, shoulder, 3, 3, 2.85, Vector2(0.60, 0.80), GLASS)
	for side: Vector3 in SIDES:
		_entrance(side, WIDTH, 4.85, stone.darkened(0.35), 4)
		for edge: float in [-0.356, 0.356]:
			_panel(side, 0.398, Vector2(edge - 0.019, podium), Vector2(edge + 0.019, shoulder), trim)
	_cornice(WIDTH, podium, trim)
	_cornice(0.79, shoulder, trim)
	_cornice(0.58, crown, trim.lightened(0.12))
	_block(0.30, crown, crown + 1.25, trim)
	if spire:
		_block(0.067, crown + 1.25, crown + 5.15, trim.darkened(0.33))
		_block(0.09, crown + 4.92, crown + 5.28, Color("#b26258"))

func _civic(stone: Color, trim: Color, marquee: bool) -> void:
	const WIDTH := 0.90
	var top := 16.3 if marquee else 13.4
	var lobby := 5.45 if marquee else 5.0
	_block(WIDTH, 0.0, top, stone)
	_block(0.94, 0.0, 0.55, stone.darkened(0.26))
	_windows(WIDTH, lobby, 2, 5, 3.6, Vector2(0.51, 0.72), GLASS)
	for side: Vector3 in SIDES:
		_entrance(side, WIDTH, lobby, stone.darkened(0.30), 3)
		_panel(side, 0.452, Vector2(-0.40, top - 1.41), Vector2(0.40, top - 0.60), trim)
	_cornice(WIDTH, top, trim)
	_block(0.62, top, top + 1.45, stone)
	_block(0.67, top + 1.45, top + 1.84, trim)
	if marquee:
		_body.box(Vector3(0.0, 4.67, -0.465), Vector3(0.57, 0.78, 0.060), trim)
		_body.box(Vector3(0.13, 8.04, -0.468), Vector3(0.072, 5.08, 0.054), Color("#934a52"))
		_panel(Vector3.FORWARD, 0.500, Vector2(0.117, 5.83), Vector2(0.143, 10.25), LIGHT, true)
		for x in 7:
			var left := (x - 3.0) * 0.074
			_panel(Vector3.FORWARD, 0.500, Vector2(left, 4.60), Vector2(left + 0.022, 4.73), LIGHT, true)
	else:
		for x: float in [-0.35, -0.18, 0.18, 0.35]:
			_body.box(Vector3(x, 2.84, -0.462), Vector3(0.041, 4.68, 0.063), trim)
		_body.box(Vector3(0.0, 5.45, -0.465), Vector3(0.81, 0.60, 0.068), trim)

func _windows(width: float, base: float, floors: int, bays: int, pitch: float, fill: Vector2, glass: Color) -> void:
	var spacing := width * 0.87 / bays
	for side in SIDES.size():
		for floor_index in floors:
			for bay in bays:
				var center := Vector2((bay + 0.5 - bays * 0.5) * spacing, base + (floor_index + 0.5) * pitch)
				var half := Vector2(spacing, pitch) * fill * 0.5
				var pattern := (side * 7 + floor_index * 11 + floori(bay * 0.5) * 13 + floors) % 17
				var glow := pattern in [1, 7, 11]
				var lit := OFFICE_LIGHT if bays == 6 and pattern % 3 != 1 else LIGHT
				var color := lit.darkened(0.08 + 0.04 * (pattern % 5)) if glow else glass.lightened(0.036 * (pattern % 4))
				_panel(SIDES[side], width * 0.5 + 0.004, center - half, center + half, color, glow)

func _entrance(side: Vector3, width: float, top: float, frame: Color, bays: int) -> void:
	var reach := width * 0.5 + 0.004
	var half := width * 0.42
	var span := 2.0 * half / bays
	_panel(side, reach, Vector2(-half, 0.31), Vector2(half, top), frame)
	for bay in bays:
		var x := -half + bay * span
		var glow := side == Vector3.FORWARD or (bay == 1 and side == Vector3.RIGHT)
		_panel(side, reach + 0.004, Vector2(x + 0.012, 0.96 if bay != 1 else 0.33),
			Vector2(x + span - 0.012, top - 0.53), LIGHT.darkened(0.15) if glow else GLASS, glow)

func _cornice(width: float, y: float, color: Color) -> void:
	_block(width + 0.025, y - 0.30, y + 0.04, color)
	_block(width + 0.035, y + 0.04, y + 0.19, color.lightened(0.10))
	var edge := width * 0.479
	for side: Vector3 in SIDES:
		var horizontal := side.cross(Vector3.UP).abs()
		var size := horizontal * width + side.abs() * 0.035 + Vector3.UP * 0.48
		_body.box(side * edge + Vector3.UP * (y + 0.43), size, color.darkened(0.15))

func _roof_plant(y: float, color: Color) -> void:
	_body.box(Vector3(-0.19, y + 0.72, 0.12), Vector3(0.23, 1.44, 0.26), color)
	_body.box(Vector3(0.17, y + 0.41, -0.14), Vector3(0.17, 0.82, 0.18), color.lightened(0.19))
	for vent in 3:
		_body.box(Vector3(0.126 + vent * 0.043, y + 0.85, -0.14), Vector3(0.023, 0.075, 0.13), ROOF)

func _block(width: float, base: float, top: float, color: Color) -> void:
	_body.box(Vector3.UP * (base + top) * 0.5, Vector3(width, top - base, width), color)

func _panel(side: Vector3, reach: float, lower: Vector2, upper: Vector2, color: Color, glow := false) -> void:
	var across := side.cross(Vector3.UP)
	var axis := side * reach
	var a := axis + across * lower.x + Vector3.UP * lower.y
	var b := axis + across * upper.x + Vector3.UP * lower.y
	var c := axis + across * upper.x + Vector3.UP * upper.y
	var d := axis + across * lower.x + Vector3.UP * upper.y
	if glow:
		_lit.set_color(color)
		_lit.set_normal(side)
		var points := [a, b, c, a, c, d]
		const PANES := [Vector2(0, 16), Vector2(1, 16), Vector2(1, 17), Vector2(0, 16), Vector2(1, 17), Vector2(0, 17)]
		for i in points.size():
			_lit.set_uv(PANES[i])
			_lit.add_vertex(points[i])
	else:
		_body.quad(a, b, c, d, color)


# Les retraits suivent l'étage, même quand une parcelle étire la façade.
func _hotel() -> void:
	var stone := Color("#476074")
	var band := Color("#bd986b")
	var height := 4.65
	_block(0.91, 0.0, height, stone.darkened(0.23))
	for side: Vector3 in SIDES:
		_entrance(side, 0.91, 4.61, band, 3)
	Town.awning(_body, Vector3(0, 3.86, -0.46), Vector3.FORWARD, 0.66, 0.038, Color("#b14636"))
	for step in 3:
		var width := 0.92 - step * 0.23
		var floors := 7 - 2 * step
		var top := height + floors * 2.92
		_block(width, height, top, stone.lightened(step * 0.055))
		_windows(width, height, floors, 5 - step, 2.92, Vector2(0.56, 0.72), GLASS)
		for side: Vector3 in SIDES:
			for s: float in [-1, 1]:
				var x := width * 0.446 * s
				_panel(side, width * 0.5 + 0.006, Vector2(x - 0.018, height), Vector2(x + 0.018, top), band)
		_cornice(width, top, band)
		height = top
	_block(0.22, height, height + 3.0, stone)
	_block(0.12, height + 3.0, height + 5.2, band)
	_block(0.035, height + 5.2, height + 10.1, stone)


# La marquise, la porte et les suspensions de la brasserie partagent la baie éclairée.
func _cafe() -> void:
	var stone := Color("#8a6558")
	_loft(stone, Color("#b6a48a"), 4, false, true)
	var frame := Color("#2a4b50")
	_body.box(Vector3(0, 3.28, -0.478), Vector3(0.902, 0.46, 0.022), frame)
	Town.awning(_body, Vector3(0, 3.11, -0.46), Vector3.FORWARD, 0.87, 0.039, Color("#cb503b"))
	for j in 6:
		var x := 0.128 * (j - 2.5)
		_body.box(Vector3(x, 1.53, -0.473), Vector3(0.011, 2.56, 0.012), frame)
		if j == 2 or j == 3:
			continue
		var spot := Vector3(x, 1.12, -0.482)
		_body.box(spot, Vector3(0.084, 0.12, 0.012), frame)
		_body.box(spot - Vector3.UP * 0.43, Vector3(0.009, 0.86, 0.008), frame)
		_body.box(spot + Vector3.UP * 1.18, Vector3(0.006, 0.82, 0.008), frame)
		_body.lamp_box(spot + Vector3.UP * 0.77, Vector3(0.049, 0.29, 0.02), Color("#ffcf76"))
	for j in 4:
		var corner := Vector3(-0.49, 3.59 + j * 2.64, -0.19)
		_body.box(corner, Vector3(0.02, 0.17, 0.46), frame)
		_body.box(corner + Vector3.UP * 0.84, Vector3(0.02, 0.08, 0.46), frame)
		for i in 6:
			_body.box(corner + Vector3(0, 0.45, i * 0.085 - 0.212), Vector3(0.008, 0.86, 0.009), frame)
