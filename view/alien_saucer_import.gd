@tool
extends EditorScenePostImport
## Rassemble les panneaux du GLB une seule fois à l’import. Les six pivots restent indépendants.

const Oil := preload("res://view/biomes/oil_pigment.gd")


func _post_import(scene: Node) -> Object:
	var hull := scene.get_node("Soucoupe_Mesa") as Node3D
	for branch: Node3D in hull.get_children():
		if not branch is MeshInstance3D:
			_merge(branch, scene)
	_merge(hull, scene)
	return scene


func _merge(parent: Node3D, scene: Node) -> void:
	var groups := {}
	for part in parent.get_children():
		if not part is MeshInstance3D:
			continue
		var mesh: Mesh = part.mesh
		if part.name.begins_with("Bulle"):
			part.name = "Canopy"
			continue
		if part.name.begins_with("Éclats"):
			part.name = "Glints"
			continue
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as StandardMaterial3D
			var label := "PilotSeat" if part.name.begins_with("Banquette") else "Body"
			if material.emission_enabled:
				label = "Controls" if part.name.begins_with("Baignoire") else "Lights"
			if not groups.has(label):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[label] = surface
			_append(groups[label], mesh.surface_get_arrays(i), part.transform, material)
		part.free()

	for label: String in groups:
		var surface: SurfaceTool = groups[label]
		surface.index()
		var result := MeshInstance3D.new()
		result.name = label
		result.mesh = surface.commit()
		parent.add_child(result)
		result.owner = scene


func _append(surface: SurfaceTool, arrays: Array, pose: Transform3D, material: StandardMaterial3D) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if material.emission_enabled:
		# Les diffuseurs et leurs cœurs gardent leurs couleurs sur une seule surface lumineuse.
		surface.set_color(material.albedo_color)
		for index in indices:
			surface.add_vertex(pose * vertices[index])
		return
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# Même palette sRGB que la flotte. Les UV libres conservent le fini de chaque pièce.
	surface.set_uv(Vector2(material.roughness, material.metallic))
	for start in range(0, indices.size(), 3):
		var a := indices[start]
		var b := indices[start + 1]
		var c := indices[start + 2]
		var base := colors[a].linear_to_srgb()
		var ink := Oil.face_colors(vertices[a], vertices[b], vertices[c], base, 0.7)
		for j in 3:
			var index := indices[start + j]
			surface.set_normal(pose.basis * normals[index])
			surface.set_color(colors[index].linear_to_srgb().lerp(ink[j], 0.26))
			surface.add_vertex(pose * vertices[index])
