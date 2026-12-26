@tool
extends RefCounted
## Primitives communes aux objets de route. Les sommets sont livrés aux
## surfaces du corps et des repères lumineux, dans l’ordre attendu par Godot.

static var _box_arrays := BoxMesh.new().get_mesh_arrays()


static func make_paint(unshaded: bool, metallic := 0.0, roughness := 0.83) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = metallic
	paint.roughness = roughness
	if unshaded:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


static func spell_paint(tint: Color) -> StandardMaterial3D:
	var paint := make_paint(false, 0.0, 0.35)
	paint.emission_enabled = true
	paint.emission = tint
	paint.emission_energy_multiplier = 0.28
	return paint


static func begin_surface(paint: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	return surface


static func regular_polygon(center: Vector2, radius: float, sides: int, offset := 0.0) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for side in sides:
		outline.append(center + Vector2.from_angle(offset + TAU * side / sides) * radius)
	return outline


static func plate(surface: SurfaceTool, profile: PackedVector2Array, front: float, depth: float, color: Color) -> void:
	var points := PackedVector3Array()
	for p in profile:
		points.append(Vector3(p.x, p.y, front))
	var indices := Geometry2D.triangulate_polygon(profile)
	var back := Vector3(0, 0, -depth)
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		triangle(surface, a, b, c, color)
		triangle(surface, a + back, c + back, b + back, color.darkened(0.18))
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		quad(surface, a, a + back, b + back, b, color.darkened(0.26))


static func box(surface: SurfaceTool, center: Vector3, size: Vector3, hex: String) -> void:
	_add_arrays(surface, _box_arrays, center, size, Color(hex))


static func add_primitive(surface: SurfaceTool, primitive: PrimitiveMesh, center: Vector3, size: Vector3, color: Color) -> void:
	_add_arrays(surface, primitive.get_mesh_arrays(), center, size, color)


static func _add_arrays(surface: SurfaceTool, arrays: Array, center: Vector3, size: Vector3, color: Color) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	surface.set_color(color)
	for index in indices:
		surface.set_normal(normals[index])
		surface.add_vertex(center + points[index] * size)


static func quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	triangle(surface, a, b, c, color)
	triangle(surface, a, c, d, color)


static func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.set_color(color)
	# Godot affiche les triangles dont les sommets tournent dans le sens horaire.
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
