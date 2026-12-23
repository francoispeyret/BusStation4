extends Node3D

const Road := preload("res://arcade/road.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
const SNOW := preload("res://view/snowplow_bank.gdshader")
const CHUNK := 12.0
const PINCH := 2.2
const STEP := 0.375
const MELT_DEPTH := 2.0
# Du couloir vers l'accotement : bourrelet de poudre, crête et seconde pente.
const PROFILE := [0.0, 0.024, 0.067, 0.123, 0.181, 0.244, 0.317, 0.399,
	0.481, 0.563, 0.645, 0.727, 0.809, 0.876, 0.945, 1.0]
const HEIGHTS := [0.0, 0.156, 0.267, 0.39, 0.49, 0.653, 0.793, 0.891,
	0.92, 0.857, 0.794, 0.725, 0.612, 0.47, 0.278, 0.0]
const SNOW_COLORS := [Color("#48639a"), Color("#86add8"), Color("#abc9eb"), Color("#c4def7"),
	Color("#b0cdeb"), Color("#a3c4e7"), Color("#b7d4ee"), Color("#dfedff"),
	Color("#f2f5ff"), Color("#e3ecff"), Color("#daeaff"), Color("#c1d9f3"),
	Color("#b5cbe4"), Color("#9cb9de"), Color("#88a9d2"), Color("#4c6598")]

var _paint := ShaderMaterial.new()
var _chunks: Dictionary[int, MeshInstance3D] = {}
var _spans: Dictionary[int, Array] = {}
var _course_id := 0


func _init() -> void:
	_paint.shader = SNOW


func render_course(course: SnowCourse, road_z: float, melt := 0.0, reduced := false) -> void:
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
	_paint.set_shader_parameter(&"tip_z", road_z - course.end_z)
	_paint.set_shader_parameter(&"reduced", reduced)
	# Le shader fait monter la neige jusqu’au point de chute. Seules les brèches et
	# les changements de cible en coop exigent de refaire un tronçon existant.
	var first := floori(maxf(course.start_z, road_z - 22.0) / CHUNK)
	var last := floori(minf(course.end_z, road_z + 78.0) / CHUNK)
	for index: int in _chunks.keys():
		if index < first or index > last:
			_chunks[index].hide()
			_chunks[index].queue_free()
			_chunks.erase(index)
			_spans.erase(index)
	for index in range(first, last + 1):
		var chunk_z := index * CHUNK
		var from_z := maxf(chunk_z, course.start_z)
		var to_z := chunk_z + CHUNK
		if from_z >= course.end_z:
			continue
		var left := _bank_spans(course, from_z, to_z, -1)
		var right := _bank_spans(course, from_z, to_z, 1)
		var span := [left, right, course.center_lane(to_z)]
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
func _bank_spans(course: SnowCourse, from_z: float, to_z: float, side: int) -> Array[Vector4]:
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
		spans.append(Vector4(cursor, to_z, lower_end, to_z + PINCH))
	return spans


func _build_strip(course: SnowCourse, chunk_z: float, left: Array[Vector4], right: Array[Vector4]) -> ArrayMesh:
	if left.is_empty() and right.is_empty():
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_paint)
	var base := _add_spans(surface, course, chunk_z, left, -1, 0)
	_add_spans(surface, course, chunk_z, right, 1, base)
	surface.generate_normals()
	return surface.commit()


func _add_spans(surface: SurfaceTool, course: SnowCourse, chunk_z: float, spans: Array[Vector4], side: int, base: int) -> int:
	for span: Vector4 in spans:
		# La grille reste ancrée à la route quand le front grandit ou qu'une boule
		# ouvre une brèche. Les deux tronçons d'une couture ont la même rangée.
		var first := floori((span.x - chunk_z) / STEP) + 1
		var last := ceili((span.y - chunk_z) / STEP)
		_add_row(surface, course, chunk_z, span.x, span, side)
		for sample in range(first, last + 1):
			var absolute_z := span.y if sample == last else chunk_z + sample * STEP
			_add_row(surface, course, chunk_z, absolute_z, span, side)
			var next := base + PROFILE.size()
			for ridge in PROFILE.size() - 1:
				var a := ridge if side > 0 else PROFILE.size() - 1 - ridge
				var b := a + side
				surface.add_index(base + a)
				surface.add_index(next + b)
				surface.add_index(base + b)
				surface.add_index(base + a)
				surface.add_index(next + a)
				surface.add_index(next + b)
			base = next
		base += PROFILE.size()
	return base


func _add_row(surface: SurfaceTool, course: SnowCourse, chunk_z: float, absolute_z: float, span: Vector4, side: int) -> void:
	var bounds: Vector2 = course.bounds(absolute_z, side)
	var end_distance := minf(absolute_z - span.z, span.w - absolute_z)
	var center := Road.road_x(absolute_z)
	var inner := bounds.x if side > 0 else bounds.y
	var width := (bounds.y - bounds.x) * side
	var phase := absolute_z + 9.3 * side
	var swell := 1.0 + 0.16 * sin(phase * 0.82) + 0.086 * sin(phase * 2.35)
	var drift := 0.17 * sin(phase * 1.53) + 0.10 * cos(phase * 0.49)
	var wave_a := phase * 2.71 + 0.78 * sin(phase * 0.92)
	var wave_b := phase * 3.42 + 1.05 * cos(phase * 1.72)
	for i in PROFILE.size():
		var u: float = PROFILE[i]
		# Les ondulations s'annulent aux deux limites de collision.
		var inset := absf(2.0 * u - 1.0)
		var edge := smoothstep(1.75 * inset * inset, PINCH, end_distance)
		var lane := inner + width * (u + u * (1.0 - u) * drift)
		# Deux familles de vagues décalées, bombées sur le dessus et plus
		# creusées à leur jonction. La neige reste une surface continue.
		var wave := cos(wave_a + u * 7.7) + sin(wave_b - u * 15.1)
		var mound := sqrt(maxf(0.0, 0.50 * wave))
		var lip := sin(phase * 1.87 + u * 4.0)
		var height := float(HEIGHTS[i]) * (swell + 0.12 * lip)
		height += mound * minf(0.54, minf(u, 1.0 - u) * 4.8)
		var y := height * edge - 0.035
		var cap := smoothstep(0.09, 0.54, y - float(HEIGHTS[i]))
		surface.set_color(SNOW_COLORS[i].lerp(Color("#fffaf3"), cap))
		surface.add_vertex(Vector3(center + lane * Road.LANE_WIDTH, y, chunk_z - absolute_z))
