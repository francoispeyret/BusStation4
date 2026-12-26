extends RefCounted

const Oil := preload("res://view/biomes/oil_pigment.gd")
const ATLAS := preload("res://view/biomes/oil_strokes.png")
const COURSE_PAINT := preload("res://view/biomes/course_paint.tres")
const COURSE_SHADER := preload("res://view/biomes/course_paint.gdshader")
const DEFAULT_VARIANT := "[]"

# Pendant le chargement, seuls les tableaux de sommets privés passent sur
# les autres cœurs. La lecture des maillages et leur envoi au GPU restent
# sur le fil principal, comme pour une peinture demandée directement.
var _jobs: Array[Callable] = []
var _prepared: Dictionary[Mesh, Dictionary] = {}
var _group := -1

func add_standard(source: Mesh) -> void:
	if _prepared.has(source) or source.get_meta(&"oil_standard", {}).has(DEFAULT_VARIANT):
		return
	var surfaces := {}
	for i in _standard_surfaces(source, []):
		var paint := source.surface_get_material(i) as StandardMaterial3D
		var arrays := _deindex(source, i)
		surfaces[i] = arrays
		_jobs.append(_paint_arrays.bind(arrays, true, paint.vertex_color_use_as_albedo, paint.has_meta("enamel")))
	if not surfaces.is_empty():
		_prepared[source] = surfaces

func start() -> void:
	if not _jobs.is_empty():
		_group = WorkerThreadPool.add_group_task(_run, _jobs.size())

func _run(index: int) -> void:
	_jobs[index].call()

func wait() -> void:
	if _group >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_group)
		_group = -1

func finish() -> void:
	wait()
	for source: Mesh in _prepared:
		var surfaces := _prepared[source]
		var indices: Array[int] = []
		indices.assign(surfaces.keys())
		var painted := _painted_copy(source, indices, true, surfaces)
		var variants: Dictionary = source.get_meta(&"oil_standard", {})
		variants[DEFAULT_VARIANT] = painted
		source.set_meta(&"oil_standard", variants)


static func course(source: Mesh, force := false) -> Mesh:
	var key := &"oil_course_forced" if force else &"oil_course"
	if source.has_meta(key):
		return source.get_meta(key)
	var surfaces: Array[int] = []
	for i in source.get_surface_count():
		var material := source.surface_get_material(i) as ShaderMaterial
		var course_surface := material != null and material.shader == COURSE_SHADER
		if course_surface and material.get_shader_parameter("luminous"):
			continue
		if (course_surface or force) and _triangles(source, i):
			surfaces.append(i)
	var mesh := _painted_copy(source, surfaces, false)
	source.set_meta(key, mesh if mesh != source else null)
	return mesh

static func standard(source: Mesh, force_surfaces: Array[int] = []) -> Mesh:
	var variants: Dictionary = source.get_meta(&"oil_standard", {})
	var key := DEFAULT_VARIANT if force_surfaces.is_empty() else str(force_surfaces)
	if variants.has(key):
		return variants[key]
	var mesh := _painted_copy(source, _standard_surfaces(source, force_surfaces), true)
	if mesh != source:
		variants[key] = mesh
		source.set_meta(&"oil_standard", variants)
	return mesh

static func _standard_surfaces(source: Mesh, force_surfaces: Array[int]) -> Array[int]:
	var surfaces: Array[int] = []
	for i in source.get_surface_count():
		if (i in force_surfaces or _flat_material(source.surface_get_material(i))) and _triangles(source, i):
			surfaces.append(i)
	return surfaces

static func fit_to_size(source: Mesh, size: Vector3, orientation := Basis.IDENTITY) -> ArrayMesh:
	var bounds := Transform3D(orientation, Vector3.ZERO) * source.get_aabb()
	var factor := size / bounds.size
	var center := bounds.get_center()
	var origin := -Vector3(center.x, bounds.position.y, center.z) * factor
	var pose := Transform3D(Basis.from_scale(factor) * orientation, origin)
	var fitted := ArrayMesh.new()
	for i in source.get_surface_count():
		var surface := SurfaceTool.new()
		surface.append_from(source, i, pose)
		surface.set_material(source.surface_get_material(i))
		surface.commit(fitted)
	return fitted


## Dessiner une seule instance sans modifier le lot de la course.
static func preview_batch(source: MultiMesh) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = source.use_colors
	batch.use_custom_data = source.use_custom_data
	batch.mesh = source.mesh
	batch.instance_count = 1
	batch.set_instance_transform(0, Transform3D.IDENTITY)
	return batch


static func preview_particle(parent: Node3D, source: MultiMeshInstance3D) -> MultiMesh:
	var batch := preview_batch(source.multimesh)
	var copy := MultiMeshInstance3D.new()
	copy.multimesh = batch
	copy.material_override = source.material_override
	copy.cast_shadow = source.cast_shadow
	parent.add_child(copy)
	return batch


static func preview_transparency(parent: Node3D, paints: Array, solid_mode: BaseMaterial3D.Transparency,
		variants: Array[Material], shadows: bool) -> void:
	var box := BoxMesh.new()
	for source: StandardMaterial3D in paints:
		for mode in [BaseMaterial3D.TRANSPARENCY_ALPHA, solid_mode]:
			var paint := source.duplicate() as StandardMaterial3D
			paint.transparency = mode
			var part := MeshInstance3D.new()
			part.mesh = box
			part.material_override = paint
			if not shadows:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(part)
			variants.append(paint)


static func apply_detail(material: StandardMaterial3D, vertex_ink := true) -> void:
	material.detail_enabled = true
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	material.detail_albedo = ATLAS
	if vertex_ink:
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true

static func _flat_material(material: Material) -> bool:
	var paint := material as StandardMaterial3D
	return paint != null and paint.albedo_texture == null and not paint.detail_enabled \
		and paint.albedo_color.a >= 1.0 and paint.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
		and paint.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not paint.emission_enabled \
		and paint.get_meta("lens", 0) == 0 and not paint.has_meta("decorative_light") and not paint.has_meta("glass_layer")

static func _triangles(source: Mesh, index: int) -> bool:
	return not source is ArrayMesh or source.surface_get_primitive_type(index) == Mesh.PRIMITIVE_TRIANGLES

static func _painted_copy(source: Mesh, surfaces: Array[int], use_standard: bool, prepared := {}) -> Mesh:
	if surfaces.is_empty():
		return source
	var result := ArrayMesh.new()
	result.resource_name = source.resource_name
	if source is ArrayMesh:
		result.custom_aabb = source.custom_aabb
	for i in source.get_surface_count():
		var material := source.surface_get_material(i)
		var arrays: Array
		var primitive: Mesh.PrimitiveType = source.surface_get_primitive_type(i) if source is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
		if i in surfaces:
			var standard_paint := material as StandardMaterial3D
			var vertex_ink := not use_standard or standard_paint == null or standard_paint.vertex_color_use_as_albedo
			if prepared.has(i):
				arrays = prepared[i]
			else:
				arrays = _deindex(source, i)
				_paint_arrays(arrays, use_standard, vertex_ink, use_standard and material != null and material.has_meta("enamel"))
			if use_standard and standard_paint != null:
				standard_paint = standard_paint.duplicate()
				apply_detail(standard_paint)
				material = standard_paint
		else:
			arrays = source.surface_get_arrays(i)
		result.add_surface_from_arrays(primitive, arrays)
		result.surface_set_material(i, material)
		if source is ArrayMesh:
			result.surface_set_name(i, source.surface_get_name(i))
	return result

static func _deindex(source: Mesh, index: int) -> Array:
	# Chaque face reçoit ses propres trois pigments et ses coordonnées de touche.
	var surface := SurfaceTool.new()
	surface.create_from(source, index)
	surface.deindex()
	return surface.commit_to_arrays()

static func _paint_arrays(arrays: Array, use_standard: bool, vertex_ink: bool, enamel: bool) -> void:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var original := PackedColorArray()
	if vertex_ink and arrays[Mesh.ARRAY_COLOR] != null:
		original = arrays[Mesh.ARRAY_COLOR]
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	colors.resize(vertices.size())
	uvs.resize(vertices.size())
	var fallback := Color(0.96, 0.96, 0.96) if use_standard else Color.WHITE
	for i in range(0, vertices.size(), 3):
		var a := vertices[i]
		var b := vertices[i + 1]
		var c := vertices[i + 2]
		var base := original[i] if not original.is_empty() else fallback
		var pigment := Oil.face_colors(a, b, c, base, 0.7)
		var brush_uvs := Oil.face_uvs(a, b, c)
		for j in 3:
			var ink := original[i + j] if not original.is_empty() else fallback
			var color := (pigment[j] + ink - base).clamp()
			if enamel:
				# Un dégradé continu relie les pans sans gommer les normales des facettes.
				var point := vertices[i + j]
				var shade := clampf(0.95 + 0.03 * (point.y - 1.5) - 0.01 * point.x, 0.89, 1.0)
				color = (ink * shade).lerp(color, 0.24)
			color.a = ink.a if use_standard else Oil.SURFACE
			colors[i + j] = color
			uvs[i + j] = _atlas_uv(brush_uvs[j]) if use_standard else brush_uvs[j]
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = uvs

static func _atlas_uv(face_uv: Vector2) -> Vector2:
	var swatch := floorf((face_uv.x + 0.25) * 0.5)
	var local_uv := face_uv - Vector2(2.0 * swatch, 0.0)
	var padded := Vector2(0.03515625, 0.03515625) + local_uv * 0.9296875
	return Vector2((swatch + padded.x) * 0.25, padded.y)
