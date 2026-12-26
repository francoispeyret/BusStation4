extends RefCounted
## Style local par bus. Les composantes x, y et z désignent la peinture, les roues et les flancs.
const MODELS := preload("res://view/arcade_meshes.res")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Paints := preload("res://view/coach_paints.gd")

# Charger la bibliothèque uniquement à la première personnalisation du modèle.
# Les exemplaires de série et le trafic continuent de partager les maillages d’origine.
static var _libraries := {}


static func mesh(key: String, style: Vector3i) -> Mesh:
	var source := MODELS.get_item_mesh(MODELS.find_item_by_name(key))
	if style == Vector3i.ZERO:
		return source
	var id := key.get_slice("-", 0)
	if not _libraries.has(id):
		_libraries[id] = load("res://view/styles/%s.res" % id)
	var parts: MeshLibrary = _libraries[id]
	var wheels: Dictionary = parts.get_meta("wheels")
	if wheels.has(key):
		if style.y == 0:
			return source
		return parts.get_item_mesh(parts.find_item_by_name(wheels[key] + str(style.y)))
	if style.x == 0 and style.z == 0:
		return source
	var prefix := key + "/"
	if parts.find_item_by_name(prefix + "Base") < 0 and parts.find_item_by_name(prefix + "Vinyl0") < 0:
		return source
	var body := ArrayMesh.new()
	body.resource_name = key
	_layer(body, parts, prefix + "Trim")
	var paint_index := body.get_surface_count()
	_layer(body, parts, prefix + ("Stock" if style.x == 0 else "Base"))
	if style.x > 0 and paint_index < body.get_surface_count():
		var selection := Paints.paint(id, style.x)
		var finish: Vector3 = Paints.FINISHES[selection.finish]
		var paint := body.surface_get_material(paint_index).duplicate() as StandardMaterial3D
		paint.albedo_color = selection.color
		paint.roughness = finish.x
		paint.metallic = finish.y
		paint.metallic_specular = finish.z
		body.surface_set_material(paint_index, paint)
	_layer(body, parts, prefix + "Vinyl" + str(style.z))
	for i in source.get_surface_count():
		var material := source.surface_get_material(i)
		if material.has_meta("glass_layer") or material.get_meta("lens", 0) > 0:
			_append(body, source, i, "Glass" if material.has_meta("glass_layer") else "Lens")
	return body


static func _layer(body: ArrayMesh, parts: MeshLibrary, name: String) -> void:
	var item := parts.find_item_by_name(name)
	if item < 0:
		return
	var piece := PaintedMesh.standard(parts.get_item_mesh(item))
	for i in piece.get_surface_count():
		_append(body, piece, i, name.get_slice("/", 1))


static func _append(body: ArrayMesh, source: Mesh, index: int, name: String) -> void:
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(index))
	var surface := body.get_surface_count() - 1
	body.surface_set_material(surface, source.surface_get_material(index))
	body.surface_set_name(surface, name)
