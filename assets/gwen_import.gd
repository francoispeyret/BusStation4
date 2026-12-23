@tool
extends EditorScenePostImport
## Dans le GLB, chaque aplat est une surface. Conserver les couleurs aux sommets
## et les optiques émissives à part, sans refaire ce traitement à chaque rencontre.

func _post_import(scene: Node) -> Object:
	var meshes: Dictionary[Mesh, ArrayMesh] = {}
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/gwen_paint.gdshader")
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not meshes.has(part.mesh):
			meshes[part.mesh] = _combine(part.mesh, paint)
		part.mesh = meshes[part.mesh]
	return scene


func _combine(mesh: Mesh, paint: Material) -> ArrayMesh:
	var solid := SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	solid.set_material(paint)
	var lamps: Array[int] = []
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if mat.emission_enabled:
			lamps.append(i)
			continue
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		solid.set_color(mat.albedo_color)
		for j in indices:
			solid.set_normal(normals[j])
			solid.add_vertex(points[j])
	solid.index()
	var result := solid.commit()
	for i in lamps:
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		result.surface_set_material(result.get_surface_count() - 1, mesh.surface_get_material(i))
	return result
