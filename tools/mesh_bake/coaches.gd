extends RefCounted
## Assemble les GLB au moment de la conversion. Le jeu ne lit que la bibliothèque native.
const MAX_BYTES := 800_000
const FOLDER := "res://tools/mesh_bake/flotte/"
# Les pièces fixes sont regroupées par matériau. Seules les pièces animées ont un pivot.
const JOINTS := {
	"ecolier-panneau-G": "sign_left", "ecolier-panneau-D": "sign_right",
	"nocturne-wiper-L": "wiper_left", "nocturne-wiper-R": "wiper_right",
	"Door_Aft": "door_back", "Door_Front": "door_front",
	"Wiper_L": "wiper_left", "Wiper_R": "wiper_right",
	"lilas-bell": "bell", "bloc-porte-arriere": "door_back", "bloc-porte-avant": "door_front",
	"dragon-leftWing": "leftWing", "dragon-rightWing": "rightWing",
	"dragon-head": "head", "dragon-tail": "tail",
	"licorne-mane": "mane", "licorne-tail": "tail", "neon-disco-ball": "disco",
}
# Quelques GLB réunissent les trois tons des vitres sur une même surface.
# Seuils du vert linéaire entre verre, reflet et éclat des palettes correspondantes.
const GLASS := {
	"alpin": Vector2(0.38, 0.58), "ecolier": Vector2(0.48, 0.82),
	"belvedere": Vector2(0.37, 0.63), "lilas": Vector2(0.30, 0.61),
	"bloc": Vector2(0.27, 0.64),
}


static func read_parts(parts: Dictionary, model: Dictionary) -> Error:
	var path: String = FOLDER + model.id + ".glb"
	var source := FileAccess.open(path, FileAccess.READ)
	if not source or source.get_length() > MAX_BYTES:
		printerr("GLB absent ou supérieur à 800 ko — ", path)
		return ERR_INVALID_DATA
	var state := GLTFState.new()
	var error := GLTFDocument.new().append_from_file(path, state)
	if error != OK:
		return error
	var nodes := state.get_nodes()
	var pending: Array = model.wheels.duplicate()
	var wheel_meshes := {}
	var painted := state.get_materials().any(func(m: Material) -> bool:
		return m.get_meta("extras", {}).get("enamel", false))
	var layers := {}
	for node: GLTFNode in nodes:
		if node.mesh < 0:
			continue
		var pose := node.xform
		var parent := node.parent
		while parent >= 0:
			pose = nodes[parent].xform * pose
			parent = nodes[parent].parent
		var label := node.original_name
		var key: String = model.id
		var wheel := label.to_lower().contains("wheel")
		if wheel:
			# Les noms des roues varient selon le GLB. Les pivots, eux, sont contractuels.
			var slot := pending.find_custom(func(axle: Dictionary) -> bool:
				return pose.origin.distance_to(Vector3(axle.x, axle.y, -axle.z)) < 0.0001)
			if slot == -1:
				printerr("Pivot de roue inattendu — ", model.id, " ", label, " ", pose.origin)
				return ERR_INVALID_DATA
			key = pending.pop_at(slot).key
			pose.origin = Vector3.ZERO
			if wheel_meshes.has(key):
				if wheel_meshes[key] != node.mesh:
					return ERR_INVALID_DATA
				continue
			wheel_meshes[key] = node.mesh
		elif JOINTS.has(label):
			# Stage rétablit le pivot. Le trafic et les miniatures lisent la pose assemblée.
			var joint: String = JOINTS[label]
			key += "-" + joint
			var pivot := pose.origin
			if not model.has("joints"):
				model.joints = {}
			model.joints[joint] = {"key": key, "pivot": [pivot.x, pivot.y, -pivot.z]}
		elif label in ["mue-trailer", "mue-bellows-rear"]:
			key = model.trailer
		var mesh: ImporterMesh = state.get_meshes()[node.mesh].mesh
		if not parts.has(key):
			parts[key] = {}
		for i in mesh.get_surface_count():
			var material := mesh.get_surface_material(i)
			var tag := _tag(model.id, material, wheel, painted)
			var arrays := mesh.get_surface_arrays(i)
			if tag < 0 or mesh.get_surface_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES \
					or arrays[Mesh.ARRAY_COLOR] == null or arrays[Mesh.ARRAY_INDEX] == null:
				printerr("Surface inattendue — ", model.id, " ", label, " ", material.resource_name)
				return ERR_INVALID_DATA
			var split: Vector2 = GLASS.get(model.id, Vector2.ZERO) if tag == 5 else Vector2.ZERO
			if material.resource_name == "pompier-reflets":
				split = Vector2(0.0, 0.74)
			# Les 26 barrettes utilisent le même dessin que les autres néons.
			var eq := Vector2.ZERO
			if label.begins_with("neon-eq-"):
				eq = Vector2(pose.origin.y, float(label.right(2)))
			_append(parts[key], arrays, pose, tag, split, eq, layers)
	if not pending.is_empty() or not parts.has(model.id) or (model.has("trailer") and not parts.has(model.trailer)):
		printerr("Pièces manquantes — ", model.id)
		return ERR_INVALID_DATA
	for tag in [1, 2, 5, 6, 7, 8]:
		if not layers.has(tag):
			printerr("Couche manquante — ", model.id, " ", tag)
			return ERR_INVALID_DATA
	return OK


static func _tag(id: String, mat: Material, wheel: bool, painted: bool) -> int:
	var meta: Dictionary = mat.get_meta("extras", {})
	var name := mat.resource_name
	if wheel and id in ["bloc", "mue"]:
		return 3
	if meta.get("lens", 0) > 0:
		return int(meta.lens)
	if meta.has("glass_layer"):
		return 5 + int(meta.glass_layer)
	if meta.get("decorative_light", false):
		return 4
	if meta.get("enamel", false):
		return 8
	match name:
		"Phares", "headlamp": return 1
		"Feux arrière", "taillamp": return 2
		"Acier", "Mistral - chrome", "Lilas_Brass", "neon-alloy", "neon-mirror", "pompier-chrome": return 3
		"Signalisation scolaire": return 4
		"Vitrages": return 5
		"Roues", "Wheels", "crs-wheel", "neon-rubber": return 0
		"Carrosserie", "Émail", "Email", "Enamel", "Lilas_Paint", "Mistral - laque satinée", \
				"pompier-peinture", "crs-paint", "neon-paint", "solaire-paint", "imperiale-paint":
			return 0 if wheel or painted else 8
	return -1


static func _append(surfaces: Dictionary, arrays: Array, pose: Transform3D, tag: int,
		split: Vector2, eq: Vector2, layers: Dictionary) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for start in range(0, indices.size(), 3):
		var layer := tag
		if split != Vector2.ZERO:
			var green := (colors[indices[start]].g + colors[indices[start + 1]].g + colors[indices[start + 2]].g) / 3.0
			layer = 5 if green < split.x else (6 if green < split.y else 7)
		if not surfaces.has(layer):
			var builder := SurfaceTool.new()
			builder.begin(Mesh.PRIMITIVE_TRIANGLES)
			builder.set_smooth_group(-1)
			surfaces[layer] = builder
			layers[layer] = true
		var surface: SurfaceTool = surfaces[layer]
		for j in range(start, start + 3):
			var k := indices[j]
			if layer == 4:
				surface.set_uv(eq)
			surface.set_color(colors[k].linear_to_srgb())
			surface.add_vertex(pose * vertices[k])
