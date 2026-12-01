extends MeshInstance3D

const Terrain = preload("res://view/biomes/terrain.gd")
const Road = preload("res://arcade/road.gd")
const Population = preload("res://view/biomes/population.gd")
const BusStop = preload("res://view/bus_stop.gd")
const CHUNK := Population.CHUNK
const BAND_WIDTH := 4.0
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
var _near: PackedFloat64Array
static var _bands := PackedFloat64Array()
static var _sign_paint: ShaderMaterial

func build(run, index: int, paint: Material) -> void:
	begin_build(run, index, paint)
	while not advance_build(CHUNK / 4):
		pass

func begin_build(run, index: int, paint: Material) -> void:
	if _bands.is_empty():
		for j in range(13, -1, -1):
			_bands.append(-88 - 24 * j)
		for j in range(-16, 17):
			_bands.append(j * BAND_WIDTH)
		for j in 14:
			_bands.append(88 + 24 * j)
	_course = run
	_index = index
	_local = 0
	_near = _height_row(index * CHUNK, run)
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(paint)
	_surface.set_normal(Vector3.UP)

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
	var far := _height_row(z + 4, run)
	var theme := Terrain.biome_at(z + 2, run)
	var a := Vector3(Road.road_x(z), 0, -local)
	var b := Vector3(Road.road_x(z + 4), 0, -local - 4)
	for i in range(_bands.size() - 1):
		var l := _bands[i]
		var r := _bands[i + 1]
		var light := clampf(1.0 - 0.28 * (_near[i+1] - _near[i]) / (r - l) + 0.14 * (far[i] - _near[i]) / 4.0, 0.55, 1.3)
		var color := Terrain.surface(theme, Terrain.base_offset((l + r) * 0.5, run), z + 2)
		color = Color(color.r * light, color.g * light, color.b * light)
		_quad(_surface, a + Vector3(l, _near[i] - 0.06, 0), a + Vector3(r, _near[i+1] - 0.06, 0),
			b + Vector3(r, far[i+1] - 0.06, 0), b + Vector3(l, far[i] - 0.06, 0), color)
	_near = far
	var boundary := Road.z_for_lap(Terrain.lap_at(z) + 1)
	if boundary > z and boundary < z + 4:
		var join := Vector3(Road.road_x(boundary), 0, start - boundary)
		_road(_surface, a, join, z, boundary, run)
		_road(_surface, join, b, boundary, z + 4, run)
	else:
		_road(_surface, a, b, z, z + 4, run)
	if local % 12 == 0:
		for i in range(1, run.lanes.size()):
			var x: float = i * Road.LANE_WIDTH - run.road_half_width
			_strip(_surface, a, a.lerp(b, 3.7 / 4.0), x - 0.08, x + 0.08, 0.015, LANE_COLOR)
	if theme == "city" and posmod(z, 72) == 28:
		var extra := floori((run.road_half_width - Road.ROAD_HALF_WIDTH) / 1.03)
		for i in range(-extra, 10 + extra):
			var l := -4.94 + i * 1.03
			_strip(_surface, a, a.lerp(b, 3.45 / 4.0), l, l + 0.62, 0.026, Color("#eee9d8"))

func animate(run, stage) -> void:
	population.animate(run.time)
	if sign:
		sign.position.y = Terrain.ground_bend(sign.global_position, stage.camera)
	if bus_stop:
		bus_stop.animate(run, stage)

func _height_row(z: float, run) -> PackedFloat64Array:
	var lap := Terrain.lap_at(z)
	var theme: String = run.biome_for_lap(lap)
	var weight := Terrain.terrain_scale(z, lap, theme, run)
	var row := PackedFloat64Array()
	for offset in _bands:
		row.append(Terrain.height(theme, Terrain.base_offset(offset, run), z) * weight)
	return row

func _road(s: SurfaceTool, a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var z := (from + to) * 0.5
	var theme := Terrain.biome_at(z, run)
	var edge: float = run.road_half_width
	var drivable_edge: float = run.drivable_half_width
	var verge := edge + float(Terrain.SHOULDER.get(theme, 0.68))
	_strip(s, a, b, -verge, verge, -0.015, Terrain.VERGE[theme])
	_strip(s, a, b, -edge, edge, 0, Terrain.ASPHALT.get(theme, Color("#595564")))
	for side: float in [-1.0, 1.0]:
		var x := side * (edge - 0.18)
		_strip(s, a, b, x - 0.055, x + 0.055, 0.013, EDGE_COLOR)
		if verge < drivable_edge:
			var outer := side * drivable_edge
			_strip(s, a, b, minf(side * verge, outer), maxf(side * verge, outer), -0.030, Terrain.shoulder_color_at(outer, z, run))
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
				_strip(s, a, b, minf(u, v), maxf(u, v), rail[2], Color(rail[3]))

func _strip(s: SurfaceTool, a: Vector3, b: Vector3, l: float, r: float, y: float, color: Color) -> void:
	# Les grandes bandes s'enfoncent sous le terrain quand le shader courbe leurs sommets.
	# Reprendre les subdivisions du terrain proche pour suivre sa courbure.
	var left := l
	while left < r:
		var right := minf(r, (floorf(left / BAND_WIDTH) + 1.0) * BAND_WIDTH)
		_quad(s, a + Vector3(left, y, 0), a + Vector3(right, y, 0),
			b + Vector3(right, y, 0), b + Vector3(left, y, 0), color)
		left = right

func _quad(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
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
	node.mesh = part
	node.position = pos
	parent.add_child(node)
	return node
