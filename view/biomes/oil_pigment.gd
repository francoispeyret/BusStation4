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
	var hue := base.h
	var saturation := base.s
	var value := base.v
	# Les verts lumineux acceptent des écarts plus marqués sur les faces ensoleillées.
	var accent := smoothstep(0.48, 0.82, saturation) * smoothstep(0.42, 0.70, value)
	var fade := (0.045 + 0.013 * accent) * smoothstep(0.02, 0.22, saturation) * strength
	var light := minf(value, (0.012 + 0.050 * value + 0.026 * accent) * strength)
	var shade := Color.from_hsv(hue, minf(1.0, saturation + fade), value - light, SURFACE)
	var lit := Color.from_hsv(hue, maxf(0.0, saturation - fade), minf(1.0, value + light), SURFACE)
	return PackedColorArray([shade.lerp(lit, ramp.x), shade.lerp(lit, ramp.y), shade.lerp(lit, ramp.z)])

static func add_face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, base: Color, strength := 1.0) -> void:
	var colors := face_colors(a, b, c, base, strength)
	surface.set_color(colors[0])
	surface.add_vertex(a)
	surface.set_color(colors[1])
	surface.add_vertex(b)
	surface.set_color(colors[2])
	surface.add_vertex(c)
