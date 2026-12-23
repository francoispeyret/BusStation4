extends SceneTree
## Convertit les cinq racines Blender, sans embarquer les positions de présentation.
## Godot --headless --script res://tools/jackie_bake/bake.gd

const INPUT := "res://tools/jackie_bake/gang.glb"
const OUTPUT := "res://view/jackie_models.res"
const ROOTS := ["00_Coupe_Rose", "01_Citadine_Turquoise", "02_Coupe_Orange", "03_Break_Violet", "04_Coupe_Citron"]
# Les indices sont lus par jackie_paint.gdshader.
const LENSES := {"Phares_et_calandre": 1, "Feux_AR": 2, "Neons": 3, "Egaliseur": 4, "Boule_Disco": 5}

var _state := GLTFState.new()


func _initialize() -> void:
	var result := GLTFDocument.new().append_from_file(INPUT, _state)
	if result != OK:
		quit(result)
		return
	var library := MeshLibrary.new()
	for root_index in _state.get_root_nodes():
		var label := _state.get_nodes()[root_index].original_name
		var variant := ROOTS.find(label)
		if variant < 0 or variant in library.get_item_list():
			push_error("Racine inattendue ou dupliquée " + label)
			quit(1)
			return
		var body := _car(root_index, variant)
		if not body:
			push_error("Carrosserie ou pivots invalides pour " + label)
			quit(1)
			return
		library.create_item(variant)
		library.set_item_name(variant, label)
		library.set_item_mesh(variant, body)
	if library.get_item_list().size() != ROOTS.size():
		quit(1)
		return
	quit(ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS))


func _car(root_index: int, variant: int) -> ArrayMesh:
	var prefix := "J%d_" % variant
	var shell := _surface()
	var parts := {}
	var pipes := PackedVector3Array()
	var anchor := Vector3.ZERO
	var headlight := Vector3.ZERO
	var wheels := 0
	var nodes := _state.get_nodes()
	for child: GLTFNode in nodes:
		var parent := child.parent
		var pose := child.xform
		while parent >= 0 and parent != root_index:
			pose = nodes[parent].xform * pose
			parent = nodes[parent].parent
		if parent != root_index:
			continue
		var key := child.original_name.trim_prefix(prefix)
		if key.begins_with("Fumee_"):
			pipes.append(pose.origin)
		elif key == "Lien":
			anchor = pose.origin
		if child.mesh < 0:
			continue
		var source: ImporterMesh = _state.get_meshes()[child.mesh].mesh
		var wheel := key.begins_with("Roue_")
		var mobile := wheel or key in ["Boule_Disco", "Aileron"]
		var builder := _surface() if mobile else shell
		var offset := pose.origin if mobile else Vector3.ZERO
		if wheel:
			wheels += 1
		for i in source.get_surface_count():
			var material := source.get_surface_material(i) as StandardMaterial3D
			var arrays := source.get_surface_arrays(i)
			if not material or arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_INDEX] == null:
				return null
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var energy := material.emission_energy_multiplier if material.emission_enabled else 0.0
			# Les teintes sombres du verre et du socle des feux ont une émission faible.
			if energy > 0.0:
				energy *= material.emission.srgb_to_linear().v / maxf(0.001, material.albedo_color.srgb_to_linear().v)
			var lens: int = LENSES.get(key, 0) if energy > 0.5 or key == "Boule_Disco" else 0
			builder.set_color(material.albedo_color)
			builder.set_uv(Vector2(lens, energy))
			builder.set_uv2(Vector2(material.metallic, material.roughness))
			for j: int in arrays[Mesh.ARRAY_INDEX]:
				var vertex := pose * points[j]
				if lens == 1 and vertex.z < headlight.z:
					headlight = Vector3(0, vertex.y, vertex.z)
				builder.set_normal(pose.basis * normals[j])
				builder.add_vertex(vertex - offset)
		if mobile:
			builder.index()
			parts[key] = {"mesh": builder.commit(), "pivot": offset}
	if wheels != 4 or pipes.size() != (1 if variant in [1, 3] else 2) or headlight.z >= 0.0 or anchor.z <= 0.0 \
			or not parts.has("Aileron") or parts.has("Boule_Disco") != (variant == 2):
		return null
	shell.index()
	var body := shell.commit()
	body.set_meta("parts", parts)
	body.set_meta("outlets", pipes)
	body.set_meta("anchor", anchor)
	body.set_meta("beam", headlight + Vector3.FORWARD * 0.10)
	print(ROOTS[variant], "  ", body.get_aabb().size, "  ", parts.keys())
	return body


func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface
