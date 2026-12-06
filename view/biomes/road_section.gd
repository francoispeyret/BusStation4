extends MeshInstance3D

const City := preload("res://view/biomes/city_layout.gd")
const Village := preload("res://view/biomes/village_layout.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const TerrainGrid = preload("res://view/biomes/terrain_grid.gd")
const Oil = preload("res://view/biomes/oil_pigment.gd")
const PaintedMesh = preload("res://view/painted_mesh.gd")
const Road = preload("res://arcade/road.gd")
const Population = preload("res://view/biomes/population.gd")
const BusStop = preload("res://view/bus_stop.gd")
const JunctionLandmarks := preload("res://view/biomes/junction_landmarks.gd")
const CHUNK := Population.CHUNK
const BAND_WIDTH := float(TerrainGrid.STEP)
const EDGE_COLOR := Color("#f7db8c")
const LANE_COLOR := Color("#ffe7b8")
const CITY_ASPHALT := Color("#504f5a")
const CITY_SIDE_STREET := Color("#5b5963")
const CITY_WALK := Color("#b5ada8")
const CITY_CURB := Color("#8f8990")
const CITY_PAINT := Color("#e9e3d6")
const VILLAGE_STONE := Color("#cbc0aa")
const VILLAGE_SQUARE := Color("#bcb1a3")
const VILLAGE_DIRT := Color("#aa8161")
const VILLAGE_TRACK := Color("#896847")
const VILLAGE_FIELD := Color("#aa8d57")
const VILLAGE_COURTYARD := Color("#b2a288")
const BRIDGE_EDGE := 6.70 + Road.LANE_WIDTH
const BRIDGE_UNDERSIDE := -0.62
const BRIDGE_DECK := Color("#a6afb1")
const SHORE_WAVE_WIDTHS := {"mesa": 2.8, "desert": 2.5, "beach": 5.5}
const RAILS := [[5.46, 6.65, 0.045, "#b5baae"], [6.20, 6.48, 0.08, "#92a7a3"],
	[6.24, 6.44, 0.64, "#809a99"], [6.20, 6.48, 1.30, "#b9cbbe"]]

var population: Population
var sign: Node3D
var bus_stop: BusStop
var _junction_signs: Array[Node3D] = []
var _course
var _index: int
var _local: int
var _junction_detail_step: int
var _surface: SurfaceTool
var _near: PackedVector3Array
var _grid: TerrainGrid
static var _sign_paint: ShaderMaterial
static var _direction_paint: ShaderMaterial

func build(run, index: int, paint: Material) -> void:
	begin_build(run, index, paint)
	while not advance_build(CHUNK / 4):
		pass

func begin_build(run, index: int, paint: Material) -> void:
	_course = run
	_index = index
	_local = 0
	_junction_detail_step = 0
	_grid = TerrainGrid.new(run, index * CHUNK)
	_near = _grid.row(index * CHUNK)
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
		var sign_position := Vector3(TerrainGrid.center_at(sign_z) + _course.drivable_half_width + 2.85, 0, start - sign_z)
		sign = _sign(lap, _course.biome_for_lap(lap), sign_position)
		sign.position = sign_position
		add_child(sign)
		return false
	var stop_lap := Terrain.lap_at(start)
	var stop_z := Road.stop_z(stop_lap)
	if not bus_stop and stop_z >= start and stop_z < start + CHUNK:
		bus_stop = BusStop.new()
		bus_stop.build(_course, stop_lap, start)
		add_child(bus_stop)
		return false
	while _junction_detail_step < 2:
		var side := 2 * _junction_detail_step - 1
		_junction_detail_step += 1
		if _add_junction_landmarks(start, side):
			return false
	if not population:
		population = Population.new()
		add_child(population)
		population.begin_build(_course, _index, _grid)
		return false
	if not population.advance_build():
		return false
	_course = null
	_near = PackedVector3Array()
	_grid = null
	return true

func _append_row(start: int, local: int, run) -> void:
	var z := start + local
	var end := z + TerrainGrid.STEP
	var cut := _grid.cut_at(z)
	if cut < INF:
		_terrain_span(start, z, cut, run)
		_terrain_span(start, cut, end, run)
	else:
		_terrain_span(start, z, end, run)
	var boundary := Road.z_for_lap(Terrain.lap_at(z) + 1)
	var road_near := Vector3(Road.road_x(z), 0, -local)
	var road_far := Vector3(Road.road_x(end), 0, -local - TerrainGrid.STEP)
	_surface.set_normal(Vector3.UP)
	if boundary > z and boundary < end:
		var join := Vector3(Road.road_x(boundary), 0, start - boundary)
		_road(_surface, road_near, join, z, boundary, run)
		_road(_surface, join, road_far, boundary, end, run)
	else:
		_road(_surface, road_near, road_far, z, end, run)
	if local % 12 == 0 and (not _grid.city_crossing or local + 3.7 < City.CROSSWALK_NEAR or local > City.CROSSWALK_FAR + City.CROSSWALK_LENGTH):
		_lane_dashes(road_near, road_near.lerp(road_far, 3.7 / TerrainGrid.STEP), z, run)

func _lane_dashes(a: Vector3, b: Vector3, z: float, run) -> void:
	var lap := Terrain.lap_at(z)
	if run.biome_for_lap(lap) == Road.JUNCTION_BIOME:
		var near := Road.junction_offset(z, lap)
		var far := Road.junction_offset(z + 3.7, lap)
		if maxf(near, far) > 0.0:
			if minf(near, far) > run.road_half_width:
				for side: float in [-1, 1]:
					_add_dashes(a + Vector3.RIGHT * side * near, b + Vector3.RIGHT * side * far, run)
			return
	_add_dashes(a, b, run)

func _add_dashes(a: Vector3, b: Vector3, run) -> void:
	for i in range(1, run.lanes.size()):
		var x: float = i * Road.LANE_WIDTH - run.road_half_width
		_strip(_surface, a, b, x - 0.08, x + 0.08, 0.015, LANE_COLOR)

func animate(run, stage) -> void:
	population.animate(run.time, stage.reduced_motion)
	if sign:
		sign.position.y = Terrain.ground_bend(sign.global_position, stage.camera)
	for board in _junction_signs:
		board.position.y = Terrain.ground_bend(board.global_position, stage.camera)
	if bus_stop:
		bus_stop.animate(run, stage)

func _terrain_span(start: int, from: float, to: float, run) -> void:
	var far := _grid.row(to)
	var biome := Terrain.biome_at(0.5 * (from + to), run)
	var seed := floori(from)
	for i in range(TerrainGrid.bands.size() - 1):
		var a := _near[i]
		var b := _near[i + 1]
		var c := far[i + 1]
		var d := far[i]
		var fleck := TerrainGrid.sample(i, seed, 701)
		if TerrainGrid.reverse_diagonal(i, seed):
			_terrain_face(a, d, b, start, biome, fleck, run)
			_terrain_face(b, d, c, start, biome, 1.0 - fleck, run)
		else:
			_terrain_face(a, c, b, start, biome, fleck, run)
			_terrain_face(a, d, c, start, biome, 1.0 - fleck, run)
	_near = far

func _terrain_face(a: Vector3, b: Vector3, c: Vector3, start: int, biome: String, fleck: float, run) -> void:
	var center := _terrain_coordinates((a + b + c) / 3.0, start, run)
	var normal := (c - a).cross(b - a).normalized()
	var wet := biome == "bridge"
	var shore := Vector3.ZERO
	if biome in Terrain.SHORE_BIOMES:
		var da := _water_depth(a, start, biome)
		var db := _water_depth(b, start, biome)
		var dc := _water_depth(c, start, biome)
		wet = da > 0.0
		var b_wet := db > 0.0
		var c_wet := dc > 0.0
		if wet != b_wet or wet != c_wet:
			# Placer seul le sommet de l'autre rive en premier, sans inverser la face.
			if wet == b_wet:
				_split_shore(c, a, b, Vector3(dc, da, db), center, biome, normal, fleck)
			elif wet == c_wet:
				_split_shore(b, c, a, Vector3(db, dc, da), center, biome, normal, fleck)
			else:
				_split_shore(a, b, c, Vector3(da, db, dc), center, biome, normal, fleck)
			return
		if wet:
			shore = Vector3(_shore_distance(a, biome), _shore_distance(b, biome), _shore_distance(c, biome))
	var color := Terrain.surface(biome, center.x, center.y, normal, fleck, wet)
	if biome == "village":
		var side := 1 if center.x > 0 else -1
		var plan := _grid.village
		var field := plan.field_band(side)
		var offset := absf(center.x) - Road.DRIVABLE_HALF_WIDTH
		var local := center.y - start
		if offset > field.x and offset < field.y and not plan.in_path(side, local, 1.7):
			color = VILLAGE_FIELD.lerp(color, 0.24 + 0.19 * fleck)
		elif plan.farmyard(side) and offset > 3.8 and offset < field.x and local > 35.4 and local < 68.5:
			color = VILLAGE_COURTYARD.lerp(color, 0.16 + 0.23 * fleck)
	_ground_triangle(a, b, c, normal, color, biome, center.x, shore)

func _split_shore(a: Vector3, b: Vector3, c: Vector3, depths: Vector3,
		center: Vector2, biome: String, normal: Vector3, fleck: float) -> void:
	var ab := a.lerp(b, depths.x / (depths.x - depths.y))
	var ac := a.lerp(c, depths.x / (depths.x - depths.z))
	var wet := depths.x > 0.0
	var inner := Terrain.surface(biome, center.x, center.y, normal, fleck, wet)
	var outer := Terrain.surface(biome, center.x, center.y, normal, fleck, not wet)
	# Les intersections découpées portent la distance zéro, sur le contour visible.
	var inner_shore := Vector3.ZERO
	var outer_shore := Vector3.ZERO
	if wet:
		inner_shore.x = _shore_distance(a, biome)
	else:
		outer_shore.y = _shore_distance(b, biome)
		outer_shore.z = _shore_distance(c, biome)
	_ground_triangle(a, ab, ac, normal, inner, biome, center.x, inner_shore)
	_ground_triangle(ab, b, c, normal, outer, biome, center.x, outer_shore)
	_ground_triangle(ab, c, ac, normal, outer, biome, center.x, Vector3(0.0, outer_shore.z, 0.0))

func _ground_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color,
		biome: String, center_offset: float, shore: Vector3) -> void:
	_surface.set_uv(Vector2.ZERO)
	if color.a < 0.4:
		_surface.set_normal(Vector3.UP)
		_surface.set_uv2(Vector2.ZERO)
		_surface.set_color(color)
		var start := _index * CHUNK
		var wave_width: float = SHORE_WAVE_WIDTHS.get(biome, 0.0)
		var points := [a, b, c]
		for i in 3:
			var point: Vector3 = points[i]
			_surface.set_uv(Vector2(shore[i], wave_width))
			point.y = _grid.water_height(biome, start - point.z)
			_surface.add_vertex(point)
		return
	_surface.set_normal(normal)
	var junction_lap := 0
	var distance := absf(center_offset)
	if biome == Road.JUNCTION_BIOME:
		var center := (a + b + c) / 3.0
		var z := _index * CHUNK - center.z
		junction_lap = Terrain.lap_at(z)
		distance = absf(absf(center.x - Road.road_x(z)) - Road.junction_offset(z, junction_lap))
	if biome not in Terrain.SOFT_SHOULDERS or distance >= _course.drivable_half_width + BAND_WIDTH:
		if junction_lap > 0:
			var center_z := _index * CHUNK - (a.z + b.z + c.z) / 3.0
			_surface.set_uv(Vector2(Terrain.junction_light(center_offset, center_z), 13.0))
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
		var offset := absf(point.x - Road.road_x(z))
		if junction_lap > 0:
			offset -= Road.junction_offset(z, junction_lap)
		var fraction := Terrain.shoulder_fraction(offset, _course)
		_surface.set_uv(Vector2(fraction, kind))
		_surface.set_uv2(brush[i])
		_surface.set_color(colors[i])
		_surface.add_vertex(point)

static func _terrain_coordinates(point: Vector3, start: int, run) -> Vector2:
	var z := start - point.z
	return Vector2(Terrain.base_offset(point.x - Road.road_x(z), run), z)

func _water_depth(point: Vector3, start: int, biome: String) -> float:
	return _grid.water_height(biome, start - point.z) - point.y

func _shore_distance(point: Vector3, biome: String) -> float:
	var coords := _terrain_coordinates(point, _index * CHUNK, _course)
	return maxf(0.0, Terrain.shore_distance(biome, coords.x, coords.y))

func _road(s: SurfaceTool, a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var z := (from + to) * 0.5
	var theme := Terrain.biome_at(z, run)
	if theme == "city":
		_city_road(s, a, b, from, to, run)
		return
	if theme == "village":
		_village_road(s, a, b, from, to, run)
		return
	var edge: float = run.road_half_width
	if theme == Road.JUNCTION_BIOME:
		var lap := Terrain.lap_at(z)
		var near := Road.junction_offset(from, lap)
		var far := Road.junction_offset(to, lap)
		if maxf(near, far) > 0.0:
			_junction_road(s, a, b, near, far, edge)
			return
	var drivable_edge: float = run.drivable_half_width
	var verge := edge + float(Terrain.SHOULDER.get(theme, 0.68))
	var soft := theme in Terrain.SOFT_SHOULDERS
	if not soft:
		_strip(s, a, b, -verge, verge, TerrainGrid.VERGE_Y, Terrain.VERGE[theme], true)
	_strip(s, a, b, -edge, edge, 0, Terrain.asphalt_color(theme))
	if theme == "bridge":
		var outer := BRIDGE_EDGE + edge - Road.ROAD_HALF_WIDTH
		s.set_normal(Vector3.DOWN)
		_strip(s, a, b, -outer, outer, BRIDGE_UNDERSIDE, BRIDGE_DECK.darkened(0.31), true)
		s.set_normal(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var x := side * (edge - 0.18)
		_strip(s, a, b, x - 0.055, x + 0.055, 0.013, EDGE_COLOR)
		if not soft and verge < drivable_edge:
			var outer := side * drivable_edge
			_strip(s, a, b, minf(side * verge, outer), maxf(side * verge, outer), TerrainGrid.SHOULDER_Y,
				Terrain.shoulder_color_at(outer, z, run), true)
		if theme == "bridge":
			var widening := edge - Road.ROAD_HALF_WIDTH
			var deck_edge := side * (BRIDGE_EDGE + widening)
			_strip(s, a, b, minf(side * verge, deck_edge), maxf(side * verge, deck_edge), -0.017, BRIDGE_DECK, true)
			_long_face(s, a, b, deck_edge, -0.017, BRIDGE_UNDERSIDE, BRIDGE_DECK.darkened(0.18), side)
			# Le quai élargit le tablier sur la rive desservie.
			var lap := Terrain.lap_at(z)
			var rail_clearance := BusStop.PLATFORM_HALF_LENGTH + (to - from) * 0.5
			if absf(z - Road.stop_z(lap)) < rail_clearance and side == run.stop_side(lap):
				continue
			for rail in RAILS:
				var u: float = side * (rail[0] + Road.LANE_WIDTH + widening)
				var v: float = side * (rail[1] + Road.LANE_WIDTH + widening)
				var top: float = rail[2]
				var pigment := Color(rail[3])
				_strip(s, a, b, minf(u, v), maxf(u, v), top, pigment, true)
				_long_face(s, a, b, u, top, top - 0.069, pigment, -side)
				_long_face(s, a, b, v, top, top - 0.069, pigment, side)

func _junction_road(s: SurfaceTool, a: Vector3, b: Vector3, near: float, far: float, edge: float) -> void:
	var asphalt := Terrain.asphalt_color(Road.JUNCTION_BIOME)
	# Chaque branche s'arrête sur l'axe tant que les deux chaussées se rejoignent.
	var near_edges := Vector2(maxf(0.0, near - edge), near + edge)
	var far_edges := Vector2(maxf(0.0, far - edge), far + edge)
	var bands := ceili(maxf(near_edges.y - near_edges.x, far_edges.y - far_edges.x) / BAND_WIDTH)
	for side: float in [-1, 1]:
		var na := a + Vector3.RIGHT * near * side
		var nb := b + Vector3.RIGHT * far * side
		for i in bands:
			var lower := float(i) / bands
			var upper := float(i + 1) / bands
			var left_near := Vector3.RIGHT * side * lerpf(near_edges.x, near_edges.y, lower)
			var right_near := Vector3.RIGHT * side * lerpf(near_edges.x, near_edges.y, upper)
			var left_far := Vector3.RIGHT * side * lerpf(far_edges.x, far_edges.y, lower)
			var right_far := Vector3.RIGHT * side * lerpf(far_edges.x, far_edges.y, upper)
			if side > 0.0:
				_quad(s, a + left_near, a + right_near, b + right_far, b + left_far, asphalt, false)
			else:
				_quad(s, a + right_near, a + left_near, b + left_far, b + right_far, asphalt, false)
		var outer := side * (edge - 0.18)
		_strip(s, na, nb, outer - 0.055, outer + 0.055, 0.013, EDGE_COLOR)
		if minf(near, far) > edge:
			_strip(s, na, nb, -outer - 0.055, -outer + 0.055, 0.013, EDGE_COLOR)

func _village_road(s: SurfaceTool, a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var local := from - _grid.start
	var end := to - _grid.start
	var layout := _grid.village
	if layout.has_path(-1) or layout.has_path(1):
		for cut: float in [Village.CROSS - Village.CROSS_HALF, Village.CROSS - Village.TRACK_OUTER,
				Village.CROSS - Village.TRACK_INNER, Village.CROSS + Village.TRACK_INNER,
				Village.CROSS + Village.TRACK_OUTER, Village.CROSS + Village.CROSS_HALF]:
			if cut > local + 0.00001 and cut < end - 0.00001:
				var join := a.lerp(b, (cut - local) / (end - local))
				_village_road(s, a, join, from, _grid.start + cut, run)
				_village_road(s, join, b, _grid.start + cut, to, run)
				return
	var edge: float = run.road_half_width
	var curb: float = run.drivable_half_width
	var middle := 0.5 * (local + end)
	_strip(s, a, b, -edge, edge, 0.0, Terrain.asphalt_color("village"))
	for side: int in [-1, 1]:
		if layout.in_path(side, middle):
			var track := absf(middle - Village.CROSS)
			var color := VILLAGE_TRACK if track > Village.TRACK_INNER and track < Village.TRACK_OUTER else VILLAGE_DIRT
			_village_path(s, a, b, from, to, side, edge, curb + layout.path_depth(side), color)
			continue
		var shoulder := VILLAGE_STONE if layout.built_up(side) else Terrain.VERGE["village"].lerp(Color("#9e9a72"), 0.54)
		_strip(s, a, b, minf(side * edge, side * curb), maxf(side * edge, side * curb),
			TerrainGrid.VERGE_Y, shoulder, true)
		var line := side * (edge - 0.18)
		_strip(s, a, b, line - 0.045, line + 0.045, 0.013, EDGE_COLOR)
		if not layout.built_up(side):
			continue
		var back := curb + Village.WALK_WIDTH
		_strip(s, a, b, minf(side * curb, side * back), maxf(side * curb, side * back),
			Village.WALK_TOP, VILLAGE_STONE, true)
		_long_face(s, a, b, curb * side, Village.WALK_TOP, TerrainGrid.VERGE_Y, VILLAGE_STONE.darkened(0.20), side)
		if layout.square(side):
			var begin := maxf(local, Village.SQUARE_FROM)
			var finish := minf(end, Village.SQUARE_TO)
			if begin < finish:
				var sa := a.lerp(b, (begin - local) / (end - local))
				var sb := a.lerp(b, (finish - local) / (end - local))
				var plaza_edge := side * (curb + Village.SQUARE_DEPTH)
				_strip(s, sa, sb, minf(side * back, plaza_edge), maxf(side * back, plaza_edge),
					Village.WALK_TOP, VILLAGE_SQUARE, true)

func _village_path(s: SurfaceTool, a: Vector3, b: Vector3, from: float, to: float,
		side: int, edge: float, end: float, color: Color) -> void:
	var width := ceili((end - edge) / 3.0)
	var near := a + Vector3(side * edge, -0.005, 0.0)
	var far := b + Vector3(side * edge, -0.005, 0.0)
	for i in range(1, width + 1):
		var offset := side * lerpf(edge, end, float(i) / width)
		var c := a + Vector3(offset, 0.0, 0.0)
		var d := b + Vector3(offset, 0.0, 0.0)
		var clearance := lerpf(0.082, 0.155, smoothstep(25.0, 53.0, absf(offset)))
		c.y = maxf(-0.005, _grid.height(c.x, from, false) + clearance)
		d.y = maxf(-0.005, _grid.height(d.x, to, false) + clearance)
		var pigment := color.lerp(VILLAGE_DIRT, smoothstep(0.74, 1.0, float(i) / width) * 0.62)
		if side > 0:
			_quad(s, near, c, d, far, pigment, true)
		else:
			_quad(s, c, near, far, d, pigment, true)
		near = c
		far = d

func _city_road(s: SurfaceTool, a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var local := from - _index * CHUNK
	var length := to - from
	# Les bords de rue tombent parfois au milieu d'une rangée du terrain.
	if _grid.city_crossing:
		for cut in [City.CROSS_FROM, City.CROSS_TO]:
			if cut > local and cut < local + length:
				var join := a.lerp(b, (cut - local) / length)
				_city_road(s, a, join, from, from + cut - local, run)
				_city_road(s, join, b, from + cut - local, to, run)
				return
	var road_edge: float = run.road_half_width
	var curb: float = run.drivable_half_width
	var wide := City.widening(run)
	var world_a := Vector3(0, 0, a.z)
	var world_b := Vector3(0, 0, b.z)
	if _grid.city_crossing and local >= City.CROSS_FROM and local < City.CROSS_TO:
		_strip(s, world_a, world_b, -City.EDGE - wide, City.EDGE + wide, 0.0, CITY_SIDE_STREET)
		_strip(s, a, b, -curb, curb, 0.003, CITY_ASPHALT)
		_city_cross_street_paint(s, a, b, world_a, world_b, local, length, curb, wide)
		return
	_strip(s, a, b, -curb, curb, 0.0, CITY_ASPHALT)
	for side: int in [-1, 1]:
		_city_walk(s, a, b, side * curb, side * (curb + City.BOULEVARD_SIDEWALK))
		var edge := side * (road_edge + 0.08)
		if not _grid.city_crossing or local < City.CROSSWALK_NEAR - 2.0 or local >= City.CROSSWALK_FAR + City.CROSSWALK_LENGTH:
			_strip(s, a, b, edge - 0.05, edge + 0.05, 0.013, CITY_PAINT)
		for avenue: float in City.AVENUES:
			var center := side * (avenue + wide)
			var left := center - City.AVENUE_HALF_WIDTH
			var right := center + City.AVENUE_HALF_WIDTH
			_strip(s, world_a, world_b, left, right, 0.0, CITY_SIDE_STREET)
			_city_walk(s, world_a, world_b, left, left - City.SIDEWALK_WIDTH)
			_city_walk(s, world_a, world_b, right, right + City.SIDEWALK_WIDTH)
			if fposmod(local + 0.001, 12.0) < 4.0:
				_strip(s, world_a, world_b, center - 0.07, center + 0.07, 0.014, LANE_COLOR)
		if _grid.city_plaza == side:
			var begin := maxf(local, City.PLAZA_FROM)
			var end := minf(local + length, City.PLAZA_TO)
			if begin < end:
				var pa := a.lerp(b, (begin - local) / length)
				var pb := a.lerp(b, (end - local) / length)
				_strip(s, pa, pb, minf(side * (curb + City.BOULEVARD_SIDEWALK), side * (curb + City.PLAZA_FAR)),
					maxf(side * (curb + City.BOULEVARD_SIDEWALK), side * (curb + City.PLAZA_FAR)), City.SIDEWALK_TOP, Color("#c5afa4"))
	if _grid.city_crossing:
		for crosswalk in [City.CROSSWALK_NEAR, City.CROSSWALK_FAR]:
			var begin := maxf(local, crosswalk)
			var end := minf(local + length, crosswalk + City.CROSSWALK_LENGTH)
			if begin >= end:
				continue
			var ca := a.lerp(b, (begin - local) / length)
			var cb := a.lerp(b, (end - local) / length)
			var bars := floori((2.0 * curb - 0.8) / 1.08)
			for i in bars:
				var x := (i - 0.5 * (bars - 1)) * 1.08
				_strip(s, ca, cb, x - 0.30, x + 0.30, 0.026, CITY_PAINT)

func _city_walk(s: SurfaceTool, a: Vector3, b: Vector3, curb: float, back: float) -> void:
	var left := minf(curb, back)
	var right := maxf(curb, back)
	_strip(s, a, b, left, right, City.SIDEWALK_TOP, CITY_WALK)
	_long_face(s, a, b, curb, City.SIDEWALK_TOP, -0.035, CITY_CURB, -signf(back - curb))
	var inset := curb + 0.26 * signf(back - curb)
	var seam := CITY_CURB.lerp(CITY_WALK, 0.48)
	_strip(s, a, b, inset - 0.027, inset + 0.027, City.SIDEWALK_TOP + 0.014, seam)
	if fposmod(-a.z + 0.001, BAND_WIDTH) < 0.002:
		_strip(s, a, a.lerp(b, minf(1.0, 0.035 / (a.z - b.z))), left, right, City.SIDEWALK_TOP + 0.014, seam)

func _city_cross_street_paint(s: SurfaceTool, a: Vector3, b: Vector3, wa: Vector3, wb: Vector3,
		local: float, length: float, curb: float, wide: float) -> void:
	# Les bandes suivent les trottoirs et restent à l'extérieur des voies du bus.
	for bar in 10:
		var z := City.CROSS_FROM + 0.68 + bar * 1.13
		var begin := maxf(local, z)
		var end := minf(local + length, z + 0.55)
		if begin >= end:
			continue
		var u := (begin - local) / length
		var v := (end - local) / length
		for side: int in [-1, 1]:
			var x := side * (curb + 0.52)
			var y := side * (curb + 3.03)
			_strip(s, a.lerp(b, u), a.lerp(b, v), minf(x, y), maxf(x, y), 0.025, CITY_PAINT)
			for avenue: float in City.AVENUES:
				for corner: int in [-1, 1]:
					var lip := side * (avenue + wide) + corner * (City.AVENUE_HALF_WIDTH + 0.45)
					var outer := lip + corner * 1.92
					_strip(s, wa.lerp(wb, u), wa.lerp(wb, v), minf(lip, outer), maxf(lip, outer), 0.025, CITY_PAINT)
	for stripe in [31.78, 32.05]:
		var begin := maxf(local, stripe)
		var end := minf(local + length, stripe + 0.09)
		if begin >= end:
			continue
		var u := (begin - local) / length
		var v := (end - local) / length
		for side: int in [-1, 1]:
			var inner := curb + 4.4
			for i in City.AVENUES.size():
				var avenue: float = City.AVENUES[i] + wide
				var outer := side * (avenue - City.AVENUE_HALF_WIDTH - 3.1)
				var base_a := a if i == 0 else wa
				var base_b := b if i == 0 else wb
				var from_a := base_a.lerp(base_b, u) + Vector3(side * inner, 0.0, 0.0)
				var from_b := base_a.lerp(base_b, v) + Vector3(side * inner, 0.0, 0.0)
				var to_a := wa.lerp(wb, u) + Vector3(outer, 0.0, 0.0)
				if side > 0:
					_strip(s, from_a, from_b, 0.0, to_a.x - from_a.x, 0.018, LANE_COLOR)
				else:
					_strip(s, from_a, from_b, to_a.x - from_a.x, 0.0, 0.018, LANE_COLOR)
				inner = avenue + City.AVENUE_HALF_WIDTH + 3.1

func _long_face(s: SurfaceTool, a: Vector3, b: Vector3, x: float, top: float, bottom: float, color: Color, side: float) -> void:
	var near_top := a + Vector3(x, top, 0)
	var far_top := b + Vector3(x, top, 0)
	var near_foot := a + Vector3(x, bottom, 0)
	var far_foot := b + Vector3(x, bottom, 0)
	var normal := (near_top - near_foot).cross(far_top - near_top).normalized()
	s.set_normal(-normal * side)
	if side > 0.0:
		_quad(s, near_top, near_foot, far_foot, far_top, color, true)
	else:
		_quad(s, near_top, far_top, far_foot, near_foot, color, true)
	s.set_normal(Vector3.UP)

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

func _sign(lap: int, theme: String, origin: Vector3) -> Node3D:
	var sign := Node3D.new()
	sign.name = "Tour%d" % lap
	var absolute_z := _index * CHUNK - origin.z
	if theme == "bridge":
		_box(sign, Vector3(-0.23, -0.21, 0), Vector3(4.25, 0.42, 3.0), "#a6a5a1")
		var base := _grid.height(origin.x + 1.31, absolute_z, false) - 0.30
		_box(sign, Vector3(1.31, (base - 0.39) * 0.5, 0), Vector3(0.68, maxf(0.02, -0.39 - base), 1.05), "#929b9d")
	for x: float in [-1.52, 1.52]:
		var foot := -0.06 if theme == "bridge" else _grid.height(origin.x + x, absolute_z + 0.07) - 0.075
		_box(sign, Vector3(x, (3.91 + foot) * 0.5, -0.07), Vector3(0.13, 3.91 - foot, 0.15), "#8a9b99")
	_box(sign, Vector3(0,2.62,0), Vector3(4.8,1.68,0.15), "#b54c43")
	_box(sign, Vector3(0,4,0), Vector3(3.64,0.91,0.14), "#465455")
	_box(sign, Vector3(0,2.62,0.08), Vector3(4.57,1.44,0.02), "#fff5d7")
	_box(sign, Vector3(0,4,0.08), Vector3(3.50,0.79,0.02), "#f5cc64")
	_sign_text(sign, Terrain.NAMES[theme].to_upper(), Vector2(0, 2.62), 0.013 if theme == "city" else 0.018, 4.31)
	_sign_text(sign, "TOUR %d" % lap, Vector2(0, 4.0), 0.013, 3.3)
	return sign

func _add_junction_landmarks(start: int, side: int) -> bool:
	for lap in range(Terrain.lap_at(start), Terrain.lap_at(start + CHUNK) + 1):
		if _course.biome_for_lap(lap) != Road.JUNCTION_BIOME:
			continue
		var origin := Road.z_for_lap(lap)
		var approach := origin + Road.JUNCTION_START - 20.0
		var island := origin + Road.JUNCTION_START + 50.0
		if side < 0 and approach >= start and approach < start + CHUNK:
			_add_junction_sign(start, approach, _course.drivable_half_width + 5.7, "Approche")
		if side < 0 and island >= start and island < start + CHUNK:
			_add_junction_sign(start, island, 0.0, "Îlot")
		var overlook := origin + Road.JUNCTION_DIVERGED + (26.0 if side < 0 else 30.0)
		if overlook < start or overlook >= start + CHUNK:
			continue
		var edge := Road.junction_offset(overlook, lap) + Road.DRIVABLE_HALF_WIDTH + Road.LANE_WIDTH
		var x := TerrainGrid.center_at(overlook) + side * (edge + 15.0)
		var center := Vector3(x, _grid.height(x, overlook, false), start - overlook)
		add_child(JunctionLandmarks.build(_grid, center, side))
		return true
	return false

func _add_junction_sign(start: int, z: float, offset: float, label: String) -> void:
	var board := Node3D.new()
	board.name = label
	var x := TerrainGrid.center_at(z) + offset
	var foot := _grid.height(x, z, false) - 0.06
	board.position = Vector3(x, 0.0, start - z)
	_box(board, Vector3(0, (4.30 + foot) * 0.5, 0), Vector3(0.31, 4.30 - foot, 0.34), "#755341")
	for side: int in [-1, 1]:
		var y := 3.86 if side < 0 else 3.49
		var color := "#ffeaa6" if side < 0 else "#ffd1bd"
		var panel := _box(board, Vector3(side * 2.12, y, 0), Vector3(4.10, 1.24, 0.20), color)
		panel.material_override = _direction_material()
		var arrow := MeshInstance3D.new()
		arrow.mesh = JunctionLandmarks.arrow_tip(side, Color(color))
		arrow.material_override = _direction_material()
		arrow.position = Vector3(side * 4.16, y, 0.10)
		arrow.scale = Vector3(1.60, 1.59, 1.0)
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.add_child(arrow)
		var lettering := _sign_text(board, "−10 %" if side < 0 else "+10 %", Vector2(side * 2.12, y), 0.020, 3.65)
		lettering.material_override = _direction_material()
	add_child(board)
	_junction_signs.append(board)

func _box(parent: Node, pos: Vector3, size_: Vector3, hex: String) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size_
	return _sign_part(parent, pos, box, Color(hex))

func _sign_text(parent: Node, title: String, center: Vector2, pixels: float, width: float) -> MeshInstance3D:
	var label := TextMesh.new()
	label.depth = 0.0
	label.curve_step = 2.0
	label.text = title
	label.font = preload("res://assets/archivo-black.woff2")
	label.font_size = 44
	label.pixel_size = minf(pixels, width / label.font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x)
	var lettering := _sign_part(parent, Vector3(center.x, center.y, 0.105), label, Color("#293c42"))
	lettering.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return lettering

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
	part.surface_set_material(0, _sign_material())
	var node := MeshInstance3D.new()
	node.mesh = PaintedMesh.course(part) if primitive is BoxMesh else part
	node.position = pos
	parent.add_child(node)
	return node

static func _sign_material() -> ShaderMaterial:
	if not _sign_paint:
		_sign_paint = preload("res://view/biomes/course_paint.tres").duplicate()
		# La position du panneau complet suit déjà la courbure dans animate().
		_sign_paint.set_shader_parameter("curvature", 0.0)
	return _sign_paint

static func _direction_material() -> ShaderMaterial:
	if not _direction_paint:
		_direction_paint = _sign_material().duplicate()
		_direction_paint.set_shader_parameter("luminous", true)
	return _direction_paint
