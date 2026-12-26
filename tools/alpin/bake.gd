extends SceneTree
## Convertit les pièces Blender dans le repère et les matériaux de la flotte.
const FLEET := preload("res://view/arcade_meshes.res")
const SOURCE := "res://build/alpin/parts.glb"
const OUTPUT := "res://view/styles/alpin.res"

var parts := MeshLibrary.new()


func _initialize() -> void:
	var model := FLEET.get_item_mesh(FLEET.find_item_by_name("alpin"))
	var enamel: StandardMaterial3D = model.surface_get_material(0)
	assert(enamel.has_meta("enamel"))
	_split_panels(model.surface_get_arrays(0), enamel)
	var wheel: StandardMaterial3D = FLEET.get_item_mesh(FLEET.find_item_by_name("alpin-wheel-0")).surface_get_material(0)
	var state := GLTFState.new()
	var result := GLTFDocument.new().append_from_file(SOURCE, state)
	if result != OK:
		printerr("Export Blender absent ou invalide — ", SOURCE)
		quit(result)
		return
	for node: GLTFNode in state.get_nodes():
		var mesh: ImporterMesh = state.get_meshes()[node.mesh].mesh
		var data := mesh.get_surface_arrays(0)
		var key := node.original_name
		if key.begins_with("Wheel"):
			for side: int in [-1, 1]:
				var piece := _surface(wheel)
				_add_piece(piece, data, side)
				_save("Wheel46" + ("L" if side < 0 else "R") + key.right(1), piece)
		else:
			var piece := _surface(enamel)
			for side: int in [-1, 1]:
				_add_piece(piece, data, side)
			_save("alpin/" + key, piece)
	var wheels := {}
	for axle: Dictionary in FLEET.get_meta("fleet")[0].wheels:
		wheels[axle.key] = "Wheel46L" if axle.x < 0 else "Wheel46R"
	parts.set_meta("wheels", wheels)
	print(parts.get_item_list().size(), " maillages de L’Alpin")
	quit(ResourceSaver.save(parts, OUTPUT, ResourceSaver.FLAG_COMPRESS))


func _surface(paint: StandardMaterial3D) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	return surface


func _save(key: String, surface: SurfaceTool) -> void:
	surface.index()
	var mesh := surface.commit()
	mesh.resource_name = key
	var id := parts.get_last_unused_item_id()
	parts.create_item(id)
	parts.set_item_name(id, key)
	parts.set_item_mesh(id, mesh)


func _add_piece(surface: SurfaceTool, data: Array, side: int) -> void:
	# Rotation de 180° autour de la verticale pour la gauche. Le triangle reste orienté.
	var axis := Vector3(side, 1, side)
	for k: int in data[Mesh.ARRAY_INDEX]:
		var color: Color = data[Mesh.ARRAY_COLOR][k]
		surface.set_color(color.linear_to_srgb())
		surface.set_normal(data[Mesh.ARRAY_NORMAL][k] * axis)
		surface.add_vertex(data[Mesh.ARRAY_VERTEX][k] * axis)


func _mountains(point: Vector3) -> bool:
	return absf(point.x) > 1.187 and absf(point.z) < 1.0 and point.y > 0.61 and point.y < 1.36


func _split_panels(data: Array, paint: StandardMaterial3D) -> void:
	# Le GLB de la flotte réunit l’émail rouge, les garnitures et le motif sur une même
	# surface. La version neutre garde les ombres peintes des passages de roue et ouïes.
	var surfaces := {}
	for key in ["Trim", "Stock", "Base", "Vinyl0"]:
		surfaces[key] = _surface(paint)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		var mountain := _mountains(points[index[i]]) and _mountains(points[index[i + 1]]) \
			and _mountains(points[index[i + 2]])
		var ink := colors[index[i]]
		var red := ink.s > 0.45 and ink.r > 0.25 and (ink.h < 0.022 or ink.h > 0.94)
		var key := "Vinyl0" if mountain else ("Stock" if red else "Trim")
		for j in 3:
			var k := index[i + j]
			var color := colors[k]
			surfaces[key].set_color(color)
			surfaces[key].set_normal(data[Mesh.ARRAY_NORMAL][k])
			surfaces[key].add_vertex(points[k])
			if key == "Stock":
				var value := minf(1.0, color.r / 0.9569)
				surfaces.Base.set_color(Color(value, value, value))
				surfaces.Base.set_normal(data[Mesh.ARRAY_NORMAL][k])
				surfaces.Base.add_vertex(points[k])
	for key: String in surfaces:
		_save("alpin/" + key, surfaces[key])
