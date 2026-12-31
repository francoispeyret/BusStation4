extends MeshInstance3D
## Les appuis restent fixes sur la chaussée. Un seul maillage réunit les traces
## des deux pilotes, même si leurs deux files de marques avancent séparément.

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const HALF_WIDTH := 0.125
const VERTICES_PER_MARK := 12
const REBASE_DISTANCE := 256.0

class Strip:
	var vertices := PackedVector3Array()
	var marks: Array[PackedVector2Array] = []
	var bounds := AABB()
	var _boxes: Array[AABB] = []

	func update(run, current: Array[PackedVector2Array], origin_z: float) -> bool:
		if current == marks:
			return false
		# TireTracks retire des marques en tête et en ajoute en queue. Un saut
		# peut laisser un vide entre deux marques, sans triangle pour les relier.
		var kept := 0 if marks.is_empty() else current.rfind(marks[-1]) + 1
		if kept > marks.size() or (kept > 0 and marks.slice(-kept) != current.slice(0, kept)):
			kept = 0
		if kept < marks.size():
			var removed := marks.size() - kept
			vertices = vertices.slice(removed * VERTICES_PER_MARK)
			_boxes = _boxes.slice(removed)
			# Le centre de tri des transparences doit suivre les marques
			# encore présentes, même après un long passage dans la boue.
			bounds = _boxes[0] if kept else AABB()
			for i in range(1, kept):
				bounds = bounds.merge(_boxes[i])
		for index in range(kept, current.size()):
			var mark := current[index]
			var joined := index > 0 and mark[0] == current[index - 1][2] and mark[1] == current[index - 1][3]
			var start_edge := (mark[1] - mark[0]).normalized() * HALF_WIDTH
			var end_edge := (mark[3] - mark[2]).normalized() * HALF_WIDTH
			var box := AABB()
			for wheel in 2:
				# Sur une piste continue, D et C de la marque précédente sont A et B.
				var previous := (index - 1) * VERTICES_PER_MARK + wheel * 6
				var a := vertices[previous + 5] if joined else _point(run, mark[wheel] - start_edge, origin_z)
				var b := vertices[previous + 2] if joined else _point(run, mark[wheel] + start_edge, origin_z)
				var c := _point(run, mark[wheel + 2] + end_edge, origin_z)
				var d := _point(run, mark[wheel + 2] - end_edge, origin_z)
				box = box.expand(a) if wheel else AABB(a, Vector3.ZERO)
				box = box.expand(b).expand(c).expand(d)
				vertices.append_array(PackedVector3Array([a, b, c, a, c, d]))
			_boxes.append(box)
			bounds = box if index == 0 else bounds.merge(box)
		marks = current.duplicate()
		return true

	func _point(run, point: Vector2, origin_z: float) -> Vector3:
		var z: float = point.y
		var ground := TerrainGrid.road_height(point.x - Road.road_x(z), z, run)
		return Vector3(point.x, ground + 0.024, origin_z - z)


var _strips := ArrayMesh.new()
var _driver := Strip.new()
var _partner := Strip.new()
var _empty: Array[PackedVector2Array] = []
var _run_id := 0
var _sequence := -1
var _origin_z := 0.0
var _capacity := 0
var _used := 0


func _ready() -> void:
	name = "TireTracks"
	mesh = _strips
	extra_cull_margin = Biomes.BEND_MARGIN
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mud := ShaderMaterial.new()
	mud.shader = preload("res://view/tire_tracks.gdshader")
	mud.set_shader_parameter(&"tint", Color("#654326c7"))
	material_override = mud
	hide()


func add_start_preview(parent: Node3D) -> void:
	# La première marque doit utiliser le même format que le préchauffage.
	var preview := MeshInstance3D.new()
	var surface := ArrayMesh.new()
	_add_surface(surface, PackedVector3Array([Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]))
	preview.mesh = surface
	preview.material_override = material_override
	preview.cast_shadow = cast_shadow
	parent.add_child(preview)


func render_run(run, _camera: Camera3D) -> void:
	var partner = run.teammate()
	var other: Array[PackedVector2Array] = partner.tire_tracks.marks if partner else _empty
	if run.tire_tracks.marks.is_empty() and other.is_empty():
		if visible:
			hide()
			_driver = Strip.new()
			_partner = Strip.new()
		return

	# Effectuer la soustraction en double avant de passer au GPU, comme pour
	# les tronçons de route. Ne jamais cumuler les déplacements entre images.
	if not visible or _run_id != run.get_instance_id() or _sequence != run.sequence \
			or absf(run.road_z - _origin_z) > REBASE_DISTANCE:
		_origin_z = run.road_z
		_run_id = run.get_instance_id()
		_sequence = run.sequence
		if visible:
			_driver = Strip.new()
			_partner = Strip.new()
	position.z = run.road_z - _origin_z
	var changed := _driver.update(run, run.tire_tracks.marks, _origin_z)
	if _partner.update(run, other, _origin_z) or changed:
		_upload(_driver.vertices + _partner.vertices)
		custom_aabb = _partner.bounds if _driver.marks.is_empty() else _driver.bounds
		if not _driver.marks.is_empty() and not _partner.marks.is_empty():
			custom_aabb = _driver.bounds.merge(_partner.bounds)
		show()


func _upload(vertices: PackedVector3Array) -> void:
	# La surface garde sa capacité. Remplacer les anciens triangles en trop
	# par des triangles dégénérés sans recréer de ressource à chaque passage.
	var count := vertices.size()
	var grow := count > _capacity
	if grow:
		_capacity = maxi(128 * VERTICES_PER_MARK, count * 2)
	var end := _capacity if grow else _used
	if count < end:
		var padding := PackedVector3Array()
		padding.resize(end - count)
		padding.fill(Vector3.ZERO)
		vertices.append_array(padding)
	if grow:
		_strips.clear_surfaces()
		_add_surface(_strips, vertices)
	else:
		_strips.surface_update_vertex_region(0, 0, vertices.to_byte_array())
	_used = count


static func _add_surface(target: ArrayMesh, vertices: PackedVector3Array) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
