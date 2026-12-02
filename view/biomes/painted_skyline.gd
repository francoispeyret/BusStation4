extends RefCounted

static func build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4277
	_ridge(surface, rng, 269.0, 34.0, Color("#727fa0"), Color("#a2b3c2"))
	_ridge(surface, rng, 205.0, 0.0, Color("#516685"), Color("#86a4b3"))
	return surface.commit()

static func _ridge(surface: SurfaceTool, rng: RandomNumberGenerator, depth: float, lift: float,
		shade: Color, light: Color) -> void:
	var foot := PackedVector3Array()
	var fold := PackedVector3Array()
	var crest := PackedVector3Array()
	for i in 28:
		var x := -530.0 + 39.0 * i + rng.randf_range(-13.0, 13.0)
		var mass := 0.5 + 0.5 * sin(i * 0.88 + depth * 0.19)
		var pass_height := 11.0 * smoothstep(25.0, 170.0, absf(x + 24.0))
		var y := lift + 21.0 + pass_height + mass * 15.0 + rng.randf_range(-5.0, 9.0)
		var z := -depth + rng.randf_range(-16.0, 16.0)
		foot.append(Vector3(x, -10.0, z + 20.0))
		fold.append(Vector3(x + rng.randf_range(-14.0, 14.0), y * 0.53, z + 15.0))
		crest.append(Vector3(x + rng.randf_range(-11.0, 11.0), y, z))
	for i in foot.size() - 1:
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
	surface.set_color(shade.lerp(light, t))
	# Godot utilise un ordre horaire pour les faces avant.
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
