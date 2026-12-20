extends SceneTree
## Remplace la caisse et les quatre roues de L’Alpin dans la bibliothèque native.
## Peut aussi se lancer seul après une retouche du GLB, sans les sources de BS3.

const LIBRARY := "res://view/arcade_meshes.res"
const GLASS := ["Verre", "Reflet", "Eclat"]
const LENSES := {"Phares": 1, "Stop": 2}

func _initialize() -> void:
	var library := load(LIBRARY) as MeshLibrary
	var error := install(library)
	if error == OK:
		error = ResourceSaver.save(library, LIBRARY, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		printerr(error_string(error))
	quit(error)


static func install(library: MeshLibrary) -> Error:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var error := doc.append_from_file("res://tools/mesh_bake/alpin.glb", state)
	if error != OK:
		return error
	var scene := doc.generate_scene(state)
	var model: Dictionary = library.get_meta("fleet")[0]
	assert(model.id == "alpin")
	var body := scene.find_child("Body", true, false) as MeshInstance3D
	_replace(library, model.id, body.mesh)
	for axle: Dictionary in model.wheels:
		var corner := ("F" if axle.front else "R") + ("L" if axle.x < 0 else "R")
		var wheel := scene.find_child("Wheel_" + corner, true, false) as MeshInstance3D
		# La scène du jeu pose et braque elle-même les roues au centre des moyeux.
		var hub := wheel.position
		var parent := wheel.get_parent_node_3d()
		while parent != null and parent != scene:
			hub = parent.transform * hub
			parent = parent.get_parent_node_3d()
		assert(hub.is_equal_approx(Vector3(axle.x, axle.y, -axle.z)))
		_replace(library, axle.key, wheel.mesh, axle.radius)
	model.headlamp = [0.767, 1.10, 2.663]
	model.taillamp = [0.793, 1.18, -2.713]
	scene.free()
	return OK


static func _replace(library: MeshLibrary, key: String, source: Mesh, radius := 0.0) -> void:
	var mesh := ArrayMesh.new()
	mesh.resource_name = key
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var paint := source.surface_get_material(i) as StandardMaterial3D
		var name := paint.resource_name
		paint.set_meta("lens", LENSES.get(name, 0))
		if name == "Carrosserie":
			paint.set_meta("enamel", true)
		if name in GLASS:
			paint.set_meta("glass_layer", GLASS.find(name))
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			paint.albedo_texture = preload("res://assets/alpin.png")
		if arrays[Mesh.ARRAY_COLOR] != null:
			# Les pigments de la flotte sont en sRGB, les couleurs glTF en linéaire.
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for j in colors.size():
				colors[j] = colors[j].linear_to_srgb()
			arrays[Mesh.ARRAY_COLOR] = colors
			paint.vertex_color_is_srgb = true
		if radius > 0.0:
			# Rétablir le rayon exact après quantification pour CoachStage._tread_points.
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for j in points.size():
				var r := Vector2(points[j].y, points[j].z).length()
				if absf(r - radius) < 0.001:
					points[j].y *= radius / r
					points[j].z *= radius / r
			arrays[Mesh.ARRAY_VERTEX] = points
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(i, paint)
	library.set_item_mesh(library.find_item_by_name(key), mesh)
