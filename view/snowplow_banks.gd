extends Node3D

const Road := preload("res://arcade/road.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const CHUNK := 12.0
const PINCH := 1.3
const FRONT_STEP := 0.4
const MELT_DEPTH := 1.65
# Un sommet au quart de chaque pente basse limite le bleu froid au pied du banc.
# Les interpolations gardent la même silhouette, y compris sur le versant inversé.
const PROFILE := [0.0, 0.04, 0.16, 0.40, 0.62, 0.85, 0.9625, 1.0]
const HEIGHTS := [0.0, 0.145, 0.58, 0.99, 0.91, 0.43, 0.1075, 0.0]
const SNOW_COLORS := [Color("#52769b"), Color("#9ab5c8"), Color("#b9cedc"), Color("#f4fbfd"),
	Color("#e2eef3"), Color("#b8cbd7"), Color("#9bb5c7"), Color("#55799c")]

var _chunks: Dictionary[int, MeshInstance3D] = {}
var _spans: Dictionary[int, Array] = {}
var _course_id := 0


func render_course(course, road_z: float, melt := 0.0) -> void:
	var course_id: int = course.get_instance_id() if course != null else 0
	if course_id != _course_id:
		for chunk: MeshInstance3D in _chunks.values():
			chunk.hide()
			chunk.queue_free()
		_chunks.clear()
		_spans.clear()
		_course_id = course_id
	if course == null or melt >= 1.0:
		hide()
		return
	position.y = -MELT_DEPTH * melt
	show()
	var deposited_to := floorf(course.end_z / FRONT_STEP) * FRONT_STEP
	var first := floori(maxf(course.start_z, road_z - 22.0) / CHUNK)
	var last := floori(minf(deposited_to, road_z + 78.0) / CHUNK)
	for index: int in _chunks.keys():
		if index < first or index > last:
			_chunks[index].hide()
			_chunks[index].queue_free()
			_chunks.erase(index)
			_spans.erase(index)
	for index in range(first, last + 1):
		var chunk_z := index * CHUNK
		var from_z := maxf(chunk_z, course.start_z)
		var to_z := minf(chunk_z + CHUNK, deposited_to)
		if to_z <= from_z:
			continue
		var left := _bank_spans(course, from_z, to_z, deposited_to, -1)
		var right := _bank_spans(course, from_z, to_z, deposited_to, 1)
		var span := [left, right]
		var chunk := _chunks.get(index) as MeshInstance3D
		if chunk == null:
			chunk = MeshInstance3D.new()
			chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chunk.extra_cull_margin = 10.0
			add_child(chunk)
			_chunks[index] = chunk
		if _spans.get(index) != span:
			chunk.mesh = _build_strip(course, chunk_z, left, right)
			_spans[index] = span
		chunk.position.z = road_z - chunk_z


# Chaque intervalle donne ses limites dans le tronçon et les distances à
# effiler de part et d’autre, à l’extrémité d’un banc ou d’une brèche.
func _bank_spans(course, from_z: float, to_z: float, deposited_to: float, side: int) -> Array[Vector4]:
	var spans: Array[Vector4] = []
	var cursor := from_z
	var lower_end := maxf(course.start_z, from_z - PINCH)
	for hole: Vector2 in course.clearings_between(from_z - PINCH, to_z + PINCH, side):
		var stop := minf(float(hole.x), to_z)
		if stop > cursor:
			spans.append(Vector4(cursor, stop, lower_end, float(hole.x)))
		lower_end = hole.y
		cursor = maxf(cursor, lower_end)
	if to_z > cursor:
		spans.append(Vector4(cursor, to_z, lower_end, minf(deposited_to, to_z + PINCH)))
	return spans


func _build_strip(course, chunk_z: float, left: Array[Vector4], right: Array[Vector4]) -> ArrayMesh:
	if left.is_empty() and right.is_empty():
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(PaintedMesh.COURSE_PAINT)
	_add_spans(surface, course, chunk_z, left, -1)
	_add_spans(surface, course, chunk_z, right, 1)
	surface.generate_normals()
	surface.index()
	return surface.commit()


func _add_spans(surface: SurfaceTool, course, chunk_z: float, spans: Array[Vector4], side: int) -> void:
	for span: Vector4 in spans:
		var samples := maxi(1, ceili((span.y - span.x) / 1.25))
		var previous := _row(course, chunk_z, span.x, span.z, span.w, side)
		for sample in range(1, samples + 1):
			var absolute_z := lerpf(span.x, span.y, float(sample) / samples)
			var next := _row(course, chunk_z, absolute_z, span.z, span.w, side)
			for ridge in PROFILE.size() - 1:
				_vertex(surface, previous[ridge], ridge)
				_vertex(surface, next[ridge + 1], ridge + 1)
				_vertex(surface, previous[ridge + 1], ridge + 1)
				_vertex(surface, previous[ridge], ridge)
				_vertex(surface, next[ridge], ridge)
				_vertex(surface, next[ridge + 1], ridge + 1)
			previous = next


func _row(course, chunk_z: float, absolute_z: float, lower: float, upper: float, side: int) -> PackedVector3Array:
	var bounds: Vector2 = course.bounds(absolute_z, side)
	var edge := smoothstep(0.0, PINCH, minf(absolute_z - lower, upper - absolute_z))
	var crest := edge * (1.01 + 0.20 * sin(absolute_z * 1.06 + side) + 0.13 * sin(absolute_z * 2.55))
	var row := PackedVector3Array()
	for i in PROFILE.size():
		var lane := lerpf(bounds.x, bounds.y, PROFILE[i])
		var height := float(HEIGHTS[i if side > 0 else HEIGHTS.size() - i - 1]) * crest - 0.028
		row.append(Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, height, chunk_z - absolute_z))
	return row


func _vertex(surface: SurfaceTool, point: Vector3, ridge: int) -> void:
	surface.set_color(SNOW_COLORS[ridge])
	surface.add_vertex(point)
