extends RefCounted
## Maillages partagés. Chaque objet a une surface mate et des repères lisibles de nuit.

const Run := preload("res://arcade/run.gd")
const FONT := preload("res://assets/archivo-black.woff2")
const KINDS := ["ticket", "shield", "radar", "rockfall"]
const RADAR_PANEL_Y := 4.67
const RADAR_STATUS_SURFACE := 2

static var _models: Dictionary[String, ArrayMesh] = {}
static var _box_mesh := BoxMesh.new()
static var _body_paint := _paint(false)
static var _sign_paint := _paint(true)


static func model(kind: String, object: Dictionary = {}) -> Mesh:
	if kind not in KINDS:
		return null
	var key := kind
	var lane_count := 1
	var speed_limit := Run.DEFAULT_RADAR_LIMIT
	if kind == "radar":
		lane_count = int(object.get("lane_count", 1))
		speed_limit = int(object.get("speed_limit", Run.DEFAULT_RADAR_LIMIT))
		key = "radar_%d_%d" % [lane_count, speed_limit]
	if _models.has(key):
		return _models[key]
	var body := _surface(_body_paint)
	var signs := _surface(_sign_paint)
	var status: SurfaceTool
	match kind:
		"ticket": _ticket(body, signs)
		"shield": _shield(body, signs)
		"radar":
			status = _surface(_sign_paint)
			_radar(body, signs, status, lane_count, speed_limit)
		"rockfall": _rockfall(body, signs)
	var mesh := body.commit()
	signs.commit(mesh)
	if status:
		status.commit(mesh)
	_models[key] = mesh
	return mesh


static func _paint(unshaded: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.83
	if unshaded:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


static func _surface(paint: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	return surface


static func _ticket(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.73, 0.58), Vector2(0.73, 0.58), Vector2(0.85, 0.70),
		Vector2(0.85, 0.93), Vector2(0.71, 1.06), Vector2(0.85, 1.19),
		Vector2(0.85, 1.45), Vector2(0.73, 1.57), Vector2(-0.73, 1.57),
		Vector2(-0.85, 1.45), Vector2(-0.85, 1.19), Vector2(-0.71, 1.06),
		Vector2(-0.85, 0.93), Vector2(-0.85, 0.70),
	])
	_plate(body, outline, 0.105, 0.21, Color("#e8982d"))
	_box(signs, Vector3(-0.10, 1.08, 0.112), Vector3(0.96, 0.64, 0.020), "#ffce58")
	_box(signs, Vector3(-0.11, 1.19, 0.125), Vector3(0.60, 0.16, 0.015), "#fff4c4")
	_box(signs, Vector3(-0.19, 0.98, 0.125), Vector3(0.44, 0.07, 0.015), "#a65728")
	for y: float in [0.77, 0.97, 1.17, 1.37]:
		_box(signs, Vector3(0.51, y, 0.115), Vector3(0.06, 0.09, 0.020), "#764627")


static func _shield(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(0, 0.39), Vector2(0.55, 0.73), Vector2(0.76, 1.16),
		Vector2(0.76, 1.55), Vector2(0, 1.76), Vector2(-0.76, 1.55),
		Vector2(-0.76, 1.16), Vector2(-0.55, 0.73),
	])
	_plate(body, outline, 0.145, 0.29, Color("#246872"))
	var inset := PackedVector2Array([
		Vector2(0, 0.63), Vector2(0.42, 0.88), Vector2(0.58, 1.20),
		Vector2(0.58, 1.42), Vector2(0, 1.59), Vector2(-0.58, 1.42),
		Vector2(-0.58, 1.20), Vector2(-0.42, 0.88),
	])
	_plate(signs, inset, 0.166, 0.025, Color("#43d9c2"))
	_box(signs, Vector3(0, 1.18, 0.171), Vector3(0.75, 0.26, 0.016), "#145466")
	_box(signs, Vector3(0, 1.18, 0.183), Vector3(0.55, 0.12, 0.015), "#d7fff4")


static func _radar(body: SurfaceTool, signs: SurfaceTool, status: SurfaceTool, lane_count: int, speed_limit: int) -> void:
	var half_width := Run.radar_half_width(lane_count)
	var width := half_width * 2.0
	for side: float in [-1.0, 1.0]:
		var x := side * half_width
		_box(body, Vector3(x, 0.13, 0), Vector3(0.42, 0.26, 0.78), "#475257")
		_box(body, Vector3(x, 2.26, 0), Vector3(0.20, 4.32, 0.30), "#42474d")
		for y: float in [0.72, 1.28, 1.84, 2.40, 2.96, 3.52]:
			_box(signs, Vector3(x, y, 0.153), Vector3(0.18, 0.20, 0.02), "#ffc166")
		_box(signs, Vector3(side * (half_width - 0.32), RADAR_PANEL_Y, 0.30), Vector3(0.30, 0.22, 0.08), "#ffbf68")
	_box(body, Vector3(0, RADAR_PANEL_Y, 0), Vector3(width + 0.25, 1.45, 0.44), "#3f4950")
	_box(status, Vector3(0, RADAR_PANEL_Y, 0.22), Vector3(width + 0.07, 1.28, 0.08), "#e55a41")
	_box(signs, Vector3(0, RADAR_PANEL_Y, 0.27), Vector3(1.94, 1.10, 0.08), "#213036")
	var numerals := TextMesh.new()
	numerals.font = FONT
	numerals.text = str(speed_limit)
	numerals.font_size = 56
	numerals.pixel_size = 0.022
	numerals.depth = 0.0
	_add_primitive(signs, numerals, Vector3(0, RADAR_PANEL_Y, 0.32), Vector3.ONE, Color("#fff8e1"))


static func _rockfall(body: SurfaceTool, signs: SurfaceTool) -> void:
	_stone(body, Vector3(-0.19, 0, -0.08), Vector3(1.66, 1.09, 1.31), Color("#74685e"))
	_stone(body, Vector3(0.67, 0, 0.23), Vector3(0.88, 0.61, 0.72), Color("#87786a"))
	_stone(body, Vector3(-0.83, 0, 0.39), Vector3(0.57, 0.40, 0.58), Color("#675c55"))
	for x: float in [-1.05, 1.05]:
		_box(body, Vector3(x, 0.29, 0.59), Vector3(0.11, 0.58, 0.14), "#3d3630")
		_box(signs, Vector3(x, 0.48, 0.666), Vector3(0.13, 0.13, 0.04), "#ffac4d")


static func _stone(surface: SurfaceTool, origin: Vector3, size: Vector3, color: Color) -> void:
	var rim := [
		Vector3(-0.48, 0.28, 0.31), Vector3(0.04, 0.36, 0.49), Vector3(0.49, 0.31, 0.19),
		Vector3(0.41, 0.32, -0.35), Vector3(-0.16, 0.26, -0.51), Vector3(-0.50, 0.24, -0.19),
	]
	var foot_scale := size * Vector3(0.86, 0.0, 0.86)
	var tip := origin + Vector3(0.10, 1.0, -0.15) * size
	for i in rim.size():
		var left: Vector3 = rim[i]
		var right: Vector3 = rim[(i + 1) % rim.size()]
		var tint := color.lightened(0.05 * (i % 3))
		var a := origin + left * size
		var b := origin + right * size
		_quad(surface, origin + left * foot_scale, origin + right * foot_scale, b, a, tint)
		_triangle(surface, a, b, tip, tint.lightened(0.13))


static func _plate(surface: SurfaceTool, profile: PackedVector2Array, front: float, depth: float, color: Color) -> void:
	var points := PackedVector3Array()
	for p in profile:
		points.append(Vector3(p.x, p.y, front))
	var indices := Geometry2D.triangulate_polygon(profile)
	var back := Vector3(0, 0, -depth)
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		_triangle(surface, a, b, c, color)
		_triangle(surface, a + back, c + back, b + back, color.darkened(0.18))
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		_quad(surface, a, a + back, b + back, b, color.darkened(0.26))


static func _box(surface: SurfaceTool, center: Vector3, size: Vector3, hex: String) -> void:
	_add_primitive(surface, _box_mesh, center, size, Color(hex))


static func _add_primitive(surface: SurfaceTool, primitive: PrimitiveMesh, center: Vector3, size: Vector3, color: Color) -> void:
	var arrays := primitive.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	surface.set_color(color)
	for index in indices:
		surface.set_normal(normals[index])
		surface.add_vertex(center + points[index] * size)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(surface, a, b, c, color)
	_triangle(surface, a, c, d, color)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.set_color(color)
	# Godot affiche les triangles dont les sommets tournent dans le sens horaire.
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
