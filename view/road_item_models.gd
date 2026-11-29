extends RefCounted
## Maillages partagés. Chaque objet a une surface mate et des repères lisibles de nuit.

const Run := preload("res://arcade/run.gd")
const FONT := preload("res://assets/archivo-black.woff2")
const BONUS_PICKUPS := ["spring", "shock_absorber", "snowflake", "ghost", "bumper", "alien"]
const KINDS := ["ticket", "shield", "radar", "rockfall", "hypnosis", "stop_sign"] + BONUS_PICKUPS
const RADAR_PANEL_Y := 4.67
const RADAR_STATUS_SURFACE := 2
const EMOJI := {"ghost": 0x1f47b, "alien": 0x1f47d}

static var _models: Dictionary[String, Mesh] = {}
static var _emoji_models_prepared := false
static var _box_mesh := BoxMesh.new()
static var _cylinder_mesh := _unit_cylinder()
static var _body_paint := _paint(false)
static var _sign_paint := _paint(true)
static var _bumper_paint := _paint(false, 0.40, 0.46)


static func _unit_cylinder() -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.height = 1.0
	return cylinder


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
	if kind in EMOJI and not _emoji_models_prepared:
		_prepare_emoji_models()
	if _models.has(key):
		return _models[key]
	var body := _surface(_bumper_paint if kind == "bumper" else _body_paint)
	var signs := _surface(_sign_paint)
	var status: SurfaceTool
	match kind:
		"ticket": _ticket(body, signs)
		"shield": _shield(body, signs)
		"bumper": _shield(body, signs, true)
		"spring": _spring(body, signs)
		"shock_absorber": _shock_absorber(body, signs)
		"snowflake": _snowflake(body, signs)
		"ghost": _ghost(body, signs)
		"alien": _alien(body, signs)
		"radar":
			status = _surface(_sign_paint)
			_radar(body, signs, status, lane_count, speed_limit)
		"rockfall": _rockfall(body, signs)
		"hypnosis": _hypnosis(body, signs)
		"stop_sign": _stop_sign(body, signs)
	var mesh := body.commit()
	signs.commit(mesh)
	if status:
		status.commit(mesh)
	_models[key] = mesh
	return mesh


static func _paint(unshaded: bool, metallic := 0.0, roughness := 0.83) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = metallic
	paint.roughness = roughness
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


static func _shield(body: SurfaceTool, signs: SurfaceTool, metal := false) -> void:
	var outline := PackedVector2Array([
		Vector2(0, 0.39), Vector2(0.55, 0.73), Vector2(0.76, 1.16),
		Vector2(0.76, 1.55), Vector2(0, 1.76), Vector2(-0.76, 1.55),
		Vector2(-0.76, 1.16), Vector2(-0.55, 0.73),
	])
	_plate(body, outline, 0.145, 0.29, Color("#a4abb1" if metal else "#246872"))
	var inset := PackedVector2Array([
		Vector2(0, 0.63), Vector2(0.42, 0.88), Vector2(0.58, 1.20),
		Vector2(0.58, 1.42), Vector2(0, 1.59), Vector2(-0.58, 1.42),
		Vector2(-0.58, 1.20), Vector2(-0.42, 0.88),
	])
	_plate(signs, inset, 0.166, 0.025, Color("#868e97" if metal else "#43d9c2"))
	_box(signs, Vector3(0, 1.18, 0.171), Vector3(0.75, 0.26, 0.016), "#515a62" if metal else "#145466")
	_box(signs, Vector3(0, 1.18, 0.183), Vector3(0.55, 0.12, 0.015), "#f1f2f3" if metal else "#d7fff4")


static func _spring(body: SurfaceTool, signs: SurfaceTool) -> void:
	_coil(signs, 0.57, 1.65, 0.44, 0.095, 3.0, Color("#f6ae3d"))
	for y: float in [0.54, 1.68]:
		_add_primitive(body, _cylinder_mesh, Vector3(0, y, 0), Vector3(1.18, 0.17, 1.18), Color("#634036"))
		_add_primitive(signs, _cylinder_mesh, Vector3(0, y + 0.073, 0), Vector3(1.08, 0.08, 1.08), Color("#ffdf7d"))


static func _shock_absorber(body: SurfaceTool, signs: SurfaceTool) -> void:
	_add_primitive(body, _cylinder_mesh, Vector3(0, 0.91, 0), Vector3(0.56, 0.78, 0.56), Color("#27647f"))
	_add_primitive(signs, _cylinder_mesh, Vector3(0, 1.46, 0), Vector3(0.22, 0.65, 0.22), Color("#dce6ed"))
	_coil(signs, 0.72, 1.52, 0.34, 0.073, 3.0, Color("#5fd1e7"))
	for y: float in [0.54, 1.73]:
		_box(body, Vector3(0, y, 0), Vector3(0.85, 0.18, 0.51), "#244454")
		_box(signs, Vector3(0, y, 0.262), Vector3(0.61, 0.065, 0.02), "#a9eaf4")


static func _coil(surface: SurfaceTool, bottom: float, top: float, radius: float, wire: float, turns: float, color: Color) -> void:
	const SEGMENTS_PER_TURN := 20
	const SIDES := 8
	var segments := roundi(turns * SEGMENTS_PER_TURN)
	var pitch := (top - bottom) / (turns * TAU)
	var previous := PackedVector3Array()
	for step in range(segments + 1):
		var angle := TAU * turns * step / segments
		var radial := Vector3(cos(angle), 0, sin(angle))
		var center := radial * radius + Vector3.UP * (bottom + pitch * angle)
		var tangent := Vector3(-radial.z * radius, pitch, radial.x * radius).normalized()
		var binormal := radial.cross(tangent)
		var ring := PackedVector3Array()
		for side in SIDES:
			var azimuth := TAU * side / SIDES
			ring.append(center + wire * (radial * cos(azimuth) + binormal * sin(azimuth)))
		if step > 0:
			for side in SIDES:
				var next := (side + 1) % SIDES
				var tint := color.lerp(color.lightened(0.35), 0.5 + 0.5 * cos(TAU * side / SIDES))
				_quad(surface, previous[side], ring[side], ring[next], previous[next], tint)
		previous = ring


static func _snowflake(body: SurfaceTool, signs: SurfaceTool) -> void:
	var center := Vector2(0, 1.19)
	for arm in 6:
		var direction := Vector2.UP.rotated(arm * TAU / 6.0)
		_ice_branch(body, signs, center, center + direction * 0.82)
		var fork := center + direction * 0.49
		for side: float in [-1.0, 1.0]:
			_ice_branch(body, signs, fork, fork + direction.rotated(side * TAU / 6.0) * 0.30)


static func _ice_branch(body: SurfaceTool, signs: SurfaceTool, start: Vector2, end: Vector2) -> void:
	var side := (end - start).normalized().orthogonal() * 0.098
	_plate(body, PackedVector2Array([start - side, start + side, end + side, end - side]),
		0.10, 0.20, Color("#43a8cc"))
	side *= 0.63
	_plate(signs, PackedVector2Array([start - side, start + side, end + side, end - side]),
		0.115, 0.018, Color("#e0f9ff"))


static func _prepare_emoji_models() -> void:
	# Charger la police système une fois et ne conserver que les maillages.
	var font := SystemFont.new()
	font.disable_embedded_bitmaps = false
	font.allow_system_fallback = false
	font.font_names = ["Apple Color Emoji", "Noto Color Emoji", "Segoe UI Emoji"]
	for kind: String in EMOJI:
		var mesh := _emoji_mesh(font, EMOJI[kind])
		if mesh:
			_models[kind] = mesh
	_emoji_models_prepared = true


static func _emoji_mesh(font: SystemFont, codepoint: int) -> QuadMesh:
	if not font.has_char(codepoint):
		return null
	var server := TextServerManager.get_primary_interface()
	var font_rid: RID = font.get_rids()[0]
	var size := Vector2i(128, 0)
	var glyph := server.font_get_glyph_index(font_rid, size.x, codepoint, 0)
	var index := server.font_get_glyph_texture_idx(font_rid, size, glyph)
	if index < 0:
		return null
	var atlas := server.font_get_texture_image(font_rid, size, index)
	if atlas == null or atlas.get_format() != Image.FORMAT_RGBA8:
		return null
	var region := Rect2i(server.font_get_glyph_uv_rect(font_rid, size, glyph))
	var image := atlas.get_region(region)
	image.generate_mipmaps()
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = ImageTexture.create_from_image(image)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.32
	var face := QuadMesh.new()
	face.material = paint
	face.size = Vector2(region.size) * (2.0 / maxf(region.size.x, region.size.y))
	face.center_offset.y = 1.22
	return face


static func _ghost(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.65, 0.56), Vector2(-0.40, 0.70), Vector2(-0.21, 0.48),
		Vector2(0.08, 0.69), Vector2(0.32, 0.53), Vector2(0.57, 0.68),
		Vector2(0.61, 1.14), Vector2(0.92, 1.32), Vector2(0.85, 1.56),
		Vector2(0.55, 1.47), Vector2(0.40, 1.80), Vector2(0.13, 1.98),
		Vector2(-0.20, 1.98), Vector2(-0.48, 1.79), Vector2(-0.60, 1.46),
		Vector2(-0.87, 1.54), Vector2(-0.96, 1.31), Vector2(-0.67, 1.14),
	])
	_plate(body, outline, 0.11, 0.23, Color("#8c9bc8"))
	var inset := PackedVector2Array()
	var center := Vector2(0, 1.16)
	for point in outline:
		inset.append(center.lerp(point, 0.88))
	_plate(signs, inset, 0.128, 0.027, Color("#f3f3ff"))
	for x: float in [-0.24, 0.22]:
		_box(signs, Vector3(x, 1.50, 0.137), Vector3(0.15, 0.22, 0.022), "#292946")
	_box(signs, Vector3(-0.01, 1.19, 0.137), Vector3(0.23, 0.18, 0.022), "#292946")


static func _alien(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(0, 0.34), Vector2(0.29, 0.44), Vector2(0.65, 0.82), Vector2(0.88, 1.36),
		Vector2(0.83, 1.68), Vector2(0.55, 1.93), Vector2(0.21, 2.04), Vector2(-0.21, 2.04),
		Vector2(-0.55, 1.93), Vector2(-0.83, 1.68), Vector2(-0.88, 1.36), Vector2(-0.65, 0.82),
		Vector2(-0.29, 0.44),
	])
	_plate(body, outline, 0.115, 0.25, Color("#647d7e"))
	var center := Vector2(0, 1.25)
	var inset := PackedVector2Array()
	for point in outline:
		inset.append(center.lerp(point, 0.91))
	_plate(signs, inset, 0.140, 0.03, Color("#b7d9bf"))
	for side: float in [-1.0, 1.0]:
		var eye := PackedVector2Array([
			Vector2(side * 0.12, 0.99), Vector2(side * 0.39, 0.92), Vector2(side * 0.62, 1.09),
			Vector2(side * 0.73, 1.42), Vector2(side * 0.58, 1.48), Vector2(side * 0.34, 1.39),
			Vector2(side * 0.19, 1.20),
		])
		if side < 0.0:
			eye.reverse()
		_plate(signs, eye, 0.150, 0.02, Color("#15263b"))
		_box(signs, Vector3(side * 0.46, 1.30, 0.16), Vector3(0.15, 0.043, 0.02), "#a0e5e0")
	_box(signs, Vector3(0, 0.70, 0.15), Vector3(0.16, 0.042, 0.020), "#425e62")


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


static func _hypnosis(body: SurfaceTool, signs: SurfaceTool) -> void:
	const SEGMENTS := 96
	const TURNS := 2.5
	const INNER_RADIUS := 0.09
	const OUTER_RADIUS := 0.91
	const HALF_STROKE := 0.08
	const CENTER := Vector2(0, 1.32)
	_plate(body, _regular_polygon(CENTER, 1.10, 64), 0.08, 0.17, Color("#212122"))
	_plate(signs, _regular_polygon(CENTER, 1.035, 64), 0.11, 0.04, Color.WHITE)
	var center := Vector3(CENTER.x, CENTER.y, 0.135)
	var previous_inner := center + Vector3.RIGHT * (INNER_RADIUS - HALF_STROKE)
	var previous_outer := center + Vector3.RIGHT * (INNER_RADIUS + HALF_STROKE)
	for step in range(1, SEGMENTS + 1):
		var progress := float(step) / SEGMENTS
		var angle := TAU * TURNS * progress
		var direction := Vector3(cos(angle), sin(angle), 0)
		var radius := lerpf(INNER_RADIUS, OUTER_RADIUS, progress)
		var next_inner := center + direction * (radius - HALF_STROKE)
		var next_outer := center + direction * (radius + HALF_STROKE)
		_quad(signs, previous_inner, previous_outer, next_outer, next_inner, Color.BLACK)
		previous_inner = next_inner
		previous_outer = next_outer


static func _stop_sign(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector2(0, 1.90)
	const OCTAGON_ANGLE := PI / 8.0
	_box(body, Vector3(0, 0.09, 0), Vector3(0.56, 0.18, 0.52), "#444c50")
	_box(body, Vector3(0, 0.99, 0), Vector3(0.13, 1.94, 0.14), "#646e73")
	_plate(body, _regular_polygon(CENTER, 1.04, 8, OCTAGON_ANGLE), 0.091, 0.15, Color("#753639"))
	_plate(signs, _regular_polygon(CENTER, 1.01, 8, OCTAGON_ANGLE), 0.112, 0.03, Color("#fff9ee"))
	_plate(signs, _regular_polygon(CENTER, 0.915, 8, OCTAGON_ANGLE), 0.135, 0.03, Color("#c42632"))
	var lettering := TextMesh.new()
	lettering.font = FONT
	lettering.text = "STOP"
	lettering.font_size = 56
	lettering.curve_step = 2.0
	lettering.pixel_size = 1.43 / FONT.get_string_size(lettering.text, HORIZONTAL_ALIGNMENT_CENTER, -1, lettering.font_size).x
	lettering.depth = 0.0
	_add_primitive(signs, lettering, Vector3(0, CENTER.y, 0.158), Vector3.ONE, Color("#fff9ee"))


static func _regular_polygon(center: Vector2, radius: float, sides: int, offset := 0.0) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for side in sides:
		outline.append(center + Vector2.from_angle(offset + TAU * side / sides) * radius)
	return outline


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
