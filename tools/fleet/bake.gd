extends SceneTree
## Convertit les modèles Blender et sépare la peinture des garnitures d’origine.
const FLEET := preload("res://view/arcade_meshes.res")
const Body := preload("res://tools/fleet/coachwork.gd")
const OUTPUT := "res://view/styles/"
var _parts: MeshLibrary
var _enamel: StandardMaterial3D
var _tire: StandardMaterial3D


func _initialize() -> void:
	var rims := _read("wheels")
	var decals := _read("stickers")
	if rims.size() != 162 or decals.size() != 162:
		printerr("Les exports doivent contenir chacun 162 pièces.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	_enamel = _source("alpin").surface_get_material(0)
	_tire = _source("alpin-wheel-0").surface_get_material(0)
	for spec: Dictionary in FLEET.get_meta("fleet"):
		var id: String = spec.id
		if id == "alpin":
			continue
		_parts = MeshLibrary.new()
		_coachwork(id, id)
		if spec.has("trailer"):
			_coachwork(id, spec.trailer)
		for joint: Dictionary in spec.get("joints", {}).values():
			_coachwork(id, joint.key)
		var wheels := {}
		for axle: Dictionary in spec.wheels:
			var side := -1 if axle.x < 0 else 1
			var key := "Wheel%d%s" % [roundi(axle.radius * 100), "L" if side < 0 else "R"]
			if not wheels.values().has(key):
				for i in range(1, 10):
					_wheel(key + str(i), rims[id + "_w" + str(i)], side, axle.radius)
			wheels[axle.key] = key
		_parts.set_meta("wheels", wheels)
		var flanks: String = spec.get("trailer", id)
		for i in range(1, 10):
			_decal(flanks, i, decals[id + "_s" + str(i)])
		print(spec.name, " — ", _parts.get_item_list().size(), " maillages")
		var error := ResourceSaver.save(_parts, OUTPUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			quit(error)
			return
	quit()


func _source(key: String) -> Mesh:
	return FLEET.get_item_mesh(FLEET.find_item_by_name(key))


func _read(label: String) -> Dictionary:
	var state := GLTFState.new()
	var path := "res://build/fleet/" + label + ".glb"
	if GLTFDocument.new().append_from_file(path, state) != OK:
		printerr("Export Blender absent ou invalide — ", path)
		return {}
	var meshes := {}
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0:
			continue
		var mesh: ImporterMesh = state.get_meshes()[node.mesh].mesh
		assert(mesh.get_surface_count() == 1 and node.xform.is_equal_approx(Transform3D.IDENTITY))
		meshes[node.original_name] = mesh.get_surface_arrays(0)
	return meshes


func _surface(paint: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	return surface


func _save(key: String, surfaces: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	mesh.resource_name = key
	for surface: SurfaceTool in surfaces.values():
		surface.index()
		surface.commit(mesh)
	var id := _parts.get_last_unused_item_id()
	_parts.create_item(id)
	_parts.set_item_name(id, key)
	_parts.set_item_mesh(id, mesh)


func _wheel(key: String, data: Array, side: int, radius: float) -> void:
	var surface := _surface(_tire)
	var factor := radius / .46
	# Le Dragster a un pneu avant étroit et un pneu arrière de grand diamètre.
	var size := Vector3(clampf(factor, .89, 1.25), factor, factor)
	_append(surface, data, side, size, Vector3.ZERO)
	_save(key, {_tire: surface})


func _decal(key: String, index: int, data: Array) -> void:
	var surface := _surface(_enamel)
	var panels: Array = Body.PANELS[key]
	for side: int in [-1, 1]:
		var panel: Vector4 = panels.back() if side > 0 else panels.front()
		var center := Vector3(panel.x * side, panel.y, -panel.z)
		# La bande de tôle continue de la remorque est plus basse que les autres flancs.
		var height := .463 if key == "mue-trailer" else panel.w
		_append(surface, data, side, Vector3(1., height, panel.w), center)
	_save(key + "/Vinyl" + str(index), {_enamel: surface})


func _append(surface: SurfaceTool, data: Array, side: int, size: Vector3, origin: Vector3) -> void:
	# Rotation de 180° à gauche pour garder l’orientation des triangles et des textes.
	var axis := Vector3(side, 1, side)
	for k: int in data[Mesh.ARRAY_INDEX]:
		var color: Color = data[Mesh.ARRAY_COLOR][k]
		var normal: Vector3 = data[Mesh.ARRAY_NORMAL][k]
		surface.set_color(color.linear_to_srgb())
		surface.set_normal((normal * axis / size).normalized())
		surface.add_vertex(origin + data[Mesh.ARRAY_VERTEX][k] * axis * size)


func _coachwork(id: String, key: String) -> void:
	var mesh := _source(key)
	var layers := {}
	for i in mesh.get_surface_count():
		var mat := mesh.surface_get_material(i) as StandardMaterial3D
		if mat.has_meta("glass_layer") or mat.get_meta("lens", 0) > 0:
			continue
		var data := mesh.surface_get_arrays(i)
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for start in range(0, indices.size(), 3):
			var k := indices[start]
			var center := (vertices[k] + vertices[indices[start + 1]] + vertices[indices[start + 2]]) / 3.
			var ink := colors[k]
			var value := Body.shade(id, ink, mat.has_meta("enamel"))
			var code := ink.to_html(false)
			# Les montagnes du Bivouac sont taillées dans la tôle elle-même. Fermer
			# la caisse derrière le dessin d’origine pour que son retrait ne la perce pas.
			if key == "bivouac" and is_equal_approx(absf(center.x), 1.18) and center.y < 1.48 \
					and code in ["83cb91", "ffedc4"]:
				_face(layers, "Vinyl0", mat, data, start)
				_face(layers, "Stock", mat, data, start, Color("076a45"), -.003)
				_face(layers, "Base", _enamel, data, start, Color(.91, .91, .91), -.003)
			elif Body.graphic(key, center, code, mat.has_meta("decorative_light")):
				_face(layers, "Vinyl0", mat, data, start)
			elif value > 0.:
				_face(layers, "Stock", mat, data, start)
				_face(layers, "Base", _enamel, data, start, Color(value, value, value))
			else:
				_face(layers, "Trim", mat, data, start)
	if not layers.has("Base") and not layers.has("Vinyl0"):
		return
	for name: String in layers:
		_save(key + "/" + name, layers[name])


func _face(layers: Dictionary, name: String, mat: Material, data: Array, start: int,
		tint := Color.TRANSPARENT, inset := 0.) -> void:
	if not layers.has(name):
		layers[name] = {}
	if not layers[name].has(mat):
		layers[name][mat] = _surface(mat)
	var surface: SurfaceTool = layers[name][mat]
	for j in 3:
		var k: int = data[Mesh.ARRAY_INDEX][start + j]
		surface.set_color(data[Mesh.ARRAY_COLOR][k] if tint.a == 0. else tint)
		if data[Mesh.ARRAY_TEX_UV] != null:
			surface.set_uv(data[Mesh.ARRAY_TEX_UV][k])
		surface.set_normal(data[Mesh.ARRAY_NORMAL][k])
		var point: Vector3 = data[Mesh.ARRAY_VERTEX][k]
		point.x += signf(point.x) * inset
		surface.add_vertex(point)
