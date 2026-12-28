@tool
extends RefCounted
## Radar et obstacles de course dont les formes sont construites à la demande.

const Shape := preload("res://view/items/item_geometry.gd")
const Run := preload("res://arcade/run.gd")
const FONT := preload("res://assets/archivo-black.woff2")
const RADAR_PANEL_HEIGHT := 1.45
const RADAR_PANEL_Y := Run.RADAR_HEIGHT - RADAR_PANEL_HEIGHT * 0.5
const RADAR_STATUS_SURFACE := 2

# Un seul TextMesh conserve les contours des chiffres pour tous les portiques.
static var _radar_numerals := _make_radar_numerals()


static func oil_spill() -> ArrayMesh:
	const SIDES := 32
	const RADII := [0.0, 0.51, 0.80, 1.0]
	const OIL := Color("#12111a")
	const EDGE := Color("#22181a")
	const FILM := [Color("#343d63"), Color("#48665f"), Color("#785967")]
	var paint := Shape.make_paint(false, 0.24, 0.31)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := Shape.begin_surface(paint)
	for ring in RADII.size():
		# Rayon relatif au contour irrégulier, pour réserver un liseré sombre.
		surface.set_uv(Vector2(RADII[ring], 0.0))
		for i in SIDES:
			# Les bandes irrégulières d'irisation suivent le bord noir de la flaque.
			var angle := TAU * i / SIDES
			var outline := 0.87 + 0.08 * sin(3.0 * angle) + 0.05 * cos(7.0 * angle)
			var radius: float = RADII[ring] * outline
			var color := OIL
			if ring == 3:
				color = EDGE
			elif ring > 0:
				var band := 0.5 + 0.5 * sin(2.0 * angle + ring * 0.8)
				var tint := FILM[0].lerp(FILM[1], 0.5 + 0.5 * cos(angle))
				tint = tint.lerp(FILM[2], 0.5 + 0.5 * sin(angle + ring))
				color = OIL.lerp(tint, band * (0.40 if ring == 1 else 0.82))
			surface.set_color(color)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(1.12 * radius * cos(angle), 0.026, 0.97 * radius * sin(angle)))
	for ring in range(1, RADII.size()):
		for i in SIDES:
			var inner := (ring - 1) * SIDES
			var outer := ring * SIDES
			var next := (i + 1) % SIDES
			for index in [inner + i, outer + i, outer + next]:
				surface.add_index(index)
			if ring > 1:
				for index in [inner + i, outer + next, inner + next]:
					surface.add_index(index)
	return surface.commit()


static func radar(body: SurfaceTool, signs: SurfaceTool, status: SurfaceTool, lane_count: int, speed_limit: int) -> void:
	var half_width := Run.radar_half_width(lane_count)
	var width := half_width * 2.0
	for side: float in [-1.0, 1.0]:
		var x := side * half_width
		Shape.box(body, Vector3(x, 0.13, 0), Vector3(0.42, 0.26, 0.78), "#475257")
		Shape.box(body, Vector3(x, 2.26, 0), Vector3(0.20, 4.32, 0.30), "#42474d")
		for y: float in [0.72, 1.28, 1.84, 2.40, 2.96, 3.52]:
			Shape.box(signs, Vector3(x, y, 0.153), Vector3(0.18, 0.20, 0.02), "#ffc166")
		Shape.box(signs, Vector3(side * (half_width - 0.32), RADAR_PANEL_Y, 0.30), Vector3(0.30, 0.22, 0.08), "#ffbf68")
	Shape.box(body, Vector3(0, RADAR_PANEL_Y, 0), Vector3(width + 0.25, RADAR_PANEL_HEIGHT, 0.44), "#3f4950")
	Shape.box(status, Vector3(0, RADAR_PANEL_Y, 0.22), Vector3(width + 0.07, 1.28, 0.08), "#e55a41")
	Shape.box(signs, Vector3(0, RADAR_PANEL_Y, 0.27), Vector3(1.94, 1.10, 0.08), "#213036")
	_radar_numerals.text = str(speed_limit)
	Shape.add_primitive(signs, _radar_numerals, Vector3(0, RADAR_PANEL_Y, 0.32), Vector3.ONE, Color("#fff8e1"))


static func _make_radar_numerals() -> TextMesh:
	var numerals := TextMesh.new()
	numerals.font = FONT
	numerals.font_size = 56
	numerals.pixel_size = 0.022
	numerals.depth = 0.0
	return numerals


static func rockfall(body: SurfaceTool, signs: SurfaceTool) -> void:
	_stone(body, Vector3(-0.19, 0, -0.08), Vector3(1.66, 1.09, 1.31), Color("#74685e"))
	_stone(body, Vector3(0.67, 0, 0.23), Vector3(0.88, 0.61, 0.72), Color("#87786a"))
	_stone(body, Vector3(-0.83, 0, 0.39), Vector3(0.57, 0.40, 0.58), Color("#675c55"))
	for x: float in [-1.05, 1.05]:
		Shape.box(body, Vector3(x, 0.29, 0.59), Vector3(0.11, 0.58, 0.14), "#3d3630")
		Shape.box(signs, Vector3(x, 0.48, 0.666), Vector3(0.13, 0.13, 0.04), "#ffac4d")


static func hypnosis(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector3(0, 1.32, 0)
	const FACE_RADIUS := 0.99
	const FACE_RINGS := 8
	# Soutenir le cadran sans déplacer son sommet, qui fixe la hauteur de franchissement.
	Shape.box(body, Vector3(0, 0.065, -0.04), Vector3(0.94, 0.13, 0.56), "#2b2d3b")
	Shape.box(body, Vector3(0, 0.205, -0.04), Vector3(0.50, 0.19, 0.28), "#697086")
	# Profil du carter depuis le dos, suivi par le rebord autour du cadran.
	var housing := PackedVector2Array([
		Vector2(0, -0.39), Vector2(0.62, -0.39), Vector2(0.87, -0.32),
		Vector2(1.06, -0.21), Vector2(1.10, -0.13), Vector2(1.10, 0.09),
		Vector2(1.06, 0.19), Vector2(1.02, 0.22), Vector2(FACE_RADIUS, _hypnosis_face_z(FACE_RADIUS)),
	])
	var housing_colors := [
		"#383a4a", "#515467", "#363949", "#697086", "#2b2d3b", "#53586e", "#707488", "#21212a",
	]
	for i in range(housing.size() - 1):
		_hypnosis_ring(body, CENTER, housing[i], housing[i + 1], Color(housing_colors[i]))
	for i in FACE_RINGS:
		var outer := FACE_RADIUS * float(FACE_RINGS - i) / FACE_RINGS
		var inner := FACE_RADIUS * float(FACE_RINGS - i - 1) / FACE_RINGS
		var ivory := Color("#fffdf5").lerp(Color("#dfdfeb"), outer * outer)
		_hypnosis_ring(signs, CENTER, Vector2(outer, _hypnosis_face_z(outer)),
			Vector2(inner, _hypnosis_face_z(inner)), ivory)
	_hypnosis_spiral(body, signs, CENTER)


static func _hypnosis_face_z(radius: float) -> float:
	return 0.255 - 0.08 * radius * radius


static func _hypnosis_ring(surface: SurfaceTool, center: Vector3, rear: Vector2, front: Vector2, color: Color) -> void:
	const SIDES := 48
	for i in SIDES:
		var first := Vector2.from_angle(TAU * i / SIDES)
		var next := Vector2.from_angle(TAU * (i + 1) / SIDES)
		var a := center + Vector3(first.x * rear.x, first.y * rear.x, rear.y)
		var b := center + Vector3(next.x * rear.x, next.y * rear.x, rear.y)
		var c := center + Vector3(next.x * front.x, next.y * front.x, front.y)
		var d := center + Vector3(first.x * front.x, first.y * front.x, front.y)
		if rear.x > 0.0:
			Shape.triangle(surface, a, b, c, color)
		if front.x > 0.0:
			Shape.triangle(surface, a, c, d, color)


static func _hypnosis_spiral(body: SurfaceTool, signs: SurfaceTool, center: Vector3) -> void:
	const SEGMENTS := 80
	const END_ANGLE := TAU * 2.5
	const INNER_RADIUS := 0.09
	const OUTER_RADIUS := 0.90
	const RADIAL_ADVANCE := (OUTER_RADIUS - INNER_RADIUS) / END_ANGLE
	const HALF_WIDTH := 0.079
	const BEVEL := 0.016
	const HEIGHT := 0.107
	const DARK := Color("#12121a")
	const EDGE := Color("#333344")
	var previous := PackedVector3Array()
	for step in range(SEGMENTS + 1):
		var progress := float(step) / SEGMENTS
		var angle := END_ANGLE * progress
		var direction := Vector2.from_angle(angle)
		var radius := lerpf(INNER_RADIUS, OUTER_RADIUS, progress)
		var tangent := direction * RADIAL_ADVANCE + Vector2(-direction.y, direction.x) * radius
		var across := Vector2(tangent.y, -tangent.x).normalized() * HALF_WIDTH
		var path := center + Vector3(direction.x * radius, direction.y * radius, _hypnosis_face_z(radius) - 0.018)
		var edge := Vector3(across.x, across.y, 0)
		var lip := edge * (1.0 - BEVEL / HALF_WIDTH)
		var bevel_base := Vector3.BACK * (HEIGHT - BEVEL)
		var top := Vector3.BACK * HEIGHT
		var section := PackedVector3Array([
			path - edge, path + edge, path + edge + bevel_base, path + lip + top,
			path - lip + top, path - edge + bevel_base,
		])
		if step > 0:
			for i in range(1, section.size()):
				var next := (i + 1) % section.size()
				var surface := signs if i == 3 else body
				var color := EDGE if i == 2 or i == 4 else DARK
				Shape.quad(surface, previous[i], section[i], section[next], previous[next], color)
		if step == 0 or step == SEGMENTS:
			if step == SEGMENTS:
				section.reverse()
			for i in range(1, section.size() - 1):
				Shape.triangle(body, section[0], section[i], section[i + 1], DARK)
		previous = section


static func stop_sign(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector2(0, 1.90)
	const OCTAGON_ANGLE := PI / 8.0
	var rubber := CylinderMesh.new()
	rubber.radial_segments = 8
	rubber.rings = 0
	rubber.height = 1.0
	rubber.bottom_radius = 0.55
	rubber.top_radius = 0.41
	Shape.add_primitive(body, rubber, Vector3(0, 0.115, -0.08), Vector3(0.82, 0.23, 0.94), Color("#3c454b"))
	Shape.box(body, Vector3(0, 0.24, -0.09), Vector3(0.29, 0.16, 0.28), "#4f575d")
	Shape.box(body, Vector3(0, 1.09, -0.12), Vector3(0.15, 1.80, 0.18), "#78828a")
	Shape.box(body, Vector3(0, 1.90, -0.245), Vector3(0.59, 0.42, 0.16), "#555d65")
	for x: float in [-0.21, 0.21]:
		Shape.box(body, Vector3(x, 1.90, -0.329), Vector3(0.095, 0.095, 0.034), "#a1a8ac")

	# Les flancs et les chanfreins relient le dos métallique à la face réfléchissante.
	var profiles: Array[Vector2] = [Vector2(0.96, -0.21), Vector2(1.04, -0.15),
		Vector2(1.04, 0.12), Vector2(1.00, 0.20)]
	var edge_colors: Array[Color] = [Color("#7d8a92"), Color("#65444c"), Color("#9e2937")]
	var rings: Array[PackedVector3Array] = []
	for profile in profiles:
		var ring := PackedVector3Array()
		for point in Shape.regular_polygon(CENTER, profile.x, 8, OCTAGON_ANGLE):
			ring.append(Vector3(point.x, point.y, profile.y))
		rings.append(ring)
	var face := Shape.regular_polygon(CENTER, 0.91, 8, OCTAGON_ANGLE)
	for side in 8:
		var next := (side + 1) % 8
		for layer in edge_colors.size():
			var rear := rings[layer]
			var front := rings[layer + 1]
			Shape.quad(body, rear[side], rear[next], front[next], front[side], edge_colors[layer])
		Shape.triangle(body, Vector3(CENTER.x, CENTER.y, -0.21), rings[0][next], rings[0][side], Color("#5f6971"))
		var a := Vector3(face[side].x, face[side].y, 0.19)
		var b := Vector3(face[next].x, face[next].y, 0.19)
		Shape.quad(signs, rings[3][side], rings[3][next], b, a, Color("#fff9ee"))
		Shape.triangle(signs, Vector3(CENTER.x, CENTER.y, 0.19), a, b, Color("#c42632"))

	var lettering := TextMesh.new()
	lettering.font = FONT
	lettering.text = "STOP"
	lettering.font_size = 56
	lettering.curve_step = 2.0
	lettering.pixel_size = 1.43 / FONT.get_string_size(lettering.text, HORIZONTAL_ALIGNMENT_CENTER, -1, lettering.font_size).x
	lettering.depth = 0.05
	Shape.add_primitive(signs, lettering, Vector3(0, CENTER.y, 0.215), Vector3.ONE, Color("#fff9ee"))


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
		Shape.quad(surface, origin + left * foot_scale, origin + right * foot_scale, b, a, tint)
		Shape.triangle(surface, a, b, tip, tint.lightened(0.13))
