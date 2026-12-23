@tool
extends EditorScenePostImport
## Une surface par pièce articulée. Les aplats du GLB deviennent des couleurs de sommet.
## UV.x transporte l'intensité des verres lumineux et UV.y la métallisation.

func _post_import(scene: Node) -> Object:
	var meshes := {}
	for piece: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var source := piece.mesh
		if not meshes.has(source):
			meshes[source] = _combine(source)
		piece.mesh = meshes[source]
	return scene


func _combine(source: Mesh) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var response := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in source.get_surface_count():
		var paint := source.surface_get_material(i) as StandardMaterial3D
		var light := paint.emission_energy_multiplier if paint.emission_enabled else 0.0
		var data := source.surface_get_arrays(i)
		var offset := vertices.size()
		vertices.append_array(data[Mesh.ARRAY_VERTEX])
		normals.append_array(data[Mesh.ARRAY_NORMAL])
		for j in vertices.size() - offset:
			colors.append(paint.albedo_color)
			response.append(Vector2(light, paint.metallic))
		if data[Mesh.ARRAY_INDEX] == null:
			for j in range(offset, vertices.size()):
				indices.append(j)
		else:
			for index: int in data[Mesh.ARRAY_INDEX]:
				indices.append(offset + index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = response
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.resource_name = source.resource_name
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
