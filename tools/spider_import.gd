@tool
extends EditorScenePostImport
## Une surface par pièce articulée. Les 29 teintes de Blender restent sur les sommets.

func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		part.mesh = _painted_mesh(part.mesh, part.name == &"Canon_recul")
	return scene


static func _painted_mesh(source: Mesh, cannon: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var pigments := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var paint := source.surface_get_material(i) as StandardMaterial3D
		# UV.x conserve la métallisation, UV.y distingue optiques, bobines et vérins.
		var zone := 0.0
		if paint.emission_enabled:
			zone = 2.0 if cannon else 1.0
		elif paint.resource_name in ["Lagon", "Écume"]:
			zone = 3.0
		var offset := vertices.size()
		for index in arrays[Mesh.ARRAY_INDEX]:
			indices.append(offset + index)
		vertices.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for j in range(offset, vertices.size()):
			colors.append(paint.albedo_color)
			pigments.append(Vector2(paint.metallic, zone))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = pigments
	data[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result
