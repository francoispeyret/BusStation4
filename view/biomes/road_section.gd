extends MeshInstance3D

const Terrain = preload("res://view/biomes/terrain.gd")
const Oil = preload("res://view/biomes/oil_pigment.gd")
const PaintedMesh = preload("res://view/painted_mesh.gd")
const Road = preload("res://arcade/road.gd")
const Population = preload("res://view/biomes/population.gd")
const BusStop = preload("res://view/bus_stop.gd")
const CHUNK := Population.CHUNK
const BAND_WIDTH := 4.0
const OUTER_BANDS := [88.0, 120.0, 164.0, 220.0, 300.0, 400.0]
const EDGE_COLOR := Color("#f7db8c")
const LANE_COLOR := Color("#ffe7b8")
const RAILS := [[5.46, 6.65, 0.045, "#b5baae"], [6.20, 6.48, 0.08, "#92a7a3"],
	[6.24, 6.44, 0.64, "#809a99"], [6.20, 6.48, 1.30, "#b9cbbe"]]

var population: Population
var sign: Node3D
var bus_stop: BusStop
var _course
var _index: int
var _local: int
var _surface: SurfaceTool
var _near: PackedVector3Array
static var _bands := PackedFloat64Array()
static var _band_jitter := PackedFloat64Array()
static var _sign_paint: ShaderMaterial

func build(run, index: int, paint: Material) -> void:
	begin_build(run, index, paint)
	while not advance_build(CHUNK / 4):
		pass

func begin_build(run, index: int, paint: Material) -> void:
	if _bands.is_empty():
		for i in range(OUTER_BANDS.size() - 1, -1, -1):
			_bands.append(-OUTER_BANDS[i])
		for j in range(-16, 17):
			_bands.append(j * BAND_WIDTH)
		_bands.append_array(PackedFloat64Array(OUTER_BANDS))
		_band_jitter.resize(_bands.size())
		for i in range(1, _bands.size() - 1):
			var spacing := minf(_bands[i] - _bands[i - 1], _bands[i + 1] - _bands[i])
			_band_jitter[i] = 0.30 * spacing * smoothstep(13.0, 27.0, absf(_bands[i]))
	_course = run
	_index = index
	_local = 0
	_near = _terrain_row(index * CHUNK, index * CHUNK, run)
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(paint)
	_surface.set_uv(Vector2.ZERO)
	_surface.set_uv2(Vector2.ZERO)

## Permet de répartir le relief, l'envoi du maillage, le panneau et les habitants
## sur des images distinctes. Une section achevée peut alors entrer dans la scène.
func advance_build(rows := 2) -> bool:
	if not _course:
		return true
	var start := _index * CHUNK
	if _local < CHUNK:
		var stop := mini(CHUNK, _local + 4 * maxi(1, rows))
		for local in range(_local, stop, 4):
			_append_row(start, local, _course)
		_local = stop
		return false
	if _surface:
		_surface.index()
		mesh = _surface.commit()
		_surface = null
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extra_cull_margin = 48
		return false
	var lap := Terrain.lap_at(start + CHUNK)
	var sign_z := Road.z_for_lap(lap)
	if not sign and lap > 1 and sign_z >= start and sign_z < start + CHUNK:
		sign = _sign(lap, _course.biome_for_lap(lap))
		sign.position = Vector3(Road.road_x(sign_z) + _course.drivable_half_width + 2.85, 0, start - sign_z)
		add_child(sign)
		return false
	var stop_lap := Terrain.lap_at(start)
	var stop_z := Road.stop_z(stop_lap)
	if not bus_stop and stop_z >= start and stop_z < start + CHUNK:
		bus_stop = BusStop.new()
		bus_stop.build(_course, stop_lap, start)
		add_child(bus_stop)
		return false
	population = Population.new()
	add_child(population)
	population.build(_course, _index)
	_course = null
	_near.clear()
	return true

func _append_row(start: int, local: int, run) -> void:
	var z := start + local
	var far := _terrain_row(start, z + 4, run)
	var theme := Terrain.biome_at(z + 2, run)
	var boundary := Road.z_for_lap(Terrain.lap_at(z) + 1)
	var near_lap := Terrain.lap_at(z - 1.2)
	var terrain_boundary := Road.z_for_lap(near_lap + 1)
	var crosses_biome := terrain_boundary < z + 5.2
	var biome_border := INF
	if crosses_biome and run.biome_for_lap(near_lap) != run.biome_for_lap(near_lap + 1):
		biome_border = start - terrain_boundary
	for i in range(_bands.size() - 1):
		var a := _near[i]
		var b := _near[i + 1]
		var c := far[i + 1]
		var d := far[i]
		var fleck := _pigment_sample(i, z, 701)
		if _pigment_sample(i, z, 979) > 0.5:
			_terrain_face(a, d, b, start, theme, crosses_biome, fleck, run, biome_border)
			_terrain_face(b, d, c, start, theme, crosses_biome, 1.0 - fleck, run, biome_border)
		else:
			_terrain_face(a, c, b, start, theme, crosses_biome, fleck, run, biome_border)
			_terrain_face(a, d, c, start, theme, crosses_biome, 1.0 - fleck, run, biome_border)
	_near = far
	var road_near := Vector3(Road.road_x(z), 0, -local)
	var road_far := Vector3(Road.road_x(z + 4), 0, -local - 4)
	_surface.set_normal(Vector3.UP)
	if boundary > z and boundary < z + 4:
		var join := Vector3(Road.road_x(boundary), 0, start - boundary)
		_road(_surface, road_near, join, z, boundary, run)
		_road(_surface, join, road_far, boundary, z + 4, run)
	else:
		_road(_surface, road_near, road_far, z, z + 4, run)
	if local % 12 == 0:
		for i in range(1, run.lanes.size()):
			var x: float = i * Road.LANE_WIDTH - run.road_half_width
			_strip(_surface, road_near, road_near.lerp(road_far, 3.7 / 4.0), x - 0.08, x + 0.08, 0.015, LANE_COLOR)
	if theme == "city" and posmod(z, 72) == 28:
		var extra := floori((run.road_half_width - Road.ROAD_HALF_WIDTH) / 1.03)
		for i in range(-extra, 10 + extra):
			var l := -4.94 + i * 1.03
			_strip(_surface, road_near, road_near.lerp(road_far, 3.45 / 4.0), l, l + 0.62, 0.026, Color("#eee9d8"))

func animate(run, stage) -> void:
	population.animate(run.time)
	if sign:
		sign.position.y = Terrain.ground_bend(sign.global_position, stage.camera)
	if bus_stop:
		bus_stop.animate(run, stage)

func _terrain_row(start: int, z: int, run) -> PackedVector3Array:
	var lap := Terrain.lap_at(z)
	var theme: String = run.biome_for_lap(lap)
	var weight := Terrain.terrain_scale(z, lap, theme, run)
	var row := PackedVector3Array()
	var center := Road.road_x(z)
	for i in _bands.size():
		var offset := _bands[i]
		var delta_z := 0.0
		var x := center + offset
		if _band_jitter[i] > 0.0:
			# Les bords de section partagent la même rangée dans le repère du parcours.
			offset += _band_jitter[i] * (2.0 * _pigment_sample(i, z, 19) - 1.0)
			delta_z = minf(_band_jitter[i], 1.2) * (2.0 * _pigment_sample(i, z, 23) - 1.0)
			x = Road.road_x(z + delta_z) + offset
		var y := Terrain.height(theme, Terrain.base_offset(offset, run), z + delta_z) * weight - 0.06
		row.append(Vector3(x, y, start - z - delta_z))
	return row

func _terrain_face(a: Vector3, b: Vector3, c: Vector3, start: int, theme: String,
		crosses_biome: bool, fleck: float, run, biome_border := INF) -> void:
	if biome_border != INF and minf(a.z, minf(b.z, c.z)) < biome_border and maxf(a.z, maxf(b.z, c.z)) > biome_border:
		# Découper à la borne avant les rivages pour peindre chaque côté dans son biome.
		var a_near := a.z > biome_border
		if a_near == (b.z > biome_border):
			_split_biome_border(c, a, b, start, theme, fleck, run, biome_border)
		elif a_near == (c.z > biome_border):
			_split_biome_border(b, c, a, start, theme, fleck, run, biome_border)
		else:
			_split_biome_border(a, b, c, start, theme, fleck, run, biome_border)
		return
	var center := _terrain_coordinates((a + b + c) / 3.0, start, run)
	var biome := Terrain.biome_at(center.y, run) if crosses_biome else theme
	var normal := (c - a).cross(b - a).normalized()
	var wet := biome == "bridge"
	if biome in Terrain.SHORE_BIOMES:
		var depth := Terrain.shore_distance(biome, center.x, center.y)
		wet = depth >= 0.0
		if absf(depth) < 10.0:
			var da := _shore_distance(a, start, biome, run)
			var db := _shore_distance(b, start, biome, run)
			var dc := _shore_distance(c, start, biome, run)
			wet = da >= 0.0
			var b_wet := db >= 0.0
			var c_wet := dc >= 0.0
			if wet != b_wet or wet != c_wet:
				# Placer seul le sommet de l'autre rive en premier, sans inverser la face.
				if wet == b_wet:
					_split_shore(c, a, b, Vector3(dc, da, db), center, biome, normal, fleck)
				elif wet == c_wet:
					_split_shore(b, c, a, Vector3(db, dc, da), center, biome, normal, fleck)
				else:
					_split_shore(a, b, c, Vector3(da, db, dc), center, biome, normal, fleck)
				return
	var color := Terrain.surface(biome, center.x, center.y, normal, fleck, wet)
	_ground_triangle(a, b, c, normal, color, biome, center.x)

func _split_biome_border(a: Vector3, b: Vector3, c: Vector3, start: int, theme: String,
		fleck: float, run, border: float) -> void:
	var ab := a.lerp(b, (border - a.z) / (b.z - a.z))
	var ac := a.lerp(c, (border - a.z) / (c.z - a.z))
	_terrain_face(a, ab, ac, start, theme, true, fleck, run)
	if not ab.is_equal_approx(b):
		_terrain_face(ab, b, c, start, theme, true, fleck, run)
	if not ac.is_equal_approx(c):
		_terrain_face(ab, c, ac, start, theme, true, fleck, run)

func _split_shore(a: Vector3, b: Vector3, c: Vector3, depths: Vector3,
		center: Vector2, biome: String, normal: Vector3, fleck: float) -> void:
	var ab := a.lerp(b, depths.x / (depths.x - depths.y))
	var ac := a.lerp(c, depths.x / (depths.x - depths.z))
	var wet := depths.x >= 0.0
	var inner := Terrain.surface(biome, center.x, center.y, normal, fleck, wet)
	var outer := Terrain.surface(biome, center.x, center.y, normal, fleck, not wet)
	_ground_triangle(a, ab, ac, normal, inner, biome, center.x)
	_ground_triangle(ab, b, c, normal, outer, biome, center.x)
	_ground_triangle(ab, c, ac, normal, outer, biome, center.x)

func _ground_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color,
		biome: String, center_offset: float) -> void:
	_surface.set_uv(Vector2.ZERO)
	if color.a < 0.4:
		_surface.set_normal(Vector3.UP)
		_surface.set_uv2(Vector2.ZERO)
		_surface.set_color(color)
		_surface.add_vertex(a)
		_surface.add_vertex(b)
		_surface.add_vertex(c)
		return
	_surface.set_normal(normal)
	if biome not in Terrain.SOFT_SHOULDERS or absf(center_offset) >= _course.drivable_half_width + BAND_WIDTH:
		Oil.add_face(_surface, a, b, c, color)
		return
	# UV2 cadre le pinceau. UV mesure le dégradé transversal de la bordure.
	var kind := 12.0 if biome == "snow" else 11.0
	var colors := Oil.face_colors(a, b, c, color)
	var brush := Oil.face_uvs(a, b, c)
	var points := [a, b, c]
	for i in 3:
		var point: Vector3 = points[i]
		var z := _index * CHUNK - point.z
		var fraction := Terrain.shoulder_fraction(point.x - Road.road_x(z), _course)
		_surface.set_uv(Vector2(fraction, kind))
		_surface.set_uv2(brush[i])
		_surface.set_color(colors[i])
		_surface.add_vertex(point)

static func _terrain_coordinates(point: Vector3, start: int, run) -> Vector2:
	var z := start - point.z
	return Vector2(Terrain.base_offset(point.x - Road.road_x(z), run), z)

static func _shore_distance(point: Vector3, start: int, biome: String, run) -> float:
	var course := _terrain_coordinates(point, start, run)
	return Terrain.shore_distance(biome, course.x, course.y)

static func _pigment_sample(band: int, z: int, salt: int) -> float:
	return float(hash(Vector3i(band, z, salt)) & 0xffff) / 65535.0

func _road(s: SurfaceTool, a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var z := (from + to) * 0.5
	var theme := Terrain.biome_at(z, run)
	var edge: float = run.road_half_width
	var drivable_edge: float = run.drivable_half_width
	var verge := edge + float(Terrain.SHOULDER.get(theme, 0.68))
	var soft := theme in Terrain.SOFT_SHOULDERS
	if not soft:
		_strip(s, a, b, -verge, verge, -0.015, Terrain.VERGE[theme], true)
	_strip(s, a, b, -edge, edge, 0, Terrain.asphalt_color(theme))
	for side: float in [-1.0, 1.0]:
		var x := side * (edge - 0.18)
		_strip(s, a, b, x - 0.055, x + 0.055, 0.013, EDGE_COLOR)
		if not soft and verge < drivable_edge:
			var outer := side * drivable_edge
			_strip(s, a, b, minf(side * verge, outer), maxf(side * verge, outer), -0.030,
				Terrain.shoulder_color_at(outer, z, run), true)
		if theme in ["village", "city"]:
			x = side * (drivable_edge + 0.20)
			_strip(s, a, b, x - 0.11, x + 0.11, 0.01, Color("#e9ddc8"))
		if theme == "bridge":
			# Le quai élargit le tablier sur la rive desservie.
			var lap := Terrain.lap_at(z)
			var rail_clearance := BusStop.PLATFORM_HALF_LENGTH + (to - from) * 0.5
			if absf(z - Road.stop_z(lap)) < rail_clearance and side == run.stop_side(lap):
				continue
			for rail in RAILS:
				var widening := edge - Road.ROAD_HALF_WIDTH
				var u: float = side * (rail[0] + Road.LANE_WIDTH + widening)
				var v: float = side * (rail[1] + Road.LANE_WIDTH + widening)
				_strip(s, a, b, minf(u, v), maxf(u, v), rail[2], Color(rail[3]), true)

func _strip(s: SurfaceTool, a: Vector3, b: Vector3, l: float, r: float, y: float, color: Color, oil := false) -> void:
	# Les grandes bandes s'enfoncent sous le terrain quand le shader courbe leurs sommets.
	# Reprendre les subdivisions du terrain proche pour suivre sa courbure.
	var left := l
	while left < r:
		var right := minf(r, (floorf(left / BAND_WIDTH) + 1.0) * BAND_WIDTH)
		_quad(s, a + Vector3(left, y, 0), a + Vector3(right, y, 0),
			b + Vector3(right, y, 0), b + Vector3(left, y, 0), color, oil)
		left = right

func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, oil: bool) -> void:
	s.set_uv(Vector2.ZERO)
	if oil:
		Oil.add_face(s, a, c, b, color)
		Oil.add_face(s, a, d, c, color)
		return
	s.set_uv2(Vector2.ZERO)
	s.set_color(color)
	s.add_vertex(a)
	s.add_vertex(c)
	s.add_vertex(b)
	s.add_vertex(a)
	s.add_vertex(d)
	s.add_vertex(c)

func _sign(lap: int, theme: String) -> Node3D:
	var sign := Node3D.new()
	sign.name = "Tour%d" % lap
	if not _sign_paint:
		_sign_paint = preload("res://view/biomes/course_paint.tres").duplicate()
		# La position du panneau complet suit déjà la courbure dans animate().
		_sign_paint.set_shader_parameter("curvature", 0.0)
	if theme == "bridge":
		_box(sign, Vector3(-0.23,-0.21,0), Vector3(4.25,0.42,3.0), "#a6a5a1")
	for x in [-1.52,1.52]:
		_box(sign, Vector3(x,1.955,-0.07), Vector3(0.13,3.91,0.15), "#8a9b99")
	_box(sign, Vector3(0,2.62,0), Vector3(4.8,1.68,0.15), "#b54c43")
	_box(sign, Vector3(0,4,0), Vector3(3.64,0.91,0.14), "#465455")
	_box(sign, Vector3(0,2.62,0.08), Vector3(4.57,1.44,0.02), "#fff5d7")
	_box(sign, Vector3(0,4,0.08), Vector3(3.50,0.79,0.02), "#f5cc64")
	_sign_text(sign, Terrain.NAMES[theme].to_upper(), 2.62, 0.013 if theme == "city" else 0.018)
	_sign_text(sign, "TOUR %d" % lap, 4.0, 0.013)
	return sign

func _box(parent: Node, pos: Vector3, size_: Vector3, hex: String) -> void:
	var box := BoxMesh.new()
	box.size = size_
	_sign_part(parent, pos, box, Color(hex))

func _sign_text(parent: Node, title: String, y: float, pixels: float) -> void:
	var label := TextMesh.new()
	label.depth = 0.0
	label.curve_step = 2.0
	label.text = title
	label.font = preload("res://assets/archivo-black.woff2")
	label.font_size = 44
	label.pixel_size = minf(pixels, (3.3 if y > 3 else 4.31) / label.font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x)
	var lettering := _sign_part(parent, Vector3(0, y, 0.105), label, Color("#293c42"))
	lettering.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Panneau, supports et lettrage emploient le même shader opaque que la route.
## Les lettres vectorielles gardent leur contour sans pipeline de texte transparent.
func _sign_part(parent: Node, pos: Vector3, primitive: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var arrays := primitive.get_mesh_arrays()
	arrays[Mesh.ARRAY_TEX_UV] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var part := ArrayMesh.new()
	part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	part.surface_set_material(0, _sign_paint)
	var node := MeshInstance3D.new()
	node.mesh = PaintedMesh.course(part) if primitive is BoxMesh else part
	node.position = pos
	parent.add_child(node)
	return node
