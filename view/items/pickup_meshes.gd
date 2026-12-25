@tool
extends RefCounted
## Silhouettes des bonus sur la route et sur le toit du bus.

const Shape := preload("res://view/items/item_geometry.gd")
const GHOST_EMOJI := 0x1f47b

static var _cylinder_mesh := _unit_cylinder()
static var _icon_sphere := _unit_sphere()


static func _unit_cylinder() -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.height = 1.0
	return cylinder


static func _unit_sphere() -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 12
	return sphere


static func magnet(body: SurfaceTool, signs: SurfaceTool, charged: bool) -> void:
	var left := Color("#ff36bb") if charged else Color("#ff3d45")
	var right := Color("#ff970f") if charged else Color("#17c9ff")
	# Fer à cheval bicolore, avec les deux pôles dirigés vers le haut.
	for side: float in [-1, 1]:
		var color := left if side < 0 else right
		var outline := PackedVector2Array([Vector2(side * 0.72, 1.57)])
		for index in range(9):
			var angle := index * PI / 16.0
			outline.append(Vector2(0, 1.11) + 0.72 * Vector2(side * cos(angle), -sin(angle)))
		for index in range(8, -1, -1):
			var angle := index * PI / 16.0
			outline.append(Vector2(0, 1.11) + 0.30 * Vector2(side * cos(angle), -sin(angle)))
		outline.append(Vector2(side * 0.30, 1.57))
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		Shape.plate(body, outline, 0.14, 0.36, color.darkened(0.3))
		Shape.plate(signs, outline, 0.17, 0.04, color)
		Shape.box(body, Vector3(side * 0.51, 1.57, 0), Vector3(0.47, 0.10, 0.44), "#222041")
		Shape.box(signs, Vector3(side * 0.51, 1.76, 0), Vector3(0.43, 0.28, 0.40), "#d8f6ff")
	if charged:
		Shape.plate(signs, PackedVector2Array([Vector2(-0.15, 0.74), Vector2(0.30, 1.42), Vector2(0.08, 1.42),
			Vector2(0.23, 1.95), Vector2(-0.31, 1.17), Vector2(-0.07, 1.17)]), 0.31, 0.15, Color("#fff394"))


static func jump(body: SurfaceTool, signs: SurfaceTool, twice: bool) -> void:
	var edge := Color("#6730c3") if twice else Color("#0965bb")
	var glow := Color("#d6a5ff") if twice else Color("#73ffff")
	for step in (2 if twice else 1):
		var y := 0.51 + 0.64 * step if twice else 0.83
		var shape := PackedVector2Array([Vector2(-0.76, y), Vector2(0, y + 0.36), Vector2(0.76, y),
			Vector2(0.76, y + 0.46), Vector2(0, y + 0.88), Vector2(-0.76, y + 0.46)])
		Shape.plate(body, shape, 0.14, 0.38, edge)
		for i in shape.size():
			shape[i] = Vector2(0, y + 0.4).lerp(shape[i], 0.78)
		Shape.plate(signs, shape, 0.21, 0.08, glow)
	if not twice:
		for i in 3:
			Shape.box(signs, Vector3((i - 1) * 0.28, 0.65, 0.07), Vector3(0.1, 0.65 if i == 1 else 0.34, 0.18), "#bfffff")


static func warp(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector2(0, 1.20)
	Shape.plate(body, Shape.regular_polygon(CENTER, 0.82, 16), 0.08, 0.30, Color("#362365"))
	# Un tunnel de trois bras converge vers un diamant blanc.
	for arm in 3:
		var tint: Color = [Color("#8d76ff"), Color("#ff5cc3"), Color("#5eeaff")][arm]
		var ribbon := PackedVector2Array()
		for i in range(17):
			var t := i / 16.0
			var direction := Vector2.from_angle(arm * TAU / 3.0 + t * 3.85)
			ribbon.append(CENTER + direction * lerpf(0.15, 0.91, t))
			ribbon.insert(0, CENTER + direction * lerpf(0.09, 0.71, t))
		Shape.plate(signs, ribbon, 0.18, 0.18, tint)
	Shape.plate(signs, Shape.regular_polygon(CENTER, 0.19, 4), 0.30, 0.17, Color("#fff7ff"))


static func ticket(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.73, 0.58), Vector2(0.73, 0.58), Vector2(0.85, 0.70),
		Vector2(0.85, 0.93), Vector2(0.71, 1.06), Vector2(0.85, 1.19),
		Vector2(0.85, 1.45), Vector2(0.73, 1.57), Vector2(-0.73, 1.57),
		Vector2(-0.85, 1.45), Vector2(-0.85, 1.19), Vector2(-0.71, 1.06),
		Vector2(-0.85, 0.93), Vector2(-0.85, 0.70),
	])
	Shape.plate(body, outline, 0.105, 0.21, Color("#e8982d"))
	Shape.box(signs, Vector3(-0.10, 1.08, 0.112), Vector3(0.96, 0.64, 0.020), "#ffce58")
	Shape.box(signs, Vector3(-0.11, 1.19, 0.125), Vector3(0.60, 0.16, 0.015), "#fff4c4")
	Shape.box(signs, Vector3(-0.19, 0.98, 0.125), Vector3(0.44, 0.07, 0.015), "#a65728")
	for y: float in [0.77, 0.97, 1.17, 1.37]:
		Shape.box(signs, Vector3(0.51, y, 0.115), Vector3(0.06, 0.09, 0.020), "#764627")


static func shield(body: SurfaceTool, signs: SurfaceTool, kind: String) -> void:
	const CENTER := Vector2(0, 1.14)
	var outline := PackedVector2Array([
		Vector2(0, 0.39), Vector2(0.30, 0.55), Vector2(0.55, 0.76), Vector2(0.71, 1.06),
		Vector2(0.76, 1.34), Vector2(0.71, 1.55), Vector2(0.36, 1.66), Vector2(0, 1.76),
		Vector2(-0.36, 1.66), Vector2(-0.71, 1.55), Vector2(-0.76, 1.34), Vector2(-0.71, 1.06),
		Vector2(-0.55, 0.76), Vector2(-0.30, 0.55),
	])
	# Le contour se replie vers l’arrière et encadre une coque bombée.
	var rear_inset := _shield_ring(outline, CENTER, 0.80, -0.14)
	var rear_lip := _shield_ring(outline, CENTER, 0.95, -0.22)
	var outer := _shield_ring(outline, CENTER, 1.0, -0.12)
	var bevel := _shield_ring(outline, CENTER, 0.93, 0.04)
	var trim := _shield_ring(outline, CENTER, 0.85, 0.085)
	var face := _shield_ring(outline, CENTER, 0.72, 0.17)
	var crown := _shield_ring(outline, CENTER, 0.39, 0.29)
	var gold := kind == "super_shield"
	_shield_band(body, rear_inset, rear_lip, Color("#b95809") if gold else Color("#196a70"))
	_shield_band(body, rear_lip, outer, Color("#692f0c") if gold else Color("#174d5a"))
	_shield_band(body, outer, bevel, Color("#ffa519") if gold else Color("#2c8388"))
	_shield_band(signs, bevel, trim, Color("#ffef86") if gold else Color("#6ae4cd"))
	_shield_band(body, trim, face, Color("#a94d00") if gold else Color("#205c68"))
	_shield_band(body, face, crown, Color("#ffc832") if gold else Color("#29847f"))
	var front_center := Vector3(CENTER.x, CENTER.y, 0.34)
	var back_center := Vector3(CENTER.x, CENTER.y, -0.10)
	for i in outline.size():
		var next := (i + 1) % outline.size()
		Shape.triangle(body, crown[i], crown[next], front_center, Color("#ff9b0e") if gold else Color("#318e84"))
		Shape.triangle(body, rear_inset[next], rear_inset[i], back_center, Color("#19525e"))

	if kind == "bumper":
		var heart := PackedVector2Array([Vector2(0, 0.75), Vector2(0.44, 1.19), Vector2(0.44, 1.38),
			Vector2(0.32, 1.50), Vector2(0.14, 1.50), Vector2(0, 1.36), Vector2(-0.14, 1.50),
			Vector2(-0.32, 1.50), Vector2(-0.44, 1.38), Vector2(-0.44, 1.19)])
		Shape.plate(signs, heart, 0.39, 0.20, Color("#ff3259"))
		Shape.box(signs, Vector3(-0.24, 1.36, 0.40), Vector3(0.15, 0.075, 0.04), "#fff0df")
	else:
		var boss := Vector2(0, 1.18)
		if gold:
			Shape.plate(body, Shape.regular_polygon(boss, 0.45, 6, PI / 6.0), 0.44, 0.31, Color("#a44910"))
			for x: float in [-0.25, 0, 0.25]:
				Shape.plate(signs, Shape.regular_polygon(Vector2(x, 1.18), 0.113, 4), 0.47, 0.05, Color("#fffbc1"))
		else:
			Shape.plate(body, Shape.regular_polygon(boss, 0.33, 6, PI / 6.0), 0.44, 0.26, Color("#164d5d"))
			Shape.plate(signs, Shape.regular_polygon(boss, 0.23, 6, PI / 6.0), 0.47, 0.035, Color("#c7fff0"))
	for x: float in [-0.29, 0.29]:
		Shape.box(body, Vector3(x, 1.19, -0.25), Vector3(0.17, 0.21, 0.24), "#216873")
	Shape.box(body, Vector3(0, 1.19, -0.36), Vector3(0.65, 0.12, 0.12), "#183e4b")


static func _shield_ring(outline: PackedVector2Array, center: Vector2, scale: float, depth: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for point in outline:
		var position := center.lerp(point, scale)
		ring.append(Vector3(position.x, position.y, depth - 0.20 * absf(position.x)))
	return ring


static func _shield_band(surface: SurfaceTool, outer: PackedVector3Array, inner: PackedVector3Array, color: Color) -> void:
	for i in outer.size():
		var next := (i + 1) % outer.size()
		Shape.quad(surface, outer[i], outer[next], inner[next], inner[i], color)


static func spring(body: SurfaceTool, signs: SurfaceTool, charged: bool) -> void:
	_coil(signs, 0.57, 1.65, 0.44, 0.095, 3.0, Color("#9efa37") if charged else Color("#f6ae3d"))
	if charged:
		for y: float in [0.74, 1.09, 1.44]:
			Shape.add_primitive(body, _cylinder_mesh, Vector3(0, y, 0), Vector3(0.52, 0.23, 0.52), Color("#1e745b"))
			Shape.add_primitive(signs, _cylinder_mesh, Vector3(0, y, 0), Vector3(0.53, 0.12, 0.53), Color("#ddff97"))
	for y: float in [0.54, 1.68]:
		Shape.add_primitive(body, _cylinder_mesh, Vector3(0, y, 0), Vector3(1.18, 0.17, 1.18), Color("#634036"))
		Shape.add_primitive(signs, _cylinder_mesh, Vector3(0, y + 0.073, 0), Vector3(1.08, 0.08, 1.08),
			Color("#c8ff6a") if charged else Color("#ffdf7d"))


static func shock_absorber(body: SurfaceTool, signs: SurfaceTool) -> void:
	Shape.add_primitive(body, _cylinder_mesh, Vector3(0, 0.91, 0), Vector3(0.56, 0.78, 0.56), Color("#27647f"))
	Shape.add_primitive(signs, _cylinder_mesh, Vector3(0, 1.46, 0), Vector3(0.22, 0.65, 0.22), Color("#dce6ed"))
	_coil(signs, 0.72, 1.52, 0.34, 0.073, 3.0, Color("#5fd1e7"))
	for y: float in [0.54, 1.73]:
		Shape.box(body, Vector3(0, y, 0), Vector3(0.85, 0.18, 0.51), "#244454")
		Shape.box(signs, Vector3(0, y, 0.262), Vector3(0.61, 0.065, 0.02), "#a9eaf4")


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
				Shape.quad(surface, previous[side], ring[side], ring[next], previous[next], tint)
		previous = ring


static func snowflake(body: SurfaceTool, signs: SurfaceTool) -> void:
	var center := Vector2(0, 1.19)
	for arm in 6:
		var direction := Vector2.UP.rotated(arm * TAU / 6.0)
		_ice_branch(body, signs, center, center + direction * 0.82)
		var fork := center + direction * 0.49
		for side: float in [-1.0, 1.0]:
			_ice_branch(body, signs, fork, fork + direction.rotated(side * TAU / 6.0) * 0.30)


static func _ice_branch(body: SurfaceTool, signs: SurfaceTool, start: Vector2, end: Vector2) -> void:
	var side := (end - start).normalized().orthogonal() * 0.098
	Shape.plate(body, PackedVector2Array([start - side, start + side, end + side, end - side]),
		0.10, 0.20, Color("#43a8cc"))
	side *= 0.63
	Shape.plate(signs, PackedVector2Array([start - side, start + side, end + side, end - side]),
		0.115, 0.018, Color("#e0f9ff"))


static func make_saucer_icon(body_paint: Material, sign_paint: Material) -> Mesh:
	var body := Shape.begin_surface(body_paint)
	var signs := Shape.begin_surface(sign_paint)
	Shape.add_primitive(body, _icon_sphere, Vector3.ZERO, Vector3(1.70, 0.35, 1.48), Color("#64c475"))
	Shape.add_primitive(body, _icon_sphere, Vector3(0, 0.04, 0), Vector3(1.37, 0.31, 1.22), Color("#a3e98d"))
	Shape.add_primitive(body, _icon_sphere, Vector3(0, 0.17, 0), Vector3(0.71, 0.65, 0.68), Color("#69aa92"))
	for index in 10:
		var angle := TAU * index / 10.0
		var point := Vector3(0.70 * cos(angle), 0.13, 0.61 * sin(angle))
		Shape.add_primitive(signs, _icon_sphere, point, Vector3.ONE * 0.092, Color("#faffae"))
	var mesh := body.commit()
	signs.commit(mesh)
	return mesh


static func balloon(body: SurfaceTool, signs: SurfaceTool) -> void:
	var coral := Color("#ff7773")
	Shape.add_primitive(body, _icon_sphere, Vector3(0, 1.33, 0), Vector3(1.25, 1.37, 0.95), coral)
	Shape.add_primitive(body, _icon_sphere, Vector3(0, 0.64, 0), Vector3(0.25, 0.16, 0.20), coral.darkened(0.18))
	# Une corde ondulée reste visible quand le ballon tourne dans la réserve.
	const POINTS := 8
	const SIDES := 5
	for index in POINTS:
		var from := float(index) / POINTS
		var to := float(index + 1) / POINTS
		var a := Vector3(0.10 * sin(TAU * from), 0.15 + 0.46 * from, 0)
		var b := Vector3(0.10 * sin(TAU * to), 0.15 + 0.46 * to, 0)
		for side in SIDES:
			var first := TAU * side / SIDES
			var second := TAU * (side + 1) / SIDES
			var u := Vector3(cos(first), 0, sin(first)) * 0.026
			var v := Vector3(cos(second), 0, sin(second)) * 0.026
			Shape.quad(signs, a + u, b + u, b + v, a + v, Color("#ffe4d5"))


static func ghost_emoji() -> QuadMesh:
	var font := SystemFont.new()
	font.disable_embedded_bitmaps = false
	font.allow_system_fallback = false
	font.font_names = ["Apple Color Emoji", "Noto Color Emoji", "Segoe UI Emoji"]
	if not font.has_char(GHOST_EMOJI):
		return null
	var server := TextServerManager.get_primary_interface()
	var font_rid: RID = font.get_rids()[0]
	var size := Vector2i(128, 0)
	var glyph := server.font_get_glyph_index(font_rid, size.x, GHOST_EMOJI, 0)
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


static func ghost(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.65, 0.56), Vector2(-0.40, 0.70), Vector2(-0.21, 0.48),
		Vector2(0.08, 0.69), Vector2(0.32, 0.53), Vector2(0.57, 0.68),
		Vector2(0.61, 1.14), Vector2(0.92, 1.32), Vector2(0.85, 1.56),
		Vector2(0.55, 1.47), Vector2(0.40, 1.80), Vector2(0.13, 1.98),
		Vector2(-0.20, 1.98), Vector2(-0.48, 1.79), Vector2(-0.60, 1.46),
		Vector2(-0.87, 1.54), Vector2(-0.96, 1.31), Vector2(-0.67, 1.14),
	])
	Shape.plate(body, outline, 0.11, 0.23, Color("#8c9bc8"))
	var inset := PackedVector2Array()
	var center := Vector2(0, 1.16)
	for point in outline:
		inset.append(center.lerp(point, 0.88))
	Shape.plate(signs, inset, 0.128, 0.027, Color("#f3f3ff"))
	for x: float in [-0.24, 0.22]:
		Shape.box(signs, Vector3(x, 1.50, 0.137), Vector3(0.15, 0.22, 0.022), "#292946")
	Shape.box(signs, Vector3(-0.01, 1.19, 0.137), Vector3(0.23, 0.18, 0.022), "#292946")


static func alien(body: SurfaceTool, signs: SurfaceTool) -> void:
	const HEIGHT := 1.80
	const WIDTH_TAPER := 1.16
	const DEPTH_TAPER := 0.23
	const TILT := -0.18
	const CHIN := Color("#7ab49a")
	const BROW := Color("#c9ead5")
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 12
	var skull := sphere.get_mesh_arrays()
	var points: PackedVector3Array = skull[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = skull[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = skull[Mesh.ARRAY_INDEX]
	for index in indices:
		var point := points[index]
		var normal := normals[index]
		var width := 1.58 + WIDTH_TAPER * point.y
		var depth := 1.17 + DEPTH_TAPER * point.y
		# La déformation élargit le front et ramène le menton vers l'avant.
		normal.x /= width
		normal.z /= depth
		normal.y -= normal.x * WIDTH_TAPER * point.x + normal.z * (DEPTH_TAPER * point.z + TILT)
		normal.y /= HEIGHT
		body.set_normal(normal.normalized())
		body.set_color(CHIN.lerp(BROW, smoothstep(-0.5, 0.5, point.y)))
		body.add_vertex(Vector3(point.x * width, 1.24 + HEIGHT * point.y, point.z * depth + TILT * point.y))

	sphere.radial_segments = 16
	sphere.rings = 8
	var detail := sphere.get_mesh_arrays()
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.39, 1.34, 0.46)
		var tilt := Basis.from_euler(Vector3(0, side * 0.40, side * 0.48))
		_alien_detail(body, detail, eye, tilt, Vector3(0.73, 0.38, 0.27), Color("#142334"))
		var glint := eye + tilt * Vector3(-0.085, 0.066, 0.119)
		_alien_detail(signs, detail, glint, tilt, Vector3(0.15, 0.049, 0.035), Color("#d7f8ed"))
	_alien_detail(body, detail, Vector3(0, 0.79, 0.524), Basis.IDENTITY,
		Vector3(0.22, 0.046, 0.07), Color("#334c46"))
	body.index()
	signs.index()


static func _alien_detail(surface: SurfaceTool, sphere: Array, center: Vector3, tilt: Basis, size: Vector3,
		color: Color) -> void:
	var points: PackedVector3Array = sphere[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = sphere[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = sphere[Mesh.ARRAY_INDEX]
	surface.set_color(color)
	for index in indices:
		surface.set_normal((tilt * (normals[index] / size)).normalized())
		surface.add_vertex(center + tilt * (points[index] * size))
