extends RefCounted
## Convertit les pièces Blender dans le repère et la palette de bake.gd, hors du jeu.

const TAGS := {"Émail": 8, "Roues": 0, "Phares": 1, "Feux arrière": 2, "Vitrages": 5}


static func read_parts(models: Dictionary, model: Dictionary) -> Error:
	var state := GLTFState.new()
	var error := GLTFDocument.new().append_from_file("res://tools/mesh_bake/alpin.glb", state)
	if error != OK:
		return error
	var pivots := {model.id: Vector3.ZERO}
	for axle: Dictionary in model.wheels:
		pivots[axle.key] = Vector3(axle.x, axle.y, -axle.z)

	var nodes := state.get_nodes()
	for key: String in pivots:
		var name: String = models[key]
		var part := nodes.find_custom(func(node: GLTFNode) -> bool: return node.original_name == name)
		if part < 0 or nodes[part].mesh < 0:
			printerr("Pièce absente de L’Alpin — ", name)
			return ERR_INVALID_DATA
		# Steer_FL et Steer_FR portent le pivot des roues avant dans le GLB.
		var pose := Transform3D.IDENTITY
		var index := part
		while index >= 0:
			pose = nodes[index].xform * pose
			index = nodes[index].parent
		if not pose.is_equal_approx(Transform3D(Basis.IDENTITY, pivots[key])):
			printerr("Pivot incompatible avec la flotte — ", name)
			return ERR_INVALID_DATA
		# Lire avant compression pour garder les deux bords du pneu au rayon exact.
		var mesh: ImporterMesh = state.get_meshes()[nodes[part].mesh].mesh
		var data := []
		for i in mesh.get_surface_count():
			var material := mesh.get_surface_material(i).resource_name
			if not TAGS.has(material):
				printerr("Matériau inconnu sur L’Alpin — ", material)
				return ERR_INVALID_DATA
			var arrays := mesh.get_surface_arrays(i)
			if mesh.get_surface_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES \
					or arrays[Mesh.ARRAY_COLOR] == null or arrays[Mesh.ARRAY_INDEX] == null:
				printerr("Triangles indexés et couleurs de sommets attendus sur ", name)
				return ERR_INVALID_DATA
			_append_surface(data, arrays, TAGS[material])
		models[key] = data
	return OK


static func _append_surface(data: Array, arrays: Array, tag: int) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for start in range(0, indices.size(), 3):
		var layer := tag
		if tag == 5:
			# Les trois bleus du vitrage partagent un matériau dans Blender.
			# Le jeu éclaire séparément le verre, le reflet du ciel et l’éclat.
			var green := (colors[indices[start]].g + colors[indices[start + 1]].g + colors[indices[start + 2]].g) / 3.0
			layer = 5 if green < 0.38 else (6 if green < 0.58 else 7)
		for j in range(start, start + 3):
			var p := vertices[indices[j]]
			var color := colors[indices[j]].linear_to_srgb()
			data.append_array([p.x, p.y, -p.z, color.r + 2 * layer, color.g, color.b])
