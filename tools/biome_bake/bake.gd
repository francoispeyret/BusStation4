extends SceneTree

func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var lib := MeshLibrary.new()
	var paint := preload("res://view/biomes/course_paint.tres")
	var glowing := paint.duplicate() as ShaderMaterial
	glowing.set_shader_parameter("luminous", true)
	for key: String in data:
		var vertices: Array = data[key]
		var mesh := ArrayMesh.new()
		for lamp in [false, true]:
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			s.set_material(glowing if lamp else paint)
			var count := 0
			for start in range(0, vertices.size(), 18):
				# BS3 marks the red channel of lit windows and lanterns with +6.
				if (vertices[start + 3] > 5.0) != lamp:
					continue
				for j in [0, 6, 12]:
					var i: int = start + j
					var red: float = vertices[i + 3]
					s.set_color(Color(red - 2 * floor((red + 0.1) / 2), vertices[i + 4], vertices[i + 5]))
					s.set_smooth_group(-1)
					s.add_vertex(Vector3(vertices[i], vertices[i + 1], -vertices[i + 2]))
				count += 1
			if count:
				s.generate_normals()
				s.index()
				s.commit(mesh)
		var id := lib.get_last_unused_item_id()
		lib.create_item(id)
		lib.set_item_name(id, key)
		lib.set_item_mesh(id, mesh)
	var err := ResourceSaver.save(lib, "res://view/biomes/models.res", ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		printerr(error_string(err))
	quit(0 if err == OK else 1)
