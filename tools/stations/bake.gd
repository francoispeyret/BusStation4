extends SceneTree
## Regroupe les surfaces de chaque abri Blender par usage pour la bibliothèque du jeu.
const Rules := preload("res://arcade/run/rules.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const OUTPUT := "res://view/stations.res"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Préciser le dossier des GLB après --")
		quit(1)
		return
	var library := MeshLibrary.new()
	for name: String in Rules.BIOMES + ["sign"]:
		var model := _load_glb(args[0].path_join(name + ".glb"), name)
		if model == null:
			printerr("Station incorrecte : ", name)
			quit(1)
			return
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id, name)
		library.set_item_mesh(id, model)
	var error := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error:
		printerr(error_string(error))
	quit(error)


func _load_glb(path: String, name: String) -> ArrayMesh:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(path, state) != OK:
		return null
	var surfaces := {}
	var groups := {}
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0 or node.parent >= 0 or not node.xform.is_equal_approx(Transform3D.IDENTITY):
			return null
		groups[node.original_name.get_slice(" • ", 0)] = true
		var source: ImporterMesh = state.get_meshes()[node.mesh].mesh
		for i in source.get_surface_count():
			var paint := source.get_surface_material(i)
			if paint == null:
				printerr("Matériau absent sur ", node.original_name)
				return null
			var kind := paint.resource_name.get_slice("_", 0)
			var hex := paint.resource_name.get_slice("_", 1)
			if not kind in ["Paint", "Glass", "Light"] or not hex.is_valid_html_color():
				printerr("Pigment inconnu : ", paint.resource_name)
				return null
			if not surfaces.has(kind):
				var builder := SurfaceTool.new()
				builder.begin(Mesh.PRIMITIVE_TRIANGLES)
				surfaces[kind] = builder
			var surface: SurfaceTool = surfaces[kind]
			var arrays := source.get_surface_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var ink := Color(hex)
			for index in indices:
				surface.set_normal(normals[index])
				surface.set_color(ink)
				surface.add_vertex(points[index])
	if not surfaces.has("Paint"):
		return null
	if name != "sign" and not (groups.has("Charpente") and groups.has("Banc")
			and groups.has("Horaires") and surfaces.has("Light")):
		printerr("Mobilier manquant : ", groups)
		return null
	var base: ArrayMesh = PaintedMesh.course(surfaces.Paint.commit(), true)
	base.resource_name = name
	for kind in ["Light", "Glass"]:
		if surfaces.has(kind):
			var surface: SurfaceTool = surfaces[kind]
			surface.index()
			base.set_meta(kind, surface.commit())
	print(name, " · ", base.get_aabb(), " · ", base.surface_get_array_len(0) / 3, " triangles peints")
	return base
