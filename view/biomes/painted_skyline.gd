extends RefCounted

const Oil := preload("res://view/biomes/oil_pigment.gd")
const BASE_Y := -180.0
const SEGMENTS := 60

static func build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4277
	_ridge(surface, rng, 1020.0, 15.0, Color("#727fa0"), Color("#a2b3c2"))
	_ridge(surface, rng, 850.0, 0.0, Color("#516685"), Color("#86a4b3"))
	return surface.commit()

static func _ridge(surface: SurfaceTool, rng: RandomNumberGenerator, radius: float, lift: float,
		shade: Color, light: Color) -> void:
	var foot := PackedVector3Array()
	var fold := PackedVector3Array()
	var crest := PackedVector3Array()
	# Les anneaux entourent la caméra, au-delà de tous les tronçons visibles.
	for i in SEGMENTS:
		var angle := TAU * float(i) / float(SEGMENTS) + rng.randf_range(-0.018, 0.018)
		var mass := 0.5 + 0.28 * sin(angle * 5.0 + radius * 0.014)
		mass += 0.22 * cos(angle * 8.0 - radius * 0.009)
		var shoulder := smoothstep(0.10, 0.44, absf(sin(angle * 0.5)))
		var saddle := 1.0 - smoothstep(0.06, 0.52, absf(wrapf(angle, -PI, PI)))
		var y := 172.0 + lift + 35.0 * mass + (14.0 + 20.0 * mass) * shoulder - 34.0 * saddle
		y += rng.randf_range(-7.0, 10.0)
		foot.append(_point(angle, radius - 34.0 + rng.randf_range(-11.0, 11.0), 0.0))
		fold.append(_point(angle + rng.randf_range(-0.017, 0.017),
			radius - 22.0 + rng.randf_range(-9.0, 9.0), y * 0.53))
		crest.append(_point(angle + rng.randf_range(-0.017, 0.017),
			radius + rng.randf_range(-13.0, 13.0), y))
	for i in SEGMENTS:
		var j := (i + 1) % SEGMENTS
		_facet(surface, foot[i], foot[j], fold[i], shade, light, rng.randf_range(0.0, 0.19))
		_facet(surface, foot[j], fold[j], fold[i], shade, light, rng.randf_range(0.12, 0.32))
		_facet(surface, fold[i], fold[j], crest[j], shade, light, rng.randf_range(0.0, 0.19))
		_facet(surface, fold[i], crest[j], crest[i], shade, light, rng.randf_range(0.12, 0.32))

static func _point(angle: float, radius: float, y: float) -> Vector3:
	return Vector3(radius * sin(angle), y, -radius * cos(angle))

static func _facet(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		shade: Color, light: Color, fleck: float) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var t := clampf(0.34 + 0.54 * normal.dot(Vector3(-0.88, 0.30, 0.32)) + fleck, 0.0, 1.0)
	surface.set_normal(normal)
	# Godot utilise un ordre horaire pour les faces avant.
	Oil.add_face(surface, a, c, b, shade.lerp(light, t), 0.25)
