extends RefCounted

const Oil := preload("res://view/biomes/oil_pigment.gd")
const BASE_Y := -240.0
const REACH := 940.0
const SEGMENTS := 52

static func build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4277
	for side: float in [-1.0, 1.0]:
		_ridge(surface, rng, side)
	return surface.commit()

static func _ridge(surface: SurfaceTool, rng: RandomNumberGenerator, side: float) -> void:
	var foot := PackedVector3Array()
	var fold := PackedVector3Array()
	var crest := PackedVector3Array()
	# Les deux pans longent la route. Leurs crêtes s'abaissent vers la fuite,
	# dans les deux sens pour accompagner la caméra du départ cinématique.
	for i in SEGMENTS + 1:
		var z := side * lerpf(-REACH, REACH, float(i) / SEGMENTS)
		var depth := absf(z)
		var along := depth / REACH
		var x := 308.0 - 94.0 * along * along
		var mass := 0.5 + 0.29 * sin(z * 0.015 + side * 2.0) + 0.21 * cos(z * 0.029 - side)
		var y := 220.0 + 0.085 * depth + 48.0 * mass + rng.randf_range(-13.0, 12.0)
		y *= 1.0 - smoothstep(410.0, REACH, depth)
		foot.append(Vector3(side * (x - 46.0 + rng.randf_range(-9.0, 9.0)), 0.0, z))
		fold.append(Vector3(side * (x - 23.0 + rng.randf_range(-10.0, 10.0)),
			y * rng.randf_range(0.66, 0.86), z + rng.randf_range(-9.0, 9.0)))
		crest.append(Vector3(side * (x + rng.randf_range(-13.0, 13.0)), y, z + rng.randf_range(-11.0, 11.0)))
	var shade := Color("#516685")
	var light := Color("#a2b3c2")
	for i in SEGMENTS:
		var j := i + 1
		_facet(surface, foot[i], foot[j], fold[i], shade, light, rng.randf_range(0.0, 0.19))
		_facet(surface, foot[j], fold[j], fold[i], shade, light, rng.randf_range(0.12, 0.32))
		_facet(surface, fold[i], fold[j], crest[j], shade, light, rng.randf_range(0.0, 0.19))
		_facet(surface, fold[i], crest[j], crest[i], shade, light, rng.randf_range(0.12, 0.32))

static func _facet(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		shade: Color, light: Color, fleck: float) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var t := clampf(0.34 + 0.54 * normal.dot(Vector3(-0.88, 0.30, 0.32)) + fleck, 0.0, 1.0)
	surface.set_normal(normal)
	# Godot utilise un ordre horaire pour les faces avant.
	Oil.add_face(surface, a, c, b, shade.lerp(light, t), 0.25)
