extends SceneTree
## Convertit les GLB du trafic en maillages natifs partagés, sans dépendance au garage.

const Car := preload("res://view/traffic_car.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const FOLDER := "res://tools/traffic_bake/"
const OUTPUT := "res://view/traffic_models.res"
const MODELS := ["citadine", "break", "coupe", "sportive", "chopper", "cabriolet",
	"tractor", "livraison", "chantier", "benne"]
const DISTANT := ["break", "sportive", "chopper", "cabriolet"]
const GLASS := 6

var _materials := {}


func _initialize() -> void:
	var library := MeshLibrary.new()
	for file: String in MODELS:
		var body := _load_vehicle(file)
		if not body or library.find_item_by_name(body.resource_name) >= 0:
			printerr("Modèle de trafic invalide : ", file)
			quit(1)
			return
		if file in DISTANT:
			var distant := _load_vehicle(file + "-lod1")
			if not distant or not _compatible(body, distant):
				printerr("Version lointaine incompatible : ", file)
				quit(1)
				return
			body.set_meta("lod1", distant)
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_name(id, body.resource_name)
		library.set_item_mesh(id, body)
	var error := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		printerr(error_string(error))
	quit(error)


func _compatible(body: Mesh, distant: Mesh) -> bool:
	var wheels: Array = body.get_meta("wheels")
	var other: Array = distant.get_meta("wheels")
	if body.resource_name != distant.resource_name or wheels.size() != other.size():
		return false
	if body.get_surface_count() != distant.get_surface_count():
		return false
	for i in wheels.size():
		if not wheels[i].position.is_equal_approx(other[i].position):
			return false
	return true


func _load_vehicle(file: String) -> ArrayMesh:
	var state := GLTFState.new()
	if GLTFDocument.new().append_from_file(FOLDER + file + ".glb", state) != OK:
		return null
	var wheels := []
	var hubs := {}
	var body: GLTFNode
	var bounds := AABB()
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0 or node.parent >= 0 or not node.xform.basis.is_equal_approx(Basis.IDENTITY):
			return null
		if "-wheel-" not in node.original_name:
			if body or not node.xform.origin.is_zero_approx():
				return null
			body = node
			continue
		if not hubs.has(node.mesh):
			hubs[node.mesh] = _mesh(state.get_meshes()[node.mesh].mesh, "wheel")
		var wheel: ArrayMesh = hubs[node.mesh]
		if not wheel or node.xform.origin.y <= 0.0:
			return null
		wheels.append({"position": node.xform.origin, "mesh": wheel})
		bounds = bounds.merge(node.xform * wheel.get_aabb())
	if not body or wheels.is_empty():
		return null

	var info: Dictionary = body.get_meta("extras", {})
	if not info.has("kind"):
		return null
	var kind: String = info.kind
	if kind == "car" and (not info.has("variant") or not info.has("breakdown_smoke")):
		return null
	var source: ImporterMesh = state.get_meshes()[body.mesh].mesh
	for i in source.get_surface_count():
		var vertices: PackedVector3Array = source.get_surface_arrays(i)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			bounds = bounds.expand(vertex)
	# Le chopper a une fourche déportée. Recentrer la caisse, les optiques et les
	# essieux ensemble, au sol, sans étirer le modèle pour atteindre sa collision.
	var offset := -bounds.get_center()
	offset.y = -bounds.position.y
	for axle: Dictionary in wheels:
		axle.position += offset
	var mesh := _mesh(source, kind, offset)
	if not mesh:
		return null
	mesh.resource_name = "car%d" % int(info.variant) if kind == "car" else kind
	mesh.set_meta("wheels", wheels)
	# Les livraisons n'emploient pas toutes le même nom pour le départ du faisceau.
	# Sans repère explicite, conserver le point calculé sur les optiques avant.
	for key in ["beam", "headlight_godot", "headlight"]:
		if info.has(key):
			var beam: Array = info[key]
			mesh.set_meta("beam", Vector3(beam[0], beam[1], beam[2]) + offset)
			break
	if kind == "car":
		var smoke: Array = info.breakdown_smoke
		mesh.set_meta("smoke", Vector3(smoke[0], smoke[1], smoke[2]) + offset)
	print(file, " : ", wheels.size(), " roues, ", bounds.size)
	return mesh


# Les deux motos peignent la tenue et le réservoir sur la même surface. Seules
# ces nuances de carrosserie changent avec la palette de circulation.
func _bike_paint(kind: String, c: Color) -> bool:
	if kind == "chopper":
		return c.s > 0.65 and (c.h > 0.95 or c.h < 0.03)
	return c.h > 0.51 and c.h < 0.62 and ((c.s > 0.61 and c.v > 0.7) or (c.s > 0.85 and c.v > 0.48))


func _slot(kind: String, surface: int, point: Vector3, color: Color) -> int:
	if kind == "wheel":
		return Car.TRIM
	if kind == "car" or kind == "convertible":
		return GLASS if kind == "convertible" and surface == 4 else surface
	if surface == 0:
		if kind in ["chopper", "motorcycle"] and _bike_paint(kind, color):
			return Car.BODY
		return Car.TRIM
	# Le fourgon de livraison et la sportive réunissent les deux optiques.
	return Car.HEADLIGHTS if point.z < 0.0 else Car.TAILLIGHTS


func _material(slot: int) -> StandardMaterial3D:
	if _materials.has(slot):
		return _materials[slot]
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.72
	if slot == Car.BODY:
		paint.set_meta("enamel", true)
	elif slot == GLASS:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color.a = 0.36
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif slot in [Car.HEADLIGHTS, Car.TAILLIGHTS]:
		paint.set_meta("lens", 1 if slot == Car.HEADLIGHTS else 2)
	_materials[slot] = paint
	return paint


func _mesh(source: ImporterMesh, kind: String, offset := Vector3.ZERO) -> ArrayMesh:
	var surfaces := {}
	var lamps := AABB()
	for i in source.get_surface_count():
		var arrays := source.get_surface_arrays(i)
		if source.get_surface_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or arrays[Mesh.ARRAY_COLOR] == null \
				or arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_NORMAL] == null:
			return null
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for start in range(0, indices.size(), 3):
			var first := indices[start]
			var slot := _slot(kind, i, vertices[first], colors[first].linear_to_srgb())
			if not surfaces.has(slot):
				var builder := SurfaceTool.new()
				builder.begin(Mesh.PRIMITIVE_TRIANGLES)
				builder.set_material(_material(slot))
				surfaces[slot] = builder
				if slot == Car.HEADLIGHTS:
					lamps = AABB(vertices[first] + offset, Vector3.ZERO)
			var surface: SurfaceTool = surfaces[slot]
			for j in range(start, start + 3):
				var k := indices[j]
				var ink := colors[k].linear_to_srgb()
				if slot == Car.BODY and kind != "car":
					# Ces GLB ont déjà la peinture dans les sommets, contrairement aux voitures.
					var value := minf(1.0, ink.v / (0.74 if kind == "convertible" else 0.92))
					ink = Color(value, value, value)
				if slot == Car.HEADLIGHTS:
					lamps = lamps.expand(vertices[k] + offset)
				surface.set_color(ink)
				surface.set_normal(normals[k])
				surface.add_vertex(vertices[k] + offset)
	if kind == "car" and (not surfaces.has(Car.LEFT_INDICATOR) or not surfaces.has(Car.RIGHT_INDICATOR)):
		return null
	if kind == "convertible" and not surfaces.has(GLASS):
		return null
	if kind in ["car", "convertible", "motorcycle", "chopper"] and not surfaces.has(Car.BODY):
		return null
	if not surfaces.has(Car.TRIM):
		return null
	var mesh := ArrayMesh.new()
	for slot in range(GLASS + 1):
		if surfaces.has(slot):
			surfaces[slot].index()
			surfaces[slot].commit(mesh)
	if kind == "wheel":
		return mesh
	if not surfaces.has(Car.HEADLIGHTS) or not surfaces.has(Car.TAILLIGHTS):
		return null
	mesh = PaintedMesh.standard(mesh)
	mesh.set_meta("beam", Vector3(0, lamps.get_center().y, lamps.position.z - 0.08))
	return mesh
