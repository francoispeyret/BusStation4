extends RefCounted

const SURFACE := 0.72
const DIRECTION := Vector3(-0.74, 0.51, 0.44)

static func face_colors(a: Vector3, b: Vector3, c: Vector3, base: Color, strength := 1.0) -> PackedColorArray:
	var distances := Vector3(0.0, (b - a).dot(DIRECTION), (c - a).dot(DIRECTION))
	var low := minf(0.0, minf(distances.y, distances.z))
	var high := maxf(0.0, maxf(distances.y, distances.z))
	var ramp := Vector3(0.0, 0.5, 1.0)
	if high - low > 0.0001:
		ramp = (distances - Vector3.ONE * low) / (high - low)
	# Une nuance commune aux trois sommets distingue la face de ses voisines.
	var seed := hash(a + b + c)
	var hue_offset := float((seed >> 8) & 0xff) / 127.5 - 1.0
	var value_offset := float((seed >> 16) & 0xff) / 127.5 - 1.0
	var hue := fposmod(base.h + 0.012 * hue_offset, 1.0)
	var saturation := base.s
	var value := minf(1.0, base.v * (1.0 + 0.048 * value_offset))
	# Les verts lumineux acceptent des écarts plus marqués sur les faces ensoleillées.
	var accent := smoothstep(0.48, 0.82, saturation) * smoothstep(0.42, 0.70, base.v)
	var fade := (0.045 + 0.013 * accent) * smoothstep(0.02, 0.22, saturation) * strength
	var light := minf(value, (0.012 + 0.050 * base.v + 0.026 * accent) * strength)
	var shade := Color.from_hsv(hue, minf(1.0, saturation + fade), value - light, SURFACE)
	var lit := Color.from_hsv(hue, maxf(0.0, saturation - fade), minf(1.0, value + light), SURFACE)
	return PackedColorArray([shade.lerp(lit, ramp.x), shade.lerp(lit, ramp.y), shade.lerp(lit, ramp.z)])

static func face_uvs(a: Vector3, b: Vector3, c: Vector3) -> PackedVector2Array:
	# La plus longue arête oriente la touche, quelle que soit la taille de la face.
	var ab := b - a
	var bc := c - b
	var ca := a - c
	var start := 0
	var edge := ab
	var across := -ca
	if bc.length_squared() > edge.length_squared():
		start = 1
		edge = bc
		across = -ab
	if ca.length_squared() > edge.length_squared():
		start = 2
		edge = ca
		across = -bc
	var projected := 0.5
	var length_squared := edge.length_squared()
	if length_squared > 0.0:
		projected = clampf(across.dot(edge) / length_squared, 0.0, 1.0)
	# Chaque motif occupe un intervalle distinct dans UV2.x, sans repli sur la face.
	var variation := hash(a + b + c)
	var swatch := float(variation & 3) * 2.0
	var mirrored := (variation & 4) != 0
	var uvs := PackedVector2Array()
	uvs.resize(3)
	uvs[start] = Vector2(swatch + float(mirrored), 0.0)
	uvs[(start + 1) % 3] = Vector2(swatch + float(not mirrored), 0.0)
	uvs[(start + 2) % 3] = Vector2(swatch + (1.0 - projected if mirrored else projected), 1.0)
	return uvs

static func add_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, base: Color, strength := 1.0) -> void:
	var colors := face_colors(a, b, c, base, strength)
	var uvs := face_uvs(a, b, c)
	surface.set_color(colors[0])
	surface.set_uv2(uvs[0])
	surface.add_vertex(a)
	surface.set_color(colors[1])
	surface.set_uv2(uvs[1])
	surface.add_vertex(b)
	surface.set_color(colors[2])
	surface.set_uv2(uvs[2])
	surface.add_vertex(c)
