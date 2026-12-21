extends SceneTree

# Le canal rouge transporte aussi l'indice du matériau.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 3:
		printerr("Géométrie, destination facultative et catalogue facultatif attendus.")
		quit(1)
		return
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var library := MeshLibrary.new()
	var parts := {}
	if args.size() == 3:
		var fleet: Array = JSON.parse_string(FileAccess.get_file_as_string(args[2]))
		for model: Dictionary in fleet:
			var read_error := preload("coaches.gd").read_parts(parts, model)
			if read_error != OK:
				printerr("Erreur de conversion — ", model.id, " ", error_string(read_error))
				quit(read_error)
				return
		library.set_meta("fleet", fleet)
	var materials := {}
	for key: String in models:
		var data: Array = models[key]
		var surfaces := {}
		for start in range(0, data.size(), 18):
			var tag := floori((float(data[start + 3]) + 0.1) / 2.0)
			if not surfaces.has(tag):
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surfaces[tag] = surface
			var surface: SurfaceTool = surfaces[tag]
			for i in range(start, start + 18, 6):
				surface.set_smooth_group(-1)
				surface.set_color(Color(data[i + 3] - 2.0 * tag, data[i + 4], data[i + 5]))
				surface.add_vertex(Vector3(data[i], data[i + 1], -data[i + 2]))
		parts[key] = surfaces
	for key: String in parts:
		var surfaces: Dictionary = parts[key]
		var mesh := ArrayMesh.new()
		for tag: int in surfaces:
			var surface: SurfaceTool = surfaces[tag]
			if not materials.has(tag):
				var paint := StandardMaterial3D.new()
				paint.resource_name = ["Carrosserie", "Phares", "Feux arrière", "Acier", "Éclairage décoratif",
					"Verre", "Reflet du ciel", "Éclat", "Tôle peinte"][tag]
				paint.vertex_color_use_as_albedo = true
				paint.vertex_color_is_srgb = true
				paint.cull_mode = BaseMaterial3D.CULL_DISABLED
				paint.roughness = 0.48 if tag == 3 else 1.0
				paint.metallic = 0.5 if tag == 3 else 0.0
				paint.set_meta("lens", tag if tag == 1 or tag == 2 else 0)
				if tag == 4:
					paint.set_meta("decorative_light", true)
				elif tag >= 5 and tag <= 7:
					paint.set_meta("glass_layer", tag - 5)
				elif tag == 8:
					paint.set_meta("enamel", true)
				materials[tag] = paint
			surface.set_material(materials[tag])
			surface.generate_normals()
			surface.index()
			surface.commit(mesh)
		mesh.resource_name = key
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id, key)
		library.set_item_mesh(id, mesh)
	var destination := args[1] if args.size() >= 2 else "res://view/arcade_meshes.res"
	var error := ResourceSaver.save(library, destination, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		printerr(error_string(error))
	quit(0 if error == OK else 1)
